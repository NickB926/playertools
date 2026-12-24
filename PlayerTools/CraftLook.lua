-- CraftLook.lua: Upgrade, Dismantle, the Forge and the item picker beside them, in the style of the new game menu
-- (same look as MenuLook / TradeLook / ItemCard).
-- Upgrade: your real chance of getting there with that many crystals and scrolls (the game only says "Var%"). Dismantle: everything you picked in one grid, and what you get for it.
-- Forge: a tab for each page, and each ingredient's count is green when you have enough and red when you do not.
-- Every button is still the game's own: they are only moved and restyled. Anything wrong: the game's windows come back.
local VERSION = 'craft-look-v2-many'
local G = getgenv()
if type(G.SB2CraftLook) == 'table' and type(G.SB2CraftLook.set) == 'function' then
	pcall(G.SB2CraftLook.set, false)
end
local RS = game:GetService('ReplicatedStorage')
local TS = game:GetService('TweenService')
local LP = game:GetService('Players').LocalPlayer
local PG = LP:WaitForChild('PlayerGui')
local S = { version = VERSION, on = false, token = 0 }
G.SB2CraftLook = S

local rgb = Color3.fromRGB
local BACK, CARD, LINE, BUTTON = rgb(20, 20, 24), rgb(0, 0, 0), rgb(58, 58, 68), rgb(44, 44, 52)
local TEXT, MUTED, GOLD, GREEN, RED = rgb(255, 255, 255), rgb(185, 186, 196), rgb(217, 166, 55), rgb(93, 202, 165), rgb(226, 92, 92)
local TITLE, CANCEL, ONGOLD = rgb(243, 207, 122), rgb(150, 48, 48), rgb(43, 31, 5)
local FONT, BOLD = Font.fromEnum(Enum.Font.Gotham), Font.fromEnum(Enum.Font.GothamMedium)
local LEFT, CENTER = Enum.TextXAlignment.Left, Enum.TextXAlignment.Center
local W, H = 330, 432

local conns, made, changed = {}, {}, {}
local Forge, Up
local function set(o, props)
	if not o then
		return
	end
	local c = changed[o] or {}
	changed[o] = c
	for k, v in pairs(props) do
		if c[k] == nil then
			c[k] = { o[k] }
		end
		o[k] = v
	end
end
local function add(class, parent, props)
	local o = Instance.new(class)
	o.Name = 'SB2Look'
	for k, v in pairs(props) do
		o[k] = v
	end
	o.Parent = parent
	made[#made + 1] = o
	return o
end
local function on(signal, f)
	conns[#conns + 1] = signal:Connect(f)
end
local LINES = {
	Bottom = true, Top = true, FadeLeft = true, FadeRight = true, UnderLine = true, TitleFade = true, Middle = true, MiddleArrow = true,
}
local function hide(parent, names)
	for _, o in ipairs(parent:GetChildren()) do
		if names[o.Name] and o:IsA('GuiObject') then
			set(o, { Visible = false })
		end
	end
end
local function round(o, r)
	add('UICorner', o, { CornerRadius = UDim.new(0, r or 6) })
end
local function panel(o)
	set(o, { BackgroundColor3 = BACK, BackgroundTransparency = 0.04 })
	round(o, 8)
	add('UIStroke', o, { Color = LINE, Thickness = 1 })
end
local function label(o, x, y, w, h, size, color, font)
	set(o, {
		AnchorPoint = Vector2.zero, Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h), TextScaled = false, TextSize = size,
		TextColor3 = color, FontFace = font or FONT, TextXAlignment = LEFT, TextWrapped = false, TextTruncate = Enum.TextTruncate.AtEnd,
	})
end
local function text(parent, x, y, w, h, size, color, font, words)
	return add('TextLabel', parent, {
		Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h), BackgroundTransparency = 1, Text = words, TextSize = size,
		TextColor3 = color, FontFace = font or FONT, TextXAlignment = LEFT, ZIndex = 4, TextTruncate = Enum.TextTruncate.AtEnd,
	})
end
local function box(parent, x, y, w, h)
	local f = add('Frame', parent, {
		Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h), BackgroundColor3 = CARD, BackgroundTransparency = 0.35,
		BorderSizePixel = 0, ZIndex = 2,
	})
	round(f)
	return f
end
local function button(b, color, ink, place)
	set(b, { BackgroundColor3 = color, TextColor3 = ink, FontFace = BOLD, TextScaled = false, TextSize = 14, BorderSizePixel = 0 })
	if place then
		set(b, { AnchorPoint = Vector2.zero, Position = place[1], Size = place[2] })
	end
	hide(b, { Shadow = true, Bar = true })
	round(b)
end
-- a window on the right of the item picker, sized in pixels and made to fit the screen
local function window(ui, f)
	hide(f, LINES)
	panel(f)
	set(f, {
		AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0.47, 26, 0.5, -40), Size = UDim2.fromOffset(W, H),
		SizeConstraint = Enum.SizeConstraint.RelativeXY,
	})
	local scale = add('UIScale', f, {})
	local function fit()
		local s = ui.AbsoluteSize
		if s.X > 0 and s.Y > 0 then
			scale.Scale = math.clamp(math.min((s.Y - 110) / H, (s.X * 0.53 - 36) / W), 0.45, 1.15)
		end
	end
	on(ui:GetPropertyChangedSignal('AbsoluteSize'), fit)
	fit()
	label(f.Title, 14, 9, 200, 22, 16, TITLE, BOLD)
	hide(f.Options, LINES)
	set(f.Options, { Position = UDim2.new(), Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 })
	set(f.Explanation, { Position = UDim2.new(), Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 })
	button(f.Confirm, GOLD, ONGOLD, { UDim2.fromOffset(14, H - 44), UDim2.fromOffset(196, 30) })
	button(f.Cancel, CANCEL, TEXT, { UDim2.fromOffset(218, H - 44), UDim2.fromOffset(98, 30) })
end

local function upgrade(ui)
	local f = ui.UpgradeFrame
	window(ui, f)
	local o, e = f.Options, f.Explanation
	box(f, 14, 40, W - 28, 76)
	set(o.EquipmentSlot, { Position = UDim2.fromOffset(24, 48), Size = UDim2.fromOffset(60, 60) })
	label(o.ItemName, 96, 50, 212, 20, 15, TEXT, BOLD)
	label(o.ItemRarity, 96, 71, 212, 16, 13, o.ItemRarity.TextColor3)
	label(o.ItemType, 96, 88, 212, 16, 13, MUTED)
	for i, q in ipairs({
		{ o.CrystalSlot, 'AddCrystal', 'SubtractCrystal', 'Upgrade crystals', 'How many tries at once' },
		{ o.ScrollSlot, 'AddScroll', 'SubtractScroll', 'Protection scrolls', 'Pick one in the list to use it' },
	}) do
		local slot, y = q[1], 124 + (i - 1) * 64
		box(f, 14, y, W - 28, 56)
		set(slot, { Position = UDim2.fromOffset(24, y + 6), Size = UDim2.fromOffset(44, 44) })
		text(f, 80, y + 10, 140, 18, 13, TEXT, BOLD, q[4])
		local hint = text(f, 80, y + 29, 150, 16, 11, MUTED, FONT, q[5])
		for name, x in pairs({ [q[2]] = 256, [q[3]] = 200 }) do
			local b = slot[name]
			set(b, {
				AnchorPoint = Vector2.zero, Position = UDim2.fromOffset(x, 10), Size = UDim2.fromOffset(24, 24), BackgroundColor3 = BUTTON,
				TextColor3 = TEXT, FontFace = BOLD, TextSize = 16, BorderSizePixel = 0, ZIndex = 6,
			})
			round(b, 5)
		end
		label(slot.Count, 224, 10, 32, 24, 15, TITLE, BOLD)
		set(slot.Count, { TextXAlignment = CENTER, ZIndex = 6 })
		if i == 1 then
			label(slot.Hint, 56, 23, 200, 16, 12, RED, BOLD)
			local function swap()
				hint.Visible = not slot.Hint.Visible
			end
			on(slot.Hint:GetPropertyChangedSignal('Visible'), swap)
			swap()
			local function one() -- the game leaves the number empty until you press + or -, but it means 1
				if slot.Count.Visible and slot.Count.Text == '' then
					slot.Count.Text = '1'
				end
			end
			on(slot.Count:GetPropertyChangedSignal('Visible'), one)
			on(slot.Count:GetPropertyChangedSignal('Text'), one)
			one()
		end
	end
	local y = 254
	box(f, 14, y, W - 28, 80)
	hide(e, { One = true, Two = true }) -- ours, because the game gives up on the maths ("Var%") with more than one crystal
	local good = text(f, 26, y + 6, W - 52, 18, 13, GREEN, BOLD, '')
	local usual = text(f, 26, y + 23, W - 52, 16, 12, TEXT, FONT, '')
	local badly = text(f, 26, y + 39, W - 52, 16, 12, RED, FONT, '')
	local track = add('Frame', f, {
		Position = UDim2.fromOffset(26, y + 61), Size = UDim2.fromOffset(W - 52, 10), BackgroundColor3 = LINE, BorderSizePixel = 0, ZIndex = 3,
	})
	round(track, 5)
	local fill = add('Frame', track, { Size = UDim2.fromScale(0, 1), BackgroundColor3 = GREEN, BorderSizePixel = 0, ZIndex = 4 })
	round(fill, 5)
	local explain = getfenv(Up.Init).updateExplanation
	local Rarity = require(RS.Shared.Library.RarityData)
	local function chance()
		local d
		for _, u in pairs(debug.getupvalues(explain)) do -- the item you picked; the game's own table of it
			if type(u) == 'table' and rawget(u, 'upgrade') and rawget(u, 'item') then
				d = u
			end
		end
		local size
		if d and o.ItemName.Text ~= 'Select Equipment...' then
			local max, now = Rarity.RarityUpgrades[d.rarity] or 1, d.upgrade
			local tries = math.max(1, tonumber(o.CrystalSlot.Count.Text) or 1)
			local safe = math.min(tonumber(o.ScrollSlot.Count.Text) or 0, tries)
			local goal = math.min(max, now + tries)
			-- go through the tries one by one, keeping the odds of being at every level. One step works
			-- 100 - level / max * 40 percent of the time (the game's own number); a miss costs a level unless a scroll
			-- covers that try, and it stops at the top.
			local at = { [now] = 1 }
			for try = 1, tries do
				local nextAt = {}
				for level, odds in pairs(at) do
					if level >= max then
						nextAt[level] = (nextAt[level] or 0) + odds
					else
						local works = 1 - level / max * 0.4
						local miss = (try <= safe or level <= 1) and level or level - 1
						nextAt[level + 1] = (nextAt[level + 1] or 0) + odds * works
						nextAt[miss] = (nextAt[miss] or 0) + odds * (1 - works)
					end
				end
				at = nextAt
			end
			local average = 0
			for level, odds in pairs(at) do
				average += level * odds
			end
			local function percent(x)
				return x >= 1 - 1e-9 and '100%' or x >= 0.999 and 'over 99.9%' or x <= 0 and '0%' or x < 0.001 and 'under 0.1%' or ('%.1f%%'):format(x * 100)
			end
			-- the bar is always the percentage written above it
			size = at[goal] or 0
			good.Text = ('Chance to reach +%d: %s'):format(goal, percent(size))
			if tries == 1 then
				usual.Text = 'Highest is +' .. max
			else -- the average is rounded down, so it never looks like a sure thing when it is not
				local spare = tries - (max - now)
				usual.Text = ('%s (average: +%.1f)'):format(spare > 0 and ('%d spare %s for misses'):format(spare, spare == 1 and 'try' or 'tries')
					or ('All %d tries must work'):format(tries), math.floor(average * 10 + 1e-6) / 10)
			end
			if safe >= tries then
				badly.Text = 'A failed try costs no level (Protected)'
			elseif safe > 0 then
				badly.Text = ('Failed try: -1 (first %d of %d protected)'):format(safe, tries)
			else
				badly.Text = now <= 1 and tries == 1 and 'Failure: stays +' .. now or 'Failed try: -1 (Risky)'
			end
			badly.TextColor3 = safe >= tries and MUTED or RED
		else
			good.Text, badly.Text, usual.Text = 'Pick an item to see your chance', '', ''
		end
		track.Visible = size ~= nil
		size = math.clamp(size or 0, 0, 1)
		fill.BackgroundColor3 = size >= 0.7 and GREEN or size >= 0.4 and GOLD or RED
		TS:Create(fill, TweenInfo.new(0.2), { Size = UDim2.fromScale(size, 1) }):Play()
	end
	local due = false
	local function later()
		if not due then
			due = true
			task.defer(function()
				due = false
				if S.on then
					local ok, err = pcall(chance)
					if not ok then
						S.giveUp(err)
					end
				end
			end)
		end
	end
	for _, l in ipairs({ e.One, e.Two, o.ItemName, o.CrystalSlot.Count, o.ScrollSlot.Count }) do
		on(l:GetPropertyChangedSignal('Text'), later)
	end
	chance()
	hide(e, { Three = true }) -- the next line says it too
	label(e.Four, 18, 340, W - 36, 42, 11, MUTED)
	set(e.Four, { ZIndex = 4 })
	set(e.Four, { TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, TextTruncate = Enum.TextTruncate.None })
end

local function dismantle(ui)
	local f = ui.DismantleFrame
	window(ui, f)
	local o, e = f.Options, f.Explanation
	hide(o, { ItemName = true, ItemType = true, ItemRarity = true })
	for _, c in ipairs(o:GetChildren()) do
		if c:IsA('UIAspectRatioConstraint') then
			set(c, { Parent = nil })
		end
	end
	hide(e, { CrystalConversion = true })
	local picked = text(f, 14, 38, 200, 18, 13, TEXT, BOLD, 'Items to dismantle')
	box(f, 14, 58, W - 28, 196)
	local list = o.SelectedItems
	set(list, {
		AnchorPoint = Vector2.zero, Position = UDim2.fromOffset(22, 66), Size = UDim2.fromOffset(W - 44, 180), AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(), ScrollingDirection = Enum.ScrollingDirection.Y, ScrollBarThickness = 4, ScrollBarImageColor3 = LINE, ZIndex = 3,
	})
	for _, g in ipairs({ list:FindFirstChildOfClass('UIGridLayout'), list.Slots:FindFirstChildOfClass('UIGridLayout') }) do
		set(g, {
			CellSize = UDim2.fromOffset(48, 48), CellPadding = UDim2.fromOffset(7, 7), FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Left, VerticalAlignment = Enum.VerticalAlignment.Top,
			StartCorner = Enum.StartCorner.TopLeft,
		})
	end
	text(f, 14, 264, 200, 18, 13, TEXT, BOLD, 'You get')
	box(f, 14, 284, W - 28, 60)
	local back = o.ReturnedCrystals
	set(back, { AnchorPoint = Vector2.zero, Position = UDim2.fromOffset(22, 292), Size = UDim2.fromOffset(W - 44, 46), ZIndex = 3 })
	set(back:FindFirstChildOfClass('UIGridLayout'), {
		CellSize = UDim2.fromOffset(42, 42), CellPadding = UDim2.fromOffset(6, 0), HorizontalAlignment = Enum.HorizontalAlignment.Left,
	})
	for _, slot in ipairs(back:GetChildren()) do
		local n = slot:FindFirstChild('Count')
		if n then
			set(n, {
				AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -3, 0, 1), Size = UDim2.new(1, -4, 0, 16), TextSize = 14, FontFace = BOLD,
				TextXAlignment = Enum.TextXAlignment.Right, TextStrokeTransparency = 0.4, ZIndex = 5,
			})
		end
	end
	label(e.Info, 18, 350, W - 36, 30, 11, MUTED)
	set(e.Info, { ZIndex = 4, Text = 'Click items to add them, click them here to take them out. Type a number in "How many" first to do several at once.' })
	set(e.Info, { TextWrapped = true, TextTruncate = Enum.TextTruncate.None, TextYAlignment = Enum.TextYAlignment.Top })
	local waiting = false
	local function count()
		waiting = false
		local n = 0
		for _, s in ipairs(list.Slots:GetChildren()) do
			n += s:IsA('GuiObject') and s.Visible and 1 or 0
		end
		picked.Text = n > 0 and ('Items to dismantle (%d)'):format(n) or 'Items to dismantle'
	end
	local function soon() -- 400 changes at once = one count
		if not waiting then
			waiting = true
			task.defer(count)
		end
	end
	local order = 0
	on(list.Slots.ChildAdded, function(s)
		soon()
		if s:IsA('GuiObject') then
			order -= 1
			s.LayoutOrder = order -- newest first
			local c
			c = s:GetPropertyChangedSignal('Visible'):Connect(function()
				soon()
				if not S.on then
					c:Disconnect()
				end
			end)
		end
	end)
	on(list.Slots.ChildRemoved, soon)
	count()
end

local function picker(ui, other)
	hide(ui, LINES)
	panel(ui.TabFrames)
	set(ui.TabFrames.InventoryFrame.Inventory.List.UIGridLayout, {
		CellPadding = UDim2.fromScale(0.014, 0.0126), CellSize = UDim2.fromScale(0.187, 0.1683),
	})
	local short = { ['1HSword'] = '1H', ['2HSword'] = '2H' }
	for _, b in ipairs(ui.ItemSorting.Buttons:GetChildren()) do
		if b:IsA('TextButton') then
			set(b, { FontFace = BOLD, TextScaled = false, TextSize = 12, TextColor3 = TEXT, BackgroundTransparency = 0.15, Text = short[b.Name] or b.Text })
			round(b, 5)
		end
	end
	local search = ui.ItemSorting.SearchFrame
	set(search, { BackgroundColor3 = CARD, BackgroundTransparency = 0.15 })
	set(search.SearchBox, { FontFace = FONT, TextSize = 14 })
	set(search.Clear, { FontFace = BOLD, TextColor3 = MUTED })
	hide(search.ImageLabel, { ImageLabel = true })
	-- "How many", only while dismantling. Empties itself after one click, so the next click is never 400 by accident.
	local full = search.SearchBox.Size
	local amount = add('TextBox', search, {
		AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -40, 0.5, 0), Size = UDim2.fromOffset(92, 25), BackgroundColor3 = LINE,
		BackgroundTransparency = 0.3, BorderSizePixel = 0, Text = '', PlaceholderText = 'How many', PlaceholderColor3 = MUTED,
		TextColor3 = TITLE, FontFace = BOLD, TextSize = 12, ClearTextOnFocus = true, ZIndex = 3, Visible = false,
	})
	round(amount, 5)
	S.amount = amount
	on(amount:GetPropertyChangedSignal('Text'), function()
		local digits = amount.Text:gsub('%D', ''):sub(1, 3)
		if tonumber(digits) and tonumber(digits) > 400 then
			digits = '400'
		end
		if amount.Text ~= digits then
			amount.Text = digits
		end
	end)
	local function show()
		local yes = other.Visible and G.SB2InvFixMany == true
		amount.Visible = yes
		amount.Text = ''
		set(search.SearchBox, { Size = yes and full - UDim2.fromOffset(98, 0) or full })
	end
	on(other:GetPropertyChangedSignal('Visible'), show)
	show()
end
function S.takeAmount()
	local b = S.amount
	local n = b and b.Visible and tonumber(b.Text)
	if b then
		b.Text = ''
	end
	return n and n > 0 and n or 1
end

local function recipe(d) -- one thing you can make
	local h = d:FindFirstChild('Holder')
	if not h then
		return
	end
	hide(h, { BoxShadow = true, Middle = true })
	set(h, { BackgroundColor3 = CARD, BackgroundTransparency = 0.35, Size = UDim2.fromScale(0.94, 0.9) })
	round(h)
	add('UIStroke', h, { Color = LINE, Thickness = 1 })
	button(h.Confirm, GOLD, ONGOLD)
	set(h.Price, { FontFace = BOLD, TextColor3 = GOLD, Position = UDim2.new(0.04, 10, 0.75, 0) })
	set(h.Requirements, { Position = UDim2.new(0, 12, 0.41, 0), Size = UDim2.new(0.58, -16, 0.55, 0) })
	set(h.MiddleArrow, { BackgroundColor3 = LINE })
	for _, r in ipairs(h.Requirements:GetChildren()) do
		local slot = r:FindFirstChild('ItemSlot')
		local n = slot and slot:FindFirstChild('Count')
		if n then
			set(n, {
				AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -2), Size = UDim2.new(1, -4, 0, 16), TextScaled = false,
				TextSize = 13, FontFace = BOLD, TextXAlignment = CENTER, TextStrokeTransparency = 0.2,
			})
			local function enough()
				local have, need = n.Text:match('(%d+) / (%d+)')
				if have then
					set(n, { TextColor3 = tonumber(have) >= tonumber(need) and GREEN or rgb(255, 130, 130) })
				end
			end
			on(n:GetPropertyChangedSignal('Text'), enough)
			enough()
		end
	end
end

local function forge(ui)
	local f = ui.Frame
	hide(f, LINES)
	panel(f)
	set(f.Title, { FontFace = BOLD, TextColor3 = TITLE, TextScaled = false, TextSize = 16 })
	set(f.Category, { Visible = false })
	set(f.CurrentCurrency, {
		FontFace = BOLD, TextColor3 = GOLD, TextScaled = false, TextSize = 14, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -40, 0, 8),
		Size = UDim2.fromOffset(200, 22), TextXAlignment = Enum.TextXAlignment.Right,
	})
	set(f.CurrentCurrency.CoinIcon, { Position = UDim2.new(1, 6, 0, 1), Size = UDim2.fromOffset(20, 20) })
	button(f.Previous, BUTTON, TEXT)
	button(f.Next, BUTTON, TEXT)
	button(f.Cancel, CANCEL, TEXT)
	set(f.Cancel, { Text = 'Close' })
	local tabs = add('Frame', f, {
		Position = UDim2.new(0, 14, 0, 36), Size = UDim2.new(1, -28, 0, 26), BackgroundTransparency = 1, ZIndex = 5,
	})
	add('UIListLayout', tabs, {
		FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
	})
	local buttons = {}
	local function light()
		for name, b in pairs(buttons) do
			local now = name == f.Category.Text
			b.BackgroundColor3, b.TextColor3 = now and GOLD or BUTTON, now and ONGOLD or TEXT
		end
	end
	local function rebuild()
		for _, b in pairs(buttons) do
			b:Destroy()
		end
		table.clear(buttons)
		for i, p in ipairs(Forge.SetPages) do
			local b = add('TextButton', tabs, {
				Size = UDim2.new(0, 0, 1, 0), AutomaticSize = Enum.AutomaticSize.X, BorderSizePixel = 0, Text = p.PageName, FontFace = BOLD,
				TextSize = 13, ZIndex = 6, LayoutOrder = i, AutoButtonColor = false,
			})
			round(b, 6)
			add('UIPadding', b, { PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12) })
			b.Activated:Connect(function()
				if type(setthreadidentity) == 'function' then
					pcall(setthreadidentity, 2)
				end
				Forge.ChangePage(i)
			end)
			buttons[p.PageName] = b
		end
		light()
	end
	local waiting = false
	local function page(p)
		if not p:IsA('ScrollingFrame') then
			return
		end
		set(p, { ScrollBarThickness = 5, ScrollBarImageColor3 = LINE })
		for _, d in ipairs(p:GetChildren()) do
			if d:IsA('Frame') then
				recipe(d)
			end
		end
		if not waiting then
			waiting = true
			task.defer(function()
				waiting = false
				if S.on then
					rebuild()
				end
			end)
		end
	end
	local function guarded(p)
		local ok, err = pcall(page, p)
		if not ok then
			S.giveUp(err)
		end
	end
	on(f.ChildAdded, guarded)
	on(f.ChildRemoved, function(p)
		if p:IsA('ScrollingFrame') then -- the page is gone: forget what was on it
			for o in pairs(changed) do
				if o == p or o:IsDescendantOf(p) then
					changed[o] = nil
				end
			end
			for i = #made, 1, -1 do
				if not made[i]:IsDescendantOf(PG) then
					table.remove(made, i)
				end
			end
			for i = #conns, 1, -1 do
				if not conns[i].Connected then
					table.remove(conns, i)
				end
			end
		end
	end)
	on(f.Category:GetPropertyChangedSignal('Text'), light)
	for _, p in ipairs(f:GetChildren()) do
		page(p)
	end
end

local function undo()
	for _, c in ipairs(conns) do
		c:Disconnect()
	end
	for _, o in ipairs(made) do
		o:Destroy()
	end
	for o, props in pairs(changed) do
		for k, v in pairs(props) do
			pcall(function()
				o[k] = v[1]
			end)
		end
	end
	table.clear(conns)
	table.clear(made)
	table.clear(changed)
	S.ready, S.amount = false, nil
end
function S.giveUp(err)
	S.lastError = err
	warn("[CraftLook] turned off, using the game's own windows: " .. tostring(err))
	S.on = false
	S.token += 1
	undo()
end

function S.set(want)
	want = want == true
	if want == S.on then
		return
	end
	S.on = want
	S.token += 1
	local my = S.token
	if not want then
		undo()
		return
	end
	task.spawn(function()
		local ui
		repeat -- never load the game's own code before the game has
			ui = PG:FindFirstChild('CardinalUI')
			if not (ui and ui.Enabled) then
				task.wait(1)
			end
			if not S.on or S.token ~= my then
				return
			end
		until ui and ui.Enabled
		local ok, err = pcall(function()
			if type(setthreadidentity) == 'function' then
				pcall(setthreadidentity, 2)
			end
			Forge = require(RS.CardinalClient.MainModule.Services.UI.CrystalForge)
			Up = require(RS.CardinalClient.MainModule.Services.UI.Upgrade)
			local p = ui:WaitForChild('PlayerUI')
			picker(p.Inventory, p.Dismantle)
			upgrade(p.Upgrade)
			dismantle(p.Dismantle)
			forge(p.CrystalForge)
			S.ready = true
		end)
		if not ok then
			S.giveUp(err)
		end
	end)
end

print('[CraftLook] loaded ' .. VERSION)
