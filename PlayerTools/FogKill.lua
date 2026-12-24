-- FogKill: blocks the spooky dungeon "The Fog moves on..." banner (its Display() hides
-- all UI, including the inventory, for ~4s) and hides the ash / smoke weather screens.
-- API: getgenv().SB2FogKill = { on = bool, set = function(on), unload = function() }
-- Starts OFF. Loading this file again unloads the previous copy first.
local BUILD = 'fogkill-v1'
local G = getgenv()

if type(G.SB2FogKill) == 'table' and type(G.SB2FogKill.unload) == 'function' then
	pcall(G.SB2FogKill.unload)
end
if type(G.SB2FogKillUnload) == 'function' then -- older one-off injected copy
	pcall(G.SB2FogKillUnload)
	G.SB2FogKillUnload = nil
end

local Players = game:GetService('Players')
local RS = game:GetService('ReplicatedStorage')
local lp = Players.LocalPlayer

local state = { on = false }
local conns = {}
local labelTable -- CenterLabel module table, found once and reused
local origDisplay
local centerGuiWasEnabled

local function findLabelTable()
	if labelTable then return labelTable, 'cached' end
	local mod = RS:FindFirstChild('CardinalClient')
	mod = mod and mod:FindFirstChild('MainModule')
	mod = mod and mod:FindFirstChild('Services')
	mod = mod and mod:FindFirstChild('UI')
	mod = mod and mod:FindFirstChild('CenterLabel')
	if mod then
		local ok, res = pcall(require, mod)
		if ok and type(res) == 'table' then labelTable = res return res, 'require' end
	end
	if type(filtergc) == 'function' then
		local ok, r = pcall(filtergc, 'table', { Keys = { 'Display', 'Init', 'Lifetime' } }, true)
		if ok and type(r) == 'table' then labelTable = r return r, 'filtergc' end
	end
	if type(getgc) == 'function' then -- one-time fallback scan, result is cached
		for _, v in ipairs(getgc(true)) do
			if type(v) == 'table' and rawget(v, 'Display') and rawget(v, 'Lifetime') and rawget(v, 'IconSize') then
				labelTable = v
				return v, 'getgc'
			end
		end
	end
	return nil, 'not found'
end

local function isWeather(g)
	return g:IsA('ScreenGui') and g.Name:find('AshWeather') ~= nil
end

local function hideGui(g)
	if isWeather(g) then
		g.Enabled = false
		conns[#conns + 1] = g:GetPropertyChangedSignal('Enabled'):Connect(function()
			if state.on and g.Enabled then g.Enabled = false end
		end)
	elseif g:IsA('ScreenGui') and g.Name == 'CenterLabel' then
		if centerGuiWasEnabled == nil then centerGuiWasEnabled = g.Enabled end
		g.Enabled = false
	end
end

local function disconnectAll()
	for _, c in ipairs(conns) do pcall(function() c:Disconnect() end) end
	table.clear(conns)
end

local function enable()
	local pg = lp:FindFirstChildOfClass('PlayerGui') or lp:WaitForChild('PlayerGui')
	local t, how = findLabelTable()
	if t and type(t.Display) == 'function' then
		origDisplay = origDisplay or G.SB2CenterLabelOrig or t.Display
		G.SB2CenterLabelOrig = origDisplay
		t.Display = function(text, ...)
			if state.on then
				-- (silent: was one console line per banner)
				return
			end
			return origDisplay(text, ...)
		end
		print('[FogKill] banner blocked via ' .. how)
	else
		print('[FogKill] could not reach banner module (' .. how .. ')')
	end
	for _, g in ipairs(pg:GetChildren()) do hideGui(g) end
	conns[#conns + 1] = pg.ChildAdded:Connect(function(g)
		task.defer(function() if state.on then hideGui(g) end end)
	end)
end

local function disable()
	disconnectAll()
	if labelTable and origDisplay then labelTable.Display = origDisplay end
	local pg = lp:FindFirstChildOfClass('PlayerGui')
	if pg then
		for _, g in ipairs(pg:GetChildren()) do
			if isWeather(g) then
				g.Enabled = true
			elseif g:IsA('ScreenGui') and g.Name == 'CenterLabel' and centerGuiWasEnabled ~= nil then
				g.Enabled = centerGuiWasEnabled
			end
		end
	end
	centerGuiWasEnabled = nil
end

function state.set(on)
	on = on and true or false
	if on == state.on then return end
	state.on = on
	if on then enable() else disable() end
	print('[FogKill] ' .. (on and 'on' or 'off'))
end

function state.unload()
	if state.on then state.on = false disable() else disconnectAll() end
	if G.SB2FogKill == state then G.SB2FogKill = nil end
end

state.build = BUILD
G.SB2FogKill = state
print('[FogKill] loaded ' .. BUILD .. ' (off)')
return state
