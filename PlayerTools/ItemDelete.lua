--[[
	ItemDelete: delete any item from your inventory, including ones the game hides the Delete
	option for (candies, Cursed Bone, other "Undeletable" items). Uses the same server call as
	the game's own Delete button.
	A "Delete items" button sits on the inventory while it is open. Pick an item from the list,
	type an amount, press Delete, then press again to confirm. Deletes are permanent.
	Never touches equipped, locked or favorited copies. For gear, the lowest-upgrade unblessed
	copies go first.
]]
if game:GetService('Players').LocalPlayer.Name ~= 'NickB926' then
	return
end

local BUILD = 'item-delete-v1'
local G = getgenv()
if type(G.SB2ItemDeleteUnload) == 'function' then
	pcall(G.SB2ItemDeleteUnload)
end

local Players = game:GetService('Players')
local RS = game:GetService('ReplicatedStorage')
local LP = Players.LocalPlayer
local PG = LP:WaitForChild('PlayerGui')
local MY = RS:WaitForChild('Profiles'):WaitForChild(LP.Name, 30)
if not MY then
	return
end
local DB = RS.Database.Items

local conns = {}
local alive = true
local function track(c)
	conns[#conns + 1] = c
	return c
end

-- ---------- inventory reading ----------
local refCache = {}
local function itemRef(name)
	local r = refCache[name]
	if r == nil then
		r = DB:FindFirstChild(name) or false
		refCache[name] = r
	end
	return r or nil
end

local function equippedSet()
	local s = {}
	local eq = MY:FindFirstChild('Equip')
	if eq then
		for _, v in ipairs(eq:GetChildren()) do
			if v:IsA('ValueBase') and v.Value ~= 0 then
				s[v.Value] = true
			end
		end
	end
	return s
end

local function protected(item, eq)
	if item:GetAttribute('Locked') or item:GetAttribute('Favorited') then
		return true
	end
	if item:IsA('IntValue') and eq[item.Value] then
		return true
	end
	return false
end

-- groups[name] = { name, total, free, stacked, undeletable, items = {inst...} }
local function scanGroups()
	local eq = equippedSet()
	local groups = {}
	for _, it in ipairs(MY.Inventory:GetChildren()) do
		local name = it.Name
		local gr = groups[name]
		if not gr then
			local ref = itemRef(name)
			gr = {
				name = name,
				total = 0,
				free = 0,
				stacked = false,
				undeletable = ref and ref:FindFirstChild('Undeletable') ~= nil or false,
				rarity = ref and ref:FindFirstChild('Rarity') and tostring(ref.Rarity.Value) or '',
				items = {},
			}
			groups[name] = gr
		end
		local cnt = it:FindFirstChild('Count')
		local n = cnt and cnt.Value or 1
		if cnt then
			gr.stacked = true
		end
		gr.total += n
		if not protected(it, eq) then
			gr.free += n
			gr.items[#gr.items + 1] = it
		end
	end
	return groups
end

local function upgradeOf(it)
	local u = it:FindFirstChild('Upgrade')
	return u and u.Value or 0
end

-- ---------- deleting ----------
local CHUNK = 1000 -- the server deletes at most 1000 per request
local GAP = 1.1 -- the server ignores a delete sent within ~1s of the previous one
local misses = 0
local stopFlag = false
local function deleteAmount(name, amount, onProgress)
	local groups = scanGroups()
	local gr = groups[name]
	if not gr then
		return 0, 'item not found'
	end
	amount = math.min(amount, gr.free)
	if amount <= 0 then
		return 0, 'nothing deletable (equipped / locked / favorited)'
	end
	local before = gr.total
	misses = 0
	local fn = RS:WaitForChild('Function')
	if gr.stacked then
		local left = amount
		for _, it in ipairs(gr.items) do
			local cnt = it:FindFirstChild('Count')
			while left > 0 and not stopFlag and it.Parent do
				local have = cnt and cnt.Value or 1
				if have <= 0 then
					break
				end
				local n = math.min(left, have, CHUNK)
				local ok, e = pcall(function()
					return fn:InvokeServer('Equipment', { 'Delete', { it }, n })
				end)
				if not ok then
					return amount - left, 'server error: ' .. tostring(e)
				end
				-- wait for the count to drop (or the stack to vanish)
				local t = os.clock()
				while it.Parent and cnt and cnt.Value == have and os.clock() - t < 1.5 do
					task.wait()
				end
				local now = (it.Parent and cnt) and cnt.Value or 0
				local got = have - now
				if got <= 0 then
					-- server drops requests sent inside its ~1s cooldown; wait and retry
					misses += 1
					if misses >= 4 then
						return amount - left, 'server stopped deleting'
					end
					task.wait(GAP)
				else
					misses = 0
					left -= math.min(got, left)
					if onProgress then
						onProgress(amount - left, amount)
					end
					if left > 0 then
						task.wait(GAP)
					end
				end
			end
			if left <= 0 or stopFlag then
				break
			end
		end
	else
		local list = table.clone(gr.items)
		table.sort(list, function(a, b)
			local ab, bb = a:GetAttribute('_BlessingID') ~= nil, b:GetAttribute('_BlessingID') ~= nil
			if ab ~= bb then
				return not ab
			end
			local as, bs = a:FindFirstChild('Skin') ~= nil, b:FindFirstChild('Skin') ~= nil
			if as ~= bs then
				return not as
			end
			return upgradeOf(a) < upgradeOf(b)
		end)
		local i = 1
		while i <= amount and not stopFlag do
			local batch = {}
			while i <= amount and #batch < 100 do
				batch[#batch + 1] = list[i]
				i += 1
			end
			local ok, e = pcall(function()
				return fn:InvokeServer('Equipment', { 'Delete', batch, #batch })
			end)
			if not ok then
				return i - 1 - #batch, 'server error: ' .. tostring(e)
			end
			if onProgress then
				onProgress(i - 1, amount)
			end
			if i <= amount then
				task.wait(GAP)
			end
		end
	end
	task.wait(0.6)
	local after = 0
	for _, it in ipairs(MY.Inventory:GetChildren()) do
		if it.Name == name then
			local c = it:FindFirstChild('Count')
			after += c and c.Value or 1
		end
	end
	-- No list refresh from here: slots the game builds from our thread end up unclickable.
	-- The game refreshes the list itself the next time it rebuilds (reopen / tab / search).
	return before - after, nil, after
end

-- ---------- UI ----------
local gui = Instance.new('ScreenGui')
gui.Name = 'SB2ItemDelete'
gui.ResetOnSpawn = false
gui.DisplayOrder = 60
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = PG

local BG = Color3.fromRGB(24, 24, 30)
local BG2 = Color3.fromRGB(36, 36, 44)
local TXT = Color3.fromRGB(230, 230, 236)
local DIM = Color3.fromRGB(150, 150, 160)
local RED = Color3.fromRGB(200, 60, 60)

local function corner(p, r)
	local c = Instance.new('UICorner')
	c.CornerRadius = UDim.new(0, r or 6)
	c.Parent = p
end
local function mk(class, props, parent)
	local o = Instance.new(class)
	for k, v in pairs(props) do
		o[k] = v
	end
	o.Parent = parent
	return o
end

-- opener chip (shown on the inventory while it is open)
local chip = mk('TextButton', {
	Name = 'Open',
	Size = UDim2.fromOffset(110, 26),
	BackgroundColor3 = RED,
	TextColor3 = Color3.new(1, 1, 1),
	Font = Enum.Font.GothamBold,
	TextSize = 13,
	Text = 'Delete items',
	Visible = false,
	AutoButtonColor = true,
}, gui)
corner(chip)

local panel = mk('Frame', {
	Name = 'Panel',
	Size = UDim2.fromOffset(290, 420),
	Position = UDim2.new(0.5, -145, 0.5, -210),
	BackgroundColor3 = BG,
	Visible = false,
	Active = true,
	Draggable = true,
}, gui)
corner(panel, 8)
mk('UIStroke', { Color = Color3.fromRGB(70, 70, 84), Thickness = 1 }, panel)

mk('TextLabel', {
	Size = UDim2.new(1, -40, 0, 30),
	Position = UDim2.fromOffset(12, 4),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamBold,
	TextSize = 15,
	TextColor3 = TXT,
	TextXAlignment = Enum.TextXAlignment.Left,
	Text = 'Delete items',
}, panel)
local closeBtn = mk('TextButton', {
	Size = UDim2.fromOffset(26, 26),
	Position = UDim2.new(1, -32, 0, 6),
	BackgroundColor3 = BG2,
	TextColor3 = TXT,
	Font = Enum.Font.GothamBold,
	TextSize = 14,
	Text = 'X',
}, panel)
corner(closeBtn)

local search = mk('TextBox', {
	Size = UDim2.new(1, -24, 0, 28),
	Position = UDim2.fromOffset(12, 40),
	BackgroundColor3 = BG2,
	TextColor3 = TXT,
	PlaceholderText = 'Search items...',
	PlaceholderColor3 = DIM,
	Font = Enum.Font.Gotham,
	TextSize = 13,
	Text = '',
	ClearTextOnFocus = false,
	TextXAlignment = Enum.TextXAlignment.Left,
}, panel)
corner(search)
mk('UIPadding', { PaddingLeft = UDim.new(0, 8) }, search)

local listFrame = mk('ScrollingFrame', {
	Size = UDim2.new(1, -24, 0, 190),
	Position = UDim2.fromOffset(12, 74),
	BackgroundColor3 = BG2,
	BorderSizePixel = 0,
	ScrollBarThickness = 5,
	CanvasSize = UDim2.new(),
	AutomaticCanvasSize = Enum.AutomaticSize.Y,
}, panel)
corner(listFrame)
mk('UIListLayout', { Padding = UDim.new(0, 2), SortOrder = Enum.SortOrder.LayoutOrder }, listFrame)

local selLabel = mk('TextLabel', {
	Size = UDim2.new(1, -24, 0, 34),
	Position = UDim2.fromOffset(12, 270),
	BackgroundTransparency = 1,
	Font = Enum.Font.Gotham,
	TextSize = 13,
	TextColor3 = TXT,
	TextWrapped = true,
	TextXAlignment = Enum.TextXAlignment.Left,
	Text = 'Pick an item above.',
}, panel)

local amountBox = mk('TextBox', {
	Size = UDim2.new(1, -94, 0, 28),
	Position = UDim2.fromOffset(12, 308),
	BackgroundColor3 = BG2,
	TextColor3 = TXT,
	PlaceholderText = 'Amount',
	PlaceholderColor3 = DIM,
	Font = Enum.Font.Gotham,
	TextSize = 13,
	Text = '1',
	ClearTextOnFocus = false,
}, panel)
corner(amountBox)
local maxBtn = mk('TextButton', {
	Size = UDim2.fromOffset(70, 28),
	Position = UDim2.new(1, -82, 0, 308),
	BackgroundColor3 = BG2,
	TextColor3 = TXT,
	Font = Enum.Font.GothamBold,
	TextSize = 13,
	Text = 'All',
}, panel)
corner(maxBtn)

local delBtn = mk('TextButton', {
	Size = UDim2.new(1, -24, 0, 32),
	Position = UDim2.fromOffset(12, 344),
	BackgroundColor3 = RED,
	TextColor3 = Color3.new(1, 1, 1),
	Font = Enum.Font.GothamBold,
	TextSize = 14,
	Text = 'Delete',
}, panel)
corner(delBtn)

local status = mk('TextLabel', {
	Size = UDim2.new(1, -24, 0, 34),
	Position = UDim2.fromOffset(12, 380),
	BackgroundTransparency = 1,
	Font = Enum.Font.Gotham,
	TextSize = 12,
	TextColor3 = DIM,
	TextWrapped = true,
	TextXAlignment = Enum.TextXAlignment.Left,
	Text = 'Deletes are permanent. Equipped, locked and favorited copies are never deleted.',
}, panel)

local selected = nil -- item name
local groupsNow = {}
local confirmUntil = 0
local busy = false

local function amountWanted()
	local gr = selected and groupsNow[selected]
	local n = tonumber((amountBox.Text:gsub('[^%d]', '')))
	if not n or n < 1 then
		return 0
	end
	if gr then
		n = math.min(n, gr.free)
	end
	return math.floor(n)
end

local function resetConfirm()
	confirmUntil = 0
	delBtn.Text = 'Delete'
end

local function updateSel()
	local gr = selected and groupsNow[selected]
	if not gr then
		selLabel.Text = 'Pick an item above.'
		return
	end
	local prot = gr.total - gr.free
	selLabel.Text = string.format(
		'%s\nYou have %d%s%s',
		gr.name,
		gr.total,
		prot > 0 and (' (' .. prot .. ' protected)') or '',
		gr.undeletable and '  [game hides Delete]' or ''
	)
end

local function rebuildList()
	for _, c in ipairs(listFrame:GetChildren()) do
		if c:IsA('TextButton') then
			c:Destroy()
		end
	end
	groupsNow = scanGroups()
	local q = search.Text:lower()
	local arr = {}
	for name, gr in pairs(groupsNow) do
		if q == '' or name:lower():find(q, 1, true) then
			arr[#arr + 1] = gr
		end
	end
	table.sort(arr, function(a, b)
		if a.total ~= b.total then
			return a.total > b.total
		end
		return a.name < b.name
	end)
	for i = 1, math.min(#arr, 80) do
		local gr = arr[i]
		local b = mk('TextButton', {
			Size = UDim2.new(1, -6, 0, 24),
			BackgroundColor3 = (gr.name == selected) and Color3.fromRGB(90, 50, 50) or BG,
			BorderSizePixel = 0,
			TextColor3 = gr.undeletable and Color3.fromRGB(255, 190, 120) or TXT,
			Font = Enum.Font.Gotham,
			TextSize = 12,
			TextXAlignment = Enum.TextXAlignment.Left,
			Text = '  ' .. gr.name .. '  x' .. gr.total,
			LayoutOrder = i,
			AutoButtonColor = true,
		}, listFrame)
		b.MouseButton1Click:Connect(function()
			if busy then
				return
			end
			selected = gr.name
			resetConfirm()
			for _, o in ipairs(listFrame:GetChildren()) do
				if o:IsA('TextButton') then
					o.BackgroundColor3 = (o == b) and Color3.fromRGB(90, 50, 50) or BG
				end
			end
			updateSel()
		end)
	end
	if #arr > 80 then
		mk('TextButton', {
			Size = UDim2.new(1, -6, 0, 20),
			BackgroundTransparency = 1,
			TextColor3 = DIM,
			Font = Enum.Font.Gotham,
			TextSize = 11,
			Text = (#arr - 80) .. ' more, type to narrow',
			LayoutOrder = 999,
			AutoButtonColor = false,
		}, listFrame)
	end
	updateSel()
end

local searchSeq = 0
track(search:GetPropertyChangedSignal('Text'):Connect(function()
	searchSeq += 1
	local my = searchSeq
	task.delay(0.25, function()
		if my == searchSeq and panel.Visible then
			rebuildList()
		end
	end)
end))

track(maxBtn.MouseButton1Click:Connect(function()
	local gr = selected and groupsNow[selected]
	if gr then
		amountBox.Text = tostring(gr.free)
		resetConfirm()
	end
end))
track(amountBox:GetPropertyChangedSignal('Text'):Connect(resetConfirm))

track(delBtn.MouseButton1Click:Connect(function()
	if busy then
		stopFlag = true -- press again while deleting = stop after the current request
		delBtn.Text = 'Stopping...'
		return
	end
	local gr = selected and groupsNow[selected]
	if not gr then
		status.Text = 'Pick an item first.'
		return
	end
	local n = amountWanted()
	if n <= 0 then
		status.Text = 'Nothing to delete (amount 0, or every copy is protected).'
		return
	end
	if os.clock() > confirmUntil then
		confirmUntil = os.clock() + 4
		delBtn.Text = string.format('Confirm: delete %d %s?', n, gr.name)
		task.delay(4.1, function()
			if os.clock() > confirmUntil and not busy then
				resetConfirm()
			end
		end)
		return
	end
	busy = true
	stopFlag = false
	delBtn.Text = 'Deleting... (press to stop)'
	local name = gr.name
	task.spawn(function()
		local ok, removed, err, after = pcall(deleteAmount, name, n, function(done, total)
			status.Text = string.format('Deleting %s: %d / %d', name, done, total)
		end)
		local stopped = stopFlag
		busy = false
		stopFlag = false
		resetConfirm()
		if not ok then
			status.Text = 'Error: ' .. tostring(removed)
		elseif err then
			status.Text = string.format('Stopped after %d: %s', removed or 0, err)
		else
			status.Text = string.format('%s %d %s (%d left).', stopped and 'Stopped. Deleted' or 'Deleted', removed, name, after or 0)
		end
		rebuildList()
	end)
end))

local function openPanel()
	panel.Visible = true
	resetConfirm()
	rebuildList()
end
track(chip.MouseButton1Click:Connect(function()
	if panel.Visible then
		panel.Visible = false
	else
		openPanel()
	end
end))
track(closeBtn.MouseButton1Click:Connect(function()
	panel.Visible = false
end))

-- keep the chip on the inventory while it is open
task.spawn(function()
	while alive do
		pcall(function()
			local cui = PG:FindFirstChild('CardinalUI')
			local mf = cui and cui.PlayerUI:FindFirstChild('MainFrame')
			local invF = mf and mf:FindFirstChild('InventoryFrame', true)
			local show = mf and mf.Visible and invF and invF.Visible
			if show then
				-- just under the search/sort bar, right edge (clear of the tabs and the X)
				local bar = mf:FindFirstChild('ItemSorting') or invF
				local p, s = bar.AbsolutePosition, bar.AbsoluteSize
				chip.Position = UDim2.fromOffset(p.X + s.X - 110, p.Y + s.Y + 6)
			end
			chip.Visible = show and true or false
		end)
		task.wait(0.25)
	end
end)

G.SB2ItemDeleteOpen = openPanel
G.SB2ItemDeleteUnload = function()
	alive = false
	for _, c in ipairs(conns) do
		pcall(function()
			c:Disconnect()
		end)
	end
	pcall(function()
		gui:Destroy()
	end)
	G.SB2ItemDeleteUnload = nil
	G.SB2ItemDeleteOpen = nil
end
print('[ItemDelete] loaded ' .. BUILD)
