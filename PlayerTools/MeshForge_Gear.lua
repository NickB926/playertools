-- MeshForge: Gearbreaker, the clockwork war hammer.
-- A steam-driven maul: an iron drum hub with a clock face on each side and a brass gear spinning around
-- its rim, piston arms out to two brass striking heads with glowing vents, a steam whistle on top, a copper
-- steam pipe with a pressure gauge running down the haft, counter-turning gears under the head, a leather
-- grip and a pocket-watch pommel.
-- Every hit builds Pressure (a clock ring behind you ticks toward twelve); at twelve the next swing
-- unleashes one of its ultimates.
local G = getgenv()
local M = G.MeshForge
local S = G.MFSwing
assert(M and M.customs and M.newBuilder, 'load MeshForge.lua + MeshForge_Customs.lua first')
assert(S and S.orreryKit, 'load MeshForge_Orrery.lua first (Gearbreaker uses its effects kit)')
local K = S.orreryKit
local RunService = game:GetService('RunService')
local TweenService = game:GetService('TweenService')
local Debris = game:GetService('Debris')
local Lighting = game:GetService('Lighting')
local lp = game:GetService('Players').LocalPlayer

local NAME = 'Gearbreaker'
local function C(r, g, b) return Color3.fromRGB(r, g, b) end
local function V(x, y, z) return Vector3.new(x, y, z or 0) end
local function NS(a, b) return NumberSequence.new({ NumberSequenceKeypoint.new(0, a), NumberSequenceKeypoint.new(1, b) }) end
local rad = math.rad
local sphere = M.shapes.sphere
local TEX_SPARK = 'rbxasset://textures/particles/sparkles_main.dds'
local TEX_SMOKE = 'rbxasset://textures/particles/smoke_main.dds'
local SR = Random.new()

-- palette
local BRASS, BRASS2, COPPER = C(212, 165, 72), C(158, 112, 44), C(190, 102, 56)
local IRON, IRON2, STEEL = C(46, 44, 50), C(80, 76, 84), C(170, 172, 180)
local AMBER, HOT, IVORY = C(255, 160, 50), C(255, 225, 150), C(236, 226, 200)
local STEAM = C(235, 235, 240)
local FLAT = CFrame.Angles(rad(90), 0, 0) -- horizontal shapes -> the head's XY plane (spin about Z)

-- a gear lying flat (normal +Y) centred on c
local function gear(b, c, R, teeth, depth, th, col)
	local function ring(y)
		local t = {}
		for k = 0, teeth - 1 do
			local s = math.pi * 2 / teeth
			local a0 = k * s
			for _, q in ipairs({ { 0, R - depth }, { 0.15, R }, { 0.45, R }, { 0.6, R - depth } }) do
				local a = a0 + q[1] * s
				t[#t + 1] = Vector3.new(c.X + math.cos(a) * q[2], y, c.Z + math.sin(a) * q[2])
			end
		end
		return t
	end
	b:loft({ ring(c.Y - th / 2), ring(c.Y + th / 2) }, { col, col }, true, true)
end

-- =====================================================================================================
-- the model (grip at the origin, haft up +Y; the head runs along X with its clock faces toward ±Z)
-- =====================================================================================================
local HY = 6.45
M.themes[NAME] = ColorSequence.new({ ColorSequenceKeypoint.new(0, HOT), ColorSequenceKeypoint.new(0.45, BRASS), ColorSequenceKeypoint.new(1, COPPER) })
M.customs[NAME] = function()
	local list = {}
	local function addB(b) list[#list + 1] = b return b end
	local iron = addB(M.newBuilder(Enum.Material.Metal))
	local brass = addB(M.newBuilder(Enum.Material.Metal))
	local leather = addB(M.newBuilder(Enum.Material.Fabric))
	local face = addB(M.newBuilder(Enum.Material.SmoothPlastic))
	local glow = addB(M.newBuilder(Enum.Material.Neon))
	glow.fx = { light = AMBER, range = 11, brightness = 1.5, particles = {
		-- sparks spitting from the vents
		{ color = ColorSequence.new(HOT, AMBER), rate = 7, life = NumberRange.new(0.3, 0.6), speed = NumberRange.new(1, 3), size = NS(0.07, 0), texture = TEX_SPARK, accel = Vector3.new(0, -14, 0) },
	} }
	local steam = addB(M.newBuilder(Enum.Material.Neon))
	steam.fx = { particles = {
		{ color = ColorSequence.new(STEAM, C(190, 190, 200)), rate = 9, life = NumberRange.new(0.9, 1.5), speed = NumberRange.new(0.6, 1.4), size = NS(0.35, 1.3), texture = TEX_SMOKE, transparency = NS(0.6, 1), accel = Vector3.new(0, 2, 0) },
	} }

	-- ---------- hub: an iron drum with a clock face on each side ----------
	local HR, HZ = 0.62, 0.32
	iron:tube({ V(0, HY, -HZ), V(0, HY, HZ) }, HR, IRON, { seg = 24, sub = 1 })
	for _, sz in ipairs({ 1, -1 }) do
		-- brass bezel
		local bez = {}
		for i = 0, 40 do local a = i / 40 * math.pi * 2; bez[#bez + 1] = V(math.cos(a) * (HR - 0.02), HY + math.sin(a) * (HR - 0.02), sz * (HZ + 0.01)) end
		brass:tube(bez, 0.05, BRASS, { seg = 5, sub = 1 })
		-- the dial
		face:tube({ V(0, HY, sz * HZ), V(0, HY, sz * (HZ + 0.012)) }, HR - 0.07, IVORY, { seg = 24, sub = 1 })
		local fz = sz * (HZ + 0.016)
		local ring = {}
		for i = 0, 40 do local a = i / 40 * math.pi * 2; ring[#ring + 1] = V(math.cos(a) * 0.47, HY + math.sin(a) * 0.47, fz) end
		glow:tube(ring, 0.008, AMBER, { seg = 3, sub = 1 })
		for k = 0, 11 do
			local a = k / 12 * math.pi * 2
			local major = k % 3 == 0
			local r0, r1 = major and 0.33 or 0.38, 0.45
			iron:tube({ V(math.cos(a) * r0, HY + math.sin(a) * r0, fz), V(math.cos(a) * r1, HY + math.sin(a) * r1, fz) }, major and 0.018 or 0.01, IRON, { seg = 3, sub = 1 })
		end
		-- hands at ten past ten, a brass cap, and a glowing second hand
		local function hand(a, len, w, col, b) b:tube({ V(0, HY, fz + sz * 0.004), V(math.cos(a) * len, HY + math.sin(a) * len, fz + sz * 0.004) }, { { 0, w }, { 1, w * 0.35 } }, col, { seg = 3, sub = 1 }) end
		hand(rad(150), 0.26, 0.026, IRON, iron)
		hand(rad(30), 0.38, 0.018, IRON, iron)
		hand(rad(-70), 0.42, 0.007, AMBER, glow)
		brass:tube({ V(0, HY, fz), V(0, HY, fz + sz * 0.03) }, 0.04, BRASS, { seg = 8, sub = 1 })
		-- rivets around the drum
		for k = 0, 11 do
			local a = (k + 0.5) / 12 * math.pi * 2
			sphere(brass, V(math.cos(a) * (HR + 0.005), HY + math.sin(a) * (HR + 0.005), sz * (HZ - 0.08)), 0.03, BRASS2, 4, 5)
		end
	end

	-- ---------- piston arms + striking heads ----------
	for _, s in ipairs({ 1, -1 }) do
		iron:tube({ V(s * 0.5, HY), V(s * 1.28, HY) }, 0.33, IRON2, { seg = 16, sub = 1 })
		for _, x in ipairs({ 0.72, 1.18 }) do brass:tube({ V(s * (x - 0.05), HY), V(s * (x + 0.05), HY) }, 0.355, BRASS, { seg = 16, sub = 1 }) end
		-- piston rods above and below
		for _, dy in ipairs({ 0.42, -0.42 }) do
			brass:tube({ V(s * 0.45, HY + dy, 0), V(s * 0.62, HY + dy, 0) }, 0.085, BRASS2, { seg = 8, sub = 1 })
			iron:tube({ V(s * 0.6, HY + dy, 0), V(s * 1.32, HY + dy, 0) }, 0.05, STEEL, { seg = 8, sub = 1 })
		end
		-- the striking head
		brass:tube({ V(s * 1.26, HY), V(s * 1.42, HY), V(s * 1.62, HY), V(s * 1.76, HY) }, { { 0, 0.44 }, { 0.3, 0.54 }, { 0.8, 0.54 }, { 1, 0.5 } }, { { 0, BRASS2 }, { 0.5, BRASS }, { 1, BRASS2 } }, { seg = 20, sub = 2 })
		iron:tube({ V(s * 1.75, HY), V(s * 1.8, HY) }, 0.47, IRON, { seg = 20, sub = 1 })
		local vent = {}
		for i = 0, 40 do local a = i / 40 * math.pi * 2; vent[#vent + 1] = V(s * 1.805, HY + math.cos(a) * 0.3, math.sin(a) * 0.3) end
		glow:tube(vent, 0.035, AMBER, { seg = 4, sub = 1 })
		glow:tube({ V(s * 1.8, HY), V(s * 1.82, HY) }, 0.12, HOT, { seg = 10, sub = 1 })
		steam:tube({ V(s * 1.81, HY), V(s * 1.83, HY) }, 0.06, AMBER, { seg = 6, sub = 1 })
		for k = 0, 7 do
			local a = k / 8 * math.pi * 2
			sphere(brass, V(s * 1.805, HY + math.cos(a) * 0.4, math.sin(a) * 0.4), 0.035, BRASS2, 4, 5)
		end
		-- glowing heat bands
		for _, x in ipairs({ 1.4, 1.62 }) do
			local band = {}
			for i = 0, 40 do local a = i / 40 * math.pi * 2; band[#band + 1] = V(s * x, HY + math.cos(a) * 0.545, math.sin(a) * 0.545) end
			glow:tube(band, 0.014, AMBER, { seg = 3, sub = 1 })
		end
	end

	-- ---------- the steam whistle on top ----------
	brass:tube({ V(0, HY + HR - 0.05), V(0, HY + HR + 0.35), V(0, HY + HR + 0.5) }, { { 0, 0.1 }, { 0.6, 0.08 }, { 1, 0.13 } }, BRASS, { seg = 10, sub = 2 })
	glow:tube({ V(0, HY + HR + 0.49), V(0, HY + HR + 0.51) }, 0.08, HOT, { seg = 8, sub = 1 })
	steam:tube({ V(0, HY + HR + 0.52), V(0, HY + HR + 0.56) }, 0.05, AMBER, { seg = 6, sub = 1 })
	for _, s in ipairs({ 1, -1 }) do iron:tube({ V(s * 0.16, HY + HR + 0.1), V(s * 0.16, HY + HR + 0.3) }, 0.03, STEEL, { seg = 6, sub = 1 }) end

	-- ---------- the gear turning around the rim of the drum ----------
	local rim = addB(M.newBuilder(Enum.Material.Metal)); rim.anim = 'spin'; rim.speed = 0.9; rim.tilt = FLAT
	gear(rim, V(0, HY, 0), 0.8, 20, 0.12, 0.1, BRASS)

	-- ---------- haft ----------
	local TOP = HY - HR + 0.05
	iron:tube({ V(0, -1.55), V(0, 2), V(0, TOP) }, { { 0, 0.1 }, { 1, 0.11 } }, { { 0, IRON }, { 1, IRON2 } }, { seg = 10, sub = 2 })
	for _, y in ipairs({ 1.95, 3.15, 4.35 }) do
		brass:tube({ V(0, y - 0.06), V(0, y + 0.06) }, 0.125, BRASS, { seg = 10, sub = 1 })
		for k = 0, 3 do local a = k / 4 * math.pi * 2; sphere(brass, V(math.cos(a) * 0.128, y, math.sin(a) * 0.128), 0.022, BRASS2, 4, 5) end
	end
	-- counter-turning gears under the head
	local g1 = addB(M.newBuilder(Enum.Material.Metal)); g1.anim = 'spin'; g1.speed = 1.6
	gear(g1, V(0, 5.42, 0), 0.34, 12, 0.08, 0.08, BRASS)
	local g2 = addB(M.newBuilder(Enum.Material.Metal)); g2.anim = 'spin'; g2.speed = -2.4
	gear(g2, V(0, 5.2, 0), 0.24, 9, 0.06, 0.07, COPPER)
	brass:tube({ V(0, 5.08), V(0, 5.56) }, 0.12, BRASS2, { seg = 10, sub = 1 })
	-- the copper steam pipe with brackets, ending in a pressure gauge
	local PX = 0.19
	brass:tube({ V(PX, 1.5), V(PX, 4.9), V(PX * 0.9, 5.3), V(0.38, TOP + 0.05) }, 0.035, COPPER, { seg = 6, sub = 3 })
	for _, y in ipairs({ 1.7, 2.9, 4.1 }) do iron:tube({ V(0.09, y), V(PX, y) }, 0.025, STEEL, { seg = 5, sub = 1 }) end
	do
		local gy = 2.45
		brass:tube({ V(PX, gy, -0.05), V(PX, gy, 0.07) }, 0.16, BRASS, { seg = 16, sub = 1 })
		face:tube({ V(PX, gy, 0.07), V(PX, gy, 0.075) }, 0.135, IVORY, { seg = 16, sub = 1 })
		for k = 0, 6 do
			local a = rad(210 - k * 40)
			iron:tube({ V(PX + math.cos(a) * 0.09, gy + math.sin(a) * 0.09, 0.078), V(PX + math.cos(a) * 0.12, gy + math.sin(a) * 0.12, 0.078) }, 0.006, (k >= 5) and C(200, 40, 30) or IRON, { seg = 3, sub = 1 })
		end
		glow:tube({ V(PX, gy, 0.082), V(PX + math.cos(rad(25)) * 0.11, gy + math.sin(rad(25)) * 0.11, 0.082) }, { { 0, 0.012 }, { 1, 0.004 } }, AMBER, { seg = 3, sub = 1 })
	end

	-- ---------- grip ----------
	local GT, GB = 1.3, -1.0
	leather:tube({ V(0, GT), V(0, GB) }, 0.112, C(78, 48, 30), { seg = 10, d = 1 })
	for i = 0, 13 do
		local y = GT - 0.08 - i * (GT - GB - 0.16) / 13
		leather:tube({ V(0, y - 0.02), V(0, y + 0.02) }, 0.118, C(58, 34, 20), { seg = 10, sub = 1 })
	end
	for _, y in ipairs({ GT, GB }) do brass:tube({ V(0, y - 0.05), V(0, y + 0.05) }, 0.13, BRASS, { seg = 10, sub = 1 }) end
	-- pocket-watch pommel
	iron:tube({ V(0, GB - 0.05), V(0, -1.6) }, 0.1, IRON2, { seg = 10, sub = 1 })
	sphere(brass, V(0, -1.82), 0.2, BRASS, 10, 12)
	face:tube({ V(0, -1.82, 0.16), V(0, -1.82, 0.185) }, 0.13, IVORY, { seg = 14, sub = 1 })
	for k = 0, 11 do
		local a = k / 12 * math.pi * 2
		iron:tube({ V(math.cos(a) * 0.09, -1.82 + math.sin(a) * 0.09, 0.188), V(math.cos(a) * 0.115, -1.82 + math.sin(a) * 0.115, 0.188) }, 0.006, IRON, { seg = 3, sub = 1 })
	end
	glow:tube({ V(0, -1.82, 0.19), V(0.07, -1.77, 0.19) }, 0.008, AMBER, { seg = 3, sub = 1 })
	brass:tube({ V(0, -1.6), V(0, -1.66) }, 0.06, BRASS2, { seg = 8, sub = 1 })
	glow:gem(V(0, -2.04, 0), 0.06, 0.06, 0.06, AMBER)
	-- a little watch chain
	local chain = {}
	for i = 0, 10 do local tt = i / 10; chain[#chain + 1] = V(0.17 * math.sin(tt * math.pi) + tt * 0.08, -1.9 - tt * 0.15 - math.sin(tt * math.pi) * 0.22, 0.05) end
	brass:tube(chain, 0.014, BRASS, { seg = 4, sub = 2 })
	return list
end
M.styleOf[NAME] = 'greatsword'
do
	local have = false
	for _, n in ipairs(M.customOrder) do if n == NAME then have = true end end
	if not have then table.insert(M.customOrder, NAME) end
end

-- =====================================================================================================
-- helpers
-- =====================================================================================================
local sfx, sfxFx, sparkle, shake, fxPart, fadeOut = K.sfx, K.sfxFx, K.sparkle, K.shake, K.fxPart, K.fadeOut
local groundBelow, IMPACTS, ringPart, crescentMesh, FX = K.groundBelow, K.IMPACTS, K.ringPart, K.crescent, K.fx
local function myRoot()
	local ch = lp.Character
	return ch and ch:FindFirstChild('HumanoidRootPart'), ch and ch:FindFirstChildOfClass('Humanoid')
end
local function equipped() return G.MeshForgeDesign == NAME and G.MeshForgeConn ~= nil end
local function flatLook(cf)
	local l = Vector3.new(cf.LookVector.X, 0, cf.LookVector.Z)
	return l.Magnitude > 0.01 and l.Unit or Vector3.zAxis
end
local function ground(pos) return groundBelow(pos) or (pos - Vector3.new(0, 3, 0)) end
local function move(name, dur)
	if not S.swings[name] then return end
	pcall(S.play, name, { replace = true, base = S.holds.greatsword, duration = dur })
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
local LITE = false
local function lite(on) LITE = on; pcall(K.setLite, on) end

local SPARKS = ColorSequence.new(HOT, AMBER)
local function sparks(pos, n, speed) sparkle(pos, SPARKS, n or 14, NumberRange.new(speed and speed * 0.5 or 5, speed or 12), 0.16) end
-- a burst of steam
local function steamPuff(pos, size, n, up)
	if LITE and SR:NextNumber() < 0.4 then return end
	local p = fxPart({ Transparency = 1, Size = Vector3.one * (size or 2), CFrame = CFrame.new(pos) })
	local e = Instance.new('ParticleEmitter'); e.Texture = TEX_SMOKE; e.Color = ColorSequence.new(STEAM, C(185, 185, 195))
	e.LightEmission = 0.15; e.LightInfluence = 0.4; e.Size = NS((size or 2) * 0.6, (size or 2) * 2); e.Transparency = NS(0.35, 1)
	e.Lifetime = NumberRange.new(0.8, 1.4); e.Speed = NumberRange.new((up or 6) * 0.5, up or 6); e.SpreadAngle = Vector2.new(60, 60)
	e.EmissionDirection = Enum.NormalId.Top; e.Drag = 3; e.Rate = 0; e.RotSpeed = NumberRange.new(-60, 60); e.Parent = p
	e:Emit(LITE and math.ceil((n or 10) * 0.5) or (n or 10))
	Debris:AddItem(p, 1.6)
end
-- brass arcs
local function brassArc(pos, look, R, roll, col, life, thickK)
	local c = crescentMesh('wide')
	local bs = c.Size
	c.Color = col or BRASS; c.Transparency = 0.05
	c.CFrame = CFrame.lookAt(pos, pos + look) * CFrame.Angles(0, 0, roll or 0)
	c.Size = Vector3.new(bs.X * R, bs.Y * (thickK or 1.6), bs.Z * R); c.Parent = FX
	TweenService:Create(c, TweenInfo.new(life or 0.32, Enum.EasingStyle.Quint, Enum.EasingDirection.Out),
		{ Size = Vector3.new(bs.X * R * 1.35, bs.Y * (thickK or 1.6) * 1.2, bs.Z * R * 1.35), Transparency = 1 }):Play()
	Debris:AddItem(c, (life or 0.32) + 0.05)
end

-- the gear mesh used by the effects (built once)
local gearT
task.spawn(function()
	local ok, res = pcall(function()
		local b = M.newBuilder(Enum.Material.Metal)
		gear(b, V(0, 0, 0), 1, 18, 0.16, 0.12, Color3.new(1, 1, 1))
		-- spokes + hub so it reads as a gear from above
		b:tube({ V(0, -0.07), V(0, 0.07) }, 0.22, Color3.new(1, 1, 1), { seg = 12, sub = 1 })
		return K.meshOf(b)
	end)
	if ok then gearT = res end
end)
-- a gear part: sz = its diameter. Falls back to a cylinder if the mesh is not ready.
local function gearPart(sz, col, mat)
	local p
	if gearT then
		p = gearT:Clone()
		local bs = gearT.Size
		p.Size = Vector3.new(bs.X / bs.X * sz, bs.Y / bs.X * sz * 1.2, bs.Z / bs.X * sz)
	else
		p = Instance.new('Part'); p.Shape = Enum.PartType.Cylinder; p.Size = Vector3.new(sz * 0.06, sz, sz)
		p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.CastShadow = false
		p:SetAttribute('cyl', true)
	end
	p.Color = col or BRASS; p.Material = mat or Enum.Material.Metal; p.Parent = FX
	return p
end
-- orient a gear part flat (lying on the ground) or upright (standing like a saw blade)
local function gearCF(p, pos, spin, upright, faceDir)
	local base
	if upright then
		local f = faceDir or Vector3.xAxis
		base = CFrame.lookAt(pos, pos + f) * CFrame.Angles(rad(90), 0, 0)
	else base = CFrame.new(pos) end
	local cf = base * CFrame.Angles(0, spin or 0, 0)
	if p:GetAttribute('cyl') then cf = cf * CFrame.Angles(0, 0, rad(90)) end
	return cf
end
-- a gear sigil on the ground that turns and fades
local function groundGear(pos, sz, life, col, speed)
	local g = ground(pos)
	local p = gearPart(sz * 0.4, col or BRASS, Enum.Material.Neon)
	p.Transparency = 0.25
	local t0 = os.clock()
	local s0 = SR:NextNumber(0, 6)
	task.spawn(function()
		while p.Parent do
			local e = (os.clock() - t0) / (life or 1)
			if e >= 1 then break end
			local grow = 1 - (1 - math.min(1, e * 4)) ^ 3
			local d = sz * (0.4 + 0.6 * grow)
			if p:GetAttribute('cyl') then p.Size = Vector3.new(0.15, d, d) else local bs = gearT.Size; p.Size = Vector3.new(d, bs.Y / bs.X * d * 0.5, d) end
			p.CFrame = gearCF(p, g + Vector3.new(0, 0.12, 0), s0 + e * (speed or 2))
			p.Transparency = 0.25 + 0.75 * math.max(0, (e - 0.5) / 0.5)
			RunService.Heartbeat:Wait()
		end
		p:Destroy()
	end)
end
-- little cogs and bolts flung out of a hit
local function cogBurst(pos, n, speed)
	if LITE then n = math.ceil(n * 0.4) end
	for _ = 1, n do
		local sz = SR:NextNumber(0.35, 0.8)
		local p = gearPart(sz, (SR:NextNumber() < 0.5) and BRASS or COPPER)
		local v = Vector3.new(SR:NextNumber(-1, 1), SR:NextNumber(0.6, 1.4), SR:NextNumber(-1, 1)) * (speed or 18)
		local t0, T = os.clock(), SR:NextNumber(0.6, 0.9)
		local spinAx = Vector3.new(SR:NextNumber(-1, 1), SR:NextNumber(-1, 1), SR:NextNumber(-1, 1)).Unit
		task.spawn(function()
			while p.Parent do
				local t = os.clock() - t0
				if t >= T then break end
				local at = pos + v * t + Vector3.new(0, -45, 0) * t * t * 0.5
				p.CFrame = CFrame.new(at) * CFrame.fromAxisAngle(spinAx, t * 14)
				p.Transparency = math.max(0, (t / T - 0.6) / 0.4)
				RunService.Heartbeat:Wait()
			end
			p:Destroy()
		end)
	end
end
-- a hammer crater: the kit's crater plus a ring of steam
local function slamAt(pos, size, col)
	local g = ground(pos)
	pcall(K.crater, g, col or AMBER, size)
	steamPuff(g + Vector3.new(0, 1, 0), size * 0.8, 14, size * 2)
	flatRing(g + Vector3.new(0, 0.3, 0), BRASS, 1, size * 4, 0.5)
	sparks(g + Vector3.new(0, 1, 0), 18, 16)
	return g
end

-- =====================================================================================================
-- PRESSURE: hits build it; a clock ring behind your back ticks toward twelve
-- =====================================================================================================
local P_MAX = 12
G.MFGearPressure = G.MFGearPressure or 0
local halo
local function killHalo()
	if halo and halo.folder then pcall(function() halo.folder:Destroy() end) end
	halo = nil
	local f = workspace.CurrentCamera:FindFirstChild('MFGearHalo'); if f then f:Destroy() end
end
local function hp(props)
	local p = Instance.new('Part'); p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.CastShadow = false
	for k, v in pairs(props) do p[k] = v end
	return p
end
local function makeHalo()
	killHalo()
	local f = Instance.new('Folder'); f.Name = 'MFGearHalo'; f.Parent = workspace.CurrentCamera
	local h = { folder = f, ticks = {} }
	for i = 1, P_MAX do
		h.ticks[i] = hp({ Material = Enum.Material.Neon, Color = AMBER, Size = Vector3.new(0.12, 0.45, 0.06), Transparency = 1, Parent = f })
	end
	h.rim = hp({ Material = Enum.Material.Metal, Color = BRASS, Transparency = 1, Parent = f })
	local rb = ringPart(); rb.Color = BRASS; rb.Material = Enum.Material.Metal; rb.Transparency = 1; rb.Parent = f
	local bs = rb.Size; rb.Size = Vector3.new(bs.X * 2.1, bs.Y * 1.2, bs.Z * 2.1)
	h.ring = rb
	h.hand = hp({ Material = Enum.Material.Neon, Color = HOT, Size = Vector3.new(0.09, 1.6, 0.06), Transparency = 1, Parent = f })
	h.core = hp({ Transparency = 1, Size = Vector3.one, Parent = f })
	local st = Instance.new('ParticleEmitter'); st.Texture = TEX_SMOKE; st.Color = ColorSequence.new(STEAM, C(190, 190, 200))
	st.LightEmission = 0.1; st.Size = NS(0.6, 1.8); st.Lifetime = NumberRange.new(0.8, 1.3); st.Rate = 0; st.Speed = NumberRange.new(1, 3)
	st.SpreadAngle = Vector2.new(40, 40); st.Transparency = NS(0.6, 1); st.Parent = h.core
	local l = Instance.new('PointLight'); l.Color = AMBER; l.Range = 10; l.Brightness = 0; l.Shadows = false; l.Parent = h.core
	h.steam, h.light = st, l
	h.shown = 0
	halo = h
end
local function addPressure(n)
	if G.MFGearUltimate then return end
	G.MFGearPressure = math.min(P_MAX, (G.MFGearPressure or 0) + (n or 1))
end
local fullAt
if G.MFGearConn then G.MFGearConn:Disconnect() end
G.MFGearConn = RunService.RenderStepped:Connect(function(dt)
	local root = myRoot()
	if not (equipped() and root) or G.MFGearHaloOn == false then if halo then killHalo() end return end
	if not halo then pcall(makeHalo) if not halo then return end end
	local t = os.clock()
	local pr = math.clamp(G.MFGearPressure or 0, 0, P_MAX)
	halo.shown = halo.shown + (pr - halo.shown) * (1 - math.exp(-dt * 7))
	local full = pr >= P_MAX
	-- the clock stands upright behind your back
	local back = root.CFrame * CFrame.new(0, 1.6, 1.4)
	local R = 1.9
	local vis = math.clamp(halo.shown, 0, 1)
	for i, p in ipairs(halo.ticks) do
		local a = -(i / P_MAX) * math.pi * 2 + math.pi / 2
		local on = math.clamp(halo.shown - (i - 1), 0, 1)
		p.CFrame = back * CFrame.new(math.cos(a) * R, math.sin(a) * R, 0) * CFrame.Angles(0, 0, a - math.pi / 2)
		p.Transparency = 1 - (0.2 * vis + on * (full and 0.8 or 0.7))
		p.Color = full and HOT:Lerp(AMBER, 0.5 + 0.5 * math.sin(t * 8 + i)) or (on > 0.5 and AMBER or BRASS2)
	end
	halo.ring.CFrame = back * CFrame.Angles(rad(90), 0, 0)
	halo.ring.Transparency = 1 - 0.55 * vis
	-- the hand points at the current pressure (ticks smoothly, wobbles at twelve)
	local ha = -(halo.shown / P_MAX) * math.pi * 2 + math.pi / 2 + (full and math.sin(t * 30) * 0.05 or 0)
	halo.hand.CFrame = back * CFrame.new(math.cos(ha) * 0.75, math.sin(ha) * 0.75, -0.02) * CFrame.Angles(0, 0, ha - math.pi / 2)
	halo.hand.Transparency = 1 - 0.9 * vis
	halo.core.CFrame = back
	halo.steam.Rate = full and 16 or pr * 0.6
	halo.light.Brightness = (pr / P_MAX) * 1.1 + (full and (0.5 + 0.5 * math.sin(t * 8)) or 0)
	if full and not fullAt then
		fullAt = t
		sfxFx('judgement', 0.55, 1.4, { reverb = 2 })
		sfx('chargeUp', 0.5, 1.2)
		steamPuff(back.Position, 2.5, 16, 8)
		sparks(back.Position, 24, 14)
		flatRing(ground(root.Position) + Vector3.new(0, 0.3, 0), BRASS, 1, 10, 0.6)
	elseif not full then fullAt = nil end
end)

-- =====================================================================================================
-- swing effects
-- =====================================================================================================
local function slashFx(root)
	local look = flatLook(root.CFrame)
	local mid = root.Position + Vector3.new(0, 1.2, 0) + look * 3
	local roll = SR:NextNumber(-0.6, 0.6)
	brassArc(mid, look, 7, roll, BRASS, 0.3)
	brassArc(mid + look * 0.4, look, 5, roll, HOT, 0.2, 1)
	sparks(mid + look * 3, 16, 14)
	steamPuff(mid + look * 2, 1.6, 6, 4)
	cogBurst(mid + look * 3, 3, 16)
	sfx('swoosh', 0.55, SR:NextNumber(0.85, 1.0), 0.08); sfx('discHit', 0.35, SR:NextNumber(0.9, 1.1), 0.08)
	return mid + look * 4
end
local function spinFx(root)
	local g = ground(root.Position)
	groundGear(g, 18, 0.9, BRASS, 3)
	flatRing(g + Vector3.new(0, 0.4, 0), HOT, 1, 12, 0.35, 0.2)
	for k = 1, 4 do
		local a = k / 4 * math.pi * 2
		brassArc(root.Position + Vector3.new(0, 1, 0), Vector3.new(math.cos(a), 0, math.sin(a)), 6, math.pi / 2 + SR:NextNumber(-0.3, 0.3), BRASS, 0.35)
	end
	for k = 1, 6 do local a = k / 6 * math.pi * 2; steamPuff(g + Vector3.new(math.cos(a) * 5, 0.5, math.sin(a) * 5), 1.6, 5, 4) end
	cogBurst(root.Position + Vector3.new(0, 1, 0), 4, 20)
	sfx('swoosh', 0.5, 0.8, 0.12); sfx('spray', 0.35, 1.2, 0.2)
	return g + Vector3.new(0, 1, 0)
end
local function thrustFx(root)
	local look = flatLook(root.CFrame)
	local a = root.Position + Vector3.new(0, 1, 0) + look * 2
	local b = a + look * 14
	-- a piston punch: a hammering shock line with rings stacked along it
	local line = fxPart({ Material = Enum.Material.Neon, Color = HOT, Size = Vector3.new(0.6, 0.6, (b - a).Magnitude), CFrame = CFrame.lookAt((a + b) / 2, b) })
	TweenService:Create(line, TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Size = Vector3.new(0.05, 0.05, (b - a).Magnitude), Transparency = 1 }):Play()
	Debris:AddItem(line, 0.35)
	for k = 1, 3 do
		local r = ringPart(); r.Color = BRASS; r.Transparency = 0.1
		local bs = r.Size
		local p = a + look * (k * 4)
		r.Size = Vector3.new(bs.X * 1.2, bs.Y * 1.5, bs.Z * 1.2); r.CFrame = CFrame.lookAt(p, p + look) * CFrame.Angles(rad(90), 0, 0); r.Parent = FX
		TweenService:Create(r, TweenInfo.new(0.35), { Size = Vector3.new(bs.X * 3.5, bs.Y * 2, bs.Z * 3.5), Transparency = 1 }):Play()
		Debris:AddItem(r, 0.4)
	end
	steamPuff(b, 2, 10, 6)
	sparks(b, 18, 16)
	sfx('bang', 0.4, 1.3, 0.1)
	return b
end
local function burstFx(root)
	local look = flatLook(root.CFrame)
	local p = ground(root.Position + look * 5)
	-- a steam geyser blasting up out of the ground
	steamPuff(p + Vector3.new(0, 0.5, 0), 3, 18, 22)
	groundGear(p, 9, 0.8, COPPER, -4)
	sparks(p + Vector3.new(0, 2, 0), 24, 18)
	cogBurst(p + Vector3.new(0, 1, 0), 5, 22)
	flash(p + Vector3.new(0, 2, 0), AMBER, 18, 4, 0.3)
	sfx('spray', 0.5, 0.9, 0.12); sfx('boom', 0.35, 1.4, 0.12)
	return p + Vector3.new(0, 2, 0)
end
local function shockFx(root)
	local look = flatLook(root.CFrame)
	local p = ground(root.Position + look * 6)
	-- the hammer comes down: crater, a great gear stamped into the ground, steam everywhere
	slamAt(p, 3.5, AMBER)
	groundGear(p, 26, 1.3, BRASS, 1.5)
	pcall(IMPACTS.shockwave, p, AMBER, 3)
	cogBurst(p + Vector3.new(0, 1, 0), 7, 26)
	for k = 1, 8 do local a = k / 8 * math.pi * 2; steamPuff(p + Vector3.new(math.cos(a) * 8, 0.5, math.sin(a) * 8), 2, 6, 6) end
	shake(0.9, 12)
	sfx('bigBoom', 0.5, 1.4, 0.15); sfx('bang', 0.6, 0.8, 0.15)
	return p + Vector3.new(0, 2, 0)
end

-- =====================================================================================================
-- ULTIMATES
-- =====================================================================================================
local SEPIA = { TintColor = C(255, 232, 200), Saturation = -0.25, Contrast = 0.18 }
local function ultBegin(tint)
	if G.MFGearUltimate then return nil end
	local root, hum = myRoot()
	if not (root and hum) then return nil end
	if S.ultCam then S.ultCam.claim() end
	G.MFGearUltimate = true
	local cc = Instance.new('ColorCorrectionEffect'); cc.Name = 'MFGearUlt'; cc.Parent = Lighting
	TweenService:Create(cc, TweenInfo.new(0.5), tint or SEPIA):Play()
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
	G.MFGearPressure = 0
	G.MFGearUltimate = false
end
local function run(u, label, fn)
	task.spawn(function()
		local ok, err = pcall(fn)
		if not ok then warn('[MeshForge] gearbreaker ' .. label .. ': ' .. tostring(err)) end
		ultEnd(u)
	end)
	return true
end
local function CAM(kind, dur, o) if S.ultCam then o = o or {}; if o.hold == nil then o.hold = true end; pcall(S.ultCam.shot, kind, dur, o) end end
local function IMPACT(f) if S.ultCam then pcall(S.ultCam.release, 0.22); pcall(S.ultCam.punch, f or 14, 0.9) end end
local function FOCUS(p) if S.ultCam and S.ultCam.focus then pcall(S.ultCam.focus, p) end end

-- I. TWELVE BELLS: a giant clock face spreads under you; the hand sweeps round and the hammer falls on every hour
local function ultBells()
	local u = ultBegin(); if not u then return false end
	return run(u, 'Twelve Bells', function()
		local c = u.ground
		CAM('top', 3.6, { h = 32 })
		move('TI3 Upheaval', 0.7)
		sfxFx('judgement', 0.7, 0.8, { reverb = 4 })
		local R = 24
		local dial = gearPart(R * 2.3, BRASS, Enum.Material.Neon); dial.Transparency = 1
		dial.CFrame = gearCF(dial, c + Vector3.new(0, 0.1, 0), 0)
		TweenService:Create(dial, TweenInfo.new(0.5), { Transparency = 0.7 }):Play()
		local face = fxPart({ Shape = Enum.PartType.Cylinder, Material = Enum.Material.Neon, Color = IVORY, Transparency = 1, Size = Vector3.new(0.1, R * 2, R * 2), CFrame = CFrame.new(c + Vector3.new(0, 0.14, 0)) * CFrame.Angles(0, 0, rad(90)) })
		TweenService:Create(face, TweenInfo.new(0.5), { Transparency = 0.85 }):Play()
		local hand = fxPart({ Material = Enum.Material.Neon, Color = HOT, Size = Vector3.new(1, 0.3, R * 0.95) })
		local look = u.look
		local a0 = math.atan2(look.Z, look.X)
		local marks = {}
		for k = 1, 12 do
			local a = a0 + k / 12 * math.pi * 2
			marks[k] = c + Vector3.new(math.cos(a), 0, math.sin(a)) * R * 0.8
			local m = fxPart({ Material = Enum.Material.Neon, Color = BRASS, Transparency = 0.3, Size = Vector3.new(1.4, 0.2, k % 3 == 0 and 5 or 3), CFrame = CFrame.lookAt(marks[k] + Vector3.new(0, 0.2, 0), c + Vector3.new(0, 0.2, 0)) })
			Debris:AddItem(m, 5.5)
		end
		task.wait(0.4)
		for k = 1, 12 do
			local a = a0 + k / 12 * math.pi * 2
			local t0 = os.clock()
			local aPrev = a0 + (k - 1) / 12 * math.pi * 2
			while os.clock() - t0 < 0.12 do
				local e = (os.clock() - t0) / 0.12
				local aa = aPrev + (a - aPrev) * e
				local tip = c + Vector3.new(math.cos(aa), 0, math.sin(aa)) * R * 0.95
				hand.CFrame = CFrame.lookAt((c + tip) / 2 + Vector3.new(0, 0.35, 0), tip + Vector3.new(0, 0.35, 0))
				RunService.Heartbeat:Wait()
			end
			-- the bell strikes the hour
			local p = marks[k]
			slamAt(p, k % 3 == 0 and 3 or 2, AMBER)
			flash(p + Vector3.new(0, 3, 0), AMBER, 22, 4, 0.3)
			if k % 3 == 0 then pcall(IMPACTS.pillar, p, AMBER, 2); sfx('judgement', 0.5, 1 + k * 0.03, 0.05) end
			sfx('bang', 0.5, 0.9 + k * 0.03, 0.04)
			shake(0.4, 4)
			if k == 6 then move('TI1 Overhead Cleave', 0.6) end
			if k == 4 then lite(true) end
			task.wait(0.06)
		end
		-- midnight
		CAM('low', 0.9)
		move('TI4 Cataclysm', 0.8)
		sfx('chargeUp', 0.8, 1)
		task.wait(0.55)
		IMPACT(22)
		u.flashScreen(0.6)
		lite(false)
		sfx('bigBoom', 1, 0.9); sfx('judgement', 0.9, 0.6); sfx('nuke', 0.5, 1.5)
		slamAt(c, 6, AMBER)
		pcall(IMPACTS.nova, c, AMBER, 6)
		groundGear(c, R * 2.6, 1.6, HOT, 2)
		flatRing(c + Vector3.new(0, 0.3, 0), BRASS, 2, R * 3, 0.9)
		for _, p in ipairs(marks) do steamPuff(p + Vector3.new(0, 1, 0), 3, 10, 14) end
		cogBurst(c + Vector3.new(0, 2, 0), 14, 34)
		fadeOut(dial, 0.6); fadeOut(face, 0.6); fadeOut(hand, 0.3)
		shake(2, 26)
		task.wait(1.4)
	end)
end

-- II. OVERCLOCK: the gears spin past their limit; slam after slam, each one bigger, until it all blows
local function ultOverclock()
	local u = ultBegin({ TintColor = C(255, 220, 180), Saturation = -0.1, Contrast = 0.25 }); if not u then return false end
	return run(u, 'Overclock', function()
		local look = u.look
		CAM('low', 1.0)
		sfxFx('chargeUp', 0.8, 0.7, { reverb = 2 })
		for _ = 1, 8 do steamPuff(u.root.Position + Vector3.new(SR:NextNumber(-2, 2), 0, SR:NextNumber(-2, 2)), 1.5, 5, 6); sparks(u.root.Position + Vector3.new(0, 2, 0), 6, 10); task.wait(0.06) end
		CAM('wide', 3.4, { dist = 34, ahead = 10 })
		FOCUS(u.root.Position + look * 14)
		local slams = 7
		for i = 1, slams do
			move((i % 2 == 1) and 'TI1 Overhead Cleave' or 'TI4 Cataclysm', math.max(0.2, 0.5 - i * 0.04))
			task.wait(math.max(0.12, 0.34 - i * 0.03))
			local p = ground(u.root.Position + look * (5 + i * 2.2))
			local size = 1.5 + i * 0.5
			slamAt(p, size, AMBER)
			groundGear(p, 8 + i * 3, 0.8, (i % 2 == 0) and COPPER or BRASS, (i % 2 == 0) and -3 or 3)
			pcall(IMPACTS.shockwave, p, AMBER, 1 + i * 0.4)
			cogBurst(p + Vector3.new(0, 1, 0), 2 + i, 18 + i * 3)
			sfx('bang', 0.5 + i * 0.05, 1.2 - i * 0.04, 0.04); sfx('boom', 0.4, 1.3 - i * 0.05, 0.04)
			shake(0.3 + i * 0.12, 5)
			if i == 4 then lite(true) end
		end
		-- overheat
		TweenService:Create(u.cc, TweenInfo.new(0.3), { TintColor = C(255, 190, 140), Contrast = 0.4 }):Play()
		sfx('spray', 0.9, 0.7); sfx('chargeUp', 0.8, 1.6)
		local core = u.root.Position + look * 12
		for _ = 1, 10 do steamPuff(core + Vector3.new(SR:NextNumber(-6, 6), 0, SR:NextNumber(-6, 6)), 2.5, 6, 10); task.wait(0.04) end
		IMPACT(24)
		u.flashScreen(0.7)
		lite(false)
		sfx('bigBoom', 1, 0.8); sfx('nuke', 0.8, 1.4)
		local g = ground(core)
		slamAt(g, 7, AMBER)
		pcall(IMPACTS.nova, g, AMBER, 6)
		pcall(K.fissures, g, AMBER, 10, 30, 3)
		flatRing(g + Vector3.new(0, 0.3, 0), BRASS, 2, 60, 1)
		cogBurst(g + Vector3.new(0, 2, 0), 16, 38)
		for k = 1, 10 do local a = k / 10 * math.pi * 2; steamPuff(g + Vector3.new(math.cos(a) * 14, 1, math.sin(a) * 14), 3.5, 10, 12) end
		shake(2.2, 28)
		task.wait(1.4)
	end)
end

-- III. GEAR STORM: great saw-toothed gears tear up out of the ground and roll outward, carving the earth
local function ultStorm()
	local u = ultBegin(); if not u then return false end
	return run(u, 'Gear Storm', function()
		local c = u.ground
		CAM('orbit', 3.6, { dist = 26, h = 6, speed = 0.7 })
		move('TI3 Upheaval', 0.8)
		sfxFx('discHit', 0.8, 0.5, { reverb = 3 })
		local gears = {}
		local N = 8
		for i = 1, N do
			local a = i / N * math.pi * 2
			local dir = Vector3.new(math.cos(a), 0, math.sin(a))
			local sz = 9
			local p = gearPart(sz, (i % 2 == 0) and COPPER or BRASS)
			local e = Instance.new('ParticleEmitter'); e.Texture = TEX_SPARK; e.Color = SPARKS; e.LightEmission = 1; e.LightInfluence = 0
			e.Size = NS(0.25, 0); e.Lifetime = NumberRange.new(0.3, 0.6); e.Speed = NumberRange.new(10, 18); e.SpreadAngle = Vector2.new(40, 40)
			e.Acceleration = Vector3.new(0, -40, 0); e.Rate = 0; e.Parent = p
			gears[i] = { p = p, dir = dir, sz = sz, e = e, spin = 0 }
		end
		-- they rise out of the ground around you
		local t0 = os.clock()
		while os.clock() - t0 < 0.8 do
			local e = (os.clock() - t0) / 0.8
			for _, gg in ipairs(gears) do
				gg.spin = gg.spin + 0.25
				local pos = c + gg.dir * 5 + Vector3.new(0, -gg.sz / 2 + gg.sz / 2 * (1 - (1 - e) ^ 3), 0)
				gg.p.CFrame = gearCF(gg.p, pos, gg.spin, true, gg.dir:Cross(Vector3.yAxis))
			end
			RunService.Heartbeat:Wait()
		end
		sfx('roarLev', 0.4, 1.8); sfx('bang', 0.8, 0.7)
		move('TI2 Wide Sweep', 0.7)
		lite(true)
		-- and roll outward, carving trenches
		local t1 = os.clock()
		local lastMark = {}
		for _, gg in ipairs(gears) do gg.e.Rate = LITE and 30 or 60 end
		while os.clock() - t1 < 1.6 do
			local el = os.clock() - t1
			local d = 5 + 40 * (el / 1.6) ^ 1.2
			for i, gg in ipairs(gears) do
				gg.spin = gg.spin + 0.5
				local pos = ground(c + gg.dir * d) + Vector3.new(0, gg.sz / 2 - 0.6, 0)
				gg.p.CFrame = gearCF(gg.p, pos, gg.spin, true, gg.dir:Cross(Vector3.yAxis))
				if not lastMark[i] or (pos - lastMark[i]).Magnitude > 5 then
					local g = ground(pos)
					if lastMark[i] then
						local a2 = ground(lastMark[i])
						local cut = fxPart({ Material = Enum.Material.Neon, Color = AMBER, Size = Vector3.new(0.6, 0.12, (g - a2).Magnitude), CFrame = CFrame.lookAt((a2 + g) / 2 + Vector3.new(0, 0.1, 0), g + Vector3.new(0, 0.1, 0)) })
						task.delay(1.2, function() if cut.Parent then fadeOut(cut, 0.6) end end)
					end
					lastMark[i] = pos
					if i % 2 == 0 then steamPuff(g + Vector3.new(0, 0.5, 0), 1.6, 4, 4) end
				end
			end
			sfx('discHit', 0.3, SR:NextNumber(1, 1.4), 0.08)
			RunService.Heartbeat:Wait()
		end
		-- every gear bursts
		IMPACT(20)
		u.flashScreen(0.5)
		lite(false)
		sfx('bigBoom', 1, 1); sfx('bang', 0.9, 0.7)
		for _, gg in ipairs(gears) do
			local pos = gg.p.Position
			gg.e.Enabled = false
			fadeOut(gg.p, 0.25, { Size = gg.p.Size * 1.3 })
			slamAt(pos, 2.5, AMBER)
			cogBurst(pos, 4, 24)
			pcall(IMPACTS.shockwave, ground(pos), AMBER, 2)
		end
		flatRing(c + Vector3.new(0, 0.3, 0), BRASS, 4, 100, 1)
		shake(1.8, 22)
		task.wait(1.4)
	end)
end

-- IV. GRAND PENDULUM: a colossal clock pendulum swings down out of the sky and sweeps across everything ahead
local function ultPendulum()
	local u = ultBegin({ TintColor = C(255, 228, 195), Saturation = -0.45, Contrast = 0.25 }); if not u then return false end
	return run(u, 'Grand Pendulum', function()
		local look, right = u.look, u.right
		local mid = ground(u.root.Position + look * 26)
		local L = 46
		local pivot = mid + Vector3.new(0, L + 4, 0)
		FOCUS(mid + Vector3.new(0, 10, 0))
		CAM('low', 1.2, { ahead = 14 })
		move('TI3 Upheaval', 0.9)
		sfxFx('judgement', 0.8, 0.5, { reverb = 5 })
		-- the pendulum: a brass rod with a great gear bob, hung from a turning gear in the sky
		local hub = gearPart(10, BRASS); hub.Transparency = 1
		local rod = fxPart({ Material = Enum.Material.Metal, Color = BRASS2, Transparency = 1, Size = Vector3.new(1.2, L, 1.2) })
		local bob = gearPart(16, BRASS); bob.Transparency = 1
		local bobCore = fxPart({ Shape = Enum.PartType.Cylinder, Material = Enum.Material.Neon, Color = AMBER, Transparency = 1, Size = Vector3.new(2.4, 8, 8) })
		local trail = fxPart({ Transparency = 1, Size = Vector3.one })
		local st = Instance.new('ParticleEmitter'); st.Texture = TEX_SMOKE; st.Color = ColorSequence.new(STEAM, C(190, 190, 200)); st.LightEmission = 0.1
		st.Size = NS(2, 5); st.Lifetime = NumberRange.new(0.6, 1); st.Rate = 0; st.Speed = NumberRange.new(1, 3); st.Transparency = NS(0.5, 1); st.Parent = trail
		local function place(theta, spin)
			-- swings in the plane of right/up, across your view
			local dir = (-Vector3.yAxis * math.cos(theta) + right * math.sin(theta))
			local tip = pivot + dir * L
			rod.CFrame = CFrame.lookAt(pivot + dir * L / 2, pivot + dir * L / 2 + look) * CFrame.Angles(0, 0, theta)
			bob.CFrame = gearCF(bob, tip, spin, true, look)
			bobCore.CFrame = CFrame.lookAt(tip, tip + look) * CFrame.Angles(0, rad(90), 0)
			hub.CFrame = gearCF(hub, pivot, -spin * 0.7, true, look)
			trail.CFrame = CFrame.new(tip)
			return tip
		end
		local amp = rad(70)
		place(-amp, 0)
		for _, p in ipairs({ hub, rod, bob }) do TweenService:Create(p, TweenInfo.new(0.6), { Transparency = 0 }):Play() end
		TweenService:Create(bobCore, TweenInfo.new(0.6), { Transparency = 0.2 }):Play()
		sfx('chargeUp', 0.7, 0.8)
		task.wait(0.8)
		CAM('wide', 4.2, { dist = 46, ahead = 0 })
		st.Rate = LITE and 30 or 60
		lite(true)
		-- three swings; each pass through the bottom tears the ground up
		local T = 1.05
		local t0 = os.clock()
		local passes = 0
		local lastSide = -1
		local spin = 0
		while os.clock() - t0 < T * 1.5 do
			local el = os.clock() - t0
			local theta = -amp * math.cos(math.pi * el / T)
			spin = spin + 0.15
			local tip = place(theta, spin)
			local side = theta >= 0 and 1 or -1
			if side ~= lastSide then
				lastSide = side
				passes += 1
				local g = ground(tip)
				slamAt(g, 4, AMBER)
				pcall(IMPACTS.shockwave, g, AMBER, 4)
				cogBurst(g + Vector3.new(0, 2, 0), 8, 30)
				for k = -3, 3 do steamPuff(ground(g + right * k * 5) + Vector3.new(0, 1, 0), 2.5, 6, 10) end
				sfx('bigBoom', 0.7, 1 + passes * 0.1, 0.1); sfx('judgement', 0.6, 0.6 + passes * 0.1, 0.1)
				shake(1.2, 12)
				IMPACT(12)
				CAM('wide', 2, { dist = 46, ahead = 0 })
			end
			if math.abs(theta) < rad(25) then
				local g = ground(tip)
				if SR:NextNumber() < 0.5 then sparks(g + Vector3.new(0, 1, 0), 8, 14) end
			end
			RunService.Heartbeat:Wait()
		end
		-- it stops dead at the bottom and the clock strikes
		place(0, spin)
		st.Rate = 0
		task.wait(0.35)
		IMPACT(24)
		u.flashScreen(0.6)
		lite(false)
		sfx('bigBoom', 1, 0.8); sfx('judgement', 1, 0.5); sfx('nuke', 0.6, 1.4)
		local g = ground(pivot - Vector3.new(0, L, 0))
		slamAt(g, 7, AMBER)
		pcall(IMPACTS.nova, g, AMBER, 6)
		groundGear(g, 50, 1.6, HOT, 1.5)
		pcall(K.fissures, g, AMBER, 10, 34, 3)
		cogBurst(g + Vector3.new(0, 3, 0), 16, 40)
		for _, p in ipairs({ hub, rod, bob, bobCore }) do fadeOut(p, 0.7) end
		Debris:AddItem(trail, 1.2)
		shake(2.2, 28)
		task.wait(1.4)
	end)
end

local ULTS = {
	{ name = 'Twelve Bells', fn = ultBells },
	{ name = 'Overclock', fn = ultOverclock },
	{ name = 'Gear Storm', fn = ultStorm },
	{ name = 'Grand Pendulum', fn = ultPendulum },
}
local lastPick
local function ultimate(force)
	if G.MFGearUltimate then return false end
	local pick
	if force then pick = ULTS[force] else repeat pick = ULTS[SR:NextInteger(1, #ULTS)] until pick ~= lastPick end
	if not pick then return false end
	lastPick = pick
	local ok, res = pcall(pick.fn)
	if not ok then warn('[MeshForge] gearbreaker ultimate ' .. pick.name .. ': ' .. tostring(res)) return false end
	return res
end
S.gearUltimates = ULTS
S.gearUltimate = function(force)
	if not equipped() then pcall(M.equip, NAME) end
	local t = os.clock()
	while not equipped() and os.clock() - t < 6 do task.wait(0.1) end
	return ultimate(force)
end

-- =====================================================================================================
-- hooking the swing events (chained after the other weapons)
-- =====================================================================================================
local EV = S.events
S._gearOrig = S._gearOrig or { slash = EV.slash, spinring = EV.spinring, burst = EV.burst, ghost = EV.ghost, shock = EV.shock, thrust = EV.thrust }
local O = S._gearOrig
local function onHit(root, kind)
	if not G.MFGearUltimate and (G.MFGearPressure or 0) >= P_MAX and G.MFGearAutoUlt ~= false then
		task.spawn(ultimate)
		return
	end
	local where, n = nil, 1
	if kind == 'slash' then where = slashFx(root)
	elseif kind == 'spinring' then where = spinFx(root)
	elseif kind == 'burst' then where = burstFx(root)
	elseif kind == 'shock' then where = shockFx(root); n = 3
	elseif kind == 'thrust' then where = thrustFx(root)
	end
	if where then addPressure(n) end
end
for _, kind in ipairs({ 'slash', 'spinring', 'burst', 'shock', 'thrust' }) do
	EV[kind] = function(root)
		if G.MeshForgeDesign == NAME then
			local ok, err = pcall(onHit, root, kind)
			if not ok then warn('[MeshForge] gearbreaker ' .. kind .. ': ' .. tostring(err)) end
			return
		end
		if O[kind] then return O[kind](root) end
	end
end
EV.ghost = function(root)
	if O.ghost then pcall(O.ghost, root) end
	if G.MeshForgeDesign == NAME then steamPuff(root.Position + Vector3.new(0, 1, 0), 1.4, 4, 3) end
end

print('[MeshForge] Gearbreaker ready: pressure + ' .. #ULTS .. ' ultimates')
return true
