--[[
	CandyCurrency: adds a row for every Halloween candy to the inventory's currency list
	(under Elite Wave Keys / Floor Remnants / Candy / Catalyst Runes), styled like the game's
	own rows (cloned from its Candy row, with each candy's own icon).
	2026 Enchanted Candy Bag candies first, then the older bags' candies. Shows 0 when you
	have none. Amounts update live.
]]
local BUILD = 'candy-currency-v2-cached'
local G = getgenv()
if type(G.SB2CandyCurrencyUnload) == 'function' then
	pcall(G.SB2CandyCurrencyUnload)
end

local Players = game:GetService('Players')
local RS = game:GetService('ReplicatedStorage')
local LP = Players.LocalPlayer
local PG = LP:WaitForChild('PlayerGui')
local MY = RS:WaitForChild('Profiles'):WaitForChild(LP.Name, 60)
if not MY then
	return
end
local INV = MY:WaitForChild('Inventory', 60)
if not INV then
	return
end

-- In display order.
local CANDIES = {
	-- 2026 Enchanted Candy Bag
	'Candy Corn',
	'Chocolate Bar',
	'Lollipop',
	'Sweeties',
	-- Nightmare Candy Bag
	'Nightmarish Eye Candy',
	'Nightmarish Ghost Candy',
	'Nightmarish Skull Candy',
	'Nightmarish Spider Candy',
	-- Small / Big Candy Bag
	'Spooky Eye Candy',
	'Ghastly Ghost Candy',
	'Dreaded Skull Candy',
	'Crawling Spider Candy',
}
local PREFIX = 'PTCandy_'
local ORDER_BASE = 1000

local alive = true
local conns = {}
local rows = {}

local function listed()
	local ok, l = pcall(function()
		return PG.CardinalUI.PlayerUI.MainFrame.TabFrames.InventoryFrame.CurrencyFrame.Listed
	end)
	return ok and l or nil
end

-- v2: only the candy entries are tracked (scanned once at load, then kept up to date by
-- ChildAdded/ChildRemoved), so a count never walks the whole inventory (16k items = ~96ms).
local tracked = {} -- [entry] = candy name
local function countOf(name)
	local n = 0
	for it, nm in pairs(tracked) do
		if nm == name then
			local c = it:FindFirstChild('Count')
			n += (c and tonumber(c.Value)) or 1
		end
	end
	return n
end

local function iconOf(name)
	local ok, tex = pcall(function()
		local d = RS.Database.Items:FindFirstChild(name)
		local ic = d and d:FindFirstChild('Icon')
		return ic and ic.Texture
	end)
	return ok and tex or nil
end

local function fmt(n)
	local s = tostring(math.floor(n))
	local out = s:reverse():gsub('(%d%d%d)', '%1,'):reverse()
	return (out:gsub('^,', ''))
end

local function refreshNow()
	for name, row in pairs(rows) do
		if row.Parent then
			local amt = row:FindFirstChild('Display') and row.Display:FindFirstChild('Amount')
			if amt then
				amt.Text = fmt(countOf(name))
			end
		end
	end
end

-- Many changes at once (opening hundreds of bags) are drawn once, 0.25s later.
local pending = false
local function refresh()
	if pending then
		return
	end
	pending = true
	task.delay(0.25, function()
		pending = false
		if alive then
			refreshNow()
		end
	end)
end

local function build()
	local L = listed()
	local template = L and L:FindFirstChild('Candy')
	if not template then
		return false
	end
	local made = false
	for i, name in ipairs(CANDIES) do
		local row = rows[name]
		if not (row and row.Parent == L) then
			made = true
			row = template:Clone()
			row.Name = PREFIX .. name
			row.LayoutOrder = ORDER_BASE + i
			local title = row.Display:FindFirstChild('Title')
			if title then
				title.Text = name
			end
			local icon = row:FindFirstChild('Icon')
			local tex = iconOf(name)
			if icon and tex then
				icon.Image = tex
			end
			row.Parent = L
			rows[name] = row
		end
	end
	if made then
		refreshNow()
	end
	return true
end

local isCandy = {}
for _, n in ipairs(CANDIES) do
	isCandy[n] = true
end

local function hookItem(it)
	tracked[it] = it.Name
	local c = it:FindFirstChild('Count')
	if c then
		conns[#conns + 1] = c.Changed:Connect(refresh)
	end
end

for _, it in ipairs(INV:GetChildren()) do
	if isCandy[it.Name] then
		hookItem(it)
	end
end
conns[#conns + 1] = INV.ChildAdded:Connect(function(it)
	if isCandy[it.Name] then
		task.wait()
		hookItem(it)
		refresh()
	end
end)
conns[#conns + 1] = INV.ChildRemoved:Connect(function(it)
	if tracked[it] then
		tracked[it] = nil
		refresh()
	end
end)

-- Rebuild if the game remakes its list; light fallback refresh.
task.spawn(function()
	while alive do
		pcall(build)
		task.wait(3)
	end
end)

G.SB2CandyCurrencyUnload = function()
	alive = false
	for _, c in ipairs(conns) do
		pcall(function()
			c:Disconnect()
		end)
	end
	for _, row in pairs(rows) do
		pcall(function()
			row:Destroy()
		end)
	end
	local L = listed()
	if L then
		for _, c in ipairs(L:GetChildren()) do
			if string.sub(c.Name, 1, #PREFIX) == PREFIX then
				c:Destroy()
			end
		end
	end
	G.SB2CandyCurrencyUnload = nil
end

print('[CandyCurrency] loaded ' .. BUILD)
