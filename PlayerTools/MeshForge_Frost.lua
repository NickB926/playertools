-- MeshForge: Glacial Requiem, the frost spear that is also a bow.
-- A long crystal spearhead of clear ice with a glowing core, set on a pale silver shaft wound with a frost
-- spiral. Its crossguard is a folded ice bow: two recurved crystal limbs with a glowing string nocked on
-- the shaft, so the spear itself is the arrow. A snowflake emblem, icicles, a crystal pommel, and three
-- snowflakes circle the head.
-- Every hit builds Winter; at full Winter the next swing unleashes one of its ultimates.
local G = getgenv()
local M = G.MeshForge
local S = G.MFSwing
assert(M and M.customs and M.newBuilder, 'load MeshForge.lua + MeshForge_Customs.lua first')
assert(S and S.orreryKit, 'load MeshForge_Orrery.lua first (Glacial Requiem uses its effects kit)')
local K = S.orreryKit
local RunService = game:GetService('RunService')
local TweenService = game:GetService('TweenService')
local Debris = game:GetService('Debris')
local Lighting = game:GetService('Lighting')
local lp = game:GetService('Players').LocalPlayer

local NAME = 'Glacial Requiem'
local function C(r, g, b) return Color3.fromRGB(r, g, b) end
local function V(x, y, z) return Vector3.new(x, y, z or 0) end
local function NS(a, b) return NumberSequence.new({ NumberSequenceKeypoint.new(0, a), NumberSequenceKeypoint.new(1, b) }) end
local rad = math.rad
local sphere = M.shapes.sphere
local TEX_SPARK = 'rbxasset://textures/particles/sparkles_main.dds'
local TEX_SMOKE = 'rbxasset://textures/particles/smoke_main.dds'
local SR = Random.new()

-- palette
local ICE, FROST, DEEP, WHITE, PALE = C(175, 232, 255), C(100, 185, 255), C(35, 90, 180), C(240, 250, 255), C(205, 235, 250)
local SILVER, STEEL, NAVY = C(205, 215, 230), C(120, 138, 165), C(25, 35, 62)
local SNOWSEQ = ColorSequence.new(WHITE, FROST)

-- a hexagonal ice crystal from base along dir
local function crystal(b, base, dir, len, r, col, tipCol, sides)
	sides = sides or 6
	dir = dir.Unit
	local up = math.abs(dir.Y) < 0.9 and Vector3.yAxis or Vector3.xAxis
	local e1 = dir:Cross(up).Unit
	local e2 = dir:Cross(e1).Unit
	local function ring(c, rr)
		local t = {}
		for i = 0, sides - 1 do local a = i / sides * math.pi * 2; t[#t + 1] = c + (e1 * math.cos(a) + e2 * math.sin(a)) * rr end
		return t
	end
	b:loft({ ring(base, r * 0.7), ring(base + dir * len * 0.12, r), ring(base + dir * len * 0.68, r * 0.92), ring(base + dir * len, r * 0.02) },
		{ col, col, col, tipCol or col }, true, true)
end
-- a six-armed snowflake lying in the plane spanned by a and b
local function snowflake(b, c, a1, a2, R, w, col)
	for k = 0, 5 do
		local th = k / 6 * math.pi * 2
		local d = a1 * math.cos(th) + a2 * math.sin(th)
		local n = a1 * math.cos(th + math.pi / 2) + a2 * math.sin(th + math.pi / 2)
		b:tube({ c, c + d * R }, { { 0, w }, { 1, w * 0.5 } }, col, { seg = 3, sub = 1 })
		for _, f in ipairs({ 0.45, 0.72 }) do
			local p = c + d * R * f
			local L = R * (0.42 - f * 0.25)
			for _, s in ipairs({ 1, -1 }) do b:tube({ p, p + (d * 0.7 + n * s * 0.7).Unit * L }, { { 0, w * 0.7 }, { 1, w * 0.3 } }, col, { seg = 3, sub = 1 }) end
		end
	end
end

-- =====================================================================================================
-- the model (grip at the origin, shaft up +Y; the bow limbs spread along X)
-- =====================================================================================================
local SHAFT_TOP = 7.25
local HY0, HL = 7.75, 4.3
local function headW(u)
	if u < 0.36 then return 0.12 + 0.36 * math.sin(math.pi * 0.5 * u / 0.36) end
	return math.max(0.004, 0.48 * (1 - ((u - 0.36) / 0.64) ^ 1.35))
end
local function headT(u) return 0.025 + 0.085 * headW(u) / 0.48 end
-- the height of the blade face at x (the face is flat in the middle and slopes to the edges)
local function faceZ(u, x)
	local w, t = headW(u), headT(u)
	local ax = math.abs(x)
	if ax <= w * 0.45 then return t end
	return t * math.max(0, (w - ax) / (w * 0.55))
end

M.themes[NAME] = ColorSequence.new({ ColorSequenceKeypoint.new(0, WHITE), ColorSequenceKeypoint.new(0.45, ICE), ColorSequenceKeypoint.new(1, DEEP) })
M.customs[NAME] = function()
	local list = {}
	local function addB(b) list[#list + 1] = b return b end
	local metal = addB(M.newBuilder(Enum.Material.Metal))
	local wrap = addB(M.newBuilder(Enum.Material.Fabric))
	local ice = addB(M.newBuilder(Enum.Material.Glass)); ice.transparency = 0.18
	local glow = addB(M.newBuilder(Enum.Material.Neon))
	glow.fx = { light = FROST, range = 12, brightness = 1.6, particles = {
		-- snow drifting off the head
		{ color = ColorSequence.new(WHITE, PALE), rate = 9, life = NumberRange.new(1.4, 2.2), speed = NumberRange.new(0.1, 0.5), size = NS(0.09, 0.05), texture = TEX_SPARK, accel = Vector3.new(0, -2.5, 0) },
		-- cold mist
		{ color = ColorSequence.new(C(200, 235, 255), C(120, 170, 220)), rate = 8, life = NumberRange.new(1, 1.6), speed = NumberRange.new(0, 0.3), size = NS(0.5, 1.3), texture = TEX_SMOKE, transparency = NS(0.75, 1) },
		{ color = SNOWSEQ, rate = 12, life = NumberRange.new(0.4, 0.8), speed = NumberRange.new(0.2, 0.8), size = NS(0.07, 0), texture = TEX_SPARK },
	} }

	-- ---------- spearhead: clear ice with a glowing core ----------
	local steps = 90
	local rings, cols = {}, {}
	for i = 0, steps do
		local u = i / steps
		local y = HY0 + u * HL
		local w, t = headW(u), headT(u)
		rings[#rings + 1] = { V(w, y, 0), V(w * 0.45, y, t), V(-w * 0.45, y, t), V(-w, y, 0), V(-w * 0.45, y, -t), V(w * 0.45, y, -t) }
		cols[#cols + 1] = PALE:Lerp(ICE, u)
	end
	ice:loft(rings, cols, true, true)
	-- the core of light inside
	local core = {}
	for i = 0, 30 do local u = i / 30 * 0.9; core[#core + 1] = V(0, HY0 + u * HL, 0) end
	glow:tube(core, { { 0, 0.05 }, { 0.4, 0.045 }, { 1, 0.008 } }, { { 0, FROST }, { 0.5, ICE }, { 1, WHITE } }, { seg = 6, sub = 1 })
	-- glowing edges
	for _, s in ipairs({ 1, -1 }) do
		local e = {}
		for i = 0, steps, 2 do local u = i / steps; e[#e + 1] = V(s * (headW(u) + 0.004), HY0 + u * HL, 0) end
		glow:tube(e, { { 0, 0.014 }, { 0.8, 0.011 }, { 1, 0.004 } }, { { 0, FROST }, { 1, WHITE } }, { seg = 4, sub = 1 })
	end
	-- frost veins branching across both faces like frost on a window
	for _, sz in ipairs({ 1, -1 }) do
		local ridge = {}
		for i = 0, 40 do local u = i / 40 * 0.94; ridge[#ridge + 1] = V(0, HY0 + u * HL, sz * (headT(u) + 0.006)) end
		glow:tube(ridge, { { 0, 0.012 }, { 1, 0.004 } }, WHITE, { seg = 3, sub = 1 })
		for v = 1, 9 do
			local u = 0.06 + v * 0.085
			if u > 0.82 then break end
			for _, sx in ipairs({ 1, -1 }) do
				local pts = {}
				local x, u2 = 0, u
				for _ = 0, 5 do
					pts[#pts + 1] = V(x, HY0 + u2 * HL, sz * (faceZ(u2, x) + 0.006))
					x = x + sx * headW(u) * 0.15
					u2 = u2 + 0.012
				end
				glow:tube(pts, { { 0, 0.008 }, { 1, 0.002 } }, { { 0, WHITE }, { 1, ICE } }, { seg = 3, sub = 2 })
				local f0 = pts[3]
				local f1 = V(f0.X + sx * headW(u) * 0.12, f0.Y - 0.1, 0)
				glow:tube({ f0, V(f1.X, f1.Y, sz * (faceZ(u, f1.X) + 0.006)) }, { { 0, 0.006 }, { 1, 0.002 } }, ICE, { seg = 3, sub = 1 })
			end
		end
	end
	-- a cluster of small crystals where the head leaves the collar
	for k = 0, 5 do
		local a = k / 6 * math.pi * 2 + 0.3
		local d = Vector3.new(math.cos(a) * 0.55, 1, math.sin(a) * 0.55)
		crystal(ice, V(math.cos(a) * 0.12, HY0 - 0.05, math.sin(a) * 0.12), d, 0.38 + (k % 2) * 0.2, 0.05, PALE, WHITE)
	end

	-- ---------- collar + snowflake emblem ----------
	metal:tube({ V(0, SHAFT_TOP - 0.15), V(0, HY0 - 0.25), V(0, HY0) }, { { 0, 0.12 }, { 0.5, 0.165 }, { 1, 0.13 } }, { { 0, SILVER }, { 1, STEEL } }, { seg = 12, sub = 2 })
	local EY = 7.42
	metal:tube({ V(0, EY, -0.065), V(0, EY, 0.065) }, 0.31, NAVY, { seg = 18, sub = 1 })
	for _, sz in ipairs({ 1, -1 }) do
		local rim = {}
		for i = 0, 36 do local a = i / 36 * math.pi * 2; rim[#rim + 1] = V(math.cos(a) * 0.3, EY + math.sin(a) * 0.3, sz * 0.068) end
		glow:tube(rim, 0.012, FROST, { seg = 3, sub = 1 })
		snowflake(glow, V(0, EY, sz * 0.07), Vector3.xAxis, Vector3.yAxis, 0.24, 0.011, WHITE)
	end

	-- ---------- the bow: two recurved ice limbs and a glowing string nocked on the shaft ----------
	local NOCK = V(0, 5.72, 0)
	for _, s in ipairs({ 1, -1 }) do
		local limb = { V(s * 0.22, 7.56), V(s * 0.75, 7.8), V(s * 1.28, 7.66), V(s * 1.64, 7.22), V(s * 1.8, 6.7), V(s * 1.86, 6.38), V(s * 2.0, 6.2) }
		ice:tube(limb, { { 0, 0.1 }, { 0.5, 0.075 }, { 1, 0.03 } }, { { 0, PALE }, { 1, ICE } }, { seg = 6, sub = 4 })
		glow:tube(limb, { { 0, 0.032 }, { 0.6, 0.024 }, { 1, 0.01 } }, { { 0, FROST }, { 1, WHITE } }, { seg = 4, sub = 4 })
		-- a frost crest along the outside of each limb
		for k = 2, 5 do
			local p = limb[k]
			crystal(ice, p, V(s * 0.4, 1, 0) + (limb[k + 1] - limb[k - 1]).Unit * 0.5, 0.28, 0.04, PALE, WHITE)
		end
		-- icicles hanging under the limbs
		for k, f in ipairs({ 0.3, 0.55 }) do
			local p = limb[1]:Lerp(limb[3], f * 2)
			crystal(ice, p, V(0, -1, 0), 0.22 + k * 0.08, 0.035, ICE, WHITE)
		end
		-- the string
		local tip = limb[#limb]
		glow:tube({ tip, NOCK + V(s * 0.08, 0.02, 0) }, 0.012, { { 0, WHITE }, { 1, ICE } }, { seg = 3, sub = 1 })
		glow:gem(tip, 0.05, 0.07, 0.05, WHITE)
	end
	glow:tube({ NOCK + V(0, -0.05), NOCK + V(0, 0.05) }, 0.112, ICE, { seg = 10, sub = 1 })

	-- ---------- shaft ----------
	metal:tube({ V(0, -1.0), V(0, 3), V(0, SHAFT_TOP) }, { { 0, 0.095 }, { 1, 0.088 } }, { { 0, STEEL }, { 0.3, SILVER }, { 1, C(185, 205, 228) } }, { seg = 10, sub = 2 })
	-- the frost spiral winding up the shaft
	do
		local pts = {}
		local turns = 3.5
		for i = 0, 140 do
			local tt = i / 140
			local a = tt * turns * math.pi * 2
			pts[#pts + 1] = V(math.cos(a) * 0.098, 1.45 + (SHAFT_TOP - 0.25 - 1.45) * tt, math.sin(a) * 0.098)
		end
		glow:tube(pts, 0.016, { { 0, DEEP }, { 0.5, FROST }, { 1, ICE } }, { seg = 3, sub = 1 })
	end
	for _, y in ipairs({ 1.3, 2.7, 4.1 }) do
		metal:tube({ V(0, y - 0.07), V(0, y + 0.07) }, 0.11, SILVER, { seg = 10, sub = 1 })
		glow:tube({ V(0, y - 0.02), V(0, y + 0.02) }, 0.113, FROST, { seg = 10, sub = 1 })
	end
	-- frost crust creeping down from the collar
	for k = 0, 6 do
		local a = k * 2.1
		local y = 6.3 + (k % 3) * 0.28
		crystal(ice, V(math.cos(a) * 0.08, y, math.sin(a) * 0.08), V(math.cos(a), 0.9, math.sin(a)), 0.16 + (k % 2) * 0.08, 0.03, PALE, WHITE)
	end

	-- ---------- grip ----------
	local GT, GB = 1.15, -1.0
	wrap:tube({ V(0, GT), V(0, GB) }, 0.1, NAVY, { seg = 10, d = 1 })
	for _, dir in ipairs({ 1, -1 }) do
		local pts = {}
		local turns = 7
		for i = 0, turns * 14 do
			local tt = i / (turns * 14)
			local a = dir * tt * turns * math.pi * 2
			pts[#pts + 1] = V(math.cos(a) * 0.106, GT + (GB - GT) * tt, math.sin(a) * 0.106)
		end
		wrap:tube(pts, 0.026, C(200, 225, 245), { seg = 4, sub = 1, d = 0.6 })
	end
	-- butt: a silver ferrule ending in an ice crystal spike
	metal:tube({ V(0, GB + 0.05), V(0, -1.62) }, { { 0, 0.11 }, { 0.6, 0.12 }, { 1, 0.09 } }, { { 0, SILVER }, { 1, STEEL } }, { seg = 10, sub = 1 })
	crystal(ice, V(0, -1.6), V(0, -1, 0), 0.85, 0.11, PALE, WHITE)
	glow:tube({ V(0, -1.62), V(0, -2.2) }, { { 0, 0.035 }, { 1, 0.005 } }, ICE, { seg = 4, sub = 1 })
	for k = 0, 2 do
		local a = k / 3 * math.pi * 2
		crystal(ice, V(math.cos(a) * 0.08, -1.55, math.sin(a) * 0.08), V(math.cos(a) * 0.7, -1, math.sin(a) * 0.7), 0.35, 0.045, ICE, WHITE)
	end

	-- ---------- snowflakes circling the head ----------
	for s = 0, 2 do
		local d = addB(M.newBuilder(Enum.Material.Neon))
		local yy = HY0 + HL * (0.12 + s * 0.26)
		local ax = V(0, yy, 0)
		d.anim = 'orbit'; d.axis = ax; d.tilt = CFrame.Angles(rad(16 - s * 12), 0, rad(-10 + s * 9)); d.speed = 1.1 + s * 0.3; d.phase = s * 2.1
		local p = ax + V(0.72 - s * 0.08, 0, 0)
		snowflake(d, p, Vector3.zAxis, Vector3.yAxis, 0.13, 0.012, s == 1 and WHITE or ICE)
		sphere(d, p, 0.025, WHITE, 4, 6)
	end
	return list
end
M.styleOf[NAME] = 'spear'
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
	pcall(S.play, name, { replace = true, base = S.holds.spear, duration = dur })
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

local function frostArc(pos, look, R, roll, col, life, thickK)
	local c = crescentMesh('thin')
	local bs = c.Size
	c.Color = col or ICE; c.Transparency = 0.05
	c.CFrame = CFrame.lookAt(pos, pos + look) * CFrame.Angles(0, 0, roll or 0)
	c.Size = Vector3.new(bs.X * R, bs.Y * (thickK or 1.6), bs.Z * R); c.Parent = FX
	TweenService:Create(c, TweenInfo.new(life or 0.32, Enum.EasingStyle.Quint, Enum.EasingDirection.Out),
		{ Size = Vector3.new(bs.X * R * 1.4, bs.Y * (thickK or 1.6) * 1.2, bs.Z * R * 1.4), Transparency = 1 }):Play()
	Debris:AddItem(c, (life or 0.32) + 0.05)
	return c
end
local function snow(pos, n, speed)
	sparkle(pos, SNOWSEQ, n or 14, NumberRange.new(speed and speed * 0.5 or 5, speed or 12), 0.2)
end
-- a patch of ice spreading over the ground
local function frostPatch(pos, size, life)
	if LITE and SR:NextNumber() < 0.5 then return end
	local g = ground(pos)
	local cf = CFrame.new(g + Vector3.new(0, 0.05, 0)) * CFrame.Angles(0, SR:NextNumber(0, 6.28), math.rad(90))
	local d = fxPart({ Shape = Enum.PartType.Cylinder, Material = Enum.Material.Ice, Color = PALE, Transparency = 0.2, Size = Vector3.new(0.06, size * 0.2, size * 0.2), CFrame = cf })
	TweenService:Create(d, TweenInfo.new(0.25, Enum.EasingStyle.Quad), { Size = Vector3.new(0.06, size, size * SR:NextNumber(0.75, 1)) }):Play()
	local r = fxPart({ Shape = Enum.PartType.Cylinder, Material = Enum.Material.Neon, Color = FROST, Transparency = 0.5, Size = Vector3.new(0.04, size * 0.2, size * 0.2), CFrame = cf * CFrame.new(-0.01, 0, 0) })
	TweenService:Create(r, TweenInfo.new(0.25, Enum.EasingStyle.Quad), { Size = Vector3.new(0.04, size * 1.06, size * 1.06) }):Play()
	task.delay(0.3, function()
		if d.Parent then TweenService:Create(d, TweenInfo.new(life or 2.5), { Transparency = 1 }):Play() end
		if r.Parent then TweenService:Create(r, TweenInfo.new((life or 2.5) * 0.5), { Transparency = 1 }):Play() end
	end)
	Debris:AddItem(d, (life or 2.5) + 0.4); Debris:AddItem(r, (life or 2.5) * 0.5 + 0.4)
end
-- an ice spike bursting out of the ground. life = nil keeps it until the returned kill() is called
local function iceSpike(base, h, w, lean, life)
	local g = ground(base)
	local yaw = SR:NextNumber(0, 6.28)
	local tilt = CFrame.Angles(0, yaw, 0) * CFrame.Angles(math.rad(lean or SR:NextNumber(-15, 15)), 0, math.rad(SR:NextNumber(-10, 10)))
	local parts = {}
	for k = 0, 1 do
		local p = Instance.new('WedgePart'); p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.CastShadow = false
		p.Material = (k == 0) and Enum.Material.Neon or Enum.Material.Glass
		p.Color = (k == 0) and C(150, 210, 255) or ICE; p.Transparency = (k == 0) and 0.2 or 0.1
		p.Size = Vector3.new(w, 0.1, w * 0.5)
		local rot = CFrame.Angles(0, k * math.pi, 0) * CFrame.new(0, 0, w * 0.25)
		p.CFrame = CFrame.new(g) * tilt * rot; p.Parent = FX
		TweenService:Create(p, TweenInfo.new(0.12, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
			{ Size = Vector3.new(w, h, w * 0.5), CFrame = CFrame.new(g) * tilt * CFrame.new(0, h / 2, 0) * rot }):Play()
		parts[#parts + 1] = p
	end
	local tip = g + tilt.UpVector * h
	local mid = g + tilt.UpVector * h * 0.4
	local dead = false
	local function kill(burst)
		if dead then return end
		dead = true
		for _, p in ipairs(parts) do
			if p.Parent then
				if burst then fadeOut(p, 0.12, { Size = p.Size * 1.15 }) else fadeOut(p, 0.35, { Size = Vector3.new(p.Size.X, 0.1, p.Size.Z), CFrame = CFrame.new(g) * tilt }) end
			end
		end
		if burst then snow(mid, LITE and 6 or 12, 14) end
	end
	if life then task.delay(life, function() kill(false) end) end
	return tip, kill, mid
end
local function spikeRing(center, n, r, h, w, life)
	for i = 1, n do
		local a = i / n * math.pi * 2 + SR:NextNumber(-0.2, 0.2)
		local p = center + Vector3.new(math.cos(a), 0, math.sin(a)) * r * SR:NextNumber(0.85, 1.15)
		-- lean outward
		iceSpike(p, h * SR:NextNumber(0.7, 1.2), w, SR:NextNumber(10, 28), life)
	end
end
local function iceLine(a, b, col, w, life)
	local d = b - a
	local p = fxPart({ Material = Enum.Material.Neon, Color = col or WHITE, Size = Vector3.new(w or 0.14, w or 0.14, d.Magnitude), CFrame = CFrame.lookAt(a + d / 2, b) })
	TweenService:Create(p, TweenInfo.new(life or 0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Size = Vector3.new(0.01, (w or 0.14) * 3, d.Magnitude * 1.05), Transparency = 1 }):Play()
	Debris:AddItem(p, (life or 0.35) + 0.05)
	return p
end
-- an ice arrow flying from a to b; onHit(b) when it lands
local function iceArrow(a, b, t, onHit, scale)
	scale = scale or 1
	local d = b - a
	local shaft = fxPart({ Material = Enum.Material.Neon, Color = ICE, Size = Vector3.new(0.14, 0.14, 3.2) * scale, CFrame = CFrame.lookAt(a, b) })
	local head = fxPart({ Material = Enum.Material.Glass, Color = WHITE, Transparency = 0.1, Size = Vector3.new(0.4, 0.4, 0.9) * scale, CFrame = CFrame.lookAt(a, b) * CFrame.new(0, 0, -1.9 * scale) })
	local ti = TweenInfo.new(t, Enum.EasingStyle.Linear)
	TweenService:Create(shaft, ti, { CFrame = CFrame.lookAt(b, b + d) * CFrame.new(0, 0, 1.6 * scale) }):Play()
	TweenService:Create(head, ti, { CFrame = CFrame.lookAt(b, b + d) * CFrame.new(0, 0, -0.3 * scale) }):Play()
	task.delay(t, function()
		if shaft.Parent then fadeOut(shaft, 0.2) end
		if head.Parent then fadeOut(head, 0.2) end
		if onHit then pcall(onHit, b) end
	end)
end

-- the giant ice spear for Avalanche Lance (built once from the same crystal shapes, pointing along -Z)
local bigSpear
task.spawn(function()
	local ok, res = pcall(function()
		local b = M.newBuilder(Enum.Material.Glass); b.transparency = 0.15
		local Lz = 30
		b:tube({ V(0, 0, 0), V(0, 0, -Lz * 0.7) }, { { 0, 0.9 }, { 1, 1.1 } }, { { 0, PALE }, { 1, ICE } }, { seg = 8, sub = 1 })
		crystal(b, V(0, 0, -Lz * 0.66), V(0, 0, -1), Lz * 0.34, 2.4, ICE, WHITE, 6)
		for k = 0, 3 do
			local a = k / 4 * math.pi * 2
			crystal(b, V(math.cos(a) * 1.4, math.sin(a) * 1.4, -Lz * 0.6), V(math.cos(a) * 0.5, math.sin(a) * 0.5, -1), 5, 0.6, PALE, WHITE)
		end
		return K.meshOf(b)
	end)
	if ok then bigSpear = res end
end)

-- =====================================================================================================
-- WINTER: hits build it; snowflake crystals circle you, one per stack
-- =====================================================================================================
local WINTER_MAX = 8
G.MFFrostChill = G.MFFrostChill or 0
local halo
local function killHalo()
	if halo and halo.folder then pcall(function() halo.folder:Destroy() end) end
	halo = nil
	local f = workspace.CurrentCamera:FindFirstChild('MFFrostHalo'); if f then f:Destroy() end
end
local function makeHalo()
	killHalo()
	local f = Instance.new('Folder'); f.Name = 'MFFrostHalo'; f.Parent = workspace.CurrentCamera
	local h = { folder = f, shards = {} }
	for i = 1, WINTER_MAX do
		local p = Instance.new('Part'); p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.CastShadow = false
		p.Material = Enum.Material.Glass; p.Color = ICE; p.Size = Vector3.new(0.22, 0.7, 0.22); p.Transparency = 1; p.Parent = f
		local inner = Instance.new('Part'); inner.Anchored = true; inner.CanCollide = false; inner.CanQuery = false; inner.CanTouch = false; inner.CastShadow = false
		inner.Material = Enum.Material.Neon; inner.Color = FROST; inner.Size = Vector3.new(0.08, 0.45, 0.08); inner.Transparency = 1; inner.Parent = f
		h.shards[i] = { p, inner }
	end
	local core = Instance.new('Part'); core.Anchored = true; core.CanCollide = false; core.CanQuery = false; core.CanTouch = false; core.Transparency = 1; core.Size = Vector3.one; core.Parent = f
	local fl = Instance.new('ParticleEmitter'); fl.Texture = TEX_SPARK; fl.Color = ColorSequence.new(WHITE, PALE)
	fl.LightEmission = 0.6; fl.LightInfluence = 0; fl.Size = NS(0.12, 0.06); fl.Lifetime = NumberRange.new(1.2, 2); fl.Rate = 0
	fl.Speed = NumberRange.new(0.5, 1.5); fl.SpreadAngle = Vector2.new(180, 180); fl.Acceleration = Vector3.new(0, -2, 0); fl.Parent = core
	local l = Instance.new('PointLight'); l.Color = FROST; l.Range = 10; l.Brightness = 0; l.Shadows = false; l.Parent = core
	h.core, h.snow, h.light = core, fl, l
	h.shown = 0
	halo = h
end
local function addWinter(n)
	if G.MFFrostUltimate then return end
	G.MFFrostChill = math.min(WINTER_MAX, (G.MFFrostChill or 0) + (n or 1))
end
local fullAt
if G.MFFrostConn then G.MFFrostConn:Disconnect() end
G.MFFrostConn = RunService.RenderStepped:Connect(function(dt)
	local root = myRoot()
	if not (equipped() and root) or G.MFFrostHaloOn == false then if halo then killHalo() end return end
	if not halo then pcall(makeHalo) if not halo then return end end
	local t = os.clock()
	local w = math.clamp(G.MFFrostChill or 0, 0, WINTER_MAX)
	halo.shown = halo.shown + (w - halo.shown) * (1 - math.exp(-dt * 6))
	local full = w >= WINTER_MAX
	local c = root.Position + Vector3.new(0, 0.4, 0)
	halo.core.CFrame = CFrame.new(c + Vector3.new(0, 2, 0))
	for i, pair in ipairs(halo.shards) do
		local on = math.clamp(halo.shown - (i - 1), 0, 1)
		local a = -t * (full and 1.8 or 0.8) + i / WINTER_MAX * math.pi * 2
		local r = 2.9 + (full and math.sin(t * 5 + i) * 0.12 or 0)
		local pos = c + Vector3.new(math.cos(a) * r, math.sin(t * 1.6 + i) * 0.3, math.sin(a) * r)
		local cf = CFrame.new(pos) * CFrame.Angles(0, -a, 0) * CFrame.Angles(0, 0, math.rad(12))
		pair[1].CFrame = cf; pair[2].CFrame = cf
		pair[1].Transparency = 1 - on * (full and 0.85 or 0.7)
		pair[2].Transparency = 1 - on * (full and 0.95 or 0.75)
		pair[2].Color = full and WHITE:Lerp(FROST, 0.5 + 0.5 * math.sin(t * 7 + i)) or FROST
	end
	halo.snow.Rate = full and 22 or w * 1.5
	halo.light.Brightness = (w / WINTER_MAX) * 1.1 + (full and (0.5 + 0.5 * math.sin(t * 6)) or 0)
	if full and not fullAt then
		fullAt = t
		sfxFx('shatter', 0.6, 0.7, { reverb = 2 })
		sfx('chargeUp', 0.5, 1.5)
		snow(root.Position + Vector3.new(0, 1, 0), 30, 14)
		flatRing(ground(root.Position) + Vector3.new(0, 0.3, 0), ICE, 1, 10, 0.6)
	elseif not full then fullAt = nil end
end)

-- =====================================================================================================
-- swing effects
-- =====================================================================================================
local function slashFx(root)
	local look = flatLook(root.CFrame)
	local right = look:Cross(Vector3.yAxis).Unit
	local mid = root.Position + Vector3.new(0, 1.2, 0) + look * 3
	local roll = SR:NextNumber(-0.6, 0.6)
	frostArc(mid, look, 7, roll, ICE, 0.32)
	frostArc(mid + look * 0.4, look, 5, roll, WHITE, 0.22, 1)
	snow(mid + look * 3, 14, 12)
	for k = -1, 1 do iceSpike(root.Position + look * (6 - math.abs(k)) + right * k * 3, SR:NextNumber(2, 3), 0.8, 15, 0.8) end
	frostPatch(root.Position + look * 6, 6)
	sfx('swoosh', 0.55, SR:NextNumber(1.2, 1.4), 0.08)
	return mid + look * 4
end
local function spinFx(root)
	local g = ground(root.Position)
	flatRing(g + Vector3.new(0, 0.3, 0), ICE, 1, 16, 0.45)
	flatRing(g + Vector3.new(0, 0.4, 0), WHITE, 1, 10, 0.35, 0.2)
	for k = 1, 4 do
		local a = k / 4 * math.pi * 2
		frostArc(root.Position + Vector3.new(0, 1, 0), Vector3.new(math.cos(a), 0, math.sin(a)), 6, math.pi / 2 + SR:NextNumber(-0.3, 0.3), ICE, 0.35)
	end
	spikeRing(root.Position, 8, 6.5, 2.8, 0.9, 0.9)
	frostPatch(root.Position, 12, 2.5)
	sfx('shatter', 0.4, 1.4, 0.15)
	return g + Vector3.new(0, 1, 0)
end
local function thrustFx(root)
	local look = flatLook(root.CFrame)
	local a = root.Position + Vector3.new(0, 1, 0) + look * 2
	local b = a + look * 18
	iceLine(a, b, WHITE, 0.25, 0.3)
	iceLine(a + Vector3.new(0, 0.1, 0), b, FROST, 0.6, 0.4)
	-- spikes race along the line of the thrust
	task.spawn(function()
		for i = 1, 5 do
			iceSpike(root.Position + look * (3 + i * 3), 1.2 + i * 0.45, 0.7 + i * 0.08, 20, 0.7)
			task.wait(0.03)
		end
	end)
	snow(b, 18, 14)
	frostPatch(b, 5)
	sfx('swoosh', 0.6, 1.6, 0.08); sfx('spear', 0.3, 1.4, 0.15)
	return b
end
local function burstFx(root)
	local look = flatLook(root.CFrame)
	local p = ground(root.Position + look * 5)
	-- a pillar of ice heaving up out of the ground
	local pil = fxPart({ Shape = Enum.PartType.Cylinder, Material = Enum.Material.Glass, Color = ICE, Transparency = 0.15,
		Size = Vector3.new(0.2, 3, 3), CFrame = CFrame.new(p) * CFrame.Angles(0, 0, math.rad(90)) })
	TweenService:Create(pil, TweenInfo.new(0.14, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Size = Vector3.new(7, 3, 3), CFrame = CFrame.new(p + Vector3.new(0, 3.5, 0)) * CFrame.Angles(0, 0, math.rad(90)) }):Play()
	task.delay(0.55, function() if pil.Parent then fadeOut(pil, 0.3, { Size = Vector3.new(7.5, 3.6, 3.6) }) end end)
	spikeRing(p, 5, 2.6, 3.2, 0.9, 0.9)
	snow(p + Vector3.new(0, 4, 0), 30, 16)
	frostPatch(p, 7)
	flash(p + Vector3.new(0, 2, 0), FROST, 18, 4, 0.3)
	sfx('shatter', 0.5, 1.1, 0.12)
	return p + Vector3.new(0, 2, 0)
end
local function shockFx(root)
	local look = flatLook(root.CFrame)
	local p = ground(root.Position + look * 6)
	-- a crown of ice around one great spike
	spikeRing(p, 10, 4.5, 4.5, 1.3, 1.3)
	iceSpike(p, 7.5, 2, 0, 1.3)
	frostPatch(p, 14, 3)
	flatRing(p + Vector3.new(0, 0.3, 0), ICE, 1, 20, 0.6)
	pcall(IMPACTS.shockwave, p, FROST, 3)
	snow(p + Vector3.new(0, 3, 0), 40, 20)
	shake(0.7, 10)
	sfx('boom', 0.55, 1.25, 0.15); sfx('shatter', 0.6, 0.8, 0.15)
	return p + Vector3.new(0, 2, 0)
end

-- =====================================================================================================
-- ULTIMATES
-- =====================================================================================================
local COLD = { TintColor = C(205, 230, 255), Saturation = -0.3, Contrast = 0.15 }
local function ultBegin(tint)
	if G.MFFrostUltimate then return nil end
	local root, hum = myRoot()
	if not (root and hum) then return nil end
	if S.ultCam then S.ultCam.claim() end
	G.MFFrostUltimate = true
	local cc = Instance.new('ColorCorrectionEffect'); cc.Name = 'MFFrostUlt'; cc.Parent = Lighting
	TweenService:Create(cc, TweenInfo.new(0.5), tint or COLD):Play()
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
	G.MFFrostChill = 0
	G.MFFrostUltimate = false
end
local function run(u, label, fn)
	task.spawn(function()
		local ok, err = pcall(fn)
		if not ok then warn('[MeshForge] frost ' .. label .. ': ' .. tostring(err)) end
		ultEnd(u)
	end)
	return true
end
local function CAM(kind, dur, o) if S.ultCam then o = o or {}; if o.hold == nil then o.hold = true end; pcall(S.ultCam.shot, kind, dur, o) end end
local function IMPACT(f) if S.ultCam then pcall(S.ultCam.release, 0.22); pcall(S.ultCam.punch, f or 14, 0.9) end end
local function FOCUS(p) if S.ultCam and S.ultCam.focus then pcall(S.ultCam.focus, p) end end

-- a giant ice bow standing in the air: limbs of crystal, a string that can be drawn back
local function makeBow(center, look, right, R)
	local up = Vector3.yAxis
	local N = 7
	local function limbPt(s)
		local a = s * 1.15
		return center + right * math.sin(a) * R - look * (1 - math.cos(a)) * R * 0.55 + up * 0
	end
	local bow = { parts = {}, look = look, center = center }
	for side = -1, 1, 2 do
		for i = 0, N - 1 do
			local p0, p1 = limbPt(side * i / N), limbPt(side * (i + 1) / N)
			local th = 1.1 - 0.6 * i / N
			local seg = fxPart({ Material = Enum.Material.Glass, Color = ICE, Transparency = 1, Size = Vector3.new(th, th, (p1 - p0).Magnitude + 0.3), CFrame = CFrame.lookAt((p0 + p1) / 2, p1) })
			local cor = fxPart({ Material = Enum.Material.Neon, Color = FROST, Transparency = 1, Size = Vector3.new(th * 0.35, th * 0.35, (p1 - p0).Magnitude + 0.2), CFrame = seg.CFrame })
			bow.parts[#bow.parts + 1] = { seg, 0.15 }; bow.parts[#bow.parts + 1] = { cor, 0.2 }
		end
	end
	bow.tipA, bow.tipB = limbPt(-1), limbPt(1)
	bow.strA = fxPart({ Material = Enum.Material.Neon, Color = WHITE, Transparency = 1, Size = Vector3.new(0.15, 0.15, 1) })
	bow.strB = fxPart({ Material = Enum.Material.Neon, Color = WHITE, Transparency = 1, Size = Vector3.new(0.15, 0.15, 1) })
	bow.parts[#bow.parts + 1] = { bow.strA, 0 }; bow.parts[#bow.parts + 1] = { bow.strB, 0 }
	bow.arrow = fxPart({ Material = Enum.Material.Neon, Color = ICE, Transparency = 1, Size = Vector3.new(0.5, 0.5, R * 1.3) })
	bow.head = fxPart({ Material = Enum.Material.Glass, Color = WHITE, Transparency = 1, Size = Vector3.new(1.3, 1.3, 2.6) })
	bow.parts[#bow.parts + 1] = { bow.arrow, 0.05 }; bow.parts[#bow.parts + 1] = { bow.head, 0.1 }
	function bow.draw(d)
		local nock = bow.tipA:Lerp(bow.tipB, 0.5) - look * d
		bow.nock = nock
		for _, pr in ipairs({ { bow.strA, bow.tipA }, { bow.strB, bow.tipB } }) do
			local s, tip = pr[1], pr[2]
			s.Size = Vector3.new(0.15, 0.15, (tip - nock).Magnitude); s.CFrame = CFrame.lookAt((tip + nock) / 2, tip)
		end
		local aL = bow.arrow.Size.Z
		bow.arrow.CFrame = CFrame.lookAt(nock + look * aL / 2, nock + look * aL)
		bow.head.CFrame = CFrame.lookAt(nock + look * (aL + 1), nock + look * (aL + 3))
	end
	function bow.show(t)
		for _, pr in ipairs(bow.parts) do TweenService:Create(pr[1], TweenInfo.new(t or 0.4), { Transparency = pr[2] }):Play() end
	end
	function bow.hide(t)
		for _, pr in ipairs(bow.parts) do if pr[1].Parent then fadeOut(pr[1], t or 0.5) end end
	end
	bow.draw(0)
	return bow
end

-- I. GLACIAL VOLLEY: a giant ice bow forms, draws, and looses an arrow that bursts into a storm of arrows
local function ultVolley()
	local u = ultBegin(); if not u then return false end
	return run(u, 'Glacial Volley', function()
		local look, right = u.look, u.right
		CAM('low', 1.4)
		move('LA1 Piercing Thrust', 0.7)
		sfxFx('shatter', 0.7, 0.55, { reverb = 3 })
		local center = u.root.Position + Vector3.new(0, 4, 0) + look * 3
		local bow = makeBow(center, look, right, 8)
		bow.show(0.4)
		snow(center, 40, 12)
		task.wait(0.35)
		sfx('chargeUp', 0.7, 1.1)
		local t0 = os.clock()
		while os.clock() - t0 < 0.9 do
			local e = (os.clock() - t0) / 0.9
			bow.draw(4.5 * (1 - (1 - e) ^ 2))
			if SR:NextNumber() < 0.3 then iceLine(bow.nock + Vector3.new(SR:NextNumber(-6, 6), SR:NextNumber(-3, 4), SR:NextNumber(-6, 6)), bow.nock, ICE, 0.06, 0.2) end
			RunService.Heartbeat:Wait()
		end
		-- loose
		CAM('wide', 2.8, { dist = 48, ahead = 28 })
		u.flashScreen(0.4, 0.3)
		sfx('spear', 0.9, 0.9); sfx('swoosh', 0.9, 0.7)
		bow.draw(0)
		bow.arrow.Transparency = 1; bow.head.Transparency = 1
		bow.hide(0.6)
		local target = ground(u.root.Position + look * 46)
		FOCUS(target)
		local apex = center + look * 22 + Vector3.new(0, 26, 0)
		iceArrow(center + look * 6, apex, 0.32, nil, 3)
		task.wait(0.32)
		-- the arrow bursts into a storm
		flash(apex, FROST, 40, 6, 0.4)
		snow(apex, 50, 22)
		sfx('shatter', 0.9, 1.2)
		lite(true)
		local landed = 0
		for i = 1, 34 do
			local a = SR:NextNumber(0, math.pi * 2)
			local r = math.sqrt(SR:NextNumber()) * 17
			local hit = ground(target + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r))
			iceArrow(apex + Vector3.new(SR:NextNumber(-3, 3), SR:NextNumber(-2, 2), SR:NextNumber(-3, 3)), hit, SR:NextNumber(0.22, 0.38), function(p)
				landed = landed + 1
				iceSpike(p, SR:NextNumber(2.5, 4.5), 1, SR:NextNumber(-20, 20), 1.6)
				if landed % 3 == 0 then frostPatch(p, 5, 3); snow(p, 8, 10) end
				if landed % 4 == 0 then sfx('shatter', 0.35, SR:NextNumber(1.1, 1.5), 0.06) end
			end, 1.4)
			if i % 3 == 0 then task.wait(0.03) end
		end
		task.wait(0.55)
		-- everything that was hit freezes at once
		IMPACT(18)
		u.flashScreen(0.5)
		sfx('bigBoom', 0.9, 1.2); sfx('shatter', 0.9, 0.7)
		lite(false)
		flatRing(target + Vector3.new(0, 0.3, 0), ICE, 2, 40, 0.8)
		flatRing(target + Vector3.new(0, 0.4, 0), WHITE, 1, 26, 0.6, 0.2)
		pcall(IMPACTS.shockwave, target, FROST, 5)
		spikeRing(target, 14, 14, 6, 1.6, 1.6)
		iceSpike(target, 10, 2.6, 0, 1.6)
		frostPatch(target, 34, 3.5)
		shake(1.5, 20)
		task.wait(1.5)
	end)
end

-- II. ABSOLUTE ZERO: the world freezes inside a dome of ice; a beat of silence, then everything shatters
local function ultZero()
	local u = ultBegin({ TintColor = C(200, 228, 255), Saturation = -0.5, Contrast = 0.2 }); if not u then return false end
	return run(u, 'Absolute Zero', function()
		local c = u.ground
		CAM('orbit', 2.6, { dist = 24, h = 5, speed = 0.8 })
		move('LA3 Crescent Arc', 0.8)
		sfxFx('shatter', 0.8, 0.4, { reverb = 5 })
		sfx('windRush', 0.7, 0.8)
		local R = 32
		local dome = fxPart({ Shape = Enum.PartType.Ball, Material = Enum.Material.Glass, Color = ICE, Transparency = 0.6, Size = Vector3.one * 2, CFrame = CFrame.new(c) })
		TweenService:Create(dome, TweenInfo.new(1.6, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Size = Vector3.one * R * 2 }):Play()
		local floor = fxPart({ Shape = Enum.PartType.Cylinder, Material = Enum.Material.Ice, Color = PALE, Transparency = 0.15, Size = Vector3.new(0.08, 2, 2), CFrame = CFrame.new(c + Vector3.new(0, 0.05, 0)) * CFrame.Angles(0, 0, math.rad(90)) })
		TweenService:Create(floor, TweenInfo.new(1.6, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Size = Vector3.new(0.08, R * 2, R * 2) }):Play()
		local sky = fxPart({ Transparency = 1, Size = Vector3.new(R * 1.6, 1, R * 1.6), CFrame = CFrame.new(c + Vector3.new(0, 22, 0)) })
		local fl = Instance.new('ParticleEmitter'); fl.Texture = TEX_SPARK; fl.Color = ColorSequence.new(WHITE, PALE); fl.LightEmission = 0.5; fl.LightInfluence = 0
		fl.Size = NS(0.25, 0.12); fl.Lifetime = NumberRange.new(2.5, 3.5); fl.Speed = NumberRange.new(4, 8); fl.EmissionDirection = Enum.NormalId.Bottom
		fl.SpreadAngle = Vector2.new(25, 25); fl.Rate = LITE and 50 or 110; fl.Parent = sky
		-- the cold spreads: crystals grow everywhere inside the dome
		local kills, mids = {}, {}
		for i = 1, 30 do
			local a = SR:NextNumber(0, math.pi * 2)
			local r = 5 + math.sqrt(SR:NextNumber()) * (R - 7)
			local _, kill, mid = iceSpike(c + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r), SR:NextNumber(3, 7.5), SR:NextNumber(1, 2), SR:NextNumber(-25, 25), nil)
			kills[#kills + 1] = kill; mids[#mids + 1] = mid
			if i % 5 == 0 then sfx('shatter', 0.3, SR:NextNumber(1.3, 1.7), 0.05) end
			task.wait(0.045)
		end
		-- frozen
		CAM('push', 0.9)
		TweenService:Create(u.cc, TweenInfo.new(0.2), { Saturation = -1, Contrast = 0.4, TintColor = C(185, 220, 255) }):Play()
		fl.TimeScale = 0.05
		sfx('crackSkill', 0.7, 1.2, 0.2)
		task.wait(0.9)
		-- shatter
		IMPACT(22)
		u.flashScreen(0.6)
		TweenService:Create(u.cc, TweenInfo.new(0.3), { Saturation = 0.1, TintColor = C(215, 235, 255) }):Play()
		sfx('bigBoom', 1, 1.1); sfx('shatter', 1, 0.7); sfx('nuke', 0.5, 1.6)
		fl.TimeScale = 1; fl.Enabled = false; Debris:AddItem(sky, 3.6)
		lite(true)
		fadeOut(dome, 0.35, { Size = Vector3.one * R * 2.3 })
		for i, kill in ipairs(kills) do
			kill(true)
			if i % 3 == 0 then pcall(IMPACTS.shatter, mids[i], ICE, 1.2) end
			if i % 8 == 0 then task.wait() end
		end
		pcall(IMPACTS.nova, c, FROST, 6)
		flatRing(c + Vector3.new(0, 0.3, 0), ICE, 2, R * 2.4, 1)
		snow(c + Vector3.new(0, 3, 0), 80, 30)
		task.delay(0.4, function() if floor.Parent then fadeOut(floor, 2.2) end end)
		shake(2, 26)
		task.wait(1.6)
	end)
end

-- III. AVALANCHE LANCE: a colossal ice spear forms in the sky and comes down like a falling glacier
local function ultLance()
	local u = ultBegin(); if not u then return false end
	return run(u, 'Avalanche Lance', function()
		local look = u.look
		local target = ground(u.root.Position + look * 24)
		FOCUS(target)
		CAM('low', 1.3)
		move('LA4 Skyfall Impale', 1.3)
		sfxFx('windRush', 0.7, 0.6, { reverb = 3 })
		sfx('chargeUp', 0.7, 0.9)
		-- a marker on the ground, the sky gathering
		local mark = fxPart({ Shape = Enum.PartType.Cylinder, Material = Enum.Material.Neon, Color = FROST, Transparency = 0.6, Size = Vector3.new(0.06, 2, 2), CFrame = CFrame.new(target + Vector3.new(0, 0.08, 0)) * CFrame.Angles(0, 0, math.rad(90)) })
		TweenService:Create(mark, TweenInfo.new(1.1), { Size = Vector3.new(0.06, 26, 26), Transparency = 0.35 }):Play()
		local top = target + Vector3.new(0, 80, 0) - look * 10
		local spear = bigSpear and bigSpear:Clone() or fxPart({ Material = Enum.Material.Glass, Color = ICE, Size = Vector3.new(2.2, 2.2, 30) })
		local dir = (target - top).Unit
		local L = spear.Size.Z
		spear.Transparency = 1; spear.Parent = FX
		spear.CFrame = CFrame.lookAt(top, top + dir)
		TweenService:Create(spear, TweenInfo.new(0.6), { Transparency = 0.12 }):Play()
		local glowP = fxPart({ Transparency = 1, Size = Vector3.one, CFrame = CFrame.new(top) })
		local gl = Instance.new('PointLight'); gl.Color = FROST; gl.Range = 40; gl.Brightness = 3; gl.Shadows = false; gl.Parent = glowP
		for _ = 1, 12 do
			iceLine(top + Vector3.new(SR:NextNumber(-20, 20), SR:NextNumber(-10, 10), SR:NextNumber(-20, 20)), top, ICE, 0.12, 0.25)
			task.wait(0.06)
		end
		CAM('wide', 2.6, { dist = 52, ahead = 20 })
		task.wait(0.2)
		-- the fall
		sfx('swoosh', 1, 0.5); sfx('spear', 0.9, 0.7)
		local endCF = CFrame.lookAt(target - dir * (L * 0.5 - 6), target + dir)
		TweenService:Create(spear, TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { CFrame = endCF }):Play()
		TweenService:Create(glowP, TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { CFrame = CFrame.new(target) }):Play()
		task.wait(0.3)
		IMPACT(26)
		u.flashScreen(0.7)
		sfx('bigBoom', 1, 0.85); sfx('nuke', 0.8, 1.3); sfx('shatter', 1, 0.6)
		fadeOut(mark, 0.4)
		lite(true)
		pcall(IMPACTS.shockwave, target, FROST, 6)
		flatRing(target + Vector3.new(0, 0.3, 0), ICE, 3, 60, 1)
		flatRing(target + Vector3.new(0, 0.4, 0), WHITE, 2, 34, 0.8, 0.2)
		pcall(K.fissures, target, FROST, 10, 34, 3)
		frostPatch(target, 46, 4)
		snow(target + Vector3.new(0, 4, 0), 90, 34)
		shake(2.4, 28)
		-- the ground erupts in waves of ice
		for wave = 1, 3 do
			spikeRing(target, 8 + wave * 5, 5 + wave * 6, 3 + wave * 2.2, 1.2 + wave * 0.35, 2.2 - wave * 0.3)
			sfx('shatter', 0.6, 1 + wave * 0.15, 0.05)
			task.wait(0.12)
		end
		task.wait(0.9)
		-- the lance breaks apart
		sfx('shatter', 0.9, 0.9)
		for k = 0, 4 do pcall(IMPACTS.shatter, target + Vector3.new(0, 4 + k * 4, 0) - dir * k * 3, ICE, 1.6) end
		fadeOut(spear, 0.3); fadeOut(glowP, 0.3)
		task.wait(1)
	end)
end

-- IV. GLACIER BREAKER: one thrust and a road of colossal ice rips forward, growing as it goes, then shatters
local function ultBreaker()
	local u = ultBegin(); if not u then return false end
	return run(u, 'Glacier Breaker', function()
		local look, right = u.look, u.right
		local start = u.root.Position
		CAM('low', 0.8)
		FOCUS(start + look * 45)
		move('LA2 Twin Strike', 0.8)
		sfxFx('shatter', 0.7, 0.5, { reverb = 3 })
		for _ = 1, 8 do snow(start + look * 2 + Vector3.new(0, 1, 0), 6, 6); task.wait(0.06) end
		CAM('wide', 2.8, { dist = 54, ahead = 34 })
		move('LA1 Piercing Thrust', 0.5)
		sfx('swoosh', 0.9, 0.7); sfx('roarLev', 0.4, 1.6)
		local kills, mids = {}, {}
		for i = 1, 16 do
			local d = 4 + i * 5
			local h = 3 + i * 0.85
			local p = start + look * d
			local _, k1, m1 = iceSpike(p, h, 1.2 + i * 0.12, 22, nil)
			kills[#kills + 1] = k1; mids[#mids + 1] = m1
			for _, s in ipairs({ 1, -1 }) do
				local _, k2 = iceSpike(p + right * s * (1.5 + i * 0.25) - look * 1.5, h * 0.6, 0.9 + i * 0.07, 26, nil)
				kills[#kills + 1] = k2
			end
			if i % 2 == 0 then frostPatch(p, 6 + i * 0.6, 3.5) end
			if i % 2 == 1 then sfx('shatter', 0.45, 1.5 - i * 0.03, 0.05) end
			shake(0.25 + i * 0.03, 3)
			task.wait(0.07)
		end
		-- frozen in place
		TweenService:Create(u.cc, TweenInfo.new(0.15), { Saturation = -0.9, Contrast = 0.35 }):Play()
		sfx('crackSkill', 0.7, 1.1, 0.2)
		task.wait(0.55)
		IMPACT(20)
		u.flashScreen(0.55)
		TweenService:Create(u.cc, TweenInfo.new(0.3), { Saturation = 0, Contrast = 0.15 }):Play()
		sfx('bigBoom', 1, 1); sfx('shatter', 1, 0.75)
		lite(true)
		for i, kill in ipairs(kills) do
			kill(true)
			if i % 6 == 0 then task.wait() end
		end
		for i, m in ipairs(mids) do if i % 3 == 0 then pcall(IMPACTS.shatter, m, ICE, 1.3) end end
		local endP = ground(start + look * 86)
		pcall(IMPACTS.shockwave, endP, FROST, 5)
		flatRing(endP + Vector3.new(0, 0.3, 0), ICE, 2, 36, 0.8)
		snow(endP + Vector3.new(0, 4, 0), 60, 26)
		shake(1.8, 22)
		task.wait(1.4)
	end)
end

local ULTS = {
	{ name = 'Glacial Volley', fn = ultVolley },
	{ name = 'Absolute Zero', fn = ultZero },
	{ name = 'Avalanche Lance', fn = ultLance },
	{ name = 'Glacier Breaker', fn = ultBreaker },
}
local lastPick
local function ultimate(force)
	if G.MFFrostUltimate then return false end
	local pick
	if force then pick = ULTS[force] else repeat pick = ULTS[SR:NextInteger(1, #ULTS)] until pick ~= lastPick end
	if not pick then return false end
	lastPick = pick
	local ok, res = pcall(pick.fn)
	if not ok then warn('[MeshForge] frost ultimate ' .. pick.name .. ': ' .. tostring(res)) return false end
	return res
end
S.frostUltimates = ULTS
S.frostUltimate = function(force)
	if not equipped() then pcall(M.equip, NAME) end
	local t = os.clock()
	while not equipped() and os.clock() - t < 6 do task.wait(0.1) end
	return ultimate(force)
end

-- =====================================================================================================
-- hooking the swing events (chained after the other weapons)
-- =====================================================================================================
local EV = S.events
S._frostOrig = S._frostOrig or { slash = EV.slash, spinring = EV.spinring, burst = EV.burst, ghost = EV.ghost, shock = EV.shock, thrust = EV.thrust }
local O = S._frostOrig
local function onHit(root, kind)
	if not G.MFFrostUltimate and (G.MFFrostChill or 0) >= WINTER_MAX and G.MFFrostAutoUlt ~= false then
		task.spawn(ultimate)
		return
	end
	local where, n = nil, 1
	if kind == 'slash' then where = slashFx(root)
	elseif kind == 'spinring' then where = spinFx(root)
	elseif kind == 'burst' then where = burstFx(root)
	elseif kind == 'shock' then where = shockFx(root); n = 2
	elseif kind == 'thrust' then where = thrustFx(root)
	end
	if where then addWinter(n) end
end
for _, kind in ipairs({ 'slash', 'spinring', 'burst', 'shock', 'thrust' }) do
	EV[kind] = function(root)
		if G.MeshForgeDesign == NAME then
			local ok, err = pcall(onHit, root, kind)
			if not ok then warn('[MeshForge] frost ' .. kind .. ': ' .. tostring(err)) end
			return
		end
		if O[kind] then return O[kind](root) end
	end
end
EV.ghost = function(root)
	if O.ghost then pcall(O.ghost, root) end
	if G.MeshForgeDesign == NAME then snow(root.Position + Vector3.new(0, 1, 0), 6, 6) end
end

print('[MeshForge] Glacial Requiem ready: winter + ' .. #ULTS .. ' ultimates')
return true
