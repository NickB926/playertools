--[[
	PlayerTools/SelfNoclip.lua: walk through walls (Self tab, Walkspeed box).
	You still stand on floors: the Humanoid holds itself up with a ray, not with collision.
	getgenv().SB2SelfNoclip.set(true/false)
]]
local G = getgenv()
if type(G.SB2SelfNoclip) == 'table' and type(G.SB2SelfNoclip.set) == 'function' then
	pcall(G.SB2SelfNoclip.set, false)
end

local RunService = game:GetService('RunService')
local LP = game:GetService('Players').LocalPlayer

local S = { on = false, version = 'self-noclip-v1' }
G.SB2SelfNoclip = S

local conn
local changed = setmetatable({}, { __mode = 'k' }) -- parts we turned collision off on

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
		-- Before physics: the Humanoid switches its body parts' collision back on every step.
		conn = RunService.Stepped:Connect(function()
			if G.SB2PlayerToolsManualUnload == true then
				S.set(false)
				return
			end
			local char = LP.Character
			if not char then
				return
			end
			for _, p in ipairs(char:GetChildren()) do
				if p:IsA('BasePart') and p.CanCollide then
					changed[p] = true
					p.CanCollide = false
				end
			end
		end)
	else
		for p in pairs(changed) do
			pcall(function()
				p.CanCollide = true
			end)
		end
		table.clear(changed)
	end
	return S.on
end

return S
