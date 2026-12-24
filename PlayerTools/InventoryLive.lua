-- InventoryLive.lua: the inventory page follows changes while it is open.
-- The game only redraws the slots when you open the tab, search, or press an item button. An aura, lock, favorite,
-- dye, upgrade or traded item did not show until then, in your own inventory or in one you are viewing.
-- Nothing runs while the page is closed. Slots that did not change are left alone by the game's own redraw.
local VERSION = 'inventory-live-v2'
local G = getgenv()
if type(G.SB2InventoryLive) == 'table' and type(G.SB2InventoryLive.set) == 'function' then
	pcall(G.SB2InventoryLive.set, false)
end
local RS = game:GetService('ReplicatedStorage')
local LP = game:GetService('Players').LocalPlayer
local PG = LP:WaitForChild('PlayerGui')
local S = { version = VERSION, on = false, token = 0, redraws = 0 }
G.SB2InventoryLive = S

local UI
local conns, watched, dirty, seen = {}, nil, false, nil

local function unwatch()
	for _, c in ipairs(conns) do
		c:Disconnect()
	end
	table.clear(conns)
	watched, dirty, seen = nil, false, nil
end

-- whose items are on the page right now
local function shown()
	for _, list in pairs(type(UI.PureStack) == 'table' and UI.PureStack or {}) do
		for _, it in ipairs(type(list) == 'table' and list or {}) do
			if typeof(it) == 'Instance' and it.Parent then
				return it.Parent
			end
		end
	end
	return watched
end

-- your own items: the lag fix already keeps count of every change
local function counter(inv)
	local f = G.SB2InvFixCacheStats
	if type(f) ~= 'function' or not inv.Parent or inv.Parent.Name ~= LP.Name then
		return nil
	end
	local ok, s = pcall(f)
	return ok and type(s) == 'table' and s.watching and s.version or nil
end

local function watch(inv)
	unwatch()
	watched = inv
	seen = counter(inv)
	if seen then
		return
	end
	local function mark()
		dirty = true
	end
	local function follow(o)
		if o.Parent == inv then
			conns[#conns + 1] = o.AttributeChanged:Connect(mark)
		elseif o:IsA('ValueBase') then
			conns[#conns + 1] = o.Changed:Connect(mark)
		end
	end
	conns[#conns + 1] = inv.DescendantAdded:Connect(function(o)
		mark()
		follow(o)
	end)
	conns[#conns + 1] = inv.DescendantRemoving:Connect(mark)
	for i, o in ipairs(inv:GetDescendants()) do
		if i % 1500 == 0 then
			task.wait()
			if watched ~= inv then
				return
			end
		end
		if o.Parent then
			follow(o)
		end
	end
end

local function loop(my)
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
	if type(setthreadidentity) == 'function' then
		pcall(setthreadidentity, 2) -- the game's own level, or its slots cannot be clicked
	end
	UI = require(RS.CardinalClient.MainModule.Services.UI)
	local main = ui:WaitForChild('PlayerUI'):WaitForChild('MainFrame')
	local page = main:WaitForChild('TabFrames'):WaitForChild('InventoryFrame')
	S.ready = true
	local rest = 0
	while S.on and S.token == my do
		task.wait(0.3)
		if not (main.Visible and page.Visible) then
			if watched then
				unwatch()
			end
			continue
		end
		local inv = shown()
		if inv and inv ~= watched then
			watch(inv)
		elseif inv and os.clock() > rest then
			local now = counter(inv)
			if dirty or now ~= seen then
				dirty, seen = false, now
				local t = os.clock()
				local ok, err = pcall(UI.BuildInventoryList)
				if not ok then
					S.lastError = tostring(err)
				end
				S.redraws += 1
				S.lastCost = os.clock() - t
				rest = os.clock() + math.clamp(S.lastCost * 8, 0.4, 1.5) -- a big inventory is never redrawn back to back
			end
		end
	end
end

function S.set(want)
	want = want == true
	if want == S.on then
		return
	end
	S.on = want
	S.token += 1
	unwatch()
	if want then
		local my = S.token
		task.spawn(function()
			local ok, err = pcall(loop, my)
			if not ok then
				S.lastError = tostring(err)
				warn('[InventoryLive] ' .. S.lastError)
			end
		end)
	end
end

print('[InventoryLive] loaded ' .. VERSION)
