--[[
	PlayerTools/NoSnowOverlay.lua  (no-snow-overlay-v1)

	Turns off the falling snow drawn over your screen in Helmfirth (floor 6): the game's
	PlayerGui.LocalSnowWeather. Only that layer; the snowy map itself is untouched.
	Turned off rather than deleted, so the game's own weather script keeps running normally.

	  getgenv().SB2NoSnowOverlay.unload()   -- bring the snow back
]]
local G = getgenv()
if type(G.SB2NoSnowOverlay) == 'table' and type(G.SB2NoSnowOverlay.unload) == 'function' then
	pcall(G.SB2NoSnowOverlay.unload)
end
local PG = game:GetService('Players').LocalPlayer:WaitForChild('PlayerGui')
local S = { version = 'no-snow-overlay-v1', alive = true, hidden = 0 }
G.SB2NoSnowOverlay = S
local conns = {}

local function hide(gui)
	if gui.Name ~= 'LocalSnowWeather' or not gui:IsA('ScreenGui') then
		return
	end
	S.hidden += 1
	gui.Enabled = false
	conns[#conns + 1] = gui:GetPropertyChangedSignal('Enabled'):Connect(function()
		if S.alive and gui.Enabled then
			gui.Enabled = false
		end
	end)
end
conns[#conns + 1] = PG.ChildAdded:Connect(hide)
for _, gui in ipairs(PG:GetChildren()) do
	hide(gui)
end

function S.unload()
	S.alive = false
	for _, c in ipairs(conns) do
		c:Disconnect()
	end
	local gui = PG:FindFirstChild('LocalSnowWeather')
	if gui then
		gui.Enabled = true
	end
end
print('[NoSnowOverlay] loaded ' .. S.version)
return S
