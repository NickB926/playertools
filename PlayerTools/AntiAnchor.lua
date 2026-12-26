--[[
	PlayerTools/AntiAnchor.lua: frees you when an admin command anchors you (part of the anti ragdoll, fling + anchor switch, see AntiFling.lua).
	The game's anchor is an AlignPosition called "AnchorPosition" in your HumanoidRootPart plus an
	"Anchored" attribute on your character. Your own client moves you, so switching the pull off here is enough.
	getgenv().SB2AntiAnchor.set(true/false)
]]
local G = getgenv()
if type(G.SB2AntiAnchor) == 'table' and type(G.SB2AntiAnchor.set) == 'function' then
	pcall(G.SB2AntiAnchor.set, false)
end

local RunService = game:GetService('RunService')
local LP = game:GetService('Players').LocalPlayer

local S = { on = false, version = 'anti-anchor-v1', freed = 0 }
G.SB2AntiAnchor = S

local conn

local function free()
	if G.SB2PlayerToolsManualUnload == true then
		S.set(false)
		return
	end
	local char = LP.Character
	local root = char and char:FindFirstChild('HumanoidRootPart')
	local pull = root and root:FindFirstChild('AnchorPosition')
	if pull and pull:IsA('AlignPosition') and pull.Enabled then
		pull.Enabled = false
		S.freed += 1
		if char:GetAttribute('Anchored') then
			char:SetAttribute('Anchored', false)
		end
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
		conn = RunService.Heartbeat:Connect(free) -- every frame, so a repeated anchor or a respawn is caught too
		free()
	end
	return S.on
end

return S
