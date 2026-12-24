-- MeshForge: RIFT ORB, the crystal-blue orb from Rift Breach as a weapon of its own.
-- Nothing shows in your hands (it's the 'no weapon' option). It fights with the Void Fist punches and its ultimate is Rift Breach (blue void).
--   equip from the menu (Weapons tab), ultimate from the Orb tab or S.riftBreach('orb')
local G = getgenv()
local M = G.MeshForge
local S = G.MFSwing
assert(M and M.customs and M.newBuilder, 'load MeshForge.lua + MeshForge_Customs.lua first')
assert(S and S.worldSeverCfg, 'load MeshForge_RiftBreach.lua first')

local NAME = 'Rift Orb'
local function C(r, g, b) return Color3.fromRGB(r, g, b) end
local function V(x, y, z) return Vector3.new(x, y, z or 0) end
local function NS(a, b) return NumberSequence.new({ NumberSequenceKeypoint.new(0, a), NumberSequenceKeypoint.new(1, b) }) end
local sphere, torus = M.shapes.sphere, M.shapes.torus
local TEX_SPARK = 'rbxasset://textures/particles/sparkles_main.dds'
local TEX_SMOKE = 'rbxasset://textures/particles/smoke_main.dds'

-- the same blues as the Rift Breach gauntlet
local ARMOR, ARMOR2, GLOW, CORE = C(35, 85, 215), C(20, 45, 140), C(110, 185, 255), C(225, 240, 255)
local NAVY = C(8, 14, 48)
local H = V(0, 1.15, 0) -- floats just above the fist

M.customs[NAME] = function()
	-- nothing to see: it's just empty hands (the orb was too much)
	local b = M.newBuilder(Enum.Material.SmoothPlastic); b.transparency = 1
	sphere(b, V(0, 0, 0), 0.05, NAVY, 3, 4)
	return { b }
end
M.themes[NAME] = ColorSequence.new({ ColorSequenceKeypoint.new(0, CORE), ColorSequenceKeypoint.new(0.45, GLOW), ColorSequenceKeypoint.new(1, ARMOR2) })
do
	local have = false
	for _, n in ipairs(M.customOrder) do if n == NAME then have = true end end
	if not have then table.insert(M.customOrder, NAME) end
end
-- punches like the Voidrend Gauntlets
if S.holds.fists then S.designHold[NAME] = 'fists' end
if S.m1Sets['Void Fist'] then S.m1ByDesign[NAME] = 'Void Fist' end

-- its ultimate: Rift Breach in the orb's blues
S.worldSeverCfg.orb = { design = NAME, flag = 'MFRiftOrbUltimate', col = GLOW, hot = CORE, deep = ARMOR2, tint = C(190, 215, 255), tear = C(2, 4, 14) }
print('[MeshForge] Rift Orb ready')
return true
