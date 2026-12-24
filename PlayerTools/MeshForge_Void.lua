-- MeshForge: Voidrend Gauntlets, a pair of void fists.
-- Armored gauntlets of dark violet plate over both hands and forearms: violet crystal claws on the knuckles,
-- a tiny black hole set in the back of each hand with a spinning accretion ring, glowing rune seams, void
-- fins down the forearm and shards orbiting each arm.
-- They fight with their own punching moveset (Void Fist). Every hit feeds Mass to a black hole that follows
-- you; at full Mass the next punch unleashes one of the ultimates.
-- The gauntlets weld straight onto your hands (the normal weapon is hidden while they're on).
local G = getgenv()
local M = G.MeshForge
local S = G.MFSwing
assert(M and M.customs and M.newBuilder, 'load MeshForge.lua + MeshForge_Customs.lua first')
assert(S and S.orreryKit, 'load MeshForge_Orrery.lua first (Voidrend uses its effects kit)')
local K = S.orreryKit
local RunService = game:GetService('RunService')
local TweenService = game:GetService('TweenService')
local Debris = game:GetService('Debris')
local Lighting = game:GetService('Lighting')
local lp = game:GetService('Players').LocalPlayer

local NAME = 'Voidrend Gauntlets'
local function C(r, g, b) return Color3.fromRGB(r, g, b) end
local function V(x, y, z) return Vector3.new(x, y, z or 0) end
local function NS(a, b) return NumberSequence.new({ NumberSequenceKeypoint.new(0, a), NumberSequenceKeypoint.new(1, b) }) end
local rad = math.rad
local sphere, torus = M.shapes.sphere, M.shapes.torus
local TEX_SPARK = 'rbxasset://textures/particles/sparkles_main.dds'
local TEX_SMOKE = 'rbxasset://textures/particles/smoke_main.dds'
local SR = Random.new()

-- palette
local VOID, PLATE, PLATE2 = C(16, 10, 28), C(38, 27, 60), C(62, 44, 96)
local VIOLET, MAGENTA, PALEV, BLACK = C(150, 70, 255), C(230, 80, 255), C(215, 185, 255), C(4, 0, 8)

-- a rounded-rectangle ring at height y (half extents a, b; corner roundness k)
local function rring(y, a, b, n, cx, cz)
	local t = {}
	n = n or 20
	for i = 0, n - 1 do
		local th = i / n * math.pi * 2
		local c, s = math.cos(th), math.sin(th)
		local px = a * (math.abs(c) ^ 0.45) * (c < 0 and -1 or 1)
		local pz = b * (math.abs(s) ^ 0.45) * (s < 0 and -1 or 1)
		t[#t + 1] = Vector3.new((cx or 0) + px, y, (cz or 0) + pz)
	end
	return t
end
local function crystal(b, base, dir, len, r, col, tipCol)
	dir = dir.Unit
	local up = math.abs(dir.Y) < 0.9 and Vector3.yAxis or Vector3.xAxis
	local e1 = dir:Cross(up).Unit
	local e2 = dir:Cross(e1).Unit
	local function ring(c, rr)
		local t = {}
		for i = 0, 5 do local a = i / 6 * math.pi * 2; t[#t + 1] = c + (e1 * math.cos(a) + e2 * math.sin(a)) * rr end
		return t
	end
	b:loft({ ring(base, r * 0.75), ring(base + dir * len * 0.15, r), ring(base + dir * len * 0.65, r * 0.85), ring(base + dir * len, r * 0.02) }, { col, col, col, tipCol or col }, true, true)
end

-- =====================================================================================================
-- the model, in each limb's own space (R15 hand / lower arm: +Y toward the elbow, fingers toward -Y,
-- back of the RIGHT hand toward +X). The left side is the exact mirror.
-- =====================================================================================================
local function buildHand()
	local list = {}
	local function addB(b) list[#list + 1] = b return b end
	local plate = addB(M.newBuilder(Enum.Material.Metal))
	local dark = addB(M.newBuilder(Enum.Material.SmoothPlastic))
	local cry = addB(M.newBuilder(Enum.Material.Glass)); cry.transparency = 0.15
	local glow = addB(M.newBuilder(Enum.Material.Neon))
	glow.fx = { light = VIOLET, range = 7, brightness = 1.4, particles = {
		{ color = ColorSequence.new(C(120, 50, 200), C(30, 0, 60)), rate = 6, life = NumberRange.new(0.7, 1.2), speed = NumberRange.new(0, 0.3), size = NS(0.25, 0.7), texture = TEX_SMOKE, transparency = NS(0.6, 1) },
		{ color = ColorSequence.new(PALEV, VIOLET), rate = 8, life = NumberRange.new(0.3, 0.6), speed = NumberRange.new(0.3, 1), size = NS(0.05, 0), texture = TEX_SPARK },
	} }
	-- the fist shell
	local rings, cols = {}, {}
	local ys = { 0.22, 0.16, 0.02, -0.18, -0.3, -0.36 }
	local sc = { 0.96, 1, 1, 1, 0.94, 0.8 }
	for i, y in ipairs(ys) do rings[i] = rring(y, 0.42 * sc[i], 0.5 * sc[i], 22); cols[i] = (i % 2 == 0) and PLATE2 or PLATE end
	plate:loft(rings, cols, false, true)
	-- knuckle band + crystal claws
	glow:tube((function() local t = {} for i = 0, 22 do local r = rring(-0.27, 0.43, 0.51, 22); t[#t + 1] = r[(i % 22) + 1] end return t end)(), 0.018, MAGENTA, { seg = 3, sub = 1 })
	for k, z in ipairs({ -0.3, -0.1, 0.1, 0.3 }) do
		local base = V(0.18, -0.34, z)
		crystal(cry, base, V(0.15, -1, 0), 0.32 + ((k == 2 or k == 3) and 0.08 or 0), 0.06, VIOLET, PALEV)
		glow:tube({ base + V(0, 0.02, 0), base + V(0.05, -0.22, 0) }, { { 0, 0.016 }, { 1, 0.004 } }, MAGENTA, { seg = 3, sub = 1 })
	end
	-- the black hole on the back of the hand
	local orbC = V(0.5, -0.04, 0)
	plate:tube({ V(0.4, -0.04, 0), V(0.46, -0.04, 0) }, 0.22, PLATE2, { seg = 18, sub = 1 })
	local rim = {}
	for i = 0, 30 do local a = i / 30 * math.pi * 2; rim[#rim + 1] = V(0.47, -0.04 + math.cos(a) * 0.2, math.sin(a) * 0.2) end
	glow:tube(rim, 0.016, VIOLET, { seg = 3, sub = 1 })
	sphere(dark, orbC, 0.13, BLACK, 8, 10)
	local disk = addB(M.newBuilder(Enum.Material.Neon)); disk.anim = 'spin'; disk.speed = 3.2; disk.tilt = CFrame.Angles(0, 0, rad(90)) * CFrame.Angles(rad(18), 0, 0)
	torus(disk, orbC, 0.22, 0.018, 28, 4, MAGENTA)
	torus(disk, orbC, 0.17, 0.01, 24, 3, PALEV)
	-- rune seams over the back plate
	for _, z in ipairs({ -0.33, 0.33 }) do
		glow:tube({ V(0.42, 0.18, z * 0.9), V(0.44, 0.0, z), V(0.42, -0.22, z * 0.9) }, 0.012, VIOLET, { seg = 3, sub = 2 })
	end
	-- wrist cuff
	plate:loft({ rring(0.2, 0.45, 0.53, 22), rring(0.28, 0.47, 0.55, 22) }, { PLATE2, PLATE2 }, true, true)
	glow:tube((function() local t = {} local r = rring(0.24, 0.475, 0.555, 22) for i = 0, 22 do t[#t + 1] = r[(i % 22) + 1] end return t end)(), 0.012, MAGENTA, { seg = 3, sub = 1 })
	return list
end
local function buildArm()
	local list = {}
	local function addB(b) list[#list + 1] = b return b end
	local plate = addB(M.newBuilder(Enum.Material.Metal))
	local cry = addB(M.newBuilder(Enum.Material.Glass)); cry.transparency = 0.15
	local glow = addB(M.newBuilder(Enum.Material.Neon))
	glow.fx = { light = VIOLET, range = 6, brightness = 1, particles = {
		{ color = ColorSequence.new(PALEV, VIOLET), rate = 5, life = NumberRange.new(0.4, 0.8), speed = NumberRange.new(0.2, 0.6), size = NS(0.05, 0), texture = TEX_SPARK },
	} }
	-- the vambrace, flaring toward the elbow
	local rings, cols = {}, {}
	for i, y in ipairs({ -0.47, -0.2, 0.1, 0.36, 0.46 }) do
		local f = 1 + (y + 0.47) * 0.14
		rings[i] = rring(y, 0.42 * f, 0.5 * f, 22); cols[i] = (i % 2 == 0) and PLATE2 or PLATE
	end
	plate:loft(rings, cols, true, true)
	for _, y in ipairs({ -0.36, 0.3 }) do
		local f = 1 + (y + 0.47) * 0.14
		local r = rring(y, 0.425 * f, 0.505 * f, 22)
		local t = {}
		for i = 0, 22 do t[#t + 1] = r[(i % 22) + 1] end
		glow:tube(t, 0.014, MAGENTA, { seg = 3, sub = 1 })
	end
	-- a glowing seam running down the outside
	glow:tube({ V(0.44, -0.4, 0), V(0.47, 0, 0), V(0.5, 0.38, 0) }, 0.016, VIOLET, { seg = 3, sub = 2 })
	-- void fins
	for k, y in ipairs({ -0.25, 0.02, 0.28 }) do
		crystal(cry, V(0.44 + k * 0.01, y, 0.18), V(1, 0.7, 0.25), 0.32 + k * 0.06, 0.05, VIOLET, PALEV)
		crystal(cry, V(0.44 + k * 0.01, y, -0.18), V(1, 0.7, -0.25), 0.28 + k * 0.05, 0.045, VIOLET, PALEV)
	end
	-- the elbow spike
	crystal(cry, V(0.25, 0.42, 0), V(0.4, 1, 0), 0.5, 0.08, VIOLET, PALEV)
	-- shards orbiting the forearm
	for s = 0, 2 do
		local d = addB(M.newBuilder(Enum.Material.Neon))
		d.anim = 'orbit'; d.axis = V(0, -0.1 + s * 0.15, 0); d.tilt = CFrame.Angles(rad(10 - s * 8), 0, rad(-6 + s * 6)); d.speed = 2.2 + s * 0.5; d.phase = s * 2.1
		local p = d.axis + V(0.82, 0, 0)
		crystal(d, p - V(0, 0.09, 0), V(0, 1, 0), 0.18, 0.035, (s == 1) and MAGENTA or VIOLET, PALEV)
	end
	return list
end
-- mirror a builder list across X (flips the triangle winding back so the faces still point outward)
local function mirrorX(list)
	for _, b in ipairs(list) do
		for i, v in ipairs(b.verts) do b.verts[i] = Vector3.new(-v.X, v.Y, v.Z) end
		for i, t in ipairs(b.tris) do b.tris[i] = { t[1], t[3], t[2] } end
		if b.axis then b.axis = Vector3.new(-b.axis.X, b.axis.Y, b.axis.Z) end
		if b.tilt then
			local x, y, z, r00, r01, r02, r10, r11, r12, r20, r21, r22 = b.tilt:GetComponents()
			b.tilt = CFrame.new(-x, y, z, r00, -r01, -r02, -r10, r11, r12, -r20, r21, r22)
		end
	end
	return list
end
local function shift(list, f)
	for _, b in ipairs(list) do
		for i, v in ipairs(b.verts) do b.verts[i] = f(v) end
		if b.axis then b.axis = f(b.axis) end
	end
	return list
end
-- the per-limb pieces (never shown in the weapon list)
M.customs[NAME .. ' #RH'] = function() return buildHand() end
M.customs[NAME .. ' #LH'] = function() return mirrorX(buildHand()) end
M.customs[NAME .. ' #RA'] = function() return buildArm() end
M.customs[NAME .. ' #LA'] = function() return mirrorX(buildArm()) end
-- the showcase gets both gauntlets standing side by side, three times life size
M.customs[NAME .. ' #show'] = function()
	local out = {}
	local function place(list, dx)
		for _, b in ipairs(list) do
			b.anim = nil
			for i, v in ipairs(b.verts) do b.verts[i] = (v * 3) + Vector3.new(dx, 0, 0) end
			out[#out + 1] = b
		end
	end
	-- each gauntlet: forearm on top of the hand, standing upright (fingers down)
	local function one(mirror, dx)
		local h, a = buildHand(), buildArm()
		if mirror then mirrorX(h); mirrorX(a) end
		shift(a, function(v) return v + Vector3.new(0, 0.62, 0) end)
		place(h, dx); place(a, dx)
	end
	one(false, 1.9); one(true, -1.9)
	return out
end
M.showcaseAs = M.showcaseAs or {}
M.showcaseAs[NAME] = NAME .. ' #show'
-- the design itself is only a placeholder on the weapon (the real pieces go on the hands)
M.themes[NAME] = ColorSequence.new({ ColorSequenceKeypoint.new(0, PALEV), ColorSequenceKeypoint.new(0.45, VIOLET), ColorSequenceKeypoint.new(1, VOID) })
M.customs[NAME] = function()
	local b = M.newBuilder(Enum.Material.SmoothPlastic); b.transparency = 1
	sphere(b, V(0, 0, 0), 0.05, BLACK, 3, 4)
	return { b }
end
do
	local have = false
	for _, n in ipairs(M.customOrder) do if n == NAME then have = true end end
	if not have then table.insert(M.customOrder, NAME) end
end

-- =====================================================================================================
-- putting the gauntlets on the hands
-- =====================================================================================================
local function equipped() return G.MeshForgeDesign == NAME and G.MeshForgeConn ~= nil end
local function weaponFolder()
	local ci = workspace:FindFirstChild('CharacterItems')
	local f = ci and ci:FindFirstChild(tostring(lp.UserId))
	return f and f:FindFirstChild('RightWeapon')
end
local att = { gen = 0 }
local function attached()
	if not att.parts then return false end
	for _, e in ipairs(att.parts) do if not (e.part.Parent and e.limb.Parent) then return false end end
	return att.char == lp.Character
end
local function clearAtt()
	if att.parts then for _, e in ipairs(att.parts) do pcall(function() e.part:Destroy() end) end end
	att.parts = nil
end
local function attach()
	if att.building then return end
	local ch = lp.Character
	local f = weaponFolder()
	if not (ch and f) then return end
	local limbs = { RH = ch:FindFirstChild('RightHand'), LH = ch:FindFirstChild('LeftHand'), RA = ch:FindFirstChild('RightLowerArm'), LA = ch:FindFirstChild('LeftLowerArm') }
	for _, l in pairs(limbs) do if not l then return end end
	att.building = true
	att.gen += 1
	local gen = att.gen
	task.spawn(function()
		local all = {}
		for key, limb in pairs(limbs) do
			local ok, parts = pcall(M.buildParts, NAME .. ' #' .. key)
			if ok and type(parts) == 'table' then for _, e in ipairs(parts) do e.limb = limb; all[#all + 1] = e end
			else warn('[MeshForge] voidrend ' .. key .. ': ' .. tostring(parts)) end
		end
		att.building = false
		if gen ~= att.gen or not equipped() or not f.Parent then for _, e in ipairs(all) do e.part:Destroy() end return end
		clearAtt()
		for _, e in ipairs(all) do
			local p = e.part
			p.Anchored = false; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.Massless = true
			local w = Instance.new('Weld'); w.Part0 = e.limb; w.Part1 = p; w.C0 = CFrame.new(e.center); w.Parent = p
			p.CFrame = e.limb.CFrame * w.C0
			p.Parent = f
		end
		att.parts = all
		att.char = ch
		pcall(function() if M.applyGlow then M.applyGlow() end end)
	end)
end
if G.MFVoidAttachConn then G.MFVoidAttachConn:Disconnect() end
local acc = 0
G.MFVoidAttachConn = RunService.Heartbeat:Connect(function(dt)
	acc += dt
	if acc < 0.4 then return end
	acc = 0
	if equipped() then
		if not attached() then attach() end
	elseif att.parts then
		att.gen += 1
		clearAtt()
	end
end)

-- =====================================================================================================
-- the moveset: Void Fist
-- =====================================================================================================
local GUARD = {
	Waist = { 0, 20, 0 }, Neck = { 0, -14, 0 },
	RShoulder = { 72, 0, 22 }, RElbow = { 118, 0, 0 }, RWrist = { 0, 0, 0 },
	LShoulder = { 84, 0, -22 }, LElbow = { 122, 0, 0 },
}
S.holds.fists = GUARD
S.designHold[NAME] = 'fists'
local W = S.swings
local function sw(len, keys, events) return { len = len, keys = keys, events = events, base = GUARD } end
local G0 = { Root = { 0, -15, 0 }, Waist = { 0, 20, 0 }, RShoulder = { 72, 0, 22 }, RElbow = { 118, 0, 0 }, LShoulder = { 84, 0, -22 }, LElbow = { 122, 0, 0 }, RHip = { 12, 0, 4 }, LHip = { -10, 0, -4 } }
W['VF1 Jab Cross'] = sw(0.55, {
	{ t = 0.00, J = G0 },
	{ t = 0.09, J = { Root = { 0, -5, 0, 0, -0.05, -0.3 }, Waist = { 0, 38, 0 }, RShoulder = { 70, 0, 22 }, RElbow = { 122, 0, 0 }, LShoulder = { 92, 0, -4 }, LElbow = { 4, 0, 0 }, RHip = { 10, 0, 4 }, LHip = { -18, 0, -4 } } },
	{ t = 0.18, J = { Root = { 0, -10, 0 }, Waist = { 0, 14, 0 }, RShoulder = { 74, 0, 22 }, RElbow = { 116, 0, 0 }, LShoulder = { 84, 0, -22 }, LElbow = { 118, 0, 0 } } },
	{ t = 0.29, J = { Root = { 0, 10, 0, 0, -0.12, -0.5 }, Waist = { 0, -34, 0 }, RShoulder = { 92, 0, 2 }, RElbow = { 4, 0, 0 }, LShoulder = { 80, 0, -24 }, LElbow = { 120, 0, 0 }, RHip = { 26, 0, 4 }, LHip = { -20, 0, -4 } } },
	{ t = 0.55, J = { Root = { 0, 6, 0, 0, -0.08, -0.4 }, Waist = { 0, -24, 0 }, RShoulder = { 86, 0, 8 }, RElbow = { 18, 0, 0 }, LShoulder = { 82, 0, -22 }, LElbow = { 118, 0, 0 }, RHip = { 20, 0, 4 }, LHip = { -16, 0, -4 } } },
}, { { t = 0.09, fn = 'thrust' }, { t = 0.29, fn = 'thrust' } })
W['VF2 Spinning Backfist'] = sw(0.68, {
	{ t = 0.00, J = { Root = { 0, 6, 0 }, Waist = { 0, -20, 0 }, RShoulder = { 84, 0, 10 }, RElbow = { 30, 0, 0 }, LShoulder = { 82, 0, -22 }, LElbow = { 118, 0, 0 } } },
	{ t = 0.12, J = { Root = { 0, 40, 0, 0, -0.15, 0 }, Waist = { 0, 20, 0 }, RShoulder = { 60, 0, 40 }, RElbow = { 90, 0, 0 }, LShoulder = { 80, 0, -30 } } },
	{ t = 0.32, J = { Root = { 0, -150, 0, 0, 0.1, 0 }, Waist = { 0, -10, 0 }, RShoulder = { 90, 0, 88 }, RElbow = { 4, 0, 0 }, LShoulder = { 60, 0, -40 }, LElbow = { 100, 0, 0 }, RHip = { 20, 0, 0 } } },
	{ t = 0.46, J = { Root = { 0, -300, 0, 0, 0.05, 0 }, Waist = { 0, -20, 0 }, RShoulder = { 90, 0, 90 }, RElbow = { 0, 0, 0 }, LShoulder = { 70, 0, -30 }, LElbow = { 110, 0, 0 } } },
	{ t = 0.68, J = { Root = { 0, -345, 0, 0, 0, 0 }, Waist = { 0, 10, 0 }, RShoulder = { 76, 0, 24 }, RElbow = { 100, 0, 0 }, LShoulder = { 84, 0, -22 }, LElbow = { 120, 0, 0 } } },
}, { { t = 0.3, fn = 'spinring' }, { t = 0.46, fn = 'slash' } })
W['VF3 Rising Uppercut'] = sw(0.62, {
	{ t = 0.00, J = G0 },
	{ t = 0.12, J = { Root = { 8, -20, 0, 0, -0.65, 0 }, Waist = { 12, -24, 0 }, RShoulder = { 20, 0, 15 }, RElbow = { 100, 0, 0 }, LShoulder = { 80, 0, -24 }, LElbow = { 120, 0, 0 }, RHip = { 50, 0, 0 }, LHip = { 30, 0, 0 } } },
	{ t = 0.27, J = { Root = { -12, -10, 0, 0, 0.7, -0.3 }, Waist = { -16, -28, 0 }, RShoulder = { 168, 0, 10 }, RElbow = { 30, 0, 0 }, LShoulder = { 60, 0, -30 }, LElbow = { 110, 0, 0 }, RHip = { 10, 0, 0 }, LHip = { -20, 0, 0 } } },
	{ t = 0.62, J = { Root = { -6, -12, 0, 0, 0.2, -0.2 }, Waist = { -8, -22, 0 }, RShoulder = { 150, 0, 12 }, RElbow = { 40, 0, 0 }, LShoulder = { 70, 0, -26 }, LElbow = { 116, 0, 0 } } },
}, { { t = 0.25, fn = 'burst' } })
W['VF4 Meteor Slam'] = sw(0.95, {
	{ t = 0.00, J = G0 },
	{ t = 0.15, J = { Root = { 6, 0, 0, 0, -0.6, 0 }, Waist = { 10, 0, 0 }, RShoulder = { 30, 0, 20 }, LShoulder = { 30, 0, -20 }, RElbow = { 60, 0, 0 }, LElbow = { 60, 0, 0 }, RHip = { 55, 0, 0 }, LHip = { 45, 0, 0 } } },
	{ t = 0.4, J = { Root = { -15, 0, 0, 0, 2.8, 0 }, Waist = { 12, 0, 0 }, RShoulder = { 176, 0, 16 }, LShoulder = { 176, 0, -16 }, RElbow = { 30, 0, 0 }, LElbow = { 30, 0, 0 }, RHip = { 30, 0, 0 }, LHip = { -10, 0, 0 } } },
	{ t = 0.58, J = { Root = { 26, 0, 0, 0, -0.9, -0.6 }, Waist = { -34, 0, 0 }, RShoulder = { 40, 0, 12 }, LShoulder = { 40, 0, -12 }, RElbow = { 8, 0, 0 }, LElbow = { 8, 0, 0 }, RHip = { 70, 0, 0 }, LHip = { -40, 0, 0 } } },
	{ t = 0.95, J = { Root = { 16, 0, 0, 0, -0.6, -0.4 }, Waist = { -24, 0, 0 }, RShoulder = { 46, 0, 16 }, LShoulder = { 46, 0, -16 }, RElbow = { 20, 0, 0 }, LElbow = { 20, 0, 0 }, RHip = { 56, 0, 0 }, LHip = { -32, 0, 0 } } },
}, { { t = 0.3, fn = 'ghost' }, { t = 0.58, fn = 'shock' } })
S.m1Sets['Void Fist'] = { 'VF1 Jab Cross', 'VF2 Spinning Backfist', 'VF3 Rising Uppercut', 'VF4 Meteor Slam' }
S.m1Bases['Void Fist'] = GUARD
S.m1ByDesign[NAME] = 'Void Fist'
if not table.find(S.m1Order, 'Void Fist') then S.m1Order[#S.m1Order + 1] = 'Void Fist' end

-- =====================================================================================================
-- helpers
-- =====================================================================================================
local sfx, sfxFx, sparkle, shake, fxPart, fadeOut = K.sfx, K.sfxFx, K.sparkle, K.shake, K.fxPart, K.fadeOut
local groundBelow, IMPACTS, ringPart, crescentMesh, FX = K.groundBelow, K.IMPACTS, K.ringPart, K.crescent, K.fx
local function myRoot()
	local ch = lp.Character
	return ch and ch:FindFirstChild('HumanoidRootPart'), ch and ch:FindFirstChildOfClass('Humanoid')
end
local function flatLook(cf)
	local l = Vector3.new(cf.LookVector.X, 0, cf.LookVector.Z)
	return l.Magnitude > 0.01 and l.Unit or Vector3.zAxis
end
local function ground(pos) return groundBelow(pos) or (pos - Vector3.new(0, 3, 0)) end
local function move(name, dur)
	if not S.swings[name] then return end
	pcall(S.play, name, { replace = true, base = GUARD, duration = dur })
end
local function flash(pos, col, range, bright, t)
	local p = fxPart({ Transparency = 1, Size = Vector3.one * 0.2, CFrame = CFrame.new(pos) })
	local l = Instance.new('PointLight'); l.Color = col; l.Range = range; l.Brightness = bright; l.Shadows = false; l.Parent = p
	TweenService:Create(l, TweenInfo.new(t or 0.3), { Brightness = 0 }):Play()
	Debris:AddItem(p, (t or 0.3) + 0.05)
end
local function flatRing(pos, col, r0, r1, life, tr0, thick)
	local r = ringPart(); r.Color = col
	local bs = r.Size
	r.CFrame = CFrame.new(pos); r.Size = Vector3.new(bs.X * r0, bs.Y * (thick or 1.5), bs.Z * r0); r.Transparency = tr0 or 0.05; r.Parent = FX
	TweenService:Create(r, TweenInfo.new(life, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Size = Vector3.new(bs.X * r1, bs.Y * (thick or 1.5) * 2, bs.Z * r1), Transparency = 1 }):Play()
	Debris:AddItem(r, life + 0.05)
end
-- a ring facing a direction (for punches)
local function faceRing(pos, dir, col, r0, r1, life)
	local r = ringPart(); r.Color = col; r.Transparency = 0.05
	local bs = r.Size
	local cf = CFrame.lookAt(pos, pos + dir) * CFrame.Angles(rad(90), 0, 0)
	r.Size = Vector3.new(bs.X * r0, bs.Y * 1.5, bs.Z * r0); r.CFrame = cf; r.Parent = FX
	TweenService:Create(r, TweenInfo.new(life, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Size = Vector3.new(bs.X * r1, bs.Y * 2.5, bs.Z * r1), Transparency = 1 }):Play()
	Debris:AddItem(r, life + 0.05)
end
local LITE = false
local function lite(on) LITE = on; pcall(K.setLite, on) end
local MOTES = ColorSequence.new(PALEV, VIOLET)
local function motes(pos, n, speed) sparkle(pos, MOTES, n or 14, NumberRange.new(speed and speed * 0.5 or 5, speed or 12), 0.18) end
-- a small black hole: a black ball with a violet halo that swells and collapses
local function voidPop(pos, size, life)
	life = life or 0.45
	local core = fxPart({ Shape = Enum.PartType.Ball, Material = Enum.Material.SmoothPlastic, Color = BLACK, Size = Vector3.one * size * 0.3, CFrame = CFrame.new(pos) })
	local halo = fxPart({ Shape = Enum.PartType.Ball, Material = Enum.Material.Neon, Color = VIOLET, Transparency = 0.55, Size = Vector3.one * size * 0.4, CFrame = CFrame.new(pos) })
	TweenService:Create(core, TweenInfo.new(life * 0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Size = Vector3.one * size }):Play()
	TweenService:Create(halo, TweenInfo.new(life * 0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Size = Vector3.one * size * 1.35 }):Play()
	task.delay(life * 0.55, function()
		if core.Parent then TweenService:Create(core, TweenInfo.new(life * 0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Size = Vector3.one * 0.05 }):Play() end
		if halo.Parent then TweenService:Create(halo, TweenInfo.new(life * 0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Size = Vector3.one * 0.05, Transparency = 1 }):Play() end
	end)
	Debris:AddItem(core, life + 0.05); Debris:AddItem(halo, life + 0.05)
end
-- a crack in space: a jagged black line with violet edges
local function rift(a, b, w, life)
	local pts = { a }
	local n = 4
	local d = b - a
	local side = d:Cross(Vector3.yAxis); if side.Magnitude < 0.01 then side = Vector3.xAxis end; side = side.Unit
	for i = 1, n - 1 do pts[#pts + 1] = a + d * (i / n) + side * SR:NextNumber(-0.12, 0.12) * d.Magnitude + Vector3.new(0, SR:NextNumber(-0.08, 0.08) * d.Magnitude, 0) end
	pts[#pts + 1] = b
	for i = 1, #pts - 1 do
		local p, q = pts[i], pts[i + 1]
		local L = (q - p).Magnitude
		local cf = CFrame.lookAt((p + q) / 2, q)
		local core = fxPart({ Material = Enum.Material.SmoothPlastic, Color = BLACK, Size = Vector3.new(w, w, L), CFrame = cf })
		local edge = fxPart({ Material = Enum.Material.Neon, Color = MAGENTA, Transparency = 0.3, Size = Vector3.new(w * 2, w * 2, L + w), CFrame = cf })
		task.delay(life or 0.5, function()
			if core.Parent then fadeOut(core, 0.25, { Size = Vector3.new(0.01, 0.01, L) }) end
			if edge.Parent then fadeOut(edge, 0.25, { Size = Vector3.new(0.01, 0.01, L) }) end
		end)
	end
end
-- which fist threw the punch: the one further forward
local function fistPos(root)
	local ch = lp.Character
	local rh, lh = ch and ch:FindFirstChild('RightHand'), ch and ch:FindFirstChild('LeftHand')
	local look = root.CFrame.LookVector
	if rh and lh then
		local a, b = (rh.Position - root.Position):Dot(look), (lh.Position - root.Position):Dot(look)
		return (a >= b) and rh.Position or lh.Position
	end
	return root.Position + look * 2 + Vector3.new(0, 1, 0)
end

-- =====================================================================================================
-- MASS: hits feed a black hole that hovers behind your shoulder and grows
-- =====================================================================================================
local MASS_MAX = 10
G.MFVoidMass = G.MFVoidMass or 0
local halo
local function killHalo()
	if halo and halo.folder then pcall(function() halo.folder:Destroy() end) end
	halo = nil
	local f = workspace.CurrentCamera:FindFirstChild('MFVoidHalo'); if f then f:Destroy() end
end
local function hp(props, f)
	local p = Instance.new('Part'); p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.CastShadow = false
	for k, v in pairs(props) do p[k] = v end
	p.Parent = f
	return p
end
local function makeHalo()
	killHalo()
	local f = Instance.new('Folder'); f.Name = 'MFVoidHalo'; f.Parent = workspace.CurrentCamera
	local h = { folder = f }
	h.core = hp({ Shape = Enum.PartType.Ball, Material = Enum.Material.SmoothPlastic, Color = BLACK, Size = Vector3.one * 0.1, Transparency = 1 }, f)
	h.glow = hp({ Shape = Enum.PartType.Ball, Material = Enum.Material.Neon, Color = VIOLET, Size = Vector3.one * 0.1, Transparency = 1 }, f)
	local r1 = ringPart(); r1.Color = MAGENTA; r1.Transparency = 1; r1.Parent = f
	local r2 = ringPart(); r2.Color = PALEV; r2.Transparency = 1; r2.Parent = f
	h.r1, h.r2, h.rs = r1, r2, r1.Size
	local e = Instance.new('ParticleEmitter'); e.Texture = TEX_SPARK; e.Color = MOTES; e.LightEmission = 1; e.LightInfluence = 0
	e.Size = NS(0.1, 0); e.Lifetime = NumberRange.new(0.4, 0.7); e.Speed = NumberRange.new(-4, -2); e.SpreadAngle = Vector2.new(180, 180); e.Rate = 0; e.Parent = h.glow
	local l = Instance.new('PointLight'); l.Color = VIOLET; l.Range = 10; l.Brightness = 0; l.Shadows = false; l.Parent = h.glow
	h.motes, h.light = e, l
	h.shown = 0
	halo = h
end
local function addMass(n)
	if G.MFVoidUltimate then return end
	G.MFVoidMass = math.min(MASS_MAX, (G.MFVoidMass or 0) + (n or 1))
end
local fullAt
if G.MFVoidConn then G.MFVoidConn:Disconnect() end
G.MFVoidConn = RunService.RenderStepped:Connect(function(dt)
	local root = myRoot()
	if not (equipped() and root) or G.MFVoidHaloOn == false then if halo then killHalo() end return end
	if not halo then pcall(makeHalo) if not halo then return end end
	local t = os.clock()
	local m = math.clamp(G.MFVoidMass or 0, 0, MASS_MAX)
	halo.shown = halo.shown + (m - halo.shown) * (1 - math.exp(-dt * 6))
	local full = m >= MASS_MAX
	local k = halo.shown / MASS_MAX
	local pos = (root.CFrame * CFrame.new(1.8, 2.6 + math.sin(t * 1.5) * 0.15, 1.2)).Position
	local sz = 0.25 + 1.1 * k + (full and math.sin(t * 9) * 0.06 or 0)
	local vis = halo.shown > 0.05
	halo.core.Size = Vector3.one * sz; halo.core.CFrame = CFrame.new(pos); halo.core.Transparency = vis and 0 or 1
	halo.glow.Size = Vector3.one * sz * 1.25; halo.glow.CFrame = CFrame.new(pos); halo.glow.Transparency = vis and (full and 0.45 or 0.65) or 1
	local rs = halo.rs
	halo.r1.Size = Vector3.new(rs.X * sz * 1.5, rs.Y * 0.8, rs.Z * sz * 1.5)
	halo.r1.CFrame = CFrame.new(pos) * CFrame.Angles(rad(70), t * 2.5, 0); halo.r1.Transparency = vis and 0.15 or 1
	halo.r2.Size = Vector3.new(rs.X * sz * 1.15, rs.Y * 0.6, rs.Z * sz * 1.15)
	halo.r2.CFrame = CFrame.new(pos) * CFrame.Angles(rad(60), -t * 3.5, rad(20)); halo.r2.Transparency = vis and 0.3 or 1
	halo.motes.Rate = full and 30 or m * 1.5
	halo.light.Brightness = k * 1.2 + (full and (0.5 + 0.5 * math.sin(t * 8)) or 0)
	if full and not fullAt then
		fullAt = t
		sfxFx('holeOpen', 0.5, 1.3, { reverb = 2 })
		sfx('chargeUp', 0.5, 1.1)
		motes(pos, 30, 12)
		flatRing(ground(root.Position) + Vector3.new(0, 0.3, 0), VIOLET, 1, 10, 0.6)
	elseif not full then fullAt = nil end
end)

-- =====================================================================================================
-- swing effects
-- =====================================================================================================

-- ---------- the sound of gravity: layered, pitch-bent, distorted ----------
-- a gravity "whomp": the air is sucked in (a rising whine) and then dropped (a distorted bass hit)
local function WHOMP(vol, delay)
	vol = vol or 1
	sfxFx('holeEnergy', 0.6 * vol, 0.5, { slide = 2.6, slideT = delay or 0.3 })
	task.delay(delay or 0.3, function()
		sfxFx('bigBoom', 0.9 * vol, 0.42, { reverb = 4, distort = 0.35 })
		sfxFx('discHit', 0.7 * vol, 0.35, { echo = 0.12 })
	end)
end
-- a huge layered impact: sub-bass drop + crunch + a reverb tail that bends down
local function BOOM(pitch, vol)
	pitch = pitch or 1; vol = vol or 1
	sfxFx('bigBoom', vol, 0.5 * pitch, { reverb = 7, distort = 0.4, slide = 0.25 * pitch, slideT = 2 })
	sfxFx('nuke', 0.8 * vol, 0.7 * pitch, { reverb = 5 })
	sfxFx('riftBlast', 0.7 * vol, 0.6 * pitch, { echo = 0.22 })
	sfx('shatter', 0.5 * vol, 0.45 * pitch, 0)
end
-- a low drone that warps while gravity is wrong (returns a stop function)
local function DRONE(pitch, vol)
	local a = sfxFx('orbEnergy', 0.7 * (vol or 1), 0.35 * (pitch or 1), { reverb = 6 })
	local b = sfxFx('elecLoop', 0.35 * (vol or 1), 0.3 * (pitch or 1), { distort = 0.5 })
	for _, s in ipairs({ a, b }) do if s then s.Looped = true end end
	return function(t)
		for _, s in ipairs({ a, b }) do
			if s and s.Parent then
				TweenService:Create(s, TweenInfo.new(t or 0.4), { Volume = 0, PlaybackSpeed = s.PlaybackSpeed * 0.5 }):Play()
				Debris:AddItem(s, (t or 0.4) + 0.1)
			end
		end
	end
end
-- a chunk of ground, rimmed in violet
local function rock(pos, size, rim)
	local sz = Vector3.new(size * SR:NextNumber(0.7, 1.3), size * SR:NextNumber(0.6, 1), size * SR:NextNumber(0.7, 1.3))
	local p = fxPart({ Material = Enum.Material.Slate, Color = C(70, 60, 78):Lerp(C(35, 28, 50), SR:NextNumber()), Size = sz, CFrame = CFrame.new(pos) * CFrame.Angles(SR:NextNumber(0, 6), SR:NextNumber(0, 6), SR:NextNumber(0, 6)) })
	local r
	if rim ~= false then
		r = fxPart({ Material = Enum.Material.Neon, Color = VIOLET, Transparency = 0.65, Size = sz * 1.1, CFrame = p.CFrame })
	end
	return p, r
end
-- the uppercut: rocks jump out of the ground, hang in the air for a beat, and slam back down
local function hangRocks(p, n)
	for i = 1, n do
		local a = i / n * math.pi * 2 + SR:NextNumber(-0.4, 0.4)
		local from = ground(p + Vector3.new(math.cos(a), 0, math.sin(a)) * SR:NextNumber(2, 6))
		local r, rim = rock(from, SR:NextNumber(0.8, 1.8))
		local top = from + Vector3.new(0, SR:NextNumber(9, 15), 0)
		local spin = CFrame.Angles(SR:NextNumber(-2, 2), SR:NextNumber(-2, 2), SR:NextNumber(-2, 2))
		local up = TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		TweenService:Create(r, up, { CFrame = CFrame.new(top) * spin }):Play()
		if rim then TweenService:Create(rim, up, { CFrame = CFrame.new(top) * spin }):Play() end
		task.delay(0.65, function()
			local down = TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
			if r.Parent then TweenService:Create(r, down, { CFrame = CFrame.new(from) }):Play() end
			if rim and rim.Parent then TweenService:Create(rim, down, { CFrame = CFrame.new(from), Transparency = 1 }):Play() end
			task.delay(0.18, function()
				pcall(function() r:Destroy() end); if rim then pcall(function() rim:Destroy() end) end
				pcall(IMPACTS.shatter, from, VIOLET, 0.7)
			end)
		end)
		Debris:AddItem(r, 1.2); if rim then Debris:AddItem(rim, 1.2) end
	end
	sfxFx('holeEnergy', 0.3, 0.7, { slide = 1.6, slideT = 0.6 })
	task.delay(0.83, function() sfxFx('discHit', 0.45, 0.4, { distort = 0.5 }); sfx('shatter', 0.3, 0.6, 0); shake(0.5, 6) end)
end
-- the slam: the ground is sucked into a dent for a moment, then rebounds in a burst
local function gravDent(p)
	flatRing(p + Vector3.new(0, 0.35, 0), VIOLET, 18, 1, 0.3)
	local dent = fxPart({ Shape = Enum.PartType.Cylinder, Material = Enum.Material.SmoothPlastic, Color = BLACK, Transparency = 0.1,
		Size = Vector3.new(0.15, 1, 1), CFrame = CFrame.new(p + Vector3.new(0, 0.1, 0)) * CFrame.Angles(0, 0, rad(90)) })
	TweenService:Create(dent, TweenInfo.new(0.2, Enum.EasingStyle.Quad), { Size = Vector3.new(0.15, 14, 14) }):Play()
	sfxFx('holeEnergy', 0.4, 0.6, { slide = 2, slideT = 0.35 })
	task.delay(0.35, function()
		if dent.Parent then fadeOut(dent, 0.2, { Size = Vector3.new(0.15, 1, 1) }) end
		flatRing(p + Vector3.new(0, 0.4, 0), PALEV, 1, 30, 0.5)
		voidPop(p + Vector3.new(0, 1, 0), 8, 0.5)
		for i = 1, 8 do
			local r, rim = rock(p + Vector3.new(0, 0.5, 0), SR:NextNumber(0.6, 1.4))
			local v = Vector3.new(SR:NextNumber(-1, 1), SR:NextNumber(1, 1.6), SR:NextNumber(-1, 1)).Unit * SR:NextNumber(20, 34)
			local t1 = os.clock()
			task.spawn(function()
				while r.Parent and os.clock() - t1 < 0.9 do
					local t = os.clock() - t1
					local cf = CFrame.new(p + v * t + Vector3.new(0, -70, 0) * t * t * 0.5) * CFrame.Angles(t * 8, t * 5, 0)
					r.CFrame = cf; if rim then rim.CFrame = cf end
					RunService.Heartbeat:Wait()
				end
				pcall(function() r:Destroy() end); if rim then pcall(function() rim:Destroy() end) end
			end)
		end
		BOOM(1.5, 0.45)
		shake(0.8, 10)
	end)
	Debris:AddItem(dent, 1)
end

local function punchFx(root)
	local look = flatLook(root.CFrame)
	local f = fistPos(root)
	local hit = f + look * 5
	faceRing(f + look * 1.5, look, VIOLET, 0.8, 4, 0.3)
	faceRing(f + look * 3.5, look, MAGENTA, 0.5, 3, 0.25)
	local line = fxPart({ Material = Enum.Material.Neon, Color = PALEV, Size = Vector3.new(0.35, 0.35, 6), CFrame = CFrame.lookAt(f + look * 3, f + look * 6) })
	TweenService:Create(line, TweenInfo.new(0.2), { Size = Vector3.new(0.02, 0.02, 8), Transparency = 1 }):Play()
	Debris:AddItem(line, 0.25)
	voidPop(hit, 2.2, 0.4)
	motes(hit, 12, 12)
	if SR:NextNumber() < 0.6 then rift(hit + Vector3.new(SR:NextNumber(-1, 1), 1.5, 0), hit + Vector3.new(SR:NextNumber(-1, 1), -1.5, 0), 0.12, 0.35) end
	sfx('swoosh', 0.45, SR:NextNumber(1.5, 1.8), 0.05); sfx('discHit', 0.4, SR:NextNumber(0.6, 0.8), 0.05)
	faceRing(hit, look, PALEV, 5, 0.4, 0.18)
	sfxFx('holeEnergy', 0.22, SR:NextNumber(1.5, 1.8), { slide = 0.6, slideT = 0.15 })
	sfxFx('discHit', 0.3, SR:NextNumber(0.4, 0.5), { distort = 0.45 })
	return hit
end
local function slashFx(root)
	local look = flatLook(root.CFrame)
	local mid = root.Position + Vector3.new(0, 1.2, 0) + look * 3
	local c = crescentMesh('wide')
	local bs = c.Size
	c.Color = VIOLET; c.Transparency = 0.05
	c.CFrame = CFrame.lookAt(mid, mid + look) * CFrame.Angles(0, 0, SR:NextNumber(-0.4, 0.4))
	c.Size = Vector3.new(bs.X * 6, bs.Y * 1.4, bs.Z * 6); c.Parent = FX
	TweenService:Create(c, TweenInfo.new(0.3, Enum.EasingStyle.Quint), { Size = Vector3.new(bs.X * 8, bs.Y * 1.2, bs.Z * 8), Transparency = 1 }):Play()
	Debris:AddItem(c, 0.35)
	voidPop(mid + look * 3, 2.6, 0.45)
	rift(mid + look * 3 - Vector3.new(0, 2, 0), mid + look * 3 + Vector3.new(0, 2, 0), 0.14, 0.4)
	motes(mid + look * 3, 16, 14)
	sfx('swoosh', 0.55, 1.2, 0.08)
	return mid + look * 4
end
local function spinFx(root)
	local g = ground(root.Position)
	flatRing(g + Vector3.new(0, 0.3, 0), VIOLET, 1, 16, 0.45)
	flatRing(g + Vector3.new(0, 0.4, 0), MAGENTA, 1, 10, 0.35, 0.2)
	for k = 1, 6 do
		local a = k / 6 * math.pi * 2
		voidPop(root.Position + Vector3.new(math.cos(a) * 5, 1, math.sin(a) * 5), 1.6, 0.4)
	end
	motes(root.Position + Vector3.new(0, 1, 0), 20, 14)
	sfx('windRush', 0.45, 1.5, 0.15)
	WHOMP(0.5, 0.15)
	return g + Vector3.new(0, 1, 0)
end
local function burstFx(root)
	local look = flatLook(root.CFrame)
	local p = ground(root.Position + look * 3)
	-- a column of void tearing upward
	local col = fxPart({ Shape = Enum.PartType.Cylinder, Material = Enum.Material.Neon, Color = VIOLET, Transparency = 0.2, Size = Vector3.new(2, 1.5, 1.5), CFrame = CFrame.new(p) * CFrame.Angles(0, 0, rad(90)) })
	TweenService:Create(col, TweenInfo.new(0.18, Enum.EasingStyle.Quad), { Size = Vector3.new(16, 2.2, 2.2), CFrame = CFrame.new(p + Vector3.new(0, 8, 0)) * CFrame.Angles(0, 0, rad(90)) }):Play()
	task.delay(0.25, function() if col.Parent then fadeOut(col, 0.3, { Size = Vector3.new(18, 0.1, 0.1) }) end end)
	local core = fxPart({ Shape = Enum.PartType.Cylinder, Material = Enum.Material.SmoothPlastic, Color = BLACK, Size = Vector3.new(2, 0.8, 0.8), CFrame = CFrame.new(p) * CFrame.Angles(0, 0, rad(90)) })
	TweenService:Create(core, TweenInfo.new(0.18, Enum.EasingStyle.Quad), { Size = Vector3.new(16, 1.2, 1.2), CFrame = CFrame.new(p + Vector3.new(0, 8, 0)) * CFrame.Angles(0, 0, rad(90)) }):Play()
	task.delay(0.25, function() if core.Parent then fadeOut(core, 0.3, { Size = Vector3.new(18, 0.05, 0.05) }) end end)
	voidPop(p + Vector3.new(0, 6, 0), 3.5, 0.5)
	motes(p + Vector3.new(0, 4, 0), 28, 18)
	flatRing(p + Vector3.new(0, 0.3, 0), VIOLET, 1, 9, 0.4)
	sfx('rubShoot', 0.45, 1.3, 0.12)
	hangRocks(p, 6)
	return p + Vector3.new(0, 4, 0)
end
local function shockFx(root)
	local look = flatLook(root.CFrame)
	local p = ground(root.Position + look * 4)
	-- both fists hit the ground: a black hole opens under them, gulps, and bursts
	voidPop(p + Vector3.new(0, 0.5, 0), 6, 0.6)
	pcall(K.crater, p, VIOLET, 3.5)
	pcall(IMPACTS.shockwave, p, VIOLET, 3)
	flatRing(p + Vector3.new(0, 0.3, 0), VIOLET, 1, 22, 0.6)
	flatRing(p + Vector3.new(0, 0.4, 0), MAGENTA, 1, 14, 0.5, 0.2)
	for k = 1, 6 do
		local a = k / 6 * math.pi * 2 + SR:NextNumber(-0.3, 0.3)
		local q = p + Vector3.new(math.cos(a), 0, math.sin(a)) * SR:NextNumber(6, 10)
		rift(p + Vector3.new(0, 0.2, 0), q + Vector3.new(0, 0.2, 0), 0.25, 0.8)
	end
	motes(p + Vector3.new(0, 2, 0), 36, 20)
	shake(0.9, 12)
	sfx('holeEnergy', 0.5, 1.4, 0.15)
	gravDent(p)
	return p + Vector3.new(0, 2, 0)
end

-- =====================================================================================================
-- ULTIMATES
-- =====================================================================================================
local DARK = { TintColor = C(225, 205, 255), Saturation = -0.35, Contrast = 0.25, Brightness = -0.05 }
local function ultBegin(tint)
	if G.MFVoidUltimate then return nil end
	local root, hum = myRoot()
	if not (root and hum) then return nil end
	if S.ultCam then S.ultCam.claim() end
	G.MFVoidUltimate = true
	local cc = Instance.new('ColorCorrectionEffect'); cc.Name = 'MFVoidUlt'; cc.Parent = Lighting
	TweenService:Create(cc, TweenInfo.new(0.5), tint or DARK):Play()
	local u = { root = root, hum = hum, ground = ground(root.Position), look = flatLook(root.CFrame), cc = cc }
	u.right = u.look:Cross(Vector3.yAxis).Unit
	function u.flashScreen(b, back)
		TweenService:Create(cc, TweenInfo.new(0.04), { Brightness = b or 0.5 }):Play()
		task.delay(0.08, function() if cc.Parent then TweenService:Create(cc, TweenInfo.new(back or 0.5), { Brightness = 0 }):Play() end end)
	end
	return u
end
local function ultEnd(u)
	lite(false)
	pcall(function() TweenService:Create(u.cc, TweenInfo.new(1), { Brightness = 0, Contrast = 0, Saturation = 0, TintColor = Color3.new(1, 1, 1) }):Play() end)
	Debris:AddItem(u.cc, 1.2)
	if S.ultCam then pcall(S.ultCam.release, 0.5) end
	G.MFVoidMass = 0
	G.MFVoidUltimate = false
end
local function run(u, label, fn)
	task.spawn(function()
		local ok, err = pcall(fn)
		if not ok then warn('[MeshForge] voidrend ' .. label .. ': ' .. tostring(err)) end
		ultEnd(u)
	end)
	return true
end
local function CAM(kind, dur, o) if S.ultCam then o = o or {}; if o.hold == nil then o.hold = true end; pcall(S.ultCam.shot, kind, dur, o) end end
local function IMPACT(f) if S.ultCam then pcall(S.ultCam.release, 0.22); pcall(S.ultCam.punch, f or 14, 0.9) end end
local function FOCUS(p) if S.ultCam and S.ultCam.focus then pcall(S.ultCam.focus, p) end end

-- I. EVENT HORIZON: a black hole tears open ahead and drags the world into it; one punch and it collapses
local function ultHorizon()
	local u = ultBegin(); if not u then return false end
	return run(u, 'Event Horizon', function()
		local look = u.look
		local c = u.root.Position + look * 20 + Vector3.new(0, 7, 0)
		FOCUS(c)
		CAM('low', 1.2, { ahead = 14 })
		move('VF4 Meteor Slam', 0.8)
		sfxFx('holeOpen', 0.9, 0.8, { reverb = 4 })
		local core = fxPart({ Shape = Enum.PartType.Ball, Material = Enum.Material.SmoothPlastic, Color = BLACK, Size = Vector3.one * 0.5, CFrame = CFrame.new(c) })
		local glow = fxPart({ Shape = Enum.PartType.Ball, Material = Enum.Material.Neon, Color = VIOLET, Transparency = 0.55, Size = Vector3.one * 0.7, CFrame = CFrame.new(c) })
		local disks = {}
		for i = 1, 3 do
			local r = ringPart(); r.Color = (i == 2) and PALEV or MAGENTA; r.Transparency = 0.1; r.Parent = FX
			disks[i] = { p = r, bs = r.Size, s = 1 }
		end
		local light = Instance.new('PointLight'); light.Color = VIOLET; light.Range = 50; light.Brightness = 3; light.Shadows = false; light.Parent = glow
		local t0 = os.clock()
		local debris = {}
		CAM('wide', 3, { dist = 36 })
		while os.clock() - t0 < 2.2 do
			local el = os.clock() - t0
			local e = math.min(1, el / 0.9)
			local R = 1 + 7 * (1 - (1 - e) ^ 3)
			core.Size = Vector3.one * R; glow.Size = Vector3.one * R * 1.2
			for i, d in ipairs(disks) do
				local rr = R * (1.3 + i * 0.35)
				d.p.Size = Vector3.new(d.bs.X * rr, d.bs.Y * 2, d.bs.Z * rr)
				d.p.CFrame = CFrame.new(c) * CFrame.Angles(rad(75 + i * 4), el * (2 + i), rad(i * 8))
			end
			-- the pull: chunks of light and rock drawn into the hole
			if #debris < 40 and SR:NextNumber() < 0.6 then
				local a = SR:NextNumber(0, math.pi * 2)
				local from = ground(c + Vector3.new(math.cos(a), 0, math.sin(a)) * SR:NextNumber(14, 34)) + Vector3.new(0, 0.5, 0)
				local p = fxPart({ Material = (SR:NextNumber() < 0.5) and Enum.Material.Slate or Enum.Material.Neon, Color = (SR:NextNumber() < 0.5) and C(60, 50, 70) or VIOLET,
					Size = Vector3.new(SR:NextNumber(0.6, 1.6), SR:NextNumber(0.6, 1.6), SR:NextNumber(0.6, 1.6)), CFrame = CFrame.new(from) })
				debris[#debris + 1] = { p = p, from = from, t0 = os.clock(), T = SR:NextNumber(0.6, 1.1), spin = Vector3.new(SR:NextNumber(-1, 1), SR:NextNumber(-1, 1), SR:NextNumber(-1, 1)).Unit }
			end
			for i = #debris, 1, -1 do
				local d = debris[i]
				local k = (os.clock() - d.t0) / d.T
				if k >= 1 or not d.p.Parent then d.p:Destroy(); table.remove(debris, i)
				else
					local kk = k * k
					local swirl = CFrame.Angles(0, kk * 3, 0):VectorToWorldSpace(d.from - c)
					d.p.CFrame = CFrame.new(c + swirl * (1 - kk)) * CFrame.fromAxisAngle(d.spin, k * 10)
					d.p.Size = d.p.Size * 0.995
				end
			end
			if SR:NextNumber() < 0.15 then sfx('holeEnergy', 0.35, SR:NextNumber(0.8, 1.1), 0.2) end
			RunService.Heartbeat:Wait()
		end
		for _, d in ipairs(debris) do d.p:Destroy() end
		-- the punch
		CAM('push', 0.5)
		move('VF1 Jab Cross', 0.45)
		task.wait(0.28)
		sfx('swoosh', 1, 0.8)
		local f = fistPos(u.root)
		local line = fxPart({ Material = Enum.Material.Neon, Color = PALEV, Size = Vector3.new(1, 1, (c - f).Magnitude), CFrame = CFrame.lookAt((f + c) / 2, c) })
		TweenService:Create(line, TweenInfo.new(0.25), { Size = Vector3.new(0.05, 0.05, (c - f).Magnitude), Transparency = 1 }):Play()
		Debris:AddItem(line, 0.3)
		task.wait(0.1)
		-- collapse ... then burst
		TweenService:Create(core, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.In), { Size = Vector3.one * 0.1 }):Play()
		TweenService:Create(glow, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.In), { Size = Vector3.one * 0.1 }):Play()
		for _, d in ipairs(disks) do TweenService:Create(d.p, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.In), { Size = d.bs * 0.1 }):Play() end
		sfx('holeEnergy', 0.8, 2)
		task.wait(0.3)
		IMPACT(24)
		u.flashScreen(0.7)
		lite(true)
		BOOM(0.9, 1)
		for _, d in ipairs(disks) do d.p:Destroy() end
		core:Destroy(); glow:Destroy()
		pcall(IMPACTS.nova, c, VIOLET, 7)
		flatRing(ground(c) + Vector3.new(0, 0.3, 0), VIOLET, 3, 70, 1)
		for k = 1, 12 do
			local a = k / 12 * math.pi * 2
			rift(c, c + Vector3.new(math.cos(a), SR:NextNumber(-0.6, 0.6), math.sin(a)) * SR:NextNumber(12, 20), 0.35, 1.2)
		end
		motes(c, 80, 30)
		pcall(K.crater, ground(c), VIOLET, 6)
		shake(2.2, 28)
		task.wait(1.5)
	end)
end

-- II. VOID RUSH: a storm of punches, every one throwing a fist of void ahead, then one giant fist
local function ultRush()
	local u = ultBegin(); if not u then return false end
	return run(u, 'Void Rush', function()
		local look, right = u.look, u.right
		FOCUS(u.root.Position + look * 14)
		CAM('low', 0.7, { ahead = 10 })
		sfxFx('chargeUp', 0.7, 1.2, { reverb = 2 })
		task.wait(0.3)
		CAM('wide', 3.2, { dist = 30, ahead = 6 })
		lite(true)
		for i = 1, 26 do
			if i % 2 == 1 then move('VF1 Jab Cross', 0.22) end
			local side = (i % 2 == 0) and 1 or -1
			local from = u.root.Position + Vector3.new(0, 1.3 + SR:NextNumber(-0.6, 0.8), 0) + right * side * SR:NextNumber(0.5, 1.6) + look * 2
			local to = from + look * SR:NextNumber(12, 18) + right * SR:NextNumber(-2, 2)
			local fist = fxPart({ Shape = Enum.PartType.Ball, Material = Enum.Material.Neon, Color = (i % 3 == 0) and MAGENTA or VIOLET, Transparency = 0.25, Size = Vector3.one * 1.4, CFrame = CFrame.new(from) })
			TweenService:Create(fist, TweenInfo.new(0.16, Enum.EasingStyle.Quad), { CFrame = CFrame.new(to), Size = Vector3.one * 2.4, Transparency = 0.6 }):Play()
			task.delay(0.16, function()
				if fist.Parent then fist:Destroy() end
				voidPop(to, 2, 0.3)
				if i % 3 == 0 then motes(to, 8, 10) end
			end)
			if i % 2 == 0 then sfx('discHit', 0.35, SR:NextNumber(0.7, 1.1), 0.03); sfx('swoosh', 0.3, SR:NextNumber(1.6, 2), 0.03) end
			task.wait(0.06)
		end
		-- the giant fist
		CAM('low', 0.8, { ahead = 16 })
		move('VF2 Spinning Backfist', 0.5)
		sfx('chargeUp', 0.8, 1.6)
		task.wait(0.45)
		move('VF1 Jab Cross', 0.4)
		task.wait(0.22)
		local from = u.root.Position + Vector3.new(0, 2, 0) + look * 3
		local to = from + look * 40
		local big = fxPart({ Shape = Enum.PartType.Ball, Material = Enum.Material.SmoothPlastic, Color = BLACK, Size = Vector3.one * 5, CFrame = CFrame.new(from) })
		local bigG = fxPart({ Shape = Enum.PartType.Ball, Material = Enum.Material.Neon, Color = VIOLET, Transparency = 0.5, Size = Vector3.one * 7, CFrame = CFrame.new(from) })
		TweenService:Create(big, TweenInfo.new(0.32, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { CFrame = CFrame.new(to), Size = Vector3.one * 9 }):Play()
		TweenService:Create(bigG, TweenInfo.new(0.32, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { CFrame = CFrame.new(to), Size = Vector3.one * 12 }):Play()
		sfx('swoosh', 1, 0.6); sfx('rubShoot', 0.8, 0.8)
		task.spawn(function()
			for k = 1, 8 do rift(from + look * (k * 4.5) + Vector3.new(0, 3, 0), from + look * (k * 4.5) - Vector3.new(0, 3, 0), 0.25, 0.8); task.wait(0.04) end
		end)
		task.wait(0.32)
		IMPACT(22)
		u.flashScreen(0.6)
		lite(false)
		BOOM(1, 1); sfx('holeEnergy', 0.8, 1.6)
		big:Destroy(); bigG:Destroy()
		local g = ground(to)
		voidPop(to, 14, 0.9)
		pcall(IMPACTS.nova, g, VIOLET, 6)
		pcall(K.crater, g, VIOLET, 6)
		flatRing(g + Vector3.new(0, 0.3, 0), VIOLET, 3, 55, 0.9)
		motes(to, 60, 28)
		shake(2, 26)
		task.wait(1.4)
	end)
end

-- III. GRAVITY COLLAPSE: gravity flips; the ground rises around you, hangs, and you clap it all back down
local function ultCollapse()
	local u = ultBegin({ TintColor = C(215, 195, 255), Saturation = -0.55, Contrast = 0.3 }); if not u then return false end
	return run(u, 'Gravity Collapse', function()
		local c = u.ground
		CAM('orbit', 3.8, { dist = 28, h = 5, speed = 0.6 })
		move('VF4 Meteor Slam', 0.8)
		task.wait(0.45)
		sfxFx('holeOpen', 0.8, 0.6, { reverb = 5 })
		voidPop(c + Vector3.new(0, 0.5, 0), 7, 0.6)
		flatRing(c + Vector3.new(0, 0.3, 0), VIOLET, 1, 60, 1.2)
		shake(0.8, 10)
		lite(true)
		-- the ground rises
		local rocks = {}
		for i = 1, 34 do
			local a = SR:NextNumber(0, math.pi * 2)
			local r = 7 + math.sqrt(SR:NextNumber()) * 26
			local g = ground(c + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r))
			local sz = Vector3.new(SR:NextNumber(1.5, 4.5), SR:NextNumber(1.2, 3), SR:NextNumber(1.5, 4.5))
			local p = fxPart({ Material = Enum.Material.Slate, Color = C(70, 60, 78):Lerp(C(40, 30, 55), SR:NextNumber()), Size = sz, CFrame = CFrame.new(g) })
			local rim = fxPart({ Material = Enum.Material.Neon, Color = VIOLET, Transparency = 0.6, Size = sz * 1.08, CFrame = CFrame.new(g) })
			local top = g + Vector3.new(0, SR:NextNumber(10, 26), 0)
			local spin = CFrame.Angles(SR:NextNumber(-1, 1), SR:NextNumber(-3, 3), SR:NextNumber(-1, 1))
			rocks[#rocks + 1] = { p = p, rim = rim, g = g, top = top, spin = spin }
			TweenService:Create(p, TweenInfo.new(SR:NextNumber(0.8, 1.3), Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { CFrame = CFrame.new(top) * spin }):Play()
			TweenService:Create(rim, TweenInfo.new(SR:NextNumber(0.8, 1.3), Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { CFrame = CFrame.new(top) * spin }):Play()
			if i % 4 == 0 then motes(g, 6, 8); sfx('discHit', 0.25, SR:NextNumber(0.5, 0.8), 0.06) end
			task.wait(0.02)
		end
		-- hang ... in silence
		TweenService:Create(u.cc, TweenInfo.new(0.3), { Saturation = -1 }):Play()
		sfx('holeEnergy', 0.6, 0.6)
		task.wait(1.1)
		-- the clap
		CAM('low', 1.2, { ahead = 0 })
		move('VF3 Rising Uppercut', 0.5)
		task.wait(0.25)
		sfx('bang', 1, 0.7)
		u.flashScreen(0.4, 0.2)
		for _, r in ipairs(rocks) do
			local land = c + (r.g - c) * 0.3
			TweenService:Create(r.p, TweenInfo.new(0.32, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { CFrame = CFrame.new(land) }):Play()
			TweenService:Create(r.rim, TweenInfo.new(0.32, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { CFrame = CFrame.new(land), Transparency = 1 }):Play()
		end
		task.wait(0.32)
		IMPACT(24)
		u.flashScreen(0.6)
		TweenService:Create(u.cc, TweenInfo.new(0.3), { Saturation = 0.1 }):Play()
		lite(false)
		BOOM(0.8, 1)
		for i, r in ipairs(rocks) do
			fadeOut(r.p, 0.5, { Size = r.p.Size * 0.3 }); r.rim:Destroy()
			if i % 5 == 0 then pcall(IMPACTS.shatter, r.p.Position, VIOLET, 1.4) end
		end
		pcall(K.crater, c, VIOLET, 7)
		pcall(IMPACTS.nova, c, VIOLET, 6)
		pcall(K.fissures, c, MAGENTA, 10, 32, 3)
		flatRing(c + Vector3.new(0, 0.3, 0), VIOLET, 3, 70, 1)
		motes(c + Vector3.new(0, 2, 0), 70, 26)
		shake(2.4, 30)
		task.wait(1.4)
	end)
end

-- IV. REALITY FRACTURE: you punch the air itself; space cracks like glass, the pieces fall away into void
local function ultFracture()
	local u = ultBegin({ TintColor = C(230, 210, 255), Saturation = -0.6, Contrast = 0.35 }); if not u then return false end
	return run(u, 'Reality Fracture', function()
		local look, right = u.look, u.right
		local c = u.root.Position + look * 14 + Vector3.new(0, 5, 0)
		FOCUS(c)
		CAM('low', 1.0, { ahead = 10 })
		move('VF3 Rising Uppercut', 0.6)
		sfxFx('chargeUp', 0.7, 0.8, { reverb = 3 })
		task.wait(0.5)
		move('VF1 Jab Cross', 0.45)
		task.wait(0.28)
		-- the punch lands on nothing, and nothing breaks
		CAM('wide', 3, { dist = 30, ahead = 8 })
		u.flashScreen(0.5, 0.2)
		sfx('crackSkill', 0.9, 0.9); sfx('shatter', 0.8, 0.6)
		voidPop(c, 3, 0.5)
		-- cracks spread across a pane of air facing you
		local function onPane(x, y) return c + right * x + Vector3.new(0, y, 0) end
		local tips = {}
		for k = 1, 10 do
			local a = k / 10 * math.pi * 2 + SR:NextNumber(-0.2, 0.2)
			local p = onPane(0, 0)
			local pts = { p }
			for s = 1, 4 do
				a = a + SR:NextNumber(-0.35, 0.35)
				local q = p + (right * math.cos(a) + Vector3.new(0, math.sin(a), 0)) * SR:NextNumber(2.5, 4.5)
				rift(p, q, 0.18 - s * 0.025, 1.6 - s * 0.05)
				p = q
				pts[#pts + 1] = q
			end
			tips[#tips + 1] = pts
			sfx('crackSkill', 0.3, SR:NextNumber(1.2, 1.6), 0.04)
			task.wait(0.04)
		end
		-- rings of cracks joining the spokes
		for ring = 2, 4 do
			for k = 1, #tips do
				local a, b = tips[k][ring], tips[(k % #tips) + 1][ring]
				if a and b then rift(a, b, 0.1, 1.3 - ring * 0.1) end
			end
			task.wait(0.05)
		end
		TweenService:Create(u.cc, TweenInfo.new(0.2), { Saturation = -1, Contrast = 0.5 }):Play()
		task.wait(0.6)
		-- the pane breaks: shards of the world fall away, leaving void behind
		IMPACT(22)
		u.flashScreen(0.7)
		TweenService:Create(u.cc, TweenInfo.new(0.3), { Saturation = 0.1, Contrast = 0.25 }):Play()
		sfx('shatter', 1, 0.7); BOOM(1, 1); sfx('holeEnergy', 0.8, 1.2)
		lite(true)
		local hole = fxPart({ Shape = Enum.PartType.Cylinder, Material = Enum.Material.SmoothPlastic, Color = BLACK, Size = Vector3.new(0.2, 1, 1), CFrame = CFrame.lookAt(c, c + look) * CFrame.Angles(0, rad(90), 0) })
		TweenService:Create(hole, TweenInfo.new(0.35, Enum.EasingStyle.Back), { Size = Vector3.new(0.2, 22, 22) }):Play()
		local holeRim = fxPart({ Shape = Enum.PartType.Cylinder, Material = Enum.Material.Neon, Color = MAGENTA, Transparency = 0.4, Size = Vector3.new(0.1, 1.2, 1.2), CFrame = hole.CFrame * CFrame.new(0.05, 0, 0) })
		TweenService:Create(holeRim, TweenInfo.new(0.35, Enum.EasingStyle.Back), { Size = Vector3.new(0.1, 23.5, 23.5) }):Play()
		for i = 1, 30 do
			local x, y = SR:NextNumber(-10, 10), SR:NextNumber(-8, 8)
			local p0 = onPane(x, y)
			local sh = fxPart({ Material = Enum.Material.Glass, Color = PALEV, Transparency = 0.2, Size = Vector3.new(SR:NextNumber(1, 3), SR:NextNumber(1, 3), 0.15), CFrame = CFrame.lookAt(p0, p0 + look) * CFrame.Angles(0, 0, SR:NextNumber(0, 6)) })
			local v = look * SR:NextNumber(6, 16) + Vector3.new(SR:NextNumber(-4, 4), SR:NextNumber(0, 6), SR:NextNumber(-4, 4))
			local t0, T = os.clock(), SR:NextNumber(0.8, 1.2)
			local spin = Vector3.new(SR:NextNumber(-1, 1), SR:NextNumber(-1, 1), SR:NextNumber(-1, 1)).Unit
			task.spawn(function()
				while sh.Parent do
					local t = os.clock() - t0
					if t >= T then break end
					sh.CFrame = CFrame.new(p0 + v * t + Vector3.new(0, -30, 0) * t * t * 0.5) * CFrame.fromAxisAngle(spin, t * 8)
					sh.Transparency = 0.2 + 0.8 * (t / T)
					RunService.Heartbeat:Wait()
				end
				sh:Destroy()
			end)
		end
		motes(c, 70, 26)
		pcall(IMPACTS.nova, ground(c), VIOLET, 5)
		shake(2, 24)
		task.wait(0.9)
		-- the void heals over
		TweenService:Create(hole, TweenInfo.new(0.4, Enum.EasingStyle.Back, Enum.EasingDirection.In), { Size = Vector3.new(0.2, 0.1, 0.1) }):Play()
		TweenService:Create(holeRim, TweenInfo.new(0.4, Enum.EasingStyle.Back, Enum.EasingDirection.In), { Size = Vector3.new(0.1, 0.1, 0.1), Transparency = 1 }):Play()
		Debris:AddItem(hole, 0.45); Debris:AddItem(holeRim, 0.45)
		sfx('holeEnergy', 0.6, 2)
		task.wait(0.8)
	end)
end


-- =====================================================================================================
-- GRAVITY: four more ultimates built around bending gravity, with layered, warped sound
-- =====================================================================================================
-- every part an ultimate makes goes in its bag, so nothing is left behind even if it errors
local function runBag(u, label, body)
	return run(u, label, function()
		local bag = {}
		local function P(props) local p = fxPart(props); bag[#bag + 1] = p; return p end
		local ok, err = pcall(body, P, bag)
		for _, p in ipairs(bag) do pcall(function() if typeof(p) == 'RBXScriptConnection' then p:Disconnect() else p:Destroy() end end) end
		if not ok then error(err, 0) end
	end)
end
-- a rock that lives in a bag; returns a handle with :set(cf) that moves the rock and its rim together
local function bagRock(P, pos, size, rimT)
	local sz = Vector3.new(size * SR:NextNumber(0.7, 1.3), size * SR:NextNumber(0.6, 1), size * SR:NextNumber(0.7, 1.3))
	local cf = CFrame.new(pos) * CFrame.Angles(SR:NextNumber(0, 6), SR:NextNumber(0, 6), SR:NextNumber(0, 6))
	local r = { size = sz }
	r.p = P({ Material = Enum.Material.Slate, Color = C(70, 60, 78):Lerp(C(35, 28, 50), SR:NextNumber()), Size = sz, CFrame = cf })
	r.rim = P({ Material = Enum.Material.Neon, Color = VIOLET, Transparency = rimT or 0.65, Size = sz * 1.1, CFrame = cf })
	r.spin = Vector3.new(SR:NextNumber(-1, 1), SR:NextNumber(-1, 1), SR:NextNumber(-1, 1)).Unit
	function r.set(cf2, scale)
		r.p.CFrame = cf2; r.rim.CFrame = cf2
		if scale then r.p.Size = sz * scale; r.rim.Size = sz * 1.1 * scale end
	end
	function r.fade(t) fadeOut(r.p, t or 0.4, { Size = r.p.Size * 0.3 }); fadeOut(r.rim, t or 0.4) end
	return r
end
-- a flat disc of light spreading out horizontally (a gravity wave)
local function discWave(P, pos, col, r1, life, thick)
	local d = P({ Shape = Enum.PartType.Cylinder, Material = Enum.Material.Neon, Color = col, Transparency = 0.15,
		Size = Vector3.new(thick or 0.6, 2, 2), CFrame = CFrame.new(pos) * CFrame.Angles(0, 0, rad(90)) })
	TweenService:Create(d, TweenInfo.new(life, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Size = Vector3.new(0.05, r1 * 2, r1 * 2), Transparency = 1 }):Play()
	return d
end

-- V. SINGULARITY: a black hole tears open ahead and swallows the ground around it; you crush it in your fist
local function ultSingularity()
	local u = ultBegin({ TintColor = C(210, 185, 255), Saturation = -0.6, Contrast = 0.35, Brightness = -0.1 }); if not u then return false end
	return runBag(u, 'Singularity', function(P, bag)
		local look = u.look
		local c = u.root.Position + look * 30 + Vector3.new(0, 14, 0)
		FOCUS(c)
		CAM('low', 1.1, { ahead = 16 })
		move('VF4 Meteor Slam', 0.9)
		WHOMP(1.2, 0.5)
		task.wait(0.5)
		local stopDrone = DRONE(0.8, 1)
		local core = P({ Shape = Enum.PartType.Ball, Material = Enum.Material.SmoothPlastic, Color = BLACK, Size = Vector3.one * 0.5, CFrame = CFrame.new(c) })
		local glow = P({ Shape = Enum.PartType.Ball, Material = Enum.Material.Neon, Color = VIOLET, Transparency = 0.6, Size = Vector3.one * 0.7, CFrame = CFrame.new(c) })
		local light = Instance.new('PointLight'); light.Color = VIOLET; light.Range = 80; light.Brightness = 5; light.Shadows = false; light.Parent = glow
		local disks = {}
		for i = 1, 4 do
			local r = ringPart(); r.Color = (i % 2 == 0) and PALEV or MAGENTA; r.Transparency = 0.15; r.Parent = FX; bag[#bag + 1] = r
			disks[i] = { p = r, bs = r.Size }
		end
		-- the accretion disk: rubble already circling
		local orbit = {}
		for i = 1, 40 do
			local rr = bagRock(P, c, SR:NextNumber(0.6, 1.8), 0.5)
			orbit[i] = { r = rr, a = SR:NextNumber(0, math.pi * 2), R = SR:NextNumber(14, 26), y = SR:NextNumber(-1.2, 1.2), w = SR:NextNumber(1.2, 2.2) }
		end
		-- big chunks of the ground torn up and dragged in
		local pulled = {}
		CAM('wide', 3.4, { dist = 60, ahead = 18 })
		local t0, lastRip = os.clock(), 0
		while os.clock() - t0 < 2.8 do
			local el = os.clock() - t0
			local e = math.min(1, el / 1)
			local R = 1 + 9 * (1 - (1 - e) ^ 3)
			core.Size = Vector3.one * R; glow.Size = Vector3.one * R * 1.25
			for i, d in ipairs(disks) do
				local rr = R * (1.5 + i * 0.4)
				d.p.Size = Vector3.new(d.bs.X * rr, d.bs.Y * 2.5, d.bs.Z * rr)
				d.p.CFrame = CFrame.new(c) * CFrame.Angles(rad(78 + i * 3), el * (1.5 + i * 0.7), rad(i * 6))
			end
			for _, o in ipairs(orbit) do
				o.a += o.w * 0.033 * (1 + el); o.R = math.max(R * 0.8, o.R - 0.03)
				o.r.set(CFrame.new(c + Vector3.new(math.cos(o.a) * o.R, o.y, math.sin(o.a) * o.R)) * CFrame.fromAxisAngle(o.r.spin, el * 4))
			end
			if el - lastRip > 0.09 and #pulled < 26 then
				lastRip = el
				local a = SR:NextNumber(0, math.pi * 2)
				local from = ground(c + Vector3.new(math.cos(a), 0, math.sin(a)) * SR:NextNumber(25, 70))
				local rr = bagRock(P, from, SR:NextNumber(3, 8), 0.55)
				pulled[#pulled + 1] = { r = rr, from = from, t0 = os.clock(), T = SR:NextNumber(1, 1.6) }
				pcall(IMPACTS.shatter, from, VIOLET, 1.2)
				sfxFx('discHit', 0.35, SR:NextNumber(0.35, 0.5), { distort = 0.4 })
			end
			for i = #pulled, 1, -1 do
				local d = pulled[i]
				local k = (os.clock() - d.t0) / d.T
				if k >= 1 then d.r.p.Transparency = 1; d.r.rim.Transparency = 1; table.remove(pulled, i); motes(c, 6, 10)
				else
					local kk = k * k
					local swirl = CFrame.Angles(0, kk * 4, 0):VectorToWorldSpace(d.from - c)
					d.r.set(CFrame.new(c + swirl * (1 - kk) + Vector3.new(0, math.sin(k * math.pi) * 12, 0)) * CFrame.fromAxisAngle(d.r.spin, k * 9), 1 - kk * 0.8)
				end
			end
			if SR:NextNumber() < 0.08 then sfxFx('holeEnergy', 0.35, SR:NextNumber(0.5, 0.8), { reverb = 3 }) end
			RunService.Heartbeat:Wait()
		end
		-- the crush
		CAM('push', 0.7)
		move('VF1 Jab Cross', 0.5)
		sfxFx('chargeUp', 0.8, 0.7, { slide = 2.2, slideT = 0.5, reverb = 2 })
		task.wait(0.3)
		for _, d in ipairs(disks) do TweenService:Create(d.p, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.In), { Size = d.bs * 0.1 }):Play() end
		TweenService:Create(core, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.In), { Size = Vector3.one * 0.1 }):Play()
		TweenService:Create(glow, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.In), { Size = Vector3.one * 0.1 }):Play()
		for _, o in ipairs(orbit) do TweenService:Create(o.r.p, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { CFrame = CFrame.new(c), Size = Vector3.one * 0.1 }):Play(); o.r.rim.Transparency = 1 end
		stopDrone(0.3)
		TweenService:Create(u.cc, TweenInfo.new(0.35), { Saturation = -1, Brightness = -0.3 }):Play()
		task.wait(0.35)
		-- a beat of silence, then everything comes out sideways
		task.wait(0.25)
		IMPACT(28)
		u.flashScreen(0.8)
		TweenService:Create(u.cc, TweenInfo.new(0.4), { Saturation = 0.1, Brightness = 0 }):Play()
		lite(true)
		BOOM(0.85, 1)
		core.Transparency = 1; glow.Transparency = 1
		for _, d in ipairs(disks) do d.p:Destroy() end
		discWave(P, c, PALEV, 220, 1.2, 1)
		discWave(P, c, VIOLET, 150, 1, 2)
		discWave(P, c, MAGENTA, 90, 0.8, 3)
		pcall(IMPACTS.nova, c, VIOLET, 8)
		flatRing(ground(c) + Vector3.new(0, 0.3, 0), VIOLET, 3, 110, 1.2)
		for k = 1, 16 do
			local a = k / 16 * math.pi * 2
			rift(c, c + Vector3.new(math.cos(a), SR:NextNumber(-0.15, 0.15), math.sin(a)) * SR:NextNumber(20, 34), 0.4, 1.3)
		end
		-- the swallowed rock comes back out as shrapnel
		for i = 1, 30 do
			local rr = bagRock(P, c, SR:NextNumber(1, 3), 0.5)
			local v = Vector3.new(SR:NextNumber(-1, 1), SR:NextNumber(-0.15, 0.25), SR:NextNumber(-1, 1)).Unit * SR:NextNumber(40, 90)
			local t1 = os.clock()
			task.spawn(function()
				while rr.p.Parent and os.clock() - t1 < 1.4 do
					local t = os.clock() - t1
					rr.set(CFrame.new(c + v * t + Vector3.new(0, -40, 0) * t * t * 0.5) * CFrame.fromAxisAngle(rr.spin, t * 10))
					RunService.Heartbeat:Wait()
				end
				if rr.p.Parent then rr.fade(0.3) end
			end)
		end
		motes(c, 90, 34)
		pcall(K.crater, ground(c), VIOLET, 8)
		shake(2.6, 32)
		task.wait(1.7)
	end)
end

-- VI. METEOR CALL: you drag stars out of the sky; they spiral down and crash ahead, the last one huge
local function ultMeteor()
	local u = ultBegin({ TintColor = C(220, 200, 255), Saturation = -0.4, Contrast = 0.3 }); if not u then return false end
	return runBag(u, 'Meteor Call', function(P, bag)
		local look, right = u.look, u.right
		local base = u.ground
		local vortex = base + look * 40 + Vector3.new(0, 170, 0)
		FOCUS(base + look * 40)
		CAM('low', 1.2, { ahead = 20 })
		move('VF3 Rising Uppercut', 0.7)
		sfxFx('holeOpen', 0.9, 0.55, { reverb = 6 })
		task.wait(0.4)
		-- a whirlpool opens in the sky
		local rings = {}
		for i = 1, 4 do
			local r = ringPart(); r.Color = (i % 2 == 0) and MAGENTA or VIOLET; r.Transparency = 0.2; r.Parent = FX; bag[#bag + 1] = r
			rings[i] = { p = r, bs = r.Size }
		end
		local hole = P({ Shape = Enum.PartType.Cylinder, Material = Enum.Material.SmoothPlastic, Color = BLACK, Size = Vector3.new(0.5, 1, 1), CFrame = CFrame.new(vortex) * CFrame.Angles(0, 0, rad(90)) })
		TweenService:Create(hole, TweenInfo.new(0.8, Enum.EasingStyle.Back), { Size = Vector3.new(0.5, 50, 50) }):Play()
		local stopDrone = DRONE(0.7, 0.9)
		CAM('wide', 4.6, { dist = 70, ahead = 24 })
		local skyConn
		local t0 = os.clock()
		skyConn = RunService.Heartbeat:Connect(function()
			local el = os.clock() - t0
			for i, r in ipairs(rings) do
				local rr = 30 + i * 14 + math.sin(el * 2 + i) * 3
				r.p.Size = Vector3.new(r.bs.X * rr, r.bs.Y * 3, r.bs.Z * rr)
				r.p.CFrame = CFrame.new(vortex) * CFrame.Angles(0, el * (0.8 + i * 0.4) * (i % 2 == 0 and -1 or 1), rad(i * 3))
			end
		end)
		bag[#bag + 1] = skyConn
		task.wait(0.6)
		-- the meteors: spiral down to points ahead in a fan
		local function meteor(target, size, T, final)
			local start = vortex + Vector3.new(SR:NextNumber(-20, 20), 0, SR:NextNumber(-20, 20))
			local ball = P({ Shape = Enum.PartType.Ball, Material = Enum.Material.Slate, Color = C(50, 40, 60), Size = Vector3.one * size, CFrame = CFrame.new(start) })
			local fire = P({ Shape = Enum.PartType.Ball, Material = Enum.Material.Neon, Color = final and PALEV or VIOLET, Transparency = 0.45, Size = Vector3.one * size * 1.3, CFrame = CFrame.new(start) })
			local L = Instance.new('PointLight'); L.Color = VIOLET; L.Range = size * 4; L.Brightness = 3; L.Shadows = false; L.Parent = fire
			sfxFx('soar', 0.5, final and 0.5 or SR:NextNumber(0.8, 1.1), { slide = 0.4, slideT = T })
			local tt0, lastTrail = os.clock(), 0
			local spinA = SR:NextNumber(0, math.pi * 2)
			while os.clock() - tt0 < T do
				local k = (os.clock() - tt0) / T
				local kk = k * k
				local swirl = Vector3.new(math.cos(spinA + k * 7), 0, math.sin(spinA + k * 7)) * (1 - k) * 34
				local pos = start:Lerp(target, kk) + swirl
				ball.CFrame = CFrame.new(pos) * CFrame.Angles(k * 9, k * 6, 0); fire.CFrame = CFrame.new(pos)
				if os.clock() - lastTrail > 0.035 then
					lastTrail = os.clock()
					local tr = fxPart({ Shape = Enum.PartType.Ball, Material = Enum.Material.Neon, Color = MAGENTA, Transparency = 0.4, Size = Vector3.one * size * 0.9, CFrame = CFrame.new(pos) })
					fadeOut(tr, 0.45, { Size = Vector3.one * 0.2 })
				end
				RunService.Heartbeat:Wait()
			end
			ball:Destroy(); fire:Destroy()
			local g = ground(target)
			if final then
				IMPACT(30)
				u.flashScreen(0.8)
				lite(true)
				BOOM(0.7, 1.1)
				pcall(IMPACTS.nova, g, VIOLET, 9)
				pcall(K.crater, g, VIOLET, 12)
				pcall(K.fissures, g, MAGENTA, 12, 50, 3)
				flatRing(g + Vector3.new(0, 0.3, 0), VIOLET, 4, 140, 1.3)
				discWave(P, g + Vector3.new(0, 2, 0), PALEV, 160, 1.1, 1)
				voidPop(g + Vector3.new(0, 4, 0), 22, 1)
				for i = 1, 24 do
					local rr = bagRock(P, g + Vector3.new(0, 2, 0), SR:NextNumber(1.5, 4), 0.6)
					local v = Vector3.new(SR:NextNumber(-1, 1), SR:NextNumber(0.6, 1.4), SR:NextNumber(-1, 1)).Unit * SR:NextNumber(30, 70)
					local t1 = os.clock()
					task.spawn(function()
						while rr.p.Parent and os.clock() - t1 < 1.8 do
							local t = os.clock() - t1
							rr.set(CFrame.new(g + v * t + Vector3.new(0, -60, 0) * t * t * 0.5) * CFrame.fromAxisAngle(rr.spin, t * 8))
							RunService.Heartbeat:Wait()
						end
						if rr.p.Parent then rr.fade(0.3) end
					end)
				end
				motes(g + Vector3.new(0, 4, 0), 90, 34)
				shake(2.8, 34)
			else
				pcall(K.crater, g, VIOLET, size * 0.9)
				pcall(IMPACTS.shockwave, g, VIOLET, size * 0.6)
				flatRing(g + Vector3.new(0, 0.3, 0), MAGENTA, 1, size * 6, 0.6)
				voidPop(g + Vector3.new(0, 1.5, 0), size * 1.6, 0.5)
				motes(g + Vector3.new(0, 2, 0), 18, 20)
				sfxFx('bigBoom', 0.55, SR:NextNumber(0.6, 0.8), { distort = 0.35, reverb = 3 })
				sfx('shatter', 0.35, SR:NextNumber(0.5, 0.7), 0)
				shake(1, 10)
			end
		end
		for i = 1, 9 do
			local target = ground(base + look * SR:NextNumber(25, 75) + right * SR:NextNumber(-30, 30))
			task.spawn(meteor, target, SR:NextNumber(3, 5.5), SR:NextNumber(0.9, 1.3), false)
			task.wait(0.17)
		end
		task.wait(0.9)
		-- the last one: you pull it down with both fists
		CAM('sky', 1.6, { dist = 50 })
		move('VF4 Meteor Slam', 0.9)
		sfxFx('chargeUp', 0.9, 0.5, { slide = 1.4, slideT = 1.2, reverb = 4 })
		meteor(ground(base + look * 48), 24, 1.5, true)
		skyConn:Disconnect()
		stopDrone(0.6)
		for _, r in ipairs(rings) do fadeOut(r.p, 0.6) end
		TweenService:Create(hole, TweenInfo.new(0.6, Enum.EasingStyle.Back, Enum.EasingDirection.In), { Size = Vector3.new(0.5, 0.1, 0.1) }):Play()
		task.wait(1.8)
	end)
end

-- VII. ORBITAL CRUSH: the ground rises into rings that orbit you; you throw them all into one point and it implodes
local function ultOrbital()
	local u = ultBegin(); if not u then return false end
	return runBag(u, 'Orbital Crush', function(P, bag)
		local look = u.look
		local root = u.root
		CAM('orbit', 3, { dist = 30, h = 6, speed = 0.9 })
		move('VF2 Spinning Backfist', 0.7)
		WHOMP(1, 0.35)
		voidPop(u.ground + Vector3.new(0, 0.5, 0), 8, 0.6)
		flatRing(u.ground + Vector3.new(0, 0.3, 0), VIOLET, 1, 50, 1)
		local stopDrone = DRONE(0.9, 1)
		local rocks = {}
		local RINGS = { { R = 9, tilt = rad(20), w = 2.6 }, { R = 14, tilt = rad(-35), w = -2 }, { R = 20, tilt = rad(60), w = 1.5 } }
		for i = 1, 36 do
			local ring = RINGS[(i - 1) % 3 + 1]
			local a = SR:NextNumber(0, math.pi * 2)
			local from = ground(root.Position + Vector3.new(math.cos(a), 0, math.sin(a)) * SR:NextNumber(10, 30))
			local rr = bagRock(P, from, SR:NextNumber(1.6, 3.6), 0.55)
			rocks[i] = { r = rr, ring = ring, a = a, from = from, rise = SR:NextNumber(0, 0.6) }
			pcall(IMPACTS.shatter, from, VIOLET, 0.8)
		end
		local t0 = os.clock()
		local pitch = 0.9
		local snd = sfxFx('orbEnergy', 0.6, 0.6, { reverb = 4, slide = 1.8, slideT = 2.6 })
		while os.clock() - t0 < 2.6 do
			local el = os.clock() - t0
			local c = root.Position + Vector3.new(0, 2, 0)
			for _, o in ipairs(rocks) do
				o.a += o.ring.w * 0.03 * (1 + el * 0.8)
				local p = c + CFrame.Angles(o.ring.tilt, 0, o.ring.tilt * 0.5):VectorToWorldSpace(Vector3.new(math.cos(o.a), 0, math.sin(o.a)) * o.ring.R)
				local k = math.clamp((el - o.rise) / 0.6, 0, 1)
				k = 1 - (1 - k) ^ 3
				o.r.set(CFrame.new(o.from:Lerp(p, k)) * CFrame.fromAxisAngle(o.r.spin, el * 5))
			end
			if SR:NextNumber() < 0.06 then sfx('windRush', 0.3, SR:NextNumber(1.3, 1.8), 0.1) end
			RunService.Heartbeat:Wait()
		end
		-- the throw: every rock into one point ahead
		local P0 = root.Position + look * 32 + Vector3.new(0, 6, 0)
		FOCUS(P0)
		CAM('push', 0.6)
		move('VF1 Jab Cross', 0.45)
		task.wait(0.22)
		sfx('swoosh', 1, 0.6); sfxFx('rubShoot', 0.8, 0.6, { echo = 0.15 })
		for _, o in ipairs(rocks) do
			local stop = P0 + Vector3.new(SR:NextNumber(-1, 1), SR:NextNumber(-1, 1), SR:NextNumber(-1, 1)).Unit * SR:NextNumber(2.5, 5)
			TweenService:Create(o.r.p, TweenInfo.new(SR:NextNumber(0.25, 0.4), Enum.EasingStyle.Quad, Enum.EasingDirection.In), { CFrame = CFrame.new(stop) }):Play()
			TweenService:Create(o.r.rim, TweenInfo.new(0.3), { CFrame = CFrame.new(stop), Transparency = 1 }):Play()
		end
		task.wait(0.4)
		-- a ball of rock, crushed smaller and smaller
		CAM('wide', 2.6, { dist = 40, ahead = 20 })
		sfx('bang', 0.9, 0.6)
		shake(1, 10)
		local glow = P({ Shape = Enum.PartType.Ball, Material = Enum.Material.Neon, Color = MAGENTA, Transparency = 0.6, Size = Vector3.one * 12, CFrame = CFrame.new(P0) })
		sfxFx('holeEnergy', 0.8, 0.5, { slide = 2.4, slideT = 0.8, distort = 0.3 })
		for _, o in ipairs(rocks) do TweenService:Create(o.r.p, TweenInfo.new(0.8, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { CFrame = CFrame.new(P0), Size = o.r.size * 0.25 }):Play() end
		TweenService:Create(glow, TweenInfo.new(0.8, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Size = Vector3.one * 1, Transparency = 0.1, Color = PALEV }):Play()
		stopDrone(0.8)
		TweenService:Create(u.cc, TweenInfo.new(0.8), { Saturation = -1, Contrast = 0.5 }):Play()
		task.wait(0.85)
		-- implosion
		IMPACT(26)
		u.flashScreen(0.8)
		TweenService:Create(u.cc, TweenInfo.new(0.3), { Saturation = 0.1, Contrast = 0.25 }):Play()
		lite(true)
		BOOM(1.1, 1)
		for _, o in ipairs(rocks) do o.r.p.Transparency = 1 end
		glow.Transparency = 1
		voidPop(P0, 20, 1)
		pcall(IMPACTS.nova, P0, VIOLET, 7)
		discWave(P, P0, PALEV, 120, 1, 1)
		flatRing(ground(P0) + Vector3.new(0, 0.3, 0), VIOLET, 3, 90, 1.1)
		for k = 1, 14 do
			local d = Vector3.new(SR:NextNumber(-1, 1), SR:NextNumber(-1, 1), SR:NextNumber(-1, 1)).Unit
			rift(P0, P0 + d * SR:NextNumber(12, 24), 0.35, 1.2)
		end
		pcall(K.crater, ground(P0), VIOLET, 9)
		motes(P0, 90, 32)
		shake(2.4, 30)
		task.wait(1.6)
	end)
end

-- VIII. PLANET DROP: you tear a whole planet of rock out of the ground ahead, lift it into the sky, and slam it down
local function ultPlanet()
	local u = ultBegin({ TintColor = C(215, 195, 255), Saturation = -0.5, Contrast = 0.35, Brightness = -0.05 }); if not u then return false end
	return runBag(u, 'Planet Drop', function(P, bag)
		local look = u.look
		local g = ground(u.root.Position + look * 50)
		local up = g + Vector3.new(0, 70, 0)
		FOCUS(g + Vector3.new(0, 30, 0))
		CAM('low', 1.4, { ahead = 24 })
		move('VF3 Rising Uppercut', 0.8)
		pcall(K.fissures, g, MAGENTA, 10, 40, 3)
		flatRing(g + Vector3.new(0, 0.3, 0), VIOLET, 1, 60, 1.2)
		sfxFx('crackSkill', 0.9, 0.6, { reverb = 4 })
		sfxFx('bigBoom', 0.6, 0.4, { distort = 0.5, reverb = 5 })
		shake(1.4, 30)
		local stopDrone = DRONE(0.6, 1.1)
		-- the planet rises out of the ground
		local planet = P({ Shape = Enum.PartType.Ball, Material = Enum.Material.Slate, Color = C(60, 50, 70), Size = Vector3.one * 4, CFrame = CFrame.new(g) })
		local rim = P({ Shape = Enum.PartType.Ball, Material = Enum.Material.Neon, Color = VIOLET, Transparency = 0.7, Size = Vector3.one * 4.6, CFrame = CFrame.new(g) })
		local L = Instance.new('PointLight'); L.Color = VIOLET; L.Range = 90; L.Brightness = 4; L.Shadows = false; L.Parent = rim
		local belts = {}
		for i = 1, 3 do
			local r = ringPart(); r.Color = (i == 2) and PALEV or MAGENTA; r.Transparency = 0.2; r.Parent = FX; bag[#bag + 1] = r
			belts[i] = { p = r, bs = r.Size }
		end
		local feed = {}
		CAM('wide', 3.4, { dist = 80, ahead = 30 })
		local t0, lastRip = os.clock(), 0
		while os.clock() - t0 < 2.6 do
			local el = os.clock() - t0
			local k = math.min(1, el / 2.2)
			local ke = 1 - (1 - k) ^ 2
			local R = 4 + 32 * ke
			local pos = g:Lerp(up, ke)
			local cf = CFrame.new(pos) * CFrame.Angles(el * 0.5, el * 0.8, 0)
			planet.Size = Vector3.one * R; planet.CFrame = cf
			rim.Size = Vector3.one * R * 1.06; rim.CFrame = cf
			for i, b in ipairs(belts) do
				local rr = R * (0.85 + i * 0.22)
				b.p.Size = Vector3.new(b.bs.X * rr, b.bs.Y * 3, b.bs.Z * rr)
				b.p.CFrame = CFrame.new(pos) * CFrame.Angles(rad(70 + i * 8), el * (1 + i * 0.5), rad(i * 10))
			end
			-- the ground around it is torn up and drawn into it
			if el - lastRip > 0.07 and el < 2.2 then
				lastRip = el
				local a = SR:NextNumber(0, math.pi * 2)
				local from = ground(g + Vector3.new(math.cos(a), 0, math.sin(a)) * SR:NextNumber(20, 60))
				feed[#feed + 1] = { r = bagRock(P, from, SR:NextNumber(2, 5), 0.6), from = from, t0 = os.clock(), T = SR:NextNumber(0.6, 1) }
				if SR:NextNumber() < 0.4 then sfxFx('discHit', 0.3, SR:NextNumber(0.3, 0.45), { distort = 0.4 }) end
			end
			for i = #feed, 1, -1 do
				local d = feed[i]
				local kk = (os.clock() - d.t0) / d.T
				if kk >= 1 then d.r.p.Transparency = 1; d.r.rim.Transparency = 1; table.remove(feed, i)
				else d.r.set(CFrame.new(d.from:Lerp(pos, kk * kk)) * CFrame.fromAxisAngle(d.r.spin, kk * 8), 1 - kk * 0.6) end
			end
			RunService.Heartbeat:Wait()
		end
		for _, d in ipairs(feed) do d.r.p.Transparency = 1; d.r.rim.Transparency = 1 end
		-- hang ... the world goes quiet
		TweenService:Create(u.cc, TweenInfo.new(0.3), { Saturation = -1 }):Play()
		stopDrone(0.4)
		sfxFx('holeEnergy', 0.6, 0.4, { reverb = 6 })
		task.wait(0.6)
		-- the slam
		CAM('low', 1.4, { ahead = 30 })
		move('VF4 Meteor Slam', 0.7)
		task.wait(0.3)
		sfxFx('windRush', 1, 0.5, { slide = 1.2, slideT = 0.4 })
		local landCF = CFrame.new(g + Vector3.new(0, 10, 0))
		TweenService:Create(planet, TweenInfo.new(0.4, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { CFrame = landCF }):Play()
		TweenService:Create(rim, TweenInfo.new(0.4, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { CFrame = landCF }):Play()
		for _, b in ipairs(belts) do fadeOut(b.p, 0.4) end
		task.wait(0.4)
		IMPACT(34)
		u.flashScreen(0.9)
		TweenService:Create(u.cc, TweenInfo.new(0.3), { Saturation = 0.1 }):Play()
		lite(true)
		BOOM(0.6, 1.2)
		sfxFx('nuke', 0.6, 0.45, { reverb = 8, distort = 0.3 })
		pcall(K.crater, g, VIOLET, 16)
		pcall(IMPACTS.nova, g, VIOLET, 10)
		pcall(K.fissures, g, MAGENTA, 16, 80, 4)
		flatRing(g + Vector3.new(0, 0.3, 0), VIOLET, 6, 180, 1.4)
		flatRing(g + Vector3.new(0, 0.5, 0), PALEV, 4, 120, 1.1, 0.2)
		discWave(P, g + Vector3.new(0, 3, 0), PALEV, 200, 1.2, 1.5)
		for i = 1, 36 do
			local rr = bagRock(P, g + Vector3.new(0, 4, 0), SR:NextNumber(2, 5), 0.6)
			local v = Vector3.new(SR:NextNumber(-1, 1), SR:NextNumber(0.4, 1.2), SR:NextNumber(-1, 1)).Unit * SR:NextNumber(40, 90)
			local t1 = os.clock()
			task.spawn(function()
				while rr.p.Parent and os.clock() - t1 < 2 do
					local t = os.clock() - t1
					rr.set(CFrame.new(g + v * t + Vector3.new(0, -60, 0) * t * t * 0.5) * CFrame.fromAxisAngle(rr.spin, t * 8))
					RunService.Heartbeat:Wait()
				end
				if rr.p.Parent then rr.fade(0.3) end
			end)
		end
		motes(g + Vector3.new(0, 6, 0), 100, 36)
		shake(3.2, 40)
		-- the planet sinks into the ground it came from
		TweenService:Create(planet, TweenInfo.new(1.6, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { CFrame = CFrame.new(g - Vector3.new(0, 30, 0)), Size = Vector3.one * 20 }):Play()
		fadeOut(rim, 0.8)
		task.wait(2)
	end)
end

local ULTS = {
	{ name = 'Event Horizon', fn = ultHorizon },
	{ name = 'Void Rush', fn = ultRush },
	{ name = 'Gravity Collapse', fn = ultCollapse },
	{ name = 'Reality Fracture', fn = ultFracture },
	{ name = 'Singularity', fn = ultSingularity },
	{ name = 'Meteor Call', fn = ultMeteor },
	{ name = 'Orbital Crush', fn = ultOrbital },
	{ name = 'Planet Drop', fn = ultPlanet },
}
local lastPick
local function ultimate(force)
	if G.MFVoidUltimate then return false end
	local pick
	if force then pick = ULTS[force] else repeat pick = ULTS[SR:NextInteger(1, #ULTS)] until pick ~= lastPick end
	if not pick then return false end
	lastPick = pick
	local ok, res = pcall(pick.fn)
	if not ok then warn('[MeshForge] voidrend ultimate ' .. pick.name .. ': ' .. tostring(res)) return false end
	return res
end
S.voidUltimates = ULTS
S.voidUltimate = function(force)
	if not equipped() then pcall(M.equip, NAME) end
	local t = os.clock()
	while not equipped() and os.clock() - t < 6 do task.wait(0.1) end
	return ultimate(force)
end

-- =====================================================================================================
-- hooking the swing events (chained after the other weapons)
-- =====================================================================================================
local EV = S.events
S._voidOrig = S._voidOrig or { slash = EV.slash, spinring = EV.spinring, burst = EV.burst, ghost = EV.ghost, shock = EV.shock, thrust = EV.thrust }
local O = S._voidOrig
local function onHit(root, kind)
	if not G.MFVoidUltimate and (G.MFVoidMass or 0) >= MASS_MAX and G.MFVoidAutoUlt ~= false then
		task.spawn(ultimate)
		return
	end
	local where, n = nil, 1
	if kind == 'slash' then where = slashFx(root)
	elseif kind == 'spinring' then where = spinFx(root)
	elseif kind == 'burst' then where = burstFx(root)
	elseif kind == 'shock' then where = shockFx(root); n = 2
	elseif kind == 'thrust' then where = punchFx(root)
	end
	if where then addMass(n) end
end
for _, kind in ipairs({ 'slash', 'spinring', 'burst', 'shock', 'thrust' }) do
	EV[kind] = function(root)
		if G.MeshForgeDesign == NAME then
			local ok, err = pcall(onHit, root, kind)
			if not ok then warn('[MeshForge] voidrend ' .. kind .. ': ' .. tostring(err)) end
			return
		end
		if O[kind] then return O[kind](root) end
	end
end
EV.ghost = function(root)
	if O.ghost then pcall(O.ghost, root) end
	if G.MeshForgeDesign == NAME then motes(root.Position + Vector3.new(0, 1, 0), 8, 6) end
end

print('[MeshForge] Voidrend Gauntlets ready: mass + ' .. #ULTS .. ' ultimates, Void Fist moveset')
return true
