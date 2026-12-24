-- MenuTheme.lua: how dark the game's menus are (the menu, item list, trade, upgrade, dismantle, forge and shops).
-- 100 is how the game makes them, lower lets more of the world through. Only you see it.
local VERSION = 'menu-theme-v1-darkness'
local G = getgenv()
if type(G.SB2MenuTheme) == 'table' and type(G.SB2MenuTheme.set) == 'function' then
	pcall(G.SB2MenuTheme.set, false)
end
local PG = game:GetService('Players').LocalPlayer:WaitForChild('PlayerGui')
local S = { version = VERSION, on = false, token = 0 }
G.SB2MenuTheme = S
S.dark = tonumber(G.SB2MenuDarkness) or 70

local WINDOWS = { 'MainFrame', 'Inventory', 'Trade', 'Upgrade', 'Dismantle', 'CrystalForge', 'BoostShop', 'Shop' }
local PANELS = { -- path under PlayerUI, how see-through the game makes it
	{ 'MainFrame.TabFrames', 0.4 },
	{ 'MainFrame.TabsBkg', 0.4 },
	{ 'Inventory.TabFrames', 0.5 },
	{ 'Trade.TradeInventory.TabFrames', 0.5 },
	{ 'Trade.TradeFrame', 0.5 },
	{ 'Upgrade.UpgradeFrame', 0.5 },
	{ 'Dismantle.DismantleFrame', 0.5 },
	{ 'CrystalForge.Frame', 0.5 },
	{ 'BoostShop', 0.5 },
	{ 'Shop', 0.1 },
}
local conns = {}
local function find(ui, path)
	for name in path:gmatch('[^.]+') do
		ui = ui and ui:FindFirstChild(name)
	end
	return ui
end
local function paint(ui, dark)
	for _, p in ipairs(PANELS) do
		local o = find(ui, p[1])
		if o then
			o.BackgroundTransparency = math.clamp(1 - (1 - p[2]) * dark / 100, 0, 1)
		end
	end
end
function S.setDarkness(n)
	S.dark = math.clamp(tonumber(n) or 70, 0, 150)
	G.SB2MenuDarkness = S.dark
	if S.on and S.ui then
		paint(S.ui, S.dark)
	end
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
		for _, c in ipairs(conns) do
			c:Disconnect()
		end
		table.clear(conns)
		if S.ui and S.ui.Parent then
			paint(S.ui, 100)
		end
		S.ui = nil
		return
	end
	task.spawn(function()
		local ui
		repeat -- wait for the game's own loading screen
			ui = PG:FindFirstChild('CardinalUI')
			if not (ui and ui.Enabled) then
				task.wait(1)
			end
			if not S.on or S.token ~= my then
				return
			end
		until ui and ui.Enabled
		S.ui = ui:WaitForChild('PlayerUI')
		for _, name in ipairs(WINDOWS) do
			local w = S.ui:FindFirstChild(name)
			if w then -- painted again each time it opens, in case another look changed it
				conns[#conns + 1] = w:GetPropertyChangedSignal('Visible'):Connect(function()
					if w.Visible then
						paint(S.ui, S.dark)
					end
				end)
			end
		end
		paint(S.ui, S.dark)
	end)
end

print('[MenuTheme] loaded ' .. VERSION)
