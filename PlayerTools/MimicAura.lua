--[[
	PlayerTools/MimicAura.lua  (mimic-aura-v2)

	Arcadia Trick or Treat: the Mimic is a client-only model (no Entity, not in Mobs), so the
	normal killaura never sees it. The game's own code respawns a fresh Mimic at MimicSpawn as
	soon as the old one is removed. This kills (removes) any Mimic that gets within RANGE while
	killaura is running. Purely local, no remotes.

	Also covers the "Spawn Player Mimic" trick (tagged "Mimic" under workspace.HalloweenAssets).

	  getgenv().SB2MimicAura.kills / .range / .unload()
]]
if game:GetService('Players').LocalPlayer.Name ~= 'NickB926' then
	return
end

local VERSION = 'mimic-aura-v2'
local ARCADIA = 540240728

local G = getgenv()
if type(G.SB2MimicAura) == 'table' and type(G.SB2MimicAura.unload) == 'function' then
	pcall(G.SB2MimicAura.unload)
end

local LP = game:GetService('Players').LocalPlayer
local CS = game:GetService('CollectionService')
local S = { version = VERSION, kills = 0, range = 60, alive = true }
G.SB2MimicAura = S

local function killauraOn()
	local f = G.SB2KillauraConnLive
	if type(f) == 'function' then
		local ok, v = pcall(f)
		return ok and v == true
	end
	return G.SB2AutoAttackOn == true
end

local function mimics()
	local out = {}
	local m = workspace:FindFirstChild('Mimic')
	if m and m:IsA('Model') then
		out[#out + 1] = m
	end
	for _, x in ipairs(CS:GetTagged('Mimic')) do
		if x ~= m and x:IsA('Model') and x:IsDescendantOf(workspace) then
			out[#out + 1] = x
		end
	end
	return out
end

task.spawn(function()
	while S.alive do
		task.wait(0.15)
		if game.PlaceId == ARCADIA and killauraOn() then
			local ch = LP.Character
			local hrp = ch and ch:FindFirstChild('HumanoidRootPart')
			if hrp then
				for _, m in ipairs(mimics()) do
					local r = m:FindFirstChild('HumanoidRootPart')
					local p = r and r.Position or m:GetPivot().Position
					if (p - hrp.Position).Magnitude <= S.range then
						-- Same look as the Pumpkins trick (an Explosion breaks the Mimic), but visual-only
						-- so it can't hurt you; then remove it so the game respawns one at MimicSpawn.
						pcall(function()
							local e = Instance.new('Explosion')
							e.BlastPressure = 0
							e.DestroyJointRadiusPercent = 0
							e.BlastRadius = 0
							e.Position = p
							e.Parent = workspace
						end)
						pcall(function()
							m:Destroy()
						end)
						S.kills += 1
						S.lastKill = os.clock()
					end
				end
			end
		end
	end
end)

function S.unload()
	S.alive = false
end

print('[MimicAura] loaded ' .. VERSION)
return S
