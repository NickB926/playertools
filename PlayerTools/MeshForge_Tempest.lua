-- Tempest Heart: a storm greatsword (load after MeshForge_Orrery.lua, it borrows the Orrery effects kit).
--   * the blade is a hollow frame of jagged lightning-bolt rails holding a living thundercloud, lightning
--     forking up through it from guard to tip; crystal shards orbit the blade on three tilted rings
--   * the guard is the Eye of the Storm: a glass crystal with a vortex spinning inside, an electric ring
--     whirling round it and two swept storm-steel fins edged with lightning
--   * a coil-wrapped grip and a storm-crystal pommel with its own little ring of lightning
--   * STORM CHARGE: a thundercloud gathers 10 studs above your head and grows darker and angrier with every
--     hit, lightning crackling from it into your blade; when it is full, the next swing calls an ultimate
-- Visual only, like the rest of MeshForge. G.MFTempestAutoUlt = false stops the cloud firing ultimates by itself.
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

local NAME = 'Tempest Heart'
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
local ringPart, crescentMesh = K.ringPart, K.crescent
local worldCracks, fissures = K.worldCracks, K.fissures
local FX = K.fx

-- palette
local CYAN, ICE, VIOLET, WHITE = C(90, 220, 255), C(190, 240, 255), C(160, 110, 255), C(245, 250, 255)
local STORM, STORM2, STEEL = C(42, 46, 62), C(70, 76, 98), C(58, 62, 78)

-- =====================================================================================================
-- the model (grip at the origin, blade up +Y, flat in the XY plane)
-- =====================================================================================================
local function jag(a, b, n, amt, seed)
	local r = Random.new(seed)
	local pts = { a }
	local d = b - a
	local side = d:Cross(Vector3.zAxis)
	side = side.Magnitude > 0.01 and side.Unit or Vector3.xAxis
	for i = 1, n - 1 do
		local t = i / n
		pts[#pts + 1] = a + d * t + side * ((r:NextNumber() - 0.5) * 2 * amt * math.sin(t * math.pi)) + Vector3.zAxis * ((r:NextNumber() - 0.5) * amt * 0.3)
	end
	pts[#pts + 1] = b
	return pts
end
local function hw(y) return lerpList({ { 1.35, 0.5 }, { 2.4, 0.66 }, { 5.5, 0.6 }, { 8.2, 0.42 }, { 9.6, 0.18 }, { 10.4, 0 } }, y) end

M.themes[NAME] = ColorSequence.new({ ColorSequenceKeypoint.new(0, WHITE), ColorSequenceKeypoint.new(0.4, CYAN), ColorSequenceKeypoint.new(1, VIOLET) })
M.customs[NAME] = function()
	local list = {}
	local function addB(b) list[#list + 1] = b return b end
	local steel = addB(M.newBuilder(Enum.Material.Metal))
	local cloud = addB(M.newBuilder(Enum.Material.SmoothPlastic))
	local bolt = addB(M.newBuilder(Enum.Material.Neon))
	bolt.fx = { light = CYAN, range = 16, brightness = 2.6, particles = {
		{ color = ColorSequence.new(WHITE, CYAN), rate = 40, life = NumberRange.new(0.1, 0.25), speed = NumberRange.new(4, 9), size = NS(0.12, 0), texture = TEX_SPARK, drag = 4 },
		{ color = ColorSequence.new(ICE, VIOLET), rate = 18, life = NumberRange.new(0.5, 1.1), speed = NumberRange.new(0.1, 0.6), size = NS(0.14, 0), texture = TEX_SPARK, rotSpeed = NumberRange.new(-90, 90) },
		{ color = ColorSequence.new(C(90, 100, 130), C(40, 44, 60)), rate = 8, life = NumberRange.new(1.2, 2), speed = NumberRange.new(0, 0.3), size = NS(0.8, 1.8), texture = TEX_SMOKE, transparency = NS(0.75, 1) },
	} }
	local haze = addB(M.newBuilder(Enum.Material.Neon)); haze.transparency = 0.55

	-- ---------- the blade: two jagged lightning rails ----------
	for _, sx in ipairs({ 1, -1 }) do
		local rail, edgeP = {}, {}
		local k = 0
		for y = 1.35, 10.3, 0.55 do
			k += 1
			local z = (k % 2 == 0) and 0.13 or -0.07
			local w = hw(y) + z * (hw(y) / 0.6)
			rail[#rail + 1] = V(sx * w, y)
			edgeP[#edgeP + 1] = V(sx * (w + 0.07), y)
		end
		rail[#rail + 1] = V(0, 10.45); edgeP[#edgeP + 1] = V(0, 10.55)
		steel:tube(rail, { { 0, 0.085 }, { 0.8, 0.06 }, { 1, 0.02 } }, STEEL, { seg = 6, sub = 1, w = 1.2, d = 0.9 })
		bolt:tube(edgeP, { { 0, 0.03 }, { 0.9, 0.02 }, { 1, 0.006 } }, { { 0, ICE }, { 0.5, CYAN }, { 1, WHITE } }, { seg = 4, sub = 1 })
	end
	-- the thundercloud held between the rails (a dark plate with storm gas drifting over both faces)
	do
		local rings, cols = {}, {}
		for i = 0, 40 do
			local y = 1.4 + (9.9 - 1.4) * i / 40
			local w = hw(y) * 0.86
			local th = 0.035
			rings[#rings + 1] = { V(-w, y), V(0, y, th), V(w, y), V(0, y, -th) }
			cols[#cols + 1] = lerpList({ { 0, C(26, 28, 42) }, { 0.5, C(36, 34, 58) }, { 1, C(30, 44, 70) } }, i / 40)
		end
		cloud:loft(rings, cols, true, true)
		for _, sz in ipairs({ 1, -1 }) do
			for band = 0, 2 do
				local nr, nc = {}, {}
				for y = 1.5, 9.6, 0.15 do
					local w = hw(y) * 0.8
					local c = math.sin(y * 1.3 + band * 2.1) * w * 0.45
					local ww = w * (0.18 + 0.1 * math.sin(y * 2.7 + band))
					local ring = { V(c - ww, y, sz * 0.042), V(c, y, sz * 0.05), V(c + ww, y, sz * 0.042) }
					if sz < 0 then ring = { ring[3], ring[2], ring[1] } end
					nr[#nr + 1] = ring
					nc[#nc + 1] = lerpList({ { 0, C(110, 120, 160) }, { 0.5, C(130, 110, 200) }, { 1, C(90, 160, 220) } }, (y - 1.5) / 8.1)
				end
				haze:loft(nr, nc, false, false)
			end
		end
	end
	-- lightning forking up through the cloud, both faces
	local seed = 11
	for _, sz in ipairs({ 1, -1 }) do
		local main = jag(V(0, 1.45, sz * 0.055), V(0, 9.9, sz * 0.055), 18, 0.28, seed); seed += 1
		bolt:tube(main, { { 0, 0.035 }, { 0.6, 0.028 }, { 1, 0.01 } }, { { 0, WHITE }, { 0.5, ICE }, { 1, WHITE } }, { seg = 4, sub = 1 })
		for b = 1, 7 do
			local from = main[2 + b * 2]
			local dir = (b % 2 == 0) and 1 or -1
			local to = from + V(dir * hw(from.Y) * SR:NextNumber(0.55, 0.8), SR:NextNumber(0.3, 0.9), 0)
			local br = jag(from, to, 5, 0.12, seed); seed += 1
			bolt:tube(br, { { 0, 0.018 }, { 1, 0.004 } }, { { 0, ICE }, { 1, CYAN } }, { seg = 3, sub = 1 })
			if b % 2 == 1 then
				local to2 = br[3] + V(dir * 0.18, 0.35, 0)
				bolt:tube(jag(br[3], to2, 3, 0.06, seed), { { 0, 0.01 }, { 1, 0.003 } }, VIOLET, { seg = 3, sub = 1 }); seed += 1
			end
		end
	end
	-- the forked lightning tip
	for _, sx in ipairs({ 1, -1 }) do
		bolt:tube(jag(V(0, 9.9), V(sx * 0.32, 11.0), 4, 0.08, seed), { { 0, 0.04 }, { 1, 0 } }, { { 0, ICE }, { 1, WHITE } }, { seg = 4, sub = 1 }); seed += 1
	end
	bolt:tube(jag(V(0, 9.9), V(0, 11.35), 5, 0.06, seed), { { 0, 0.05 }, { 1, 0 } }, WHITE, { seg = 4, sub = 1 })
	local tip = addB(M.newBuilder(Enum.Material.Neon))
	tip.anim = 'pulse'; tip.speed = 7; tip.amp = 0.25
	tip:gem(V(0, 10.6), 0.11, 0.11, 0.11, WHITE)
	tip:gem(V(0, 10.6), 0.02, 0.55, 0.02, ICE)
	tip:gem(V(0, 10.6), 0.4, 0.02, 0.02, ICE)
	-- crystal shards orbiting the blade on three tilted rings
	for k, spec in ipairs({ { 3.2, 1.05, CFrame.Angles(rad(14), 0, rad(18)), 1.4 }, { 5.6, 1.0, CFrame.Angles(rad(-18), 0, rad(-12)), -1.1 }, { 8.0, 0.75, CFrame.Angles(rad(10), 0, rad(-22)), 1.8 } }) do
		local y, R, tilt, spd = spec[1], spec[2], spec[3], spec[4]
		local path = addB(M.newBuilder(Enum.Material.Neon)); path.transparency = 0.6
		local from = #path.verts + 1
		torus(path, V(0, y), R, 0.006, 40, 3, CYAN)
		for i = from, #path.verts do path.verts[i] = V(0, y) + tilt:VectorToWorldSpace(path.verts[i] - V(0, y)) end
		for s = 0, 2 do
			local sh = addB(M.newBuilder(Enum.Material.Neon)); sh.transparency = 0.15
			sh.anim = 'orbit'; sh.axis = V(0, y); sh.tilt = tilt; sh.speed = spd; sh.phase = s * math.pi * 2 / 3 + k
			local p = V(R, y)
			sh:gem(p, 0.05, 0.16, 0.05, (s == 1) and VIOLET or ICE)
			sh:gem(p + V(0.04, 0.05, 0.02), 0.025, 0.08, 0.025, WHITE)
		end
	end

	-- ---------- detail work on the blade ----------
	-- a torus turned to face a given way (torus() builds rings in the XZ plane)
	local function ringAt(b, c, R, r, col, cf, spikes, segR)
		local from = #b.verts + 1
		torus(b, c, R, r, segR or 24, 4, col, spikes)
		for i = from, #b.verts do b.verts[i] = c + cf:VectorToWorldSpace(b.verts[i] - c) end
	end
	local FACE = CFrame.Angles(rad(90), 0, 0) -- ring standing in the blade's plane
	local glow = addB(M.newBuilder(Enum.Material.Neon))
	-- storm-steel barbs on every outward zig of the rails, each tipped with a spark
	for _, sx in ipairs({ 1, -1 }) do
		local k = 0
		for y = 1.35, 10.3, 0.55 do
			k += 1
			if k % 2 == 0 and y > 1.8 and y < 9.4 then
				local w = hw(y) + 0.13 * (hw(y) / 0.6)
				local base = V(sx * w, y)
				local len = 0.18 + 0.1 * (1 - y / 10)
				local tipP = base + V(sx * len, len * 0.7)
				steel:tube({ base, base + V(sx * len * 0.55, len * 0.3), tipP }, { { 0, 0.05 }, { 1, 0.004 } }, STEEL, { seg = 5, sub = 1 })
				glow:gem(tipP, 0.022, 0.022, 0.022, ICE)
			end
		end
		-- a conduit line of violet light running just inside each rail
		local cond = {}
		for y = 1.5, 9.6, 0.3 do cond[#cond + 1] = V(sx * hw(y) * 0.84, y, 0.04) end
		glow:tube(cond, 0.008, { { 0, VIOLET }, { 0.5, CYAN }, { 1, VIOLET } }, { seg = 3, sub = 1 })
		local cond2 = {}
		for y = 1.5, 9.6, 0.3 do cond2[#cond2 + 1] = V(sx * hw(y) * 0.84, y, -0.04) end
		glow:tube(cond2, 0.008, { { 0, VIOLET }, { 0.5, CYAN }, { 1, VIOLET } }, { seg = 3, sub = 1 })
	end
	-- cross-braces holding the rails together, each with a glowing capacitor ring at its heart
	for i, y in ipairs({ 2.7, 4.7, 6.7, 8.5 }) do
		local w = hw(y) * 0.92
		for _, sz in ipairs({ 1, -1 }) do
			steel:tube({ V(-w, y, sz * 0.05), V(-w * 0.35, y + 0.04, sz * 0.06), V(0, y, sz * 0.065), V(w * 0.35, y + 0.04, sz * 0.06), V(w, y, sz * 0.05) }, 0.028, STEEL, { seg = 5, sub = 2 })
		end
		local cR = 0.13 - i * 0.012
		ringAt(steel, V(0, y), cR, 0.028, C(84, 90, 112), FACE, { n = 6, len = 0.05, r = 0.012, color = C(150, 160, 190) })
		ringAt(glow, V(0, y, 0.0), cR * 0.62, 0.012, (i % 2 == 0) and VIOLET or CYAN, FACE)
		glow:gem(V(0, y, 0.07), 0.04, 0.06, 0.02, WHITE)
		glow:gem(V(0, y, -0.07), 0.04, 0.06, 0.02, WHITE)
	end
	-- loose shards of storm-steel floating off both edges, tied to the rails by little arcs
	local floatB = addB(M.newBuilder(Enum.Material.Metal))
	floatB.anim = 'pulse'; floatB.speed = 2.6; floatB.amp = 0.05
	local floatG = addB(M.newBuilder(Enum.Material.Neon))
	floatG.anim = 'pulse'; floatG.speed = 2.6; floatG.amp = 0.05
	for _, sx in ipairs({ 1, -1 }) do
		for j, y in ipairs({ 3.6, 5.6, 7.5 }) do
			local x = sx * (hw(y) + 0.42 + 0.04 * j)
			local p = V(x, y + sx * 0.1)
			local h = 0.42 - j * 0.06
			floatB:loft({
				{ p + V(0, -h), p + V(0, -h, 0.002), p + V(0.002, -h), p + V(0, -h, -0.002) },
				{ p + V(-sx * 0.06, -h * 0.3), p + V(0, -h * 0.3, 0.035), p + V(sx * 0.06, -h * 0.3), p + V(0, -h * 0.3, -0.035) },
				{ p + V(sx * 0.03, h * 0.2), p + V(0, h * 0.2, 0.03), p + V(sx * 0.09, h * 0.2), p + V(0, h * 0.2, -0.03) },
				{ p + V(sx * 0.02, h), p + V(sx * 0.02, h, 0.002), p + V(sx * 0.022, h), p + V(sx * 0.02, h, -0.002) },
			}, { STEEL, STEEL, C(84, 90, 112), STEEL }, false, false)
			floatG:tube({ p + V(sx * 0.07, -h * 0.4, 0), p + V(sx * 0.1, 0, 0), p + V(sx * 0.07, h * 0.6, 0) }, 0.008, ICE, { seg = 3, sub = 1 })
			local railP = V(sx * (hw(y) + 0.08), y)
			glow:tube(jag(railP, p + V(-sx * 0.05, 0), 4, 0.05, seed), { { 0, 0.01 }, { 1, 0.004 } }, CYAN, { seg = 3, sub = 1 }); seed += 1
		end
	end
	-- the collar where the blade meets the guard: storm-steel plates with glowing slots and two charge cells
	for _, sz in ipairs({ 1, -1 }) do
		local rings, cols = {}, {}
		for i = 0, 6 do
			local y = 1.25 + i * 0.1
			local w = hw(math.max(y, 1.36)) + 0.06 - i * 0.012
			local zz = sz * (0.05 + 0.02 * math.sin(i / 6 * math.pi))
			local ring = { V(-w, y, sz * 0.03), V(0, y, zz + sz * 0.03), V(w, y, sz * 0.03), V(0, y, sz * 0.025) }
			if sz < 0 then ring = { ring[3], ring[2], ring[1], ring[4] } end
			rings[#rings + 1] = ring
			cols[#cols + 1] = STEEL:Lerp(C(90, 96, 120), i / 6)
		end
		steel:loft(rings, cols, true, true)
		for s = -1, 1 do glow:gem(V(s * 0.2, 1.5, sz * 0.085), 0.03, 0.09, 0.012, (s == 0) and WHITE or CYAN) end
	end
	for _, sx in ipairs({ 1, -1 }) do
		local cx = sx * (hw(1.5) + 0.12)
		steel:tube({ V(cx, 1.28), V(cx, 1.88) }, 0.05, C(40, 42, 56), { seg = 8, sub = 1 })
		for r = 0, 2 do ringAt(glow, V(cx, 1.38 + r * 0.2), 0.055, 0.01, (r == 1) and VIOLET or CYAN, CFrame.new(), nil, 12) end
		glow:gem(V(cx, 1.95), 0.03, 0.06, 0.03, WHITE)
	end
	-- a spinning halo crackling around the tip
	local halo = addB(M.newBuilder(Enum.Material.Neon))
	halo.anim = 'spin'; halo.speed = 3.5; halo.tilt = CFrame.Angles(rad(12), 0, rad(8))
	torus(halo, V(0, 10.25), 0.3, 0.012, 30, 3, ICE, { n = 6, len = 0.09, r = 0.012, color = WHITE })
	local halo2 = addB(M.newBuilder(Enum.Material.Neon)); halo2.transparency = 0.35
	halo2.anim = 'spin'; halo2.speed = -2.2; halo2.tilt = CFrame.Angles(rad(-15), 0, rad(-10))
	torus(halo2, V(0, 9.75), 0.42, 0.008, 30, 3, VIOLET)

	-- ---------- the guard: the Eye of the Storm ----------
	local EYE = V(0, 1.05, 0)
	local glass = addB(M.newBuilder(Enum.Material.Glass)); glass.transparency = 0.45
	glass:gem(EYE, 0.3, 0.42, 0.3, C(150, 200, 255))
	local vortex = addB(M.newBuilder(Enum.Material.Neon))
	vortex.anim = 'spin'; vortex.speed = 4; vortex.tilt = CFrame.Angles(rad(90), 0, 0)
	for arm = 0, 2 do
		local pts = {}
		for i = 0, 16 do
			local t = i / 16
			local a = arm * math.pi * 2 / 3 + t * math.pi * 2.2
			local r = 0.04 + t * 0.24
			pts[#pts + 1] = EYE + Vector3.new(math.cos(a) * r, (t - 0.5) * 0.12, math.sin(a) * r)
		end
		vortex:tube(pts, { { 0, 0.03 }, { 1, 0.006 } }, { { 0, WHITE }, { 0.5, CYAN }, { 1, VIOLET } }, { seg = 4, sub = 1 })
	end
	vortex:gem(EYE, 0.06, 0.06, 0.06, WHITE)
	for k, spec in ipairs({ { 0.46, CFrame.Angles(rad(90), 0, rad(20)), 3 }, { 0.52, CFrame.Angles(rad(20), 0, rad(70)), -2.4 } }) do
		local ring = addB(M.newBuilder(Enum.Material.Neon))
		ring.anim = 'spin'; ring.speed = spec[3]; ring.tilt = spec[2]
		local pts = {}
		for i = 0, 36 do
			local a = i / 36 * math.pi * 2
			local r = spec[1] + ((i % 2 == 0) and 0.03 or -0.03)
			pts[#pts + 1] = EYE + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
		end
		ring:tube(pts, 0.012, k == 1 and CYAN or VIOLET, { seg = 3, sub = 1 })
	end
	torus(steel, EYE, 0.36, 0.045, 32, 6, STEEL, { n = 8, len = 0.1, r = 0.02, color = C(150, 160, 190) })
	-- storm-steel wings: swept fins with a jagged lightning-bolt top edge, neon along the edge
	local function fin(curve, hTop, hBot, th0, sx, zig)
		local rings, cols, edge = {}, {}, {}
		local n = #curve
		for i, p in ipairs(curve) do
			local t = (i - 1) / (n - 1)
			local taper = (1 - t) ^ 0.9
			local top = hTop * taper + 0.015 + ((i % 2 == 0) and zig or -zig * 0.4) * taper
			local bot = hBot * taper + 0.01
			local th = th0 * taper + 0.01
			local ring = { p + V(0, top), p + V(0, 0, th), p + V(0, -bot), p + V(0, 0, -th) }
			if sx < 0 then ring = { ring[1], ring[4], ring[3], ring[2] } end
			rings[#rings + 1] = ring
			cols[#cols + 1] = STEEL:Lerp(STORM, t)
			edge[#edge + 1] = p + V(0, top + 0.012)
		end
		steel:loft(rings, cols, true, true)
		bolt:tube(edge, { { 0, 0.016 }, { 1, 0.004 } }, { { 0, ICE }, { 1, CYAN } }, { seg = 3, sub = 1 })
	end
	for _, sx in ipairs({ 1, -1 }) do
		local curve, low = {}, {}
		for i = 0, 14 do
			local t = i / 14
			curve[#curve + 1] = V(sx * (0.3 + 1.35 * t), 1.0 + 0.6 * t ^ 1.7 - 0.12 * math.sin(t * math.pi))
		end
		for i = 0, 8 do
			local t = i / 8
			low[#low + 1] = V(sx * (0.3 + 0.7 * t), 0.92 - 0.42 * t ^ 1.3, -0.01)
		end
		fin(curve, 0.2, 0.1, 0.07, sx, 0.07)
		fin(low, 0.07, 0.06, 0.05, sx, 0.03)
		bolt:tube(jag(curve[1], curve[#curve] + V(sx * 0.15, 0.1, 0), 9, 0.08, seed), { { 0, 0.02 }, { 1, 0.004 } }, { { 0, WHITE }, { 1, CYAN } }, { seg = 3, sub = 1 }); seed += 1
		bolt:tube(jag(curve[4], curve[4] + V(sx * 0.3, -0.45, 0.05), 4, 0.06, seed), { { 0, 0.014 }, { 1, 0.003 } }, VIOLET, { seg = 3, sub = 1 }); seed += 1
		local tipP = curve[#curve] + V(sx * 0.18, 0.12, 0)
		bolt:gem(tipP, 0.05, 0.05, 0.05, WHITE)
		-- a third, middle fin fanned between the two, and an arc leaping from the wing tip up to the rail
		local mid = {}
		for i = 0, 10 do
			local t = i / 10
			mid[#mid + 1] = V(sx * (0.32 + 1.0 * t), 0.98 + 0.12 * t - 0.08 * math.sin(t * math.pi), 0.02)
		end
		fin(mid, 0.09, 0.07, 0.05, sx, 0.045)
		bolt:tube(jag(tipP, V(sx * (hw(2.6) + 0.1), 2.6), 6, 0.1, seed), { { 0, 0.012 }, { 1, 0.006 } }, { { 0, WHITE }, { 1, CYAN } }, { seg = 3, sub = 1 }); seed += 1
		-- rivets along the main fin
		for i = 3, 11, 4 do steel:gem(curve[i] + V(0, 0.02, 0.07 * (1 - (i - 1) / 14) + 0.012), 0.022, 0.022, 0.012, C(150, 160, 190)) end
	end
	-- a crown of small spikes rising off the eye, up around the blade's base
	for s = -2, 2 do
		local a = s * 0.32
		local base = EYE + V(math.sin(a) * 0.3, math.cos(a) * 0.3)
		local tipC = EYE + V(math.sin(a) * 0.62, math.cos(a) * 0.62 + 0.05)
		if s ~= 0 then
			steel:tube({ base, (base + tipC) / 2 + V(0, 0, 0.02), tipC }, { { 0, 0.035 }, { 1, 0.003 } }, STEEL, { seg = 5, sub = 1 })
			glow:gem(tipC, 0.018, 0.018, 0.018, (math.abs(s) == 1) and ICE or VIOLET)
		end
	end

	-- ---------- the grip and the thunderhead pommel ----------
	steel:tube({ V(0, 0.75), V(0, -0.4), V(0, -1.55) }, { { 0, 0.075 }, { 1, 0.07 } }, C(34, 30, 42), { seg = 10, sub = 2 })
	local coil = {}
	for i = 0, 80 do
		local t = i / 80
		local a = t * math.pi * 2 * 7
		coil[#coil + 1] = V(math.cos(a) * 0.085, 0.7 - t * 2.2, math.sin(a) * 0.085)
	end
	bolt:tube(coil, 0.012, { { 0, CYAN }, { 0.5, ICE }, { 1, VIOLET } }, { seg = 3, sub = 1 })
	-- a violet counter-coil, raised wrap ridges and a clasp at the middle of the grip
	local coil2 = {}
	for i = 0, 80 do
		local t = i / 80
		local a = -t * math.pi * 2 * 5 + 1
		coil2[#coil2 + 1] = V(math.cos(a) * 0.082, 0.7 - t * 2.2, math.sin(a) * 0.082)
	end
	bolt:tube(coil2, 0.007, VIOLET, { seg = 3, sub = 1 })
	for y = 0.55, -1.45, -0.2 do
		if math.abs(y + 0.4) > 0.12 then torus(cloud, V(0, y), 0.077, 0.012, 16, 3, C(48, 44, 60)) end
	end
	torus(steel, V(0, -0.4), 0.095, 0.035, 20, 5, STEEL, { n = 4, len = 0.06, r = 0.015, color = C(150, 160, 190) })
	for k = 0, 3 do
		local a = k / 4 * math.pi * 2 + math.pi / 4
		glow:gem(V(math.cos(a) * 0.12, -0.4, math.sin(a) * 0.12), 0.018, 0.03, 0.018, CYAN)
	end
	torus(steel, V(0, 0.75), 0.1, 0.03, 20, 5, STEEL)
	torus(steel, V(0, -1.55), 0.1, 0.03, 20, 5, STEEL)
	torus(steel, V(0, -1.64), 0.085, 0.02, 20, 4, C(84, 90, 112))
	local PM = V(0, -1.82)
	-- a dark storm-crystal pommel with lightning shards jutting from it
	steel:gem(PM, 0.15, 0.26, 0.15, STORM2)
	steel:gem(PM + V(0, 0.02), 0.11, 0.11, 0.11, STEEL)
	bolt:gem(PM + V(0.17, 0), 0.08, 0.02, 0.02, ICE)
	bolt:gem(PM + V(-0.17, 0), 0.08, 0.02, 0.02, ICE)
	bolt:gem(PM + V(0, 0, 0.17), 0.02, 0.02, 0.08, CYAN)
	bolt:gem(PM + V(0, 0, -0.17), 0.02, 0.02, 0.08, CYAN)
	local pring = addB(M.newBuilder(Enum.Material.Neon))
	pring.anim = 'spin'; pring.speed = 5; pring.tilt = CFrame.Angles(rad(70), 0, rad(15))
	local pp = {}
	for i = 0, 24 do
		local a = i / 24 * math.pi * 2
		local r = 0.26 + ((i % 2 == 0) and 0.03 or -0.02)
		pp[#pp + 1] = PM + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
	end
	pring:tube(pp, 0.01, CYAN, { seg = 3, sub = 1 })
	bolt:tube(jag(PM, PM + V(0.05, -0.4, 0), 4, 0.05, seed), { { 0, 0.02 }, { 1, 0 } }, WHITE, { seg = 3, sub = 1 })
	-- three sparks circling the pommel
	for s = 0, 2 do
		local sp = addB(M.newBuilder(Enum.Material.Neon))
		sp.anim = 'orbit'; sp.axis = PM; sp.tilt = CFrame.Angles(rad(25), 0, rad(-20)); sp.speed = 3.2; sp.phase = s * math.pi * 2 / 3
		sp:gem(PM + V(0.36, 0), 0.03, 0.03, 0.03, (s == 0) and WHITE or ICE)
		sp:gem(PM + V(0.36, 0), 0.008, 0.08, 0.008, CYAN)
	end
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
local function myRoot()
	local ch = lp.Character
	return ch and ch:FindFirstChild('HumanoidRootPart'), ch and ch:FindFirstChildOfClass('Humanoid')
end
local function equipped() return G.MeshForgeDesign == NAME and G.MeshForgeConn ~= nil end
local function flatLook(cf)
	local l = Vector3.new(cf.LookVector.X, 0, cf.LookVector.Z)
	return l.Magnitude > 0.01 and l.Unit or Vector3.zAxis
end
local function weaponHandle()
	local ci = workspace:FindFirstChild('CharacterItems')
	local f = ci and ci:FindFirstChild(tostring(lp.UserId))
	f = f and f:FindFirstChild('RightWeapon')
	if not f then return nil end
	for _, d in ipairs(f:GetChildren()) do
		local w = d:IsA('BasePart') and d:GetAttribute('_MeshForge') and d:FindFirstChildOfClass('Weld')
		if w and w.Part0 then return w.Part0 end
	end
	return nil
end
local function bladePoint(y)
	local h = weaponHandle()
	if h then return h.CFrame * V(0, y or 6, 0) end
	local root = myRoot()
	return root and (root.Position + Vector3.new(0, 3, 0)) or Vector3.zero
end
local function move(name, dur)
	if not S.swings[name] then return end
	pcall(S.play, name, { replace = true, base = S.holds.greatsword, duration = dur })
end
local function pinnedNow()
	return typeof(G.SB2DivePinPos) == 'Vector3' or G.SB2CombatAnchorHolding == true or G.SB2AutoFloorDodgeOn == true
end
local function light(parent, col, range, bright)
	local l = Instance.new('PointLight'); l.Color = col; l.Range = range; l.Brightness = bright; l.Shadows = false; l.Parent = parent
	return l
end
local function flash(pos, col, range, bright, t)
	local p = fxPart({ Transparency = 1, Size = Vector3.one * 0.2, CFrame = CFrame.new(pos) })
	local l = light(p, col, range, bright)
	TweenService:Create(l, TweenInfo.new(t or 0.3), { Brightness = 0 }):Play()
	Debris:AddItem(p, (t or 0.3) + 0.05)
end
local function flatRing(pos, col, r0, r1, life, tr0, thick)
	local r = ringPart(); r.Color = col
	local bs = r.Size
	r.CFrame = CFrame.new(pos); r.Size = Vector3.new(bs.X * r0, bs.Y * (thick or 1.5), bs.Z * r0); r.Transparency = tr0 or 0.05; r.Parent = FX
	TweenService:Create(r, TweenInfo.new(life, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Size = Vector3.new(bs.X * r1, bs.Y * (thick or 1.5) * 2, bs.Z * r1), Transparency = 1 }):Play()
	Debris:AddItem(r, life + 0.05)
	return r
end
local function ground(pos) return groundBelow(pos) or (pos - Vector3.new(0, 3, 0)) end

-- lightning: a jagged bolt from a to b, white core in a coloured sheath, with forks. Returns the points.
local LITE = false
local function bolt(a, b, o)
	o = o or {}
	local d = b - a
	local len = d.Magnitude
	if len < 0.1 then return { a, b } end
	local col = o.col or CYAN
	local w = o.w or 0.35
	local n = o.seg or math.clamp(math.floor(len / 3.5), 4, LITE and 10 or 16)
	-- thin bolts during an ultimate are one part per segment (no separate white core): half the parts
	local single = o.nocore or (LITE and w < 0.6)
	local sheathCol = single and col:Lerp(WHITE, 0.45) or col
	local jagA = o.jag or math.min(len * 0.12, 6)
	local u = d.Unit
	local s1 = u:Cross(math.abs(u.Y) < 0.95 and Vector3.yAxis or Vector3.xAxis).Unit
	local s2 = u:Cross(s1).Unit
	local pts = { a }
	for i = 1, n - 1 do
		local t = i / n
		local env = math.sin(t * math.pi) ^ 0.7
		pts[#pts + 1] = a + d * t + (s1 * SR:NextNumber(-1, 1) + s2 * SR:NextNumber(-1, 1)) * jagA * env
	end
	pts[#pts + 1] = b
	local life = o.life or 0.28
	for i = 1, #pts - 1 do
		local p, q = pts[i], pts[i + 1]
		local L = (q - p).Magnitude
		local cf = CFrame.lookAt((p + q) / 2, q)
		local outer = fxPart({ Material = Enum.Material.Neon, Color = sheathCol, Transparency = single and 0.1 or 0.25, Size = Vector3.new(w, w, L + w * 0.5), CFrame = cf })
		TweenService:Create(outer, TweenInfo.new(life, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Transparency = 1, Size = Vector3.new(w * 0.2, w * 0.2, L) }):Play()
		Debris:AddItem(outer, life + 0.05)
		if not single then
			local core = fxPart({ Material = Enum.Material.Neon, Color = WHITE, Size = Vector3.new(w * 0.4, w * 0.4, L + w * 0.3), CFrame = cf })
			TweenService:Create(core, TweenInfo.new(life * 0.8, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Transparency = 1 }):Play()
			Debris:AddItem(core, life + 0.05)
		end
	end
	local forks = o.forks or (LITE and 1 or math.clamp(math.floor(len / 14), 1, 3))
	if (o.depth or 0) < 1 then
		for _ = 1, forks do
			local i = SR:NextInteger(2, math.max(2, #pts - 1))
			local from = pts[i]
			local fd = (u + (s1 * SR:NextNumber(-1, 1) + s2 * SR:NextNumber(-1, 1)) * 0.9).Unit
			bolt(from, from + fd * len * SR:NextNumber(0.15, 0.35), { col = o.forkCol or col, w = w * 0.5, life = life * 0.9, depth = (o.depth or 0) + 1, forks = 1, seg = math.clamp(math.floor(n / 2), 3, 7) })
		end
	end
	return pts
end
-- ---------- the storm crater ----------
-- a lightning strike's scar: a broken ring of basalt slabs heaved up around a pit of black fulgurite glass
-- with a molten core cooling white -> cyan -> violet -> dark; glass crystals jutting from the rim; branching
-- Lichtenberg burns racing out across the ground (following the terrain); a ring of dust rolling outward;
-- static still arcing across the rim for a moment; steam and sparks. A trimmed version during ultimates.
local BASALT = { C(46, 48, 58), C(62, 64, 76), C(34, 36, 44), C(74, 72, 82) }
local function lichtenberg(center, col, arms, reach, depthMax, life, cap)
	local made, CAP = 0, cap or (LITE and 18 or 110)
	local SPEED = 140
	local function arm(p, a, len, w, depth, dist)
		local steps = depth == 0 and 5 or 3
		local lastY = p.Y
		for s = 1, steps do
			if made >= CAP then return end
			a += SR:NextNumber(-0.5, 0.5)
			local stepL = len / steps
			local q = p + Vector3.new(math.cos(a), 0, math.sin(a)) * stepL
			local g = groundBelow(Vector3.new(q.X, lastY + 2, q.Z))
			q = g and Vector3.new(q.X, g.Y, q.Z) or Vector3.new(q.X, lastY, q.Z)
			lastY = q.Y
			local ww = w * (1 - (s - 1) / steps * 0.5)
			local a1, b1 = p + Vector3.new(0, 0.09, 0), q + Vector3.new(0, 0.09, 0)
			local L = (b1 - a1).Magnitude
			local cr = fxPart({ Material = Enum.Material.Neon, Color = WHITE, Size = Vector3.new(ww, 0.07, 0.05), CFrame = CFrame.lookAt((a1 + b1) / 2, b1) })
			made += 1
			local d0 = dist / SPEED
			task.delay(d0, function()
				if not cr.Parent then return end
				TweenService:Create(cr, TweenInfo.new(stepL / SPEED), { Size = Vector3.new(ww, 0.07, L) }):Play()
				TweenService:Create(cr, TweenInfo.new(life * 0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Color = col }):Play()
				task.delay(life * 0.35, function() if cr.Parent then TweenService:Create(cr, TweenInfo.new(life * 0.4), { Color = VIOLET:Lerp(C(40, 30, 70), 0.4) }):Play() end end)
			end)
			task.delay(life * 0.75 + d0, function() if cr.Parent then fadeOut(cr, life * 0.25) end end)
			-- side branches peel off (Lichtenberg figures fork again and again)
			if depth < depthMax and SR:NextNumber() < (depth == 0 and 0.75 or 0.5) then
				local side = (SR:NextNumber() < 0.5) and -1 or 1
				task.spawn(arm, q, a + side * SR:NextNumber(0.45, 1.0), len * SR:NextNumber(0.4, 0.6), w * 0.6, depth + 1, dist + stepL * s)
			end
			p = q
			dist += stepL
		end
	end
	for i = 1, arms do
		local a = i / arms * math.pi * 2 + SR:NextNumber(-0.3, 0.3)
		task.spawn(arm, center, a, reach * SR:NextNumber(0.75, 1.1), 0.32, 0, 0)
	end
end
local function stormCrater(pos, col, size)
	col = col or CYAN
	local g, n = groundBelow(pos)
	g = g or pos; n = n or Vector3.yAxis
	local right = n:Cross(Vector3.zAxis); right = right.Magnitude > 0.1 and right.Unit or Vector3.xAxis
	local floor = CFrame.fromMatrix(g, right, n) * CFrame.Angles(0, SR:NextNumber(0, math.pi * 2), 0)
	local life = LITE and SR:NextNumber(2.8, 3.6) or SR:NextNumber(4.5, 6)
	local lite = LITE
	local parts = {}
	local function keep(p) parts[#parts + 1] = p return p end
	-- little explosions only leave a scorch mark: a burn, a cooling glow, a few lightning scars and a puff
	if size < 6 then
		life = SR:NextNumber(2.4, 3.2)
		local scorch = keep(fxPart({ Shape = Enum.PartType.Cylinder, Material = Enum.Material.Slate, Color = C(18, 18, 24), Transparency = 0.3,
			Size = Vector3.new(0.05, size * 1.9, size * 1.9), CFrame = floor * CFrame.new(0, 0.03, 0) * CFrame.Angles(0, 0, rad(90)) }))
		local core = keep(fxPart({ Shape = Enum.PartType.Cylinder, Material = Enum.Material.Neon, Color = WHITE,
			Size = Vector3.new(0.06, size * 0.55, size * 0.55), CFrame = floor * CFrame.new(0, 0.07, 0) * CFrame.Angles(0, 0, rad(90)) }))
		TweenService:Create(core, TweenInfo.new(0.25), { Color = col }):Play()
		task.delay(0.25, function() if core.Parent then fadeOut(core, life * 0.6, { Color = VIOLET, Size = Vector3.new(0.06, size * 0.2, size * 0.2) }) end end)
		lichtenberg(g, col, lite and 3 or 5, size * 1.7, lite and 0 or 1, life, lite and 8 or 16)
		local src = keep(fxPart({ Transparency = 1, Size = Vector3.new(size * 0.8, 0.2, size * 0.8), CFrame = floor * CFrame.new(0, 0.3, 0) }))
		local dust = Instance.new('ParticleEmitter')
		dust.Texture = TEX_SMOKE; dust.Color = ColorSequence.new(C(110, 112, 128), C(60, 62, 74)); dust.LightInfluence = 0.4
		dust.Size = NS(size * 0.3, size * 0.8); dust.Transparency = NS(0.45, 1); dust.Lifetime = NumberRange.new(0.6, 1)
		dust.Speed = NumberRange.new(size * 2, size * 3.5); dust.Drag = 4; dust.SpreadAngle = Vector2.new(80, 80)
		dust.Rotation = NumberRange.new(0, 360); dust.Rate = 0; dust.EmissionDirection = Enum.NormalId.Top; dust.Parent = src
		dust:Emit(lite and 4 or 7)
		local em = Instance.new('ParticleEmitter')
		em.Texture = TEX_SPARK; em.Color = ColorSequence.new(WHITE, col); em.LightEmission = 1; em.LightInfluence = 0
		em.Size = NS(0.22, 0); em.Speed = NumberRange.new(4, 9); em.Acceleration = Vector3.new(0, -10, 0); em.Lifetime = NumberRange.new(0.4, 0.8)
		em.SpreadAngle = Vector2.new(60, 60); em.Rate = 0; em.EmissionDirection = Enum.NormalId.Top; em.Parent = src
		em:Emit(lite and 6 or 12)
		task.delay(life - 0.8, function() if scorch.Parent then fadeOut(scorch, 0.8) end end)
		for _, p in ipairs(parts) do Debris:AddItem(p, life + 1.2) end
		return
	end
	-- scorch: a wide dark burn under everything
	local scorch = keep(fxPart({ Shape = Enum.PartType.Cylinder, Material = Enum.Material.Slate, Color = C(18, 18, 24), Transparency = 0.25,
		Size = Vector3.new(0.06, size * 3.4, size * 3.4), CFrame = floor * CFrame.new(0, 0.03, 0) * CFrame.Angles(0, 0, rad(90)) }))
	-- the fulgurite pit: black glass with a molten core
	local pit = keep(fxPart({ Shape = Enum.PartType.Cylinder, Material = Enum.Material.Glass, Color = C(16, 20, 30), Reflectance = 0.35,
		Size = Vector3.new(0.1, size * 1.25, size * 1.25), CFrame = floor * CFrame.new(0, 0.07, 0) * CFrame.Angles(0, 0, rad(90)) }))
	local core = keep(fxPart({ Shape = Enum.PartType.Cylinder, Material = Enum.Material.Neon, Color = WHITE,
		Size = Vector3.new(0.08, size * 0.75, size * 0.75), CFrame = floor * CFrame.new(0, 0.1, 0) * CFrame.Angles(0, 0, rad(90)) }))
	TweenService:Create(core, TweenInfo.new(0.35), { Color = col }):Play()
	task.delay(0.35, function() if core.Parent then TweenService:Create(core, TweenInfo.new(life * 0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Color = VIOLET, Size = Vector3.new(0.08, size * 0.4, size * 0.4) }):Play() end end)
	task.delay(life * 0.5, function() if core.Parent then fadeOut(core, life * 0.4, { Color = C(40, 30, 70) }) end end)
	if not lite then
		-- molten veins crazing the glass
		for i = 1, 7 do
			local a = i / 7 * math.pi * 2 + SR:NextNumber(-0.3, 0.3)
			local r0, r1 = size * 0.3, size * SR:NextNumber(0.5, 0.62)
			local p0 = Vector3.new(math.cos(a) * r0, 0.12, math.sin(a) * r0)
			local p1 = Vector3.new(math.cos(a + 0.15) * r1, 0.12, math.sin(a + 0.15) * r1)
			local v = keep(fxPart({ Material = Enum.Material.Neon, Color = ICE, Size = Vector3.new(0.12, 0.05, (p1 - p0).Magnitude), CFrame = floor * CFrame.lookAt((p0 + p1) / 2, p1) }))
			TweenService:Create(v, TweenInfo.new(life * 0.6), { Color = VIOLET }):Play()
		end
	end
	-- the heaved rim: an inner ring of slabs sloping down into the pit, an outer ring tipping away from it
	local function slabRing(count, r0, r1, hMin, hMax, inward, delay)
		for i = 1, count do
			local a = i / count * math.pi * 2 + SR:NextNumber(-0.12, 0.12)
			local rm = (r0 + r1) / 2
			local h = size * SR:NextNumber(hMin, hMax)
			local width = 2 * math.pi * rm / count * SR:NextNumber(1.0, 1.35)
			local depth = (r1 - r0) * SR:NextNumber(0.9, 1.2)
			local dirOut = Vector3.new(math.cos(a), 0, math.sin(a))
			local at = dirOut * rm
			local look = inward and -dirOut or dirOut
			local w = Instance.new('WedgePart'); w.Anchored = true; w.CanCollide = false; w.CanQuery = false; w.CanTouch = false; w.CastShadow = false
			w.Material = (i % 3 == 0) and Enum.Material.Basalt or Enum.Material.Slate
			w.Color = BASALT[SR:NextInteger(1, #BASALT)]
			w.Size = Vector3.new(width, 0.1, depth)
			local final = floor * CFrame.lookAt(at + Vector3.new(0, h / 2 - h * 0.15, 0), at + look + Vector3.new(0, h / 2 - h * 0.15, 0)) * CFrame.Angles(SR:NextNumber(-0.08, 0.12), 0, SR:NextNumber(-0.12, 0.12))
			local startCF = final * CFrame.new(0, -h / 2, 0)
			w.CFrame = startCF; w.Parent = FX
			keep(w)
			task.delay(delay + SR:NextNumber(0, 0.05), function()
				if not w.Parent then return end
				TweenService:Create(w, TweenInfo.new(0.16, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Size = Vector3.new(width, h, depth), CFrame = final }):Play()
			end)
			task.delay(life - 0.9, function()
				if w.Parent then TweenService:Create(w, TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Size = Vector3.new(width, 0.1, depth), CFrame = startCF, Transparency = 1 }):Play() end
			end)
			-- a glowing seam on top of some slabs
			if not lite and i % 2 == 0 then
				local seam = keep(fxPart({ Material = Enum.Material.Neon, Color = col, Transparency = 1, Size = Vector3.new(width * 0.5, 0.05, 0.08),
					CFrame = floor * CFrame.lookAt(dirOut * (inward and r1 or r0) + Vector3.new(0, h * 0.86, 0), Vector3.new(0, h * 0.86, 0)) * CFrame.Angles(0, rad(90), 0) }))
				task.delay(delay + 0.15, function() if seam.Parent then seam.Transparency = 0.1; TweenService:Create(seam, TweenInfo.new(life * 0.6), { Color = VIOLET, Transparency = 0.6 }):Play() end end)
			end
		end
	end
	slabRing(lite and 7 or 14, size * 0.6, size * 1.05, 0.22, 0.42, true, 0)
	if not lite then slabRing(11, size * 1.05, size * 1.55, 0.15, 0.3, false, 0.05) end
	-- fulgurite crystals jutting out of the rim
	if not lite then
		for i = 1, 9 do
			local a = SR:NextNumber(0, math.pi * 2)
			local r = size * SR:NextNumber(0.75, 1.2)
			local hgt = size * SR:NextNumber(0.35, 0.7)
			local base = Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
			local tilt = CFrame.Angles(0, -a, 0) * CFrame.Angles(0, 0, rad(-15 - SR:NextNumber(0, 30)))
			local cr = keep(fxPart({ Material = Enum.Material.Glass, Color = col:Lerp(WHITE, 0.4), Transparency = 0.2, Reflectance = 0.3,
				Size = Vector3.new(size * 0.09, 0.05, size * 0.09), CFrame = floor * CFrame.new(base) * tilt * CFrame.Angles(0, rad(45), 0) }))
			local inner = keep(fxPart({ Material = Enum.Material.Neon, Color = ICE, Size = Vector3.new(size * 0.03, 0.05, size * 0.03), CFrame = cr.CFrame }))
			task.delay(0.05 + SR:NextNumber(0, 0.1), function()
				if not cr.Parent then return end
				local up = floor * CFrame.new(base) * tilt * CFrame.new(0, hgt / 2, 0) * CFrame.Angles(0, rad(45), 0)
				TweenService:Create(cr, TweenInfo.new(0.14, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Size = Vector3.new(size * 0.09, hgt, size * 0.09), CFrame = up }):Play()
				TweenService:Create(inner, TweenInfo.new(0.14, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Size = Vector3.new(size * 0.03, hgt * 0.9, size * 0.03), CFrame = up }):Play()
				TweenService:Create(inner, TweenInfo.new(life * 0.6), { Color = VIOLET }):Play()
			end)
		end
	end
	-- Lichtenberg burns
	lichtenberg(g, col, lite and 3 or 7, size * (lite and 2.4 or 3.6), lite and 1 or 3, life)
	-- a ring of dust rolling outward, steam and sparks rising
	local src = keep(fxPart({ Transparency = 1, Size = Vector3.new(size * 1.2, 0.2, size * 1.2), CFrame = floor * CFrame.new(0, 0.4, 0) }))
	local dust = Instance.new('ParticleEmitter')
	dust.Texture = TEX_SMOKE; dust.Color = ColorSequence.new(C(110, 112, 128), C(60, 62, 74)); dust.LightInfluence = 0.4
	dust.Size = NS(size * 0.35, size * 1.1); dust.Transparency = NS(0.35, 1); dust.Lifetime = NumberRange.new(0.8, 1.4)
	dust.Speed = NumberRange.new(size * 3, size * 5); dust.Drag = 4; dust.SpreadAngle = Vector2.new(84, 84); dust.Acceleration = Vector3.new(0, -2, 0)
	dust.RotSpeed = NumberRange.new(-60, 60); dust.Rotation = NumberRange.new(0, 360); dust.Rate = 0; dust.Shape = Enum.ParticleEmitterShape.Box
	dust.EmissionDirection = Enum.NormalId.Top; dust.Parent = src
	dust:Emit(lite and 8 or 26)
	local em = Instance.new('ParticleEmitter')
	em.Texture = TEX_SPARK; em.Color = ColorSequence.new(WHITE, col); em.LightEmission = 1; em.LightInfluence = 0
	em.Size = NS(0.25, 0); em.Speed = NumberRange.new(3, 8); em.Acceleration = Vector3.new(0, 4, 0); em.Lifetime = NumberRange.new(0.5, 1.2)
	em.SpreadAngle = Vector2.new(35, 35); em.Rate = lite and 8 or 28; em.Shape = Enum.ParticleEmitterShape.Box; em.EmissionDirection = Enum.NormalId.Top
	em.Parent = src
	if not lite then
		local steam = Instance.new('ParticleEmitter')
		steam.Texture = TEX_SMOKE; steam.Color = ColorSequence.new(C(160, 180, 220), C(90, 96, 120)); steam.LightInfluence = 0.3
		steam.Transparency = NS(0.65, 1); steam.Size = NS(size * 0.3, size * 1.0); steam.Speed = NumberRange.new(1.5, 3.5)
		steam.Lifetime = NumberRange.new(1.4, 2.4); steam.Rate = 7; steam.RotSpeed = NumberRange.new(-30, 30); steam.Shape = Enum.ParticleEmitterShape.Box
		steam.EmissionDirection = Enum.NormalId.Top; steam.Parent = src
		task.delay(life * 0.7, function() steam.Enabled = false end)
		-- static still arcing over the rim for a moment
		task.spawn(function()
			local t1 = os.clock() + math.min(1.6, life * 0.35)
			while os.clock() < t1 do
				local a1, a2 = SR:NextNumber(0, math.pi * 2), SR:NextNumber(0, math.pi * 2)
				local r = size * 0.95
				local p1 = (floor * CFrame.new(math.cos(a1) * r, size * 0.3, math.sin(a1) * r)).Position
				local p2 = (floor * CFrame.new(math.cos(a2) * r * 0.5, size * 0.15, math.sin(a2) * r * 0.5)).Position
				bolt(p1, p2, { w = 0.12, life = 0.12, forks = 0, seg = 4, jag = size * 0.15, nocore = true })
				task.wait(SR:NextNumber(0.08, 0.16))
			end
		end)
		flash(g + n * 3, col, size * 10, 5, 0.6)
	end
	task.delay(life * 0.55, function() em.Enabled = false end)
	task.delay(life - 1, function()
		if scorch.Parent then fadeOut(scorch, 1) end
		if pit.Parent then fadeOut(pit, 1) end
	end)
	for _, p in ipairs(parts) do if p ~= src then Debris:AddItem(p, life + 0.3) end end
	Debris:AddItem(src, life + 2.5)
end
-- the Tempest version of the Orrery slam: thrown rock, an impact style, and the storm crater
local function stormSmash(pos, col, size, dir, shakeAmt)
	local style = LITE and ({ 'shockwave', 'pillar' })[SR:NextInteger(1, 2)] or ({ 'shockwave', 'pillar', 'spikes' })[SR:NextInteger(1, 3)]
	dir = dir or Vector3.zero
	for _ = 1, LITE and 5 or SR:NextInteger(10, 16) do
		local sz = SR:NextNumber(0.4, 1.4) * (size / 8)
		local rock = fxPart({ Material = Enum.Material.Basalt, Color = BASALT[SR:NextInteger(1, #BASALT)], Size = Vector3.new(sz, sz * 0.8, sz * 1.1), CFrame = CFrame.new(pos) })
		local a = SR:NextNumber(0, math.pi * 2)
		local out = (Vector3.new(math.cos(a), 0, math.sin(a)) + Vector3.new(dir.X, 0, dir.Z) * 0.8) * SR:NextNumber(4, 11) * (size / 8)
		local up = SR:NextNumber(3, 9) * math.sqrt(size / 8)
		local t0, T = os.clock(), SR:NextNumber(0.8, 1.1)
		task.spawn(function()
			while rock.Parent do
				local e = (os.clock() - t0) / T
				if e >= 1 then break end
				rock.CFrame = CFrame.new(pos + out * e + Vector3.new(0, up * 4 * e * (1 - e), 0)) * CFrame.Angles(e * 9, e * 7, 0)
				RunService.RenderStepped:Wait()
			end
			-- lands and kicks up a puff
			if rock.Parent and not LITE then sparkle(rock.Position, ColorSequence.new(C(150, 150, 165), C(80, 80, 95)), 4, NumberRange.new(2, 5), 0.6) end
			if rock.Parent then fadeOut(rock, 0.4) end
		end)
	end
	sparkle(pos + Vector3.new(0, 1, 0), ColorSequence.new(WHITE, col), LITE and 20 or 50, NumberRange.new(10, 24), 0.5)
	sfx('boom', LITE and 0.7 or 0.5, SR:NextNumber(0.9, 1.15), 0.18)
	pcall(IMPACTS[style], pos, col, size)
	stormCrater(pos, col, size)
	shake(shakeAmt or SR:NextNumber(0.8, 1.3), 16)
end

-- a strike from the sky onto the ground at pos
local function strike(pos, o)
	o = o or {}
	local g = o.exact and pos or ground(pos)
	local top = g + Vector3.new(SR:NextNumber(-8, 8), o.height or 90, SR:NextNumber(-8, 8))
	bolt(top, g, { col = o.col or CYAN, w = o.w or 0.7, life = o.life or 0.3, forkCol = VIOLET })
	if not LITE or o.big then
		flash(g + Vector3.new(0, 4, 0), o.col or ICE, (o.size or 3) * 12, 6, 0.25)
		sparkle(g + Vector3.new(0, 0.5, 0), ColorSequence.new(WHITE, o.col or CYAN), 14, NumberRange.new(6, 16), 0.35)
	end
	if o.size and o.size > 0 then
		pcall(stormCrater, g, o.col or CYAN, o.size)
		if o.big then pcall(IMPACTS.shockwave, g, o.col or CYAN, o.size * 0.6) end
	end
	-- rapid strikes share one sound slot so they don't crowd out the big booms
	sfx('lightning', o.vol or 0.5, SR:NextNumber(0.85, 1.2), LITE and 0.22 or 0.1)
	return g
end
local function mobsNear(pos, radius)
	local out = {}
	local mobs = workspace:FindFirstChild('Mobs')
	if not mobs then return out end
	for _, m in ipairs(mobs:GetChildren()) do
		local r = m:IsA('Model') and (m:FindFirstChild('HumanoidRootPart') or m.PrimaryPart)
		if r and (r.Position - pos).Magnitude <= radius then out[#out + 1] = r.Position end
	end
	table.sort(out, function(a, b) return (a - pos).Magnitude < (b - pos).Magnitude end)
	return out
end

-- =====================================================================================================
-- STORM CHARGE: the thundercloud above your head
-- =====================================================================================================
local CHARGE_MAX = 10
G.MFTempestCharge = G.MFTempestCharge or 0
local cloud
local function killCloud()
	if cloud and cloud.folder then pcall(function() cloud.folder:Destroy() end) end
	cloud = nil
	local f = workspace.CurrentCamera:FindFirstChild('MFTempestCloud'); if f then f:Destroy() end
end
-- soft particle smoke (clouds are made of this, not parts)
local SMOKE_T = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.25, 0.2), NumberSequenceKeypoint.new(0.7, 0.3), NumberSequenceKeypoint.new(1, 1) })
local function smoke(parent, o)
	local e = Instance.new('ParticleEmitter')
	e.Texture = TEX_SMOKE; e.Color = ColorSequence.new(o.col or C(50, 54, 70)); e.LightInfluence = 0; e.LightEmission = o.glow or 0
	e.Size = NS(o.size or 4, (o.size or 4) * 1.3); e.Lifetime = NumberRange.new(o.life or 2, (o.life or 2) * 1.5)
	e.Speed = NumberRange.new(o.speed or 0.2, (o.speed or 0.2) * 3); e.SpreadAngle = Vector2.new(180, 180)
	e.Rotation = NumberRange.new(0, 360); e.RotSpeed = NumberRange.new(-15, 15)
	e.Transparency = o.tr or SMOKE_T; e.Rate = o.rate or 20; e.LockedToPart = o.locked ~= false
	e.Shape = Enum.ParticleEmitterShape.Box; e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	e.Parent = parent
	if o.prewarm then e:Emit(o.prewarm) end
	return e
end
-- an invisible anchored part puffing smoke; returns the part and its emitter
local function smokePuff(pos, box, o)
	local p = fxPart({ Transparency = 1, Size = box, CFrame = CFrame.new(pos) })
	local e = smoke(p, o)
	Debris:AddItem(p, 30)
	return p, e
end
local function fadeSmoke(p, e, t)
	if e then e.Enabled = false end
	Debris:AddItem(p, (t or 0) + 4)
end
local function makeCloud()
	killCloud()
	local folder = Instance.new('Folder'); folder.Name = 'MFTempestCloud'; folder.Parent = workspace.CurrentCamera
	local c = { folder = folder }
	local core = Instance.new('Part'); core.Anchored = true; core.CanCollide = false; core.CanQuery = false; core.CanTouch = false
	core.Transparency = 1; core.Size = Vector3.one; core.Parent = folder
	c.core = core
	local body = Instance.new('Part'); body.Anchored = true; body.CanCollide = false; body.CanQuery = false; body.CanTouch = false
	body.Transparency = 1; body.Size = Vector3.new(6, 1.4, 4); body.Parent = folder
	c.body = body
	c.dark = smoke(body, { col = C(60, 64, 82), size = 3.6, rate = 28, life = 2, prewarm = 30 })
	c.top = smoke(body, { col = C(120, 126, 150), size = 2.6, rate = 12, life = 1.8, tr = NS(0.6, 1), prewarm = 10 })
	c.glow = smoke(body, { col = CYAN, glow = 1, size = 3, rate = 10, life = 1.2, tr = NS(0.92, 1) })
	local halo = ringPart(); halo.Color = CYAN; halo.Transparency = 0.55; halo.Parent = folder
	c.halo, c.haloBase = halo, halo.Size
	c.light = light(core, CYAN, 18, 0)
	local rain = Instance.new('ParticleEmitter')
	rain.Texture = TEX_SPARK; rain.Color = ColorSequence.new(ICE, CYAN); rain.LightEmission = 0.6; rain.LightInfluence = 0
	rain.Size = NS(0.12, 0.05); rain.Lifetime = NumberRange.new(0.8, 1.1); rain.Rate = 0; rain.Speed = NumberRange.new(14, 18)
	rain.EmissionDirection = Enum.NormalId.Bottom; rain.SpreadAngle = Vector2.new(8, 8)
	rain.Shape = Enum.ParticleEmitterShape.Box; rain.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	rain.Parent = core
	c.rain = rain
	c.pos = nil; c.shown = 0; c.nextArc = 0
	cloud = c
end
-- the awakened form's state (set further down); the cloud grows with it
local AWK = { on = false, s = 0 }
-- the cloud's glow follows the stance colour
local STANCE_COL = { Storm = CYAN, Gale = C(205, 255, 240), Thunder = C(255, 214, 110), Conduit = VIOLET }
local fullAt
if G.MFTempestConn then G.MFTempestConn:Disconnect() end
G.MFTempestConn = RunService.RenderStepped:Connect(function(dt)
	local root = myRoot()
	local want = equipped() and root ~= nil and G.MFTempestCloudOn ~= false
	if not want then if cloud then killCloud() end return end
	if not cloud then pcall(makeCloud) if not cloud then return end end
	local t = os.clock()
	local target = root.Position + Vector3.new(0, 12.5, 0)
	cloud.pos = cloud.pos and cloud.pos:Lerp(target, 1 - math.exp(-dt * 5)) or target
	local ph = math.clamp((G.MFTempestCharge or 0) / CHARGE_MAX, 0, 1)
	cloud.shown = cloud.shown + (ph - cloud.shown) * (1 - math.exp(-dt * 5))
	local k = cloud.shown
	local full = ph >= 1
	local aw = AWK.on and (AWK.s or 0) or 0
	cloud.aw = (cloud.aw or 0) + (aw - (cloud.aw or 0)) * (1 - math.exp(-dt * 3))
	local scale = (0.55 + 0.75 * k) * (1 + 1.3 * cloud.aw)
	local col = C(130, 136, 160):Lerp(C(38, 40, 58), k):Lerp(C(18, 18, 30), cloud.aw)
	if cloud.aw > 0.5 then full = true end
	cloud.body.CFrame = CFrame.new(cloud.pos) * CFrame.Angles(0, t * 0.15, 0)
	cloud.body.Size = Vector3.new(6.5 * scale, 1.5 * scale, 4.5 * scale)
	if math.abs((cloud.lastScale or 0) - scale) > 0.03 then
		cloud.lastScale = scale
		cloud.dark.Size = NS(3.6 * scale, 4.8 * scale)
		cloud.top.Size = NS(2.6 * scale, 3.4 * scale)
		cloud.glow.Size = NS(3 * scale, 3.6 * scale)
		cloud.dark.Color = ColorSequence.new(col)
		cloud.top.Color = ColorSequence.new(col:Lerp(C(150, 156, 180), 0.5))
	end
	cloud.dark.Rate = 22 + 18 * k
	cloud.halo.CFrame = CFrame.new(cloud.pos - Vector3.new(0, 1.1 * scale, 0)) * CFrame.Angles(0, -t * (1 + 3 * k), 0)
	cloud.halo.Size = Vector3.new(cloud.haloBase.X * 3.4 * scale, cloud.haloBase.Y * 1.5, cloud.haloBase.Z * 3.4 * scale)
	cloud.halo.Transparency = (full and 0.15 or 0.7 - 0.4 * k) + math.sin(t * 9) * 0.08
	local hc = STANCE_COL[G.MFTempestStance or 'Storm'] or CYAN
	if cloud.halo.Color ~= hc then cloud.halo.Color = hc; cloud.glow.Color = ColorSequence.new(hc); cloud.light.Color = hc end
	cloud.core.CFrame = CFrame.new(cloud.pos - Vector3.new(0, 1, 0))
	cloud.core.Size = Vector3.new(6 * scale, 0.5, 4 * scale)
	cloud.rain.Rate = k * 40 + (full and 80 or 0)
	-- inner flicker and arcs from the cloud into your blade, faster as it charges
	local flick = (SR:NextNumber() < (0.02 + k * 0.12 + (full and 0.25 or 0))) and SR:NextNumber(2, 6) or 0
	cloud.light.Brightness = cloud.light.Brightness * 0.8 + flick * 0.2 + (full and 0.6 or 0)
	local gl = flick > 0 and 0.35 or (full and 0.7 or 0.92)
	if gl ~= cloud.lastGlow then cloud.lastGlow = gl; cloud.glow.Transparency = NS(gl, 1) end
	if k > 0.15 and t > cloud.nextArc then
		cloud.nextArc = t + (full and SR:NextNumber(0.15, 0.4) or (2.2 - k * 1.8) * SR:NextNumber(0.7, 1.3))
		local from = cloud.pos + Vector3.new(SR:NextNumber(-2, 2), -1, SR:NextNumber(-1.5, 1.5)) * scale
		local to = (SR:NextNumber() < 0.6) and bladePoint(SR:NextNumber(3, 10)) or (cloud.pos + Vector3.new(SR:NextNumber(-4, 4), SR:NextNumber(-1, 1), SR:NextNumber(-4, 4)) * scale)
		bolt(from, to, { w = 0.12 + 0.12 * k, life = 0.18, col = full and WHITE or CYAN, forks = 1, seg = 6 })
		if full then sfx('elecLoop', 0.25, SR:NextNumber(1.2, 1.6), 0.3) end
	end
	if full and not fullAt then
		fullAt = t
		sfxFx('lightning', 0.9, 0.7, { reverb = 3 })
		sfx('chargeUp', 0.6, 1.1)
		strike(root.Position + flatLook(root.CFrame) * 3, { size = 0, w = 0.6 })
	elseif not full then
		fullAt = nil
	end
end)
local function addCharge(from, n)
	if G.MFTempestUltimate then return end
	G.MFTempestCharge = math.min(CHARGE_MAX, (G.MFTempestCharge or 0) + (n or 1))
	if cloud and cloud.pos and from then
		bolt(from, cloud.pos - Vector3.new(0, 1, 0), { w = 0.18, life = 0.2, col = ICE, forks = 1 })
	end
end

-- =====================================================================================================
-- swing effects (the Titan moves fire these while Tempest Heart is out)
-- =====================================================================================================
local function arcSlash(root)
	local look = flatLook(root.CFrame)
	local right = look:Cross(Vector3.yAxis).Unit
	local mid = root.Position + Vector3.new(0, 1.2, 0)
	local dir = (SR:NextNumber() < 0.5) and 1 or -1
	local tilt = SR:NextNumber(-0.5, 0.5)
	local R = 6
	local prev
	for i = 0, 8 do
		local a = rad(-75 + 150 * i / 8) * dir
		local p = mid + (look * math.cos(a) + right * math.sin(a)) * R + Vector3.new(0, math.sin(a) * tilt * R * 0.5, 0)
		if prev then bolt(prev, p, { w = 0.3, life = 0.22, seg = 3, jag = 0.6, forks = (i % 3 == 0) and 1 or 0 }) end
		prev = p
	end
	local c = crescentMesh('thin')
	local bs = c.Size
	c.Color = ICE
	c.CFrame = CFrame.lookAt(mid, mid + look) * CFrame.Angles(0, 0, tilt)
	c.Size = Vector3.new(bs.X * R, bs.Y * 1.5, bs.Z * R); c.Parent = FX
	TweenService:Create(c, TweenInfo.new(0.3, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Size = Vector3.new(bs.X * R * 1.5, bs.Y * 2, bs.Z * R * 1.5), Transparency = 1 }):Play()
	Debris:AddItem(c, 0.35)
	sparkle(mid + look * R, ColorSequence.new(WHITE, CYAN), 16, NumberRange.new(5, 12), 0.25)
	sfx('swoosh', 0.55, SR:NextNumber(1, 1.2), 0.1)
	sfx('redElectric', 0.35, SR:NextNumber(1.1, 1.4), 0.15)
	return mid + look * R
end
local function stormRing(root)
	local g = ground(root.Position)
	flatRing(g + Vector3.new(0, 0.3, 0), CYAN, 1, 16, 0.5)
	flatRing(g + Vector3.new(0, 0.5, 0), VIOLET, 1, 11, 0.6, 0.2)
	for k = 1, 8 do
		local a = k / 8 * math.pi * 2 + SR:NextNumber(-0.2, 0.2)
		local d = Vector3.new(math.cos(a), 0, math.sin(a))
		bolt(g + Vector3.new(0, 1, 0), ground(g + d * 12) + Vector3.new(0, 0.3, 0), { w = 0.3, life = 0.25, jag = 1.2, forks = 1 })
	end
	sfx('elecLoop', 0.4, 1.4, 0.2)
	return g + Vector3.new(0, 1, 0)
end
local function upBolt(root)
	local look = flatLook(root.CFrame)
	local g = ground(root.Position + look * 4)
	bolt(g, g + Vector3.new(SR:NextNumber(-3, 3), 60, SR:NextNumber(-3, 3)), { w = 0.6, life = 0.35, forkCol = VIOLET })
	pcall(IMPACTS.pillar, g, CYAN, 1.8)
	sparkle(g + Vector3.new(0, 1, 0), ColorSequence.new(WHITE, CYAN), 24, NumberRange.new(6, 14), 0.3)
	sfx('lightning', 0.6, 1.1, 0.1)
	return g + Vector3.new(0, 2, 0)
end
local function skyStrike(root)
	local look = flatLook(root.CFrame)
	local g = strike(root.Position + look * 5, { size = 3.5, w = 0.9, big = true })
	shake(0.7, 10)
	sfx('boom', 0.6, 1.2, 0.2)
	return g + Vector3.new(0, 2, 0)
end

-- =====================================================================================================
-- ULTIMATES
-- =====================================================================================================
local function ultBegin(tint)
	if G.MFTempestUltimate then return nil end
	local root, hum = myRoot()
	if not (root and hum) then return nil end
	if S.ultCam then S.ultCam.claim() end
	G.MFTempestUltimate = true
	local g = ground(root.Position)
	local cc = Instance.new('ColorCorrectionEffect'); cc.Name = 'MFTempestUlt'; cc.Parent = Lighting
	if tint then TweenService:Create(cc, TweenInfo.new(0.5), tint):Play() end
	local u = { root = root, hum = hum, ground = g, hipOff = root.Position.Y - g.Y, facing = root.CFrame - root.CFrame.Position,
		look = flatLook(root.CFrame), pinned = pinnedNow(), cc = cc, conns = {}, parts = {} }
	u.right = u.look:Cross(Vector3.yAxis).Unit
	function u.hold(cf)
		if u.pinned then return end
		root.AssemblyLinearVelocity = Vector3.zero; root.AssemblyAngularVelocity = Vector3.zero
		root.CFrame = cf
	end
	function u.lift(height, t)
		if u.pinned then return end
		local from = root.Position
		local to = g + Vector3.new(0, u.hipOff + height, 0)
		local t0 = os.clock()
		while true do
			local e = math.min(1, (os.clock() - t0) / t)
			u.hold(CFrame.new(from:Lerp(to, 1 - (1 - e) ^ 3)) * u.facing)
			if e >= 1 then break end
			RunService.Heartbeat:Wait()
		end
	end
	function u.hover(seconds)
		if u.pinned then task.wait(seconds) return end
		local t1 = os.clock() + seconds
		local p = root.Position
		while os.clock() < t1 do
			u.hold(CFrame.new(p + Vector3.new(0, math.sin(os.clock() * 5) * 0.3, 0)) * u.facing)
			RunService.Heartbeat:Wait()
		end
	end
	function u.land(t)
		if u.pinned then return end
		local from = root.Position
		local to = g + Vector3.new(0, u.hipOff, 0)
		local t0 = os.clock()
		while true do
			local e = math.min(1, (os.clock() - t0) / t)
			u.hold(CFrame.new(from:Lerp(to, e * e)) * u.facing)
			if e >= 1 then break end
			RunService.Heartbeat:Wait()
		end
	end
	function u.flashScreen(b, back)
		TweenService:Create(cc, TweenInfo.new(0.04), { Brightness = b or 0.6 }):Play()
		task.delay(0.08, function() if cc.Parent then TweenService:Create(cc, TweenInfo.new(back or 0.5), { Brightness = u.baseBright or 0 }):Play() end end)
	end
	return u
end
local function ultEnd(u)
	for _, c in ipairs(u.conns) do pcall(function() c:Disconnect() end) end
	for _, p in ipairs(u.parts) do pcall(function() p:Destroy() end) end
	LITE = false; pcall(K.setLite, false)
	if not u.pinned then pcall(function() u.root.AssemblyLinearVelocity = Vector3.zero end) end
	pcall(function() TweenService:Create(u.cc, TweenInfo.new(1), { Brightness = 0, Contrast = 0, Saturation = 0, TintColor = Color3.new(1, 1, 1) }):Play() end)
	Debris:AddItem(u.cc, 1.2)
	if S.ultCam then pcall(S.ultCam.release, 0.5) end
	G.MFTempestCharge = 0
	G.MFTempestUltimate = false
	if S._tempestOnUltEnd then pcall(S._tempestOnUltEnd) end
end
local function run(u, label, fn)
	task.spawn(function()
		local ok, err = pcall(fn)
		if not ok then warn('[MeshForge] tempest ' .. label .. ': ' .. tostring(err)) end
		ultEnd(u)
	end)
	return true
end
local function lite(on) LITE = on; pcall(K.setLite, on) end
-- the cinematic camera (MeshForge_UltCam.lua): each ultimate cues its own shots
local function CAM(kind, dur, o) if S.ultCam then o = o or {}; if o.hold == nil then o.hold = true end; pcall(S.ultCam.shot, kind, dur, o) end end
local function IMPACT(f) if S.ultCam then pcall(S.ultCam.release, 0.22); pcall(S.ultCam.punch, f or 14, 0.9) end end

-- ---------- I. THUNDERDOME ----------
-- twelve lightning pillars slam down in a ring around you and keep hammering; arcs leap between them and
-- climb into a cage of lightning overhead; the dome collapses into one colossal bolt through your blade
local function ultThunderdome()
	local u = ultBegin({ TintColor = C(170, 200, 255), Brightness = -0.25, Contrast = 0.35, Saturation = -0.3 })
	if not u then return false end
	u.baseBright = -0.25
	return run(u, 'thunderdome', function()
		lite(true)
		local c = u.ground
		local N, R = 12, 24
		local posts = {}
		for i = 1, N do
			local a = i / N * math.pi * 2
			posts[i] = ground(c + Vector3.new(math.cos(a) * R, 0, math.sin(a) * R))
		end
		CAM('low', 0.9)
		sfx('roarLev', 0.5, 1.3); sfxFx('elecLoop', 0.9, 0.8, { reverb = 2, fadeAfter = 3, fadeT = 0.6 })
		move('TI3 Upheaval', 0.9)
		for i, p in ipairs(posts) do
			task.delay(i * 0.05, function() strike(p, { size = 2.5, w = 1.1, big = (i % 3 == 0) }) end)
		end
		task.wait(0.8)
		CAM('wide', 1.7, { dist = 48 })
		-- hammering, arcs between the posts
		local t0 = os.clock()
		while os.clock() - t0 < 1.6 do
			local i = SR:NextInteger(1, N)
			strike(posts[i], { size = 0, w = 0.8 })
			local j = i % N + 1
			bolt(posts[i] + Vector3.new(0, 2, 0), posts[j] + Vector3.new(0, 2, 0), { w = 0.4, life = 0.2, jag = 2 })
			task.wait(0.06)
		end
		CAM('sky', 1.3)
		-- the cage: every post arcs up to the apex
		local apex = c + Vector3.new(0, 30, 0)
		sfx('judgement', 0.8, 1.3)
		for round = 1, 4 do
			for i, p in ipairs(posts) do
				if (i + round) % 2 == 0 then bolt(p + Vector3.new(0, 1, 0), apex, { w = 0.5, life = 0.3, jag = 4, forks = 1 }) end
			end
			flatRing(apex, WHITE, 2, 14, 0.4)
			u.flashScreen(0.25, 0.25)
			task.wait(0.15)
		end
		-- a spinning storm crystal gathers at the apex
		local orb = fxPart({ Material = Enum.Material.Neon, Color = WHITE, Size = Vector3.one * 1.5, CFrame = CFrame.new(apex) })
		local shell = fxPart({ Material = Enum.Material.Neon, Color = CYAN, Transparency = 0.45, Size = Vector3.one * 2.4, CFrame = CFrame.new(apex) })
		u.parts[#u.parts + 1] = orb; u.parts[#u.parts + 1] = shell
		light(orb, CYAN, 60, 6)
		sfxFx('chargeUp', 1, 0.9, { reverb = 2 })
		local tO = os.clock()
		while os.clock() - tO < 0.5 do
			local e = (os.clock() - tO) / 0.5
			local spin = CFrame.Angles(os.clock() * 7, os.clock() * 9, rad(45))
			orb.CFrame = CFrame.new(apex) * spin; orb.Size = Vector3.one * (1.5 + 4 * e * e)
			shell.CFrame = CFrame.new(apex) * spin:Inverse(); shell.Size = Vector3.one * (2.4 + 6 * e * e)
			if SR:NextNumber() < 0.5 then bolt(apex, apex + Vector3.new(SR:NextNumber(-9, 9), SR:NextNumber(-9, 9), SR:NextNumber(-9, 9)), { w = 0.3, life = 0.12, forks = 0, seg = 4 }) end
			RunService.RenderStepped:Wait()
		end
		shell:Destroy()
		CAM('push', 0.4)
		-- collapse
		move('TI1 Overhead Cleave', 0.6)
		task.wait(0.2)
		lite(false)
		orb:Destroy()
		for _ = 1, 3 do bolt(apex, c + Vector3.new(0, 0.5, 0), { w = 3.2, life = 0.5, jag = 2.5, col = ICE, forks = 4 }) end
		IMPACT(16)
		sfx('bigBoom', 1, 0.9); sfx('nuke', 0.9, 1.2); sfx('lightning', 1, 0.6)
		u.flashScreen(0.9, 1.2)
		IMPACTS.nova(c, ICE, 9)
		stormCrater(c, CYAN, 9)
		lite(true)
		for i, p in ipairs(posts) do
			bolt(c + Vector3.new(0, 1, 0), p + Vector3.new(0, 1, 0), { w = 1, life = 0.4, jag = 2 })
			if i % 2 == 0 then pcall(IMPACTS.pillar, p, CYAN, 2.4) end
		end
		pcall(worldCracks, c, CYAN, 12, 150, 3)
		shake(2.4, 30)
		task.wait(1.6)
	end)
end

-- ---------- II. EYE OF THE STORM ----------
-- a tornado tears up out of the ground around you and lifts you into its calm eye; outside the wall,
-- lightning rakes the land non-stop; the funnel swells, tightens... and blows apart in every direction
local function ultEye()
	local u = ultBegin({ TintColor = C(180, 200, 230), Brightness = -0.2, Contrast = 0.3, Saturation = -0.4 })
	if not u then return false end
	u.baseBright = -0.2
	return run(u, 'eye of the storm', function()
		lite(true)
		local c = u.ground
		local rings = {}
		local NR = 26
		for i = 1, NR do
			local r = ringPart(); r.Color = (i % 3 == 0) and CYAN or C(100, 108, 130); r.Transparency = (i % 3 == 0) and 0.2 or 0.35; r.Parent = FX
			rings[i] = { part = r, base = r.Size, h = (i - 1) / (NR - 1), spin = SR:NextNumber(3, 6) * ((i % 2 == 0) and 1 or -1), wob = SR:NextNumber(0, 6) }
			u.parts[#u.parts + 1] = r
		end
		local debris = {}
		for i = 1, 30 do
			local d = fxPart({ Material = Enum.Material.Slate, Color = C(90, 84, 80), Size = Vector3.new(SR:NextNumber(0.6, 1.8), SR:NextNumber(0.6, 1.8), SR:NextNumber(0.6, 1.8)) })
			debris[i] = { part = d, h = SR:NextNumber(0.05, 0.95), a = SR:NextNumber(0, 6.28), sp = SR:NextNumber(2, 4) }
			u.parts[#u.parts + 1] = d
		end
		local grow, widen, H = 0, 1, 50
		local conn = RunService.RenderStepped:Connect(function(dt)
			local t = os.clock()
			for _, r in ipairs(rings) do
				local h = r.h * H * grow
				local R = (4 + r.h ^ 1.4 * 18) * widen
				local wob = Vector3.new(math.sin(t * 2 + r.wob) * r.h * 2, 0, math.cos(t * 1.7 + r.wob) * r.h * 2)
				r.part.CFrame = CFrame.new(c + Vector3.new(0, h + 0.5, 0) + wob) * CFrame.Angles(math.sin(t + r.wob) * 0.08, t * r.spin, 0)
				r.part.Size = Vector3.new(r.base.X * R, r.base.Y * 6, r.base.Z * R)
			end
			for _, d in ipairs(debris) do
				d.a += dt * d.sp
				local R = (5 + d.h ^ 1.4 * 18) * widen
				d.part.CFrame = CFrame.new(c + Vector3.new(math.cos(d.a) * R, d.h * H * grow + 1, math.sin(d.a) * R)) * CFrame.Angles(t * 2, t * 3, 0)
			end
		end)
		u.conns[#u.conns + 1] = conn
		CAM('low', 1.1)
		sfx('windRush', 1, 0.6); sfxFx('roarDragon', 0.6, 0.5, { reverb = 3 })
		local tG = os.clock()
		task.spawn(function() u.lift(16, 1.2) end)
		while os.clock() - tG < 1 do grow = (os.clock() - tG); task.wait() end
		grow = 1
		move('TI2 Wide Sweep', 0.8)
		CAM('orbit', 2.4, { dist = 30, h = 4, speed = 0.9 })
		-- lightning raking the land outside the wall
		local tS = os.clock()
		while os.clock() - tS < 2.4 do
			local a = SR:NextNumber(0, math.pi * 2)
			local r = SR:NextNumber(26, 50)
			strike(c + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r), { size = (SR:NextNumber() < 0.3) and 2.5 or 0, w = 0.8 })
			if SR:NextNumber() < 0.3 then
				local h1 = c + Vector3.new(math.cos(a) * 10, SR:NextNumber(10, 40), math.sin(a) * 10)
				bolt(h1, h1 + Vector3.new(SR:NextNumber(-8, 8), SR:NextNumber(-5, 5), SR:NextNumber(-8, 8)), { w = 0.4, life = 0.2 })
			end
			task.wait(0.07)
		end
		CAM('wide', 0.6, { dist = 50 })
		-- tighten, then burst
		sfxFx('orbEnergy', 1, 0.8, { slide = 2, slideT = 0.7 })
		local tT = os.clock()
		while os.clock() - tT < 0.6 do widen = 1 - 0.6 * ((os.clock() - tT) / 0.6); task.wait() end
		conn:Disconnect()
		lite(false)
		IMPACT(16)
		sfx('bigBoom', 1, 0.8); sfx('windRush', 1, 1.2); sfx('lightning', 1, 0.7)
		u.flashScreen(0.7, 1)
		for _, r in ipairs(rings) do
			local p = r.part
			TweenService:Create(p, TweenInfo.new(0.8, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Size = p.Size * 4, Transparency = 1 }):Play()
		end
		for _, d in ipairs(debris) do
			local p = d.part
			local out = (p.Position - c); out = Vector3.new(out.X, 0, out.Z).Unit * 50 + Vector3.new(0, SR:NextNumber(-10, 20), 0)
			TweenService:Create(p, TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { CFrame = p.CFrame + out, Transparency = 1 }):Play()
		end
		lite(true)
		for k = 1, 16 do
			local a = k / 16 * math.pi * 2
			local d = Vector3.new(math.cos(a), 0, math.sin(a))
			bolt(c + Vector3.new(0, 16, 0), ground(c + d * 40) + Vector3.new(0, 0.5, 0), { w = 0.8, life = 0.4, jag = 4 })
		end
		u.land(0.25)
		stormSmash(c, ICE, 8, Vector3.new(0, -1, 0), 2)
		IMPACTS.nova(c, CYAN, 8)
		pcall(worldCracks, c, CYAN, 10, 130, 3)
		task.wait(1.4)
	end)
end

-- ---------- III. SKYFALL ----------
-- a ceiling of black cloud rolls over the whole sky; it opens up and rains lightning everywhere; you raise
-- the blade, the biggest bolt yet comes down INTO it, and you carry it forward in a march of strikes
local function ultSkyfall()
	local u = ultBegin({ TintColor = C(150, 170, 220), Brightness = -0.35, Contrast = 0.4, Saturation = -0.4 })
	if not u then return false end
	u.baseBright = -0.35
	return run(u, 'skyfall', function()
		lite(true)
		local c = u.ground
		-- a rolling ceiling of storm smoke over the whole area
		local ceilP, ceilE = smokePuff(c + Vector3.new(0, 68, 0), Vector3.new(220, 8, 220), { col = C(34, 36, 50), size = 38, rate = 45, life = 3.5, speed = 1, locked = false, prewarm = 60 })
		local ceil2P, ceil2E = smokePuff(c + Vector3.new(0, 64, 0), Vector3.new(160, 4, 160), { col = C(70, 74, 96), size = 26, rate = 18, life = 3, speed = 1, locked = false, tr = NS(0.5, 1) })
		local ceilG, ceilGE = smokePuff(c + Vector3.new(0, 66, 0), Vector3.new(200, 4, 200), { col = CYAN, glow = 1, size = 30, rate = 6, life = 0.8, tr = NS(0.85, 1), locked = false })
		CAM('sky', 1.0)
		sfx('roarDragon', 0.7, 0.4); sfxFx('holeEnergy', 0.8, 0.5, { reverb = 4 })
		task.wait(1)
		CAM('wide', 2.0, { dist = 60 })
		-- the downpour
		local tR = os.clock()
		while os.clock() - tR < 2 do
			local a = SR:NextNumber(0, 6.28); local r = SR:NextNumber(8, 70)
			strike(c + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r), { height = 66, size = (SR:NextNumber() < 0.25) and 2.5 or 0, w = 0.7 })
			if SR:NextNumber() < 0.2 then
				local p1 = c + Vector3.new(SR:NextNumber(-80, 80), 64, SR:NextNumber(-80, 80))
				bolt(p1, p1 + Vector3.new(SR:NextNumber(-40, 40), 0, SR:NextNumber(-40, 40)), { w = 0.6, life = 0.25, jag = 5 })
			end
			if SR:NextNumber() < 0.15 then u.flashScreen(0.15, 0.2) end
			task.wait(0.05)
		end
		CAM('low', 0.9)
		-- into the blade
		move('TI3 Upheaval', 0.9)
		task.wait(0.35)
		local bp = bladePoint(10)
		sfx('judgement', 1, 1); sfx('lightning', 1, 0.5)
		for _ = 1, 3 do bolt(c + Vector3.new(0, 66, 0), bp, { w = 2.4, life = 0.6, jag = 3, col = ICE, forks = 3 }) end
		u.flashScreen(0.8, 0.6)
		local h = weaponHandle()
		local gl = h and light(h, CYAN, 30, 8)
		local aura = Instance.new('ParticleEmitter')
		aura.Texture = TEX_SPARK; aura.Color = ColorSequence.new(WHITE, CYAN); aura.LightEmission = 1
		aura.Size = NS(0.4, 0); aura.Lifetime = NumberRange.new(0.15, 0.3); aura.Rate = 200; aura.Speed = NumberRange.new(6, 14); aura.SpreadAngle = Vector2.new(180, 180)
		if h then aura.Parent = h end
		task.wait(0.5)
		if S.ultCam then pcall(S.ultCam.release, 0.45) end
		-- the march
		move('TI4 Cataclysm', 1.2)
		task.wait(0.4)
		lite(false)
		local hits = 9
		for i = 1, hits do
			local p = u.ground + u.look * (4 + i * 6) + u.right * (SR:NextNumber(-2, 2))
			local big = i == hits
			strike(p, { height = 66, size = big and 8 or 3.5, w = big and 3.5 or 1.4, big = true, vol = 0.8 })
			if big then
				stormSmash(ground(p), ICE, 10, u.look, 2.4)
				IMPACTS.nova(ground(p), CYAN, 9)
				pcall(worldCracks, ground(p), CYAN, 10, 130, 3)
				sfx('bigBoom', 1, 0.8); sfx('nuke', 0.8, 1.1)
				u.flashScreen(0.8, 1.2)
			else
				shake(0.6, 6)
			end
			lite(i < hits - 1)
			task.wait(0.07)
		end
		if aura then aura.Enabled = false; Debris:AddItem(aura, 0.5) end
		if gl then TweenService:Create(gl, TweenInfo.new(0.6), { Brightness = 0 }):Play(); Debris:AddItem(gl, 0.7) end
		fadeSmoke(ceilP, ceilE); fadeSmoke(ceil2P, ceil2E); fadeSmoke(ceilG, ceilGE)
		task.wait(1.5)
	end)
end

-- ---------- IV. CHAIN STORM ----------
-- one bolt leaves your blade and leaps from enemy to enemy (or across the land if none are near), faster
-- and faster, every hop detonating; then the sky answers and strikes every one of them at once
local function ultChain()
	local u = ultBegin({ TintColor = C(180, 210, 255), Brightness = -0.15, Contrast = 0.35, Saturation = -0.2 })
	if not u then return false end
	u.baseBright = -0.15
	return run(u, 'chain storm', function()
		lite(true)
		local me = u.root.Position
		local targets = mobsNear(me, 90)
		while #targets > 14 do table.remove(targets) end
		-- not enough enemies: the chain zig-zags out across the land instead
		local a = math.atan2(u.look.Z, u.look.X)
		while #targets < 10 do
			local k = #targets + 1
			local r = 10 + k * 5
			local aa = a + ((k % 2 == 0) and 1 or -1) * SR:NextNumber(0.3, 0.9)
			targets[#targets + 1] = ground(me + Vector3.new(math.cos(aa) * r, 0, math.sin(aa) * r)) + Vector3.new(0, 2, 0)
		end
		CAM('wide', 3, { dist = 50, ahead = 20 })
		move('TI2 Wide Sweep', 0.7)
		sfx('chargeUp', 0.8, 1.4)
		task.wait(0.3)
		local prev = bladePoint(8)
		for i, p in ipairs(targets) do
			bolt(prev, p, { w = 0.7, life = 0.35, jag = 2.5, forks = 2 })
			flash(p, ICE, 30, 6, 0.25)
			sparkle(p, ColorSequence.new(WHITE, CYAN), 20, NumberRange.new(8, 18), 0.4)
			pcall(IMPACTS.shockwave, ground(p), CYAN, 1.6)
			sfx('lightning', 0.6, 1 + i * 0.04, 0.02)
			sfx('discHit', 0.5, 1 + i * 0.05, 0.02)
			prev = p
			task.wait(math.max(0.04, 0.14 - i * 0.01))
		end
		bolt(prev, bladePoint(8), { w = 0.6, life = 0.35, jag = 3 })
		task.wait(0.35)
		IMPACT(12)
		-- the sky answers
		move('TI1 Overhead Cleave', 0.6)
		task.wait(0.25)
		lite(false)
		sfx('judgement', 1, 1.2); sfx('bigBoom', 1, 1)
		u.flashScreen(0.7, 1)
		for i, p in ipairs(targets) do
			lite(i > 3)
			strike(p, { size = 4, w = 1.8, big = true, vol = 0.7 })
			if i % 3 == 0 then pcall(IMPACTS.pillar, ground(p), ICE, 2.5) end
		end
		lite(true)
		for i = 1, #targets - 1 do bolt(targets[i], targets[i + 1], { w = 0.5, life = 0.5, jag = 1.5, col = VIOLET }) end
		shake(1.8, 22)
		task.wait(1.4)
	end)
end

-- ---------- V. SPEAR OF THE THUNDER GOD ----------
-- you draw the storm into a javelin of living lightning longer than a house, wound with bolts; you hurl it,
-- it skips across the ground three times tearing it open, and detonates far ahead in a starburst of bolts
local function ultSpear()
	local u = ultBegin({ TintColor = C(190, 210, 255), Brightness = -0.2, Contrast = 0.35 })
	if not u then return false end
	u.baseBright = -0.2
	return run(u, 'thunder spear', function()
		lite(true)
		CAM('low', 1.3)
		local L = 20
		local spear = fxPart({ Shape = Enum.PartType.Cylinder, Material = Enum.Material.Neon, Color = WHITE, Size = Vector3.new(0.2, 0.2, 0.2) })
		local sheath = fxPart({ Shape = Enum.PartType.Cylinder, Material = Enum.Material.Neon, Color = CYAN, Transparency = 0.5, Size = Vector3.new(0.2, 0.2, 0.2) })
		local head = fxPart({ Material = Enum.Material.Neon, Color = WHITE, Size = Vector3.new(0.2, 0.2, 0.2) })
		u.parts[#u.parts + 1] = spear; u.parts[#u.parts + 1] = sheath; u.parts[#u.parts + 1] = head
		local sl = light(spear, CYAN, 40, 5)
		local spearCF
		local function place(cf, k)
			spearCF = cf
			-- cylinders lie along X: rotate so the spear points along cf.LookVector
			local along = cf * CFrame.Angles(0, rad(90), 0)
			spear.CFrame = along; spear.Size = Vector3.new(L * k, 0.9 * k, 0.9 * k)
			sheath.CFrame = along; sheath.Size = Vector3.new(L * k * 1.02, 2 * k, 2 * k)
			head.CFrame = cf * CFrame.new(0, 0, -L * k / 2 - 1.5 * k) * CFrame.Angles(0, 0, rad(45)); head.Size = Vector3.new(1.6 * k, 1.6 * k, 4 * k)
		end
		move('TI3 Upheaval', 1)
		sfx('chargeUp', 1, 0.8); sfxFx('elecLoop', 0.9, 0.7, { slide = 1.6, slideT = 1.2, fadeAfter = 1.3 })
		local hold = u.root.Position + Vector3.new(0, 9, 0) + u.right * 2
		local t0 = os.clock()
		local nextB = 0
		while os.clock() - t0 < 1.3 do
			local e = (os.clock() - t0) / 1.3
			place(CFrame.lookAt(hold, hold + u.look + Vector3.new(0, 0.12, 0)), 0.2 + 0.8 * (1 - (1 - e) ^ 3))
			if os.clock() > nextB then
				nextB = os.clock() + 0.04
				local a = spearCF * CFrame.new(SR:NextNumber(-1.5, 1.5), SR:NextNumber(-1.5, 1.5), SR:NextNumber(-L / 2, L / 2))
				bolt(a.Position, (spearCF * CFrame.new(0, 0, SR:NextNumber(-L / 2, L / 2))).Position, { w = 0.25, life = 0.15, seg = 4, forks = 0 })
				if SR:NextNumber() < 0.3 then bolt(u.ground + Vector3.new(SR:NextNumber(-20, 20), 0, SR:NextNumber(-20, 20)), spearCF.Position, { w = 0.3, life = 0.2 }) end
			end
			RunService.RenderStepped:Wait()
		end
		CAM('follow', 1.2, { target = function() if spear.Parent then return spear.Position, u.look end end, dist = 18, h = 5 })
		-- the throw
		move('TI1 Overhead Cleave', 0.6)
		task.wait(0.2)
		sfx('launch', 1, 0.8); sfx('lightning', 1, 0.8); sfx('windRush', 1, 1.3)
		local start = hold
		local dist = 110
		local skips = { 0.25, 0.5, 0.75 }
		local skipped = {}
		local tT = os.clock()
		local dur = 0.9
		while true do
			local e = math.min(1, (os.clock() - tT) / dur)
			local fwd = start + u.look * (dist * e)
			local gy = ground(fwd).Y
			-- height: dives to the ground at each skip point
			local h = 8
			for _, s in ipairs(skips) do h = math.min(h, 1.5 + math.abs(e - s) * 50) end
			local pos = Vector3.new(fwd.X, gy + h, fwd.Z)
			place(CFrame.lookAt(pos, pos + u.look), 1)
			for i, s in ipairs(skips) do
				if not skipped[i] and e >= s then
					skipped[i] = true
					local g = ground(pos)
					stormSmash(g, ICE, 5, u.look, 1)
					pcall(fissures, g, CYAN, 6, 14, 2.5)
					for _ = 1, 4 do bolt(g, g + Vector3.new(SR:NextNumber(-12, 12), SR:NextNumber(2, 14), SR:NextNumber(-12, 12)), { w = 0.5, life = 0.25 }) end
					sfx('boom', 0.9, 1.1)
				end
			end
			if SR:NextNumber() < 0.5 then bolt(pos, ground(pos + Vector3.new(SR:NextNumber(-6, 6), 0, SR:NextNumber(-6, 6))), { w = 0.35, life = 0.18, forks = 0 }) end
			if e >= 1 then break end
			RunService.RenderStepped:Wait()
		end
		IMPACT(18)
		-- detonation
		local g = ground(start + u.look * dist)
		spear:Destroy(); sheath:Destroy(); head:Destroy()
		lite(false)
		sfx('nuke', 1, 1); sfx('bigBoom', 1, 0.8); sfx('judgement', 1, 1.3)
		u.flashScreen(0.85, 1.2)
		IMPACTS.nova(g, ICE, 11)
		stormCrater(g, CYAN, 10)
		lite(true)
		pcall(IMPACTS.pillar, g, WHITE, 5)
		for k = 1, 20 do
			local a = k / 20 * math.pi * 2
			local d = Vector3.new(math.cos(a), SR:NextNumber(0, 0.8), math.sin(a)).Unit
			bolt(g + Vector3.new(0, 2, 0), g + d * SR:NextNumber(25, 45), { w = 0.9, life = 0.45, jag = 4, forks = 2 })
		end
		pcall(worldCracks, g, CYAN, 12, 140, 3)
		shake(2, 26)
		task.wait(1.4)
	end)
end

-- ---------- VI. SUPERCELL ----------
-- a wall of storm cloud wheels around you on all sides and an anvil spreads overhead; lightning crawls
-- cloud to cloud around the wall faster and faster; then a lightning TREE branches across the entire sky,
-- every branch racing outward, and its trunk comes down on you as you bring the sword down with it
local function ultSupercell()
	local u = ultBegin({ TintColor = C(160, 180, 230), Brightness = -0.3, Contrast = 0.45, Saturation = -0.35 })
	if not u then return false end
	u.baseBright = -0.3
	return run(u, 'supercell', function()
		lite(true)
		local c = u.ground
		local wall = {}
		local NW = 14
		for i = 1, NW do
			local h = SR:NextNumber(8, 26)
			local pf, e = smokePuff(c + Vector3.new(0, h, 0), Vector3.new(12, 16, 12), { col = C(54, 58, 76), size = 18, rate = 4, life = 2.5, speed = 0.5, locked = false, prewarm = 4 })
			wall[i] = { part = pf, e = e, a = i / NW * math.pi * 2, h = h, r = SR:NextNumber(42, 52) }
		end
		local anvil, anvilE = smokePuff(c + Vector3.new(0, 58, 0), Vector3.new(150, 6, 150), { col = C(40, 42, 58), size = 34, rate = 16, life = 3.5, speed = 1, locked = false, prewarm = 24 })
		local spin = 0.25
		local conn = RunService.RenderStepped:Connect(function(dt)
			for _, w in ipairs(wall) do
				w.a += dt * spin
				w.part.CFrame = CFrame.new(c + Vector3.new(math.cos(w.a) * w.r, w.h, math.sin(w.a) * w.r))
			end
		end)
		u.conns[#u.conns + 1] = conn
		CAM('wide', 1.6, { dist = 62 })
		sfx('windRush', 1, 0.5); sfxFx('roarLev', 0.7, 0.5, { reverb = 4 })
		move('TI2 Wide Sweep', 0.9)
		task.wait(0.8)
		-- crawling lightning
		local tC = os.clock()
		while os.clock() - tC < 2.2 do
			local e = (os.clock() - tC) / 2.2
			spin = 0.25 + e * 2.5
			local i = SR:NextInteger(1, NW)
			local j = (i + SR:NextInteger(1, 3) - 1) % NW + 1
			bolt(wall[i].part.Position, wall[j].part.Position, { w = 0.7, life = 0.22, jag = 5 })
			if SR:NextNumber() < 0.25 then bolt(wall[i].part.Position, ground(wall[i].part.Position), { w = 0.8, life = 0.25 }) end
			if SR:NextNumber() < 0.2 then
				local p1 = c + Vector3.new(SR:NextNumber(-60, 60), 56, SR:NextNumber(-60, 60))
				bolt(p1, p1 + Vector3.new(SR:NextNumber(-30, 30), 0, SR:NextNumber(-30, 30)), { w = 0.6, life = 0.2, jag = 4, forks = 0 })
			end
			if SR:NextNumber() < 0.12 then u.flashScreen(0.18, 0.15) end
			task.wait(math.max(0.04, 0.09 - e * 0.05))
		end
		CAM('sky', 1.0)
		-- the lightning tree across the sky: it races outward one generation per beat (about 110 branches)
		move('TI4 Cataclysm', 1.2)
		sfx('judgement', 1, 0.8); sfx('lightning', 1, 0.5)
		local root0 = c + Vector3.new(0, 55, 0)
		local GEN, BEAT = 3, 0.09
		local function branch(p, dir, len, depth)
			local q = p + dir * len
			q = Vector3.new(q.X, 55 + SR:NextNumber(-3, 3) - depth * 1.5, q.Z)
			bolt(p, q, { w = 1.5 - depth * 0.3, life = 0.9 - depth * 0.1, jag = len * 0.12, forks = 0, seg = depth <= 1 and 5 or 4, nocore = depth >= 1 })
			if depth >= GEN then return end
			task.delay(BEAT, function()
				for _ = 1, (depth == 0) and 3 or 2 do
					local a = math.atan2(dir.Z, dir.X) + SR:NextNumber(-0.7, 0.7)
					branch(q, Vector3.new(math.cos(a), 0, math.sin(a)), len * SR:NextNumber(0.6, 0.8), depth + 1)
				end
			end)
		end
		for k = 1, 5 do
			local a = k / 5 * math.pi * 2 + SR:NextNumber(-0.3, 0.3)
			branch(root0, Vector3.new(math.cos(a), 0, math.sin(a)), 30, 0)
		end
		u.flashScreen(0.5, 0.4)
		task.wait(BEAT * (GEN + 1) + 0.3) -- let every generation land before the trunk
		IMPACT(18)
		-- the trunk (spread over a few frames so nothing stalls)
		lite(false)
		sfx('nuke', 1, 0.9); sfx('bigBoom', 1, 0.7); sfx('crackSkill', 1, 0.8)
		for _ = 1, 2 do bolt(root0, c + Vector3.new(0, 0.5, 0), { w = 4, life = 0.7, jag = 3, col = ICE, forks = 3 }) end
		u.flashScreen(1, 1.5)
		RunService.Heartbeat:Wait()
		stormSmash(c, ICE, 12, Vector3.new(0, -1, 0), 2.8)
		RunService.Heartbeat:Wait()
		lite(true)
		IMPACTS.nova(c, WHITE, 12)
		for i = 1, 5 do task.delay(i * 0.12, function() flatRing(c + Vector3.new(0, 0.5, 0), (i % 2 == 0) and VIOLET or CYAN, 3, 50 + i * 18, 1.2, 0.05, 3) end) end
		task.delay(0.2, function() pcall(worldCracks, c, CYAN, 10, 170, 3.5) end)
		conn:Disconnect()
		for _, w in ipairs(wall) do
			local p = w.part
			local out = Vector3.new(p.Position.X - c.X, 0, p.Position.Z - c.Z).Unit * 60
			w.e.Speed = NumberRange.new(20, 35); w.e:Emit(8)
			TweenService:Create(p, TweenInfo.new(1.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { CFrame = p.CFrame + out }):Play()
			fadeSmoke(p, w.e, 0.3)
		end
		fadeSmoke(anvil, anvilE)
		shake(2.8, 34)
		task.wait(1.6)
	end)
end

-- ---------- VII (rare). RAGNARÖK ----------
-- the sky turns blood red and everything goes silent; a ring of fire-white light opens beneath you while
-- the clouds spiral down; then a bolt as wide as a building, hundreds of studs tall, falls on you, and a
-- shockwave rolls across the entire map
local function ultRagnarok()
	local u = ultBegin({ TintColor = C(255, 150, 150), Brightness = -0.35, Contrast = 0.5, Saturation = -0.6 })
	if not u then return false end
	u.baseBright = -0.35
	return run(u, 'ragnarok', function()
		lite(true)
		local c = u.ground
		sfxFx('holeEnergy', 1, 0.35, { reverb = 6 }); sfxFx('roarDragon', 0.8, 0.35, { reverb = 6 })
		CAM('orbit', 3.3, { dist = 24, h = 2, speed = 0.35 })
		-- the warning circle
		local rings = {}
		for i = 1, 3 do
			local r = ringPart(); r.Color = (i == 2) and C(255, 90, 70) or WHITE; r.Transparency = 0.2; r.Parent = FX
			local bs = r.Size
			r.CFrame = CFrame.new(c + Vector3.new(0, 0.3 + i * 0.05, 0)); r.Size = Vector3.new(bs.X * (6 + i * 5), bs.Y * 4, bs.Z * (6 + i * 5))
			rings[i] = r; u.parts[#u.parts + 1] = r
		end
		local spiral = {}
		for i = 1, 10 do
			local pf, e = smokePuff(c + Vector3.new(70, 90, 0), Vector3.new(10, 10, 10), { col = C(70, 28, 32), size = 18, rate = 5, life = 2.2, speed = 0.4, locked = false, prewarm = 4 })
			spiral[i] = { part = pf, e = e, a = i / 10 * math.pi * 2, r = 70, h = 90 }
		end
		local conn = RunService.RenderStepped:Connect(function(dt)
			for _, s in ipairs(spiral) do
				s.a += dt * 1.6; s.r = math.max(8, s.r - dt * 18); s.h = math.max(60, s.h - dt * 8)
				s.part.CFrame = CFrame.new(c + Vector3.new(math.cos(s.a) * s.r, s.h, math.sin(s.a) * s.r))
			end
			for i, r in ipairs(rings) do r.CFrame = CFrame.new(c + Vector3.new(0, 0.3 + i * 0.05, 0)) * CFrame.Angles(0, os.clock() * (i % 2 == 0 and -1 or 1), 0) end
		end)
		u.conns[#u.conns + 1] = conn
		move('TI3 Upheaval', 1.2)
		task.spawn(function() u.lift(6, 1.5) end)
		local t0 = os.clock()
		while os.clock() - t0 < 2.6 do
			if SR:NextNumber() < 0.2 then bolt(c + Vector3.new(SR:NextNumber(-60, 60), 80, SR:NextNumber(-60, 60)), c + Vector3.new(SR:NextNumber(-10, 10), 75, SR:NextNumber(-10, 10)), { w = 0.8, life = 0.2, col = C(255, 120, 100) }) end
			task.wait(0.05)
		end
		CAM('push', 0.75)
		-- silence
		TweenService:Create(u.cc, TweenInfo.new(0.3), { Brightness = -0.8, Saturation = -1 }):Play()
		task.wait(0.7)
		IMPACT(24)
		-- the bolt
		conn:Disconnect()
		u.land(0.12)
		lite(false)
		u.baseBright = 0
		sfx('nuke', 1, 0.8); sfx('bigBoom', 1, 0.6); sfx('judgement', 1, 0.6); sfx('lightning', 1, 0.4)
		TweenService:Create(u.cc, TweenInfo.new(0.05), { Brightness = 1, Saturation = 0, TintColor = C(255, 240, 230) }):Play()
		task.delay(0.15, function() TweenService:Create(u.cc, TweenInfo.new(2.2), { Brightness = 0, TintColor = Color3.new(1, 1, 1), Contrast = 0 }):Play() end)
		local column = fxPart({ Shape = Enum.PartType.Cylinder, Material = Enum.Material.Neon, Color = WHITE, Size = Vector3.new(400, 14, 14),
			CFrame = CFrame.new(c + Vector3.new(0, 200, 0)) * CFrame.Angles(0, 0, rad(90)) })
		local column2 = fxPart({ Shape = Enum.PartType.Cylinder, Material = Enum.Material.Neon, Color = C(255, 110, 90), Transparency = 0.5, Size = Vector3.new(400, 26, 26),
			CFrame = column.CFrame })
		TweenService:Create(column, TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Size = Vector3.new(400, 0.5, 0.5), Transparency = 1 }):Play()
		TweenService:Create(column2, TweenInfo.new(0.7, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Size = Vector3.new(400, 1, 1), Transparency = 1 }):Play()
		Debris:AddItem(column, 1); Debris:AddItem(column2, 0.8)
		-- the impact is spread over several frames: bolts, then the slam, then the nova, then the crater
		RunService.Heartbeat:Wait()
		for _ = 1, 2 do bolt(c + Vector3.new(0, 300, 0), c, { w = 5, life = 0.9, jag = 12, col = C(255, 140, 120), forks = 2 }) end
		RunService.Heartbeat:Wait()
		stormSmash(c, WHITE, 14, Vector3.new(0, -1, 0), 3.2)
		RunService.Heartbeat:Wait()
		lite(true)
		IMPACTS.nova(c, C(255, 130, 110), 14)
		RunService.Heartbeat:Wait()
		for i = 1, 4 do task.delay((i - 1) * 0.15, function() flatRing(c + Vector3.new(0, 0.6, 0), (i % 2 == 0) and C(255, 120, 100) or WHITE, 4, 160 + i * 40, 2 + i * 0.2, 0.05, 4) end) end
		task.delay(0.25, function() pcall(worldCracks, c, C(255, 110, 80), 10, 220, 4) end)
		for k = 1, 12 do
			task.delay(0.3 + k * 0.11 + SR:NextNumber(0, 0.06), function()
				local a = SR:NextNumber(0, 6.28); local r = SR:NextNumber(20, 120)
				strike(c + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r), { size = (k % 3 == 0) and 3 or 0, w = 1, col = C(255, 150, 130) })
			end)
		end
		for _, r in ipairs(rings) do fadeOut(r, 0.5) end
		for _, s in ipairs(spiral) do s.e.Speed = NumberRange.new(15, 30); s.e:Emit(6); fadeSmoke(s.part, s.e) end
		shake(3.2, 45)
		task.wait(2.2)
	end)
end

-- =====================================================================================================
-- picking an ultimate
-- =====================================================================================================
local ULTS = {
	{ name = 'Thunderdome', fn = ultThunderdome },
	{ name = 'Eye of the Storm', fn = ultEye },
	{ name = 'Skyfall', fn = ultSkyfall },
	{ name = 'Chain Storm', fn = ultChain },
	{ name = 'Thunder Spear', fn = ultSpear },
	{ name = 'Supercell', fn = ultSupercell },
	{ name = 'Ragnarök', fn = ultRagnarok, rare = true },
}
local lastPick
local function ultimate(force)
	if G.MFTempestUltimate then return false end
	local pick
	if force then pick = ULTS[force]
	elseif SR:NextNumber() < (tonumber(G.MFTempestRagnarokChance) or 0.05) then pick = ULTS[7]
	else repeat pick = ULTS[SR:NextInteger(1, 6)] until pick ~= lastPick end
	if not pick then return false end
	lastPick = pick
	local ok, res = pcall(pick.fn)
	if not ok then warn('[MeshForge] tempest ultimate ' .. pick.name .. ': ' .. tostring(res)) return false end
	if res then G.MFTempestLastUltimate = pick.name end
	return res
end
S.tempestUltimates = ULTS
S.tempestUltimate = function(force)
	if not equipped() then pcall(M.equip, NAME) end
	local t = os.clock()
	while not equipped() and os.clock() - t < 6 do task.wait(0.1) end
	return ultimate(force)
end

-- =====================================================================================================
-- AWAKENED FORM: land 3 ultimates and the blade wakes up for 30 seconds. White-hot steel, a huge cloud,
-- an aura of crawling arcs, and every swing calls lightning down on what it hits.
-- =====================================================================================================
local AWAKEN_ULTS, AWAKEN_TIME = 3, 30
G.MFTempestAwakenCount = G.MFTempestAwakenCount or 0
local function weaponModel()
	local ci = workspace:FindFirstChild('CharacterItems')
	local f = ci and ci:FindFirstChild(tostring(lp.UserId))
	return f and f:FindFirstChild('RightWeapon')
end
local function awakenGuiParent() return (gethui and gethui()) or game:GetService('CoreGui') end
local function awakenCleanup()
	if G.MFTempestAwakenConn then pcall(function() G.MFTempestAwakenConn:Disconnect() end); G.MFTempestAwakenConn = nil end
	pcall(function() local f = workspace.CurrentCamera:FindFirstChild('MFTempestAwaken'); if f then f:Destroy() end end)
	pcall(function() local g = awakenGuiParent():FindFirstChild('MFTempestAwakenGui'); if g then g:Destroy() end end)
	pcall(function() local cc = Lighting:FindFirstChild('MFTempestAwakenCC'); if cc then cc:Destroy() end end)
	AWK.on = false
	G.MFTempestAwakened = false
	G.MFTempestAwakenUntil = nil
end
awakenCleanup()

local function makeBar()
	local gui = Instance.new('ScreenGui'); gui.Name = 'MFTempestAwakenGui'; gui.ResetOnSpawn = false; gui.IgnoreGuiInset = true
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling; gui.DisplayOrder = 50
	local holder = Instance.new('Frame'); holder.AnchorPoint = Vector2.new(0.5, 0); holder.Position = UDim2.new(0.5, 0, 0, 74)
	holder.Size = UDim2.new(0, 300, 0, 34); holder.BackgroundTransparency = 1; holder.Parent = gui
	local title = Instance.new('TextLabel'); title.BackgroundTransparency = 1; title.Size = UDim2.new(1, 0, 0, 18)
	title.Font = Enum.Font.GothamBlack; title.TextSize = 15; title.TextColor3 = WHITE; title.Text = '⚡ TEMPEST AWAKENED ⚡'
	title.TextStrokeColor3 = CYAN; title.TextStrokeTransparency = 0.2; title.Parent = holder
	local back = Instance.new('Frame'); back.Position = UDim2.new(0, 0, 0, 22); back.Size = UDim2.new(1, 0, 0, 7)
	back.BackgroundColor3 = C(20, 24, 40); back.BackgroundTransparency = 0.25; back.BorderSizePixel = 0; back.Parent = holder
	Instance.new('UICorner', back).CornerRadius = UDim.new(1, 0)
	local st = Instance.new('UIStroke'); st.Color = CYAN; st.Transparency = 0.3; st.Thickness = 1; st.Parent = back
	local fill = Instance.new('Frame'); fill.Size = UDim2.new(1, 0, 1, 0); fill.BackgroundColor3 = WHITE; fill.BorderSizePixel = 0; fill.Parent = back
	Instance.new('UICorner', fill).CornerRadius = UDim.new(1, 0)
	local gr = Instance.new('UIGradient'); gr.Color = ColorSequence.new(CYAN, WHITE); gr.Parent = fill
	gui.Parent = awakenGuiParent()
	return gui, fill, title
end

-- the cool-down: a last ring of lightning thrown out around you
local function discharge(pos)
	local g = ground(pos)
	sfxFx('lightning', 1, 0.6, { reverb = 3 }); sfx('bigBoom', 0.7, 1.3)
	flash(g + Vector3.new(0, 5, 0), WHITE, 60, 10, 0.5)
	flatRing(g + Vector3.new(0, 0.3, 0), WHITE, 2, 40, 0.9, 0)
	flatRing(g + Vector3.new(0, 0.3, 0), CYAN, 1, 28, 1.1, 0.2, 3)
	for i = 1, 10 do
		local a = i / 10 * math.pi * 2 + SR:NextNumber(-0.2, 0.2)
		local to = ground(g + Vector3.new(math.cos(a), 0, math.sin(a)) * SR:NextNumber(14, 22))
		bolt(g + Vector3.new(0, 2, 0), to, { w = 0.45, life = 0.4, col = (i % 2 == 0) and VIOLET or CYAN, forks = 2 })
	end
	pcall(stormCrater, g, CYAN, 4)
	shake(0.9, 14)
end

local awakenStop
local function awakenStart(dur)
	dur = dur or AWAKEN_TIME
	if AWK.on then G.MFTempestAwakenUntil = math.max(G.MFTempestAwakenUntil or 0, os.clock()) + dur return true end
	local root, hum = myRoot()
	if not (root and hum) or not equipped() then return false end
	awakenCleanup()
	AWK.on = true; AWK.ending = false
	G.MFTempestAwakened = true
	G.MFTempestAwakenCount = 0
	G.MFTempestAwakenUntil = os.clock() + dur + 1.4
	G.MFTempestCharge = CHARGE_MAX

	-- the awakening: the camera drops low, the sky answers, and a pillar of lightning hits you
	if S.ultCam then pcall(S.ultCam.shot, 'low', 1.4, { releaseT = 0.7 }) end
	sfxFx('roarDragon', 0.6, 0.55, { reverb = 4 }); sfx('chargeUp', 0.8, 0.8)
	task.spawn(function()
		for i = 1, 6 do
			local r = myRoot(); if not r then break end
			strike(r.Position + Vector3.new(SR:NextNumber(-14, 14), 0, SR:NextNumber(-14, 14)), { size = 0, w = 0.45, vol = 0.35 })
			task.wait(0.12)
		end
		task.wait(0.35)
		local r = myRoot(); if not r or not AWK.on then return end
		local g = ground(r.Position)
		for _ = 1, 3 do bolt(g + Vector3.new(SR:NextNumber(-1, 1), 120, SR:NextNumber(-1, 1)), r.Position + Vector3.new(0, 2, 0), { w = 1.6, life = 0.5, col = WHITE, forkCol = CYAN, forks = 4 }) end
		sfx('nuke', 0.7, 1.4); sfx('bigBoom', 1, 1.1)
		if S.ultCam then pcall(S.ultCam.punch, 16, 0.9) end
		flash(r.Position, WHITE, 80, 14, 0.6)
		flatRing(g + Vector3.new(0, 0.3, 0), WHITE, 2, 46, 1, 0)
		pcall(IMPACTS.shockwave, g, CYAN, 4)
		pcall(stormCrater, g, CYAN, 6)
		shake(1.4, 20)
	end)

	local cam = workspace.CurrentCamera
	local folder = Instance.new('Folder'); folder.Name = 'MFTempestAwaken'; folder.Parent = cam
	-- white-hot blade: a highlight over the whole weapon
	local wHL = Instance.new('Highlight'); wHL.Name = 'Blade'; wHL.FillColor = WHITE; wHL.OutlineColor = CYAN
	wHL.FillTransparency = 1; wHL.OutlineTransparency = 1; wHL.DepthMode = Enum.HighlightDepthMode.Occluded; wHL.Parent = folder
	-- a faint charged aura on you
	local cHL = Instance.new('Highlight'); cHL.Name = 'Aura'; cHL.FillColor = CYAN; cHL.OutlineColor = ICE
	cHL.FillTransparency = 1; cHL.OutlineTransparency = 1; cHL.DepthMode = Enum.HighlightDepthMode.Occluded; cHL.Parent = folder
	-- sparks and light pouring off the blade
	local bladeFx = fxPart({ Transparency = 1, Size = Vector3.new(0.6, 8, 0.6) }); bladeFx.Parent = folder
	local bl = light(bladeFx, ICE, 16, 0)
	local bs = Instance.new('ParticleEmitter'); bs.Texture = TEX_SPARK; bs.Color = ColorSequence.new(WHITE, CYAN); bs.LightEmission = 1; bs.LightInfluence = 0
	bs.Size = NS(0.22, 0); bs.Lifetime = NumberRange.new(0.3, 0.6); bs.Rate = 70; bs.Speed = NumberRange.new(2, 6); bs.SpreadAngle = Vector2.new(180, 180)
	bs.Acceleration = Vector3.new(0, -12, 0); bs.Shape = Enum.ParticleEmitterShape.Box; bs.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume; bs.Parent = bladeFx
	-- rising motes around you and a spinning sigil on the ground under your feet
	local auraP = fxPart({ Transparency = 1, Size = Vector3.new(4, 6, 4) }); auraP.Parent = folder
	local motes = Instance.new('ParticleEmitter'); motes.Texture = TEX_SPARK; motes.Color = ColorSequence.new(ICE, VIOLET); motes.LightEmission = 1; motes.LightInfluence = 0
	motes.Size = NS(0.18, 0); motes.Lifetime = NumberRange.new(0.8, 1.4); motes.Rate = 30; motes.Speed = NumberRange.new(1, 3)
	motes.EmissionDirection = Enum.NormalId.Top; motes.SpreadAngle = Vector2.new(15, 15); motes.Shape = Enum.ParticleEmitterShape.Box
	motes.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume; motes.Parent = auraP
	local al = light(auraP, CYAN, 14, 0)
	local sig1 = ringPart(); sig1.Color = CYAN; sig1.Transparency = 1; sig1.Parent = folder
	local sig2 = ringPart(); sig2.Color = WHITE; sig2.Transparency = 1; sig2.Parent = folder
	local sigBase = sig1.Size
	local cc = Instance.new('ColorCorrectionEffect'); cc.Name = 'MFTempestAwakenCC'; cc.Parent = Lighting
	TweenService:Create(cc, TweenInfo.new(1.2), { Contrast = 0.12, Saturation = 0.1, TintColor = C(225, 240, 255) }):Play()
	local gui, fill, title = makeBar()

	local nextArc, nextStep, nextSky = 0, 0, os.clock() + 2
	local fadeIn = os.clock()
	local fadeOutAt
	G.MFTempestAwakenConn = RunService.RenderStepped:Connect(function(dt)
		local t = os.clock()
		local r, h = myRoot()
		if not r or not equipped() then awakenStop(true) return end
		if not AWK.ending and t >= (G.MFTempestAwakenUntil or 0) then awakenStop(false) return end
		-- 0..1 strength (fades in, and out while ending)
		local s = math.clamp((t - fadeIn) / 1.2, 0, 1)
		if fadeOutAt then s = s * math.clamp(1 - (t - fadeOutAt) / 1.4, 0, 1) end
		AWK.s = s
		local model = weaponModel()
		if wHL.Adornee ~= model then wHL.Adornee = model end
		if cHL.Adornee ~= lp.Character then cHL.Adornee = lp.Character end
		local pulse = 0.5 + 0.5 * math.sin(t * 7)
		wHL.FillTransparency = 1 - s * (0.55 + 0.15 * pulse)
		wHL.OutlineTransparency = 1 - s * 0.9
		cHL.FillTransparency = 1 - s * (0.12 + 0.08 * pulse)
		cHL.OutlineTransparency = 1 - s * (0.45 + 0.2 * pulse)
		local hd = weaponHandle()
		if hd then bladeFx.CFrame = hd.CFrame * CFrame.new(0, 6, 0) end
		bs.Rate = 70 * s
		bl.Brightness = s * (2.5 + 2 * pulse)
		auraP.CFrame = r.CFrame
		motes.Rate = 30 * s
		al.Brightness = s * (1 + pulse)
		local g = ground(r.Position)
		local sc = 7 + 0.6 * math.sin(t * 3)
		sig1.CFrame = CFrame.new(g + Vector3.new(0, 0.15, 0)) * CFrame.Angles(0, t * 2.2, 0)
		sig1.Size = Vector3.new(sigBase.X * sc, sigBase.Y * 1.2, sigBase.Z * sc)
		sig1.Transparency = 1 - s * 0.6
		sig2.CFrame = CFrame.new(g + Vector3.new(0, 0.2, 0)) * CFrame.Angles(0, -t * 3.4, 0)
		sig2.Size = Vector3.new(sigBase.X * sc * 0.62, sigBase.Y, sigBase.Z * sc * 0.62)
		sig2.Transparency = 1 - s * (0.4 + 0.3 * pulse)
		-- the bar drains
		local left = math.max(0, (G.MFTempestAwakenUntil or t) - t)
		fill.Size = UDim2.new(math.clamp(left / dur, 0, 1), 0, 1, 0)
		title.TextTransparency = 1 - s; title.TextStrokeTransparency = 1 - s * 0.8
		if AWK.ending then return end
		-- the cloud stays full the whole time
		G.MFTempestCharge = math.max(G.MFTempestCharge or 0, G.MFTempestUltimate and 0 or CHARGE_MAX * 0.6)
		-- arcs crawling over your body
		if t > nextArc then
			nextArc = t + SR:NextNumber(0.08, 0.2)
			local c = r.Position
			local a = c + Vector3.new(SR:NextNumber(-1.6, 1.6), SR:NextNumber(-2.5, 2.5), SR:NextNumber(-1.6, 1.6))
			local b = c + Vector3.new(SR:NextNumber(-1.6, 1.6), SR:NextNumber(-2.5, 2.5), SR:NextNumber(-1.6, 1.6))
			bolt(a, b, { w = 0.1, life = 0.12, col = (SR:NextNumber() < 0.3) and VIOLET or ICE, forks = 0, seg = 4, nocore = true })
			if SR:NextNumber() < 0.25 then bolt(bladePoint(SR:NextNumber(2, 10)), c + Vector3.new(0, SR:NextNumber(-1, 2), 0), { w = 0.12, life = 0.14, col = WHITE, forks = 0, seg = 4, nocore = true }) end
		end
		-- sparking footsteps while you move
		if h and h.MoveDirection.Magnitude > 0.1 and h.FloorMaterial ~= Enum.Material.Air and t > nextStep then
			nextStep = t + 0.22
			flatRing(g + Vector3.new(0, 0.2, 0), CYAN, 0.6, 4.5, 0.45, 0.1)
			sparkle(g + Vector3.new(0, 0.3, 0), ColorSequence.new(WHITE, CYAN), 6, NumberRange.new(4, 9), 0.25)
		end
		-- now and then the storm strikes the ground around you on its own
		if t > nextSky then
			nextSky = t + SR:NextNumber(1.2, 2.6)
			strike(r.Position + Vector3.new(SR:NextNumber(-18, 18), 0, SR:NextNumber(-18, 18)), { size = 0, w = 0.5, vol = 0.3 })
		end
	end)

	awakenStop = function(instant)
		if not AWK.on or AWK.ending then if instant then awakenCleanup() end return end
		if instant then awakenCleanup() return end
		AWK.ending = true
		fadeOutAt = os.clock()
		local r = myRoot()
		if r then pcall(discharge, r.Position) end
		pcall(function() TweenService:Create(cc, TweenInfo.new(1.4), { Contrast = 0, Saturation = 0, TintColor = Color3.new(1, 1, 1) }):Play() end)
		G.MFTempestCharge = 0
		task.delay(1.5, function() if AWK.ending then awakenCleanup() end end)
	end
	return true
end
awakenStop = function(instant) if instant then awakenCleanup() end end
-- every finished ultimate counts toward awakening (not ones fired while already awakened)
S._tempestOnUltEnd = function()
	if AWK.on or G.MFTempestAwakenAuto == false then return end
	G.MFTempestAwakenCount = (G.MFTempestAwakenCount or 0) + 1
	if G.MFTempestAwakenCount >= AWAKEN_ULTS then task.delay(0.8, function() if not G.MFTempestUltimate then pcall(awakenStart) end end) end
end
S.tempestAwaken = function(dur)
	if not equipped() then pcall(M.equip, NAME) end
	local t = os.clock()
	while not equipped() and os.clock() - t < 6 do task.wait(0.1) end
	return awakenStart(dur)
end
S.tempestAwakenStop = function() if awakenStop then awakenStop(false) end end
S.tempestAwakenInfo = function() return AWK.on, G.MFTempestAwakenCount or 0, AWAKEN_ULTS, AWK.on and math.max(0, (G.MFTempestAwakenUntil or 0) - os.clock()) or 0 end

-- =====================================================================================================
-- STANCES: each one swaps the M1 combo and changes what the lightning does on every hit
--   Storm   (Titan combo)        the original: balanced storm slashes
--   Gale    (Phantom combo)      fast flips, wind blades that fly forward, little twisters
--   Thunder (Vanguard combo)     heavy grounded cleaves, golden lightning lands on every hit, charges faster
--   Conduit (Twin Tempest combo) spinning cuts, every hit chains violet lightning through everything nearby
-- =====================================================================================================
local GOLD, MINT = C(255, 214, 110), C(205, 255, 240)
local STANCES = {
	{ name = 'Storm', set = 'Titan', col = CYAN, desc = 'Balanced storm slashes' },
	{ name = 'Gale', set = 'Phantom', col = MINT, desc = 'Fast flips and flying wind blades' },
	{ name = 'Thunder', set = 'Vanguard', col = GOLD, desc = 'Heavy cuts, lightning on every hit' },
	{ name = 'Conduit', set = 'Twin Tempest', col = VIOLET, desc = 'Hits chain lightning through enemies' },
}
local STANCE_BY = {}
for i, st in ipairs(STANCES) do STANCE_BY[st.name] = st; st.index = i end
local function stanceNow() return STANCE_BY[G.MFTempestStance or 'Storm'] or STANCES[1] end

-- ---- Gale ----
local function galeBlade(root, yaw, len)
	local look = flatLook(root.CFrame)
	if yaw and yaw ~= 0 then look = (CFrame.Angles(0, yaw, 0) * look) end
	local start = root.Position + Vector3.new(0, 1.2, 0) + look * 2
	local finish = start + look * (len or 26)
	local c = crescentMesh('thin')
	local bs = c.Size
	local tilt = SR:NextNumber(-0.35, 0.35)
	c.Color = MINT; c.Transparency = 0.15
	c.Size = Vector3.new(bs.X * 4, bs.Y * 1.4, bs.Z * 4)
	c.CFrame = CFrame.lookAt(start, start + look) * CFrame.Angles(0, 0, tilt); c.Parent = FX
	TweenService:Create(c, TweenInfo.new(0.42, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ CFrame = CFrame.lookAt(finish, finish + look) * CFrame.Angles(0, 0, tilt), Size = Vector3.new(bs.X * 6.5, bs.Y * 1.2, bs.Z * 6.5), Transparency = 1 }):Play()
	Debris:AddItem(c, 0.45)
	local w = smokePuff(start, Vector3.new(1, 1, 1), { col = C(220, 240, 245), size = 1.6, rate = 0, life = 0.5, tr = NS(0.6, 1), speed = 1, locked = false })
	TweenService:Create(w, TweenInfo.new(0.4), { CFrame = CFrame.new(finish) }):Play()
	task.spawn(function() for _ = 1, 6 do local e = w:FindFirstChildOfClass('ParticleEmitter'); if e then e:Emit(2) end task.wait(0.06) end end)
	bolt(start, finish, { w = 0.14, life = 0.18, col = MINT, forks = 0, seg = 5, jag = 0.5, nocore = true })
	sfx('swoosh', 0.5, SR:NextNumber(1.3, 1.6), 0.08)
	return finish
end
local function galeTwister(pos)
	local g = ground(pos)
	for i = 1, 5 do
		local r = ringPart(); r.Color = (i % 2 == 0) and MINT or WHITE; r.Transparency = 0.35
		local bs = r.Size
		local s0 = 1.2 + i * 0.7
		r.Size = Vector3.new(bs.X * s0, bs.Y * 1.2, bs.Z * s0)
		r.CFrame = CFrame.new(g + Vector3.new(0, i * 1.1, 0)); r.Parent = FX
		local spin = (i % 2 == 0) and 1 or -1
		task.spawn(function()
			local t0 = os.clock()
			while r.Parent and os.clock() - t0 < 0.7 do
				local e = (os.clock() - t0) / 0.7
				r.CFrame = CFrame.new(g + Vector3.new(0, i * 1.1 + e * 4, 0)) * CFrame.Angles(0, spin * e * 14, 0)
				r.Transparency = 0.35 + 0.65 * e
				RunService.Heartbeat:Wait()
			end
			r:Destroy()
		end)
	end
	smokePuff(g + Vector3.new(0, 3, 0), Vector3.new(3, 5, 3), { col = C(210, 228, 236), size = 2.4, rate = 0, life = 0.7, tr = NS(0.55, 1), speed = 3, prewarm = 14 })
	sfx('windRush', 0.45, 1.5, 0.25)
	return g + Vector3.new(0, 2, 0)
end

-- ---- Conduit ----
local function chainFrom(where, maxN)
	local targets = mobsNear(where, 38)
	local pts = {}
	for i = 1, math.min(#targets, maxN or 5) do pts[#pts + 1] = targets[i] + Vector3.new(0, 1.5, 0) end
	-- nothing around: arc into the ground instead so you still see it
	while #pts < 3 do
		local a = SR:NextNumber(0, math.pi * 2)
		pts[#pts + 1] = ground(where + Vector3.new(math.cos(a), 0, math.sin(a)) * SR:NextNumber(6, 14)) + Vector3.new(0, 0.3, 0)
	end
	task.spawn(function()
		local prev = where
		for i, p in ipairs(pts) do
			bolt(prev, p, { w = 0.32, life = 0.26, col = VIOLET, forkCol = ICE, forks = 1, seg = 6 })
			sparkle(p, ColorSequence.new(WHITE, VIOLET), 10, NumberRange.new(5, 10), 0.25)
			if i <= #targets then flash(p, VIOLET, 14, 4, 0.2) end
			prev = p
			task.wait(0.045)
		end
	end)
	sfx('redElectric', 0.45, SR:NextNumber(0.9, 1.1), 0.12)
	return math.min(#targets, maxN or 5)
end

-- the hit handler for the stances other than Storm. Returns where the hit landed and how much charge it's worth.
local function stanceHit(st, root, kind)
	local look = flatLook(root.CFrame)
	if st.name == 'Gale' then
		if kind == 'slash' then arcSlash(root); return galeBlade(root, 0), 1
		elseif kind == 'spinring' then stormRing(root); return galeTwister(root.Position), 1
		elseif kind == 'burst' then upBolt(root); return galeTwister(root.Position + look * 6), 1
		elseif kind == 'shock' then
			for _, y in ipairs({ -0.35, 0, 0.35 }) do galeBlade(root, y, 30) end
			return galeTwister(root.Position + look * 10), 2
		elseif kind == 'thrust' then
			local a = root.Position + Vector3.new(0, 1, 0)
			bolt(a, a + look * 30, { w = 0.4, life = 0.25, col = MINT, jag = 1 })
			return galeBlade(root, 0, 34), 1
		end
	elseif st.name == 'Thunder' then
		local where, n
		if kind == 'slash' then where, n = arcSlash(root), 1
		elseif kind == 'spinring' then
			where, n = stormRing(root), 1
			for k = 1, 3 do local a = k / 3 * math.pi * 2 + SR:NextNumber(0, 1); strike(root.Position + Vector3.new(math.cos(a), 0, math.sin(a)) * 9, { size = 0, col = GOLD, w = 0.6, vol = 0.3 }) end
		elseif kind == 'burst' then where, n = upBolt(root), 1
		elseif kind == 'shock' then
			where, n = skyStrike(root), 2
			pcall(stormSmash, root.Position + look * 5, GOLD, 5, look, 1.2)
		elseif kind == 'thrust' then
			local a = root.Position + Vector3.new(0, 1, 0)
			bolt(a, a + look * 18, { w = 0.7, life = 0.3, jag = 1.5, col = GOLD }); where, n = a + look * 18, 1
		end
		if where then
			local pos = where
			task.spawn(function() strike(pos, { size = 3, w = 0.85, col = GOLD, vol = 0.45 }) end)
			shake(0.35, 6)
		end
		return where, (n or 1) * 1.5
	elseif st.name == 'Conduit' then
		local where, n
		if kind == 'slash' then where, n = arcSlash(root), 1
		elseif kind == 'spinring' then where, n = stormRing(root), 1
		elseif kind == 'burst' then where, n = upBolt(root), 1
		elseif kind == 'shock' then where, n = skyStrike(root), 2
		elseif kind == 'thrust' then
			local a = root.Position + Vector3.new(0, 1, 0)
			bolt(a, a + look * 18, { w = 0.6, life = 0.3, jag = 1.5, col = VIOLET }); where, n = a + look * 18, 1
		end
		if where then n = n + chainFrom(where, kind == 'shock' and 8 or 5) * 0.5 end
		return where, n
	end
	return nil
end

-- switching: the combo changes and the storm answers in the stance's colour
local function stanceToast(st)
	local gp = (gethui and gethui()) or game:GetService('CoreGui')
	local old = gp:FindFirstChild('MFTempestStanceToast'); if old then old:Destroy() end
	local gui = Instance.new('ScreenGui'); gui.Name = 'MFTempestStanceToast'; gui.ResetOnSpawn = false; gui.IgnoreGuiInset = true; gui.DisplayOrder = 49
	local l = Instance.new('TextLabel'); l.BackgroundTransparency = 1; l.AnchorPoint = Vector2.new(0.5, 0.5); l.Position = UDim2.new(0.5, 0, 0.3, 0)
	l.Size = UDim2.new(0, 400, 0, 40); l.Font = Enum.Font.GothamBlack; l.TextSize = 26; l.TextColor3 = WHITE
	l.Text = string.upper(st.name) .. ' STANCE'; l.TextStrokeColor3 = st.col; l.TextStrokeTransparency = 0.1; l.Parent = gui
	local sub = Instance.new('TextLabel'); sub.BackgroundTransparency = 1; sub.Position = UDim2.new(0, 0, 1, -2); sub.Size = UDim2.new(1, 0, 0, 18)
	sub.Font = Enum.Font.GothamMedium; sub.TextSize = 13; sub.TextColor3 = st.col; sub.Text = st.desc; sub.Parent = l
	gui.Parent = gp
	task.delay(1.1, function()
		if not gui.Parent then return end
		local ti = TweenInfo.new(0.5)
		TweenService:Create(l, ti, { TextTransparency = 1, TextStrokeTransparency = 1, Position = UDim2.new(0.5, 0, 0.27, 0) }):Play()
		TweenService:Create(sub, ti, { TextTransparency = 1 }):Play()
		Debris:AddItem(gui, 0.6)
	end)
end
local function applyStance(name, fx)
	local st = STANCE_BY[name] or STANCES[1]
	G.MFTempestStance = st.name
	S.m1ByDesign = S.m1ByDesign or {}
	S.m1ByDesign[NAME] = st.set
	if not fx then return st end
	-- the combo only follows the weapon under 'By weapon', so switch to it
	if equipped() and S.m1Set ~= nil and S.m1Set ~= 'By weapon' then S.m1Set = 'By weapon' end
	local root = myRoot()
	if root and equipped() then
		local g = ground(root.Position)
		flatRing(g + Vector3.new(0, 0.3, 0), st.col, 1, 14, 0.6, 0)
		flatRing(g + Vector3.new(0, 0.4, 0), WHITE, 0.5, 8, 0.45, 0.3)
		sparkle(root.Position, ColorSequence.new(WHITE, st.col), 26, NumberRange.new(6, 14), 0.35)
		local top = (cloud and cloud.pos) or (root.Position + Vector3.new(0, 14, 0))
		bolt(top, bladePoint(8), { w = 0.35, life = 0.3, col = st.col, forks = 2 })
		flash(root.Position, st.col, 22, 5, 0.35)
		sfx('chargeUp', 0.5, 1.4, 0.2); sfx('lightning', 0.45, 1.3, 0.1)
		stanceToast(st)
	end
	return st
end
applyStance(G.MFTempestStance or 'Storm', false)
S.tempestStances = STANCES
S.tempestStance = function(name) return applyStance(name, true) end
S.tempestStanceNow = function() return stanceNow().name end
S.tempestStanceCycle = function()
	local i = stanceNow().index % #STANCES + 1
	return applyStance(STANCES[i].name, true)
end

-- =====================================================================================================
-- hooking the swing events (chained after Orrery and the Orrery scythe)
-- =====================================================================================================
local EV = S.events
S._tempestOrig = S._tempestOrig or { slash = EV.slash, spinring = EV.spinring, burst = EV.burst, ghost = EV.ghost, shock = EV.shock, thrust = EV.thrust }
local O = S._tempestOrig
local function onHit(root, kind)
	if not G.MFTempestUltimate and (G.MFTempestCharge or 0) >= CHARGE_MAX and G.MFTempestAutoUlt ~= false then
		task.spawn(ultimate)
		return
	end
	local where, n = nil, 1
	local st = stanceNow()
	if st.name ~= 'Storm' then where, n = stanceHit(st, root, kind); n = n or 1
	elseif kind == 'slash' then where = arcSlash(root)
	elseif kind == 'spinring' then where = stormRing(root)
	elseif kind == 'burst' then where = upBolt(root)
	elseif kind == 'shock' then where = skyStrike(root); n = 2
	elseif kind == 'thrust' then
		local look = flatLook(root.CFrame)
		local a = root.Position + Vector3.new(0, 1, 0)
		bolt(a, a + look * 18, { w = 0.6, life = 0.3, jag = 1.5 }); where = a + look * 18
		sfx('lightning', 0.5, 1.3, 0.1)
	end
	-- awakened: every swing also calls lightning down where it lands, and charges twice as fast
	if where and AWK.on and not AWK.ending then
		local pos = where
		task.spawn(function() strike(pos, { size = 3, w = 0.65, col = (SR:NextNumber() < 0.3) and VIOLET or CYAN, vol = 0.4 }) end)
		n = n * 2
	end
	if where then addCharge(where, n) end
end
for _, kind in ipairs({ 'slash', 'spinring', 'burst', 'shock', 'thrust' }) do
	EV[kind] = function(root)
		if G.MeshForgeDesign == NAME then
			local ok, err = pcall(onHit, root, kind)
			if not ok then warn('[MeshForge] tempest ' .. kind .. ': ' .. tostring(err)) end
			return
		end
		if O[kind] then return O[kind](root) end
	end
end
EV.ghost = function(root)
	if O.ghost then pcall(O.ghost, root) end
	if G.MeshForgeDesign == NAME then
		local p = root.Position + Vector3.new(0, 1, 0)
		bolt(p + Vector3.new(SR:NextNumber(-2, 2), 2, SR:NextNumber(-2, 2)), p + Vector3.new(SR:NextNumber(-3, 3), -1, SR:NextNumber(-3, 3)), { w = 0.2, life = 0.15, forks = 0, seg = 4 })
	end
end

S.tempestCrater = stormCrater
print('[MeshForge] Tempest Heart ready: storm charge + ' .. #ULTS .. ' ultimates')
return true
