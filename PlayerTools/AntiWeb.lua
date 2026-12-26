--[[
	PlayerTools/AntiWeb.lua: the Pumpkin Spider's vine web can't slow you (part of the anti ragdoll, fling, anchor + web switch, see AntiFling.lua).
	The server tags your character "Webbed"; the game's own client script (Tagged.StatusEffects.Webbed) then holds
	WalkSpeed at 10% and undoes every change to it. Taking the tag off here makes that script clean itself up:
	speed back, vines gone. Only your own character, only on your side.
	getgenv().SB2AntiWeb.set(true/false)
]]
local G = getgenv()
if type(G.SB2AntiWeb) == 'table' and type(G.SB2AntiWeb.set) == 'function' then
	pcall(G.SB2AntiWeb.set, false)
end

local RunService = game:GetService('RunService')
local LP = game:GetService('Players').LocalPlayer
local TAG = 'Webbed'

local S = { on = false, version = 'anti-web-v1', freed = 0 }
G.SB2AntiWeb = S

local conn

local function free()
	if G.SB2PlayerToolsManualUnload == true then
		S.set(false)
		return
	end
	local char = LP.Character
	if char and char:HasTag(TAG) then
		char:RemoveTag(TAG)
		S.freed += 1
	end
end

function S.set(on)
	on = on == true
	if on == S.on then
		return S.on
	end
	S.on = on
	if conn then
		conn:Disconnect()
		conn = nil
	end
	if on then
		conn = RunService.Heartbeat:Connect(free) -- one tag check a frame; also covers respawns and new webs
		free()
	end
	return S.on
end

return S
