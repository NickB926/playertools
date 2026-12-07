-- Celestial Orrery (scythe): a hand-built reaper scythe in the Orrery's image (load after MeshForge_Orrery.lua).
--   * the blade is a crescent moon born out of a blazing sun: it sweeps up and over and hooks back down,
--     a nebula sky full of stars and constellations, a spiral galaxy wrapped round it, moons orbiting it,
--     the phases of the moon running along its spine inside an orbit arc, a comet star at the tip
--   * the head is the orrery itself: a sun cradled in a silver crescent, six planets on tilted orbits, a
--     ringed giant, an asteroid belt, two armillary rings turning around it all
--   * a starry snath wrapped in a turning nebula helix, with the Orrery handle you picked as the grip
--   * HARVEST MOON: a moon floats behind you and waxes with every reap; once it is full, the next swing
--     unleashes an ultimate (an even pick of six, or the rare Moonfall)
-- Visual only, like the rest of MeshForge. G.MFScytheAutoUlt = false stops the moon firing ultimates by itself.
local G = getgenv()
local M = G.MeshForge
local S = G.MFSwing
assert(M and S, 'load MeshForge, MeshForge_Customs and MeshForge_Swings first')
local K = S.orreryKit
assert(K, 'load MeshForge_Orrery.lua first (it provides the effects kit)')
local RunService = game:GetService('RunService')
local TweenService = game:GetService('TweenService')
local Debris = game:GetService('Debris')
local Lighting = game:GetService('Lighting')
local lp = game:GetService('Players').LocalPlayer

local NAME = 'Celestial Orrery (scythe)'
local function C(r, g, b) return Color3.fromRGB(r, g, b) end
local function V(x, y, z) return Vector3.new(x, y, z or 0) end
local function NS(a, b) return NumberSequence.new({ NumberSequenceKeypoint.new(0, a), NumberSequenceKeypoint.new(1, b) }) end
local rad = math.rad
local lerpList = M.lerpList
local sphere, torus = M.shapes.sphere, M.shapes.torus
local TEX_SPARK = 'rbxasset://textures/particles/sparkles_main.dds'
local TEX_SMOKE = 'rbxasset://textures/particles/smoke_main.dds'
local SR = Random.new()
local sfx, sfxFx, sparkle, shake, fxPart, fadeOut = K.sfx, K.sfxFx, K.sparkle, K.shake, K.fxPart, K.fadeOut
local groundBelow, crater, IMPACTS, smashImpact = K.groundBelow, K.crater, K.IMPACTS, K.smashImpact
local ringPart, planetPart, cosmicSlashAt, crescentMesh = K.ringPart, K.planetPart, K.cosmicSlashAt, K.crescent
local worldCracks, fissures = K.worldCracks, K.fissures
local FX = K.fx

-- =====================================================================================================
-- the blade's shape (design space: grip at the origin, the snath runs up +Y, the blade lies in the XY plane)
-- =====================================================================================================
local SUN = V(0, 7.3, 0) -- the orrery at the head
local BC = SUN + V(2.5, -1.0, 0) -- centre the crescent curls around
local PH0, PH1 = rad(158), rad(-38)
local function bladeAt(s)
	local phi = PH0 + (PH1 - PH0) * s
	local R = 2.7 * (1 - 0.25 * s)
	local c, sn = math.cos(phi), math.sin(phi)
	local P = BC + V(c * R, sn * R, 0)
	local N = V(-c, -sn, 0) -- toward the curl: the cutting edge side
	local T = V(sn, -c, 0) -- along the blade, toward the tip
	local win = lerpList({ { 0, 0.3 }, { 0.12, 0.58 }, { 0.45, 0.55 }, { 0.8, 0.32 }, { 1, 0 } }, s)
	local wout = lerpList({ { 0, 0.14 }, { 0.4, 0.11 }, { 1, 0 } }, s)
	local th = 0.075 * math.max(0.35, (win + wout) / 0.7)
	return P, N, T, win, wout, th
end
-- a point on a face of the blade: u = -1 spine .. 0 middle .. 1 edge, side = 1 / -1
local function bladeFace(s, u, side, lift)
	local P, N, _, win, wout, th = bladeAt(s)
	local hw = (win + wout) / 2
	local mid = P + N * ((win - wout) / 2)
	return mid + N * (u * hw) + Vector3.zAxis * (side * (th * (1 - math.abs(u)) + (lift or 0.008)))
end
local function frameAlong(s)
	local _, N, T = bladeAt(s)
	return CFrame.fromMatrix(Vector3.zero, N, T)
end
local function xform(b, from, center, cf)
	for i = from, #b.verts do b.verts[i] = center + cf:VectorToWorldSpace(b.verts[i] - center) end
end

-- =====================================================================================================
-- the model
-- =====================================================================================================
M.themes[NAME] = ColorSequence.new({ ColorSequenceKeypoint.new(0, C(255, 255, 255)), ColorSequenceKeypoint.new(0.45, C(190, 140, 255)), ColorSequenceKeypoint.new(1, C(110, 200, 255)) })
M.customs[NAME] = function()
	local list = {}
	local function addB(b) list[#list + 1] = b return b end
	local sky = addB(M.newBuilder(Enum.Material.SmoothPlastic))
	local nebula = addB(M.newBuilder(Enum.Material.Neon)); nebula.transparency = 0.45
	local star = addB(M.newBuilder(Enum.Material.Neon))
	star.fx = { light = C(190, 160, 255), range = 16, brightness = 2.4, particles = {
		{ color = ColorSequence.new(C(255, 255, 255), C(170, 190, 255)), rate = 46, life = NumberRange.new(1, 2), speed = NumberRange.new(0.05, 0.4), size = NS(0.13, 0), texture = TEX_SPARK, rotSpeed = NumberRange.new(-40, 40) },
		{ color = ColorSequence.new(C(190, 80, 255), C(40, 160, 220)), rate = 10, life = NumberRange.new(1.4, 2.4), speed = NumberRange.new(0, 0.2), size = NS(0.9, 1.9), texture = TEX_SMOKE, transparency = NS(0.8, 1), emission = 0.7 },
		{ color = ColorSequence.new(C(255, 255, 255), C(120, 200, 255)), rate = 6, life = NumberRange.new(0.3, 0.5), speed = NumberRange.new(4, 7), size = NS(0.09, 0), texture = TEX_SPARK, drag = 2 },
	} }
	local silver = addB(M.newBuilder(Enum.Material.Metal))
	local SLV = C(205, 210, 230)
	local skyCols = { { 0, C(6, 8, 34) }, { 0.3, C(30, 12, 70) }, { 0.6, C(60, 14, 80) }, { 0.85, C(14, 40, 80) }, { 1, C(20, 70, 110) } }
	local nebCols = { { 0, C(120, 50, 255) }, { 0.3, C(255, 60, 200) }, { 0.55, C(150, 70, 255) }, { 0.8, C(40, 200, 255) }, { 1, C(220, 240, 255) } }

	-- ---------- the crescent blade ----------
	local rings, cols = {}, {}
	local NB = 72
	for i = 0, NB do
		local s = i / NB
		local P, N, _, win, wout, th = bladeAt(s)
		local mid = P + N * ((win - wout) / 2)
		rings[#rings + 1] = { P - N * wout, mid + Vector3.zAxis * th, P + N * win, mid - Vector3.zAxis * th }
		cols[#cols + 1] = lerpList(skyCols, s)
	end
	sky:loft(rings, cols, true, true)
	-- nebula gas drifting over both faces
	for _, sz in ipairs({ 1, -1 }) do
		local nr, nc = {}, {}
		for s = 0.04, 0.9, 0.012 do
			local uc = math.sin(s * 9) * 0.25
			local wv = 0.32 + 0.18 * math.sin(s * 13 + 1)
			local ring = { bladeFace(s, uc - wv, sz, 0.004), bladeFace(s, uc, sz, 0.007), bladeFace(s, uc + wv, sz, 0.004) }
			if sz < 0 then ring = { ring[3], ring[2], ring[1] } end
			nr[#nr + 1] = ring
			nc[#nc + 1] = lerpList(nebCols, s)
		end
		nebula:loft(nr, nc, false, false)
	end
	-- the cutting edge burns moon-white, the spine glows faint
	local edge = addB(M.newBuilder(Enum.Material.Neon))
	edge.fx = { light = C(200, 220, 255), range = 10, brightness = 1.6, particles = {
		{ color = ColorSequence.new(C(235, 245, 255), C(150, 170, 255)), rate = 30, life = NumberRange.new(0.6, 1.2), speed = NumberRange.new(0.1, 0.5), size = NS(0.1, 0), texture = TEX_SPARK, accel = Vector3.new(0, -0.6, 0) },
	} }
	local eIn, eOut = {}, {}
	for i = 2, NB do
		local s = i / NB
		local P, N, _, win, wout = bladeAt(s)
		eIn[#eIn + 1] = P + N * win; eOut[#eOut + 1] = P - N * wout
	end
	edge:tube(eIn, { { 0, 0.03 }, { 0.85, 0.022 }, { 1, 0 } }, { { 0, C(255, 255, 255) }, { 0.5, C(200, 225, 255) }, { 1, C(190, 150, 255) } }, { seg = 5, sub = 1 })
	star:tube(eOut, { { 0, 0.016 }, { 1, 0 } }, C(220, 220, 255), { seg = 4, sub = 1 })
	-- a sky full of stars on both faces
	for i = 1, 130 do
		local s = SR:NextNumber(0.05, 0.93)
		local u = SR:NextNumber(-0.85, 0.85)
		local side = (i % 2 == 0) and 1 or -1
		local r = 0.012 + SR:NextNumber() * 0.02
		local roll = SR:NextNumber()
		star:gem(bladeFace(s, u, side), r, r, r * 0.4, roll < 0.25 and C(255, 190, 250) or (roll < 0.5 and C(170, 220, 255) or C(255, 255, 255)))
	end
	-- constellations, both faces
	local shapes = {
		{ { 0.1, -0.5 }, { 0.14, 0.1 }, { 0.19, -0.2 }, { 0.23, 0.45 }, { 0.27, 0.0 } },
		{ { 0.34, 0.5 }, { 0.38, -0.1 }, { 0.43, 0.3 }, { 0.46, -0.45 } },
		{ { 0.55, -0.4 }, { 0.6, 0.35 }, { 0.65, -0.1 }, { 0.7, 0.4 }, { 0.74, -0.2 } },
		{ { 0.8, 0.2 }, { 0.85, -0.3 }, { 0.89, 0.15 } },
	}
	for _, cs in ipairs(shapes) do
		for _, side in ipairs({ 1, -1 }) do
			local pts = {}
			for i, q in ipairs(cs) do
				pts[i] = bladeFace(q[1], q[2], side, 0.012)
				star:gem(pts[i], 0.04, 0.04, 0.016, C(255, 255, 255))
			end
			for i = 1, #pts - 1 do star:tube({ pts[i], pts[i + 1] }, 0.007, C(170, 190, 255), { seg = 3, sub = 1 }) end
		end
	end
	-- the phases of the moon along the spine: new -> full, each on a little stalk
	local moonLit = addB(M.newBuilder(Enum.Material.Neon))
	local moonDark = addB(M.newBuilder(Enum.Material.SmoothPlastic))
	for k = 0, 6 do
		local s = 0.14 + k * 0.09
		local P, N, T, _, wout = bladeAt(s)
		local base = P - N * wout
		local c = P - N * (wout + 0.15)
		silver:tube({ base, c - (c - base).Unit * 0.06 }, 0.012, SLV, { seg = 5 })
		local r = 0.07
		sphere(moonLit, c, r, C(235, 240, 255), 6, 8)
		if k < 6 then sphere(moonDark, c + T * (r * 2.05 * k / 6) + Vector3.zAxis * 0.0, r * 1.04, C(10, 10, 28), 6, 8) end
	end
	-- an orbit arc beyond the spine, joined by struts, with stars riding it
	local arcB = addB(M.newBuilder(Enum.Material.Neon)); arcB.transparency = 0.15
	local arc = {}
	for s = 0.08, 0.87, 0.02 do
		local P, N, _, _, wout = bladeAt(s)
		arc[#arc + 1] = P - N * (wout + 0.34)
	end
	arcB:tube(arc, { { 0, 0.004 }, { 0.1, 0.014 }, { 0.9, 0.014 }, { 1, 0.004 } }, { { 0, C(150, 170, 255) }, { 0.5, C(220, 180, 255) }, { 1, C(140, 210, 255) } }, { seg = 4, sub = 1 })
	for _, s in ipairs({ 0.12, 0.33, 0.55, 0.77 }) do
		local P, N, _, _, wout = bladeAt(s)
		silver:tube({ P - N * wout, P - N * (wout + 0.34) }, 0.01, SLV, { seg = 4 })
		star:gem(P - N * (wout + 0.34), 0.04, 0.04, 0.04, C(255, 255, 255))
	end
	-- a spiral galaxy wrapped round the blade
	do
		local s = 0.47
		local P, N, _, win, wout = bladeAt(s)
		local gc = P + N * ((win - wout) / 2)
		local gal = addB(M.newBuilder(Enum.Material.Neon))
		gal.anim = 'spin'; gal.speed = 1.1; gal.tilt = frameAlong(s) * CFrame.Angles(rad(16), 0, rad(-8))
		for armI = 0, 1 do
			local pts = {}
			for i = 0, 28 do
				local t = i / 28
				local a = armI * math.pi + t * math.pi * 2.3
				local r = 0.15 + t * 0.62
				pts[#pts + 1] = gc + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
				if i % 3 == 0 then gal:gem(pts[#pts], 0.032, 0.022, 0.032, t < 0.5 and C(255, 220, 255) or C(150, 200, 255)) end
			end
			gal:tube(pts, { { 0, 0.036 }, { 1, 0.004 } }, { { 0, C(255, 230, 255) }, { 0.5, C(220, 110, 255) }, { 1, C(70, 170, 255) } }, { seg = 4, sub = 1 })
		end
	end
	-- moons orbiting the blade (two with their orbit drawn)
	for k, s in ipairs({ 0.24, 0.62, 0.8 }) do
		local P, N, _, win, wout = bladeAt(s)
		local c = P + N * ((win - wout) / 2)
		local R = (win + wout) / 2 + 0.26
		local tilt = frameAlong(s) * CFrame.Angles(rad(12 + k * 9), 0, rad(k % 2 == 0 and 14 or -14))
		if k ~= 2 then
			local path = addB(M.newBuilder(Enum.Material.Neon)); path.transparency = 0.5
			local from = #path.verts + 1
			torus(path, c, R, 0.005, 40, 3, C(150, 160, 230))
			xform(path, from, c, tilt)
		end
		local mb = addB(M.newBuilder(Enum.Material.Neon))
		mb.anim = 'orbit'; mb.axis = c; mb.tilt = tilt; mb.speed = (k % 2 == 0) and -1.5 or 1.2; mb.phase = k * 1.7
		sphere(mb, c + Vector3.new(R, 0, 0), 0.05, ({ C(240, 240, 255), C(255, 200, 240), C(180, 230, 255) })[k], 6, 8)
	end
	-- comet star blazing at the tip, with a short tail of stars streaming back along the hook
	do
		local P, _, T = bladeAt(1)
		local tip = addB(M.newBuilder(Enum.Material.Neon))
		tip.anim = 'pulse'; tip.speed = 3.2; tip.amp = 0.16
		local tp = P + T * 0.05
		tip:gem(tp, 0.08, 0.08, 0.08, C(255, 255, 255))
		tip:gem(tp, 0.02, 0.45, 0.02, C(220, 230, 255))
		tip:gem(tp, 0.42, 0.02, 0.02, C(220, 230, 255))
		tip:gem(tp, 0.02, 0.02, 0.32, C(220, 230, 255))
		for i = 1, 5 do star:gem(bladeFace(1 - i * 0.025, 0, (i % 2 == 0) and 1 or -1, 0.02), 0.03 - i * 0.004, 0.03 - i * 0.004, 0.012, C(220, 235, 255)) end
	end
	-- the counter-blade behind the head: a small dark crescent, the moon's far side
	do
		local pts, ptsE = {}, {}
		for i = 0, 14 do
			local t = i / 14
			local p = SUN + V(-0.18 - 1.15 * t, 0.12 - 0.6 * t ^ 1.7, 0)
			pts[#pts + 1] = p; ptsE[#ptsE + 1] = p + V(0.04 * (1 - t), -0.05 * (1 - t), 0)
		end
		sky:tube(pts, { { 0, 0.13 }, { 0.6, 0.08 }, { 1, 0 } }, { { 0, C(30, 12, 70) }, { 1, C(14, 40, 80) } }, { seg = 6, w = 1.6, d = 0.5 })
		star:tube(ptsE, { { 0, 0.02 }, { 1, 0 } }, C(220, 225, 255), { seg = 4 })
	end

	-- ---------- the orrery at the head ----------
	local sun = addB(M.newBuilder(Enum.Material.Neon))
	sun.anim = 'pulse'; sun.speed = 2.2; sun.amp = 0.06
	sphere(sun, SUN, 0.24, { { 0, C(255, 255, 230) }, { 1, C(255, 170, 60) } }, 8, 12)
	sun.fx = { light = C(255, 200, 120), range = 14, brightness = 2.2, particles = {
		{ color = ColorSequence.new(C(255, 245, 210), C(255, 140, 50)), rate = 14, life = NumberRange.new(0.5, 1), speed = NumberRange.new(0.3, 0.9), size = NS(0.12, 0), texture = TEX_SPARK },
	} }
	local corona = addB(M.newBuilder(Enum.Material.Neon)); corona.transparency = 0.7
	corona.anim = 'swell'; corona.speed = 1.6; corona.amp = 0.25
	sphere(corona, SUN, 0.4, C(255, 190, 90), 8, 12)
	local planets = {
		{ R = 0.45, r = 0.045, col = { { 0, C(200, 120, 90) }, { 1, C(140, 70, 50) } }, speed = 2.8, tilt = CFrame.Angles(rad(78), 0, rad(12)) },
		{ R = 0.6, r = 0.06, col = { { 0, C(255, 210, 140) }, { 1, C(220, 150, 80) } }, speed = 2.1, tilt = CFrame.Angles(rad(64), 0, rad(-22)) },
		{ R = 0.78, r = 0.07, col = { { 0, C(90, 180, 255) }, { 0.5, C(60, 200, 120) }, { 1, C(60, 120, 255) } }, speed = 1.6, tilt = CFrame.Angles(rad(82), 0, rad(28)), moon = true },
		{ R = 0.95, r = 0.055, col = { { 0, C(255, 110, 80) }, { 1, C(170, 50, 40) } }, speed = 1.25, tilt = CFrame.Angles(rad(70), 0, rad(-8)) },
		{ R = 1.15, r = 0.11, col = { { 0, C(240, 210, 160) }, { 0.3, C(200, 150, 100) }, { 0.6, C(240, 200, 150) }, { 1, C(180, 120, 80) } }, speed = 0.8, tilt = CFrame.Angles(rad(86), 0, rad(34)), ringed = true },
		{ R = 1.32, r = 0.065, col = { { 0, C(170, 240, 255) }, { 1, C(90, 160, 255) } }, speed = 0.55, tilt = CFrame.Angles(rad(74), 0, rad(-30)) },
	}
	for k, pl in ipairs(planets) do
		local path = addB(M.newBuilder(Enum.Material.Neon)); path.transparency = 0.35
		local from = #path.verts + 1
		torus(path, SUN, pl.R, 0.005, 56, 3, C(140, 150, 230))
		xform(path, from, SUN, pl.tilt)
		local pb = addB(M.newBuilder(Enum.Material.SmoothPlastic))
		pb.anim = 'orbit'; pb.axis = SUN; pb.tilt = pl.tilt; pb.speed = pl.speed; pb.phase = k * 1.9
		local P = SUN + Vector3.new(pl.R, 0, 0)
		sphere(pb, P, pl.r, pl.col, 7, 10)
		if pl.ringed then
			torus(pb, P, pl.r * 1.75, 0.012, 22, 4, C(245, 225, 180))
			torus(pb, P, pl.r * 1.45, 0.008, 22, 4, C(200, 170, 130))
		end
		if pl.moon then sphere(pb, P + Vector3.new(0.12, 0.04, 0.05), 0.022, C(230, 230, 240), 5, 6) end
	end
	local belt = addB(M.newBuilder(Enum.Material.SmoothPlastic))
	belt.anim = 'spin'; belt.speed = 0.9; belt.tilt = CFrame.Angles(rad(80), 0, rad(5))
	for i = 1, 40 do
		local a = i / 40 * math.pi * 2 + SR:NextNumber() * 0.15
		local r = 1.05 + (SR:NextNumber() - 0.5) * 0.08
		local sz = 0.009 + SR:NextNumber() * 0.012
		belt:gem(SUN + Vector3.new(math.cos(a) * r, (SR:NextNumber() - 0.5) * 0.04, math.sin(a) * r), sz, sz * 0.8, sz, C(170 + SR:NextInteger(0, 40), 150, 130))
	end
	-- armillary rings turning around the whole system
	for k, spec in ipairs({ { 1.55, CFrame.Angles(rad(90), 0, rad(20)), 0.35 }, { 1.65, CFrame.Angles(rad(30), rad(10), rad(-60)), -0.27 } }) do
		local ar = addB(M.newBuilder(Enum.Material.Metal))
		ar.anim = 'spin'; ar.speed = spec[3]; ar.tilt = spec[2]
		torus(ar, SUN, spec[1], 0.022, 72, 5, SLV, { n = 12, len = 0.08, r = 0.016, color = C(235, 235, 255) })
		local ag = addB(M.newBuilder(Enum.Material.Neon)); ag.transparency = 0.25
		ag.anim = 'spin'; ag.speed = spec[3]; ag.tilt = spec[2]
		torus(ag, SUN, spec[1] - 0.05, 0.006, 72, 3, k == 1 and C(200, 170, 255) or C(140, 210, 255))
	end
	-- the silver crescent cradling the sun on top of the snath
	for _, sx in ipairs({ 1, -1 }) do
		local pts = {}
		for i = 0, 10 do
			local a = rad(-90 + 150 * i / 10)
			pts[#pts + 1] = SUN + V(sx * math.cos(a) * 0.34, math.sin(a) * 0.34, 0)
		end
		silver:tube(pts, { { 0, 0.045 }, { 0.7, 0.03 }, { 1, 0 } }, SLV, { seg = 6 })
	end
	torus(silver, V(0, 6.98, 0), 0.12, 0.03, 24, 6, SLV, { n = 8, len = 0.06, r = 0.015 })

	-- ---------- the snath ----------
	sky:tube({ V(0, 1.15), V(0, 4.0), V(0, 7.0) }, { { 0, 0.09 }, { 1, 0.078 } }, { { 0, C(10, 10, 40) }, { 0.5, C(36, 14, 72) }, { 1, C(16, 40, 86) } }, { seg = 10, sub = 2 })
	for i = 1, 46 do
		local y = SR:NextNumber(1.4, 6.8)
		local a = SR:NextNumber(0, math.pi * 2)
		local r = 0.088 - (y - 1.15) / 5.85 * 0.01
		local sz = 0.01 + SR:NextNumber() * 0.014
		star:gem(V(math.cos(a) * r, y, math.sin(a) * r), sz, sz, sz, (i % 3 == 0) and C(200, 220, 255) or C(255, 255, 255))
	end
	local hx = addB(M.newBuilder(Enum.Material.Neon)); hx.transparency = 0.25
	hx.anim = 'spin'; hx.speed = 0.8
	for strand = 0, 1 do
		local pts = {}
		for i = 0, 90 do
			local t = i / 90
			local a = strand * math.pi + t * math.pi * 2 * 5
			local y = 1.35 + t * 5.4
			local r = 0.1 - t * 0.01
			pts[#pts + 1] = V(math.cos(a) * r, y, math.sin(a) * r)
		end
		hx:tube(pts, 0.014, nebCols, { seg = 4, sub = 1 })
	end
	for _, y in ipairs({ 3.1, 5.1 }) do torus(silver, V(0, y, 0), 0.1, 0.028, 24, 6, SLV, { n = 6, len = 0.05, r = 0.014 }) end
	for k, spec in ipairs({ { 2.4, 0.3, CFrame.Angles(rad(18), 0, rad(12)), 1.5 }, { 4.3, 0.27, CFrame.Angles(rad(-22), 0, rad(-10)), -1.2 } }) do
		local y, R = spec[1], spec[2]
		local path = addB(M.newBuilder(Enum.Material.Neon)); path.transparency = 0.5
		local from = #path.verts + 1
		torus(path, V(0, y, 0), R, 0.004, 36, 3, C(150, 160, 230))
		xform(path, from, V(0, y, 0), spec[3])
		local mb = addB(M.newBuilder(Enum.Material.Neon))
		mb.anim = 'orbit'; mb.axis = V(0, y, 0); mb.tilt = spec[3]; mb.speed = spec[4]; mb.phase = k * 2.3
		sphere(mb, V(R, y, 0), 0.04, k == 1 and C(240, 240, 255) or C(200, 220, 255), 6, 8)
	end

	-- ---------- the grip: the Orrery handle you picked ----------
	M.buildOrreryHandle((G.MFOrreryHandle) or 'Starbound II', list, sky, star)
	return list
end
M.styleOf[NAME] = 'scythe'
-- ways to hold it (picked in the Scythe tab, G.MFScytheHold). The one-handed ones were solved in game: the arm
-- pose is set, then S.gripHand places the scythe in the right hand so the snath points where it should.
-- The Reaper swings still use the two-handed guard; the stance only changes how it rests between swings.
local function GH(...) return CFrame.new(...) end
S.gripIdleOnly = S.gripIdleOnly or {}
S.holds.scytheShoulder = { -- resting back over the right shoulder, the blade hanging down behind you
	RShoulder = { 40, 0, 12 }, RElbow = { 105, 0, 0 }, RWrist = { 0, 0, 0 }, Grip = { 0, 0, 0 } }
S.gripHand[S.holds.scytheShoulder] = GH(-0.1532, -0.1393, 0.1285, -0.2321, 0.7658, -0.5997, 0.9412, 0.0213, -0.3372, -0.2455, -0.6427, -0.7257)
S.holds.scytheGrim = { -- the grim reaper: snath planted upright at your side, the blade hooked forward over your head
	RShoulder = { 35, 0, 18 }, RElbow = { 55, 0, 0 }, RWrist = { 0, 0, 0 }, Grip = { 0, 0, 0 } }
S.gripHand[S.holds.scytheGrim] = GH(-0.5851, -0.1755, 1.9121, -0.6547, 0.2926, 0.6970, -0.7245, 0.0202, -0.6890, -0.2157, -0.9560, 0.1987) * CFrame.new(0, 0.5, 0)
S.holds.scytheDrag = { -- trailing low behind you, the blade skimming the ground
	RShoulder = { -22, 0, 12 }, RElbow = { 12, 0, 0 }, RWrist = { 0, 0, 0 }, Grip = { 0, 0, 0 } }
S.gripHand[S.holds.scytheDrag] = GH(0, -0.135, 0, 0.7446, 0.5739, -0.3408, 0.0571, -0.5634, -0.8242, -0.6650, 0.5943, -0.4523)
S.holds.scytheRaised = { -- raised high behind you, the blade curling forward over your head
	RShoulder = { 165, 0, 8 }, RElbow = { 15, 0, 0 }, RWrist = { 0, 0, 0 }, Grip = { 0, 0, 0 } }
S.gripHand[S.holds.scytheRaised] = GH(0, -0.135, 0, -0.6937, -0.0355, 0.7194, -0.4295, -0.7813, -0.4528, 0.5781, -0.6231, 0.5268)
for _, k in ipairs({ 'scytheShoulder', 'scytheGrim', 'scytheDrag', 'scytheRaised' }) do S.gripIdleOnly[S.holds[k]] = true end
S.scytheHolds = { { 'Reaper guard', 'scythe' }, { 'Shoulder rest', 'scytheShoulder' }, { 'Grim stance', 'scytheGrim' }, { 'Trailing', 'scytheDrag' }, { 'Raised', 'scytheRaised' } }
function S.setScytheHold(key)
	key = S.holds[key or ''] and key or 'scythe'
	G.MFScytheHold = key
	S.designHold[NAME] = key
end
S.setScytheHold(G.MFScytheHold or 'scytheGrim')
do
	local have = false
	for _, n in ipairs(M.customOrder) do if n == NAME then have = true end end
	if not have then
		local at = #M.customOrder + 1
		for i, n in ipairs(M.customOrder) do if n == 'Celestial Orrery (classic)' then at = i + 1 end end
		table.insert(M.customOrder, at, NAME)
	end
end

-- =====================================================================================================
-- shared helpers
-- =====================================================================================================
local function myRoot()
	local ch = lp.Character
	return ch and ch:FindFirstChild('HumanoidRootPart'), ch and ch:FindFirstChildOfClass('Humanoid')
end
local function equipped() return G.MeshForgeDesign == NAME and G.MeshForgeConn ~= nil end
local function flatLook(cf)
	local l = Vector3.new(cf.LookVector.X, 0, cf.LookVector.Z)
	return l.Magnitude > 0.01 and l.Unit or Vector3.zAxis
end
local function weaponParts()
	local ci = workspace:FindFirstChild('CharacterItems')
	local f = ci and ci:FindFirstChild(tostring(lp.UserId))
	f = f and f:FindFirstChild('RightWeapon')
	if not f then return nil, {} end
	local out = {}
	for _, d in ipairs(f:GetChildren()) do
		if d:IsA('BasePart') and d:GetAttribute('_MeshForge') then out[#out + 1] = d end
	end
	return f:FindFirstChild('Handle', true), out
end
-- the swing moves (MeshForge_M1 Reaper set) played as body motion inside the ultimates
local function move(name, dur)
	if not S.swings[name] then return end
	pcall(S.play, name, { replace = true, base = S.holds.scythe, duration = dur })
end
local function pinnedNow()
	return typeof(G.SB2DivePinPos) == 'Vector3' or G.SB2CombatAnchorHolding == true or G.SB2AutoFloorDodgeOn == true
end
local function streak(from, to, col, life, width)
	local len = (to - from).Magnitude
	local p = fxPart({ Material = Enum.Material.Neon, Color = col, Size = Vector3.new(width or 0.12, width or 0.12, math.max(0.5, len * 0.25)), CFrame = CFrame.lookAt(from, to) })
	TweenService:Create(p, TweenInfo.new(life, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { CFrame = CFrame.lookAt(to, to + (to - from)), Size = Vector3.new(0.03, 0.03, math.max(0.5, len * 0.4)), Transparency = 0.5 }):Play()
	Debris:AddItem(p, life + 0.05)
	return p
end
local function ball(col, size, mat, tr)
	return fxPart({ Shape = Enum.PartType.Ball, Material = mat or Enum.Material.Neon, Color = col, Size = Vector3.one * size, Transparency = tr or 0 })
end
local function light(parent, col, range, bright)
	local l = Instance.new('PointLight'); l.Color = col; l.Range = range; l.Brightness = bright; l.Shadows = false; l.Parent = parent
	return l
end
local function flatRing(pos, col, r0, r1, life, tr0)
	local r = ringPart(); r.Color = col
	local bs = r.Size
	r.CFrame = CFrame.new(pos); r.Size = Vector3.new(bs.X * r0, bs.Y * 1.5, bs.Z * r0); r.Transparency = tr0 or 0.05; r.Parent = FX
	TweenService:Create(r, TweenInfo.new(life, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Size = Vector3.new(bs.X * r1, bs.Y * 3, bs.Z * r1), Transparency = 1 }):Play()
	Debris:AddItem(r, life + 0.05)
	return r
end
-- a crescent laid at cf (it opens toward +Z of cf, the arc bulges toward -Z), radius R
local function crescentAt(kind, cf, R, tr)
	local c = crescentMesh(kind)
	local bs = c.Size
	c.CFrame = cf; c.Size = Vector3.new(bs.X * R, bs.Y, bs.Z * R); c.Transparency = tr or 0; c.Parent = FX
	return c, bs
end

-- a spectral copy of the equipped scythe that can be moved and scaled freely
local function ghostScythe(opts)
	opts = opts or {}
	local _, parts = weaponParts()
	if #parts == 0 then return nil end
	local w0 = parts[1]:FindFirstChildOfClass('Weld')
	local ref = w0 and w0.Part0
	if not ref then return nil end
	local refCF = ref.CFrame
	local g = { copies = {}, hidden = {}, scale = opts.scale or 1 }
	local folder = Instance.new('Folder'); folder.Name = 'MFScytheGhost'; folder.Parent = FX
	g.folder = folder
	for _, p in ipairs(parts) do
		local c = p:Clone()
		for _, d in ipairs(c:GetDescendants()) do
			if d:IsA('JointInstance') or d:IsA('WeldConstraint') or d:IsA('Light') or d:IsA('Trail') or d:IsA('Beam') or (d:IsA('ParticleEmitter') and not opts.keepParticles) then d:Destroy() end
		end
		c.Anchored = true; c.CanCollide = false; c.CanQuery = false; c.CanTouch = false; c.CastShadow = false; c.LocalTransparencyModifier = 0
		if opts.transparency then c.Transparency = math.max(c.Transparency, opts.transparency) end
		c.Parent = folder
		g.copies[#g.copies + 1] = { part = c, rel = refCF:ToObjectSpace(p.CFrame), size = p.Size, tr = c.Transparency }
		if opts.hideReal then
			g.hidden[p] = true; p.LocalTransparencyModifier = 1
			for _, d in ipairs(p:GetDescendants()) do
				if (d:IsA('ParticleEmitter') or d:IsA('Light') or d:IsA('Trail') or d:IsA('Beam')) and d.Enabled then g.hidden[d] = true; d.Enabled = false end
			end
		end
	end
	-- H = the frame of the grip (design origin); scale grows the whole scythe about it
	function g:set(H, scale)
		scale = scale or self.scale
		self.scale = scale; self.H = H
		for _, c in ipairs(self.copies) do
			if c.part.Parent then
				c.part.Size = c.size * scale
				c.part.CFrame = H * CFrame.new(c.rel.Position * scale) * c.rel.Rotation
			end
		end
	end
	function g:fade(extra)
		for _, c in ipairs(self.copies) do if c.part.Parent then c.part.Transparency = c.tr + (1 - c.tr) * extra end end
	end
	function g:point(designPos) return self.H * (designPos * self.scale) end
	function g:destroy()
		for inst in pairs(self.hidden) do
			if inst.Parent then if inst:IsA('BasePart') then inst.LocalTransparencyModifier = 0 else inst.Enabled = true end end
		end
		self.hidden = {}
		if self.folder then self.folder:Destroy() end
	end
	return g
end
-- the frame that puts the scythe's centre (roughly the middle of the head) at `pos`, rotated by `rot`
local SC_CENTER = V(1.4, 6.2, 0)
local function centredAt(pos, rot, scale)
	return CFrame.new(pos) * rot * CFrame.new(-SC_CENTER * scale)
end

-- =====================================================================================================
-- the Harvest Moon
-- =====================================================================================================
local HARVEST_MAX = 8
G.MFScytheHarvest = G.MFScytheHarvest or 0
local moon -- { folder, core, glow, pips, light }
local function killMoon()
	if moon and moon.folder then pcall(function() moon.folder:Destroy() end) end
	moon = nil
	local f = workspace.CurrentCamera:FindFirstChild('MFScytheMoon'); if f then f:Destroy() end
end
-- a moon floating above your head: it glows brighter and fuller as the harvest fills, and a ring of
-- eight stars around it lights up one by one. Full = it blazes white, pulses and the stars spin.
local function makeMoon()
	killMoon()
	local folder = Instance.new('Folder'); folder.Name = 'MFScytheMoon'; folder.Parent = workspace.CurrentCamera
	local function mk(props)
		local p = Instance.new('Part'); p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.CastShadow = false
		for k, v in pairs(props) do p[k] = v end
		p:SetAttribute('_MeshForge', true)
		p.Parent = folder
		return p
	end
	local m = { folder = folder, pips = {} }
	m.core = mk({ Shape = Enum.PartType.Ball, Material = Enum.Material.Neon, Color = C(120, 100, 200), Size = Vector3.one * 0.5 })
	m.glow = mk({ Shape = Enum.PartType.Ball, Material = Enum.Material.Neon, Color = C(160, 150, 255), Size = Vector3.one * 0.8, Transparency = 0.85 })
	m.light = light(m.core, C(200, 210, 255), 8, 0.4)
	for i = 1, HARVEST_MAX do
		m.pips[i] = mk({ Material = Enum.Material.Neon, Color = C(70, 70, 110), Size = Vector3.new(0.09, 0.09, 0.09), Transparency = 0.5 })
	end
	local e = Instance.new('ParticleEmitter')
	e.Texture = TEX_SPARK; e.Color = ColorSequence.new(C(255, 255, 255), C(170, 160, 255)); e.LightEmission = 1; e.LightInfluence = 0
	e.Size = NS(0.4, 0); e.Lifetime = NumberRange.new(0.6, 1.2); e.Rate = 0; e.Speed = NumberRange.new(0.2, 0.5); e.SpreadAngle = Vector2.new(180, 180)
	e.Parent = m.core
	m.emitter = e
	m.pos = nil; m.shown = 0
	moon = m
end
local fullAt = nil
local function harvestPhase() return math.clamp((G.MFScytheHarvest or 0) / HARVEST_MAX, 0, 1) end
if G.MFScytheMoonConn then G.MFScytheMoonConn:Disconnect() end
local DIM, BRIGHT, FULLC = C(90, 80, 170), C(215, 225, 255), C(255, 250, 235)
G.MFScytheMoonConn = RunService.RenderStepped:Connect(function(dt)
	local root = myRoot()
	local want = equipped() and root ~= nil and G.MFScytheMoonOn ~= false and not G.MFScytheMoonGone
	if not want then if moon then killMoon() end return end
	if not moon then pcall(makeMoon) if not moon then return end end
	local cam = workspace.CurrentCamera
	local rc = root.CFrame
	local target = rc.Position + Vector3.new(0, 12.5, 0)
	moon.pos = moon.pos and moon.pos:Lerp(target, 1 - math.exp(-dt * 8)) or target
	local t = os.clock()
	local p = moon.pos + Vector3.new(0, math.sin(t * 1.4) * 0.4, 0)
	local toCam = (cam.CFrame.Position - p).Unit
	local right = cam.CFrame.RightVector
	local up = right:Cross(toCam)
	local ph = harvestPhase()
	moon.shown = moon.shown + (ph - moon.shown) * (1 - math.exp(-dt * 6))
	local full = ph >= 1
	local pulse = full and (0.5 + 0.5 * math.sin(t * 6)) or 0
	local k = moon.shown
	moon.core.CFrame = CFrame.new(p)
	moon.core.Size = Vector3.one * (2.6 + 1.4 * k + pulse * 0.3)
	moon.core.Color = full and FULLC or DIM:Lerp(BRIGHT, k)
	moon.glow.CFrame = CFrame.new(p)
	moon.glow.Size = Vector3.one * (4.4 + 3 * k + pulse * 2.4)
	moon.glow.Transparency = full and (0.6 - pulse * 0.2) or (0.9 - 0.15 * k)
	moon.light.Brightness = 0.3 + k + pulse * 1.5
	moon.light.Range = 20 + k * 20
	moon.emitter.Rate = full and 14 or 0
	local spin = t * (full and 2.2 or 0.6)
	for i, pip in ipairs(moon.pips) do
		local a = spin + (i - 1) / HARVEST_MAX * math.pi * 2
		local on = i <= (G.MFScytheHarvest or 0)
		pip.CFrame = CFrame.lookAt(p + (right * math.cos(a) + up * math.sin(a)) * 3.8, p) * CFrame.Angles(0, 0, rad(45))
		pip.Color = on and (full and C(255, 235, 190) or C(225, 230, 255)) or C(70, 70, 110)
		pip.Size = on and Vector3.new(0.6, 0.6, 0.6) or Vector3.new(0.38, 0.38, 0.38)
		pip.Transparency = on and 0 or 0.55
	end
	if full and not fullAt then
		fullAt = t
		sfxFx('chargeUp', 0.5, 1.4, { reverb = 1.5 })
		sparkle(p, ColorSequence.new(Color3.new(1, 1, 1), C(255, 230, 170)), 24, NumberRange.new(3, 7), 0.25)
	elseif not full then
		fullAt = nil
	end
end)
local function moonPos() return moon and moon.pos end
local function addHarvest(from, n)
	if G.MFScytheUltimate then return end
	local before = G.MFScytheHarvest or 0
	G.MFScytheHarvest = math.min(HARVEST_MAX, before + (n or 1))
	local mp = moonPos()
	if mp and from and before < HARVEST_MAX then
		for _ = 1, 2 do
			local p = fxPart({ Shape = Enum.PartType.Ball, Material = Enum.Material.Neon, Color = C(235, 240, 255), Size = Vector3.one * 0.25, CFrame = CFrame.new(from) })
			local mid = (from + mp) / 2 + Vector3.new(SR:NextNumber(-2, 2), SR:NextNumber(1, 3), SR:NextNumber(-2, 2))
			local t0 = os.clock()
			task.spawn(function()
				while p.Parent do
					local e = math.min(1, (os.clock() - t0) / 0.45)
					local tgt = moonPos() or mp
					local a = from:Lerp(mid, e); local b = mid:Lerp(tgt, e)
					p.CFrame = CFrame.new(a:Lerp(b, e))
					if e >= 1 then sparkle(tgt, ColorSequence.new(Color3.new(1, 1, 1), C(190, 200, 255)), 8, NumberRange.new(2, 5), 0.2); p:Destroy() break end
					RunService.RenderStepped:Wait()
				end
			end)
		end
	end
end

-- =====================================================================================================
-- reaping effects (the M1 Reaper moves fire these while the scythe is out)
-- =====================================================================================================
local function reap(root, o)
	o = o or {}
	local look = flatLook(root.CFrame)
	local mid = root.Position + Vector3.new(0, o.height or 1.0, 0)
	local base = CFrame.lookAt(mid, mid + look) * CFrame.Angles(0, 0, rad(o.roll or SR:NextNumber(-18, 18)))
	local sweepDir = o.dir or ((SR:NextNumber() < 0.5) and 1 or -1)
	local R = (o.scale or 1) * 5.2
	-- a moon-white crescent that sweeps across in front of you, a violet one chasing it
	for i, spec in ipairs({ { 'thin', 0, 0 }, { 'wide', 0.25, 0.05 } }) do
		local c, bs = crescentAt(spec[1], base, R * 0.75, spec[2])
		local t0 = os.clock() + spec[3]
		local life = 0.3 + i * 0.04
		task.spawn(function()
			while c.Parent do
				local e = math.clamp((os.clock() - t0) / life, 0, 1)
				local ee = 1 - (1 - e) ^ 3
				local yaw = rad(70 - 140 * ee) * sweepDir
				local r = R * (0.75 + 0.45 * ee)
				c.CFrame = base * CFrame.Angles(0, yaw, 0)
				c.Size = Vector3.new(bs.X * r, bs.Y * (1 + ee * 0.5), bs.Z * r)
				c.Transparency = spec[2] + (1 - spec[2]) * (e ^ 2)
				if e >= 1 then c:Destroy() break end
				RunService.RenderStepped:Wait()
			end
		end)
	end
	-- moonlets whipping along the arc, stars shaken loose
	for k = 1, 3 do
		local p = planetPart(({ C(235, 240, 255), C(200, 180, 255), C(160, 210, 255) })[k]); p.Parent = FX
		local r0 = R * (0.8 + k * 0.1)
		local t0 = os.clock()
		local life = 0.26 + k * 0.03
		task.spawn(function()
			while p.Parent do
				local e = math.clamp((os.clock() - t0) / life, 0, 1)
				local a = rad(80 - 160 * (1 - (1 - e) ^ 2)) * sweepDir
				p.CFrame = base * CFrame.new(math.sin(a) * r0, 0, -math.cos(a) * r0)
				p.Transparency = e > 0.8 and (e - 0.8) * 5 or 0
				if e >= 1 then sparkle(p.Position, ColorSequence.new(p.Color, Color3.new(1, 1, 1)), 10, NumberRange.new(2, 6), 0.22); p:Destroy() break end
				RunService.RenderStepped:Wait()
			end
		end)
	end
	for k = 1, 7 do
		local a = rad(-70 + 140 * (k - 0.5) / 7)
		sparkle((base * CFrame.new(math.sin(a) * R, 0, -math.cos(a) * R)).Position, ColorSequence.new(Color3.new(1, 1, 1), C(170, 160, 255)), 5, NumberRange.new(2, 6), 0.22)
	end
	local fl = fxPart({ Transparency = 1, Size = Vector3.one * 0.2, CFrame = CFrame.new(mid + look * 3) })
	local l = light(fl, C(200, 200, 255), 18, 3)
	TweenService:Create(l, TweenInfo.new(0.35), { Brightness = 0 }):Play()
	Debris:AddItem(fl, 0.4)
	sfx('swoosh', 0.6, SR:NextNumber(0.85, 1.05), 0.1)
	return mid + look * R * 0.8
end
local function eclipseRing(root)
	local g = groundBelow(root.Position) or (root.Position - Vector3.new(0, 3, 0))
	flatRing(g + Vector3.new(0, 0.3, 0), C(235, 240, 255), 1, 14, 0.45)
	flatRing(g + Vector3.new(0, 0.4, 0), C(170, 130, 255), 1, 10, 0.55, 0.2)
	local spin = SR:NextNumber(0, math.pi * 2)
	for k = 1, 8 do
		local a = spin + k / 8 * math.pi * 2
		local dir = Vector3.new(math.cos(a), 0, math.sin(a))
		local p0 = root.Position + Vector3.new(0, 0.6, 0)
		local c, bs = crescentAt('thin', CFrame.lookAt(p0, p0 + dir), 1.5, 0)
		TweenService:Create(c, TweenInfo.new(0.4, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { CFrame = CFrame.lookAt(p0 + dir * 6, p0 + dir * 7), Size = Vector3.new(bs.X * 3.5, bs.Y, bs.Z * 3.5), Transparency = 1 }):Play()
		Debris:AddItem(c, 0.45)
	end
	sfx('windRush', 0.5, 1.2, 0.2)
end
local function starRise(root)
	local look = flatLook(root.CFrame)
	local p = root.Position + look * 3 + Vector3.new(0, 1, 0)
	pcall(cosmicSlashAt, p + Vector3.new(0, 1.5, 0), Vector3.new(0, 1, 0) + look * 0.3, 1.1)
	for k = 1, 12 do
		local q = p + Vector3.new(SR:NextNumber(-1.5, 1.5), 0, SR:NextNumber(-1.5, 1.5))
		streak(q, q + Vector3.new(SR:NextNumber(-1, 1), SR:NextNumber(7, 12), SR:NextNumber(-1, 1)), (k % 2 == 0) and Color3.new(1, 1, 1) or C(190, 170, 255), SR:NextNumber(0.3, 0.5), 0.1)
	end
	sparkle(p, ColorSequence.new(Color3.new(1, 1, 1), C(160, 180, 255)), 26, NumberRange.new(5, 12), 0.3)
end
local function lunarCrater(root)
	local look = flatLook(root.CFrame)
	local spot = root.Position + look * 4
	local g = groundBelow(spot) or (spot - Vector3.new(0, 3, 0))
	crater(g, C(190, 200, 255), 4.5)
	pcall(IMPACTS.shockwave, g, C(200, 190, 255), 2.4)
	local c, bs = crescentAt('wide', CFrame.lookAt(g + Vector3.new(0, 0.25, 0), g + Vector3.new(0, 0.25, 0) + look), 3, 0.1)
	TweenService:Create(c, TweenInfo.new(0.5, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Size = Vector3.new(bs.X * 9, bs.Y, bs.Z * 9), Transparency = 1 }):Play()
	Debris:AddItem(c, 0.55)
	sparkle(g + Vector3.new(0, 1, 0), ColorSequence.new(Color3.new(1, 1, 1), C(170, 170, 255)), 45, NumberRange.new(8, 18), 0.4)
	sfx('boom', 0.6, 1.1, 0.2)
	shake(0.7, 12)
end

-- =====================================================================================================
-- ULTIMATES
-- =====================================================================================================
local function ultBegin(tint)
	if G.MFScytheUltimate then return nil end
	local root, hum = myRoot()
	if not (root and hum) then return nil end
	G.MFScytheUltimate = true
	local ground = groundBelow(root.Position) or (root.Position - Vector3.new(0, 3, 0))
	local cc = Instance.new('ColorCorrectionEffect'); cc.Name = 'MFScytheUlt'; cc.Parent = Lighting
	if tint then TweenService:Create(cc, TweenInfo.new(0.5), tint):Play() end
	local u = { root = root, hum = hum, ground = ground, hipOff = root.Position.Y - ground.Y, facing = root.CFrame - root.CFrame.Position,
		look = flatLook(root.CFrame), pinned = pinnedNow(), cc = cc, conns = {}, ghosts = {} }
	u.right = u.look:Cross(Vector3.yAxis).Unit
	function u.hold(cf)
		if u.pinned then return end
		root.AssemblyLinearVelocity = Vector3.zero; root.AssemblyAngularVelocity = Vector3.zero
		root.CFrame = cf
	end
	function u.lift(height, t)
		if u.pinned then return end
		local from = root.Position
		local to = ground + Vector3.new(0, u.hipOff + height, 0)
		local t0 = os.clock()
		while true do
			local e = math.min(1, (os.clock() - t0) / t)
			u.hold(CFrame.new(from:Lerp(to, 1 - (1 - e) ^ 3)) * u.facing)
			if e >= 1 then break end
			RunService.Heartbeat:Wait()
		end
	end
	function u.hover(seconds)
		local t1 = os.clock() + seconds
		local p = root.Position
		while os.clock() < t1 do
			u.hold(CFrame.new(p + Vector3.new(0, math.sin(os.clock() * 5) * 0.25, 0)) * u.facing)
			RunService.Heartbeat:Wait()
		end
	end
	function u.land(t)
		if u.pinned then return end
		local from = root.Position
		local to = ground + Vector3.new(0, u.hipOff, 0)
		local t0 = os.clock()
		while true do
			local e = math.min(1, (os.clock() - t0) / t)
			u.hold(CFrame.new(from:Lerp(to, e * e)) * u.facing)
			if e >= 1 then break end
			RunService.Heartbeat:Wait()
		end
	end
	return u
end
local function ultEnd(u)
	for _, c in ipairs(u.conns) do pcall(function() c:Disconnect() end) end
	for _, g in ipairs(u.ghosts) do pcall(function() g:destroy() end) end
	pcall(K.setLite, false)
	if not u.pinned then pcall(function() u.root.AssemblyLinearVelocity = Vector3.zero end) end
	pcall(function() TweenService:Create(u.cc, TweenInfo.new(1), { Brightness = 0, Contrast = 0, Saturation = 0, TintColor = Color3.new(1, 1, 1) }):Play() end)
	Debris:AddItem(u.cc, 1.2)
	G.MFScytheHarvest = 0
	G.MFScytheUltimate = false
end
local function run(u, label, fn)
	task.spawn(function()
		local ok, err = pcall(fn)
		if not ok then warn('[MeshForge] scythe ' .. label .. ': ' .. tostring(err)) end
		ultEnd(u)
	end)
	return true
end

-- ---------- I. TOTAL ECLIPSE ----------
-- the light drains out of the world; a sun hangs in front of you and the moon slides across it; at totality
-- the corona flares, you spin, and rings of moonlight and a wheel of crescents race out across the ground
local function ultEclipse()
	local u = ultBegin({ TintColor = C(170, 180, 255), Brightness = -0.15, Contrast = 0.2, Saturation = -0.2 })
	if not u then return false end
	return run(u, 'eclipse', function()
		pcall(K.setLite, true)
		local skyAt = u.root.Position + u.look * 70 + Vector3.new(0, 48, 0)
		local sunP = ball(C(255, 225, 160), 1, Enum.Material.Neon)
		sunP.CFrame = CFrame.new(skyAt)
		local sl = light(sunP, C(255, 220, 160), 60, 3)
		TweenService:Create(sunP, TweenInfo.new(0.7, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Size = Vector3.one * 16 }):Play()
		sfx('portal', 1, 0.7); sfxFx('orbStart', 0.9, 0.6, { reverb = 3 })
		task.wait(0.6)
		local toMe = (u.root.Position - skyAt).Unit
		local side = toMe:Cross(Vector3.yAxis).Unit
		local moonP = ball(C(6, 6, 16), 16.6, Enum.Material.SmoothPlastic)
		moonP.CFrame = CFrame.new(skyAt + side * 24 + toMe * 2)
		TweenService:Create(moonP, TweenInfo.new(2, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), { CFrame = CFrame.new(skyAt + toMe * 2) }):Play()
		TweenService:Create(u.cc, TweenInfo.new(2), { Brightness = -0.45, TintColor = C(140, 140, 220), Contrast = 0.35 }):Play()
		TweenService:Create(sl, TweenInfo.new(2), { Brightness = 0.5 }):Play()
		sfxFx('holeEnergy', 0.8, 0.6, { slide = 0.4, slideT = 2 })
		u.lift(10, 1.2)
		task.wait(0.8)
		-- totality: the corona, the diamond ring
		local corona = {}
		for i = 1, 3 do
			local r = ringPart(); r.Color = (i == 1) and C(255, 250, 235) or C(200, 190, 255)
			local bs = r.Size
			r.CFrame = CFrame.lookAt(skyAt, skyAt + toMe) * CFrame.Angles(rad(90), 0, 0)
			r.Size = Vector3.new(bs.X * 8.5, bs.Y * (4 - i), bs.Z * 8.5); r.Transparency = 0.1 * i; r.Parent = FX
			TweenService:Create(r, TweenInfo.new(0.5 + i * 0.25, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Size = Vector3.new(bs.X * (11 + i * 4), bs.Y * 2, bs.Z * (11 + i * 4)) }):Play()
			corona[#corona + 1] = r
		end
		local rays = {}
		for k = 1, 16 do
			local a = k / 16 * math.pi * 2
			local L = (k % 2 == 0) and 26 or 16
			local d = (side * math.cos(a) + Vector3.yAxis * math.sin(a))
			local ray = fxPart({ Material = Enum.Material.Neon, Color = C(255, 245, 225), Transparency = 0.3, Size = Vector3.new(0.6, 0.6, 1),
				CFrame = CFrame.lookAt(skyAt + d * 8.5 - toMe, skyAt + d * 30) })
			TweenService:Create(ray, TweenInfo.new(0.5, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Size = Vector3.new(0.4, 0.4, L), CFrame = CFrame.lookAt(skyAt + d * (8.5 + L / 2) - toMe, skyAt + d * 40) }):Play()
			rays[#rays + 1] = ray
		end
		sparkle(skyAt + side * 8.2 + Vector3.new(0, 2, 0) - toMe * 2, ColorSequence.new(Color3.new(1, 1, 1), C(255, 240, 210)), 80, NumberRange.new(10, 30), 1.6)
		sfx('judgement', 1, 0.8); sfxFx('crimson', 0.6, 0.6, { reverb = 4 })
		move('RE3 Death Spiral', 0.9)
		task.wait(0.35)
		-- the release
		u.land(0.18)
		pcall(K.setLite, false)
		local g = u.ground
		sfx('bigBoom', 1, 0.8); sfx('riftBlast', 0.8, 0.9)
		IMPACTS.nova(g, C(230, 235, 255), 7)
		crater(g, C(180, 190, 255), 7)
		pcall(K.setLite, true)
		for i = 1, 6 do
			task.delay((i - 1) * 0.12, function()
				flatRing(g + Vector3.new(0, 0.4, 0), (i % 2 == 0) and C(170, 130, 255) or C(240, 245, 255), 2, 40 + i * 12, 1.2 + i * 0.1, 0.05)
			end)
		end
		local spin = SR:NextNumber(0, math.pi * 2)
		for k = 1, 16 do
			local a = spin + k / 16 * math.pi * 2
			local dir = Vector3.new(math.cos(a), 0, math.sin(a))
			local p0 = g + Vector3.new(0, 1, 0)
			local c, bs = crescentAt((k % 2 == 0) and 'wide' or 'thin', CFrame.lookAt(p0, p0 + dir), 2.5, 0.05)
			local t0 = os.clock()
			task.spawn(function()
				local boomed = false
				while c.Parent do
					local e = math.min(1, (os.clock() - t0) / 0.8)
					local pos = p0 + dir * (60 * (1 - (1 - e) ^ 2))
					c.CFrame = CFrame.lookAt(pos, pos + dir)
					c.Size = Vector3.new(bs.X * (2.5 + e * 5), bs.Y * 1.5, bs.Z * (2.5 + e * 5))
					c.Transparency = 0.05 + 0.95 * e ^ 3
					if e > 0.55 and not boomed then
						boomed = true
						local hit = groundBelow(pos)
						if hit and k % 2 == 0 then pcall(IMPACTS.pillar, hit, C(210, 200, 255), 2) end
					end
					if e >= 1 then c:Destroy() break end
					RunService.RenderStepped:Wait()
				end
			end)
		end
		pcall(worldCracks, g, C(190, 180, 255), 10, 140, 3)
		TweenService:Create(u.cc, TweenInfo.new(0.06), { Brightness = 0.55 }):Play()
		task.delay(0.1, function() TweenService:Create(u.cc, TweenInfo.new(1.5), { Brightness = -0.1, TintColor = C(220, 220, 255) }):Play() end)
		shake(2.2, 28)
		-- the moon slides on, the sun goes down
		TweenService:Create(moonP, TweenInfo.new(1.6, Enum.EasingStyle.Sine, Enum.EasingDirection.In), { CFrame = CFrame.new(skyAt - side * 26 + toMe * 2) }):Play()
		for _, r in ipairs(corona) do fadeOut(r, 1.2) end
		for _, r in ipairs(rays) do fadeOut(r, 0.8) end
		task.wait(1.4)
		fadeOut(sunP, 0.8, { Size = Vector3.one * 2 }); fadeOut(moonP, 0.8)
		task.wait(0.6)
	end)
end

-- ---------- II. HARVEST OF A THOUSAND STARS ----------
-- the sky fills with stars; you raise the scythe and reap them: every one streaks down into the blade,
-- which blazes brighter and brighter, then one colossal cleave sends a wall of moonlight tearing forward
-- through the ground, craters bursting all along its path
local function ultThousandStars()
	local u = ultBegin({ TintColor = C(200, 180, 255), Brightness = -0.1, Contrast = 0.25, Saturation = 0.1 })
	if not u then return false end
	return run(u, 'thousand stars', function()
		pcall(K.setLite, true)
		local stars = {}
		local center = u.root.Position
		sfx('portal', 0.8, 1.2); sfxFx('orbEnergy', 0.8, 0.8, { reverb = 2 })
		for i = 1, 160 do
			local a = SR:NextNumber(0, math.pi * 2)
			local el = rad(SR:NextNumber(15, 80))
			local d = SR:NextNumber(30, 60)
			local p = center + Vector3.new(math.cos(a) * math.cos(el) * d, math.sin(el) * d, math.sin(a) * math.cos(el) * d)
			local st = ball((i % 4 == 0) and C(255, 210, 250) or ((i % 3 == 0) and C(180, 220, 255) or Color3.new(1, 1, 1)), SR:NextNumber(0.25, 0.6))
			st.CFrame = CFrame.new(p); st.Transparency = 1
			stars[#stars + 1] = st
			task.delay(i * 0.005, function() if st.Parent then TweenService:Create(st, TweenInfo.new(0.3), { Transparency = 0 }):Play() end end)
		end
		move('RE2 Rising Hook', 0.8)
		u.lift(6, 0.6)
		task.wait(0.5)
		-- reap them all into the blade
		local handle = select(1, weaponParts())
		local glow = handle and light(handle, C(220, 210, 255), 6, 1)
		local function bladeSpot()
			local h = handle and handle.Parent and handle.CFrame
			return h and (h * (bladeAt(0.4))) or (u.root.Position + Vector3.new(0, 6, 0))
		end
		sfxFx('holeEnergy', 0.9, 1.2, { slide = 2, slideT = 1.4 })
		for i, st in ipairs(stars) do
			task.delay(SR:NextNumber(0, 1.2), function()
				if not st.Parent then return end
				local from = st.Position
				local mid = from:Lerp(u.root.Position, 0.5) + Vector3.new(SR:NextNumber(-8, 8), SR:NextNumber(0, 8), SR:NextNumber(-8, 8))
				local t0 = os.clock()
				local a0 = Instance.new('Attachment'); a0.Position = Vector3.new(0, 0.15, 0); a0.Parent = st
				local a1 = Instance.new('Attachment'); a1.Position = Vector3.new(0, -0.15, 0); a1.Parent = st
				local tr = Instance.new('Trail'); tr.Attachment0 = a0; tr.Attachment1 = a1; tr.Lifetime = 0.25; tr.LightEmission = 1; tr.FaceCamera = true
				tr.Color = ColorSequence.new(st.Color, C(170, 150, 255)); tr.Transparency = NumberSequence.new(0, 1); tr.Parent = st
				while st.Parent do
					local e = math.min(1, (os.clock() - t0) / 0.5)
					local tgt = bladeSpot()
					st.CFrame = CFrame.new(from:Lerp(mid, e):Lerp(mid:Lerp(tgt, e), e))
					if e >= 1 then
						if glow then glow.Range = math.min(40, glow.Range + 0.25); glow.Brightness = math.min(8, glow.Brightness + 0.05) end
						if i % 6 == 0 then sparkle(tgt, ColorSequence.new(Color3.new(1, 1, 1), C(200, 190, 255)), 6, NumberRange.new(2, 5), 0.2) end
						st:Destroy() break
					end
					RunService.RenderStepped:Wait()
				end
			end)
		end
		task.wait(1.75)
		-- the cleave
		move('RE4 Execution', 0.9)
		task.wait(0.45)
		u.land(0.15)
		if glow then glow:Destroy() end
		pcall(K.setLite, false)
		sfx('judgement', 1, 1); sfx('bigBoom', 1, 0.9); sfxFx('crackSkill', 1, 0.8, { reverb = 2 })
		local g0 = u.ground + u.look * 3
		local wallCF = CFrame.lookAt(g0 + Vector3.new(0, 6, 0), g0 + Vector3.new(0, 6, 0) + u.look) * CFrame.Angles(0, 0, rad(90))
		local wall, bs = crescentAt('wide', wallCF, 8, 0)
		local wall2 = crescentAt('thin', wallCF, 7, 0)
		local L = 60
		local t0 = os.clock()
		local nextCrater = 4
		pcall(K.setLite, true)
		while true do
			local e = math.min(1, (os.clock() - t0) / 0.7)
			local d = L * e
			local cf = wallCF + u.look * d
			wall.CFrame = cf; wall2.CFrame = cf
			local sc = 8 + e * 6
			wall.Size = Vector3.new(bs.X * sc, bs.Y * 2, bs.Z * sc); wall2.Size = Vector3.new(bs.X * sc * 0.9, bs.Y * 2, bs.Z * sc * 0.9)
			wall.Transparency = e ^ 3; wall2.Transparency = e ^ 2
			while d >= nextCrater do
				local spot = u.ground + u.look * (3 + nextCrater)
				local hit = groundBelow(spot) or spot
				local big = nextCrater % 12 < 6
				pcall(crater, hit, C(190, 190, 255), big and 4 or 2.5)
				if big then pcall(IMPACTS.pillar, hit, C(220, 210, 255), 2.4) else pcall(IMPACTS.shockwave, hit, C(200, 190, 255), 1.6) end
				sparkle(hit + Vector3.new(0, 1, 0), ColorSequence.new(Color3.new(1, 1, 1), C(170, 160, 255)), 18, NumberRange.new(6, 14), 0.4)
				nextCrater += 6
			end
			shake(0.3, 2)
			if e >= 1 then break end
			RunService.RenderStepped:Wait()
		end
		wall:Destroy(); wall2:Destroy()
		pcall(K.setLite, false)
		local endHit = groundBelow(u.ground + u.look * (L + 3)) or (u.ground + u.look * (L + 3))
		smashImpact(endHit, C(210, 200, 255), 8, u.look, 1.6)
		pcall(fissures, endHit, C(200, 190, 255), 8, 14, 3)
		task.wait(1.2)
	end)
end

-- ---------- III. REAPER'S ORBIT ----------
-- six spectral scythes appear around you on tilted orbits like planets, wheeling faster and faster; one by
-- one they fly out spinning like boomerangs, carve the ground where they turn and whirl back; then all of
-- them climb overhead, crash together and burst
local function ultReaperOrbit()
	local u = ultBegin({ TintColor = C(190, 200, 255), Contrast = 0.2, Saturation = 0.15 })
	if not u then return false end
	return run(u, 'reaper orbit', function()
		pcall(K.setLite, true)
		local N = 6
		local orbs = {}
		for i = 1, N do
			local g = ghostScythe({ scale = 1.1, transparency = 0.15 })
			if not g then break end
			u.ghosts[#u.ghosts + 1] = g
			local tilt = CFrame.Angles(rad(SR:NextNumber(-28, 28)), (i - 1) / N * math.pi * 2, rad(SR:NextNumber(-22, 22)))
			local line = ringPart(); line.Color = C(170, 170, 255); line.Transparency = 0.8; line.Parent = FX
			local bs = line.Size
			line.Size = Vector3.new(bs.X * 9, bs.Y * 0.6, bs.Z * 9)
			orbs[i] = { g = g, tilt = tilt, phase = (i - 1) / N * math.pi * 2, line = line, mode = 'orbit', spin = SR:NextNumber(0, 6) }
		end
		if #orbs == 0 then return end
		sfx('portal', 1, 0.9); sfxFx('orbStart', 0.8, 0.8, { slide = 1.5, slideT = 1.8 })
		local t0 = os.clock()
		local speed, ang = 1.5, 0
		local conn = RunService.RenderStepped:Connect(function(dt)
			local c = u.root.Position + Vector3.new(0, 1.5, 0)
			ang += speed * dt
			for i, o in ipairs(orbs) do
				o.spin += dt * (o.mode == 'orbit' and 6 or 16)
				local rot = CFrame.Angles(0, 0, -o.spin) -- spins edge-first in its own plane
				if o.mode == 'orbit' then
					local base = CFrame.new(c) * o.tilt
					local p = (base * CFrame.Angles(0, ang + o.phase, 0) * CFrame.new(9, 0, 0)).Position
					local tangent = (base * CFrame.Angles(0, ang + o.phase, 0)).LookVector
					o.g:set(centredAt(p, CFrame.lookAt(Vector3.zero, tangent) * CFrame.Angles(0, rad(90), 0) * rot, 1.1), 1.1)
					if o.line.Parent then o.line.CFrame = base end
				elseif o.mode == 'fly' then
					local e = math.min(1, (os.clock() - o.t0) / 1.1)
					-- out along a curve, round, and back to you
					local a = e * math.pi * 2
					local out = math.sin(a / 2)
					local pos = c + o.dir * (o.reach * out) + o.dir:Cross(Vector3.yAxis) * (math.sin(a) * 8 * o.side) + Vector3.new(0, 1.5 * out, 0)
					o.g:set(centredAt(pos, CFrame.lookAt(Vector3.zero, o.dir) * CFrame.Angles(rad(90), 0, 0) * rot, 1.4), 1.4)
					if e > 0.48 and not o.hit then
						o.hit = true
						local hp = groundBelow(pos) or (pos - Vector3.new(0, 3, 0))
						smashImpact(hp, C(200, 190, 255), 4, o.dir, 0.6)
						pcall(cosmicSlashAt, hp + Vector3.new(0, 1, 0), o.dir, 1.4)
					end
					if e >= 1 then o.mode = 'home'; o.t0 = os.clock() end
				elseif o.mode == 'home' or o.mode == 'gather' then
					local tgt = o.mode == 'gather' and (c + Vector3.new(0, 16, 0)) or (c + Vector3.new(math.cos(o.phase + ang) * 3, 4, math.sin(o.phase + ang) * 3))
					local cur = o.g.H and (o.g.H * (SC_CENTER * o.g.scale)) or tgt
					local np = cur:Lerp(tgt, 1 - math.exp(-dt * (o.mode == 'gather' and 6 or 4)))
					o.g:set(centredAt(np, CFrame.Angles(0, o.spin, 0) * CFrame.Angles(rad(90), 0, 0), 1.4), 1.4)
				end
			end
		end)
		u.conns[#u.conns + 1] = conn
		move('RE3 Death Spiral', 0.9)
		-- wheel faster
		while os.clock() - t0 < 1.8 do speed = 1.5 + (os.clock() - t0) * 3.5; task.wait() end
		for _, o in ipairs(orbs) do fadeOut(o.line, 0.4) end
		-- throw them one by one
		local base = math.atan2(u.look.Z, u.look.X)
		for i, o in ipairs(orbs) do
			local a = base + rad(-75 + 150 * (i - 1) / math.max(1, #orbs - 1))
			o.dir = Vector3.new(math.cos(a), 0, math.sin(a)); o.reach = SR:NextNumber(24, 32); o.side = (i % 2 == 0) and 1 or -1
			o.mode = 'fly'; o.t0 = os.clock()
			sfx('swoosh', 0.8, SR:NextNumber(0.8, 1.1), 0.05)
			if i % 2 == 1 then move('RE1 Reaping Sweep', 0.5) end
			task.wait(0.17)
		end
		task.wait(1.4)
		-- gather overhead and crash together
		for _, o in ipairs(orbs) do o.mode = 'gather' end
		sfxFx('orbEnergy', 1, 1.2, { slide = 2.2, slideT = 0.8 })
		task.wait(0.9)
		pcall(K.setLite, false)
		local top = u.root.Position + Vector3.new(0, 17.5, 0)
		sfx('bigBoom', 1, 1.1); sfx('shatter', 1, 0.8)
		for _, o in ipairs(orbs) do
			for _, cp in ipairs(o.g.copies) do
				local p = cp.part
				if p.Parent then
					local out = (p.Position - top).Unit * SR:NextNumber(10, 24)
					TweenService:Create(p, TweenInfo.new(0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { CFrame = p.CFrame + out, Transparency = 1 }):Play()
				end
			end
		end
		conn:Disconnect()
		sparkle(top, ColorSequence.new(Color3.new(1, 1, 1), C(190, 170, 255)), 120, NumberRange.new(12, 34), 0.8)
		flatRing(top, C(240, 240, 255), 2, 40, 0.8)
		local fl = fxPart({ Transparency = 1, Size = Vector3.one * 0.2, CFrame = CFrame.new(top) })
		local l = light(fl, C(220, 210, 255), 70, 12)
		TweenService:Create(l, TweenInfo.new(1), { Brightness = 0 }):Play(); Debris:AddItem(fl, 1.1)
		IMPACTS.pillar(u.ground, C(210, 200, 255), 5)
		IMPACTS.nova(u.ground, C(200, 190, 255), 6)
		crater(u.ground, C(190, 180, 255), 6)
		TweenService:Create(u.cc, TweenInfo.new(0.06), { Brightness = 0.45 }):Play()
		task.delay(0.1, function() TweenService:Create(u.cc, TweenInfo.new(1.2), { Brightness = 0 }):Play() end)
		shake(1.8, 22)
		task.wait(0.8)
	end)
end

-- ---------- IV. LUNAR GUILLOTINE ----------
-- the scythe leaves your hands and climbs behind you, swelling until its blade hangs over the whole field
-- like a crescent moon, starlight pouring into it; then it falls flat and sweeps a full circle round you at
-- ground level, a ring of moonfire and cracks following the blade, and plunges point-first into the earth
local function ultGuillotine()
	local u = ultBegin({ TintColor = C(210, 200, 255), Contrast = 0.3, Saturation = 0.1, Brightness = -0.08 })
	if not u then return false end
	local g = ghostScythe({ hideReal = true, keepParticles = true })
	if not g then ultEnd(u) return false end
	u.ghosts[#u.ghosts + 1] = g
	return run(u, 'guillotine', function()
		pcall(K.setLite, true)
		local handle = select(1, weaponParts())
		local H0 = handle and handle.CFrame or u.root.CFrame
		g:set(H0, 1)
		local BIG = tonumber(G.MFScytheGuillotineScale) or 7
		local trailA = Instance.new('Attachment'); local trailB = Instance.new('Attachment')
		local anchor = fxPart({ Transparency = 1, Size = Vector3.one * 0.2 })
		trailA.Parent = anchor; trailB.Parent = anchor
		local tr = Instance.new('Trail'); tr.Attachment0 = trailA; tr.Attachment1 = trailB; tr.Lifetime = 0.35; tr.LightEmission = 1; tr.LightInfluence = 0
		tr.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)), ColorSequenceKeypoint.new(0.5, C(210, 160, 255)), ColorSequenceKeypoint.new(1, C(110, 190, 255)) })
		tr.Transparency = NumberSequence.new(0.15, 1); tr.Enabled = false; tr.Parent = anchor
		local function track()
			if not g.H then return end
			anchor.CFrame = g.H
			trailA.Position = bladeAt(0.15) * g.scale; trailB.Position = bladeAt(0.97) * g.scale
		end
		-- 1) climbs up behind you, growing
		move('RE2 Rising Hook', 0.8)
		sfx('launch'); sfxFx('orbStart', 1, 0.6, { slide = 1.4, slideT = 1.2 })
		local behind = u.root.Position - u.look * 8
		local orient = CFrame.fromMatrix(Vector3.zero, u.look, Vector3.yAxis) -- blade arches forward over you
		local t0 = os.clock()
		local streaming = true
		local acc = 0
		local conn = RunService.RenderStepped:Connect(function(dt)
			if streaming and g.H then
				acc += dt * 26
				while acc >= 1 do
					acc -= 1
					local tgt = g:point(bladeAt(SR:NextNumber(0, 1)))
					local dir = Vector3.new(SR:NextNumber(-1, 1), SR:NextNumber(-0.3, 1), SR:NextNumber(-1, 1)).Unit
					streak(tgt + dir * SR:NextNumber(30, 60), tgt, (SR:NextNumber() < 0.5) and Color3.new(1, 1, 1) or C(200, 170, 255), SR:NextNumber(0.4, 0.7), 0.14)
				end
			end
			track()
		end)
		u.conns[#u.conns + 1] = conn
		while true do
			local e = math.min(1, (os.clock() - t0) / 1.6)
			local ee = 1 - (1 - e) ^ 3
			local sc = 1 + (BIG - 1) * ee
			local gripPos = H0.Position:Lerp(behind + Vector3.new(0, 2, 0), ee)
			local rot = H0.Rotation:Lerp(orient, ee)
			g:set(CFrame.new(gripPos) * rot, sc)
			if e >= 1 then break end
			RunService.RenderStepped:Wait()
		end
		sfxFx('holeEnergy', 1, 0.7, { reverb = 3 })
		TweenService:Create(u.cc, TweenInfo.new(1), { Brightness = -0.25, Contrast = 0.4 }):Play()
		task.wait(1.1)
		streaming = false
		-- 2) the sweep: the giant lies down flat and wheels a full circle round you, blade skimming the ground
		move('RE3 Death Spiral', 1.2)
		sfx('swoosh', 1, 0.5); sfx('windRush', 1, 0.6); sfxFx('roarLev', 0.6, 0.7, { reverb = 3 })
		tr.Enabled = true
		local c = u.ground + Vector3.new(0, 1.2, 0)
		local yaw0 = math.atan2(-u.look.Z, u.look.X)
		local tS = os.clock()
		local fromCF, fromSc = g.H, g.scale
		local lastMark = 0
		while true do
			local e = math.min(1, (os.clock() - tS) / 1.3)
			local ee = e < 0.15 and (e / 0.15) ^ 2 * 0.15 or e
			local yaw = yaw0 + ee * math.pi * 2.15
			local d = Vector3.new(math.cos(yaw), 0, -math.sin(yaw))
			local lead = d:Cross(Vector3.yAxis) -- direction the blade moves
			-- snath along d (out from you), blade edge leading, lying flat
			local flat = CFrame.fromMatrix(Vector3.zero, -lead, d)
			local target = CFrame.new(c - d * (1.4 * BIG)) * flat
			if e < 0.15 then
				local k = e / 0.15
				g:set(CFrame.new(fromCF.Position:Lerp(target.Position, k)) * fromCF.Rotation:Lerp(flat, k), fromSc)
			else
				g:set(target, BIG)
			end
			if os.clock() - lastMark > 0.05 and e > 0.15 then
				lastMark = os.clock()
				local tipW = g:point(bladeAt(0.55))
				local hit = groundBelow(tipW) or Vector3.new(tipW.X, u.ground.Y, tipW.Z)
				local seg = fxPart({ Material = Enum.Material.Neon, Color = C(220, 210, 255), Transparency = 0.1, Size = Vector3.new(2.6, 0.12, 6), CFrame = CFrame.lookAt(hit + Vector3.new(0, 0.12, 0), hit + Vector3.new(0, 0.12, 0) + lead) })
				task.delay(1.5, function() if seg.Parent then fadeOut(seg, 1, { Color = C(120, 90, 255) }) end end)
				if SR:NextNumber() < 0.3 then sparkle(hit + Vector3.new(0, 1, 0), ColorSequence.new(Color3.new(1, 1, 1), C(180, 170, 255)), 12, NumberRange.new(6, 14), 0.5) end
				shake(0.35, 2)
			end
			if e >= 1 then break end
			RunService.RenderStepped:Wait()
		end
		tr.Enabled = false
		pcall(worldCracks, u.ground, C(200, 190, 255), 12, 150, 3)
		-- 3) it rises and plunges point-first into the ground in front of you
		local plunge = u.ground + u.look * (2.2 * BIG)
		local hitP = groundBelow(plunge) or plunge
		local tipLocal = bladeAt(1) * BIG
		local startCF, startSc = g.H, g.scale
		local downRot = CFrame.fromMatrix(Vector3.zero, u.look, Vector3.yAxis) * CFrame.Angles(0, 0, rad(-60))
		local highCF = CFrame.new(hitP + Vector3.new(0, 30, 0)) * downRot * CFrame.new(-tipLocal)
		local tR = os.clock()
		sfxFx('orbEnergy', 1, 0.8, { slide = 1.8, slideT = 0.6 })
		while true do
			local e = math.min(1, (os.clock() - tR) / 0.6)
			local ee = 1 - (1 - e) ^ 3
			g:set(startCF:Lerp(highCF, ee), startSc)
			if e >= 1 then break end
			RunService.RenderStepped:Wait()
		end
		task.wait(0.25)
		local finalCF = CFrame.new(hitP - Vector3.new(0, 2, 0)) * downRot * CFrame.new(-tipLocal)
		local tD = os.clock()
		while true do
			local e = math.min(1, (os.clock() - tD) / 0.18)
			g:set(highCF:Lerp(finalCF, e * e), startSc)
			if e >= 1 then break end
			RunService.RenderStepped:Wait()
		end
		pcall(K.setLite, false)
		sfx('bang'); sfx('bigBoom', 1, 0.75); sfx('judgement', 1, 0.7)
		smashImpact(hitP, C(220, 210, 255), 10, u.look, 2.4)
		IMPACTS.nova(hitP, C(240, 240, 255), 9)
		IMPACTS.spikes(hitP, C(170, 150, 255), 7)
		TweenService:Create(u.cc, TweenInfo.new(0.06), { Brightness = 0.6 }):Play()
		task.delay(0.1, function() TweenService:Create(u.cc, TweenInfo.new(1.4), { Brightness = 0, Contrast = 0 }):Play() end)
		task.wait(0.7)
		-- it shatters into light
		sfx('shatter', 1, 0.7)
		for _, cp in ipairs(g.copies) do
			local p = cp.part
			if p.Parent then
				sparkle(p.Position, ColorSequence.new(Color3.new(1, 1, 1), C(190, 170, 255)), 6, NumberRange.new(4, 12), 0.6)
				TweenService:Create(p, TweenInfo.new(0.7, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Transparency = 1, Size = p.Size * 0.6 }):Play()
			end
		end
		task.wait(0.7)
		anchor:Destroy()
	end)
end

-- ---------- V. EVENT HORIZON HARVEST ----------
-- a black hole tears open in front of you; you hook it with the scythe and drag it round you on a widening
-- spiral, swallowing starlight, scorching a glowing spiral into the ground; it collapses to a point... a beat
-- of dead silence... and blows out in a supernova that lights up the whole spiral
local function ultHorizon()
	local u = ultBegin({ TintColor = C(170, 150, 230), Brightness = -0.2, Contrast = 0.35, Saturation = -0.1 })
	if not u then return false end
	return run(u, 'event horizon', function()
		pcall(K.setLite, true)
		local hole = Instance.new('Folder'); hole.Name = 'MFHorizon'; hole.Parent = FX
		local core = ball(Color3.new(0, 0, 0), 0.5, Enum.Material.SmoothPlastic); core.Parent = hole
		local lens = ball(C(150, 110, 255), 0.5, Enum.Material.Neon, 0.75); lens.Parent = hole
		local disks = {}
		for i, col in ipairs({ C(255, 200, 120), C(255, 120, 200), C(160, 120, 255) }) do
			local r = ringPart(); r.Color = col; r.Transparency = 0.05 + i * 0.12; r.Parent = hole
			disks[i] = { part = r, base = r.Size, R = 2.2 + i * 0.7, spin = (i % 2 == 0) and -3 or 4 }
		end
		local pos = u.root.Position + u.look * 12 + Vector3.new(0, 3.5, 0)
		local size = 0
		local spiral = {}
		local alive = true
		local acc = 0
		local lastSeg = os.clock()
		local prevGround = nil
		local conn = RunService.RenderStepped:Connect(function(dt)
			if not alive then return end
			local t = os.clock()
			core.CFrame = CFrame.new(pos); core.Size = Vector3.one * (3.2 * size + 0.05)
			lens.CFrame = CFrame.new(pos); lens.Size = Vector3.one * (5.2 * size + 0.05)
			for i, d in ipairs(disks) do
				d.part.CFrame = CFrame.new(pos) * CFrame.Angles(rad(70), t * d.spin, rad(12 * i))
				local R = d.R * size
				d.part.Size = Vector3.new(d.base.X * R, d.base.Y * 2.5, d.base.Z * R)
			end
			-- starlight streaming in
			acc += dt * 30 * size
			while acc >= 1 do
				acc -= 1
				local dir = Vector3.new(SR:NextNumber(-1, 1), SR:NextNumber(-0.4, 1), SR:NextNumber(-1, 1)).Unit
				streak(pos + dir * SR:NextNumber(18, 35), pos, (SR:NextNumber() < 0.5) and Color3.new(1, 1, 1) or C(220, 170, 255), SR:NextNumber(0.35, 0.6), 0.12)
			end
			-- scorch the ground under it
			if t - lastSeg > 0.04 and size > 0.5 then
				lastSeg = t
				local gp = groundBelow(pos) or Vector3.new(pos.X, u.ground.Y, pos.Z)
				if prevGround and (gp - prevGround).Magnitude > 0.5 then
					local mid = (gp + prevGround) / 2 + Vector3.new(0, 0.12, 0)
					local seg = fxPart({ Material = Enum.Material.Neon, Color = C(200, 120, 255), Transparency = 0.15, Size = Vector3.new(1.4, 0.12, (gp - prevGround).Magnitude + 0.4), CFrame = CFrame.lookAt(mid, gp + Vector3.new(0, 0.12, 0)) })
					spiral[#spiral + 1] = seg
				end
				prevGround = gp
			end
		end)
		u.conns[#u.conns + 1] = conn
		sfx('holeOpen', 1, 0.9); sfxFx('holeEnergy', 1, 0.6, { reverb = 3 })
		local tO = os.clock()
		while os.clock() - tO < 0.8 do size = (1 - (1 - (os.clock() - tO) / 0.8) ^ 3); task.wait() end
		size = 1
		-- hook it and drag it round
		move('RE1 Reaping Sweep', 0.6)
		task.wait(0.25)
		sfx('swoosh', 1, 0.6); sfxFx('roarDragon', 0.5, 0.6, { reverb = 2 })
		local me = u.root.Position
		local a0 = math.atan2(u.look.Z, u.look.X)
		local tD = os.clock()
		local swung = 0
		while true do
			local e = math.min(1, (os.clock() - tD) / 3)
			local a = a0 + e * math.pi * 2 * 1.6
			local R = 12 + e * 20
			pos = me + Vector3.new(math.cos(a) * R, 3.5 + e * 2, math.sin(a) * R)
			size = 1 + e * 0.8
			if e * 4 > swung + 1 then swung += 1; move((swung % 2 == 0) and 'RE1 Reaping Sweep' or 'RE3 Death Spiral', 0.7) end
			if e >= 1 then break end
			RunService.RenderStepped:Wait()
		end
		-- reel it in over your head and let it collapse
		local from = pos
		local top = me + Vector3.new(0, 16, 0)
		local tC = os.clock()
		sfxFx('orbEnergy', 1, 1.4, { slide = 0.4, slideT = 0.9 })
		while true do
			local e = math.min(1, (os.clock() - tC) / 0.9)
			pos = from:Lerp(top, 1 - (1 - e) ^ 2)
			size = 1.8 * (1 - e ^ 3) + 0.02
			if e >= 1 then break end
			RunService.RenderStepped:Wait()
		end
		alive = false
		hole:Destroy()
		-- silence
		TweenService:Create(u.cc, TweenInfo.new(0.25), { Brightness = -0.7, Saturation = -1 }):Play()
		task.wait(0.6)
		-- supernova
		pcall(K.setLite, false)
		sfx('nuke', 1, 1); sfx('bigBoom', 1, 0.8); sfx('judgement', 1, 1.1)
		TweenService:Create(u.cc, TweenInfo.new(0.05), { Brightness = 0.8, Saturation = 0.3, TintColor = C(255, 240, 255) }):Play()
		task.delay(0.12, function() TweenService:Create(u.cc, TweenInfo.new(1.6), { Brightness = 0, Saturation = 0, TintColor = Color3.new(1, 1, 1), Contrast = 0 }):Play() end)
		sparkle(top, ColorSequence.new(Color3.new(1, 1, 1), C(230, 180, 255)), 160, NumberRange.new(15, 45), 1)
		for i = 1, 5 do
			task.delay((i - 1) * 0.08, function()
				local r = ringPart(); r.Color = (i % 2 == 0) and C(200, 150, 255) or Color3.new(1, 1, 1); r.Parent = FX
				local bs = r.Size
				r.CFrame = CFrame.new(top) * CFrame.Angles(rad(SR:NextNumber(0, 180)), rad(SR:NextNumber(0, 180)), 0)
				r.Size = bs * 2
				TweenService:Create(r, TweenInfo.new(1.2, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Size = Vector3.new(bs.X * 70, bs.Y * 6, bs.Z * 70), Transparency = 1 }):Play()
				Debris:AddItem(r, 1.25)
			end)
		end
		IMPACTS.nova(u.ground, C(230, 200, 255), 10)
		crater(u.ground, C(200, 160, 255), 8)
		pcall(worldCracks, u.ground, C(210, 150, 255), 12, 160, 3)
		for i, seg in ipairs(spiral) do
			task.delay(i * 0.004, function()
				if not seg.Parent then return end
				seg.Color = Color3.new(1, 1, 1)
				TweenService:Create(seg, TweenInfo.new(0.15), { Size = seg.Size + Vector3.new(1.2, 0.2, 0) }):Play()
				if i % 10 == 0 then pcall(IMPACTS.pillar, seg.Position, C(220, 190, 255), 1.6) end
				task.delay(0.8, function() if seg.Parent then fadeOut(seg, 1, { Color = C(130, 60, 220) }) end end)
			end)
		end
		shake(2.6, 30)
		task.wait(2)
	end)
end

-- ---------- VI. CONSTELLATION EXECUTION ----------
-- star by star, a scythe the size of the sky draws itself in front of you, its lines joining up; it ignites,
-- turns solid with light, and swings down like the reaper's own stroke into the ground
local function ultConstellation()
	local u = ultBegin({ TintColor = C(180, 190, 255), Brightness = -0.3, Contrast = 0.3, Saturation = -0.15 })
	if not u then return false end
	return run(u, 'constellation', function()
		pcall(K.setLite, true)
		local SCL = 6
		local pivotW = u.root.Position + u.look * 24 - u.right * 12 + Vector3.new(0, 8, 0)
		-- design-space outline: snath up, round the crescent, back along the edge
		local outline = {}
		for y = -1.3, 7.0, 1.0 do outline[#outline + 1] = V(0, y, 0) end
		for i = 0, 14 do local s = i / 14; local P, N, _, _, wout = bladeAt(s); outline[#outline + 1] = P - N * wout end
		for i = 13, 1, -1 do local s = i / 14; local P, N, _, win = bladeAt(s); outline[#outline + 1] = P + N * win end
		local frame = CFrame.fromMatrix(pivotW, u.right, Vector3.yAxis) -- facing you, blade hooking to the right
		local elems = {}
		local pts = {}
		local function addElem(part, rel) elems[#elems + 1] = { part = part, rel = rel } end
		sfx('portal', 1, 1.2)
		for i, dp in ipairs(outline) do
			local w = frame * (dp * SCL)
			pts[i] = w
			local st = ball(Color3.new(1, 1, 1), 1.1)
			st.CFrame = CFrame.new(w)
			addElem(st, frame:ToObjectSpace(st.CFrame))
			sparkle(w, ColorSequence.new(Color3.new(1, 1, 1), C(170, 190, 255)), 8, NumberRange.new(2, 6), 0.4)
			if i > 1 then
				local a, b = pts[i - 1], w
				local ln = fxPart({ Material = Enum.Material.Neon, Color = C(170, 190, 255), Transparency = 0.25, Size = Vector3.new(0.25, 0.25, (b - a).Magnitude), CFrame = CFrame.lookAt((a + b) / 2, b) })
				addElem(ln, frame:ToObjectSpace(ln.CFrame))
			end
			if i % 3 == 0 then sfx('discHit', 0.4, 1 + i * 0.02, 0.05) end
			task.wait(0.045)
		end
		-- close the edge back to the snath top
		do
			local a, b = pts[#pts], frame * (SUN * SCL)
			local ln = fxPart({ Material = Enum.Material.Neon, Color = C(170, 190, 255), Transparency = 0.25, Size = Vector3.new(0.25, 0.25, (b - a).Magnitude), CFrame = CFrame.lookAt((a + b) / 2, b) })
			addElem(ln, frame:ToObjectSpace(ln.CFrame))
		end
		-- a sun at the head
		local sunB = ball(C(255, 225, 160), 3)
		sunB.CFrame = frame * CFrame.new(SUN * SCL)
		addElem(sunB, frame:ToObjectSpace(sunB.CFrame))
		task.wait(0.3)
		-- ignite: lines thicken, everything blazes
		sfx('judgement', 0.8, 1.2); sfxFx('chargeUp', 1, 0.8, { reverb = 2 })
		for _, el in ipairs(elems) do
			local p = el.part
			if p.Shape == Enum.PartType.Ball then
				TweenService:Create(p, TweenInfo.new(0.4), { Size = p.Size * 1.6, Color = C(255, 245, 230) }):Play()
			else
				TweenService:Create(p, TweenInfo.new(0.4), { Size = Vector3.new(1.1, 1.1, p.Size.Z), Color = C(225, 215, 255), Transparency = 0 }):Play()
			end
		end
		local glowP = fxPart({ Transparency = 1, Size = Vector3.one * 0.2, CFrame = frame * CFrame.new(bladeAt(0.5) * SCL) })
		local gl = light(glowP, C(210, 200, 255), 60, 6)
		addElem(glowP, frame:ToObjectSpace(glowP.CFrame))
		task.wait(0.55)
		-- the stroke: swings down about the end of its snath
		move('RE4 Execution', 0.9)
		sfx('swoosh', 1, 0.45); sfxFx('roarLev', 0.6, 0.6, { reverb = 3 })
		local pivot = frame * (V(0, -1.3, 0) * SCL)
		local axis = u.look -- swings in its own plane
		local tS = os.clock()
		local swingAng = rad(-105)
		while true do
			local e = math.min(1, (os.clock() - tS) / 0.45)
			local ee = e * e
			local R = CFrame.fromAxisAngle(axis, swingAng * ee)
			local F = CFrame.new(pivot) * R * CFrame.new(-pivot) * frame
			for _, el in ipairs(elems) do if el.part.Parent then el.part.CFrame = F * el.rel end end
			if e >= 1 then break end
			RunService.RenderStepped:Wait()
		end
		pcall(K.setLite, false)
		local Rf = CFrame.new(pivot) * CFrame.fromAxisAngle(axis, swingAng) * CFrame.new(-pivot) * frame
		local tipW = Rf * (bladeAt(1) * SCL)
		local midW = Rf * (bladeAt(0.5) * SCL)
		local hitTip = groundBelow(tipW) or Vector3.new(tipW.X, u.ground.Y, tipW.Z)
		local hitMid = groundBelow(midW) or Vector3.new(midW.X, u.ground.Y, midW.Z)
		sfx('bang'); sfx('bigBoom', 1, 0.8); sfx('crackSkill', 1, 0.8)
		smashImpact(hitTip, C(220, 210, 255), 9, (hitTip - pivot).Unit, 2.2)
		pcall(K.setLite, true)
		smashImpact(hitMid, C(190, 190, 255), 6, u.look, 1)
		pcall(worldCracks, hitTip, C(190, 190, 255), 9, 120, 3)
		TweenService:Create(u.cc, TweenInfo.new(0.06), { Brightness = 0.5 }):Play()
		task.delay(0.1, function() TweenService:Create(u.cc, TweenInfo.new(1.4), { Brightness = 0, Contrast = 0, Saturation = 0 }):Play() end)
		-- the constellation comes apart into falling stars
		task.wait(0.35)
		sfx('shatter', 1, 0.9)
		for _, el in ipairs(elems) do
			local p = el.part
			if p.Parent then
				local drift = Vector3.new(SR:NextNumber(-6, 6), SR:NextNumber(-10, -2), SR:NextNumber(-6, 6))
				TweenService:Create(p, TweenInfo.new(SR:NextNumber(0.6, 1.2), Enum.EasingStyle.Quad, Enum.EasingDirection.In), { CFrame = p.CFrame + drift, Transparency = 1 }):Play()
				Debris:AddItem(p, 1.3)
			end
		end
		gl.Brightness = 0
		task.wait(1.2)
	end)
end

-- ---------- VII (rare). MOONFALL ----------
-- the Harvest Moon itself breaks loose: it climbs into a blood-red sky, swells to a giant and falls toward
-- you trailing fire; you leap and cleave it in two, and the halves crash down either side of you
local function ultMoonfall()
	local u = ultBegin({ TintColor = C(255, 170, 160), Brightness = -0.15, Contrast = 0.4, Saturation = 0.2 })
	if not u then return false end
	return run(u, 'moonfall', function()
		G.MFScytheMoonGone = true
		local start = moonPos() or (u.root.Position + Vector3.new(0, 4, 0))
		local sky = u.root.Position + u.look * 30 + Vector3.new(0, 75, 0)
		local mo = ball(C(225, 220, 230), 1.6, Enum.Material.SmoothPlastic)
		mo.CFrame = CFrame.new(start)
		local glowB = ball(C(255, 120, 90), 1.9, Enum.Material.Neon, 0.7)
		local craters = {}
		for i = 1, 9 do
			local d = Vector3.new(SR:NextNumber(-1, 1), SR:NextNumber(-1, 1), SR:NextNumber(-1, 1)).Unit
			local cp = ball(C(150, 140, 155), SR:NextNumber(0.25, 0.45), Enum.Material.SmoothPlastic)
			craters[i] = { part = cp, d = d, k = cp.Size.X / 1.6 }
		end
		local size = 1.6
		local mpos = start
		local fire = Instance.new('ParticleEmitter')
		fire.Texture = TEX_SMOKE; fire.Color = ColorSequence.new(C(255, 220, 140), C(255, 60, 20)); fire.LightEmission = 1
		fire.Size = NS(6, 14); fire.Transparency = NS(0.3, 1); fire.Lifetime = NumberRange.new(0.6, 1.1); fire.Rate = 0
		fire.Speed = NumberRange.new(2, 6); fire.SpreadAngle = Vector2.new(25, 25); fire.Parent = glowB
		local ml = light(mo, C(255, 160, 120), 80, 4)
		local conn = RunService.RenderStepped:Connect(function()
			mo.CFrame = CFrame.new(mpos) * CFrame.Angles(0, os.clock() * 0.3, 0); mo.Size = Vector3.one * size
			glowB.CFrame = CFrame.new(mpos); glowB.Size = Vector3.one * size * 1.12
			for _, c in ipairs(craters) do
				if c.part.Parent then
					c.part.Size = Vector3.one * size * c.k
					c.part.CFrame = mo.CFrame * CFrame.new(c.d * size * 0.44)
				end
			end
		end)
		u.conns[#u.conns + 1] = conn
		sfxFx('roarDragon', 0.8, 0.5, { reverb = 4 }); sfx('soar', 1, 0.6)
		local t0 = os.clock()
		while true do
			local e = math.min(1, (os.clock() - t0) / 1.6)
			local ee = 1 - (1 - e) ^ 3
			mpos = start:Lerp(sky, ee); size = 1.6 + 30 * ee
			if e >= 1 then break end
			RunService.RenderStepped:Wait()
		end
		TweenService:Create(u.cc, TweenInfo.new(1), { TintColor = C(255, 130, 120), Brightness = -0.3 }):Play()
		task.wait(0.5)
		-- it falls
		fire.Rate = 60; fire.EmissionDirection = Enum.NormalId.Top
		sfxFx('flameBlast', 1, 0.6, { reverb = 3 }); sfx('burnLoop', 0.7, 0.8)
		local meet = u.root.Position + u.look * 6 + Vector3.new(0, 26, 0)
		local tF = os.clock()
		while true do
			local e = math.min(1, (os.clock() - tF) / 2)
			mpos = sky:Lerp(meet, e * e)
			shake(0.15 + e * 0.5, 2)
			if e >= 1 then break end
			RunService.RenderStepped:Wait()
		end
		-- the leap and the cut
		move('RE2 Rising Hook', 0.7)
		u.lift(14, 0.35)
		sfx('judgement', 1, 0.9); sfx('crackSkill', 1, 0.7)
		local cutCF = CFrame.lookAt(mpos, mpos + u.look) * CFrame.Angles(0, 0, rad(90))
		local cut, bs = crescentAt('thin', cutCF, size * 0.35, 0)
		TweenService:Create(cut, TweenInfo.new(0.35, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Size = Vector3.new(bs.X * size * 0.9, bs.Y * 6, bs.Z * size * 0.9), Transparency = 1 }):Play()
		Debris:AddItem(cut, 0.4)
		local cutLine = fxPart({ Material = Enum.Material.Neon, Color = C(255, 250, 240), Size = Vector3.new(0.6, size * 1.3, size * 1.3), CFrame = CFrame.new(mpos) * CFrame.fromMatrix(Vector3.zero, u.right, Vector3.yAxis) })
		fadeOut(cutLine, 0.6, { Size = Vector3.new(0.05, size * 1.6, size * 1.6) })
		sparkle(mpos, ColorSequence.new(Color3.new(1, 1, 1), C(255, 200, 150)), 120, NumberRange.new(15, 40), 1.2)
		TweenService:Create(u.cc, TweenInfo.new(0.05), { Brightness = 0.5 }):Play()
		task.delay(0.1, function() TweenService:Create(u.cc, TweenInfo.new(0.8), { Brightness = -0.15 }):Play() end)
		conn:Disconnect()
		local halves = {}
		for _, sx in ipairs({ -1, 1 }) do
			local h = ball(C(220, 210, 220), size * 0.72, Enum.Material.SmoothPlastic)
			h.CFrame = CFrame.new(mpos + u.right * sx * size * 0.2)
			local hg = ball(C(255, 140, 90), size * 0.8, Enum.Material.Neon, 0.65)
			hg.CFrame = h.CFrame
			local land = u.ground + u.right * sx * SR:NextNumber(22, 30) + u.look * SR:NextNumber(4, 14)
			land = groundBelow(land) or land
			halves[#halves + 1] = { h = h, g = hg, from = h.Position, land = land, sx = sx }
		end
		mo:Destroy(); glowB:Destroy()
		for _, c in ipairs(craters) do c.part:Destroy() end
		task.wait(0.15)
		u.land(0.5)
		-- the halves crash down either side
		local tH = os.clock()
		local boomed = {}
		while true do
			local e = math.min(1, (os.clock() - tH) / 0.9)
			for i, hv in ipairs(halves) do
				local p = hv.from:Lerp(hv.land, e * e) + Vector3.new(0, math.sin(e * math.pi) * 6, 0)
				hv.h.CFrame = CFrame.new(p) * CFrame.Angles(e * 2 * hv.sx, e, 0); hv.g.CFrame = hv.h.CFrame
				if e >= 1 and not boomed[i] then
					boomed[i] = true
					hv.h:Destroy(); hv.g:Destroy()
					smashImpact(hv.land, C(255, 160, 110), 12, Vector3.new(0, -1, 0), 2.4)
					IMPACTS.nova(hv.land, C(255, 200, 150), 9)
					pcall(worldCracks, hv.land, C(255, 120, 60), 8, 120, 3)
					sfx('nuke', 1, 0.9 + i * 0.1); sfx('bigBoom', 1, 0.7)
				end
			end
			if e >= 1 then break end
			RunService.RenderStepped:Wait()
		end
		-- moon-rock rain
		pcall(K.setLite, true)
		for k = 1, 18 do
			task.delay(k * 0.07, function()
				local spot = u.ground + Vector3.new(SR:NextNumber(-35, 35), 0, SR:NextNumber(-35, 35))
				local hit = groundBelow(spot) or spot
				local rock = ball(C(200, 190, 200), SR:NextNumber(1, 2.4), Enum.Material.SmoothPlastic)
				rock.CFrame = CFrame.new(hit + Vector3.new(SR:NextNumber(-10, 10), 60, SR:NextNumber(-10, 10)))
				TweenService:Create(rock, TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { CFrame = CFrame.new(hit) }):Play()
				task.delay(0.5, function()
					rock:Destroy()
					pcall(crater, hit, C(255, 150, 100), 2.5)
					pcall(IMPACTS.shockwave, hit, C(255, 180, 130), 1.6)
				end)
			end)
		end
		shake(2.4, 30)
		task.wait(2.2)
		ml:Destroy()
	end)
end

-- =====================================================================================================
-- picking an ultimate
-- =====================================================================================================
local ULTS = {
	{ name = 'Total Eclipse', fn = ultEclipse },
	{ name = 'Thousand Stars', fn = ultThousandStars },
	{ name = "Reaper's Orbit", fn = ultReaperOrbit },
	{ name = 'Lunar Guillotine', fn = ultGuillotine },
	{ name = 'Event Horizon', fn = ultHorizon },
	{ name = 'Constellation', fn = ultConstellation },
	{ name = 'Moonfall', fn = ultMoonfall, rare = true },
}
local lastPick = nil
local function ultimate(force)
	if G.MFScytheUltimate then return false end
	local pick
	if force then
		pick = ULTS[force]
	elseif SR:NextNumber() < (tonumber(G.MFScytheMoonfallChance) or 0.05) then
		pick = ULTS[7]
	else
		repeat pick = ULTS[SR:NextInteger(1, 6)] until pick ~= lastPick
	end
	if not pick then return false end
	lastPick = pick
	G.MFScytheMoonGone = nil
	local ok, res = pcall(pick.fn)
	if not ok then warn('[MeshForge] scythe ultimate ' .. pick.name .. ': ' .. tostring(res)) return false end
	if res then
		G.MFScytheLastUltimate = pick.name
		-- Moonfall uses up the moon: it rises again a few seconds after it lands
		task.spawn(function()
			while G.MFScytheUltimate do task.wait(0.2) end
			task.wait(1.5)
			G.MFScytheMoonGone = nil
		end)
	end
	return res
end
S.scytheUltimates = ULTS
S.scytheUltimate = function(force)
	if not equipped() then pcall(M.equip, NAME) end
	local t = os.clock()
	while not equipped() and os.clock() - t < 6 do task.wait(0.1) end
	return ultimate(force)
end
S.scytheHarvest = function() return G.MFScytheHarvest or 0, HARVEST_MAX end

-- =====================================================================================================
-- hooking the swing events
-- =====================================================================================================
local EV = S.events
S._scytheOrig = S._scytheOrig or { slash = EV.slash, spinring = EV.spinring, burst = EV.burst, ghost = EV.ghost, shock = EV.shock }
local O = S._scytheOrig
local function onReap(root, kind)
	-- a full moon: this swing calls down an ultimate
	if not G.MFScytheUltimate and (G.MFScytheHarvest or 0) >= HARVEST_MAX and G.MFScytheAutoUlt ~= false then
		task.spawn(ultimate)
		return
	end
	local where
	if kind == 'slash' then where = reap(root)
	elseif kind == 'spinring' then eclipseRing(root); where = root.Position + Vector3.new(0, 2, 0)
	elseif kind == 'shock' then lunarCrater(root); where = root.Position + flatLook(root.CFrame) * 4
	end
	if where then addHarvest(where, 1) end
end
EV.slash = function(root)
	if G.MeshForgeDesign == NAME then local ok, err = pcall(onReap, root, 'slash'); if not ok then warn('[MeshForge] scythe reap: ' .. tostring(err)) end return end
	if O.slash then return O.slash(root) end
end
EV.spinring = function(root)
	if G.MeshForgeDesign == NAME then pcall(onReap, root, 'spinring') return end
	if O.spinring then return O.spinring(root) end
end
EV.shock = function(root)
	if G.MeshForgeDesign == NAME then pcall(onReap, root, 'shock') return end
	if O.shock then return O.shock(root) end
end
EV.burst = function(root)
	if G.MeshForgeDesign == NAME then pcall(starRise, root) return end
	if O.burst then return O.burst(root) end
end
EV.ghost = function(root)
	if O.ghost then pcall(O.ghost, root) end
	if G.MeshForgeDesign == NAME then
		sparkle(root.Position + Vector3.new(0, 1, 0), ColorSequence.new(Color3.new(1, 1, 1), C(170, 160, 255)), 14, NumberRange.new(2, 6), 0.3)
	end
end

print('[MeshForge] Celestial Orrery (scythe) ready: harvest moon + ' .. #ULTS .. ' ultimates')
return true
