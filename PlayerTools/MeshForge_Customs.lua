-- MeshForge customs: original designs with glow, particles and animated pieces.
-- Load after MeshForge.lua:  loadstring(readfile('PlayerTools/MeshForge_Customs.lua'))()
-- Builder extras: b.transparency, b.anim = 'spin'|'bob', b.speed, b.phase, b.amp, b.fx = {light=Color3, particles={...}}
local AS = game:GetService('AssetService')
local RunService = game:GetService('RunService')
local G = getgenv()
local M = G.MeshForge
assert(M, 'load MeshForge.lua first')
local lerpList = M.lerpList

local function C(r, g, b) return Color3.fromRGB(r, g, b) end
local function V(x, y, z) return Vector3.new(x, y, z or 0) end
local function mirrorX(pts) local o = {} for i, p in ipairs(pts) do o[i] = Vector3.new(-p.X, p.Y, p.Z) end return o end

-- ---------- extra shape helpers ----------
local function torus(b, center, R, r, segR, segr, color, spikes)
	local rings, cols = {}, {}
	for i = 0, segR do
		local u = i / segR * math.pi * 2
		local radial = Vector3.new(math.cos(u), 0, math.sin(u))
		local c = center + radial * R
		local ring = {}
		for j = 0, segr - 1 do
			local v = j / segr * math.pi * 2
			ring[#ring + 1] = c + radial * (math.cos(v) * r) + Vector3.yAxis * (math.sin(v) * r)
		end
		rings[#rings + 1] = ring
		cols[#cols + 1] = typeof(color) == 'Color3' and color or lerpList(color, i / segR)
	end
	b:loft(rings, cols, false, false)
	if spikes then
		for k = 0, spikes.n - 1 do
			local u = (k / spikes.n) * math.pi * 2
			local radial = Vector3.new(math.cos(u), 0, math.sin(u))
			local tang = Vector3.new(-math.sin(u), 0, math.cos(u))
			local p0 = center + radial * R
			b:tube({ p0, p0 + radial * spikes.len * 0.5 + tang * spikes.len * 0.15 + Vector3.yAxis * (spikes.lift or 0) * 0.5, p0 + radial * spikes.len + tang * spikes.len * 0.35 + Vector3.yAxis * (spikes.lift or 0) },
				{ { 0, spikes.r }, { 1, 0 } }, spikes.color or color, { seg = 6, d = 0.6, up = Vector3.yAxis })
		end
	end
end

local function crystal(b, base, dir, len, r, color)
	dir = dir.Unit
	b:tube({ base, base + dir * len * 0.5, base + dir * len * 0.78, base + dir * len }, { { 0, r }, { 0.72, r * 0.92 }, { 1, 0 } }, color, { seg = 6, sub = 2 })
end

local function helix(b, y0, y1, rad, turns, r, color)
	local pts = {}
	local n = math.floor(turns * 14)
	for i = 0, n do
		local t = i / n
		local a = t * turns * math.pi * 2
		pts[#pts + 1] = V(math.cos(a) * rad, y0 + (y1 - y0) * t, math.sin(a) * rad)
	end
	b:tube(pts, r, color, { seg = 6, sub = 1 })
end

-- ---------- designs ----------
M.customs = M.customs or {}

-- 1) MAGMA RIFT: serrated obsidian blade split by glowing lava seams, horned guard, molten core.
M.customs['Magma Rift'] = function()
	local rock = M.newBuilder(Enum.Material.Basalt)
	local lava = M.newBuilder(Enum.Material.Neon)
	lava.fx = { light = C(255, 110, 30), range = 14, particles = { color = ColorSequence.new(C(255, 200, 80), C(255, 60, 10)), rate = 28, life = NumberRange.new(0.6, 1.4), speed = NumberRange.new(0.4, 1.6), size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.18), NumberSequenceKeypoint.new(1, 0) }), accel = Vector3.new(0, 4, 0), emission = 1 } }

	local function base(y) return lerpList({ { 1.5, 0.36 }, { 2.2, 0.46 }, { 4.2, 0.5 }, { 7.5, 0.34 }, { 10.2, 0.0 } }, y) end
	local function edge(y)
		local saw = ((y - 1.5) % 0.55) / 0.55
		local k = math.clamp((10.0 - y) / 2.5, 0, 1)
		return base(y) * (1 + 0.2 * saw * k)
	end
	local function th(y) return 0.11 * math.min(1, base(y) / 0.36) + 0.005 end
	local rings, cols, edgeL, edgeR = {}, {}, {}, {}
	local y = 1.5
	while y <= 10.2 + 1e-6 do
		local e, t = edge(y), th(y)
		rings[#rings + 1] = { V(-e, y, 0.004), V(0, y, t), V(e, y, 0.004), V(e, y, -0.004), V(0, y, -t), V(-e, y, -0.004) }
		cols[#cols + 1] = lerpList({ { 1.5, C(18, 14, 16) }, { 6, C(28, 20, 20) }, { 10.2, C(60, 26, 18) } }, y)
		edgeL[#edgeL + 1] = V(-e, y, 0); edgeR[#edgeR + 1] = V(e, y, 0)
		y += 0.0545
	end
	rock:loft(rings, cols, true, false)
	-- glowing edges
	local edgeCol = { { 0, C(255, 70, 15) }, { 1, C(255, 170, 60) } }
	lava:tube(edgeL, { { 0, 0.022 }, { 0.95, 0.018 }, { 1, 0 } }, edgeCol, { seg = 5, sub = 1, d = 0.6 })
	lava:tube(edgeR, { { 0, 0.022 }, { 0.95, 0.018 }, { 1, 0 } }, edgeCol, { seg = 5, sub = 1, d = 0.6 })
	-- lava seams on both faces: central zig-zag rift with branching cracks
	local seamCol = { { 0, C(255, 120, 20) }, { 0.5, C(255, 70, 10) }, { 1, C(255, 200, 70) } }
	for _, sz in ipairs({ 1, -1 }) do
		local function onFace(xf, yy)
			local e = edge(yy); local x = xf * e
			return V(x, yy, sz * (th(yy) * (1 - math.abs(x) / e) + 0.012))
		end
		local zig, yy, side = {}, 1.65, 1
		while yy < 9.4 do
			zig[#zig + 1] = onFace(side * 0.13, yy)
			-- branch toward the edge
			if math.random() < 0.85 then
				local by = yy + 0.12
				lava:tube({ onFace(side * 0.13, yy), onFace(side * 0.45, by + 0.1), onFace(side * 0.72, by + 0.05 + math.random() * 0.2) }, { { 0, 0.02 }, { 1, 0 } }, seamCol, { seg = 5, d = 0.35, sub = 3 })
			end
			side = -side
			yy += 0.38 + math.random() * 0.25
		end
		lava:tube(zig, { { 0, 0.04 }, { 0.85, 0.03 }, { 1, 0 } }, seamCol, { seg = 6, d = 0.35, sub = 1 })
	end
	-- guard: twin obsidian horns sweeping out and up, lava veins inside them
	for _, s in ipairs({ 1, -1 }) do
		local horn = { V(0.1, 1.35, 0), V(0.55, 1.25, 0), V(0.95, 1.45, 0), V(1.18, 1.9, 0), V(1.12, 2.45, 0) }
		local spur = { V(0.3, 1.32, 0), V(0.55, 1.05, 0), V(0.62, 0.75, 0) }
		if s < 0 then horn = mirrorX(horn); spur = mirrorX(spur) end
		rock:tube(horn, { { 0, 0.17 }, { 0.5, 0.12 }, { 1, 0 } }, { { 0, C(25, 18, 18) }, { 1, C(50, 22, 16) } }, { seg = 10, d = 0.75, sub = 6 })
		rock:tube(spur, { { 0, 0.09 }, { 1, 0 } }, C(25, 18, 18), { seg = 8, d = 0.75 })
		for _, sz in ipairs({ 1, -1 }) do
			local vein = {}
			for i, p in ipairs(horn) do if i < #horn then vein[#vein + 1] = p + Vector3.new(0, 0.02, sz * 0.1) end end
			lava:tube(vein, { { 0, 0.03 }, { 1, 0 } }, seamCol, { seg = 5, d = 0.6 })
		end
	end
	rock:tube({ V(0, 1.12), V(0, 1.38), V(0, 1.62) }, { { 0, 0.05 }, { 0.5, 0.3 }, { 1, 0.08 } }, C(22, 16, 16), { w = 1.2, d = 0.65, seg = 12 })
	lava:gem(V(0, 1.38, 0), 0.16, 0.2, 0.2, C(255, 150, 40))
	-- grip: obsidian with a burning spiral wrap
	rock:tube({ V(0, 1.15), V(0, 0), V(0, -1.05) }, 0.13, C(20, 15, 15), { seg = 10, d = 0.8 })
	helix(lava, -0.95, 1.05, 0.125, 3.5, 0.025, C(255, 90, 20))
	-- pommel: jagged magma rock with a glowing heart
	rock:gem(V(0, -1.25, 0), 0.22, 0.3, 0.2, C(30, 20, 18))
	rock:gem(V(0.1, -1.4, 0.05), 0.12, 0.2, 0.12, C(35, 20, 18))
	rock:gem(V(-0.1, -1.38, -0.05), 0.12, 0.18, 0.12, C(35, 20, 18))
	lava:gem(V(0, -1.25, 0), 0.1, 0.36, 0.23, C(255, 120, 30))
	return { rock, lava }
end

-- 2) VOID SHARD: blade of floating, bobbing obsidian shards with violet edges; spinning spiked halos.
M.customs['Void Shard'] = function()
	local list = {}
	local metal = M.newBuilder(Enum.Material.Metal)
	local trim = M.newBuilder(Enum.Material.Neon)
	trim.fx = { light = C(160, 60, 255), range = 12, particles = { color = ColorSequence.new(C(200, 120, 255), C(60, 0, 140)), rate = 18, life = NumberRange.new(0.8, 1.6), speed = NumberRange.new(0.2, 0.8), size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.12), NumberSequenceKeypoint.new(1, 0) }), accel = Vector3.new(0, 0.6, 0), emission = 1 } }
	list[1] = metal; list[2] = trim
	local VIO, VIOL = C(150, 50, 255), C(220, 160, 255)
	local function hw(y) return 0.44 * math.max(0, 1 - (y - 1.6) / 8.8) ^ 0.75 end
	local cuts = { 1.7, 3.0, 4.2, 5.3, 6.3, 7.2, 8.0, 8.7, 9.3, 10.1 }
	for i = 1, #cuts - 1 do
		local y0, y1 = cuts[i] + 0.09, cuts[i + 1] - 0.09
		local sh = M.newBuilder(Enum.Material.Metal)
		local ed = M.newBuilder(Enum.Material.Neon)
		sh.anim, ed.anim = 'bob', 'bob'
		sh.speed, ed.speed = 1.8, 1.8
		sh.phase, ed.phase = i * 0.7, i * 0.7
		sh.amp, ed.amp = 0.07, 0.07
		local tilt = (i % 2 == 0) and 0.05 or -0.05
		local last = (i == #cuts - 1)
		local keys = { { y0, 0.35 }, { y0 + 0.15, 1 }, { y1 - 0.12, 0.92 }, { y1, last and 0.0 or 0.3 } }
		local rings, cols = {}, {}
		local outlineL, outlineR = {}, {}
		for k, kk in ipairs(keys) do
			local yy = kk[1]
			local h = math.max(0.01, hw(yy) * kk[2])
			local t = 0.06 * math.max(0.25, hw(yy) / 0.44)
			local xo = tilt * (yy - y0)
			rings[k] = { V(xo - h, yy, 0), V(xo, yy, t), V(xo + h, yy, 0), V(xo, yy, -t) }
			cols[k] = C(22, 10, 38):Lerp(C(48, 18, 80), (yy - 1.7) / 8.4)
			outlineL[k] = V(xo - h, yy, 0); outlineR[k] = V(xo + h, yy, 0)
		end
		sh:loft(rings, cols, true, true)
		ed:tube(outlineL, 0.022, VIO, { seg = 5, sub = 1 })
		ed:tube(outlineR, 0.022, VIO, { seg = 5, sub = 1 })
		ed:gem(V(tilt * (y1 - y0) * 0.5, (y0 + y1) / 2, 0), 0.035, 0.12, 0.075, VIOL)
		list[#list + 1] = sh; list[#list + 1] = ed
	end
	-- crescent guard
	for _, s in ipairs({ 1, -1 }) do
		local arc = { V(0.12, 1.4), V(0.5, 1.5), V(0.85, 1.75), V(1.0, 2.15), V(0.92, 2.5) }
		if s < 0 then arc = mirrorX(arc) end
		metal:tube(arc, { { 0, 0.11 }, { 0.6, 0.07 }, { 1, 0 } }, C(28, 14, 44), { seg = 8, d = 0.5, sub = 6 })
		local inner = {}
		for k, p in ipairs(arc) do inner[k] = p + Vector3.new(0, -0.02, 0.05) end
		trim:tube(inner, { { 0, 0.03 }, { 1, 0 } }, VIO, { seg = 5, d = 0.5 })
	end
	metal:tube({ V(0, 1.15), V(0, 1.42), V(0, 1.7) }, { { 0, 0.06 }, { 0.5, 0.24 }, { 1, 0.06 } }, C(30, 14, 48), { seg = 12, d = 0.6 })
	trim:gem(V(0, 1.42, 0), 0.12, 0.17, 0.17, C(190, 90, 255))
	-- grip with glowing bands, orb pommel
	metal:tube({ V(0, 1.15), V(0, 0), V(0, -1.0) }, 0.12, C(18, 8, 28), { seg = 10, d = 0.85 })
	for yb = -0.8, 0.9, 0.42 do torus(trim, V(0, yb, 0), 0.12, 0.018, 16, 5, VIO) end
	trim:gem(V(0, -1.22, 0), 0.17, 0.2, 0.17, C(170, 70, 255))
	torus(metal, V(0, -1.22, 0), 0.22, 0.03, 18, 6, C(40, 20, 60))
	-- spinning spiked halos
	local h1 = M.newBuilder(Enum.Material.Neon); h1.anim = 'spin'; h1.speed = 1.6
	torus(h1, V(0, 2.0, 0), 0.62, 0.035, 36, 6, VIO, { n = 8, len = 0.32, r = 0.04, lift = 0.05 })
	local h2 = M.newBuilder(Enum.Material.Neon); h2.anim = 'spin'; h2.speed = -2.4
	torus(h2, V(0, 5.6, 0), 0.4, 0.025, 30, 6, VIOL, { n = 6, len = 0.22, r = 0.03 })
	list[#list + 1] = h1; list[#list + 1] = h2
	return list
end

-- 3) FROSTWYRM FANG: curved translucent ice blade with a glowing core, crystal clusters, falling snow.
M.customs['Frostwyrm Fang'] = function()
	local ice = M.newBuilder(Enum.Material.Ice)
	local core = M.newBuilder(Enum.Material.Neon)
	core.fx = { light = C(120, 210, 255), range = 12, particles = { color = ColorSequence.new(C(255, 255, 255), C(170, 225, 255)), rate = 22, life = NumberRange.new(1.2, 2.2), speed = NumberRange.new(0.1, 0.5), size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 0.02) }), accel = Vector3.new(0, -1.2, 0), emission = 0.6 } }
	local metal = M.newBuilder(Enum.Material.Metal)
	local cry = M.newBuilder(Enum.Material.Ice)
	local function bend(y) return -0.011 * math.max(0, y - 1.5) ^ 2 end
	local function hw(y) return lerpList({ { 1.5, 0.3 }, { 2.4, 0.36 }, { 6, 0.32 }, { 8.8, 0.2 }, { 10.2, 0 } }, y) end
	local rings, cols, spine = {}, {}, {}
	local y = 1.5
	while y <= 10.2 + 1e-6 do
		local h, t, x = hw(y), 0.1 * math.max(0.2, hw(y) / 0.3), bend(y)
		rings[#rings + 1] = { V(x - h, y, 0), V(x - h * 0.35, y, t), V(x + h * 0.35, y, t), V(x + h, y, 0), V(x + h * 0.35, y, -t), V(x - h * 0.35, y, -t) }
		cols[#cols + 1] = lerpList({ { 1.5, C(20, 70, 160) }, { 5, C(45, 120, 210) }, { 8.5, C(90, 170, 240) }, { 10.2, C(170, 220, 255) } }, y)
		if y < 9.8 then spine[#spine + 1] = V(x, y, 0) end
		y += 0.2
	end
	ice:loft(rings, cols, true, false)
	core:tube(spine, { { 0, 0.07 }, { 0.8, 0.05 }, { 1, 0 } }, { { 0, C(60, 160, 255) }, { 1, C(200, 245, 255) } }, { seg = 6, sub = 1 })
	-- crystal spikes growing off the back (convex) edge
	for _, yy in ipairs({ 2.6, 3.7, 4.9, 6.2 }) do
		local x = bend(yy) + hw(yy)
		crystal(cry, V(x - 0.05, yy, 0), Vector3.new(0.8, 0.9, 0), 0.55 - yy * 0.04, 0.06, C(60, 140, 230))
		crystal(cry, V(x - 0.05, yy + 0.15, 0.02), Vector3.new(0.5, 1, 0.3), 0.32, 0.04, C(100, 175, 240))
	end
	-- guard: a fan of ice crystals bursting outward
	local fan = {
		{ Vector3.new(1, 0.25, 0), 0.95, 0.09 }, { Vector3.new(1, 0.8, 0), 0.75, 0.075 }, { Vector3.new(0.6, 1, 0.1), 0.55, 0.06 },
		{ Vector3.new(1, -0.4, 0), 0.5, 0.06 }, { Vector3.new(0.7, 0.3, 0.6), 0.45, 0.05 }, { Vector3.new(0.7, 0.3, -0.6), 0.45, 0.05 },
	}
	for _, s in ipairs({ 1, -1 }) do
		for _, f in ipairs(fan) do
			local d = Vector3.new(f[1].X * s, f[1].Y, f[1].Z)
			crystal(cry, V(0.08 * s, 1.38, 0), d, f[2], f[3], C(50, 130, 225))
		end
	end
	metal:tube({ V(0, 1.12), V(0, 1.36), V(0, 1.6) }, { { 0, 0.05 }, { 0.5, 0.22 }, { 1, 0.06 } }, C(200, 215, 230), { seg = 12, d = 0.65 })
	core:gem(V(0, 1.36, 0), 0.11, 0.16, 0.16, C(110, 210, 255))
	-- grip: silver with a pale-blue spiral wrap, crystal cluster pommel
	metal:tube({ V(0, 1.15), V(0, 0), V(0, -1.0) }, 0.12, C(190, 200, 215), { seg = 10, d = 0.85 })
	helix(metal, -0.9, 1.0, 0.12, 4, 0.03, C(90, 150, 220))
	metal:tube({ V(0, -0.95), V(0, -1.05), V(0, -1.15) }, { { 0, 0.06 }, { 0.5, 0.17 }, { 1, 0.06 } }, C(200, 215, 230), { seg = 10 })
	crystal(cry, V(0, -1.1, 0), Vector3.new(0, -1, 0), 0.5, 0.08, C(170, 225, 255))
	crystal(cry, V(0.03, -1.1, 0), Vector3.new(0.6, -1, 0.1), 0.35, 0.055, C(200, 240, 255))
	crystal(cry, V(-0.03, -1.1, 0), Vector3.new(-0.6, -1, -0.1), 0.35, 0.055, C(200, 240, 255))
	return { ice, core, metal, cry }
end

-- ---------- wave 2: crazier animated swords ----------
local TEX_SPARK = 'rbxasset://textures/particles/sparkles_main.dds'
local TEX_SMOKE = 'rbxasset://textures/particles/smoke_main.dds'
local TEX_FIRE = 'rbxasset://textures/particles/fire_main.dds'
local function NS(a, b) return NumberSequence.new({ NumberSequenceKeypoint.new(0, a), NumberSequenceKeypoint.new(1, b) }) end
local function xform(b, from, center, rot)
	for i = from, #b.verts do b.verts[i] = center + rot:VectorToWorldSpace(b.verts[i] - center) end
end
local function sphere(b, c, r, color, lat, lon)
	lat, lon = lat or 10, lon or 14
	local rings, cols = {}, {}
	for i = 1, lat - 1 do
		local th = i / lat * math.pi
		local ring = {}
		for j = 0, lon - 1 do
			local ph = j / lon * math.pi * 2
			ring[#ring + 1] = c + Vector3.new(math.sin(th) * math.cos(ph) * r, math.cos(th) * r, math.sin(th) * math.sin(ph) * r)
		end
		rings[#rings + 1] = ring
		cols[#cols + 1] = typeof(color) == 'Color3' and color or lerpList(color, i / lat)
	end
	b:loft(rings, cols, true, true)
end
M.shapes = { sphere = sphere, torus = torus, xform = xform }
local function bolt(b, p0, p1, jitter, n, r, color)
	local pts = { p0 }
	for i = 1, n - 1 do
		local t = i / n
		local p = p0:Lerp(p1, t)
		pts[#pts + 1] = p + Vector3.new((math.random() - 0.5) * 2 * jitter, (math.random() - 0.5) * jitter * 0.6, (math.random() - 0.5) * jitter * 0.5)
	end
	pts[#pts + 1] = p1
	b:tube(pts, r, color, { seg = 4, sub = 1 })
end

M.themes = M.themes or {}
M.themes['Magma Rift'] = ColorSequence.new(C(255, 210, 90), C(255, 60, 10))
M.themes['Void Shard'] = ColorSequence.new(C(230, 170, 255), C(110, 20, 220))
M.themes['Frostwyrm Fang'] = ColorSequence.new(C(230, 250, 255), C(60, 150, 255))
M.themes['Runebound Eclipse'] = ColorSequence.new(C(255, 240, 170), C(255, 150, 20))
M.themes['Singularity'] = ColorSequence.new({ ColorSequenceKeypoint.new(0, C(255, 170, 60)), ColorSequenceKeypoint.new(0.5, C(200, 40, 255)), ColorSequenceKeypoint.new(1, C(20, 0, 40)) })

-- 4) RUNEBOUND ECLIPSE: black-gold blade, an eclipse (black sun + spinning corona) at the guard,
--    glowing runes orbiting the blade at different heights and speeds, golden embers + rune dust.
M.customs['Runebound Eclipse'] = function()
	local list = {}
	local dark = M.newBuilder(Enum.Material.Metal)
	local gold = M.newBuilder(Enum.Material.Neon)
	gold.fx = { light = C(255, 190, 80), range = 14, brightness = 2.5, particles = {
		{ color = ColorSequence.new(C(255, 245, 190), C(255, 150, 30)), rate = 35, life = NumberRange.new(0.8, 1.6), speed = NumberRange.new(0.3, 1.2), size = NS(0.16, 0), accel = Vector3.new(0, 2.5, 0), texture = TEX_SPARK },
		{ color = ColorSequence.new(C(255, 220, 140), C(255, 120, 0)), rate = 12, life = NumberRange.new(0.4, 0.8), speed = NumberRange.new(0, 0.3), size = NS(0.5, 0), texture = TEX_FIRE, transparency = NS(0.4, 1), emission = 1 },
	} }
	list[1] = dark; list[2] = gold
	local function hw(y) return lerpList({ { 1.6, 0.34 }, { 2.4, 0.4 }, { 7, 0.28 }, { 10.2, 0 } }, y) end
	local rings, cols = {}, {}
	for y = 1.6, 10.2, 0.2 do
		local h = hw(y); local t = 0.08 * math.max(0.25, h / 0.34)
		rings[#rings + 1] = { V(-h, y, 0), V(0, y, t), V(h, y, 0), V(0, y, -t) }
		cols[#cols + 1] = C(14, 12, 10):Lerp(C(40, 30, 16), (y - 1.6) / 8.6)
	end
	dark:loft(rings, cols, true, true)
	-- gold edge lines + central glyph channel
	local eL, eR, mid = {}, {}, {}
	for y = 1.7, 10.0, 0.25 do
		eL[#eL + 1] = V(-hw(y), y, 0); eR[#eR + 1] = V(hw(y), y, 0)
		if y < 9 then mid[#mid + 1] = V(0, y, 0.085 * math.max(0.25, hw(y) / 0.34) + 0.005) end
	end
	gold:tube(eL, 0.02, C(255, 200, 90), { seg = 5, sub = 1 })
	gold:tube(eR, 0.02, C(255, 200, 90), { seg = 5, sub = 1 })
	gold:tube(mid, { { 0, 0.03 }, { 1, 0.01 } }, C(255, 220, 120), { seg = 5, sub = 1, d = 0.4 })
	local mid2 = {}
	for i, p in ipairs(mid) do mid2[i] = Vector3.new(p.X, p.Y, -p.Z) end
	gold:tube(mid2, { { 0, 0.03 }, { 1, 0.01 } }, C(255, 220, 120), { seg = 5, sub = 1, d = 0.4 })
	-- eclipse at the guard: black sun + spinning spiked corona facing out of the blade's face
	sphere(dark, V(0, 1.45, 0), 0.3, C(5, 5, 6), 10, 16)
	local corona = M.newBuilder(Enum.Material.Neon); corona.anim = 'spin'; corona.speed = 1.2
	corona.tilt = CFrame.Angles(math.rad(90), 0, 0)
	torus(corona, V(0, 1.45, 0), 0.4, 0.035, 40, 6, C(255, 200, 90), { n = 12, len = 0.3, r = 0.045, color = C(255, 150, 40) })
	list[#list + 1] = corona
	local corona2 = M.newBuilder(Enum.Material.Neon); corona2.anim = 'spin'; corona2.speed = -0.7
	corona2.tilt = CFrame.Angles(math.rad(90), 0, 0)
	torus(corona2, V(0, 1.45, 0), 0.62, 0.018, 48, 5, C(255, 230, 160), { n = 20, len = 0.14, r = 0.022 })
	list[#list + 1] = corona2
	-- guard wings
	for _, s in ipairs({ 1, -1 }) do
		local wing = { V(0.25, 1.45), V(0.7, 1.4), V(1.05, 1.6), V(1.2, 1.95) }
		if s < 0 then wing = mirrorX(wing) end
		dark:tube(wing, { { 0, 0.1 }, { 1, 0 } }, C(20, 16, 12), { seg = 8, d = 0.5, sub = 6 })
		local edge = {}
		for k, p in ipairs(wing) do edge[k] = p + Vector3.new(0, 0.05, 0.04) end
		gold:tube(edge, { { 0, 0.025 }, { 1, 0 } }, C(255, 200, 90), { seg = 5, d = 0.5 })
	end
	-- orbiting runes: each a tiny glowing glyph, its own animated part
	local glyphs = {
		{ { -1, 0 }, { 0, 1 }, { 1, 0 }, { 0, -1 }, { -1, 0 } },
		{ { -1, -1 }, { 0, 1 }, { 1, -1 } },
		{ { -1, 1 }, { 1, 1 }, { -1, -1 }, { 1, -1 } },
		{ { 0, -1 }, { 0, 1 }, { -0.8, 0.3 }, { 0.8, 0.3 } },
		{ { -1, 0 }, { 1, 0 }, { 0, 1 }, { 0, -1 } },
	}
	for i = 1, 9 do
		local rb = M.newBuilder(Enum.Material.Neon)
		rb.anim = 'orbit'; rb.speed = (i % 2 == 0) and 1.6 or -1.2; rb.phase = i * 0.9
		local yy = 2.2 + i * 0.75
		local R = 0.55 - i * 0.025
		rb.axis = V(0, yy, 0)
		local g = glyphs[(i - 1) % #glyphs + 1]
		local sc = 0.12
		local pts = {}
		for _, q in ipairs(g) do pts[#pts + 1] = V(R + 0.0, yy + q[2] * sc, q[1] * sc) end
		rb:tube(pts, 0.018, C(255, 215, 110), { seg = 4, sub = 1 })
		rb:gem(V(R, yy, 0), 0.03, 0.03, 0.03, C(255, 250, 220))
		list[#list + 1] = rb
	end
	-- grip + pommel (small eclipse)
	dark:tube({ V(0, 1.2), V(0, 0), V(0, -1.0) }, 0.12, C(16, 12, 10), { seg = 10, d = 0.85 })
	for yb = -0.8, 0.95, 0.35 do torus(gold, V(0, yb, 0), 0.125, 0.015, 16, 4, C(255, 190, 80)) end
	sphere(dark, V(0, -1.22, 0), 0.17, C(5, 5, 6), 8, 12)
	local pc = M.newBuilder(Enum.Material.Neon); pc.anim = 'spin'; pc.speed = 2; pc.tilt = CFrame.Angles(math.rad(90), 0, 0)
	torus(pc, V(0, -1.22, 0), 0.24, 0.02, 24, 5, C(255, 200, 90), { n = 6, len = 0.14, r = 0.025 })
	list[#list + 1] = pc
	return list
end

-- 6) SINGULARITY: a black hole at the guard with a tilted, fast-spinning accretion disk,
--    debris orbiting it, a void-black blade with violet event-horizon edges, particles sucked inward.
M.customs['Singularity'] = function()
	local list = {}
	local ink = M.newBuilder(Enum.Material.SmoothPlastic)
	local edge = M.newBuilder(Enum.Material.Neon)
	edge.fx = { light = C(180, 60, 255), range = 14, brightness = 2.5, particles = {
		{ color = ColorSequence.new(C(230, 180, 255), C(90, 0, 200)), rate = 45, life = NumberRange.new(0.5, 0.9), speed = NumberRange.new(-2.5, -1.2), size = NS(0.14, 0.02), texture = TEX_SPARK },
		{ color = ColorSequence.new(C(40, 0, 70), C(0, 0, 0)), rate = 14, life = NumberRange.new(0.8, 1.4), speed = NumberRange.new(0.1, 0.4), size = NS(0.5, 1.4), texture = TEX_SMOKE, transparency = NS(0.5, 1), emission = 0, lightInfluence = 0 },
	} }
	list[1] = ink; list[2] = edge
	local H = V(0, 1.55, 0)
	-- blade: jagged void shard
	local function hw(y) return lerpList({ { 2.0, 0.36 }, { 3.0, 0.42 }, { 6.5, 0.3 }, { 10.3, 0 } }, y) end
	local rings, cols, eL, eR = {}, {}, {}, {}
	for y = 2.0, 10.3, 0.15 do
		local h = hw(y) * (1 + 0.08 * math.sin(y * 9))
		local t = 0.07 * math.max(0.25, h / 0.36)
		rings[#rings + 1] = { V(-h, y, 0), V(0, y, t), V(h, y, 0), V(0, y, -t) }
		cols[#cols + 1] = C(4, 2, 8)
		eL[#eL + 1] = V(-h, y, 0); eR[#eR + 1] = V(h, y, 0)
	end
	ink:loft(rings, cols, true, true)
	local ecol = { { 0, C(255, 150, 60) }, { 0.25, C(200, 60, 255) }, { 1, C(120, 30, 255) } }
	edge:tube(eL, { { 0, 0.025 }, { 1, 0.008 } }, ecol, { seg = 5, sub = 1 })
	edge:tube(eR, { { 0, 0.025 }, { 1, 0.008 } }, ecol, { seg = 5, sub = 1 })
	-- event horizon: black sphere + thin glowing photon ring (faces the viewer)
	sphere(ink, H, 0.34, C(0, 0, 0), 12, 18)
	local photon = M.newBuilder(Enum.Material.Neon); photon.anim = 'spin'; photon.speed = 0.6; photon.tilt = CFrame.Angles(math.rad(90), 0, 0)
	torus(photon, H, 0.37, 0.018, 40, 5, C(255, 220, 170))
	list[#list + 1] = photon
	-- accretion disk: concentric hot rings, tilted, spinning fast
	local tilt = CFrame.Angles(math.rad(72), 0, math.rad(18))
	local disk = M.newBuilder(Enum.Material.Neon); disk.anim = 'spin'; disk.speed = 5; disk.tilt = tilt
	local dcols = { C(255, 240, 200), C(255, 180, 80), C(255, 110, 40), C(220, 60, 160), C(150, 40, 255), C(90, 20, 200) }
	for k = 1, #dcols do torus(disk, H, 0.42 + k * 0.08, 0.03 - k * 0.002, 44, 4, dcols[k]) end
	-- flares on the disk so the spin is visible
	for k = 0, 5 do
		local a = k / 6 * math.pi * 2
		local p0 = H + Vector3.new(math.cos(a), 0, math.sin(a)) * 0.5
		local p1 = H + Vector3.new(math.cos(a + 0.6), 0, math.sin(a + 0.6)) * 0.95
		disk:tube({ p0, p0:Lerp(p1, 0.5) + Vector3.new(0, 0.02, 0), p1 }, { { 0, 0.035 }, { 1, 0 } }, C(255, 200, 120), { seg = 4 })
	end
	list[#list + 1] = disk
	-- debris orbiting the hole on the disk plane
	for k = 1, 7 do
		local rb = M.newBuilder(Enum.Material.Basalt)
		rb.anim = 'orbit'; rb.axis = H; rb.tilt = tilt; rb.speed = 3.5 - k * 0.3; rb.phase = k * 1.3
		local R = 0.75 + k * 0.09
		local p = H + Vector3.new(R, (math.random() - 0.5) * 0.08, 0)
		rb:gem(p, 0.04 + math.random() * 0.04, 0.03 + math.random() * 0.03, 0.04 + math.random() * 0.03, C(70, 50, 80))
		list[#list + 1] = rb
	end
	-- hilt
	for _, s in ipairs({ 1, -1 }) do
		local fang = { V(0.2, 1.3), V(0.55, 1.15), V(0.75, 0.85) }
		if s < 0 then fang = mirrorX(fang) end
		ink:tube(fang, { { 0, 0.08 }, { 1, 0 } }, C(10, 6, 16), { seg = 8, d = 0.6 })
		local fl = {}
		for i, p in ipairs(fang) do fl[i] = p + Vector3.new(0, 0.03, 0.045) end
		edge:tube(fl, { { 0, 0.018 }, { 1, 0 } }, C(190, 70, 255), { seg = 4 })
	end
	ink:tube({ V(0, 1.25), V(0, 0), V(0, -1.0) }, 0.12, C(8, 4, 14), { seg = 10, d = 0.85 })
	helix(edge, -0.9, 1.1, 0.12, 2.5, 0.018, C(170, 60, 255))
	sphere(ink, V(0, -1.22, 0), 0.16, C(0, 0, 0), 8, 12)
	local pr = M.newBuilder(Enum.Material.Neon); pr.anim = 'spin'; pr.speed = 6; pr.tilt = CFrame.Angles(math.rad(70), 0, 0)
	torus(pr, V(0, -1.22, 0), 0.25, 0.022, 24, 4, C(255, 160, 80))
	list[#list + 1] = pr
	return list
end

-- ---------- wave 3 ----------
M.themes['Phoenix Ascendant'] = ColorSequence.new({ ColorSequenceKeypoint.new(0, C(255, 250, 200)), ColorSequenceKeypoint.new(0.4, C(255, 160, 30)), ColorSequenceKeypoint.new(1, C(220, 30, 10)) })
M.themes['Celestial Orrery (classic)'] = ColorSequence.new(C(255, 255, 255), C(110, 150, 255))
M.themes['Prism Edge'] = ColorSequence.new({ ColorSequenceKeypoint.new(0, C(255, 80, 80)), ColorSequenceKeypoint.new(0.2, C(255, 200, 60)), ColorSequenceKeypoint.new(0.4, C(90, 255, 120)), ColorSequenceKeypoint.new(0.6, C(60, 200, 255)), ColorSequenceKeypoint.new(0.8, C(120, 90, 255)), ColorSequenceKeypoint.new(1, C(255, 90, 220)) })

-- 7) PHOENIX ASCENDANT: a blade of fire feathers, flapping flame wings at the guard, a burning crest,
--    heavy fire + embers + rising sparks.
M.customs['Phoenix Ascendant'] = function()
	local list = {}
	local body = M.newBuilder(Enum.Material.Metal)
	local fire = M.newBuilder(Enum.Material.Neon)
	fire.fx = { light = C(255, 140, 40), range = 16, brightness = 3, particles = {
		{ color = ColorSequence.new(C(255, 230, 120), C(255, 70, 10)), rate = 40, life = NumberRange.new(0.35, 0.7), speed = NumberRange.new(0.5, 1.5), size = NS(0.55, 0.05), texture = TEX_FIRE, accel = Vector3.new(0, 5, 0) },
		{ color = ColorSequence.new(C(255, 240, 180), C(255, 120, 20)), rate = 30, life = NumberRange.new(0.8, 1.6), speed = NumberRange.new(0.5, 2), size = NS(0.12, 0), texture = TEX_SPARK, accel = Vector3.new(0, 3, 0) },
	} }
	list[1] = body; list[2] = fire
	local function hw(y) return lerpList({ { 1.6, 0.3 }, { 2.6, 0.4 }, { 6, 0.33 }, { 9, 0.16 }, { 10.4, 0 } }, y) end
	local rings, cols = {}, {}
	for y = 1.6, 10.4, 0.2 do
		local h = hw(y); local t = 0.07 * math.max(0.3, h / 0.3)
		rings[#rings + 1] = { V(-h, y, 0), V(0, y, t), V(h, y, 0), V(0, y, -t) }
		cols[#cols + 1] = lerpList({ { 1.6, C(120, 10, 5) }, { 5, C(220, 60, 10) }, { 8.5, C(255, 150, 30) }, { 10.4, C(255, 230, 120) } }, y)
	end
	body:loft(rings, cols, true, true)
	-- feathers swept back along both edges
	local fcol = { { 0, C(255, 220, 90) }, { 1, C(255, 60, 10) } }
	for y = 2.0, 9.4, 0.42 do
		for _, s in ipairs({ 1, -1 }) do
			local h = hw(y)
			local p0 = V(s * h * 0.9, y, 0)
			local len = 0.35 + h * 0.8
			fire:tube({ p0, p0 + V(s * len * 0.6, -len * 0.25, 0), p0 + V(s * len, -len * 0.7, 0) }, { { 0, 0.05 }, { 1, 0 } }, fcol, { seg = 5, d = 0.4 })
		end
	end
	local spine = {}
	for y = 1.7, 10.0, 0.3 do spine[#spine + 1] = V(0, y, 0) end
	fire:tube(spine, { { 0, 0.05 }, { 1, 0.01 } }, { { 0, C(255, 120, 20) }, { 1, C(255, 250, 200) } }, { seg = 6, sub = 1, d = 1.6 })
	-- flapping wings (each its own part, hinged at the guard)
	for _, s in ipairs({ 1, -1 }) do
		local wing = M.newBuilder(Enum.Material.Neon)
		wing.anim = 'flap'; wing.axis = V(s * 0.15, 1.45, 0); wing.hinge = Vector3.new(0, 0, s); wing.amp = 0.35; wing.speed = 3.2
		for k = 0, 5 do
			local a = math.rad(5 + k * 14)
			local len = 1.5 - k * 0.12
			local dir = Vector3.new(s * math.cos(a), math.sin(a), 0)
			local p0 = V(s * 0.15, 1.45, 0)
			local mid = p0 + dir * len * 0.55 + Vector3.new(0, len * 0.08, 0)
			wing:tube({ p0, mid, p0 + dir * len + Vector3.new(s * 0.05, -len * 0.1, 0) }, { { 0, 0.09 }, { 0.6, 0.07 }, { 1, 0 } }, { { 0, C(255, 230, 120) }, { 0.5, C(255, 130, 20) }, { 1, C(230, 30, 10) } }, { seg = 6, d = 0.35 })
		end
		list[#list + 1] = wing
	end
	-- crest + grip
	fire:gem(V(0, 1.45, 0), 0.14, 0.22, 0.14, C(255, 240, 160))
	body:tube({ V(0, 1.2), V(0, 1.45), V(0, 1.7) }, { { 0, 0.06 }, { 0.5, 0.22 }, { 1, 0.06 } }, C(150, 40, 10), { seg = 12, d = 0.6 })
	body:tube({ V(0, 1.2), V(0, 0), V(0, -1.0) }, 0.12, C(70, 15, 8), { seg = 10, d = 0.85 })
	helix(fire, -0.9, 1.1, 0.12, 3, 0.022, C(255, 150, 30))
	-- tail-feather pommel
	for k = -2, 2 do
		local d = Vector3.new(k * 0.25, -1, 0).Unit
		fire:tube({ V(0, -1.05), V(0, -1.05) + d * 0.3, V(0, -1.05) + d * 0.6 + V(k * 0.04, 0, 0) }, { { 0, 0.05 }, { 1, 0 } }, fcol, { seg = 5, d = 0.4 })
	end
	return list
end

-- Orrery hilts, shared by both Celestial Orrerys (pick with getgenv().MFOrreryHilt; list in M.orreryHilts).
-- The classic Orrery keeps its own original hilt for 'Classic'.
function M.buildOrreryHilt(want, list, sky, star)
	-- ---------- hilt (pick with getgenv().MFOrreryHilt; see M.orreryHilts) ----------
	local HILTS = {}
	local function add(b) list[#list + 1] = b; return b end
	-- Classic: swept quillons with star points, banded grip, black hole pommel with an accretion disk
	HILTS['Classic'] = function()
		for _, s in ipairs({ 1, -1 }) do
			local arc = { V(0.15, 1.3), V(0.5, 1.18), V(0.82, 1.3), V(0.98, 1.55) }
			if s < 0 then arc = mirrorX(arc) end
			sky:tube(arc, { { 0, 0.07 }, { 1, 0.01 } }, C(22, 18, 64), { seg = 8, d = 0.5, sub = 6 })
			local e = {}
			for i, p in ipairs(arc) do e[i] = p + Vector3.new(0, 0.035, 0.03) end
			star:tube(e, { { 0, 0.016 }, { 1, 0 } }, C(220, 200, 255), { seg = 4, d = 0.5 })
			star:gem(arc[4] + Vector3.new(0, 0.04, 0), 0.05, 0.05, 0.05, C(255, 255, 255))
		end
		sky:tube({ V(0, 1.25), V(0, 0.2), V(0, -1.0) }, 0.11, C(12, 10, 40), { seg = 10, d = 0.85 })
		for yb = -0.8, 1.0, 0.3 do torus(star, V(0, yb, 0), 0.115, 0.01, 16, 4, C(200, 170, 255)) end
		local BH = V(0, -1.25, 0)
		sphere(sky, BH, 0.12, C(2, 2, 6), 8, 10)
		local ring = add(M.newBuilder(Enum.Material.Neon))
		torus(ring, BH, 0.135, 0.008, 28, 4, C(255, 240, 220))
		local disk = add(M.newBuilder(Enum.Material.Neon))
		disk.anim = 'spin'; disk.speed = 3.2; disk.tilt = CFrame.Angles(math.rad(70), 0, math.rad(20))
		for k = 0, 3 do
			torus(disk, BH, 0.17 + k * 0.045, 0.012 - k * 0.002, 32, 4, { { 0, C(255, 250, 220) }, { 0.3, C(255, 170, 60) }, { 0.7, C(255, 90, 40) }, { 1, C(255, 250, 220) } })
		end
	end
	-- Crescent Moon: a big pale crescent cradles the solar system, silver-wrapped violet grip, full moon pommel
	HILTS['Crescent Moon'] = function()
		local moon = add(M.newBuilder(Enum.Material.SmoothPlastic))
		local glow = add(M.newBuilder(Enum.Material.Neon)); glow.transparency = 0.25
		-- the crescent: thick in the middle, horns curling up past the sun
		local arc = {}
		for i = 0, 16 do
			local a = math.rad(-80 + i * 10) -- -80..80 around the bottom
			arc[#arc + 1] = V(math.sin(a) * 0.95, 1.55 - math.cos(a) * 0.42 + (math.abs(math.sin(a)) ^ 3) * 0.35, 0)
		end
		moon:tube(arc, { { 0, 0.012 }, { 0.2, 0.06 }, { 0.5, 0.1 }, { 0.8, 0.06 }, { 1, 0.012 } },
			{ { 0, C(250, 250, 255) }, { 0.5, C(200, 205, 225) }, { 1, C(250, 250, 255) } }, { seg = 10, d = 0.55, sub = 4 })
		local rim = {}
		for i, p in ipairs(arc) do rim[i] = p + Vector3.new(0, -0.07 * math.cos(math.rad(-80 + (i - 1) * 10)), 0.045) end
		glow:tube(rim, { { 0, 0 }, { 0.5, 0.018 }, { 1, 0 } }, C(190, 210, 255), { seg = 4, d = 0.5 })
		-- craters dotted along the crescent
		for _, i in ipairs({ 6, 8, 9, 11, 12 }) do moon:gem(arc[i] + Vector3.new(0, 0, 0.07), 0.025, 0.025, 0.012, C(160, 165, 190)) end
		for _, i in ipairs({ 1, 17 }) do star:gem(arc[i] + Vector3.new(0, 0.05, 0), 0.04, 0.06, 0.04, C(255, 255, 255)) end
		-- grip: deep violet with a silver spiral wrap
		sky:tube({ V(0, 1.2), V(0, 0.2), V(0, -1.0) }, 0.1, C(40, 18, 80), { seg = 10, d = 0.85 })
		local wrap = {}
		for i = 0, 60 do
			local y = 1.1 - i * 0.034; local a = i * 0.55
			wrap[#wrap + 1] = Vector3.new(math.cos(a) * 0.105, y, math.sin(a) * 0.105)
		end
		moon:tube(wrap, 0.012, C(225, 230, 245), { seg = 4, d = 0.5 })
		-- full moon pommel with a halo
		local MP = V(0, -1.28, 0)
		sphere(moon, MP, 0.16, { { 0, C(245, 245, 255) }, { 1, C(170, 175, 200) } }, 9, 12)
		for _, o in ipairs({ { 0.07, 0.05, 0.12 }, { -0.08, -0.03, 0.11 }, { 0.02, -0.09, 0.12 }, { -0.04, 0.09, 0.12 } }) do
			moon:gem(MP + Vector3.new(o[1], o[2], o[3]), 0.03, 0.03, 0.015, C(140, 145, 170))
		end
		local halo = add(M.newBuilder(Enum.Material.Neon)); halo.transparency = 0.55
		halo.anim = 'swell'; halo.speed = 1.4; halo.amp = 0.12
		local from = #halo.verts + 1
		torus(halo, MP, 0.24, 0.012, 32, 4, C(200, 215, 255))
		xform(halo, from, MP, CFrame.Angles(math.rad(90), 0, 0))
	end
	-- Comet Tails: two blazing comets trail down from the guard and hug the grip, quasar pommel with jets
	HILTS['Comet Tails'] = function()
		local tail = add(M.newBuilder(Enum.Material.Neon)); tail.transparency = 0.15
		tail.anim = 'pulse'; tail.speed = 3; tail.amp = 0.03
		for _, s in ipairs({ 1, -1 }) do
			local arc = { V(0.12, 1.32), V(0.55, 1.4), V(0.85, 1.2), V(0.78, 0.7), V(0.48, 0.2), V(0.22, -0.3) }
			if s < 0 then arc = mirrorX(arc) end
			sky:tube(arc, { { 0, 0.065 }, { 0.3, 0.06 }, { 1, 0.008 } }, C(18, 30, 70), { seg = 8, d = 0.5, sub = 6 })
			local e = {}
			for i, p in ipairs(arc) do e[i] = p + Vector3.new(0, 0, 0.045) end
			tail:tube(e, { { 0, 0.04 }, { 0.35, 0.025 }, { 1, 0 } },
				{ { 0, C(255, 255, 255) }, { 0.25, C(140, 240, 255) }, { 0.7, C(60, 140, 255) }, { 1, C(120, 60, 255) } }, { seg = 5, d = 0.5, sub = 4 })
			-- comet head
			star:gem(arc[2] + Vector3.new(0, 0.02, 0.05), 0.09, 0.09, 0.09, C(255, 255, 255))
		end
		-- grip: night blue with glowing teal bands
		sky:tube({ V(0, 1.25), V(0, 0.2), V(0, -1.0) }, 0.105, C(10, 18, 44), { seg = 10, d = 0.85 })
		for yb = -0.85, 1.05, 0.38 do torus(tail, V(0, yb, 0), 0.11, 0.014, 16, 4, C(110, 230, 255)) end
		-- quasar pommel: blinding core, spinning disk, two jets shooting out along the hilt line
		local QP = V(0, -1.25, 0)
		local core = add(M.newBuilder(Enum.Material.Neon))
		core.anim = 'pulse'; core.speed = 5; core.amp = 0.12
		sphere(core, QP, 0.1, { { 0, C(255, 255, 255) }, { 1, C(150, 230, 255) } }, 8, 10)
		local disk = add(M.newBuilder(Enum.Material.Neon)); disk.transparency = 0.2
		disk.anim = 'spin'; disk.speed = 4; disk.tilt = CFrame.Angles(0, 0, math.rad(12))
		for k = 0, 2 do torus(disk, QP, 0.15 + k * 0.05, 0.014 - k * 0.003, 32, 4, { { 0, C(150, 240, 255) }, { 0.5, C(120, 90, 255) }, { 1, C(150, 240, 255) } }) end
		local jet = add(M.newBuilder(Enum.Material.Neon)); jet.transparency = 0.35
		jet.anim = 'swell'; jet.speed = 3.2; jet.amp = 0.2
		jet:tube({ QP, QP - Vector3.new(0, 0.55, 0) }, { { 0, 0.045 }, { 1, 0 } }, { { 0, C(255, 255, 255) }, { 1, C(90, 160, 255) } }, { seg = 6, d = 0.5 })
	end
	-- Astrolabe: a golden armillary of spinning rings around the solar system, gold crossbar, sapphire pommel
	HILTS['Astrolabe'] = function()
		local gold = add(M.newBuilder(Enum.Material.Metal))
		local GOLD = { { 0, C(255, 225, 130) }, { 0.5, C(200, 150, 50) }, { 1, C(255, 225, 130) } }
		local H = V(0, 1.5, 0)
		for k, tl in ipairs({ CFrame.Angles(math.rad(90), 0, 0), CFrame.Angles(math.rad(90), math.rad(60), 0), CFrame.Angles(math.rad(25), 0, math.rad(70)) }) do
			local r = add(M.newBuilder(Enum.Material.Metal))
			r.anim = 'spin'; r.speed = (k % 2 == 0 and -1 or 1) * (0.6 + k * 0.35); r.tilt = tl
			torus(r, H, 1.22 + k * 0.06, 0.018, 64, 4, GOLD)
			-- degree ticks on each ring
			for i = 0, 11 do
				local a = i / 12 * math.pi * 2
				r:gem(H + Vector3.new(math.cos(a) * (1.22 + k * 0.06), 0, math.sin(a) * (1.22 + k * 0.06)), 0.03, 0.03, 0.03, C(255, 240, 180))
			end
		end
		-- crossbar with star-tipped ends and a gold collar under the guard
		gold:tube({ V(-1.05, 1.22), V(-0.4, 1.17), V(0.4, 1.17), V(1.05, 1.22) }, { { 0, 0.03 }, { 0.5, 0.075 }, { 1, 0.03 } }, GOLD, { seg = 8, d = 0.5, sub = 4 })
		for _, s in ipairs({ 1, -1 }) do
			star:gem(V(1.12 * s, 1.24), 0.08, 0.08, 0.04, C(255, 245, 200))
			star:gem(V(1.12 * s, 1.24), 0.03, 0.14, 0.03, C(255, 255, 255))
		end
		torus(gold, V(0, 1.12, 0), 0.13, 0.03, 20, 6, GOLD)
		-- grip: lapis blue with gold wire
		sky:tube({ V(0, 1.1), V(0, 0.2), V(0, -1.0) }, 0.1, C(20, 40, 120), { seg = 10, d = 0.85 })
		local wrap = {}
		for i = 0, 64 do local y = 1.05 - i * 0.031; local a = i * 0.6; wrap[#wrap + 1] = Vector3.new(math.cos(a) * 0.104, y, math.sin(a) * 0.104) end
		gold:tube(wrap, 0.01, C(240, 200, 100), { seg = 4, d = 0.5 })
		torus(gold, V(0, -1.02, 0), 0.12, 0.028, 20, 6, GOLD)
		-- sapphire pommel caged in two small gold rings
		local SP = V(0, -1.27, 0)
		local gem = add(M.newBuilder(Enum.Material.Neon)); gem.anim = 'pulse'; gem.speed = 2; gem.amp = 0.05
		sphere(gem, SP, 0.12, { { 0, C(140, 200, 255) }, { 1, C(30, 70, 220) } }, 8, 10)
		local cage = add(M.newBuilder(Enum.Material.Metal)); cage.anim = 'spin'; cage.speed = 1.8; cage.tilt = CFrame.Angles(0, 0, math.rad(20))
		local f1 = #cage.verts + 1
		torus(cage, SP, 0.15, 0.012, 28, 4, GOLD); xform(cage, f1, SP, CFrame.Angles(math.rad(90), 0, 0))
		local f2 = #cage.verts + 1
		torus(cage, SP, 0.15, 0.012, 28, 4, GOLD); xform(cage, f2, SP, CFrame.Angles(math.rad(90), math.rad(90), 0))
		gold:gem(SP - Vector3.new(0, 0.17, 0), 0.04, 0.08, 0.04, C(255, 225, 130))
	end
	-- Supernova: a starburst of jagged light rays bursting from behind the sun, ember grip, collapsing star pommel
	HILTS['Supernova'] = function()
		local burst = add(M.newBuilder(Enum.Material.Neon))
		burst.anim = 'pulse'; burst.speed = 2.6; burst.amp = 0.07
		local H = V(0, 1.45, -0.03)
		local RAY = { { 0, C(255, 255, 235) }, { 0.35, C(255, 190, 80) }, { 0.75, C(255, 70, 50) }, { 1, C(160, 30, 120) } }
		for i = 0, 13 do
			local a = i / 14 * math.pi * 2 + 0.11
			local len = (i % 2 == 0) and 1.15 or 0.7
			if math.abs(math.cos(a)) > 0.9 and math.sin(a) > 0 then len = 0.45 end -- keep the blade side short
			local d = Vector3.new(math.sin(a), math.cos(a), 0)
			burst:tube({ H + d * 0.15, H + d * (0.15 + len * 0.5) + Vector3.new(d.Y, -d.X, 0) * 0.04, H + d * (0.15 + len) }, { { 0, 0.05 }, { 1, 0 } }, RAY, { seg = 4, d = 0.5 })
		end
		local shell = add(M.newBuilder(Enum.Material.Neon)); shell.transparency = 0.6
		shell.anim = 'swell'; shell.speed = 1.2; shell.amp = 0.3
		local f = #shell.verts + 1
		torus(shell, H, 0.62, 0.02, 48, 4, C(255, 140, 70)); xform(shell, f, H, CFrame.Angles(math.rad(90), 0, 0))
		-- grip: charred black with glowing ember cracks
		sky:tube({ V(0, 1.25), V(0, 0.2), V(0, -1.0) }, 0.105, C(16, 8, 10), { seg = 10, d = 0.85 })
		for yb = -0.9, 1.1, 0.25 do torus(burst, V(0, yb, 0), 0.108, 0.008, 16, 4, C(255, 110 + (yb + 1) * 50, 40)) end
		-- collapsing star pommel: white-hot core inside a pulsing red giant shell, with flare spikes
		local SP = V(0, -1.27, 0)
		local core = add(M.newBuilder(Enum.Material.Neon)); core.anim = 'pulse'; core.speed = 6; core.amp = 0.15
		sphere(core, SP, 0.09, C(255, 255, 240), 8, 10)
		local giant = add(M.newBuilder(Enum.Material.Neon)); giant.transparency = 0.5
		giant.anim = 'swell'; giant.speed = 2; giant.amp = 0.25
		sphere(giant, SP, 0.17, { { 0, C(255, 160, 60) }, { 1, C(220, 40, 60) } }, 8, 10)
		for i = 0, 5 do
			local a = i / 6 * math.pi * 2
			local d = Vector3.new(math.cos(a), math.sin(a) * 0.6 - 0.3, math.sin(a) * 0.5).Unit
			burst:tube({ SP + d * 0.12, SP + d * 0.32 }, { { 0, 0.025 }, { 1, 0 } }, RAY, { seg = 4, d = 0.5 })
		end
	end
	-- Eclipse: a black moon covering a blazing gold corona behind the guard, diamond-ring flare, eclipse pommel
	HILTS['Eclipse'] = function()
		local H = V(0, 1.45, -0.06)
		local corona = add(M.newBuilder(Enum.Material.Neon)); corona.anim = 'pulse'; corona.speed = 1.8; corona.amp = 0.05
		local f = #corona.verts + 1
		torus(corona, H, 0.62, 0.09, 48, 6, { { 0, C(255, 250, 220) }, { 0.5, C(255, 190, 70) }, { 1, C(255, 250, 220) } })
		xform(corona, f, H, CFrame.Angles(math.rad(90), 0, 0))
		local glow = add(M.newBuilder(Enum.Material.Neon)); glow.transparency = 0.6; glow.anim = 'swell'; glow.speed = 1.2; glow.amp = 0.15
		f = #glow.verts + 1
		torus(glow, H, 0.8, 0.12, 48, 6, C(255, 160, 60))
		xform(glow, f, H, CFrame.Angles(math.rad(90), 0, 0))
		-- streamers flaring out of the corona
		for i = 0, 11 do
			local a = i / 12 * math.pi * 2 + 0.13
			local d = Vector3.new(math.sin(a), math.cos(a), 0)
			local len = (i % 3 == 0) and 0.55 or 0.3
			corona:tube({ H + d * 0.68, H + d * (0.68 + len * 0.6) + Vector3.new(d.Y, -d.X, 0) * 0.05, H + d * (0.68 + len) }, { { 0, 0.035 }, { 1, 0 } }, { { 0, C(255, 230, 150) }, { 1, C(255, 120, 40) } }, { seg = 4, d = 0.5 })
		end
		-- the black moon (a fat torus reads as a solid disc)
		local disc = add(M.newBuilder(Enum.Material.SmoothPlastic))
		f = #disc.verts + 1
		torus(disc, H + V(0, 0, 0.05), 0.28, 0.28, 32, 8, C(4, 4, 8))
		xform(disc, f, H + V(0, 0, 0.05), CFrame.Angles(math.rad(90), 0, 0))
		-- diamond ring flare at the edge
		star:gem(H + V(0.48, 0.32, 0.1), 0.12, 0.12, 0.05, C(255, 255, 255))
		star:gem(H + V(0.48, 0.32, 0.1), 0.03, 0.34, 0.03, C(255, 255, 255))
		star:gem(H + V(0.48, 0.32, 0.1), 0.34, 0.03, 0.03, C(255, 255, 255))
		-- grip: black with gold rings
		sky:tube({ V(0, 1.2), V(0, 0.2), V(0, -1.0) }, 0.105, C(8, 8, 12), { seg = 10, d = 0.85 })
		for yb = -0.85, 1.05, 0.38 do torus(corona, V(0, yb, 0), 0.11, 0.014, 16, 4, C(255, 200, 90)) end
		-- eclipse pommel: black ball inside a gold halo
		local EP = V(0, -1.27, 0)
		sphere(sky, EP, 0.12, C(4, 4, 8), 8, 10)
		f = #corona.verts + 1
		torus(corona, EP, 0.15, 0.03, 28, 6, C(255, 220, 140))
		xform(corona, f, EP, CFrame.Angles(math.rad(90), 0, 0))
	end
	-- Nebula Bloom: glowing petals of pink and teal gas open around the guard, vine-wrapped grip, bud pommel
	HILTS['Nebula Bloom'] = function()
		local H = V(0, 1.4, 0)
		local petals = add(M.newBuilder(Enum.Material.Neon)); petals.transparency = 0.35
		petals.anim = 'swell'; petals.speed = 1.5; petals.amp = 0.08
		local PET = { { 0, C(255, 230, 255) }, { 0.4, C(255, 90, 200) }, { 0.8, C(80, 200, 255) }, { 1, C(40, 120, 255) } }
		for i = 0, 7 do
			local a = i / 8 * math.pi * 2 + math.pi / 8
			local d = Vector3.new(math.sin(a), math.cos(a) * 0.75 - 0.15, 0).Unit
			local side = Vector3.new(d.Y, -d.X, 0)
			local len = (i % 2 == 0) and 0.95 or 0.7
			petals:tube({ H + d * 0.1, H + d * len * 0.45 + side * 0.12 + V(0, 0, 0.05), H + d * len * 0.8 + side * 0.06, H + d * len }, { { 0, 0.03 }, { 0.45, 0.13 }, { 1, 0 } }, PET, { seg = 6, d = 0.35, sub = 4 })
		end
		local core = add(M.newBuilder(Enum.Material.Neon)); core.anim = 'pulse'; core.speed = 2.4; core.amp = 0.1
		for i = 0, 5 do
			local a = i / 6 * math.pi * 2
			core:gem(H + V(math.cos(a) * 0.12, math.sin(a) * 0.12, 0.08), 0.03, 0.03, 0.03, C(255, 255, 200))
		end
		-- grip with a glowing vine spiral and little leaves
		sky:tube({ V(0, 1.2), V(0, 0.2), V(0, -1.0) }, 0.1, C(18, 30, 40), { seg = 10, d = 0.85 })
		local vine = {}
		for i = 0, 50 do local y = 1.1 - i * 0.04; local a = i * 0.45; vine[#vine + 1] = Vector3.new(math.cos(a) * 0.11, y, math.sin(a) * 0.11) end
		petals:tube(vine, 0.014, C(110, 255, 190), { seg = 4, d = 0.5 })
		for i = 5, 50, 9 do petals:gem(vine[i] * Vector3.new(1.35, 1, 1.35), 0.05, 0.025, 0.02, C(130, 255, 200)) end
		-- flower-bud pommel
		local BP = V(0, -1.25, 0)
		local bud = add(M.newBuilder(Enum.Material.Neon)); bud.anim = 'pulse'; bud.speed = 1.6; bud.amp = 0.1
		sphere(bud, BP, 0.1, { { 0, C(255, 220, 250) }, { 1, C(255, 80, 190) } }, 8, 10)
		for i = 0, 4 do
			local a = i / 5 * math.pi * 2
			petals:tube({ BP + V(0, 0.05), BP + V(math.cos(a) * 0.16, -0.08, math.sin(a) * 0.16), BP + V(math.cos(a) * 0.1, -0.22, math.sin(a) * 0.1) }, { { 0, 0.02 }, { 0.5, 0.05 }, { 1, 0 } }, PET, { seg = 5, d = 0.5 })
		end
	end
	-- Ringed Giant: the crossguard IS a planet's ring, a huge tilted band of rings around a gas giant guard
	HILTS['Ringed Giant'] = function()
		local H = V(0, 1.42, 0)
		local giant = add(M.newBuilder(Enum.Material.SmoothPlastic))
		sphere(giant, H, 0.3, { { 0, C(240, 210, 160) }, { 0.25, C(200, 150, 100) }, { 0.5, C(245, 215, 165) }, { 0.75, C(185, 125, 80) }, { 1, C(235, 195, 145) } }, 10, 14)
		for k, spec in ipairs({ { 0.5, 0.035, C(250, 230, 190) }, { 0.62, 0.05, C(215, 180, 130) }, { 0.78, 0.04, C(245, 225, 185) }, { 0.95, 0.06, C(200, 165, 120) }, { 1.12, 0.03, C(240, 220, 180) } }) do
			local r = add(M.newBuilder(Enum.Material.SmoothPlastic))
			r.anim = 'spin'; r.speed = 0.5 + k * 0.15; r.tilt = CFrame.Angles(math.rad(76), 0, math.rad(-12))
			torus(r, H, spec[1], spec[2], 64, 4, spec[3])
			-- little ice chunks riding the outer rings
			if k >= 3 then for i = 0, 9 do local a = i / 10 * math.pi * 2 + k; r:gem(H + V(math.cos(a) * spec[1], 0, math.sin(a) * spec[1]), 0.025, 0.02, 0.025, C(255, 250, 240)) end end
		end
		local moon = add(M.newBuilder(Enum.Material.SmoothPlastic))
		moon.anim = 'orbit'; moon.axis = H; moon.tilt = CFrame.Angles(math.rad(70), 0, math.rad(30)); moon.speed = 1.6
		sphere(moon, H + V(1.3, 0, 0), 0.06, C(220, 225, 235), 6, 8)
		-- grip: banded like the giant
		sky:tube({ V(0, 1.15), V(0, 0.2), V(0, -1.0) }, 0.105, C(120, 80, 50), { seg = 10, d = 0.85 })
		for yb = -0.9, 1.05, 0.15 do torus(giant, V(0, yb, 0), 0.108, 0.02, 16, 4, (math.floor(yb * 10) % 3 == 0) and C(240, 210, 160) or C(170, 115, 75)) end
		-- tiny ringed planet pommel
		local RP = V(0, -1.25, 0)
		sphere(giant, RP, 0.11, { { 0, C(240, 210, 160) }, { 1, C(190, 130, 85) } }, 8, 10)
		local pr = add(M.newBuilder(Enum.Material.SmoothPlastic)); pr.anim = 'spin'; pr.speed = 1.2; pr.tilt = CFrame.Angles(math.rad(70), 0, math.rad(15))
		torus(pr, RP, 0.2, 0.02, 32, 4, C(245, 225, 185))
	end
	-- Star Crown: a crown of seven silver star-spikes rising around the sun, silver grip, five-point star pommel
	HILTS['Star Crown'] = function()
		local H = V(0, 1.4, 0)
		local silver = add(M.newBuilder(Enum.Material.Metal))
		local SIL = { { 0, C(250, 250, 255) }, { 0.5, C(170, 180, 205) }, { 1, C(250, 250, 255) } }
		-- crown band under the sun
		silver:tube({ V(-0.75, 1.18), V(-0.35, 1.08), V(0.35, 1.08), V(0.75, 1.18) }, { { 0, 0.04 }, { 0.5, 0.07 }, { 1, 0.04 } }, SIL, { seg = 8, d = 0.5, sub = 4 })
		for i = -3, 3 do
			local x = i * 0.24
			local base = V(x, 1.1 + math.abs(i) * 0.02, 0)
			local tipP = base + V(x * 0.35, 0.55 - math.abs(i) * 0.07, 0)
			silver:tube({ base, base:Lerp(tipP, 0.6), tipP }, { { 0, 0.05 }, { 1, 0 } }, SIL, { seg = 6, d = 0.5 })
			star:gem(tipP + V(0, 0.05, 0), 0.06, 0.06, 0.06, (i % 2 == 0) and C(255, 255, 255) or C(170, 200, 255))
		end
		-- a sapphire set in the band
		local gemB = add(M.newBuilder(Enum.Material.Neon)); gemB.anim = 'pulse'; gemB.speed = 2.2; gemB.amp = 0.06
		gemB:gem(V(0, 1.1, 0.07), 0.09, 0.12, 0.05, C(80, 150, 255))
		-- grip: midnight with silver wire
		sky:tube({ V(0, 1.06), V(0, 0.2), V(0, -1.0) }, 0.1, C(14, 16, 50), { seg = 10, d = 0.85 })
		local wrap = {}
		for i = 0, 62 do local y = 1.0 - i * 0.031; local a = -i * 0.6; wrap[#wrap + 1] = Vector3.new(math.cos(a) * 0.104, y, math.sin(a) * 0.104) end
		silver:tube(wrap, 0.01, C(220, 225, 240), { seg = 4, d = 0.5 })
		-- five-point star pommel, spinning
		local SP = V(0, -1.3, 0)
		local sp = add(M.newBuilder(Enum.Material.Neon)); sp.anim = 'spin'; sp.speed = 1.6; sp.tilt = CFrame.Angles(0, 0, 0)
		for i = 0, 4 do
			local a = i / 5 * math.pi * 2 + math.pi / 2
			local d = Vector3.new(math.cos(a), math.sin(a), 0)
			sp:tube({ SP, SP + d * 0.22 }, { { 0, 0.07 }, { 1, 0 } }, { { 0, C(255, 255, 255) }, { 1, C(170, 200, 255) } }, { seg = 4, d = 0.5 })
		end
		sp:gem(SP, 0.07, 0.07, 0.07, C(255, 255, 255))
	end
	-- Void Wings: two angular dark crystal wings with violet-glowing edges, void crystal pommel
	HILTS['Void Wings'] = function()
		local crystal = add(M.newBuilder(Enum.Material.SmoothPlastic))
		local edge = add(M.newBuilder(Enum.Material.Neon)); edge.anim = 'pulse'; edge.speed = 2.6; edge.amp = 0.04
		local VOID = { { 0, C(90, 40, 150) }, { 0.6, C(50, 20, 95) }, { 1, C(130, 60, 220) } }
		for _, s in ipairs({ 1, -1 }) do
			-- three feather blades per wing, swept up and out
			for k, spec in ipairs({ { 1.25, 0.62, 0.15 }, { 1.05, 0.28, 0.13 }, { 0.8, -0.02, 0.11 } }) do
				local base = V(0.12 * s, 1.25 - k * 0.04)
				local tipP = V(spec[1] * s, 1.25 + spec[2])
				local mid = base:Lerp(tipP, 0.5) + V(0, -0.12, 0)
				crystal:tube({ base, mid, tipP }, { { 0, spec[3] * 0.6 }, { 0.5, spec[3] }, { 1, 0 } }, VOID, { seg = 4, d = 0.3, sub = 4 })
				edge:tube({ base + V(0, spec[3] * 0.8, 0.02), mid + V(0, spec[3] * 0.75, 0.02), tipP }, { { 0, 0.025 }, { 1, 0 } }, { { 0, C(200, 120, 255) }, { 1, C(255, 200, 255) } }, { seg = 4, d = 0.5, sub = 3 })
			end
		end
		-- void eye at the centre of the guard
		local eye = add(M.newBuilder(Enum.Material.Neon)); eye.anim = 'swell'; eye.speed = 2; eye.amp = 0.15
		sphere(eye, V(0, 1.25, 0.06), 0.07, { { 0, C(255, 220, 255) }, { 1, C(160, 60, 255) } }, 7, 9)
		-- grip: obsidian with violet seams
		sky:tube({ V(0, 1.18), V(0, 0.2), V(0, -1.0) }, 0.105, C(14, 8, 24), { seg = 6, d = 0.85 })
		for yb = -0.85, 1.05, 0.3 do torus(edge, V(0, yb, 0), 0.11, 0.01, 6, 3, C(190, 110, 255)) end
		-- void crystal pommel: a dark gem point with glowing shards orbiting
		local VP = V(0, -1.22, 0)
		crystal:gem(VP - V(0, 0.12, 0), 0.13, 0.3, 0.13, C(30, 14, 50))
		local shards = add(M.newBuilder(Enum.Material.Neon)); shards.anim = 'spin'; shards.speed = 2.4; shards.tilt = CFrame.Angles(math.rad(15), 0, 0)
		for i = 0, 3 do
			local a = i / 4 * math.pi * 2
			shards:gem(VP + V(math.cos(a) * 0.24, -0.12, math.sin(a) * 0.24), 0.035, 0.08, 0.035, C(210, 140, 255))
		end
	end
	-- ===== sculpted hilts (solid lofted shapes, not wire) =====
	-- bar: a solid hexagonal bar lofted through `pts` (curving in the XY plane, Z = depth);
	-- hs/ds: half-height / half-depth per point (number or list), cols: Color3 or list
	local function pick(v, i) return type(v) == 'table' and v[i] or v end
	local function bar(b, pts, hs, ds, cols)
		local rings, cc = {}, {}
		for i, p in ipairs(pts) do
			local a, c = pts[math.max(1, i - 1)], pts[math.min(#pts, i + 1)]
			local t = (c - a); t = Vector3.new(t.X, t.Y, 0); t = t.Magnitude > 1e-4 and t.Unit or Vector3.xAxis
			local n = Vector3.new(-t.Y, t.X, 0)
			local h, d = pick(hs, i), pick(ds, i)
			local z = Vector3.zAxis
			rings[i] = { p + n * h, p + n * h * 0.45 + z * d, p - n * h * 0.45 + z * d, p - n * h, p - n * h * 0.45 - z * d, p + n * h * 0.45 - z * d }
			cc[i] = typeof(cols) == 'Color3' and cols or cols[i]
		end
		b:loft(rings, cc, true, true)
	end
	-- arc of points (for curved pieces): from a to b bulging by `bend` (perpendicular in XY)
	local function arcPts(a, b2, bend, n)
		local o, mid = {}, (a + b2) / 2
		local d = (b2 - a); local perp = Vector3.new(-d.Y, d.X, 0).Unit
		local ctrl = mid + perp * bend
		for i = 0, n do local t = i / n; o[#o + 1] = a:Lerp(ctrl, t):Lerp(ctrl:Lerp(b2, t), t) end
		return o
	end
	local function shade(c1, c2, n) local o = {} for i = 1, n do o[i] = c1:Lerp(c2, (i - 1) / math.max(1, n - 1)) end return o end
	local function wrapGrip(top, bot, r, base, lineCol, metalB)
		sky:tube({ V(0, top), V(0, (top + bot) / 2), V(0, bot) }, r, base, { seg = 12, d = 0.9 })
		-- diamond leather wrap: two counter spirals
		for _, dir in ipairs({ 1, -1 }) do
			local w = {}
			for i = 0, 70 do local y = top - 0.04 - i * (top - bot - 0.08) / 70; local a = dir * i * 0.42; w[#w + 1] = Vector3.new(math.cos(a) * (r + 0.004), y, math.sin(a) * (r + 0.004)) end
			metalB:tube(w, 0.011, lineCol, { seg = 4, d = 0.6 })
		end
	end

	-- Royal Cross: a heavy knightly crossguard with fleur-de-lis ends, sapphire langet, leather grip, wheel pommel
	HILTS['Royal Cross'] = function()
		local gold = add(M.newBuilder(Enum.Material.Metal))
		local GL, GD = C(255, 215, 120), C(170, 120, 40)
		-- the crossguard: thick in the middle, tapering, then flaring out at the ends
		local pts, hs, ds, cs = {}, {}, {}, {}
		for i = 0, 24 do
			local x = -1.0 + i / 24 * 2
			local ax = math.abs(x)
			pts[#pts + 1] = V(x, 1.26 + ax * ax * 0.06)
			hs[#hs + 1] = 0.085 - ax * 0.04 + math.max(0, ax - 0.82) * 0.35
			ds[#ds + 1] = 0.07 - ax * 0.025
			cs[#cs + 1] = GL:Lerp(GD, ax)
		end
		bar(gold, pts, hs, ds, cs)
		-- fleur-de-lis ends: a centre spike and two curled petals
		for _, s in ipairs({ 1, -1 }) do
			local e = V(1.02 * s, 1.32)
			bar(gold, { e, e + V(0.1 * s, 0.02), e + V(0.2 * s, 0) }, { 0.035, 0.03, 0.0 }, { 0.03, 0.025, 0.0 }, GL)
			for _, k in ipairs({ 1, -1 }) do
				bar(gold, arcPts(e, e + V(0.08 * s, 0.14 * k), 0.06 * s * k, 6), { 0.03, 0.03, 0.028, 0.025, 0.02, 0.015, 0.0 }, 0.022, GL)
			end
			star:gem(e + V(0.02 * s, 0, 0.06), 0.035, 0.035, 0.02, C(160, 200, 255))
		end
		-- langet: a pointed plate running up onto the blade, with a sapphire
		bar(gold, { V(0, 1.2), V(0, 1.42), V(0, 1.62) }, { 0.13, 0.11, 0.0 }, { 0.06, 0.05, 0.02 }, { GD, GL, GL })
		local gemB = add(M.newBuilder(Enum.Material.Neon)); gemB.anim = 'pulse'; gemB.speed = 2; gemB.amp = 0.05
		gemB:gem(V(0, 1.36, 0.06), 0.06, 0.09, 0.03, C(70, 140, 255))
		gemB:gem(V(0, 1.36, -0.06), 0.06, 0.09, 0.03, C(70, 140, 255))
		-- grip: dark leather with a diamond wrap, gold ferrules
		wrapGrip(1.18, -0.92, 0.1, C(30, 22, 45), C(90, 70, 130), gold)
		torus(gold, V(0, 1.15, 0), 0.115, 0.03, 20, 6, GL)
		torus(gold, V(0, -0.95, 0), 0.115, 0.03, 20, 6, GL)
		-- wheel pommel: a fat gold disc with a star sapphire in the middle
		local WP = V(0, -1.2, 0)
		local f = #gold.verts + 1
		torus(gold, WP, 0.12, 0.07, 28, 10, { { 0, GL }, { 0.5, GD }, { 1, GL } })
		xform(gold, f, WP, CFrame.Angles(math.rad(90), 0, 0))
		gemB:gem(WP + V(0, 0, 0.06), 0.06, 0.06, 0.03, C(90, 160, 255))
		gemB:gem(WP + V(0, 0, -0.06), 0.06, 0.06, 0.03, C(90, 160, 255))
		gold:gem(WP - V(0, 0.22, 0), 0.05, 0.07, 0.05, GL)
	end

	-- Swept Starhilt: a true rapier swept hilt in silver: knuckle bow, side rings, counter-guards and
	-- quillons with star-tipped ends, wire grip and a pear pommel
	HILTS['Swept Starhilt'] = function()
		local sil = add(M.newBuilder(Enum.Material.Metal))
		local SL, SD = C(235, 240, 255), C(140, 150, 180)
		local r = 0.028
		-- straight quillons, slightly drooping, with ball + star ends
		bar(sil, { V(-0.9, 1.22), V(-0.45, 1.27), V(0, 1.28), V(0.45, 1.27), V(0.9, 1.22) }, { 0.035, 0.045, 0.06, 0.045, 0.035 }, { 0.035, 0.045, 0.06, 0.045, 0.035 }, { SD, SL, SL, SL, SD })
		for _, s in ipairs({ 1, -1 }) do
			sphere(sil, V(0.93 * s, 1.22, 0), 0.065, SL, 7, 9)
			star:gem(V(0.93 * s, 1.22, 0), 0.03, 0.14, 0.03, C(255, 255, 255))
		end
		-- knuckle bow: from the front of the guard, swinging out toward +Z and down to the pommel
		local bow = {}
		for i = 0, 20 do
			local t = i / 20
			local y = 1.25 - t * 2.42
			local z = math.sin(t * math.pi) * 0.42 + t * 0.02
			bow[#bow + 1] = Vector3.new(0, y, z)
		end
		sil:tube(bow, { { 0, r * 1.3 }, { 0.5, r }, { 1, r * 1.2 } }, { { 0, SL }, { 0.5, SD }, { 1, SL } }, { seg = 8, d = 1, sub = 2 })
		-- counter-guards: swept bars from each quillon down and out to the knuckle bow
		for _, s in ipairs({ 1, -1 }) do
			local sw = {}
			for i = 0, 14 do
				local t = i / 14
				sw[#sw + 1] = Vector3.new(0.5 * s * (1 - t) + math.sin(t * math.pi) * 0.12 * s, 1.26 - t * 1.0, bow[math.floor(t * 8) + 1].Z * t + math.sin(t * math.pi) * 0.08)
			end
			sil:tube(sw, r * 0.85, SL, { seg = 6, d = 1, sub = 2 })
			-- side ring: a horizontal loop jutting out from each face of the guard
			torus(sil, V(0, 1.3, 0.2 * s), 0.17, 0.022, 28, 6, SL)
			star:gem(V(0, 1.3, 0.37 * s), 0.035, 0.035, 0.035, C(255, 255, 255))
		end
		-- star studs where the bars meet
		for _, p in ipairs({ V(0, 1.28, 0.08), bow[11] + V(0, 0, 0.03), bow[6] + V(0, 0, 0.03), bow[16] + V(0, 0, 0.03) }) do star:gem(p, 0.04, 0.04, 0.04, C(200, 220, 255)) end
		-- wire-wrapped grip
		sky:tube({ V(0, 1.2), V(0, 0.1), V(0, -0.95) }, 0.085, C(20, 22, 50), { seg = 12, d = 0.9 })
		local w = {}
		for i = 0, 80 do local y = 1.15 - i * 0.026; local a = i * 0.8; w[#w + 1] = Vector3.new(math.cos(a) * 0.09, y, math.sin(a) * 0.09) end
		sil:tube(w, 0.009, SL, { seg = 4, d = 0.6 })
		-- pear pommel
		local PP = V(0, -1.13, 0)
		sil:tube({ PP + V(0, 0.12), PP, PP - V(0, 0.12), PP - V(0, 0.2) }, { { 0, 0.05 }, { 0.35, 0.12 }, { 0.75, 0.09 }, { 1, 0 } }, { { 0, SL }, { 0.5, SD }, { 1, SL } }, { seg = 12, d = 1, sub = 3 })
		star:gem(PP - V(0, 0.24, 0), 0.03, 0.06, 0.03, C(255, 255, 255))
	end

	-- Archangel: two great layered wings of white-gold feathers spread from the guard, gold halo behind,
	-- white grip with gold wire, teardrop crystal pommel
	HILTS['Archangel'] = function()
		local feath = add(M.newBuilder(Enum.Material.SmoothPlastic))
		local gold = add(M.newBuilder(Enum.Material.Metal))
		local GL = C(255, 220, 130)
		for _, s in ipairs({ 1, -1 }) do
			-- three rows of feathers, longest at the back, fanning from flat to raised
			for row, spec in ipairs({ { 9, 1.15, 0.06, -0.04 }, { 8, 0.82, 0.075, 0.0 }, { 6, 0.5, 0.085, 0.04 } }) do
				local n, L, w, z = spec[1], spec[2], spec[3], spec[4]
				for i = 1, n do
					local a = math.rad(-12 + (i - 1) / (n - 1) * 72) -- fan from slightly down to steeply up
					local root = V(0.1 * s, 1.27 + (i - 1) * 0.012, z)
					local dir = Vector3.new(math.cos(a) * s, math.sin(a), 0)
					local len = L * (0.75 + 0.25 * math.sin((i - 1) / (n - 1) * math.pi))
					local side = Vector3.new(-dir.Y, dir.X, 0) * s
					local tipP = root + dir * len + side * -0.05
					bar(feath, { root, root + dir * len * 0.35 + side * 0.01, root + dir * len * 0.75, tipP },
						{ w * 0.4, w, w * 0.8, 0 }, { 0.012, 0.016, 0.012, 0.004 },
						{ C(250, 250, 255), C(245, 245, 255), C(255, 240, 200), GL })
				end
			end
		end
		-- gold arm of each wing
		for _, s in ipairs({ 1, -1 }) do bar(gold, arcPts(V(0.08 * s, 1.26), V(0.75 * s, 1.5), 0.08 * s, 8), { 0.045, 0.045, 0.04, 0.038, 0.034, 0.03, 0.025, 0.018, 0.01 }, 0.03, GL) end
		-- halo behind the guard
		local halo = add(M.newBuilder(Enum.Material.Neon)); halo.anim = 'pulse'; halo.speed = 1.6; halo.amp = 0.04
		local f = #halo.verts + 1
		torus(halo, V(0, 1.5, -0.12), 0.5, 0.025, 48, 6, C(255, 235, 170))
		xform(halo, f, V(0, 1.5, -0.12), CFrame.Angles(math.rad(90), 0, 0))
		-- white grip, gold wire
		sky:tube({ V(0, 1.2), V(0, 0.1), V(0, -0.95) }, 0.095, C(235, 235, 245), { seg = 12, d = 0.9 })
		local w = {}
		for i = 0, 60 do local y = 1.12 - i * 0.034; local a = i * 0.55; w[#w + 1] = Vector3.new(math.cos(a) * 0.098, y, math.sin(a) * 0.098) end
		gold:tube(w, 0.012, GL, { seg = 4, d = 0.6 })
		torus(gold, V(0, -0.97, 0), 0.11, 0.03, 20, 6, GL)
		-- teardrop crystal pommel
		local cr = add(M.newBuilder(Enum.Material.Neon)); cr.anim = 'pulse'; cr.speed = 2; cr.amp = 0.06
		cr:tube({ V(0, -1.0), V(0, -1.12), V(0, -1.26), V(0, -1.38) }, { { 0, 0.04 }, { 0.4, 0.1 }, { 0.8, 0.07 }, { 1, 0 } }, { { 0, C(255, 250, 230) }, { 1, C(255, 210, 120) } }, { seg = 8, d = 1, sub = 3 })
	end

	-- Night Dragon: the crossguard is two obsidian dragon heads roaring outward with glowing eyes and swept
	-- horns; scaled grip; a dragon claw clutching a glowing star orb as the pommel
	HILTS['Night Dragon'] = function()
		local obs = add(M.newBuilder(Enum.Material.SmoothPlastic))
		local glow = add(M.newBuilder(Enum.Material.Neon)); glow.anim = 'pulse'; glow.speed = 2.4; glow.amp = 0.05
		local OB, OL = C(52, 42, 105), C(125, 100, 215)
		-- central collar
		bar(obs, { V(-0.25, 1.26), V(0, 1.24), V(0.25, 1.26) }, 0.1, 0.085, { OL, OB, OL })
		for _, s in ipairs({ 1, -1 }) do
			-- neck into head (upper jaw) along +X
			local neck = { V(0.22 * s, 1.26), V(0.42 * s, 1.3), V(0.6 * s, 1.36), V(0.78 * s, 1.37), V(0.98 * s, 1.33), V(1.12 * s, 1.3) }
			bar(obs, neck, { 0.11, 0.1, 0.12, 0.13, 0.085, 0.0 }, { 0.09, 0.085, 0.095, 0.1, 0.065, 0.02 }, { OB, OB, OL, OL, OB, OB })
			-- lower jaw hanging open
			bar(obs, { V(0.74 * s, 1.29), V(0.9 * s, 1.2), V(1.07 * s, 1.15) }, { 0.06, 0.05, 0.0 }, { 0.07, 0.06, 0.02 }, OB)
			-- fangs
			for _, fx in ipairs({ 0.93, 1.02 }) do obs:gem(V(fx * s, 1.27, 0.03), 0.012, 0.04, 0.012, C(240, 235, 255)); obs:gem(V(fx * s, 1.27, -0.03), 0.012, 0.04, 0.012, C(240, 235, 255)) end
			-- breath glow between the jaws
			glow:gem(V(1.06 * s, 1.24, 0), 0.1, 0.05, 0.04, C(170, 140, 255))
			-- glowing eyes
			glow:gem(V(0.82 * s, 1.41, 0.06), 0.03, 0.018, 0.012, C(120, 230, 255))
			glow:gem(V(0.82 * s, 1.41, -0.06), 0.03, 0.018, 0.012, C(120, 230, 255))
			-- swept horns, two per head
			for _, k in ipairs({ 1, -1 }) do
				local hb = V(0.7 * s, 1.43, 0.04 * k)
				local hp = {}
				for i = 0, 8 do local t = i / 8; hp[#hp + 1] = hb + Vector3.new(-0.28 * s * t, 0.12 * t + 0.1 * t * t, 0.07 * k * t) end
				obs:tube(hp, { { 0, 0.03 }, { 1, 0 } }, { { 0, OL }, { 1, C(200, 190, 230) } }, { seg = 6, d = 1, sub = 2 })
			end
			-- spine ridge along the neck
			for i = 2, 4 do obs:gem(neck[i] + V(0, 0.1, 0), 0.02, 0.06, 0.012, OL) end
		end
		-- scaled grip: staggered rows of small plates
		sky:tube({ V(0, 1.18), V(0, 0.1), V(0, -0.95) }, 0.095, OB, { seg = 12, d = 0.9 })
		for row = 0, 13 do
			local y = 1.1 - row * 0.145
			for k = 0, 7 do
				local a = (k + (row % 2) * 0.5) / 8 * math.pi * 2
				obs:gem(Vector3.new(math.cos(a) * 0.1, y, math.sin(a) * 0.1), 0.035, 0.05, 0.035, (row % 2 == 0) and OL or C(45, 34, 85))
			end
		end
		-- claw pommel gripping a star orb
		local CP = V(0, -1.22, 0)
		local orb = add(M.newBuilder(Enum.Material.Neon)); orb.anim = 'pulse'; orb.speed = 3; orb.amp = 0.08
		sphere(orb, CP, 0.1, { { 0, C(255, 255, 255) }, { 1, C(140, 110, 255) } }, 8, 10)
		bar(obs, { V(0, -0.95), V(0, -1.05), V(0, -1.12) }, { 0.08, 0.1, 0.07 }, { 0.08, 0.1, 0.07 }, OB)
		for k = 0, 3 do
			local a = k / 4 * math.pi * 2 + math.pi / 4
			local d = Vector3.new(math.cos(a), 0, math.sin(a))
			local tal = {}
			for i = 0, 8 do local t = i / 8; tal[#tal + 1] = CP + V(0, 0.12) + d * (0.06 + math.sin(t * math.pi * 0.9) * 0.12) - V(0, t * 0.26) end
			obs:tube(tal, { { 0, 0.03 }, { 1, 0 } }, { { 0, OB }, { 1, C(220, 215, 240) } }, { seg = 6, d = 1, sub = 2 })
		end
	end

	-- Meteorite: the guard is a jagged chunk of star-iron cracked open with glowing violet and teal veins,
	-- forged iron grip with rivets, a smouldering meteor pommel
	HILTS['Meteorite'] = function()
		local rock = add(M.newBuilder(Enum.Material.Slate))
		local vein = add(M.newBuilder(Enum.Material.Neon)); vein.anim = 'pulse'; vein.speed = 1.8; vein.amp = 0.04
		local R0, R1 = C(85, 78, 100), C(140, 128, 155)
		local rnd = Random.new(7)
		-- a jagged mass of overlapping rock facets along the guard
		for i = 1, 26 do
			local x = rnd:NextNumber(-0.85, 0.85)
			local ax = math.abs(x)
			local sz = (0.3 - ax * 0.18) * rnd:NextNumber(0.85, 1.3)
			rock:gem(V(x, 1.27 + rnd:NextNumber(-0.05, 0.08), rnd:NextNumber(-0.03, 0.03)), sz, sz * rnd:NextNumber(0.7, 1.1), sz * 0.75, R0:Lerp(R1, rnd:NextNumber()))
		end
		for _, s in ipairs({ 1, -1 }) do rock:gem(V(0.95 * s, 1.33, 0), 0.07, 0.16, 0.06, R1) end
		-- glowing veins on both faces
		for _, zf in ipairs({ 1, -1 }) do
			for k = 1, 6 do
				local pts, x = {}, rnd:NextNumber(-0.7, 0.7)
				for i = 0, 5 do x = x + rnd:NextNumber(-0.12, 0.12); pts[#pts + 1] = V(math.clamp(x, -0.9, 0.9), 1.16 + i * 0.045, 0.14 * zf) end
				vein:tube(pts, 0.02, (k % 2 == 0) and C(170, 110, 255) or C(90, 230, 255), { seg = 4, d = 0.6 })
			end
		end
		-- glowing core showing through the middle
		local core = add(M.newBuilder(Enum.Material.Neon)); core.anim = 'swell'; core.speed = 1.6; core.amp = 0.12
		core:gem(V(0, 1.3, 0.08), 0.1, 0.08, 0.03, C(200, 160, 255)); core:gem(V(0, 1.3, -0.08), 0.1, 0.08, 0.03, C(200, 160, 255))
		-- forged iron grip with bands and rivets
		local iron = add(M.newBuilder(Enum.Material.Metal))
		sky:tube({ V(0, 1.15), V(0, 0.1), V(0, -0.95) }, 0.1, C(34, 32, 40), { seg = 8, d = 0.9 })
		for yb = -0.85, 1.05, 0.38 do
			torus(iron, V(0, yb, 0), 0.108, 0.025, 8, 4, C(95, 92, 105))
			for k = 0, 3 do local a = k / 4 * math.pi * 2; iron:gem(Vector3.new(math.cos(a) * 0.13, yb, math.sin(a) * 0.13), 0.02, 0.02, 0.02, C(150, 145, 160)) end
		end
		-- meteor pommel: rock shell with a burning core and an ember tail
		local MP = V(0, -1.2, 0)
		for i = 1, 8 do local o = Vector3.new(rnd:NextNumber(-1, 1), rnd:NextNumber(-1, 1), rnd:NextNumber(-1, 1)).Unit * 0.08; rock:gem(MP + o, 0.1, 0.1, 0.1, R0:Lerp(R1, rnd:NextNumber())) end
		core:gem(MP + V(0, 0, 0.11), 0.05, 0.05, 0.02, C(255, 150, 90)); core:gem(MP + V(0, 0, -0.11), 0.05, 0.05, 0.02, C(255, 150, 90))
	end

	-- Gothic Spire: a cathedral of dark silver: pointed arch over the sun, twin spires on the quillons,
	-- a rose window behind, ribbed grip, a downward spire pommel
	HILTS['Gothic Spire'] = function()
		local st = add(M.newBuilder(Enum.Material.Metal))
		local SL, SD = C(200, 205, 225), C(90, 95, 120)
		-- quillons: flat bars that rise into spires
		for _, s in ipairs({ 1, -1 }) do
			bar(st, { V(0.1 * s, 1.24), V(0.45 * s, 1.24), V(0.75 * s, 1.27) }, { 0.06, 0.05, 0.05 }, 0.05, { SL, SL, SD })
			bar(st, { V(0.78 * s, 1.22), V(0.78 * s, 1.45), V(0.78 * s, 1.85) }, { 0.06, 0.045, 0.0 }, { 0.06, 0.045, 0.0 }, { SD, SL, SL })
			bar(st, { V(0.62 * s, 1.26), V(0.62 * s, 1.4), V(0.62 * s, 1.6) }, { 0.04, 0.03, 0.0 }, { 0.04, 0.03, 0.0 }, { SD, SL, SL })
			star:gem(V(0.78 * s, 1.88, 0), 0.03, 0.06, 0.03, C(255, 255, 255))
			-- pointed arch half: from the quillon up to the apex above the sun
			bar(st, arcPts(V(0.55 * s, 1.27), V(0, 1.95), -0.18 * s, 10), 0.03, 0.03, SL)
		end
		star:gem(V(0, 2.0, 0), 0.04, 0.08, 0.04, C(255, 255, 255))
		-- rose window behind the sun: a ring, spokes and stained-glass petals
		local RW = V(0, 1.46, -0.07)
		local f = #st.verts + 1
		torus(st, RW, 0.4, 0.025, 40, 6, SL)
		xform(st, f, RW, CFrame.Angles(math.rad(90), 0, 0))
		local glass = add(M.newBuilder(Enum.Material.Neon)); glass.transparency = 0.25; glass.anim = 'pulse'; glass.speed = 1.4; glass.amp = 0.03
		local GC = { C(80, 120, 255), C(200, 80, 255), C(255, 90, 140), C(90, 220, 255) }
		for i = 0, 7 do
			local a = i / 8 * math.pi * 2
			local d = Vector3.new(math.cos(a), math.sin(a), 0)
			st:tube({ RW + d * 0.05, RW + d * 0.39 }, 0.012, SL, { seg = 4, d = 1 })
			glass:gem(RW + d * 0.25 + Vector3.new(0, 0, -0.01), 0.07, 0.07, 0.01, GC[i % 4 + 1])
		end
		-- ribbed grip
		sky:tube({ V(0, 1.18), V(0, 0.1), V(0, -0.95) }, 0.095, C(22, 24, 40), { seg = 8, d = 0.9 })
		for k = 0, 7 do
			local a = k / 8 * math.pi * 2
			st:tube({ Vector3.new(math.cos(a) * 0.1, 1.12, math.sin(a) * 0.1), Vector3.new(math.cos(a) * 0.1, -0.92, math.sin(a) * 0.1) }, 0.012, SD, { seg = 4, d = 1 })
		end
		torus(st, V(0, 1.15, 0), 0.115, 0.03, 8, 4, SL); torus(st, V(0, -0.95, 0), 0.115, 0.03, 8, 4, SL)
		-- downward spire pommel with a glass gem
		bar(st, { V(0, -0.98), V(0, -1.1), V(0, -1.45) }, { 0.1, 0.08, 0.0 }, { 0.1, 0.08, 0.0 }, { SL, SD, SL })
		glass:gem(V(0, -1.12, 0.08), 0.04, 0.06, 0.015, C(200, 80, 255)); glass:gem(V(0, -1.12, -0.08), 0.04, 0.06, 0.015, C(200, 80, 255))
	end
	;(HILTS[want] or HILTS['Classic'])()
end

-- 8) CELESTIAL ORRERY: a night-sky blade full of stars, a tiny solar system at the guard with planets
--    orbiting on tilted rings, moons circling the blade, slow starlight particles.
-- Orrery handles (no side quillons), shared by both Orreries; pick with getgenv().MFOrreryHandle
function M.buildOrreryHandle(want, list, sky, star)
	local HANDLES = {}
	local function addB(b) list[#list + 1] = b; return b end
	-- Starbound: midnight grip wound with a silver double helix studded with stars, crescent moon pommel
	HANDLES['Starbound'] = function()
		local sil = addB(M.newBuilder(Enum.Material.Metal))
		local SL = C(225, 232, 255)
		sky:tube({ V(0, 1.22), V(0, 0.1), V(0, -0.98) }, 0.1, C(12, 14, 46), { seg = 12, d = 0.9 })
		torus(sil, V(0, 1.2, 0), 0.13, 0.035, 24, 6, SL) -- collar under the sun
		torus(sil, V(0, -0.98, 0), 0.12, 0.03, 24, 6, SL)
		for _, ph in ipairs({ 0, math.pi }) do
			local w = {}
			for i = 0, 56 do local y = 1.12 - i * 0.036; local a = ph + i * 0.32; w[#w + 1] = Vector3.new(math.cos(a) * 0.105, y, math.sin(a) * 0.105) end
			sil:tube(w, 0.016, SL, { seg = 5, d = 0.8 })
			for i = 4, 56, 8 do star:gem(w[i] * Vector3.new(1.12, 1, 1.12), 0.028, 0.028, 0.028, C(255, 255, 255)) end
		end
		-- crescent moon pommel, horns pointing down
		local MP = V(0, -1.2, 0)
		local arc = {}
		for i = 0, 12 do local a = math.rad(-150 + i * 25); arc[#arc + 1] = MP + V(math.cos(a) * 0.17, math.sin(a) * 0.17 + 0.05) end
		sil:tube(arc, { { 0, 0.008 }, { 0.5, 0.05 }, { 1, 0.008 } }, { { 0, C(255, 255, 255) }, { 0.5, SL }, { 1, C(255, 255, 255) } }, { seg = 8, d = 0.6, sub = 3 })
		star:gem(MP + V(0, 0.02, 0), 0.045, 0.045, 0.045, C(200, 220, 255))
	end
	-- Nebula Glass: a glowing violet-to-teal crystal grip around a dark core, silver caps, orb pommel with a ring
	HANDLES['Nebula Glass'] = function()
		local glass = addB(M.newBuilder(Enum.Material.Neon)); glass.transparency = 0.35; glass.anim = 'pulse'; glass.speed = 1.6; glass.amp = 0.03
		local sil = addB(M.newBuilder(Enum.Material.Metal))
		sky:tube({ V(0, 1.2), V(0, 0.1), V(0, -0.98) }, 0.07, C(8, 6, 20), { seg = 10, d = 0.9 })
		glass:tube({ V(0, 1.16), V(0, 0.6), V(0, 0.1), V(0, -0.45), V(0, -0.94) }, { { 0, 0.105 }, { 0.25, 0.12 }, { 0.5, 0.11 }, { 0.75, 0.12 }, { 1, 0.105 } },
			{ { 0, C(180, 90, 255) }, { 0.5, C(255, 90, 200) }, { 1, C(70, 210, 255) } }, { seg = 12, d = 0.9, sub = 3 })
		torus(sil, V(0, 1.2, 0), 0.135, 0.035, 24, 6, C(225, 230, 250))
		torus(sil, V(0, -0.98, 0), 0.13, 0.035, 24, 6, C(225, 230, 250))
		local orb = addB(M.newBuilder(Enum.Material.Neon)); orb.anim = 'pulse'; orb.speed = 2.2; orb.amp = 0.08
		sphere(orb, V(0, -1.17, 0), 0.11, { { 0, C(255, 230, 255) }, { 1, C(120, 80, 255) } }, 8, 10)
		local ring = addB(M.newBuilder(Enum.Material.Metal)); ring.anim = 'spin'; ring.speed = 1.8; ring.tilt = CFrame.Angles(math.rad(70), 0, math.rad(15))
		torus(ring, V(0, -1.17, 0), 0.17, 0.014, 28, 4, C(225, 230, 250))
	end
	-- Comet: a white-gold grip streaked with blue comet trails sweeping up from a blazing comet-head pommel
	HANDLES['Comet'] = function()
		local gold = addB(M.newBuilder(Enum.Material.Metal))
		local trail = addB(M.newBuilder(Enum.Material.Neon)); trail.anim = 'pulse'; trail.speed = 3; trail.amp = 0.03
		sky:tube({ V(0, 1.2), V(0, 0.1), V(0, -0.98) }, 0.1, C(18, 20, 50), { seg = 12, d = 0.9 })
		torus(gold, V(0, 1.2, 0), 0.13, 0.035, 24, 6, C(255, 225, 150))
		for k = 0, 5 do
			local a0 = k / 6 * math.pi * 2
			local w = {}
			for i = 0, 20 do local t = i / 20; local a = a0 + t * 1.2; w[#w + 1] = Vector3.new(math.cos(a) * 0.105, -1.0 + t * 2.1, math.sin(a) * 0.105) end
			trail:tube(w, { { 0, 0.03 }, { 1, 0 } }, { { 0, C(255, 255, 255) }, { 0.3, C(140, 220, 255) }, { 1, C(60, 100, 255) } }, { seg = 4, d = 0.7, sub = 2 })
		end
		local head = addB(M.newBuilder(Enum.Material.Neon)); head.anim = 'pulse'; head.speed = 4; head.amp = 0.1
		sphere(head, V(0, -1.13, 0), 0.12, { { 0, C(255, 255, 255) }, { 1, C(150, 220, 255) } }, 8, 10)
		local halo = addB(M.newBuilder(Enum.Material.Neon)); halo.transparency = 0.6; halo.anim = 'swell'; halo.speed = 2.4; halo.amp = 0.2
		sphere(halo, V(0, -1.13, 0), 0.18, C(120, 190, 255), 8, 10)
	end
	-- Royal: dark leather with a diamond wrap, gold ferrules and a faceted sapphire pommel in a gold cup
	HANDLES['Royal'] = function()
		local gold = addB(M.newBuilder(Enum.Material.Metal))
		local GL = C(255, 215, 120)
		sky:tube({ V(0, 1.2), V(0, 0.1), V(0, -0.98) }, 0.1, C(34, 22, 48), { seg = 12, d = 0.9 })
		for _, dir in ipairs({ 1, -1 }) do
			local w = {}
			for i = 0, 70 do local y = 1.14 - i * 0.03; local a = dir * i * 0.42; w[#w + 1] = Vector3.new(math.cos(a) * 0.104, y, math.sin(a) * 0.104) end
			gold:tube(w, 0.01, C(200, 160, 80), { seg = 4, d = 0.6 })
		end
		torus(gold, V(0, 1.2, 0), 0.13, 0.035, 24, 6, GL)
		torus(gold, V(0, -0.98, 0), 0.125, 0.035, 24, 6, GL)
		gold:tube({ V(0, -0.98), V(0, -1.08), V(0, -1.14) }, { { 0, 0.09 }, { 1, 0.13 } }, GL, { seg = 12, d = 1 })
		local gem = addB(M.newBuilder(Enum.Material.Neon)); gem.anim = 'pulse'; gem.speed = 2; gem.amp = 0.05
		gem:gem(V(0, -1.26, 0), 0.13, 0.17, 0.13, C(70, 130, 255))
		gold:gem(V(0, -1.45, 0), 0.04, 0.05, 0.04, GL)
	end
	-- Original: the first plain grip with silver bands and a moon-white pommel
	HANDLES['Original'] = function()
		sky:tube({ V(0, 1.2), V(0, 0), V(0, -1.0) }, 0.12, C(10, 12, 40), { seg = 10, d = 0.85 })
		for yb = -0.8, 0.95, 0.35 do torus(star, V(0, yb, 0), 0.125, 0.012, 16, 4, C(200, 215, 255)) end
		sphere(star, V(0, -1.2, 0), 0.12, C(230, 235, 255), 7, 10)
	end
	-- shared bits for the crazier Starbound variants
	local SLV = C(225, 232, 255)
	local function helix(b, starB, r, turns, ph0, col, starCol)
		local out = {}
		for _, ph in ipairs({ ph0, ph0 + math.pi }) do
			local w = {}
			for i = 0, 56 do local y = 1.12 - i * 0.036; local a = ph + i * turns; w[#w + 1] = Vector3.new(math.cos(a) * r, y, math.sin(a) * r) end
			b:tube(w, 0.016, col, { seg = 5, d = 0.8 })
			if starB then for i = 4, 56, 8 do starB:gem(w[i] * Vector3.new(1.14, 1, 1.14), 0.032, 0.032, 0.032, starCol or C(255, 255, 255)) end end
			out[#out + 1] = w
		end
		return out
	end
	local function crescent(b, MP, R, thick, col)
		local arc = {}
		for i = 0, 14 do local a = math.rad(-160 + i * (340 / 14) * 0.62); arc[#arc + 1] = MP + V(math.cos(a) * R, math.sin(a) * R) end
		b:tube(arc, { { 0, 0.006 }, { 0.5, thick }, { 1, 0.006 } }, { { 0, C(255, 255, 255) }, { 0.5, col }, { 1, C(255, 255, 255) } }, { seg = 8, d = 0.6, sub = 3 })
	end
	local function sparkle(b, c1, c2, rate)
		b.fx = { light = c1, range = 10, brightness = 2, particles = {
			{ color = ColorSequence.new(c1, c2), rate = rate or 20, life = NumberRange.new(0.6, 1.2), speed = NumberRange.new(0.2, 0.8), size = NS(0.12, 0), accel = Vector3.new(0, 0.5, 0), texture = TEX_SPARK },
		} }
	end
	local function orbiter(axisY, R, tilt, speed, phase, mat)
		local ob = addB(M.newBuilder(mat or Enum.Material.Neon))
		ob.anim = 'orbit'; ob.axis = V(0, axisY, 0); ob.tilt = tilt; ob.speed = speed; ob.phase = phase
		return ob
	end

	-- Starbound II: the helix and its stars spin around the grip, a cyan counter-strand winds the other way,
	-- spiked collars, two moons orbiting the grip, a big crescent cradling a pulsing four-point star inside a spinning spiked ring
	HANDLES['Starbound II'] = function()
		sky:tube({ V(0, 1.22), V(0, 0.1), V(0, -0.98) }, 0.1, C(10, 10, 40), { seg = 12, d = 0.9 })
		local spinS = addB(M.newBuilder(Enum.Material.Metal)); spinS.anim = 'spin'; spinS.speed = 1.6
		local spinG = addB(M.newBuilder(Enum.Material.Neon)); spinG.anim = 'spin'; spinG.speed = 1.6
		helix(spinS, spinG, 0.105, 0.32, 0, SLV)
		local cy = addB(M.newBuilder(Enum.Material.Neon)); cy.anim = 'spin'; cy.speed = -2.4
		local w = {}
		for i = 0, 56 do local y = 1.12 - i * 0.036; local a = i * -0.28; w[#w + 1] = Vector3.new(math.cos(a) * 0.1, y, math.sin(a) * 0.1) end
		cy:tube(w, 0.01, { { 0, C(120, 230, 255) }, { 0.5, C(200, 140, 255) }, { 1, C(120, 230, 255) } }, { seg = 4, d = 0.7, sub = 2 })
		local sil = addB(M.newBuilder(Enum.Material.Metal))
		torus(sil, V(0, 1.2, 0), 0.14, 0.035, 24, 6, SLV, { n = 8, len = 0.07, r = 0.018 })
		torus(sil, V(0, -0.98, 0), 0.13, 0.03, 24, 6, SLV, { n = 8, len = 0.06, r = 0.016 })
		-- two moons orbiting the grip
		local m1 = orbiter(0.4, 0.26, CFrame.Angles(math.rad(20), 0, math.rad(10)), 1.8, 0)
		sphere(m1, V(0.26, 0.4, 0), 0.04, C(240, 240, 255), 6, 8)
		local m2 = orbiter(-0.4, 0.24, CFrame.Angles(math.rad(-25), 0, math.rad(-12)), -1.4, 2)
		sphere(m2, V(0.24, -0.4, 0), 0.035, C(200, 220, 255), 6, 8)
		-- pommel: big crescent + pulsing four-point star + spinning spiked ring
		local MP = V(0, -1.28, 0)
		crescent(sil, MP + V(0, 0.02, 0), 0.22, 0.06, SLV)
		local st = addB(M.newBuilder(Enum.Material.Neon)); st.anim = 'pulse'; st.speed = 3; st.amp = 0.15
		st:gem(MP, 0.035, 0.24, 0.035, C(255, 255, 255)); st:gem(MP, 0.24, 0.035, 0.035, C(255, 255, 255))
		st:gem(MP, 0.08, 0.08, 0.08, C(200, 225, 255))
		sparkle(st, C(190, 215, 255), C(120, 140, 255), 22)
		local ring = addB(M.newBuilder(Enum.Material.Neon)); ring.anim = 'spin'; ring.speed = 2.2; ring.tilt = CFrame.Angles(math.rad(90), 0, 0)
		torus(ring, MP, 0.3, 0.01, 40, 4, C(170, 200, 255), { n = 8, len = 0.06, r = 0.012 })
	end

	-- Starbound Galaxy: violet grip with the silver helix, a spinning spiral galaxy held in the crescent pommel,
	-- tiny stars drifting around the grip on tilted orbits, violet stardust
	HANDLES['Starbound Galaxy'] = function()
		sky:tube({ V(0, 1.22), V(0, 0.1), V(0, -0.98) }, 0.1, C(26, 12, 52), { seg = 12, d = 0.9 })
		local sil = addB(M.newBuilder(Enum.Material.Metal))
		local glow = addB(M.newBuilder(Enum.Material.Neon)); glow.anim = 'pulse'; glow.speed = 2; glow.amp = 0.06
		helix(sil, glow, 0.105, 0.32, 0, SLV, C(230, 200, 255))
		torus(sil, V(0, 1.2, 0), 0.13, 0.035, 24, 6, SLV); torus(sil, V(0, -0.98, 0), 0.12, 0.03, 24, 6, SLV)
		for k = 1, 6 do
			local y = 1.0 - k * 0.3
			local R = 0.17 + (k % 2) * 0.05
			local ob = orbiter(y, R, CFrame.Angles(math.rad(15 * ((k % 3) - 1)), 0, math.rad(k * 9)), ((k % 2 == 0) and -1 or 1) * (1.2 + k * 0.2), k * 1.1)
			ob:gem(V(R, y, 0), 0.03, 0.03, 0.03, ({ C(255, 255, 255), C(220, 190, 255), C(170, 220, 255) })[(k % 3) + 1])
		end
		-- galaxy pommel (built flat, spun facing sideways)
		local MP = V(0, -1.34, 0)
		crescent(sil, MP + V(0, 0.04, 0), 0.27, 0.055, SLV)
		local gal = addB(M.newBuilder(Enum.Material.Neon)); gal.anim = 'spin'; gal.speed = 2.6; gal.tilt = CFrame.Angles(math.rad(90), 0, 0)
		for arm = 0, 2 do
			local pts = {}
			for i = 0, 16 do local t = i / 16; local a = arm * (math.pi * 2 / 3) + t * 3.4; local r = 0.03 + t * 0.19; pts[#pts + 1] = MP + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r) end
			gal:tube(pts, { { 0, 0.03 }, { 1, 0.004 } }, { { 0, C(255, 250, 255) }, { 0.4, C(210, 150, 255) }, { 1, C(90, 120, 255) } }, { seg = 4, d = 0.5, sub = 2 })
			for i = 4, 16, 4 do gal:gem(pts[i] + Vector3.new(0, 0.01, 0), 0.022, 0.022, 0.022, C(255, 255, 255)) end
		end
		local core = addB(M.newBuilder(Enum.Material.Neon)); core.anim = 'pulse'; core.speed = 2.5; core.amp = 0.12
		sphere(core, MP, 0.055, { { 0, C(255, 255, 255) }, { 1, C(255, 220, 255) } }, 6, 8)
		local haze = addB(M.newBuilder(Enum.Material.Neon)); haze.transparency = 0.7; haze.anim = 'swell'; haze.speed = 1.6; haze.amp = 0.15
		sphere(haze, MP, 0.12, C(170, 110, 255), 7, 10)
		core.fx = { light = C(190, 130, 255), range = 10, brightness = 2, particles = {
			{ color = ColorSequence.new(C(230, 200, 255), C(110, 60, 220)), rate = 18, life = NumberRange.new(1, 1.8), speed = NumberRange.new(0.1, 0.4), size = NS(0.1, 0), accel = Vector3.new(0, 0.3, 0), texture = TEX_SPARK },
		} }
	end

	-- Starbound Nova: white-gold helix on a midnight grip, a blazing nova in the crescent pommel with spinning rays,
	-- a swelling corona, three shards orbiting it, a spinning starburst crown under the sun, bright spark shower
	HANDLES['Starbound Nova'] = function()
		local GW = C(255, 236, 190)
		sky:tube({ V(0, 1.22), V(0, 0.1), V(0, -0.98) }, 0.1, C(14, 12, 40), { seg = 12, d = 0.9 })
		local gold = addB(M.newBuilder(Enum.Material.Metal))
		local glint = addB(M.newBuilder(Enum.Material.Neon)); glint.anim = 'pulse'; glint.speed = 4; glint.amp = 0.1
		helix(gold, glint, 0.105, 0.32, 0, GW, C(255, 245, 210))
		torus(gold, V(0, 1.2, 0), 0.13, 0.035, 24, 6, GW); torus(gold, V(0, -0.98, 0), 0.12, 0.03, 24, 6, GW)
		local crown = addB(M.newBuilder(Enum.Material.Neon)); crown.anim = 'spin'; crown.speed = -3
		torus(crown, V(0, 1.26, 0), 0.17, 0.012, 32, 4, C(255, 210, 120), { n = 10, len = 0.08, r = 0.014 })
		local MP = V(0, -1.32, 0)
		crescent(gold, MP + V(0, 0.03, 0), 0.25, 0.06, GW)
		local nova = addB(M.newBuilder(Enum.Material.Neon)); nova.anim = 'pulse'; nova.speed = 5; nova.amp = 0.18
		sphere(nova, MP, 0.075, { { 0, C(255, 255, 255) }, { 1, C(255, 230, 160) } }, 7, 10)
		local rays = addB(M.newBuilder(Enum.Material.Neon)); rays.anim = 'spin'; rays.speed = 1.4; rays.tilt = CFrame.Angles(math.rad(90), 0, 0)
		for k = 0, 7 do
			local a = k / 8 * math.pi * 2
			local d = Vector3.new(math.cos(a), 0, math.sin(a))
			local L = (k % 2 == 0) and 0.3 or 0.18
			rays:tube({ MP + d * 0.06, MP + d * L }, { { 0, 0.022 }, { 1, 0 } }, { { 0, C(255, 255, 255) }, { 1, C(255, 170, 70) } }, { seg = 4 })
		end
		local corona = addB(M.newBuilder(Enum.Material.Neon)); corona.transparency = 0.65; corona.anim = 'swell'; corona.speed = 2.2; corona.amp = 0.25
		sphere(corona, MP, 0.14, C(255, 190, 90), 8, 10)
		for k = 0, 2 do
			local ob = addB(M.newBuilder(Enum.Material.Neon))
			ob.anim = 'orbit'; ob.axis = MP; ob.tilt = CFrame.Angles(math.rad(90 + (k - 1) * 35), 0, math.rad((k - 1) * 30)); ob.speed = 2.5 + k * 0.6; ob.phase = k * 2.1
			ob:gem(MP + V(0.2, 0, 0), 0.035, 0.07, 0.035, ({ C(255, 255, 255), C(255, 210, 140), C(255, 160, 90) })[k + 1])
		end
		nova.fx = { light = C(255, 200, 110), range = 12, brightness = 3, particles = {
			{ color = ColorSequence.new(C(255, 250, 220), C(255, 140, 40)), rate = 30, life = NumberRange.new(0.4, 0.9), speed = NumberRange.new(0.8, 1.8), size = NS(0.12, 0), accel = Vector3.new(0, -1, 0), texture = TEX_SPARK },
		} }
	end
	;(HANDLES[want] or HANDLES['Starbound'])()
end

M.customs['Celestial Orrery (classic)'] = function()
	local list = {}
	local sky = M.newBuilder(Enum.Material.SmoothPlastic)
	local star = M.newBuilder(Enum.Material.Neon)
	star.fx = { light = C(170, 190, 255), range = 12, brightness = 2, particles = {
		{ color = ColorSequence.new(C(255, 255, 255), C(150, 180, 255)), rate = 30, life = NumberRange.new(1.2, 2.2), speed = NumberRange.new(0.05, 0.3), size = NS(0.12, 0), texture = TEX_SPARK, rotSpeed = NumberRange.new(-30, 30) },
		{ color = ColorSequence.new(C(90, 60, 200), C(20, 30, 120)), rate = 8, life = NumberRange.new(1.5, 2.5), speed = NumberRange.new(0, 0.15), size = NS(0.8, 1.6), texture = TEX_SMOKE, transparency = NS(0.8, 1), emission = 0.6 },
	} }
	list[1] = sky; list[2] = star
	local function hw(y) return lerpList({ { 1.9, 0.34 }, { 2.6, 0.38 }, { 7, 0.3 }, { 10.2, 0 } }, y) end
	local rings, cols = {}, {}
	for y = 1.9, 10.2, 0.2 do
		local h = hw(y); local t = 0.07 * math.max(0.3, h / 0.34)
		rings[#rings + 1] = { V(-h, y, 0), V(0, y, t), V(h, y, 0), V(0, y, -t) }
		cols[#cols + 1] = C(8, 10, 40):Lerp(C(40, 20, 90), (y - 1.9) / 8.3)
	end
	sky:loft(rings, cols, true, true)
	local eL, eR = {}, {}
	for y = 1.95, 10.1, 0.25 do eL[#eL + 1] = V(-hw(y), y, 0); eR[#eR + 1] = V(hw(y), y, 0) end
	star:tube(eL, 0.016, C(220, 230, 255), { seg = 4, sub = 1 })
	star:tube(eR, 0.016, C(220, 230, 255), { seg = 4, sub = 1 })
	-- star speckles on both faces
	for i = 1, 70 do
		local y = 2.1 + math.random() * 7.6
		local h = hw(y) * 0.85
		local x = (math.random() * 2 - 1) * h
		local t = 0.07 * math.max(0.3, hw(y) / 0.34) * (1 - math.abs(x) / hw(y)) + 0.006
		local r = 0.012 + math.random() * 0.02
		local sz = (i % 2 == 0) and 1 or -1
		star:gem(V(x, y, sz * t), r, r, r * 0.4, (math.random() < 0.3) and C(170, 200, 255) or C(255, 255, 255))
	end
	-- the orrery
	local H = V(0, 1.45, 0)
	sphere(star, H, 0.17, C(255, 220, 120), 8, 12)
	local planets = {
		{ R = 0.38, r = 0.05, col = C(200, 120, 90), speed = 2.6, tilt = CFrame.Angles(math.rad(75), 0, math.rad(10)) },
		{ R = 0.56, r = 0.07, col = C(80, 170, 255), speed = 1.7, tilt = CFrame.Angles(math.rad(60), 0, math.rad(-25)) },
		{ R = 0.78, r = 0.09, col = C(230, 190, 120), speed = 1.1, tilt = CFrame.Angles(math.rad(85), 0, math.rad(30)), ringed = true },
		{ R = 0.98, r = 0.06, col = C(150, 230, 255), speed = 0.7, tilt = CFrame.Angles(math.rad(70), 0, math.rad(-8)) },
	}
	for k, pl in ipairs(planets) do
		local path = M.newBuilder(Enum.Material.Neon)
		local from = #path.verts + 1
		torus(path, H, pl.R, 0.006, 48, 4, C(130, 150, 220))
		xform(path, from, H, pl.tilt)
		list[#list + 1] = path
		local pb = M.newBuilder(Enum.Material.SmoothPlastic)
		pb.anim = 'orbit'; pb.axis = H; pb.tilt = pl.tilt; pb.speed = pl.speed; pb.phase = k * 1.7
		sphere(pb, H + Vector3.new(pl.R, 0, 0), pl.r, pl.col, 7, 10)
		if pl.ringed then torus(pb, H + Vector3.new(pl.R, 0, 0), pl.r * 1.7, 0.01, 20, 4, C(240, 220, 170)) end
		list[#list + 1] = pb
	end
	-- moons circling the blade
	for k, y in ipairs({ 4.2, 6.4, 8.3 }) do
		local mb = M.newBuilder(Enum.Material.Neon)
		mb.anim = 'orbit'; mb.axis = V(0, y, 0); mb.speed = (k % 2 == 0) and -1.4 or 1.0; mb.phase = k
		mb.tilt = CFrame.Angles(math.rad(15 * k), 0, 0)
		sphere(mb, V(0.6 - k * 0.06, y, 0), 0.05, C(230, 235, 255), 6, 8)
		list[#list + 1] = mb
	end
	M.buildOrreryHandle((getgenv and getgenv().MFOrreryHandle) or 'Starbound II', list, sky, star)
	return list
end
M.orreryHandles = { 'Starbound', 'Starbound II', 'Starbound Galaxy', 'Starbound Nova', 'Original' }

-- 8b) CELESTIAL ORRERY (the crazy one, hand-built): a nebula blade swirling violet / magenta / teal with
--     constellations drawn across both faces, a spiral galaxy spinning around the middle of the blade,
--     moons on their own tilted orbits, a comet star blazing at the tip; at the guard a full solar system
--     (corona sun, six planets, a ringed giant, a planet with its moon, an asteroid belt), and a black
--     hole with a spinning accretion disk for a pommel. MeshForge_Orrery.lua adds the planet aura that
--     orbits you and the cosmic slashes.
M.themes['Celestial Orrery'] = ColorSequence.new({ ColorSequenceKeypoint.new(0, C(255, 255, 255)), ColorSequenceKeypoint.new(0.5, C(200, 120, 255)), ColorSequenceKeypoint.new(1, C(80, 200, 255)) })
M.customs['Celestial Orrery'] = function()
	local list = {}
	local sky = M.newBuilder(Enum.Material.SmoothPlastic)
	local nebula = M.newBuilder(Enum.Material.Neon); nebula.transparency = 0.45
	local star = M.newBuilder(Enum.Material.Neon)
	star.fx = { light = C(190, 150, 255), range = 14, brightness = 2.4, particles = {
		{ color = ColorSequence.new(C(255, 255, 255), C(170, 190, 255)), rate = 42, life = NumberRange.new(1, 2), speed = NumberRange.new(0.05, 0.4), size = NS(0.13, 0), texture = TEX_SPARK, rotSpeed = NumberRange.new(-40, 40) },
		{ color = ColorSequence.new(C(190, 80, 255), C(40, 160, 220)), rate = 10, life = NumberRange.new(1.4, 2.4), speed = NumberRange.new(0, 0.2), size = NS(0.9, 1.9), texture = TEX_SMOKE, transparency = NS(0.78, 1), emission = 0.7 },
		-- shooting stars flicking off the blade
		{ color = ColorSequence.new(C(255, 255, 255), C(120, 200, 255)), rate = 5, life = NumberRange.new(0.3, 0.5), speed = NumberRange.new(4, 7), size = NS(0.09, 0), texture = TEX_SPARK, drag = 2 },
	} }
	list[1] = sky; list[2] = nebula; list[3] = star
	local Y0, YT = 1.9, 10.6
	local function hw(y) return lerpList({ { Y0, 0.22 }, { 2.6, 0.25 }, { 7, 0.19 }, { YT, 0 } }, y) end
	local function th(y) return 0.06 * math.max(0.35, hw(y) / 0.22) end
	local skyCols = { { 0, C(6, 8, 34) }, { 0.3, C(30, 12, 70) }, { 0.6, C(60, 14, 80) }, { 0.85, C(14, 40, 80) }, { 1, C(20, 70, 110) } }
	local nebCols = { { 0, C(120, 50, 255) }, { 0.3, C(255, 60, 200) }, { 0.55, C(150, 70, 255) }, { 0.8, C(40, 200, 255) }, { 1, C(220, 240, 255) } }
	local rings, cols = {}, {}
	for y = Y0, YT, 0.2 do
		local h, t = hw(y), th(y)
		rings[#rings + 1] = { V(-h, y, 0), V(0, y, t), V(h, y, 0), V(0, y, -t) }
		cols[#cols + 1] = lerpList(skyCols, (y - Y0) / (YT - Y0))
	end
	sky:loft(rings, cols, true, true)
	-- nebula clouds: a wavy glowing band just above each face, wandering side to side like gas
	for _, sz in ipairs({ 1, -1 }) do
		local nr, nc = {}, {}
		for y = Y0 + 0.15, YT - 0.5, 0.15 do
			local h = hw(y)
			local cx = math.sin(y * 1.7) * h * 0.25
			local w = h * (0.35 + 0.2 * math.sin(y * 2.9 + 1))
			local z = sz * (th(y) * (1 - math.abs(cx) / h) * 0.9 + 0.006)
			local ring = { V(cx - w, y, z * 0.8), V(cx, y, z), V(cx + w, y, z * 0.8) }
			if sz < 0 then ring = { ring[3], ring[2], ring[1] } end
			nr[#nr + 1] = ring
			nc[#nc + 1] = lerpList(nebCols, (y - Y0) / (YT - Y0))
		end
		nebula:loft(nr, nc, false, false)
	end
	local function face(x, y, sz) return sz * (th(y) * (1 - math.abs(x) / math.max(hw(y), 0.01)) + 0.008) end
	local eL, eR = {}, {}
	for y = Y0 + 0.05, YT - 0.1, 0.25 do eL[#eL + 1] = V(-hw(y), y, 0); eR[#eR + 1] = V(hw(y), y, 0) end
	star:tube(eL, 0.016, C(230, 230, 255), { seg = 4, sub = 1 })
	star:tube(eR, 0.016, C(230, 230, 255), { seg = 4, sub = 1 })
	for i = 1, 90 do
		local y = Y0 + 0.2 + math.random() * (YT - Y0 - 0.8)
		local x = (math.random() * 2 - 1) * hw(y) * 0.85
		local sz = (i % 2 == 0) and 1 or -1
		local r = 0.01 + math.random() * 0.018
		local roll = math.random()
		star:gem(V(x, y, face(x, y, sz)), r, r, r * 0.4, roll < 0.25 and C(255, 190, 250) or (roll < 0.5 and C(170, 220, 255) or C(255, 255, 255)))
	end
	-- constellations: bright stars joined by thin lines, on both faces
	local shapes = {
		{ y = 3.0, pts = { { -0.6, 0 }, { -0.2, 0.35 }, { 0.3, 0.2 }, { 0.6, 0.6 }, { 0.1, 0.85 } } },
		{ y = 4.7, pts = { { 0.5, 0 }, { 0.0, 0.3 }, { -0.5, 0.15 }, { -0.3, 0.7 }, { 0.35, 0.95 } } },
		{ y = 7.6, pts = { { -0.4, 0 }, { 0.4, 0.25 }, { -0.2, 0.55 }, { 0.3, 0.9 } } },
	}
	for k, cs in ipairs(shapes) do
		local sz = (k % 2 == 1) and 1 or -1
		for _, s2 in ipairs({ sz, -sz }) do
			local pts = {}
			for i, q in ipairs(cs.pts) do
				local y = cs.y + q[2]
				local x = q[1] * hw(y) * 0.8
				pts[i] = V(x, y, face(x, y, s2) + s2 * 0.004)
				star:gem(pts[i], 0.035, 0.035, 0.015, C(255, 255, 255))
			end
			for i = 1, #pts - 1 do star:tube({ pts[i], pts[i + 1] }, 0.006, C(170, 190, 255), { seg = 3, sub = 1 }) end
		end
	end
	-- spiral galaxy spinning around the middle of the blade
	local gal = M.newBuilder(Enum.Material.Neon)
	gal.anim = 'spin'; gal.speed = 1.1; gal.tilt = CFrame.Angles(math.rad(18), 0, math.rad(-10))
	local GY = 6.1
	for arm = 0, 1 do
		local pts = {}
		for i = 0, 26 do
			local s = i / 26
			local a = arm * math.pi + s * math.pi * 2.2
			local r = 0.12 + s * 0.6
			pts[#pts + 1] = V(math.cos(a) * r, GY, math.sin(a) * r)
			if i % 3 == 0 then gal:gem(V(math.cos(a) * r, GY, math.sin(a) * r), 0.03, 0.02, 0.03, s < 0.5 and C(255, 220, 255) or C(150, 200, 255)) end
		end
		gal:tube(pts, { { 0, 0.035 }, { 1, 0.004 } }, { { 0, C(255, 230, 255) }, { 0.5, C(220, 110, 255) }, { 1, C(70, 170, 255) } }, { seg = 4, sub = 1 })
	end
	sphere(gal, V(0, GY, 0), 0.07, C(255, 240, 220), 6, 8)
	list[#list + 1] = gal
	-- moons on tilted orbits up the blade (three with their orbit lines drawn)
	for k, y in ipairs({ 3.6, 4.9, 7.2, 8.4, 9.4 }) do
		local tilt = CFrame.Angles(math.rad(12 + 14 * k), 0, math.rad((k % 2 == 0) and 15 or -15))
		local R = 0.55 - k * 0.04
		if k % 2 == 1 then
			local path = M.newBuilder(Enum.Material.Neon); path.transparency = 0.5
			local from = #path.verts + 1
			torus(path, V(0, y, 0), R, 0.005, 40, 3, C(150, 160, 230))
			xform(path, from, V(0, y, 0), tilt)
			list[#list + 1] = path
		end
		local mb = M.newBuilder(Enum.Material.Neon)
		mb.anim = 'orbit'; mb.axis = V(0, y, 0); mb.tilt = tilt; mb.speed = (k % 2 == 0) and -1.6 or 1.2; mb.phase = k * 1.3
		sphere(mb, V(R, y, 0), 0.045, ({ C(240, 240, 255), C(255, 200, 240), C(180, 230, 255) })[(k % 3) + 1], 6, 8)
		list[#list + 1] = mb
	end
	-- comet star at the tip: a bright core with a four-point flare that breathes
	local tip = M.newBuilder(Enum.Material.Neon)
	tip.anim = 'pulse'; tip.speed = 3.2; tip.amp = 0.16
	tip:gem(V(0, YT + 0.05, 0), 0.07, 0.07, 0.07, C(255, 255, 255))
	tip:gem(V(0, YT + 0.05, 0), 0.02, 0.42, 0.02, C(220, 230, 255))
	tip:gem(V(0, YT + 0.05, 0), 0.32, 0.02, 0.02, C(220, 230, 255))
	tip:gem(V(0, YT + 0.05, 0), 0.02, 0.02, 0.3, C(220, 230, 255))
	list[#list + 1] = tip
	-- the solar system at the guard
	local H = V(0, 1.5, 0)
	local sun = M.newBuilder(Enum.Material.Neon)
	sun.anim = 'pulse'; sun.speed = 2.2; sun.amp = 0.06
	sphere(sun, H, 0.19, { { 0, C(255, 255, 230) }, { 1, C(255, 170, 60) } }, 8, 12)
	list[#list + 1] = sun
	local corona = M.newBuilder(Enum.Material.Neon); corona.transparency = 0.7
	corona.anim = 'swell'; corona.speed = 1.6; corona.amp = 0.25
	sphere(corona, H, 0.3, C(255, 190, 90), 8, 12)
	list[#list + 1] = corona
	local planets = {
		{ R = 0.36, r = 0.04, col = { { 0, C(200, 120, 90) }, { 1, C(140, 70, 50) } }, speed = 2.8, tilt = CFrame.Angles(math.rad(78), 0, math.rad(12)) },
		{ R = 0.5, r = 0.055, col = { { 0, C(255, 210, 140) }, { 1, C(220, 150, 80) } }, speed = 2.1, tilt = CFrame.Angles(math.rad(64), 0, math.rad(-22)) },
		{ R = 0.66, r = 0.065, col = { { 0, C(90, 180, 255) }, { 0.5, C(60, 200, 120) }, { 1, C(60, 120, 255) } }, speed = 1.6, tilt = CFrame.Angles(math.rad(82), 0, math.rad(28)), moon = true },
		{ R = 0.82, r = 0.05, col = { { 0, C(255, 110, 80) }, { 1, C(170, 50, 40) } }, speed = 1.25, tilt = CFrame.Angles(math.rad(70), 0, math.rad(-8)) },
		{ R = 1.0, r = 0.1, col = { { 0, C(240, 210, 160) }, { 0.3, C(200, 150, 100) }, { 0.6, C(240, 200, 150) }, { 1, C(180, 120, 80) } }, speed = 0.8, tilt = CFrame.Angles(math.rad(86), 0, math.rad(34)), ringed = true },
		{ R = 1.15, r = 0.06, col = { { 0, C(170, 240, 255) }, { 1, C(90, 160, 255) } }, speed = 0.55, tilt = CFrame.Angles(math.rad(74), 0, math.rad(-30)) },
	}
	for k, pl in ipairs(planets) do
		local path = M.newBuilder(Enum.Material.Neon); path.transparency = 0.35
		local from = #path.verts + 1
		torus(path, H, pl.R, 0.005, 56, 3, C(140, 150, 230))
		xform(path, from, H, pl.tilt)
		list[#list + 1] = path
		local pb = M.newBuilder(Enum.Material.SmoothPlastic)
		pb.anim = 'orbit'; pb.axis = H; pb.tilt = pl.tilt; pb.speed = pl.speed; pb.phase = k * 1.9
		local P = H + Vector3.new(pl.R, 0, 0)
		sphere(pb, P, pl.r, pl.col, 7, 10)
		if pl.ringed then
			torus(pb, P, pl.r * 1.75, 0.012, 22, 4, C(245, 225, 180))
			torus(pb, P, pl.r * 1.45, 0.008, 22, 4, C(200, 170, 130))
		end
		if pl.moon then sphere(pb, P + Vector3.new(0.11, 0.04, 0.05), 0.02, C(230, 230, 240), 5, 6) end
		list[#list + 1] = pb
	end
	-- asteroid belt between the inner and outer planets
	local belt = M.newBuilder(Enum.Material.SmoothPlastic)
	belt.anim = 'spin'; belt.speed = 0.9; belt.tilt = CFrame.Angles(math.rad(80), 0, math.rad(5))
	for i = 1, 36 do
		local a = i / 36 * math.pi * 2 + math.random() * 0.15
		local r = 0.9 + (math.random() - 0.5) * 0.08
		local s = 0.008 + math.random() * 0.012
		belt:gem(H + Vector3.new(math.cos(a) * r, (math.random() - 0.5) * 0.04, math.sin(a) * r), s, s * 0.8, s, C(170 + math.random(0, 40), 150, 130))
	end
	list[#list + 1] = belt
	M.buildOrreryHandle((getgenv and getgenv().MFOrreryHandle) or 'Starbound II', list, sky, star)
	return list
end
M.orreryHilts = { 'Classic', 'Royal Cross', 'Swept Starhilt', 'Archangel', 'Night Dragon', 'Meteorite', 'Gothic Spire', 'Crescent Moon', 'Comet Tails', 'Astrolabe', 'Supernova', 'Eclipse', 'Nebula Bloom', 'Ringed Giant', 'Star Crown', 'Void Wings' }

-- 9) PRISM EDGE: a rainbow-refracting blade, prism shards orbiting it, a pulsing diamond core,
--    rainbow sparkles.
M.customs['Prism Edge'] = function()
	local list = {}
	local glass = M.newBuilder(Enum.Material.SmoothPlastic)
	local glow = M.newBuilder(Enum.Material.Neon)
	glow.fx = { light = C(255, 255, 255), range = 12, brightness = 2, particles = {
		{ color = M.themes['Prism Edge'], rate = 40, life = NumberRange.new(0.8, 1.5), speed = NumberRange.new(0.2, 1.0), size = NS(0.14, 0), texture = TEX_SPARK },
	} }
	list[1] = glass; list[2] = glow
	local rainbow = { { 0, C(255, 70, 70) }, { 0.2, C(255, 190, 50) }, { 0.4, C(80, 240, 110) }, { 0.6, C(50, 190, 255) }, { 0.8, C(120, 80, 255) }, { 1, C(255, 80, 210) } }
	local function hw(y) return lerpList({ { 1.7, 0.32 }, { 2.4, 0.38 }, { 7, 0.3 }, { 10.2, 0 } }, y) end
	local rings, cols = {}, {}
	for y = 1.7, 10.2, 0.2 do
		local h = hw(y); local t = 0.09 * math.max(0.3, h / 0.32)
		rings[#rings + 1] = { V(-h, y, 0), V(-h * 0.3, y, t), V(h * 0.3, y, t), V(h, y, 0), V(h * 0.3, y, -t), V(-h * 0.3, y, -t) }
		cols[#cols + 1] = lerpList(rainbow, (y - 1.7) / 8.5):Lerp(Color3.new(1, 1, 1), 0.25)
	end
	glass:loft(rings, cols, true, false)
	local eL, eR = {}, {}
	for y = 1.75, 10.1, 0.25 do eL[#eL + 1] = V(-hw(y), y, 0); eR[#eR + 1] = V(hw(y), y, 0) end
	glow:tube(eL, 0.018, C(255, 255, 255), { seg = 4, sub = 1 })
	glow:tube(eR, 0.018, C(255, 255, 255), { seg = 4, sub = 1 })
	-- orbiting prisms
	for k = 1, 8 do
		local pb = M.newBuilder(Enum.Material.Neon)
		local y = 2.3 + k * 0.85
		pb.anim = 'orbit'; pb.axis = V(0, y, 0); pb.speed = (k % 2 == 0) and 1.3 or -1.7; pb.phase = k * 0.8
		pb.tilt = CFrame.Angles(math.rad((k % 3 - 1) * 20), 0, 0)
		local R = 0.62 - k * 0.03
		local col = lerpList(rainbow, (k - 1) / 7)
		local c = V(R, y, 0)
		pb:tube({ c - V(0, 0.13, 0), c, c + V(0, 0.13, 0) }, { { 0, 0.06 }, { 0.5, 0.06 }, { 1, 0.06 } }, col, { seg = 3, sub = 1 })
		list[#list + 1] = pb
	end
	-- pulsing diamond core
	local core = M.newBuilder(Enum.Material.Neon); core.anim = 'pulse'; core.amp = 0.18; core.speed = 3
	core:gem(V(0, 1.45, 0), 0.17, 0.26, 0.17, C(255, 255, 255))
	list[#list + 1] = core
	local halo = M.newBuilder(Enum.Material.Neon); halo.anim = 'spin'; halo.speed = 1.5; halo.tilt = CFrame.Angles(math.rad(90), 0, 0)
	torus(halo, V(0, 1.45, 0), 0.42, 0.025, 36, 4, rainbow)
	list[#list + 1] = halo
	for _, s in ipairs({ 1, -1 }) do
		local arm = { V(0.2, 1.45), V(0.6, 1.5), V(0.95, 1.7) }
		if s < 0 then arm = mirrorX(arm) end
		glass:tube(arm, { { 0, 0.09 }, { 1, 0 } }, C(230, 230, 240), { seg = 6, d = 0.55 })
	end
	glass:tube({ V(0, 1.2), V(0, 0), V(0, -1.0) }, 0.12, C(235, 235, 245), { seg = 10, d = 0.85 })
	helix(glow, -0.9, 1.1, 0.12, 3, 0.02, C(255, 255, 255))
	glow:gem(V(0, -1.2, 0), 0.1, 0.15, 0.1, C(255, 255, 255))
	return list
end

-- ---------- wave 4 ----------
M.themes['Dragon Spine'] = ColorSequence.new({ ColorSequenceKeypoint.new(0, C(255, 220, 120)), ColorSequenceKeypoint.new(0.5, C(255, 60, 20)), ColorSequenceKeypoint.new(1, C(90, 0, 0)) })
M.themes['Glitch.exe'] = ColorSequence.new({ ColorSequenceKeypoint.new(0, C(0, 255, 255)), ColorSequenceKeypoint.new(0.5, C(255, 255, 255)), ColorSequenceKeypoint.new(1, C(255, 0, 200)) })
M.themes['Leviathan Tide'] = ColorSequence.new(C(220, 255, 255), C(20, 140, 220))

local function gear(b, c, R, teeth, color, hub)
	torus(b, c, R, R * 0.13, 32, 5, color)
	for k = 0, teeth - 1 do
		local a = k / teeth * math.pi * 2
		local d = Vector3.new(math.cos(a), 0, math.sin(a))
		b:gem(c + d * (R * 1.17), R * 0.11, R * 0.09, R * 0.11, color)
	end
	for k = 0, 3 do
		local a = k / 4 * math.pi * 2 + 0.4
		local d = Vector3.new(math.cos(a), 0, math.sin(a))
		b:tube({ c, c + d * R * 0.5, c + d * R }, R * 0.06, color, { seg = 4, sub = 1, up = Vector3.yAxis })
	end
	b:gem(c, R * 0.22, R * 0.15, R * 0.22, hub or color)
end

-- 10) CLOCKWORK REGALIA: the blade is an ornate clock hand (a Breguet hand: slim taper, a hollow ring
--     near the tip with an escapement wheel turning inside it, then a spade point). A full clock face
--     sits at the guard with turning hour / minute / second hands, meshing gears are inset up the blade,
--     a minute ruler is engraved along both edges, a ring of hour marks orbits the blade, the crossguard
--     arms end in gears, and the pommel is an hourglass of glowing sand.
M.themes['Clockwork Regalia'] = ColorSequence.new({ ColorSequenceKeypoint.new(0, C(255, 240, 190)), ColorSequenceKeypoint.new(0.5, C(255, 190, 80)), ColorSequenceKeypoint.new(1, C(60, 220, 255)) })
M.customs['Clockwork Regalia'] = function()
	local list = {}
	local brass = M.newBuilder(Enum.Material.Metal)
	local dark = M.newBuilder(Enum.Material.Metal)
	local ivory = M.newBuilder(Enum.Material.SmoothPlastic)
	local glow = M.newBuilder(Enum.Material.Neon)
	glow.fx = { light = C(255, 200, 110), range = 12, brightness = 1.6, particles = {
		{ color = ColorSequence.new(C(255, 240, 180), C(255, 150, 40)), rate = 14, life = NumberRange.new(0.3, 0.6), speed = NumberRange.new(2, 5), size = NS(0.08, 0), drag = 3, texture = TEX_SPARK, accel = Vector3.new(0, -6, 0) },
		{ color = ColorSequence.new(C(255, 230, 160), C(120, 230, 255)), rate = 10, life = NumberRange.new(1.2, 2.2), speed = NumberRange.new(0.05, 0.3), size = NS(0.06, 0), texture = TEX_SPARK, accel = Vector3.new(0, 0.6, 0) },
		{ color = ColorSequence.new(C(240, 240, 240), C(200, 200, 200)), rate = 6, life = NumberRange.new(1, 1.8), speed = NumberRange.new(0.3, 0.9), size = NS(0.3, 1.1), texture = TEX_SMOKE, transparency = NS(0.65, 1), emission = 0, accel = Vector3.new(0, 1.5, 0), lightInfluence = 1 },
	} }
	list = { brass, dark, ivory, glow }
	local FLAT = CFrame.Angles(math.rad(90), 0, 0) -- XZ-plane helper shapes -> the blade's XY plane
	local function flat(b, fn, center)
		local from = #b.verts + 1
		fn()
		xform(b, from, center, FLAT)
	end
	local BRASS, BRASS2, STEEL, CYAN = C(205, 160, 75), C(170, 120, 55), C(60, 55, 60), C(80, 230, 255)

	-- ---- blade: a Breguet clock hand ----
	local Y0, YR, RR, Y1 = 2.05, 8.75, 0.44, 11.0 -- base, ring centre, ring radius, tip
	local function hw(y)
		if y < YR - RR then return lerpList({ { Y0, 0.36 }, { Y0 + 0.42, 0.36 }, { Y0 + 0.5, 0.3 }, { YR - RR - 0.3, 0.17 }, { YR - RR, 0.2 } }, y) end
		if y < YR + RR then return 0 end
		-- past the ring: a slim neck, then a pierced spade head (two round lobes pinching to a point), then a
		-- long needle, like the hour hand of an old pocket watch
		local u = y - (YR + RR)
		return lerpList({ { 0, 0.13 }, { 0.1, 0.065 }, { 0.2, 0.065 }, { 0.3, 0.17 }, { 0.42, 0.27 }, { 0.53, 0.28 }, { 0.66, 0.17 }, { 0.77, 0.055 }, { 0.86, 0.065 }, { 1.35, 0.04 }, { Y1 - YR - RR - 0.03, 0.012 }, { Y1 - YR - RR, 0 } }, u)
	end
	local function section(y, h)
		local t = math.max(0.025, 0.07 * h / 0.34)
		return { V(-h, y, t * 0.25), V(-h * 0.8, y, t), V(h * 0.8, y, t), V(h, y, t * 0.25), V(h, y, -t * 0.25), V(h * 0.8, y, -t), V(-h * 0.8, y, -t), V(-h, y, -t * 0.25) }
	end
	local rings, cols = {}, {}
	for y = Y0, YR - RR + 0.06, 0.04 do rings[#rings + 1] = section(y, hw(math.min(y, YR - RR))); cols[#cols + 1] = BRASS2:Lerp(BRASS, (y - Y0) / 7) end
	brass:loft(rings, cols, true, true)
	rings, cols = {}, {}
	for y = YR + RR - 0.06, Y1, 0.04 do rings[#rings + 1] = section(y, math.max(0.01, hw(math.max(y, YR + RR)))); cols[#cols + 1] = BRASS end
	brass:loft(rings, cols, true, true)
	-- the hollow ring of the hand, with a beaded rim
	flat(brass, function() torus(brass, V(0, YR, 0), RR, 0.08, 6, 4, BRASS) end, V(0, YR, 0))
	for _, sz in ipairs({ 1, -1 }) do
		flat(dark, function() torus(dark, V(0, YR, 0), RR + 0.055, 0.012, 6, 4, STEEL) end, V(0, YR, 0))
		for k = 0, 5 do
			local a = k / 6 * math.pi * 2
			brass:gem(V(math.cos(a) * RR, YR + math.sin(a) * RR, sz * 0.08), 0.035, 0.035, 0.02, C(240, 200, 110))
		end
	end
	-- escapement wheel turning inside the ring, with a rocking pallet fork over it
	local esc = M.newBuilder(Enum.Material.Neon); esc.anim = 'spin'; esc.speed = 1.4; esc.tilt = FLAT
	gear(esc, V(0, YR, 0), RR * 0.62, 15, CYAN, C(255, 230, 150))
	list[#list + 1] = esc
	local fork = M.newBuilder(Enum.Material.Metal); fork.anim = 'flap'; fork.axis = V(0, YR + RR * 0.95, 0); fork.hinge = Vector3.zAxis; fork.amp = 0.22; fork.speed = 5.5
	fork:tube({ V(-0.2, YR + 0.22, 0.03), V(0, YR + RR * 0.95, 0.03), V(0.2, YR + 0.22, 0.03) }, 0.018, C(230, 190, 100), { seg = 4, sub = 2 })
	list[#list + 1] = fork
	-- edges, engraved minute ruler and spine line
	for _, sx in ipairs({ 1, -1 }) do
		local e = {}
		for y = Y0, YR - RR, 0.2 do e[#e + 1] = V(sx * hw(y), y, 0) end
		dark:tube(e, 0.012, C(120, 80, 40), { seg = 4, sub = 1 })
		local e2 = {}
		for y = YR + RR, Y1 - 0.02, 0.1 do e2[#e2 + 1] = V(sx * hw(y), y, 0) end
		dark:tube(e2, 0.012, C(120, 80, 40), { seg = 4, sub = 1 })
	end
	for _, sz in ipairs({ 1, -1 }) do
		local n = 0
		for y = Y0 + 0.2, YR - RR - 0.15, 0.22 do
			local h = hw(y)
			local t = math.max(0.025, 0.07 * h / 0.34)
			local long = (n % 5 == 0)
			for _, sx in ipairs({ 1, -1 }) do
				local x0 = sx * h * 0.92
				local x1 = sx * h * (long and 0.55 or 0.75)
				dark:tube({ V(x0, y, sz * t * 0.55), V(x1, y, sz * t * 1.02) }, long and 0.011 or 0.007, C(55, 40, 25), { seg = 3, sub = 1 })
			end
			n = n + 1
		end
		-- glowing mainspring spiral at the base of the blade
		local sp = {}
		for i = 0, 70 do
			local a = i / 70 * math.pi * 7
			local r = 0.02 + 0.13 * i / 70
			sp[#sp + 1] = V(math.cos(a) * r, Y0 + 0.45 + math.sin(a) * r, sz * 0.078)
		end
		glow:tube(sp, 0.009, CYAN, { seg = 4, sub = 1 })
		-- centre power line between the gears
		local cl = {}
		for y = Y0 + 0.75, YR - RR - 0.1, 0.25 do cl[#cl + 1] = V(0, y, sz * (math.max(0.025, 0.07 * hw(y) / 0.34) + 0.004)) end
		glow:tube(cl, 0.008, CYAN, { seg = 4, sub = 1 })
		-- the spade head: a pierced window shaped like the head itself, rimmed in dark steel, glowing inside
		local ys = YR + RR
		local function zf(yy) return sz * (math.max(0.025, 0.07 * hw(yy) / 0.34) + 0.004) end
		local win = { { 0, 0.33 }, { 0.08, 0.36 }, { 0.15, 0.43 }, { 0.17, 0.5 }, { 0.13, 0.58 }, { 0.06, 0.65 }, { 0, 0.71 } }
		local wpts = {}
		for i = 1, #win do wpts[#wpts + 1] = V(win[i][1], ys + win[i][2], zf(ys + win[i][2])) end
		for i = #win - 1, 1, -1 do wpts[#wpts + 1] = V(-win[i][1], ys + win[i][2], zf(ys + win[i][2])) end
		dark:tube(wpts, 0.016, C(60, 45, 30), { seg = 4, sub = 3 })
		local wr, wc = {}, {}
		for i = 1, #win do
			local x, yy = win[i][1] * 0.92, ys + win[i][2]
			local zo, zi = zf(yy), zf(yy) - sz * 0.012
			local ring = { V(-x, yy, zo), V(x, yy, zo), V(x, yy, zi), V(-x, yy, zi) }
			if sz < 0 then ring = { ring[4], ring[3], ring[2], ring[1] } end
			wr[#wr + 1] = ring
			wc[#wc + 1] = C(40, 170, 220):Lerp(CYAN, i / #win)
		end
		glow:loft(wr, wc, false, false)
		-- the neck collar and the beads where the head meets the needle
		brass:gem(V(0, ys + 0.15, 0), 0.1, 0.04, 0.06, C(240, 200, 110))
		brass:gem(V(0, ys + 0.81, sz * 0.02), 0.05, 0.05, 0.035, C(240, 200, 110))
		-- a fine glowing line running out along the needle to the point
		glow:tube({ V(0, ys + 0.86, zf(ys + 0.86)), V(0, ys + 1.3, zf(ys + 1.3)), V(0, Y1 - 0.12, zf(Y1 - 0.12)) }, { { 0, 0.008 }, { 1, 0.003 } }, CYAN, { seg = 3, sub = 1 })
	end
	-- a tiny balance wheel ticking back and forth inside the spade window, and a pulsing glint at the point
	local bal = M.newBuilder(Enum.Material.Neon); bal.anim = 'flap'; bal.axis = V(0, YR + RR + 0.5, 0); bal.hinge = Vector3.zAxis; bal.amp = 0.9; bal.speed = 6
	flat(bal, function() torus(bal, V(0, YR + RR + 0.5, 0), 0.075, 0.01, 18, 4, C(255, 230, 150)) end, V(0, YR + RR + 0.5, 0))
	bal:tube({ V(-0.075, YR + RR + 0.5, 0), V(0.075, YR + RR + 0.5, 0) }, 0.008, C(255, 230, 150), { seg = 3, sub = 1 })
	bal:gem(V(0, YR + RR + 0.5, 0), 0.02, 0.02, 0.045, CYAN)
	list[#list + 1] = bal
	local glint = M.newBuilder(Enum.Material.Neon); glint.anim = 'pulse'; glint.speed = 3; glint.amp = 0.4
	glint:gem(V(0, Y1 - 0.05, 0), 0.025, 0.06, 0.025, C(255, 240, 200))
	list[#list + 1] = glint
	-- inset gears up the blade, meshing and turning opposite ways, on both faces
	local gears = { { 3.05, 0.16, 1.7 }, { 3.55, 0.12, -2.3 }, { 4.15, 0.15, 1.8 }, { 4.75, 0.11, -2.5 }, { 5.35, 0.13, 2.1 }, { 5.95, 0.1, -2.8 }, { 6.6, 0.11, 2.4 }, { 7.25, 0.085, -3.2 } }
	for i, gs in ipairs(gears) do
		for _, sz in ipairs({ 1, -1 }) do
			local gb = M.newBuilder(Enum.Material.Metal)
			gb.anim = 'spin'; gb.speed = gs[3] * sz; gb.tilt = FLAT
			gear(gb, V(0, gs[1], sz * (math.max(0.025, 0.07 * hw(gs[1]) / 0.34) + 0.012)), gs[2], math.floor(gs[2] * 70), (i % 2 == 0) and C(215, 175, 90) or C(185, 135, 65), CYAN)
			list[#list + 1] = gb
		end
	end
	-- a ring of twelve hour marks orbiting the blade
	local hr = M.newBuilder(Enum.Material.Neon); hr.anim = 'spin'; hr.speed = 0.7; hr.tilt = CFrame.Angles(math.rad(12), 0, math.rad(-6))
	torus(hr, V(0, 5.6, 0), 0.82, 0.014, 12, 4, C(255, 210, 120))
	for k = 0, 11 do
		local a = k / 12 * math.pi * 2
		local d = Vector3.new(math.cos(a), 0, math.sin(a))
		local p = V(0, 5.6, 0) + d * 0.82
		local bars = (k % 3 == 0) and 2 or 1
		for q = 1, bars do
			local off = Vector3.new(-math.sin(a), 0, math.cos(a)) * ((q - (bars + 1) / 2) * 0.05)
			hr:tube({ p + off - Vector3.yAxis * 0.09, p + off + Vector3.yAxis * 0.09 }, 0.016, C(255, 230, 160), { seg = 4, sub = 1 })
		end
	end
	list[#list + 1] = hr

	-- ---- guard: a clock face with turning hands ----
	local GY, DR = 1.5, 0.66
	ivory:tube({ V(0, GY, -0.055), V(0, GY, 0.055) }, DR, C(245, 238, 220), { seg = 12, sub = 1 })
	flat(brass, function() torus(brass, V(0, GY, 0), DR + 0.05, 0.08, 12, 4, BRASS) end, V(0, GY, 0))
	for _, sz in ipairs({ 1, -1 }) do
		flat(dark, function() torus(dark, V(0, GY, sz * 0.058), DR - 0.05, 0.008, 12, 4, C(60, 45, 35)) end, V(0, GY, sz * 0.058))
		for k = 0, 59 do -- minute track
			local a = k / 60 * math.pi * 2
			local d = V(math.cos(a), math.sin(a), 0)
			if k % 5 ~= 0 then
				dark:gem(V(0, GY, sz * 0.058) + d * (DR - 0.09), 0.008, 0.008, 0.004, C(60, 45, 35))
			end
		end
		for k = 0, 11 do -- hour marks, roman-style strokes, doubled at 12 / 3 / 6 / 9
			local a = math.pi / 2 - k / 12 * math.pi * 2
			local d = V(math.cos(a), math.sin(a), 0)
			local tn = V(-d.Y, d.X, 0)
			local bars = (k % 3 == 0) and 3 or 1
			for q = 1, bars do
				local o = tn * ((q - (bars + 1) / 2) * 0.03)
				dark:tube({ V(0, GY, sz * 0.06) + d * (DR - 0.2) + o, V(0, GY, sz * 0.06) + d * (DR - 0.08) + o }, (k % 3 == 0) and 0.013 or 0.01, C(35, 28, 25), { seg = 3, sub = 1 })
			end
		end
		-- open window showing gears turning behind the dial, under the 12
		flat(dark, function() torus(dark, V(0, GY + 0.3, sz * 0.06), 0.12, 0.012, 6, 4, BRASS) end, V(0, GY + 0.3, sz * 0.06))
		-- hands: hour, minute (both with Breguet rings) and a thin red second hand, turning at different rates
		local function hand(len, w, col, speed, ringAt, z, ph)
			local hb = M.newBuilder(Enum.Material.Metal)
			hb.anim = 'orbit'; hb.axis = V(0, GY, z); hb.speed = speed * sz; hb.tilt = FLAT; hb.phase = ph
			-- built in the XZ plane around the axis; FLAT turns it into the dial plane
			local c = V(0, GY, z)
			hb:tube({ c - V(0, 0, -len * 0.18), c, c + V(0, 0, -len * (ringAt or 1) + w * 2) }, { { 0, w * 0.8 }, { 0.3, w }, { 1, w * 0.5 } }, col, { seg = 4, sub = 1 })
			if ringAt then
				torus(hb, c + V(0, 0, -len * ringAt), w * 2.2, w * 0.45, 16, 4, col)
				hb:tube({ c + V(0, 0, -len * ringAt - w * 2.2), c + V(0, 0, -len) }, { { 0, w * 0.8 }, { 1, 0 } }, col, { seg = 4, sub = 1 })
			end
			hb:gem(c, w * 1.6, w * 1.6, w * 1.6, C(230, 190, 100))
			list[#list + 1] = hb
		end
		hand(0.36, 0.028, C(40, 50, 90), 0.12, 0.62, sz * 0.075, 2.2)
		hand(0.54, 0.022, C(40, 50, 90), 0.75, 0.7, sz * 0.085, -0.9)
		hand(0.58, 0.008, C(200, 40, 40), 3.2, nil, sz * 0.095, 4.1)
	end
	-- gears behind the dial peeking out around the bezel
	for k, gsp in ipairs({ { -0.6, 1.98, 0.2, 1.2 }, { 0.6, 1.98, 0.2, -1.5 } }) do
		local gb = M.newBuilder(Enum.Material.Metal); gb.anim = 'spin'; gb.speed = gsp[4]; gb.tilt = FLAT
		gear(gb, V(gsp[1], gsp[2], 0), gsp[3], math.floor(gsp[3] * 60), (k % 2 == 0) and BRASS or BRASS2, CYAN)
		list[#list + 1] = gb
	end
	-- crown and bow on top of the case (like a pocket watch), where the blade leaves the case
	brass:tube({ V(0, GY + DR + 0.04), V(0, GY + DR + 0.2) }, 0.11, BRASS, { seg = 4, sub = 1 })
	for yy = GY + DR + 0.07, GY + DR + 0.17, 0.05 do torus(dark, V(0, yy, 0), 0.115, 0.012, 4, 3, BRASS2) end
	-- crossguard: straight stepped bars (square section) ending in a square block carrying small gears
	for _, sx in ipairs({ 1, -1 }) do
		brass:tube({ V(sx * (DR + 0.06), GY, 0), V(sx * (DR + 0.36), GY, 0) }, 0.075, BRASS, { seg = 4, sub = 1 })
		brass:tube({ V(sx * (DR + 0.36), GY, 0), V(sx * (DR + 0.56), GY, 0) }, 0.055, BRASS2, { seg = 4, sub = 1 })
		brass:tube({ V(sx * (DR + 0.56), GY - 0.13, 0), V(sx * (DR + 0.56), GY + 0.13, 0) }, 0.13, BRASS, { seg = 4, sub = 1 })
		dark:tube({ V(sx * (DR + 0.36), GY, 0.06), V(sx * (DR + 0.36), GY, -0.06) }, 0.085, STEEL, { seg = 4, sub = 1 })
		for _, gz in ipairs({ 1, -1 }) do
			local gb = M.newBuilder(Enum.Material.Metal); gb.anim = 'spin'; gb.speed = 2 * sx * gz; gb.tilt = FLAT
			gear(gb, V(sx * (DR + 0.56), GY, gz * 0.1), 0.075, 8, C(220, 180, 95), CYAN)
			list[#list + 1] = gb
		end
	end

	-- ---- grip: dark leather between brass bands ----
	dark:tube({ V(0, 1.0), V(0, 0), V(0, -1.0) }, 0.115, C(55, 35, 25), { seg = 8, d = 0.85 })
	for yb = -0.85, 0.85, 0.34 do torus(brass, V(0, yb, 0), 0.125, 0.025, 8, 4, BRASS) end
	-- ---- pommel: an hourglass of glowing sand between brass caps ----
	local HY = -1.55
	brass:tube({ V(0, -1.03), V(0, -1.13) }, 0.2, BRASS, { seg = 4, sub = 1 })
	brass:tube({ V(0, HY - 0.47), V(0, HY - 0.57) }, 0.2, BRASS, { seg = 4, sub = 1 })
	local glass = M.newBuilder(Enum.Material.Glass); glass.transparency = 0.55
	glass:tube({ V(0, -1.13), V(0, HY - 0.1), V(0, HY), V(0, HY + 0.1), V(0, HY - 0.47) }, { { 0, 0.13 }, { 0.42, 0.03 }, { 0.5, 0.025 }, { 0.58, 0.03 }, { 1, 0.13 } }, C(220, 240, 255), { seg = 8, sub = 2 })
	list[#list + 1] = glass
	local sand = M.newBuilder(Enum.Material.Neon); sand.anim = 'swell'; sand.amp = 0.06; sand.speed = 1.5
	sand:tube({ V(0, -1.2), V(0, HY - 0.08) }, { { 0, 0.09 }, { 1, 0.015 } }, C(255, 200, 90), { seg = 12, sub = 1 })
	sand:tube({ V(0, HY - 0.46), V(0, HY - 0.3) }, { { 0, 0.11 }, { 1, 0.02 } }, C(255, 200, 90), { seg = 12, sub = 1 })
	sand:tube({ V(0, HY - 0.06), V(0, HY - 0.3) }, 0.008, C(255, 230, 150), { seg = 4, sub = 1 })
	list[#list + 1] = sand
	for k = 0, 3 do
		local a = k / 4 * math.pi * 2 + math.pi / 4
		brass:tube({ V(math.cos(a) * 0.17, -1.12, math.sin(a) * 0.17), V(math.cos(a) * 0.17, HY - 0.48, math.sin(a) * 0.17) }, 0.022, BRASS2, { seg = 4, sub = 1 })
	end
	brass:tube({ V(0, HY - 0.57), V(0, HY - 0.68) }, 0.1, BRASS, { seg = 4, sub = 1 })
	return list
end

-- 11) DRAGON SPINE: a blade made of vertebrae that slither side to side like a living spine,
--     a dragon skull guard with burning eyes, a claw pommel, fire and embers.
M.customs['Dragon Spine'] = function()
	local list = {}
	local bone = M.newBuilder(Enum.Material.Slate)
	local eyes = M.newBuilder(Enum.Material.Neon)
	eyes.fx = { light = C(255, 80, 20), range = 14, brightness = 3, particles = {
		{ color = ColorSequence.new(C(255, 210, 90), C(200, 20, 0)), rate = 30, life = NumberRange.new(0.4, 0.8), speed = NumberRange.new(0.5, 2), size = NS(0.5, 0.05), texture = TEX_FIRE, accel = Vector3.new(0, 4, 0) },
		{ color = ColorSequence.new(C(255, 160, 60), C(255, 40, 0)), rate = 25, life = NumberRange.new(0.8, 1.6), speed = NumberRange.new(0.5, 1.5), size = NS(0.1, 0), texture = TEX_SPARK, accel = Vector3.new(0, 2, 0) },
	} }
	list[1] = bone; list[2] = eyes
	local BONE, BONED = C(225, 210, 180), C(150, 130, 100)
	local n = 12
	for i = 1, n do
		local seg = M.newBuilder(Enum.Material.Slate)
		seg.anim = 'bob'; seg.dir = Vector3.xAxis; seg.amp = 0.03 + i * 0.006; seg.speed = 3.2; seg.phase = -i * 0.55
		local y0 = 1.75 + (i - 1) * 0.7
		local y1 = y0 + 0.58
		local w = 0.36 * (1 - (i - 1) / n * 0.75)
		local last = (i == n)
		local rings, cols = {}, {}
		local profile = { { 0, 0.55 }, { 0.2, 1 }, { 0.8, 1 }, { 1, last and 0 or 0.55 } }
		for _, pk in ipairs(profile) do
			local y = y0 + (y1 - y0) * pk[1]
			local h = math.max(0.01, w * pk[2])
			rings[#rings + 1] = { V(-h, y, 0), V(-h * 0.4, y, h * 0.35), V(h * 0.4, y, h * 0.35), V(h, y, 0), V(h * 0.4, y, -h * 0.35), V(-h * 0.4, y, -h * 0.35) }
			cols[#cols + 1] = BONED:Lerp(BONE, pk[1])
		end
		seg:loft(rings, cols, true, true)
		if last then
			seg:tube({ V(0, y1 - 0.1), V(0, y1 + 0.3), V(0, y1 + 0.7) }, { { 0, w * 0.6 }, { 1, 0 } }, BONE, { seg = 6, d = 0.4 })
		else
			for _, s in ipairs({ 1, -1 }) do
				local p0 = V(s * w * 0.9, (y0 + y1) / 2, 0)
				seg:tube({ p0, p0 + V(s * w * 0.6, -0.08, 0), p0 + V(s * w * 1.1, -0.25, 0) }, { { 0, 0.05 }, { 1, 0 } }, BONE, { seg = 5, d = 0.6 })
			end
			seg:tube({ V(0, (y0 + y1) / 2, w * 0.3), V(0, (y0 + y1) / 2 - 0.05, w * 0.3 + 0.15), V(0, (y0 + y1) / 2 - 0.18, w * 0.3 + 0.25) }, { { 0, 0.04 }, { 1, 0 } }, BONED, { seg = 5 })
		end
		list[#list + 1] = seg
	end
	-- glowing marrow cord through the spine
	local cord = M.newBuilder(Enum.Material.Neon); cord.anim = 'bob'; cord.dir = Vector3.xAxis; cord.amp = 0.05; cord.speed = 3.2; cord.phase = -3
	local pts = {}
	for y = 1.8, 9.8, 0.4 do pts[#pts + 1] = V(0, y, 0) end
	cord:tube(pts, 0.03, C(255, 80, 20), { seg = 4, sub = 1 })
	list[#list + 1] = cord
	-- skull guard
	local H = V(0, 1.4, 0)
	sphere(bone, H + V(0, 0.05, 0), 0.3, BONE, 9, 12)
	bone:tube({ H + V(0, 0, 0.15), H + V(0, -0.05, 0.4), H + V(0, -0.1, 0.62) }, { { 0, 0.18 }, { 1, 0.08 } }, BONE, { seg = 8, w = 1.3 })
	for _, s in ipairs({ 1, -1 }) do
		bone:tube({ H + V(s * 0.2, 0.15, -0.05), H + V(s * 0.55, 0.35, -0.2), H + V(s * 0.8, 0.75, -0.25), H + V(s * 0.75, 1.1, -0.15) }, { { 0, 0.09 }, { 1, 0 } }, BONED, { seg = 7, sub = 6 })
		bone:tube({ H + V(s * 0.25, -0.05, 0), H + V(s * 0.6, -0.2, 0), H + V(s * 0.85, -0.1, 0) }, { { 0, 0.06 }, { 1, 0 } }, BONE, { seg = 6 })
		eyes:gem(H + V(s * 0.13, 0.1, 0.25), 0.05, 0.035, 0.03, C(255, 90, 20))
	end
	-- grip + claw pommel
	bone:tube({ V(0, 1.15), V(0, 0), V(0, -1.0) }, 0.12, C(70, 40, 25), { seg = 10, d = 0.85 })
	for yb = -0.8, 0.95, 0.3 do torus(bone, V(0, yb, 0), 0.13, 0.02, 14, 4, BONED) end
	for k = 0, 2 do
		local a = k / 3 * math.pi * 2
		local d = Vector3.new(math.cos(a), 0, math.sin(a))
		bone:tube({ V(0, -1.0), V(0, -1.0) + d * 0.2 + V(0, -0.15, 0), V(0, -1.0) + d * 0.22 + V(0, -0.45, 0), V(0, -1.0) + d * 0.08 + V(0, -0.6, 0) }, { { 0, 0.05 }, { 1, 0 } }, C(40, 30, 25), { seg = 5 })
	end
	eyes:gem(V(0, -1.35, 0), 0.08, 0.08, 0.08, C(255, 120, 30))
	return list
end

-- 12) GLITCH.EXE: a corrupted blade that tears apart into jittering slices, with RGB-split edges
--     flickering out of sync, orbiting pixel cubes and cyan/magenta data sparks.
M.customs['Glitch.exe'] = function()
	local list = {}
	local core = M.newBuilder(Enum.Material.Neon)
	core.fx = { light = C(140, 255, 255), range = 12, brightness = 2, particles = {
		{ color = ColorSequence.new({ ColorSequenceKeypoint.new(0, C(0, 255, 255)), ColorSequenceKeypoint.new(0.5, C(255, 255, 255)), ColorSequenceKeypoint.new(1, C(255, 0, 200)) }), rate = 45, life = NumberRange.new(0.2, 0.5), speed = NumberRange.new(1, 4), size = NS(0.12, 0.12), drag = 2, texture = TEX_SPARK, rotSpeed = NumberRange.new(0, 0) },
	} }
	list[1] = core
	local function hw(y) return lerpList({ { 1.6, 0.35 }, { 2.3, 0.42 }, { 7, 0.3 }, { 10.2, 0 } }, y) end
	local cuts = { 1.6, 2.5, 3.2, 4.1, 4.7, 5.6, 6.4, 7.1, 8.0, 8.8, 10.2 }
	for i = 1, #cuts - 1 do
		local y0, y1 = cuts[i], cuts[i + 1] - 0.02
		local slab = M.newBuilder(Enum.Material.SmoothPlastic)
		slab.anim = 'glitch'; slab.amp = 0.14
		local rings, cols = {}, {}
		for _, y in ipairs({ y0, y1 }) do
			local h = math.max(0.01, hw(y)); local t = 0.07 * math.max(0.3, h / 0.35)
			rings[#rings + 1] = { V(-h, y, 0), V(0, y, t), V(h, y, 0), V(0, y, -t) }
			cols[#cols + 1] = C(8, 8, 14)
		end
		slab:loft(rings, cols, true, true)
		list[#list + 1] = slab
		-- RGB split edges on separate flickering layers
		for _, spec in ipairs({ { C(0, 255, 255), 0.035 }, { C(255, 0, 200), -0.035 }, { C(255, 255, 255), 0 } }) do
			local e = M.newBuilder(Enum.Material.Neon)
			e.anim = 'glitch'; e.amp = 0.09
			local l, r = {}, {}
			for _, y in ipairs({ y0, (y0 + y1) / 2, y1 }) do
				local h = math.max(0.01, hw(y))
				l[#l + 1] = V(-h + spec[2], y, 0); r[#r + 1] = V(h + spec[2], y, 0)
			end
			e:tube(l, 0.016, spec[1], { seg = 4, sub = 1 })
			e:tube(r, 0.016, spec[1], { seg = 4, sub = 1 })
			list[#list + 1] = e
		end
	end
	-- orbiting pixel cubes
	for k = 1, 10 do
		local pb = M.newBuilder(Enum.Material.Neon)
		local y = 2 + k * 0.75
		pb.anim = 'orbit'; pb.axis = V(0, y, 0); pb.speed = (k % 2 == 0) and 2.5 or -1.8; pb.phase = k * 1.1
		local s = 0.05 + (k % 3) * 0.02
		local c = V(0.55 + (k % 2) * 0.15, y, 0)
		pb:loft({ { c + V(-s, -s, -s), c + V(s, -s, -s), c + V(s, -s, s), c + V(-s, -s, s) }, { c + V(-s, s, -s), c + V(s, s, -s), c + V(s, s, s), c + V(-s, s, s) } },
			{ (k % 2 == 0) and C(0, 255, 255) or C(255, 0, 200), (k % 2 == 0) and C(0, 255, 255) or C(255, 0, 200) }, true, true)
		list[#list + 1] = pb
	end
	-- hilt: hard-edged block guard with an error-red core
	local guard = M.newBuilder(Enum.Material.SmoothPlastic); guard.anim = 'glitch'; guard.amp = 0.06
	local function box(b, c, sx, sy, sz, col)
		b:loft({ { c + V(-sx, -sy, -sz), c + V(sx, -sy, -sz), c + V(sx, -sy, sz), c + V(-sx, -sy, sz) }, { c + V(-sx, sy, -sz), c + V(sx, sy, -sz), c + V(sx, sy, sz), c + V(-sx, sy, sz) } }, { col, col }, true, true)
	end
	box(guard, V(0, 1.45, 0), 0.9, 0.09, 0.12, C(12, 12, 18))
	box(guard, V(0.75, 1.6, 0), 0.12, 0.2, 0.12, C(12, 12, 18))
	box(guard, V(-0.75, 1.3, 0), 0.12, 0.2, 0.12, C(12, 12, 18))
	list[#list + 1] = guard
	core:gem(V(0, 1.45, 0.13), 0.1, 0.1, 0.04, C(255, 40, 60))
	core:gem(V(0, 1.45, -0.13), 0.1, 0.1, 0.04, C(255, 40, 60))
	local grip = M.newBuilder(Enum.Material.SmoothPlastic)
	box(grip, V(0, 0.1, 0), 0.1, 1.1, 0.1, C(20, 20, 28))
	box(grip, V(0, -1.15, 0), 0.16, 0.12, 0.16, C(12, 12, 18))
	list[#list + 1] = grip
	for yb = -0.8, 0.9, 0.34 do core:gem(V(0, yb, 0.11), 0.06, 0.03, 0.01, (yb * 10 % 2 < 1) and C(0, 255, 255) or C(255, 0, 200)) end
	return list
end

-- 13) LEVIATHAN TIDE: a deep-sea blade wrapped in two counter-rotating water spirals, a cresting wave
--     guard, a pearl pommel, bubbles rising and sea mist.
M.customs['Leviathan Tide'] = function()
	local list = {}
	local sea = M.newBuilder(Enum.Material.SmoothPlastic)
	local foam = M.newBuilder(Enum.Material.Neon)
	foam.fx = { light = C(80, 200, 255), range = 14, brightness = 2, particles = {
		{ color = ColorSequence.new(C(230, 255, 255), C(120, 220, 255)), rate = 30, life = NumberRange.new(1, 1.8), speed = NumberRange.new(0.3, 0.8), size = NS(0.12, 0.2), texture = TEX_SPARK, accel = Vector3.new(0, 2.5, 0), transparency = NS(0.3, 1) },
		{ color = ColorSequence.new(C(160, 230, 255), C(60, 140, 200)), rate = 10, life = NumberRange.new(1.2, 2), speed = NumberRange.new(0.1, 0.4), size = NS(0.6, 1.4), texture = TEX_SMOKE, transparency = NS(0.75, 1), emission = 0.4 },
	} }
	list[1] = sea; list[2] = foam
	local function hw(y) return lerpList({ { 1.7, 0.34 }, { 2.5, 0.42 }, { 7, 0.3 }, { 10.2, 0 } }, y) end
	local rings, cols = {}, {}
	for y = 1.7, 10.2, 0.2 do
		local h = hw(y) * (1 + 0.05 * math.sin(y * 6)); local t = 0.08 * math.max(0.3, h / 0.34)
		rings[#rings + 1] = { V(-h, y, 0), V(0, y, t), V(h, y, 0), V(0, y, -t) }
		cols[#cols + 1] = lerpList({ { 1.7, C(5, 30, 70) }, { 5, C(10, 90, 150) }, { 8.5, C(30, 170, 210) }, { 10.2, C(180, 240, 255) } }, y)
	end
	sea:loft(rings, cols, true, true)
	local eL, eR = {}, {}
	for y = 1.75, 10.1, 0.25 do eL[#eL + 1] = V(-hw(y), y, 0); eR[#eR + 1] = V(hw(y), y, 0) end
	foam:tube(eL, 0.02, C(220, 255, 255), { seg = 4, sub = 1 })
	foam:tube(eR, 0.02, C(220, 255, 255), { seg = 4, sub = 1 })
	-- two counter-rotating water spirals around the blade
	for k, spec in ipairs({ { 2.5, C(90, 220, 255), 0.55 }, { -1.8, C(200, 250, 255), 0.45 } }) do
		local sp = M.newBuilder(Enum.Material.Neon); sp.anim = 'spin'; sp.speed = spec[1]; sp.transparency = 0.25
		local pts = {}
		for i = 0, 90 do
			local t = i / 90
			local y = 2.0 + t * 7.4
			local a = t * math.pi * 2 * 3.5 + k * math.pi
			local r = spec[3] * (1 - t * 0.55)
			pts[#pts + 1] = V(math.cos(a) * r, y, math.sin(a) * r)
		end
		sp:tube(pts, { { 0, 0.05 }, { 0.85, 0.035 }, { 1, 0 } }, spec[2], { seg = 5, sub = 1 })
		list[#list + 1] = sp
	end
	-- cresting wave guard
	for _, s in ipairs({ 1, -1 }) do
		local wave = { V(0.15, 1.4), V(0.55, 1.3), V(0.9, 1.45), V(1.0, 1.75), V(0.85, 1.9), V(0.72, 1.78) }
		if s < 0 then wave = mirrorX(wave) end
		sea:tube(wave, { { 0, 0.11 }, { 0.6, 0.08 }, { 1, 0.02 } }, { { 0, C(10, 70, 130) }, { 1, C(40, 180, 220) } }, { seg = 8, d = 0.6, sub = 6 })
		local crest = {}
		for i, p in ipairs(wave) do crest[i] = p + Vector3.new(0, 0.06, 0.05) end
		foam:tube(crest, { { 0, 0.025 }, { 1, 0 } }, C(230, 255, 255), { seg = 4, d = 0.5 })
	end
	foam:gem(V(0, 1.45, 0), 0.12, 0.16, 0.14, C(120, 230, 255))
	sea:tube({ V(0, 1.2), V(0, 0), V(0, -1.0) }, 0.12, C(10, 40, 70), { seg = 10, d = 0.85 })
	helix(foam, -0.9, 1.1, 0.12, 3, 0.02, C(140, 230, 255))
	sphere(sea, V(0, -1.2, 0), 0.15, C(235, 235, 245), 8, 12)
	return list
end

-- 14b) TACHYON CATALYST (classic), the first version, kept as its own design: glass lab-tube blade full of bubbling
--     glowing reagent, strapped test-tube guard, lab-coat sleeve grip with a swaying cuff, flask pommel.
M.themes['Tachyon Catalyst (classic)'] = ColorSequence.new({ ColorSequenceKeypoint.new(0, C(255, 200, 60)), ColorSequenceKeypoint.new(0.5, C(170, 255, 60)), ColorSequenceKeypoint.new(1, C(150, 70, 255)) })
M.customs['Tachyon Catalyst (classic)'] = function()
	local list = {}
	local glass = M.newBuilder(Enum.Material.Glass); glass.transparency = 0.55
	local metal = M.newBuilder(Enum.Material.Metal)
	local liquid = M.newBuilder(Enum.Material.Neon)
	liquid.fx = { light = C(170, 255, 80), range = 14, brightness = 2.5, particles = {
		{ color = ColorSequence.new(C(220, 255, 140), C(120, 255, 60)), rate = 35, life = NumberRange.new(0.8, 1.5), speed = NumberRange.new(0.2, 0.7), size = NS(0.08, 0.16), texture = TEX_SPARK, accel = Vector3.new(0, 2.2, 0), transparency = NS(0.2, 1) },
		{ color = ColorSequence.new(C(190, 120, 255), C(120, 255, 100)), rate = 10, life = NumberRange.new(1.2, 2), speed = NumberRange.new(0.2, 0.5), size = NS(0.4, 1.3), texture = TEX_SMOKE, transparency = NS(0.7, 1), emission = 0.5, accel = Vector3.new(0, 1.2, 0) },
	} }
	list[1] = glass; list[2] = metal; list[3] = liquid
	local function hw(y) return lerpList({ { 1.7, 0.3 }, { 2.4, 0.34 }, { 8, 0.27 }, { 10.2, 0 } }, y) end
	local rings, cols = {}, {}
	for y = 1.7, 10.2, 0.2 do
		local h = math.max(0.01, hw(y)); local t = h * 0.55
		rings[#rings + 1] = { V(-h, y, 0), V(-h * 0.7, y, t), V(h * 0.7, y, t), V(h, y, 0), V(h * 0.7, y, -t), V(-h * 0.7, y, -t) }
		cols[#cols + 1] = C(220, 245, 230)
	end
	glass:loft(rings, cols, true, false)
	local lr, lc = {}, {}
	for y = 1.8, 8.6, 0.2 do
		local h = hw(y) * 0.62; local t = h * 0.5
		lr[#lr + 1] = { V(-h, y, 0), V(0, y, t), V(h, y, 0), V(0, y, -t) }
		lc[#lc + 1] = lerpList({ { 1.8, C(255, 190, 40) }, { 5, C(160, 255, 60) }, { 8.6, C(160, 80, 255) } }, y)
	end
	liquid:loft(lr, lc, true, true)
	for k = 1, 8 do
		local bb = M.newBuilder(Enum.Material.Neon)
		bb.anim = 'bob'; bb.dir = Vector3.yAxis; bb.amp = 0.35; bb.speed = 1.5 + k * 0.17; bb.phase = k * 0.8
		sphere(bb, V(((k % 3) - 1) * 0.08, 2.4 + k * 0.72, 0.02), 0.045 + (k % 2) * 0.02, C(240, 255, 200), 5, 7)
		list[#list + 1] = bb
	end
	for y = 2.2, 8.4, 0.5 do metal:tube({ V(-hw(y) - 0.01, y, 0.05), V(-hw(y) + 0.12, y, 0.08) }, 0.012, C(40, 40, 50), { seg = 3, sub = 1 }) end
	for _, y in ipairs({ 3.2, 5.6, 8.0 }) do torus(metal, V(0, y, 0), hw(y) + 0.02, 0.025, 20, 4, C(190, 190, 200)) end
	metal:tube({ V(-0.85, 1.5), V(0, 1.45), V(0.85, 1.5) }, 0.07, C(170, 170, 180), { seg = 8 })
	for i, spec in ipairs({ { -0.7, C(255, 200, 60) }, { -0.4, C(150, 70, 255) }, { 0.4, C(120, 255, 80) }, { 0.7, C(255, 90, 180) } }) do
		local x = spec[1]
		glass:tube({ V(x, 1.15), V(x, 1.85) }, 0.07, C(230, 245, 240), { seg = 8, sub = 1 })
		local fl = M.newBuilder(Enum.Material.Neon); fl.anim = 'flicker'; fl.speed = 3 + i; fl.phase = i
		fl:tube({ V(x, 1.18), V(x, 1.55 + (i % 2) * 0.15) }, 0.05, spec[2], { seg = 6, sub = 1 })
		list[#list + 1] = fl
		metal:tube({ V(x, 1.86), V(x, 1.93) }, 0.075, C(140, 90, 50), { seg = 8, sub = 1 })
	end
	metal:tube({ V(0, 1.2), V(0, 0), V(0, -1.0) }, 0.13, C(245, 245, 240), { seg = 10, d = 0.85 })
	for yb = -0.8, 0.95, 0.3 do torus(metal, V(0, yb, 0), 0.135, 0.018, 14, 4, C(215, 215, 210)) end
	local cuff = M.newBuilder(Enum.Material.Fabric)
	cuff.anim = 'flap'; cuff.axis = V(0, -0.95, 0); cuff.hinge = Vector3.xAxis; cuff.amp = 0.35; cuff.speed = 2.4
	cuff:tube({ V(0, -0.95), V(0.05, -1.25), V(0.12, -1.6) }, { { 0, 0.2 }, { 1, 0.16 } }, C(250, 250, 248), { seg = 10, d = 0.6 })
	list[#list + 1] = cuff
	sphere(glass, V(0.12, -1.85, 0), 0.2, C(230, 245, 240), 8, 12)
	local pot = M.newBuilder(Enum.Material.Neon); pot.anim = 'pulse'; pot.speed = 3; pot.amp = 0.1
	sphere(pot, V(0.12, -1.88, 0), 0.14, C(170, 80, 255), 7, 10)
	list[#list + 1] = pot
	return list
end

-- 14) TACHYON CATALYST (rapier, fan-inspired original design, hand-built so the rapier squeeze never
--     crushes it): a needle-thin glass blade full of glowing reagent that shifts yellow -> green -> violet,
--     a double-helix coil twisting inside it, bubbles racing up, graduated measuring marks and copper
--     clamps; a swept hilt made of glass tubing with reagent pulsing through it and a round-flask cup
--     guard sloshing with liquid; a dropper needle tip that keeps beading a glowing drop; an oversized
--     lab-coat sleeve for a grip with a swaying cuff, and a round-bottom flask for a pommel.
M.themes['Tachyon Catalyst'] = ColorSequence.new({ ColorSequenceKeypoint.new(0, C(255, 210, 60)), ColorSequenceKeypoint.new(0.5, C(150, 255, 80)), ColorSequenceKeypoint.new(1, C(160, 80, 255)) })
M.customs['Tachyon Catalyst'] = function()
	local list = {}
	local glass = M.newBuilder(Enum.Material.Glass); glass.transparency = 0.6
	local metal = M.newBuilder(Enum.Material.Metal)
	local copper = M.newBuilder(Enum.Material.Metal)
	local liquid = M.newBuilder(Enum.Material.Neon)
	liquid.fx = { light = C(170, 255, 90), range = 13, brightness = 2.4, particles = {
		-- fizz rising off the reagent
		{ color = ColorSequence.new(C(230, 255, 150), C(130, 255, 70)), rate = 30, life = NumberRange.new(0.7, 1.4), speed = NumberRange.new(0.2, 0.6), size = NS(0.06, 0.12), texture = TEX_SPARK, accel = Vector3.new(0, 2.4, 0), transparency = NS(0.15, 1) },
		-- faint violet vapour
		{ color = ColorSequence.new(C(190, 120, 255), C(130, 255, 110)), rate = 8, life = NumberRange.new(1.2, 2), speed = NumberRange.new(0.1, 0.4), size = NS(0.35, 1.1), texture = TEX_SMOKE, transparency = NS(0.75, 1), emission = 0.5, accel = Vector3.new(0, 1, 0) },
		-- quick yellow streaks: it's fast
		{ color = ColorSequence.new(C(255, 240, 150), C(255, 190, 40)), rate = 16, life = NumberRange.new(0.1, 0.25), speed = NumberRange.new(5, 10), size = NS(0.05, 0), drag = 4, texture = TEX_SPARK },
	} }
	list = { glass, metal, copper, liquid }
	local YELLOW, GREEN, VIOLET, PINK = C(255, 205, 50), C(140, 255, 70), C(165, 80, 255), C(255, 100, 190)
	local GLASSC, COPPER, WHITE = C(225, 245, 240), C(190, 110, 60), C(250, 250, 246)
	local B0, B1, TIP = 1.65, 9.4, 10.05
	local function rr(y) return lerpList({ { B0, 0.105 }, { 2.3, 0.095 }, { 7.6, 0.075 }, { B1, 0.03 } }, y) end
	local function reagent(y) return lerpList({ { B0, YELLOW }, { 4.4, GREEN }, { 7.2, VIOLET }, { B1, C(200, 140, 255) } }, y) end

	-- ---- blade: a slim glass needle with the reagent column inside ----
	local outer, liq = {}, {}
	for y = B0, B1, 0.25 do outer[#outer + 1] = V(0, y, 0) end
	glass:tube(outer, { { 0, rr(B0) }, { 0.3, rr(4) }, { 0.8, rr(7.6) }, { 1, rr(B1) } }, GLASSC, { seg = 10, sub = 1 })
	for y = B0 + 0.05, B1 - 0.35, 0.25 do liq[#liq + 1] = V(0, y, 0) end
	local lc = {}
	for i = 0, 10 do lc[#lc + 1] = { i / 10, reagent(B0 + (B1 - 0.35 - B0) * i / 10) } end
	liquid:tube(liq, { { 0, 0.05 }, { 0.8, 0.04 }, { 1, 0.015 } }, lc, { seg = 8, sub = 1 })
	-- a double helix twisting up through the reagent
	for k, col in ipairs({ YELLOW, VIOLET }) do
		local hx = M.newBuilder(Enum.Material.Neon)
		local pts = {}
		for i = 0, 140 do
			local f = i / 140
			local y = B0 + 0.15 + (B1 - 0.6 - B0) * f
			local a = f * math.pi * 2 * 9 + k * math.pi
			local r = rr(y) * 0.72
			pts[#pts + 1] = V(math.cos(a) * r, y, math.sin(a) * r)
		end
		hx:tube(pts, 0.011, col, { seg = 4, sub = 1 })
		list[#list + 1] = hx
		-- rungs between the strands
		if k == 1 then
			for i = 0, 34 do
				local f = i / 34
				local y = B0 + 0.15 + (B1 - 0.6 - B0) * f
				local a = f * math.pi * 2 * 9
				local r = rr(y) * 0.7
				hx:tube({ V(math.cos(a) * r, y, math.sin(a) * r), V(-math.cos(a) * r, y, -math.sin(a) * r) }, 0.005, WHITE, { seg = 3, sub = 1 })
			end
		end
	end
	-- bubbles racing up the tube at different speeds
	for k = 1, 14 do
		local bb = M.newBuilder(Enum.Material.Neon)
		bb.anim = 'bob'; bb.dir = Vector3.yAxis; bb.amp = 0.45; bb.speed = 1.8 + (k % 5) * 0.5; bb.phase = k * 1.1
		local y = B0 + 0.5 + (k - 1) * 0.5
		local r = rr(y) * 0.45
		sphere(bb, V(math.cos(k * 2.4) * r, y, math.sin(k * 2.4) * r), 0.014 + (k % 3) * 0.008, C(250, 255, 220), 4, 6)
		list[#list + 1] = bb
	end
	-- graduated measuring marks, with a longer mark every fourth
	for i = 0, 22 do
		local y = B0 + 0.4 + i * 0.3
		if y > B1 - 0.6 then break end
		local r = rr(y) + 0.003
		local long = (i % 4 == 0)
		metal:tube({ V(-r * 0.95, y, r * 0.3), V(-r * 0.3, y, r * 0.95) }, long and 0.007 or 0.004, C(30, 30, 40), { seg = 3, sub = 1 })
		if long then metal:tube({ V(-r * 0.95, y, -r * 0.3), V(-r * 0.6, y, -r * 0.8) }, 0.005, C(30, 30, 40), { seg = 3, sub = 1 }) end
	end
	-- copper clamps holding the tube together
	for _, y in ipairs({ 2.15, 4.9, 7.5 }) do
		torus(copper, V(0, y, 0), rr(y) + 0.012, 0.018, 16, 4, COPPER)
		copper:gem(V(rr(y) + 0.03, y, 0), 0.02, 0.025, 0.02, C(150, 85, 45))
	end

	-- ---- tip: a steel dropper needle beading a glowing drop ----
	metal:tube({ V(0, B1 - 0.2, 0), V(0, B1 + 0.2, 0), V(0, TIP, 0) }, { { 0, 0.035 }, { 0.4, 0.022 }, { 1, 0.003 } }, C(205, 210, 220), { seg = 8, sub = 1 })
	torus(copper, V(0, B1 - 0.15, 0), 0.04, 0.012, 12, 4, COPPER)
	local drop = M.newBuilder(Enum.Material.Neon); drop.anim = 'pulse'; drop.speed = 2.2; drop.amp = 0.35
	sphere(drop, V(0, TIP + 0.03, 0), 0.03, GREEN, 5, 7)
	list[#list + 1] = drop

	-- ---- guard: a round-flask cup opening toward the blade, reagent sloshing in the bottom ----
	local CY = 1.42
	do
		local rings, cols = {}, {}
		for i = 0, 7 do
			local th = math.rad(35 + i * 11) -- from near the bottom up to the rim
			local r, y = math.sin(th) * 0.4, CY + 0.12 - math.cos(th) * 0.32
			local ring = {}
			for j = 0, 15 do local a = j / 16 * math.pi * 2; ring[#ring + 1] = V(math.cos(a) * r, y, math.sin(a) * r) end
			rings[#rings + 1] = ring; cols[#cols + 1] = GLASSC
		end
		glass:loft(rings, cols, true, false)
		torus(copper, V(0, CY + 0.12 + 0.02, 0), 0.4, 0.022, 24, 4, COPPER)
	end
	local slosh = M.newBuilder(Enum.Material.Neon); slosh.anim = 'flap'; slosh.axis = V(0, CY - 0.08, 0); slosh.hinge = Vector3.zAxis; slosh.amp = 0.18; slosh.speed = 1.7
	slosh:tube({ V(0, CY - 0.1, 0), V(0, CY - 0.06, 0) }, 0.26, GREEN, { seg = 16, sub = 1 })
	list[#list + 1] = slosh
	-- two little vials strapped to the cup, angled out
	for i, spec in ipairs({ { 1, PINK }, { -1, YELLOW } }) do
		local s = spec[1]
		local base, top = V(s * 0.3, CY - 0.05, 0.18), V(s * 0.52, CY + 0.35, 0.22)
		glass:tube({ base, top }, 0.045, GLASSC, { seg = 8, sub = 1 })
		local fl = M.newBuilder(Enum.Material.Neon); fl.anim = 'swell'; fl.speed = 2 + i; fl.amp = 0.15
		fl:tube({ base + (top - base) * 0.05, base + (top - base) * 0.6 }, 0.032, spec[2], { seg = 6, sub = 1 })
		list[#list + 1] = fl
		copper:tube({ top, top + (top - base).Unit * 0.05 }, 0.05, C(140, 90, 50), { seg = 8, sub = 1 })
	end

	-- ---- swept hilt: a glass tube knuckle-bow from the cup down to the pommel, reagent pulsing through ----
	local bow = { V(0.36, CY - 0.05, 0), V(0.5, 0.9, 0), V(0.46, 0.0, 0), V(0.34, -0.8, 0), V(0.12, -1.3, 0) }
	glass:tube(bow, 0.05, GLASSC, { seg = 8, sub = 6 })
	local flow = M.newBuilder(Enum.Material.Neon); flow.anim = 'flicker'; flow.rate = 0.25
	flow:tube(bow, 0.028, GREEN, { seg = 6, sub = 6 })
	list[#list + 1] = flow
	-- droplets riding down the tube
	local sm = M.smooth(bow, 6)
	for k = 1, 5 do
		local dp = M.newBuilder(Enum.Material.Neon); dp.anim = 'wisp'; dp.speed = 1.2 + k * 0.2; dp.phase = k * 2; dp.amp = 0.02
		sphere(dp, sm[math.floor(#sm * k / 6)], 0.034, YELLOW, 4, 6)
		list[#list + 1] = dp
	end
	-- a second, thinner side ring of copper tubing
	local side = {}
	for i = 0, 12 do local a = math.pi * (0.15 + 0.7 * i / 12); side[#side + 1] = V(-math.cos(a) * 0.05 - 0.05, CY - 0.1 - math.sin(a) * 0.55, math.cos(a) * 0.38) end
	copper:tube(side, 0.018, COPPER, { seg = 5, sub = 2 })

	-- ---- grip: an oversized lab-coat sleeve, cuff swaying ----
	metal:tube({ V(0, 1.2), V(0, 0), V(0, -1.0) }, 0.13, WHITE, { seg = 10, d = 0.85 })
	for yb = -0.8, 0.95, 0.3 do torus(metal, V(0, yb, 0), 0.134, 0.016, 14, 4, C(215, 215, 210)) end
	local cuff = M.newBuilder(Enum.Material.Fabric)
	cuff.anim = 'flap'; cuff.axis = V(0, -0.95, 0); cuff.hinge = Vector3.xAxis; cuff.amp = 0.35; cuff.speed = 2.4
	cuff:tube({ V(0, -0.95), V(0.05, -1.25), V(0.12, -1.6) }, { { 0, 0.2 }, { 1, 0.16 } }, WHITE, { seg = 10, d = 0.6 })
	list[#list + 1] = cuff

	-- ---- pommel: a round-bottom flask with a violet brew ----
	glass:tube({ V(0.12, -1.55, 0), V(0.12, -1.72, 0) }, 0.05, GLASSC, { seg = 8, sub = 1 })
	sphere(glass, V(0.12, -1.86, 0), 0.19, GLASSC, 8, 12)
	local pot = M.newBuilder(Enum.Material.Neon); pot.anim = 'pulse'; pot.speed = 3; pot.amp = 0.1
	sphere(pot, V(0.12, -1.9, 0), 0.13, VIOLET, 7, 10)
	list[#list + 1] = pot
	return list
end

-- ---------- wave 5: as crazy as it gets ----------
local function blade(b, hwList, y0, y1, thick, colList, step)
	local rings, cols = {}, {}
	for y = y0, y1, step or 0.2 do
		local h = math.max(0.01, lerpList(hwList, y)); local t = thick * math.max(0.3, h / hwList[2][2])
		rings[#rings + 1] = { V(-h, y, 0), V(0, y, t), V(h, y, 0), V(0, y, -t) }
		cols[#cols + 1] = lerpList(colList, y)
	end
	b:loft(rings, cols, true, true)
end
local function grip(b, col, wrap)
	b:tube({ V(0, 1.2), V(0, 0), V(0, -1.0) }, 0.12, col, { seg = 10, d = 0.85 })
	for yb = -0.8, 0.95, 0.3 do torus(b, V(0, yb, 0), 0.125, 0.02, 14, 4, wrap) end
end

-- 15) SUPERNOVA CLEAVER: a huge cleaver glowing white-hot at the edge, a star core at the guard that
--     throbs, corona spikes spinning behind it, planets orbiting on tilted paths, solar flare fire.
M.themes['Supernova Cleaver'] = ColorSequence.new({ ColorSequenceKeypoint.new(0, C(255, 255, 230)), ColorSequenceKeypoint.new(0.4, C(255, 170, 40)), ColorSequenceKeypoint.new(1, C(200, 30, 10)) })
M.customs['Supernova Cleaver'] = function()
	local list = {}
	local body = M.newBuilder(Enum.Material.Metal)
	local hot = M.newBuilder(Enum.Material.Neon)
	list[1] = body; list[2] = hot
	-- cleaver: wide, squared tip, dark core fading to molten edge
	local function hw(y) return lerpList({ { 1.7, 0.45 }, { 2.4, 0.75 }, { 8.8, 0.8 }, { 9.9, 0.55 }, { 10.3, 0.0 } }, y) end
	local rings, cols = {}, {}
	for y = 1.7, 10.3, 0.2 do
		local h = math.max(0.01, hw(y)); local t = 0.1
		rings[#rings + 1] = { V(-h * 0.25, y, 0), V(-h * 0.2, y, t), V(h * 0.85, y, t * 0.4), V(h, y, 0), V(h * 0.85, y, -t * 0.4), V(-h * 0.2, y, -t) }
		cols[#cols + 1] = C(25, 15, 20):Lerp(C(80, 30, 15), (y - 1.7) / 8.6)
	end
	body:loft(rings, cols, true, true)
	local edge = {}
	for y = 1.8, 10.2, 0.2 do edge[#edge + 1] = V(hw(y) + 0.02, y, 0) end
	hot:tube(edge, 0.05, { { 0, C(255, 120, 20) }, { 0.5, C(255, 230, 140) }, { 1, C(255, 255, 255) } }, { seg = 5, sub = 1 })
	-- molten cracks
	for k = 1, 9 do
		local y = 2.2 + k * 0.82
		bolt(hot, V(-0.05, y, 0.06), V(hw(y) * 0.8, y + 0.4, 0.06), 0.1, 4, 0.02, C(255, 150, 30))
		bolt(hot, V(-0.05, y + 0.2, -0.06), V(hw(y) * 0.8, y - 0.2, -0.06), 0.1, 4, 0.02, C(255, 150, 30))
	end
	-- star core
	local core = M.newBuilder(Enum.Material.Neon); core.anim = 'pulse'; core.amp = 0.22; core.speed = 4
	core.fx = { light = C(255, 200, 100), range = 20, brightness = 4, particles = {
		{ color = ColorSequence.new(C(255, 250, 200), C(255, 80, 0)), rate = 60, life = NumberRange.new(0.3, 0.7), speed = NumberRange.new(1, 4), size = NS(0.7, 0.1), texture = TEX_FIRE, accel = Vector3.new(0, 3, 0) },
		{ color = ColorSequence.new(C(255, 255, 255), C(255, 180, 60)), rate = 40, life = NumberRange.new(0.4, 1), speed = NumberRange.new(4, 9), size = NS(0.15, 0), drag = 4, texture = TEX_SPARK },
	} }
	sphere(core, V(0, 1.5, 0), 0.32, C(255, 245, 210), 9, 12)
	list[#list + 1] = core
	-- corona: radiating spikes spinning in the blade plane
	local cor = M.newBuilder(Enum.Material.Neon); cor.anim = 'spin'; cor.speed = 1.6; cor.tilt = CFrame.Angles(math.rad(90), 0, 0)
	for k = 0, 11 do
		local a = k / 12 * math.pi * 2
		local d = Vector3.new(math.cos(a), 0, math.sin(a))
		crystal(cor, V(0, 1.5, 0) + d * 0.35, d, (k % 2 == 0) and 0.75 or 0.45, 0.05, (k % 2 == 0) and C(255, 200, 60) or C(255, 110, 20))
	end
	list[#list + 1] = cor
	-- planets on tilted orbits around the core
	for k, spec in ipairs({ { 0.75, 2.2, 20, C(120, 200, 255) }, { 0.95, -1.6, -35, C(255, 90, 60) }, { 1.15, 1.2, 60, C(200, 255, 140) } }) do
		local pl = M.newBuilder(Enum.Material.Neon)
		pl.anim = 'orbit'; pl.axis = V(0, 1.5, 0); pl.speed = spec[2]; pl.tilt = CFrame.Angles(math.rad(spec[3]), 0, math.rad(spec[3] * 0.5)); pl.phase = k * 2
		sphere(pl, V(spec[1], 1.5, 0), 0.08, spec[4], 6, 8)
		torus(pl, V(0, 1.5, 0), spec[1], 0.008, 40, 3, spec[4])
		list[#list + 1] = pl
	end
	grip(body, C(40, 20, 15), C(255, 140, 40))
	sphere(hot, V(0, -1.15, 0), 0.13, C(255, 180, 60), 6, 8)
	return list
end

-- 16) ABYSSAL MAW: the blade is a jaw. Both rows of fangs chomp open and shut, a giant eye at the guard
--     stares and throbs, tentacles writhe out from under it, and abyssal smoke leaks off everything.
M.themes['Abyssal Maw'] = ColorSequence.new({ ColorSequenceKeypoint.new(0, C(255, 60, 120)), ColorSequenceKeypoint.new(0.5, C(120, 20, 160)), ColorSequenceKeypoint.new(1, C(10, 0, 20)) })
M.customs['Abyssal Maw'] = function()
	local list = {}
	local flesh = M.newBuilder(Enum.Material.SmoothPlastic)
	local glow = M.newBuilder(Enum.Material.Neon)
	glow.fx = { light = C(200, 40, 200), range = 12, brightness = 2, particles = {
		{ color = ColorSequence.new(C(60, 0, 80), C(5, 0, 10)), rate = 18, life = NumberRange.new(1.2, 2.2), speed = NumberRange.new(0.2, 0.6), size = NS(0.6, 1.8), texture = TEX_SMOKE, transparency = NS(0.4, 1), emission = 0, lightInfluence = 1 },
		{ color = ColorSequence.new(C(255, 80, 160), C(140, 0, 200)), rate = 20, life = NumberRange.new(0.6, 1.2), speed = NumberRange.new(0.2, 1), size = NS(0.08, 0), texture = TEX_SPARK, accel = Vector3.new(0, -2, 0) },
	} }
	list[1] = flesh; list[2] = glow
	local function hw(y) return lerpList({ { 1.8, 0.38 }, { 3, 0.45 }, { 8, 0.3 }, { 10.2, 0 } }, y) end
	blade(flesh, { { 1.8, 0.3 }, { 3, 0.36 }, { 8, 0.24 }, { 10.2, 0 } }, 1.8, 10.2, 0.1, { { 1.8, C(40, 0, 30) }, { 6, C(70, 10, 50) }, { 10.2, C(20, 0, 20) } })
	-- glowing gullet down the middle
	local g = {}
	for y = 2, 9.4, 0.3 do g[#g + 1] = V(0, y, 0.09) end
	glow:tube(g, 0.03, C(255, 50, 150), { seg = 4, sub = 1 })
	-- jaws: each side is gums + fangs, hinged at the guard and chomping in sync
	for _, s in ipairs({ 1, -1 }) do
		local jaw = M.newBuilder(Enum.Material.SmoothPlastic)
		jaw.anim = 'flap'; jaw.axis = V(0, 1.8, 0); jaw.hinge = Vector3.zAxis; jaw.amp = 0.045; jaw.speed = 5; jaw.phase = (s > 0) and 0 or math.pi
		local gum = {}
		for y = 1.9, 9.9, 0.25 do gum[#gum + 1] = V(s * hw(y), y, 0) end
		jaw:tube(gum, 0.07, C(150, 20, 70), { seg = 6, sub = 1 })
		for y = 2.1, 9.6, 0.34 do
			local h = hw(y)
			local len = 0.18 + 0.12 * math.sin(y * 3.1) ^ 2
			jaw:tube({ V(s * h, y, 0), V(s * (h + len * 0.6), y + 0.04, 0), V(s * (h + len), y + 0.14, 0) }, { { 0, 0.045 }, { 1, 0 } }, C(235, 225, 200), { seg = 5, d = 0.5 })
		end
		list[#list + 1] = jaw
	end
	-- the eye
	local E = V(0, 1.45, 0.05)
	sphere(flesh, E, 0.34, C(230, 220, 210), 9, 12)
	flesh:tube({ E + V(-0.42, 0.05, 0), E + V(0, 0.28, 0.12), E + V(0.42, 0.05, 0) }, 0.06, C(60, 0, 40), { seg = 6 })
	flesh:tube({ E + V(-0.42, -0.05, 0), E + V(0, -0.28, 0.12), E + V(0.42, -0.05, 0) }, 0.06, C(60, 0, 40), { seg = 6 })
	local iris = M.newBuilder(Enum.Material.Neon); iris.anim = 'pulse'; iris.amp = 0.15; iris.speed = 2.5
	sphere(iris, E + V(0, 0, 0.27), 0.13, C(255, 40, 120), 7, 10)
	list[#list + 1] = iris
	sphere(flesh, E + V(0, 0, 0.36), 0.055, C(5, 0, 5), 5, 8)
	-- tentacles: two halves each, swaying on staggered phases so they curl
	for k = 0, 5 do
		local a = (k / 6) * math.pi * 2
		local d = Vector3.new(math.cos(a), -0.5, math.sin(a)).Unit
		local root = V(0, 1.2, 0)
		local hinge = d:Cross(Vector3.yAxis).Unit
		for half = 1, 2 do
			local tb = M.newBuilder(Enum.Material.SmoothPlastic)
			tb.anim = 'flap'; tb.axis = root; tb.hinge = hinge; tb.amp = 0.25 * half; tb.speed = 2.6; tb.phase = k * 1.1 + half * 0.6
			local p0 = root + d * (0.15 + (half - 1) * 0.55)
			local p1 = p0 + d * 0.3 + V(0, -0.08 * half, 0)
			local p2 = p0 + d * 0.6 + V(0, -0.2 * half, 0)
			tb:tube({ p0, p1, p2 }, { { 0, 0.07 / half }, { 1, half == 2 and 0 or 0.045 } }, { { 0, C(80, 10, 60) }, { 1, C(200, 40, 140) } }, { seg = 6 })
			list[#list + 1] = tb
		end
	end
	grip(flesh, C(40, 5, 30), C(150, 20, 70))
	return list
end

-- 17) HYDRA TRINITY: the blade forks into three serpent necks; each head sways on its own, with glowing
--     eyes and fangs, dripping venom.
M.themes['Hydra Trinity'] = ColorSequence.new({ ColorSequenceKeypoint.new(0, C(220, 255, 120)), ColorSequenceKeypoint.new(0.5, C(40, 200, 90)), ColorSequenceKeypoint.new(1, C(10, 60, 40)) })
M.customs['Hydra Trinity'] = function()
	local list = {}
	local scale = M.newBuilder(Enum.Material.SmoothPlastic)
	local venom = M.newBuilder(Enum.Material.Neon)
	list[1] = scale; list[2] = venom
	blade(scale, { { 1.7, 0.36 }, { 2.5, 0.42 }, { 5.6, 0.34 }, { 6.2, 0.4 } }, 1.7, 6.2, 0.1, { { 1.7, C(15, 50, 35) }, { 6.2, C(30, 110, 60) } })
	for y = 2.0, 5.8, 0.35 do
		for _, s in ipairs({ 1, -1 }) do
			scale:gem(V(s * 0.16, y, 0.08 * s), 0.09, 0.07, 0.03, C(50, 150, 80))
		end
	end
	for i, spec in ipairs({ { -1, 0.0 }, { 0, 1.3 }, { 1, 2.6 } }) do
		local s = spec[1]
		local neck = M.newBuilder(Enum.Material.SmoothPlastic)
		neck.anim = 'flap'; neck.axis = V(s * 0.2, 6.1, 0); neck.hinge = Vector3.zAxis; neck.amp = 0.16; neck.speed = 2 + i * 0.35; neck.phase = spec[2]
		local base = V(s * 0.22, 6.0, 0)
		local pts = { base, base + V(s * 0.5, 1.2, 0), base + V(s * 0.2, 2.4, 0), base + V(s * 0.6, 3.4, 0) }
		if s == 0 then pts = { base, V(0.25, 7.3, 0), V(-0.2, 8.6, 0), V(0.05, 9.7, 0) } end
		neck:tube(pts, { { 0, 0.2 }, { 1, 0.13 } }, { { 0, C(30, 110, 60) }, { 1, C(60, 170, 90) } }, { seg = 8, sub = 6 })
		local H = pts[4]
		-- head: snout, horns, fangs
		neck:tube({ H, H + V(0, 0.25, 0.04), H + V(0, 0.55, 0.1) }, { { 0, 0.18 }, { 1, 0.06 } }, C(40, 140, 70), { seg = 8, w = 1.4 })
		for _, hs in ipairs({ 1, -1 }) do
			neck:tube({ H + V(hs * 0.1, 0.05, -0.08), H + V(hs * 0.25, -0.15, -0.2), H + V(hs * 0.3, -0.35, -0.15) }, { { 0, 0.04 }, { 1, 0 } }, C(220, 230, 180), { seg = 5 })
			neck:tube({ H + V(hs * 0.06, 0.45, 0.12), H + V(hs * 0.07, 0.38, 0.22) }, { { 0, 0.025 }, { 1, 0 } }, C(255, 255, 240), { seg = 4 })
		end
		local eye = M.newBuilder(Enum.Material.Neon)
		eye.anim = 'flap'; eye.axis = neck.axis; eye.hinge = neck.hinge; eye.amp = neck.amp; eye.speed = neck.speed; eye.phase = neck.phase
		eye.fx = { light = C(200, 255, 80), range = 6, brightness = 2, particles = {
			{ color = ColorSequence.new(C(220, 255, 100), C(80, 200, 40)), rate = 10, life = NumberRange.new(0.6, 1.1), speed = NumberRange.new(0, 0.3), size = NS(0.1, 0.03), texture = TEX_SPARK, accel = Vector3.new(0, -9, 0) },
		} }
		for _, hs in ipairs({ 1, -1 }) do eye:gem(H + V(hs * 0.11, 0.22, 0.1), 0.04, 0.03, 0.02, C(220, 255, 60)) end
		list[#list + 1] = neck; list[#list + 1] = eye
	end
	-- coiled serpent guard
	torus(scale, V(0, 1.5, 0), 0.5, 0.08, 24, 6, C(30, 110, 60), { n = 8, len = 0.25, r = 0.04, color = C(200, 220, 160) })
	venom:gem(V(0, 1.5, 0.1), 0.12, 0.14, 0.05, C(150, 255, 60))
	grip(scale, C(20, 40, 25), C(60, 160, 80))
	return list
end

-- 18) STORMCALLER: a steel blade caged in lightning that crackles on and off, a spiked rune ring
--     whirling around it, and a thundercloud crown at the tip.
M.themes['Stormcaller'] = ColorSequence.new({ ColorSequenceKeypoint.new(0, C(255, 255, 255)), ColorSequenceKeypoint.new(0.5, C(140, 200, 255)), ColorSequenceKeypoint.new(1, C(80, 60, 255)) })
M.customs['Stormcaller'] = function()
	local list = {}
	local steel = M.newBuilder(Enum.Material.Metal)
	local dark = M.newBuilder(Enum.Material.Metal)
	local arc = M.newBuilder(Enum.Material.Neon)
	arc.fx = { light = C(160, 200, 255), range = 16, brightness = 3, particles = {
		{ color = ColorSequence.new(C(255, 255, 255), C(120, 170, 255)), rate = 40, life = NumberRange.new(0.08, 0.2), speed = NumberRange.new(6, 14), size = NS(0.12, 0), texture = TEX_SPARK },
		{ color = ColorSequence.new(C(200, 230, 255), C(90, 120, 255)), rate = 12, life = NumberRange.new(0.5, 1), speed = NumberRange.new(0.2, 0.8), size = NS(0.05, 0), texture = TEX_SPARK },
		{ color = ColorSequence.new(C(90, 100, 130), C(40, 40, 60)), rate = 6, life = NumberRange.new(1.5, 2.5), speed = NumberRange.new(0.1, 0.4), size = NS(0.6, 1.6), texture = TEX_SMOKE, transparency = NS(0.7, 1), emission = 0, lightInfluence = 1 },
	} }
	list = { steel, dark, arc }
	local FLAT = CFrame.Angles(math.rad(90), 0, 0)
	local WHITE, ICE, VOLT = C(245, 250, 255), C(170, 215, 255), C(110, 150, 255)
	local function ss(a, b, x) x = math.clamp((x - a) / (b - a), 0, 1) return x * x * (3 - 2 * x) end

	-- ---- blade: a zigzag lightning bolt, diamond section with flat faces ----
	local Y0, Y1 = 1.65, 8.6
	local function tri(u) u = u % 1; return (u < 0.5) and (u * 4 - 1) or (3 - u * 4) end
	local function cx(y) return 0.11 * tri((y - 2.3) / 1.9) * ss(2.0, 2.8, y) * (1 - ss(7.6, Y1, y) * 0.7) end
	local function hw(y) return lerpList({ { Y0, 0.24 }, { 2.05, 0.34 }, { 2.5, 0.3 }, { 6.6, 0.25 }, { 7.8, 0.15 }, { Y1, 0.0 } }, y) end
	local function th(y) return math.max(0.02, 0.075 * hw(y) / 0.3) end
	local function zs(x, y) -- surface height of the face at (x, y)
		local h, t, c = hw(y), th(y), cx(y)
		local u = math.abs(x - c) / math.max(1e-3, h)
		return (u < 0.32) and t or t * math.max(0, (1 - u) / 0.68)
	end
	local rings, cols = {}, {}
	for y = Y0, Y1, 0.1 do
		local h, t, c = math.max(0.008, hw(y)), th(y), cx(y)
		rings[#rings + 1] = { V(c - h, y, 0), V(c - h * 0.32, y, t), V(c + h * 0.32, y, t), V(c + h, y, 0), V(c + h * 0.32, y, -t), V(c - h * 0.32, y, -t) }
		cols[#cols + 1] = C(95, 105, 130):Lerp(C(205, 215, 235), (y - Y0) / (Y1 - Y0))
	end
	steel:loft(rings, cols, true, true)
	-- glowing cutting edges
	for _, sx in ipairs({ 1, -1 }) do
		local e = {}
		for y = Y0 + 0.05, Y1 - 0.03, 0.08 do e[#e + 1] = V(cx(y) + sx * (hw(y) - 0.004), y, 0) end
		arc:tube(e, 0.011, ICE, { seg = 4, sub = 1 })
	end
	for _, sz in ipairs({ 1, -1 }) do
		-- fuller grooves flanking a glowing zigzag core channel
		for _, sx in ipairs({ 1, -1 }) do
			local g = {}
			for y = Y0 + 0.3, 7.5, 0.12 do g[#g + 1] = V(cx(y) + sx * hw(y) * 0.27, y, sz * (th(y) + 0.002)) end
			dark:tube(g, 0.012, C(35, 40, 60), { seg = 4, sub = 1 })
		end
		local ch = {}
		local n = 0
		for y = Y0 + 0.35, 7.6, 0.16 do
			n = n + 1
			ch[#ch + 1] = V(cx(y) + ((n % 2 == 0) and 0.035 or -0.035) * hw(y) / 0.3, y, sz * (th(y) + 0.004))
		end
		arc:tube(ch, 0.014, WHITE, { seg = 4, sub = 1 })
		-- rune nodes on the channel: a diamond with a glyph of short strokes
		for k, y in ipairs({ 2.55, 3.45, 4.35, 5.25, 6.15, 7.0 }) do
			local c, t = cx(y), th(y)
			local p = V(c, y, sz * (t + 0.006))
			arc:gem(p, 0.04, 0.06, 0.01, ICE)
			dark:tube({ p + V(-0.06, -0.09, 0), p + V(0, -0.13, 0), p + V(0.06, -0.09, 0) }, 0.006, C(30, 30, 50), { seg = 3, sub = 1 })
			local g = (k % 3)
			if g == 0 then
				arc:tube({ p + V(-0.05, 0.1, 0), p + V(0.02, 0.14, 0), p + V(-0.02, 0.18, 0), p + V(0.05, 0.22, 0) }, 0.006, VOLT, { seg = 3, sub = 1 })
			elseif g == 1 then
				arc:tube({ p + V(0, 0.09, 0), p + V(0, 0.22, 0) }, 0.006, VOLT, { seg = 3, sub = 1 })
				arc:tube({ p + V(-0.05, 0.15, 0), p + V(0.05, 0.19, 0) }, 0.006, VOLT, { seg = 3, sub = 1 })
			else
				arc:tube({ p + V(-0.04, 0.09, 0), p + V(0.04, 0.15, 0), p + V(-0.04, 0.21, 0) }, 0.006, VOLT, { seg = 3, sub = 1 })
			end
		end
		-- branching lightning veins etched across the bevels, forking toward the edges
		for k = 0, 13 do
			local y = 2.2 + k * 0.38
			if y > 7.5 then break end
			local sx = (k % 2 == 0) and 1 or -1
			local c, h = cx(y), hw(y)
			local pts = {}
			local x0 = c + sx * h * 0.3
			for i = 0, 4 do
				local f = i / 4
				local x = x0 + sx * h * 0.62 * f
				local yy = y + f * 0.32 + ((i % 2 == 1) and 0.05 or -0.03)
				pts[#pts + 1] = V(x, yy, sz * (zs(x, yy) + 0.004))
			end
			arc:tube(pts, 0.0075, (k % 3 == 0) and WHITE or ICE, { seg = 3, sub = 1 })
			local m = pts[3]
			local x2 = m.X + sx * h * 0.2
			arc:tube({ m, V(x2, m.Y - 0.12, sz * (zs(x2, m.Y - 0.12) + 0.004)) }, 0.006, VOLT, { seg = 3, sub = 1 })
		end
		-- glinting rivets on the ricasso
		for _, y in ipairs({ 1.8, 1.95 }) do
			for _, sx in ipairs({ 1, -1 }) do steel:gem(V(sx * 0.15, y, sz * (th(y) + 0.005)), 0.02, 0.02, 0.012, C(220, 230, 250)) end
		end
	end

	-- ---- live lightning ----
	-- crackling cage hugging both edges, layers flickering out of sync, each with an arc leaping off
	for k = 1, 6 do
		local lb = M.newBuilder(Enum.Material.Neon); lb.anim = 'flicker'; lb.rate = 0.5; lb.speed = 1; lb.phase = k * 0.7
		local y0 = Y0 + 0.3 + (k - 1) * 1.0
		local y1 = math.min(Y1 - 0.2, y0 + 1.4)
		for _, s in ipairs({ 1, -1 }) do
			bolt(lb, V(cx(y0) + s * (hw(y0) + 0.06), y0, 0.04 * s), V(cx(y1) + s * (hw(y1) + 0.05), y1, -0.04 * s), 0.12, 7, 0.018, (k % 2 == 0) and WHITE or ICE)
		end
		local s = (k % 2 == 0) and 1 or -1
		local ya = y0 + 0.6
		local pa = V(cx(ya) + s * hw(ya), ya, 0)
		local pb = pa + V(s * 0.55, 0.35, 0.08)
		bolt(lb, pa, pb, 0.1, 5, 0.016, WHITE)
		bolt(lb, pa:Lerp(pb, 0.55), pb + V(s * 0.05, -0.35, -0.1), 0.08, 4, 0.011, VOLT)
		list[#list + 1] = lb
	end
	-- forked bolts crackling off the tip
	for k = 1, 2 do
		local tb = M.newBuilder(Enum.Material.Neon); tb.anim = 'flicker'; tb.rate = 0.45; tb.speed = 1.3; tb.phase = k * 2.1
		local tip = V(cx(Y1), Y1, 0)
		local e1 = tip + V((k == 1) and 0.3 or -0.25, 0.7, 0.05)
		bolt(tb, tip, e1, 0.1, 6, 0.016, WHITE)
		bolt(tb, tip:Lerp(e1, 0.4), tip + V((k == 1) and -0.25 or 0.3, 0.5, -0.06), 0.08, 4, 0.011, ICE)
		list[#list + 1] = tb
	end
	-- storm rings spinning around the blade
	local rr = M.newBuilder(Enum.Material.Neon); rr.anim = 'spin'; rr.speed = 3.2; rr.tilt = CFrame.Angles(math.rad(14), 0, math.rad(8))
	torus(rr, V(0, 5.6, 0), 0.68, 0.022, 48, 4, ICE, { n = 10, len = 0.2, r = 0.028, color = WHITE })
	list[#list + 1] = rr
	local rr2 = M.newBuilder(Enum.Material.Neon); rr2.anim = 'spin'; rr2.speed = -2.4; rr2.tilt = CFrame.Angles(math.rad(-12), 0, math.rad(-10))
	torus(rr2, V(0, 3.4, 0), 0.55, 0.018, 40, 4, VOLT, { n = 6, len = 0.16, r = 0.024, color = ICE })
	list[#list + 1] = rr2

	-- ---- guard: storm eye with a spinning vortex, jagged thunder wings ----
	local GY = 1.45
	dark:tube({ V(0, GY, -0.07), V(0, GY, 0.07) }, 0.3, C(45, 50, 75), { seg = 28, sub = 1 })
	local rim = {}
	for i = 0, 40 do local a = i / 40 * math.pi * 2; rim[#rim + 1] = V(math.cos(a) * 0.32, GY + math.sin(a) * 0.32, 0) end
	steel:tube(rim, 0.04, C(175, 185, 210), { seg = 6, sub = 1 })
	for _, sz in ipairs({ 1, -1 }) do
		local vx = M.newBuilder(Enum.Material.Neon); vx.anim = 'spin'; vx.speed = 4 * sz; vx.tilt = FLAT
		for arm = 0, 3 do
			local sp = {}
			for i = 0, 14 do
				local f = i / 14
				local a = arm / 4 * math.pi * 2 + f * 2.6
				local r = 0.03 + 0.24 * f
				sp[#sp + 1] = V(math.cos(a) * r, GY, sz * 0.075 + math.sin(a) * r)
			end
			vx:tube(sp, { { 0, 0.016 }, { 1, 0.004 } }, (arm % 2 == 0) and WHITE or ICE, { seg = 3, sub = 1 })
		end
		list[#list + 1] = vx
	end
	for _, s in ipairs({ 1, -1 }) do
		-- wing shaped like a lightning bolt: out, kick back, out again, up to a point
		local wing = { V(s * 0.3, GY + 0.02), V(s * 0.62, GY + 0.16), V(s * 0.52, GY + 0.2), V(s * 0.86, GY + 0.42), V(s * 0.76, GY + 0.46), V(s * 1.02, GY + 0.82) }
		steel:tube(wing, { { 0, 0.075 }, { 1, 0.008 } }, C(170, 180, 205), { seg = 6, d = 0.45 })
		bolt(arc, V(s * 0.32, GY - 0.03, 0.06), V(s * 0.95, GY + 0.7, 0.06), 0.06, 5, 0.014, ICE)
		bolt(arc, V(s * 0.32, GY - 0.03, -0.06), V(s * 0.95, GY + 0.7, -0.06), 0.06, 5, 0.014, ICE)
		steel:tube({ V(s * 0.25, GY - 0.12), V(s * 0.42, GY - 0.3) }, { { 0, 0.05 }, { 1, 0.008 } }, C(150, 160, 185), { seg = 5, d = 0.5 })
	end

	-- ---- grip: wrapped shaft; the middle is a tesla coil tying both blades together ----
	grip(steel, C(40, 45, 70), C(150, 170, 220))
	local coil = M.newBuilder(Enum.Material.Neon); coil.anim = 'flicker'; coil.rate = 0.3; coil.speed = 1.6
	for _, y in ipairs({ -0.45, 0, 0.45 }) do torus(coil, V(0, y, 0), 0.17, 0.018, 20, 4, ICE) end
	for k = 0, 2 do
		local a = k / 3 * math.pi * 2
		local d = Vector3.new(math.cos(a), 0, math.sin(a)) * 0.17
		bolt(coil, V(0, -0.45, 0) + d, V(0, 0.45, 0) + d, 0.05, 6, 0.008, WHITE)
	end
	list[#list + 1] = coil
	for _, y in ipairs({ -0.62, 0.62 }) do torus(dark, V(0, y, 0), 0.15, 0.03, 16, 5, C(170, 180, 210)) end
	return list
end

-- 5b) RIFT SPLITTER (classic), the first version, kept as its own design: the blade is torn open. Two fractured crystal-steel halves bow apart around
--    a starfield void, their inner edges shattered and glowing; shards float loose inside the tear, lightning
--    jumps across it, phase-echo ghosts of the halves drift out of sync, a portal guard swirls at the centre,
--    shard rings orbit the blade and broken prongs fork off each tip.
M.themes['Rift Splitter (classic)'] = ColorSequence.new({ ColorSequenceKeypoint.new(0, C(240, 255, 255)), ColorSequenceKeypoint.new(0.5, C(60, 210, 255)), ColorSequenceKeypoint.new(1, C(170, 60, 255)) })
M.customs['Rift Splitter (classic)'] = function()
	local list = {}
	local steel = M.newBuilder(Enum.Material.Metal)
	local dark = M.newBuilder(Enum.Material.Metal)
	local core = M.newBuilder(Enum.Material.Neon)
	core.fx = { light = C(120, 170, 255), range = 18, brightness = 3.2, particles = {
		{ color = ColorSequence.new(C(255, 255, 255), C(60, 200, 255)), rate = 55, life = NumberRange.new(0.12, 0.3), speed = NumberRange.new(4, 9), size = NS(0.1, 0), drag = 4, texture = TEX_SPARK },
		{ color = ColorSequence.new(C(190, 120, 255), C(40, 10, 90)), rate = 10, life = NumberRange.new(0.8, 1.4), speed = NumberRange.new(0, 0.25), size = NS(0.5, 1.4), texture = TEX_SMOKE, transparency = NS(0.72, 1), emission = 1 },
		{ color = ColorSequence.new(C(255, 255, 255), C(170, 130, 255)), rate = 18, life = NumberRange.new(1, 2), speed = NumberRange.new(0.05, 0.3), size = NS(0.05, 0), texture = TEX_SPARK },
	} }
	list = { steel, dark, core }
	local FLAT = CFrame.Angles(math.rad(90), 0, 0)
	local WHITE, CYAN, VIOLET, DEEP = C(245, 252, 255), C(70, 215, 255), C(175, 90, 255), C(8, 3, 22)
	local function ss(a, b, x) x = math.clamp((x - a) / (b - a), 0, 1) return x * x * (3 - 2 * x) end

	local Y0, Y1 = 1.75, 9.4
	-- gap between the halves: a lens that bulges open in the middle and pinches toward the tip
	local function gap(y) return 0.05 + 0.34 * math.sin(math.pi * math.clamp((y - Y0) / (Y1 - 0.3 - Y0), 0, 1)) ^ 0.8 end
	local function hw(y) return lerpList({ { Y0, 0.3 }, { 2.3, 0.36 }, { 6.5, 0.27 }, { 8.6, 0.16 }, { Y1, 0.0 } }, y) end
	local function jag(y) local u = (y * 2.6) % 1; return 0.045 * ((u < 0.6) and (u / 0.6) or (1 - (u - 0.6) / 0.4)) end
	local function thick(y) return 0.07 * math.max(0.35, hw(y) / 0.36) end
	-- swept-back fracture teeth along the outer edge
	local function tooth(y) local u = ((y - 2.4) / 0.95) % 1; return 0.17 * ss(2.4, 2.9, y) * (1 - ss(7.6, 8.5, y)) * ((u < 0.85) and (u / 0.85) ^ 1.4 or (1 - (u - 0.85) / 0.15)) end

	-- ---- the two halves (+ glowing shattered inner edges), each breathing apart ----
	for _, s in ipairs({ -1, 1 }) do
		local half = M.newBuilder(Enum.Material.Metal)
		local glow = M.newBuilder(Enum.Material.Neon)
		for _, b in ipairs({ half, glow }) do b.anim = 'bob'; b.dir = Vector3.new(s, 0, 0); b.amp = 0.05; b.speed = 2; b.phase = 0 end
		local rings, cols, inner, outer = {}, {}, {}, {}
		for y = Y0, Y1, 0.05 do
			local g, h, t = gap(y), math.max(0.006, hw(y)), thick(y)
			local xi = s * (g - jag(y) * ss(Y0, Y0 + 0.4, y) * (1 - ss(Y1 - 0.6, Y1, y)))
			local xo = s * (gap(y) + h + tooth(y))
			local m = xi + (xo - xi) * 0.45
			local ring = { V(xi, y, t * 0.35), V(m, y, t), V(xo, y, 0), V(m, y, -t), V(xi, y, -t * 0.35) }
			if s < 0 then local r2 = {} for k = #ring, 1, -1 do r2[#r2 + 1] = ring[k] end ring = r2 end
			rings[#rings + 1] = ring
			cols[#cols + 1] = C(120, 135, 165):Lerp(C(215, 228, 245), (y - Y0) / (Y1 - Y0))
			inner[#inner + 1] = V(xi, y, 0); outer[#outer + 1] = V(xo, y, 0)
		end
		half:loft(rings, cols, true, true)
		glow:tube(inner, 0.022, CYAN, { seg = 4, sub = 1 })
		glow:tube(outer, 0.01, WHITE, { seg = 4, sub = 1 })
		-- reality cracks spreading across both faces from the torn edge
		for _, sz in ipairs({ 1, -1 }) do
			for k = 0, 11 do
				local y = 2.1 + k * 0.58
				if y > 8.5 then break end
				local g, h, t = gap(y), hw(y), thick(y)
				local pts = {}
				for i = 0, 4 do
					local f = i / 4
					local x = g + h * 0.75 * f
					local yy = y + f * 0.38 * ((k % 2 == 0) and 1 or -0.6) + ((i % 2 == 1) and 0.06 or 0)
					local tf = (f < 0.45) and (0.35 + 0.65 * f / 0.45) or (1 - (f - 0.45) / 0.55 * 0.8)
					pts[#pts + 1] = V(s * x, yy, sz * (t * tf + 0.006))
				end
				glow:tube(pts, 0.008, (k % 3 == 0) and VIOLET or CYAN, { seg = 3, sub = 1 })
				local m = pts[3]
				glow:tube({ m, m + V(s * h * 0.18, 0.16, 0) }, 0.006, WHITE, { seg = 3, sub = 1 })
			end
		end
		list[#list + 1] = half; list[#list + 1] = glow
		-- broken prongs forking off the tip of each half
		local tipB = M.newBuilder(Enum.Material.Metal); tipB.anim = 'bob'; tipB.dir = Vector3.new(s, 0, 0); tipB.amp = 0.05; tipB.speed = 2
		for k, d in ipairs({ { 0.55, 1 }, { 0.3, 0.7 } }) do
			local y = Y1 - 1.0 - k * 0.55
			crystal(tipB, V(s * (gap(y) + hw(y) * 0.9), y, 0), Vector3.new(s * d[1], 1, 0), 0.5 * d[2] + 0.2, 0.06, C(200, 215, 240))
		end
		list[#list + 1] = tipB
		-- phase echo: a ghost of the half drifting out of sync
		local echo = M.newBuilder(Enum.Material.Neon); echo.anim = 'bob'; echo.dir = Vector3.new(s, 0.15, 0.3); echo.amp = 0.16; echo.speed = 1.3; echo.phase = (s > 0) and 0 or 1.6
		echo.transparency = 0.78
		local eo = {}
		for i, p in ipairs(outer) do if i % 4 == 1 then eo[#eo + 1] = p + V(s * 0.07, 0, 0) end end
		echo:tube(eo, 0.018, VIOLET, { seg = 4, sub = 1 })
		local ei = {}
		for i, p in ipairs(inner) do if i % 4 == 1 then ei[#ei + 1] = p + V(s * 0.07, 0, 0) end end
		echo:tube(ei, 0.018, CYAN, { seg = 4, sub = 1 })
		list[#list + 1] = echo
	end

	-- ---- the void inside the tear: a black-violet sheet full of stars, rimmed in light ----
	local vr, vc, vL, vR = {}, {}, {}, {}
	for y = Y0 + 0.05, Y1 - 0.35, 0.1 do
		local w = math.max(0.004, gap(y) - 0.075)
		vr[#vr + 1] = { V(-w, y, 0.012), V(w, y, 0.012), V(w, y, -0.012), V(-w, y, -0.012) }
		vc[#vc + 1] = DEEP:Lerp(C(30, 8, 60), 0.5 + 0.5 * math.sin(y * 3))
		vL[#vL + 1] = V(-w, y, 0); vR[#vR + 1] = V(w, y, 0)
	end
	dark:loft(vr, vc, true, true)
	core:tube(vL, 0.009, VIOLET, { seg = 3, sub = 1 })
	core:tube(vR, 0.009, VIOLET, { seg = 3, sub = 1 })
	local rng = Random.new(77)
	for i = 1, 70 do
		local y = rng:NextNumber(Y0 + 0.2, Y1 - 0.5)
		local w = gap(y) - 0.085
		if w > 0.02 then
			local sz = (i % 2 == 0) and 1 or -1
			local r = rng:NextNumber(0.006, 0.016)
			core:gem(V(rng:NextNumber(-w, w), y, sz * 0.014), r, r, 0.004, (i % 5 == 0) and VIOLET or ((i % 3 == 0) and CYAN or WHITE))
		end
	end
	-- a nebula streak running down the tear
	local neb = {}
	for y = Y0 + 0.3, Y1 - 0.6, 0.15 do neb[#neb + 1] = V(math.sin(y * 2.2) * (gap(y) - 0.11) * 0.6, y, 0) end
	local nb = M.newBuilder(Enum.Material.Neon); nb.transparency = 0.55
	nb:tube(neb, { { 0, 0.02 }, { 0.5, 0.045 }, { 1, 0.015 } }, VIOLET, { seg = 5, sub = 1 })
	list[#list + 1] = nb

	-- shards torn loose, drifting inside the rift
	for i = 1, 9 do
		local sh = M.newBuilder(Enum.Material.Neon); sh.anim = 'wisp'; sh.speed = 0.5 + i * 0.07; sh.phase = i * 3.3; sh.amp = 0.035
		local y = Y0 + 0.6 + (i - 1) * 0.72
		local w = gap(y) - 0.1
		crystal(sh, V(((i % 2 == 0) and 0.4 or -0.4) * w, y, 0), Vector3.new((i % 2 == 0) and -0.4 or 0.4, 1, 0.3), 0.18, 0.028, (i % 3 == 0) and WHITE or CYAN)
		list[#list + 1] = sh
	end

	-- lightning leaping across the tear, half-to-half, out of sync
	for k = 1, 6 do
		local lb = M.newBuilder(Enum.Material.Neon); lb.anim = 'flicker'; lb.rate = 0.55; lb.speed = 1; lb.phase = k
		for j = 0, 2 do
			local y = Y0 + 0.5 + ((k - 1) * 3 + j) * 0.38
			if y < Y1 - 0.6 then
				local g = gap(y)
				bolt(lb, V(-g, y, 0.03), V(g, y + 0.25 * ((j % 2 == 0) and 1 or -1), -0.03), 0.07, 6, 0.012, (k % 2 == 0) and WHITE or CYAN)
			end
		end
		-- and arcs spitting off the outer edges into the air
		local s = (k % 2 == 0) and 1 or -1
		local ya = Y0 + 0.8 + k * 1.05
		local pa = V(s * (gap(ya) + hw(ya)), ya, 0)
		bolt(lb, pa, pa + V(s * 0.5, 0.3, 0.1), 0.1, 5, 0.012, VIOLET)
		list[#list + 1] = lb
	end
	-- the tip: the halves' points crackle together, a spark of white where the tear closes
	local tipf = M.newBuilder(Enum.Material.Neon); tipf.anim = 'pulse'; tipf.speed = 5; tipf.amp = 0.25
	crystal(tipf, V(0, Y1 - 0.45, 0), Vector3.yAxis, 0.6, 0.05, WHITE)
	crystal(tipf, V(0, Y1 - 0.45, 0), Vector3.new(0.6, 0.6, 0), 0.25, 0.025, CYAN)
	crystal(tipf, V(0, Y1 - 0.45, 0), Vector3.new(-0.6, 0.6, 0), 0.25, 0.025, CYAN)
	list[#list + 1] = tipf

	-- ---- shard rings orbiting the blade on tilted paths ----
	for i = 1, 3 do
		local ring = M.newBuilder(Enum.Material.Neon); ring.anim = 'spin'; ring.speed = (i % 2 == 0) and -1.6 or 2.2
		ring.tilt = CFrame.Angles(math.rad(18 - i * 12), 0, math.rad(-12 + i * 9))
		local yy = 2.5 + i * 1.75
		local R = 0.85 - i * 0.08
		torus(ring, V(0, yy, 0), R, 0.012, 40, 4, (i == 2) and VIOLET or CYAN)
		for k = 0, 5 do
			local a = k / 6 * math.pi * 2 + i
			local p = V(math.cos(a) * R, yy, math.sin(a) * R)
			crystal(ring, p - Vector3.new(math.cos(a), 0, math.sin(a)) * 0.04, Vector3.new(math.cos(a), 0.6, math.sin(a)), 0.16, 0.03, (k % 2 == 0) and WHITE or CYAN)
		end
		list[#list + 1] = ring
	end

	-- ---- portal guard: a dark disc swallowing light, a swirling vortex, a ring of event-horizon teeth ----
	local GY = 1.4
	dark:tube({ V(0, GY, -0.06), V(0, GY, 0.06) }, 0.36, DEEP, { seg = 28, sub = 1 })
	local rim = {}
	for i = 0, 6 do local a = i / 6 * math.pi * 2 + math.pi / 6; rim[#rim + 1] = V(math.cos(a) * 0.4, GY + math.sin(a) * 0.4, 0) end
	steel:tube(rim, 0.05, C(150, 165, 200), { seg = 6, sub = 1 })
	for i = 1, 6 do steel:gem(rim[i], 0.06, 0.06, 0.06, C(200, 215, 240)) end
	for _, sz in ipairs({ 1, -1 }) do
		local vx = M.newBuilder(Enum.Material.Neon); vx.anim = 'spin'; vx.speed = 3 * sz; vx.tilt = FLAT
		for arm = 0, 4 do
			local sp = {}
			for i = 0, 16 do
				local f = i / 16
				local a = arm / 5 * math.pi * 2 + f * 3.2
				local r = 0.02 + 0.3 * f
				sp[#sp + 1] = V(math.cos(a) * r, GY, sz * 0.068 + math.sin(a) * r)
			end
			vx:tube(sp, { { 0, 0.004 }, { 0.6, 0.016 }, { 1, 0.003 } }, (arm % 2 == 0) and CYAN or VIOLET, { seg = 3, sub = 1 })
		end
		list[#list + 1] = vx
	end
	local teeth = M.newBuilder(Enum.Material.Neon); teeth.anim = 'spin'; teeth.speed = -1.2; teeth.tilt = FLAT
	torus(teeth, V(0, GY, 0), 0.5, 0.016, 40, 4, CYAN, { n = 12, len = 0.16, r = 0.026, color = WHITE })
	list[#list + 1] = teeth
	core:gem(V(0, GY, 0), 0.06, 0.06, 0.09, WHITE)
	-- shattered wings: shards fanning out from the portal
	for _, s in ipairs({ 1, -1 }) do
		for k, d in ipairs({ { 1, 0.15, 0.62 }, { 1, 0.75, 0.5 }, { 0.55, 1, 0.38 } }) do
			local base = V(s * 0.38, GY + (k - 2) * 0.08, 0)
			crystal(steel, base, Vector3.new(s * d[1], d[2], 0), d[3], 0.06, C(170, 185, 215))
			crystal(core, base + V(0, 0, 0.045), Vector3.new(s * d[1], d[2], 0), d[3] * 0.85, 0.014, CYAN)
			crystal(core, base + V(0, 0, -0.045), Vector3.new(s * d[1], d[2], 0), d[3] * 0.85, 0.014, CYAN)
		end
	end

	-- ---- grip: the centre of the staff, a caged singularity between two collars ----
	grip(steel, C(30, 30, 52), C(130, 150, 210))
	local cage = M.newBuilder(Enum.Material.Neon); cage.anim = 'spin'; cage.speed = 2.5
	for _, y in ipairs({ -0.3, 0.3 }) do torus(cage, V(0, y, 0), 0.19, 0.016, 20, 4, VIOLET) end
	for k = 0, 3 do
		local a = k / 4 * math.pi * 2
		local d = Vector3.new(math.cos(a), 0, math.sin(a)) * 0.19
		cage:tube({ V(0, -0.3, 0) + d, V(0, 0, 0) + d * 1.25, V(0, 0.3, 0) + d }, 0.012, CYAN, { seg = 3 })
	end
	list[#list + 1] = cage
	local orb = M.newBuilder(Enum.Material.Neon); orb.anim = 'swell'; orb.speed = 4; orb.amp = 0.3
	sphere(orb, V(0, 0, 0), 0.14, VIOLET, 8, 12)
	list[#list + 1] = orb
	for _, y in ipairs({ -0.62, 0.62 }) do torus(steel, V(0, y, 0), 0.16, 0.035, 6, 4, C(170, 185, 215)) end
	return list
end

-- 5) RIFT SPLITTER (twinblade): the blade IS a tear in space. A jagged, lightning-shaped fissure runs
--    from the guard to past the tip; the dark steel on either side has been wrenched apart along it, its
--    torn edges ragged like broken glass and white-hot where reality gave way. Through the opening: deep
--    void and stars. Chunks of the blade are breaking off and drifting into the tear, arcs snap across it,
--    and the crack keeps splitting the air beyond the point. Even the guard is cracked in two.
M.themes['Rift Splitter'] = ColorSequence.new({ ColorSequenceKeypoint.new(0, C(255, 255, 255)), ColorSequenceKeypoint.new(0.45, C(120, 200, 255)), ColorSequenceKeypoint.new(1, C(150, 40, 255)) })
M.customs['Rift Splitter'] = function()
	local list = {}
	local steel = M.newBuilder(Enum.Material.Metal)
	local dark = M.newBuilder(Enum.Material.Metal)
	local core = M.newBuilder(Enum.Material.Neon)
	core.fx = { light = C(150, 120, 255), range = 16, brightness = 2.6, particles = {
		-- motes of light leaking out of the tear and drifting off
		{ color = ColorSequence.new(C(255, 255, 255), C(140, 110, 255)), rate = 22, life = NumberRange.new(0.8, 1.6), speed = NumberRange.new(0.1, 0.5), size = NS(0.07, 0), texture = TEX_SPARK, drag = 1 },
		-- dark void smoke seeping out
		{ color = ColorSequence.new(C(60, 20, 120), C(5, 0, 15)), rate = 8, life = NumberRange.new(1, 1.8), speed = NumberRange.new(0, 0.2), size = NS(0.4, 1.1), texture = TEX_SMOKE, transparency = NS(0.75, 1) },
		-- the odd crackle
		{ color = ColorSequence.new(C(255, 255, 255), C(90, 200, 255)), rate = 14, life = NumberRange.new(0.08, 0.2), speed = NumberRange.new(3, 7), size = NS(0.06, 0), drag = 5, texture = TEX_SPARK },
	} }
	list = { steel, dark, core }
	local WHITE, ICE, CYAN, VIOLET, DEEP = C(255, 255, 255), C(200, 235, 255), C(90, 200, 255), C(150, 70, 255), C(3, 1, 10)
	local rng = Random.new(1337)

	local Y0, Y1 = 1.8, 9.5
	-- the fissure's centre line zig-zags like a lightning crack, pinned straight at the guard and the tip
	local centre = { { Y0, 0 } }
	do
		local y, sgn = Y0 + 0.45, 1
		while y < Y1 - 0.5 do
			centre[#centre + 1] = { y, sgn * rng:NextNumber(0.05, 0.12) }
			y += rng:NextNumber(0.4, 0.75); sgn = -sgn
		end
		centre[#centre + 1] = { Y1, 0 }
	end
	local function cx(y) return lerpList(centre, y) end
	-- half-width of the opening: rips open fast above the guard, widest in the middle, closing at the point
	local function ho(y) return lerpList({ { Y0, 0 }, { Y0 + 0.3, 0.08 }, { 2.9, 0.23 }, { 4.8, 0.29 }, { 6.6, 0.27 }, { 8.3, 0.15 }, { Y1 - 0.3, 0.03 }, { Y1, 0 } }, y) end
	-- each torn edge has its own broken-glass teeth: sharp alternating notches of random size
	local function teeth()
		local n, y, hi = {}, Y0, true
		while y < Y1 + 0.3 do
			n[#n + 1] = { y, hi and rng:NextNumber(0.55, 1) or rng:NextNumber(0, 0.2) }
			y += rng:NextNumber(0.1, 0.28); hi = not hi
		end
		return n
	end
	local TEETH = { [-1] = teeth(), [1] = teeth() }
	local function fade(y) return math.clamp((y - Y0) / 0.5, 0, 1) * math.clamp((Y1 - y) / 0.6, 0, 1) end
	local function xi(s, y) return cx(y) + s * (ho(y) + 0.1 * lerpList(TEETH[s], y) * fade(y)) end
	-- width of the steel either side, with a few chunks bitten out of the outer edge
	local function pw(y) return lerpList({ { Y0, 0.3 }, { 2.4, 0.34 }, { 6.5, 0.26 }, { 8.6, 0.15 }, { Y1, 0.0 } }, y) end
	local CHIPS = { [-1] = { 2.9, 4.7, 7.5 }, [1] = { 3.6, 5.6, 7.0 } }
	local function chip(s, y)
		local d = 0
		for _, c in ipairs(CHIPS[s]) do d = math.max(d, 0.09 * math.max(0, 1 - math.abs(y - c) / 0.16)) end
		return d
	end
	local function thick(y) return 0.075 * math.max(0.35, pw(y) / 0.34) end

	-- ---- the two wrenched-apart halves ----
	local INNER = {}
	for _, s in ipairs({ -1, 1 }) do
		local half = M.newBuilder(Enum.Material.Metal)
		local rings, cols, inner = {}, {}, {}
		for y = Y0, Y1 + 1e-6, 0.035 do
			local a = xi(s, y)
			local b = cx(y) * 0.4 + s * (ho(y) + math.max(0.005, pw(y) - chip(s, y)))
			if s * (b - a) < 0.03 then b = a + s * 0.03 end
			local t = thick(y)
			local m = a + (b - a) * 0.4
			local ring = { V(a, y, t * 0.2), V(m, y, t), V(b, y, 0), V(m, y, -t), V(a, y, -t * 0.2) }
			if s < 0 then local r2 = {} for k = #ring, 1, -1 do r2[#r2 + 1] = ring[k] end ring = r2 end
			rings[#rings + 1] = ring
			-- dark steel, scorched near the guard, colder toward the point
			cols[#cols + 1] = C(34, 32, 46):Lerp(C(78, 86, 112), (y - Y0) / (Y1 - Y0))
			inner[#inner + 1] = V(a, y, 0)
		end
		half:loft(rings, cols, true, true)
		list[#list + 1] = half
		INNER[s] = inner

		-- the torn edge, white-hot where space gave way (no smoothing: it stays jagged)
		local glow = M.newBuilder(Enum.Material.Neon)
		local edge = {}
		for i, p in ipairs(inner) do if i % 2 == 1 then edge[#edge + 1] = p end end
		glow:tube(edge, { { 0, 0.012 }, { 0.15, 0.024 }, { 0.85, 0.022 }, { 1, 0.006 } }, { { 0, ICE }, { 0.5, WHITE }, { 1, ICE } }, { seg = 5, sub = 1 })
		list[#list + 1] = glow
		-- light bleeding off that edge into the void (a soft, see-through halo)
		local bleed = M.newBuilder(Enum.Material.Neon); bleed.transparency = 0.6
		local bl = {}
		for i, p in ipairs(inner) do if i % 3 == 1 then bl[#bl + 1] = p - V(s * 0.03, 0, 0) end end
		bleed:tube(bl, { { 0, 0.02 }, { 0.2, 0.05 }, { 0.8, 0.045 }, { 1, 0.01 } }, { { 0, CYAN }, { 0.5, VIOLET }, { 1, CYAN } }, { seg = 5, sub = 1 })
		list[#list + 1] = bleed

		-- stress fractures running out from the tear across both faces, forking as they go
		local cracks = M.newBuilder(Enum.Material.Neon)
		for _, sz in ipairs({ 1, -1 }) do
			local y = Y0 + 0.35 + rng:NextNumber(0, 0.3)
			while y < Y1 - 1.1 do
				local a = xi(s, y)
				local b = cx(y) * 0.4 + s * (ho(y) + pw(y))
				local reach = rng:NextNumber(0.5, 0.85)
				local pts, yy = {}, y
				for i = 0, 4 do
					local f = i / 4 * reach
					local x = a + (b - a) * f
					local tf = (f < 0.4) and (0.2 + 0.8 * f / 0.4) or (1 - (f - 0.4) / 0.6)
					pts[#pts + 1] = V(x, yy, sz * (thick(yy) * tf + 0.005))
					yy += rng:NextNumber(-0.08, 0.16)
				end
				cracks:tube(pts, { { 0, 0.011 }, { 1, 0.003 } }, { { 0, WHITE }, { 1, VIOLET } }, { seg = 3, sub = 1 })
				local m, f2 = pts[3], 0.45
				local bx = a + (b - a) * math.min(0.95, reach + 0.15)
				cracks:tube({ m, V(m.X + (bx - m.X) * f2, m.Y + rng:NextNumber(0.1, 0.22), m.Z) }, { { 0, 0.007 }, { 1, 0.002 } }, CYAN, { seg = 3, sub = 1 })
				y += rng:NextNumber(0.55, 0.95)
			end
		end
		list[#list + 1] = cracks
	end

	-- ---- the void showing through the tear ----
	local vr, vc = {}, {}
	for i = 1, #INNER[1] do
		local L, R = INNER[-1][i], INNER[1][i]
		local y = L.Y
		local l, r = L.X - 0.02, R.X + 0.02
		if r - l < 0.01 then local c = (l + r) / 2; l, r = c - 0.005, c + 0.005 end
		vr[#vr + 1] = { V(l, y, 0.011), V(r, y, 0.011), V(r, y, -0.011), V(l, y, -0.011) }
		vc[#vc + 1] = DEEP:Lerp(C(28, 6, 52), 0.5 + 0.5 * math.sin(y * 2.3))
	end
	dark:loft(vr, vc, true, true)
	-- stars deep inside it
	for i = 1, 110 do
		local y = rng:NextNumber(Y0 + 0.25, Y1 - 0.4)
		local h = ho(y) - 0.03
		if h > 0.02 then
			local r = rng:NextNumber(0.005, 0.014)
			local col = (i % 6 == 0) and VIOLET or ((i % 4 == 0) and CYAN or WHITE)
			for _, sz in ipairs({ 1, -1 }) do core:gem(V(cx(y) + rng:NextNumber(-h, h), y, sz * 0.013), r, r, 0.003, col) end
		end
	end
	-- a faint violet haze hanging in the opening (wide and soft, not lines)
	local haze = M.newBuilder(Enum.Material.Neon); haze.transparency = 0.86
	local hr, hc = {}, {}
	for y = Y0 + 0.3, Y1 - 0.5, 0.08 do
		local h = math.max(0.004, ho(y) * 0.7)
		hr[#hr + 1] = { V(cx(y) - h, y, 0.02), V(cx(y) + h, y, 0.02), V(cx(y) + h, y, -0.02), V(cx(y) - h, y, -0.02) }
		hc[#hc + 1] = VIOLET:Lerp(C(40, 90, 255), 0.5 + 0.5 * math.sin(y * 1.3))
	end
	haze:loft(hr, hc, true, true)
	list[#list + 1] = haze

	-- ---- chunks of the blade breaking off the torn edges and drifting into the tear ----
	for i = 1, 14 do
		local s = (i % 2 == 0) and 1 or -1
		local y = Y0 + 0.5 + (i - 1) * (Y1 - Y0 - 1.3) / 13 + rng:NextNumber(-0.15, 0.15)
		local h = ho(y)
		if h > 0.08 then
			local glowing = (i % 3 == 0)
			local ch = M.newBuilder(glowing and Enum.Material.Neon or Enum.Material.Metal)
			ch.anim = 'wisp'; ch.speed = rng:NextNumber(0.25, 0.6); ch.phase = i * 2.7; ch.amp = 0.02
			local p = V(xi(s, y) - s * rng:NextNumber(0.04, h * 0.75), y, rng:NextNumber(-0.04, 0.04))
			local sz = rng:NextNumber(0.035, 0.085)
			local from = #ch.verts + 1
			ch:gem(p, sz, sz * rng:NextNumber(1.2, 2), sz * 0.3, glowing and ICE or C(70, 76, 100))
			xform(ch, from, p, CFrame.Angles(rng:NextNumber(-0.6, 0.6), rng:NextNumber(-1, 1), rng:NextNumber(-1.2, 1.2)))
			list[#list + 1] = ch
		end
	end

	-- ---- arcs snapping across the gap, out of sync ----
	for k = 1, 6 do
		local lb = M.newBuilder(Enum.Material.Neon); lb.anim = 'flicker'; lb.rate = 0.6; lb.phase = k
		for j = 0, 1 do
			local y = Y0 + 0.7 + (k - 1) * 1.05 + j * 0.45
			if y < Y1 - 0.9 and ho(y) > 0.06 then
				bolt(lb, V(xi(-1, y) + 0.02, y, 0.02), V(xi(1, y + 0.2) - 0.02, y + 0.2, -0.02), 0.06, 6, 0.008, (k % 2 == 0) and WHITE or CYAN)
			end
		end
		list[#list + 1] = lb
	end


	-- ======== the crazy part: reality around the tear is coming apart ========
	-- chromatic ghosts of the torn edges, glitching in and out of place (cyan one way, magenta the other)
	for _, s in ipairs({ -1, 1 }) do
		for k, spec in ipairs({ { 0.045, CYAN }, { -0.045, C(255, 60, 200) } }) do
			local gh = M.newBuilder(Enum.Material.Neon); gh.anim = 'glitch'; gh.amp = 0.09; gh.transparency = 0.35
			local pts = {}
			for i, p in ipairs(INNER[s]) do if i % 3 == 1 then pts[#pts + 1] = p + V(s * spec[1], 0, 0.03 * k) end end
			gh:tube(pts, 0.012, spec[2], { seg = 3, sub = 1 })
			list[#list + 1] = gh
		end
	end
	-- fractures splitting the air itself: forked cracks that flash on and off all around the blade
	local function forked(b, p0, dir, len, col)
		local pts, p = { p0 }, p0
		for i = 1, 4 do
			p = p + dir * (len / 4) + V(rng:NextNumber(-0.06, 0.06), rng:NextNumber(-0.06, 0.06), rng:NextNumber(-0.05, 0.05))
			pts[#pts + 1] = p
			if i == 2 or i == 3 then
				local bd = (dir + V(rng:NextNumber(-0.8, 0.8), rng:NextNumber(-0.5, 0.8), 0)).Unit
				b:tube({ p, p + bd * len * 0.22, p + bd * len * 0.4 + V(0, 0.03, 0) }, { { 0, 0.008 }, { 1, 0.002 } }, col, { seg = 3, sub = 1 })
			end
		end
		b:tube(pts, { { 0, 0.014 }, { 1, 0.003 } }, col, { seg = 3, sub = 1 })
	end
	for k = 1, 10 do
		local s = (k % 2 == 0) and 1 or -1
		local y = Y0 + 0.5 + (k - 1) * (Y1 - Y0 - 1.2) / 9
		local ac = M.newBuilder(Enum.Material.Neon); ac.anim = 'flicker'; ac.rate = rng:NextNumber(0.55, 0.85); ac.phase = k
		local edgeX = cx(y) * 0.4 + s * (ho(y) + pw(y))
		local dir = V(s, rng:NextNumber(-0.2, 0.7), rng:NextNumber(-0.4, 0.4)).Unit
		forked(ac, V(edgeX, y, 0), dir, rng:NextNumber(0.35, 0.7), (k % 3 == 0) and VIOLET or ((k % 3 == 1) and WHITE or CYAN))
		list[#list + 1] = ac
	end
	-- the face cracks flare up at random
	for _, s in ipairs({ -1, 1 }) do
		local fl = M.newBuilder(Enum.Material.Neon); fl.anim = 'flicker'; fl.rate = 0.8; fl.phase = s
		for k = 0, 5 do
			local y = Y0 + 0.8 + k * 1.15
			local a = xi(s, y)
			local b = cx(y) * 0.4 + s * (ho(y) + pw(y))
			for _, sz in ipairs({ 1, -1 }) do
				fl:tube({ V(a, y, sz * thick(y) * 0.3), V(a + (b - a) * 0.4, y + 0.1, sz * (thick(y) + 0.008)), V(a + (b - a) * 0.8, y - 0.05, sz * thick(y) * 0.5) }, 0.014, WHITE, { seg = 3, sub = 1 })
			end
		end
		list[#list + 1] = fl
	end
	-- debris being dragged around the blade by the rift's pull, each on its own wobbling path
	for i = 1, 12 do
		local db = M.newBuilder((i % 3 == 0) and Enum.Material.Neon or Enum.Material.Metal)
		db.anim = 'orbit'; db.speed = ((i % 2 == 0) and 1 or -1) * rng:NextNumber(0.8, 2.2)
		db.tilt = CFrame.Angles(rng:NextNumber(-0.5, 0.5), 0, rng:NextNumber(-0.5, 0.5))
		local y = rng:NextNumber(Y0 + 0.8, Y1 - 0.8)
		local r = rng:NextNumber(0.45, 0.8)
		local a = rng:NextNumber(0, math.pi * 2)
		local p = V(math.cos(a) * r, y, math.sin(a) * r)
		local sz = rng:NextNumber(0.03, 0.07)
		local from = #db.verts + 1
		db:gem(p, sz, sz * rng:NextNumber(1.2, 2.2), sz * 0.35, (i % 3 == 0) and ICE or C(60, 64, 88))
		xform(db, from, p, CFrame.Angles(rng:NextNumber(-1, 1), rng:NextNumber(-1, 1), rng:NextNumber(-1, 1)))
		db.axis = V(0, y, 0)
		list[#list + 1] = db
	end
	-- the void's light flickers like it's about to collapse
	local shimmer = M.newBuilder(Enum.Material.Neon); shimmer.anim = 'flicker'; shimmer.rate = 0.75; shimmer.transparency = 0.3
	local sp = {}
	for y = Y0 + 0.4, Y1 - 0.6, 0.18 do sp[#sp + 1] = V(cx(y) + rng:NextNumber(-0.5, 0.5) * ho(y), y, 0.02) end
	shimmer:tube(sp, 0.01, WHITE, { seg = 3, sub = 1 })
	list[#list + 1] = shimmer

	-- ---- the crack doesn't stop at the point: it keeps splitting the air beyond the blade ----
	local tip = {}
	do
		local x, y, sgn = 0, Y1, 1
		tip[1] = V(0, Y1 - 0.15, 0)
		for _ = 1, 6 do
			y += rng:NextNumber(0.1, 0.2); x = sgn * rng:NextNumber(0.02, 0.07); sgn = -sgn
			tip[#tip + 1] = V(x, y, 0)
		end
	end
	core:tube(tip, { { 0, 0.02 }, { 1, 0.002 } }, { { 0, WHITE }, { 1, VIOLET } }, { seg = 4, sub = 1 })
	local spark = M.newBuilder(Enum.Material.Neon); spark.anim = 'flicker'; spark.rate = 0.55
	for k = 3, 5 do
		local p = tip[k]
		local s = (k % 2 == 0) and 1 or -1
		bolt(spark, p, p + V(s * rng:NextNumber(0.12, 0.22), rng:NextNumber(0.05, 0.15), 0), 0.03, 3, 0.006, ICE)
	end
	list[#list + 1] = spark

	-- ---- the guard, cracked clean in two and pushed apart, the tear glowing between the halves ----
	for _, s in ipairs({ -1, 1 }) do
		local rings, cols = {}, {}
		for _, d in ipairs({ { 1.28, 0.36, 0.07 }, { 1.5, 0.58, 0.1 }, { 1.68, 0.5, 0.09 }, { 1.82, 0.36, 0.06 } }) do
			local y, w, t = d[1], d[2], d[3]
			local x0 = s * 0.05
			local ring = { V(x0, y, t), V(s * w, y + 0.05, t * 0.7), V(s * w, y + 0.05, -t * 0.7), V(x0, y, -t) }
			if s < 0 then local r2 = {} for k = #ring, 1, -1 do r2[#r2 + 1] = ring[k] end ring = r2 end
			rings[#rings + 1] = ring; cols[#cols + 1] = C(40, 38, 54)
		end
		steel:loft(rings, cols, true, true)
		-- a jagged chunk missing from each guard half, its broken face glowing
		core:tube({ V(s * 0.05, 1.3, 0.075), V(s * 0.09, 1.45, 0.1), V(s * 0.06, 1.6, 0.09), V(s * 0.08, 1.8, 0.06) }, 0.012, ICE, { seg = 3, sub = 1 })
		core:tube({ V(s * 0.05, 1.3, -0.075), V(s * 0.09, 1.45, -0.1), V(s * 0.06, 1.6, -0.09), V(s * 0.08, 1.8, -0.06) }, 0.012, ICE, { seg = 3, sub = 1 })
	end
	dark:tube({ V(0, 1.25, 0), V(0, 1.85, 0) }, 0.045, DEEP, { seg = 6, sub = 1, d = 0.6 })
	core:tube({ V(0, 1.22, 0), V(0.02, 1.4, 0), V(-0.015, 1.6, 0), V(0, Y0 + 0.05, 0) }, { { 0, 0.006 }, { 0.5, 0.02 }, { 1, 0.014 } }, WHITE, { seg = 4, sub = 1 })

	-- ---- grip: the middle of the staff, dark wrap and a small trapped spark of the void ----
	grip(steel, C(26, 24, 36), C(95, 110, 160))
	for _, y in ipairs({ -0.62, 0.62 }) do torus(steel, V(0, y, 0), 0.155, 0.035, 6, 4, C(70, 74, 96)) end
	local orb = M.newBuilder(Enum.Material.Neon); orb.anim = 'swell'; orb.speed = 2.5; orb.amp = 0.25
	sphere(orb, V(0, 0, 0), 0.13, VIOLET, 6, 10)
	list[#list + 1] = orb
	return list
end

-- 19) KITSUNE NINETAILS (katana): a long curved katana: single edge, shinogi ridge, raised spine,
--     kissaki tip with yokote line, glowing wavy hamon, bo-hi groove, fox-fire horimono engravings,
--     gold habaki, lobed tsuba with gold inlay, long diamond-wrapped tsuka, and nine fox tails
--     blooming from the pommel like a bouquet, tied with a red cord. Fox-fire orbs circle the blade.
M.themes['Kitsune Ninetails'] = ColorSequence.new({ ColorSequenceKeypoint.new(0, C(255, 255, 255)), ColorSequenceKeypoint.new(0.5, C(120, 200, 255)), ColorSequenceKeypoint.new(1, C(60, 90, 255)) })
M.customs['Kitsune Ninetails'] = function()
	local list = {}
	local steel = M.newBuilder(Enum.Material.Metal)
	local dark = M.newBuilder(Enum.Material.Metal)
	local gold = M.newBuilder(Enum.Material.Metal)
	local wrap = M.newBuilder(Enum.Material.Fabric)
	local glow = M.newBuilder(Enum.Material.Neon)
	glow.fx = { light = C(120, 190, 255), range = 10, brightness = 1.5, particles = {
		{ color = ColorSequence.new(C(220, 240, 255), C(90, 140, 255)), rate = 14, life = NumberRange.new(0.5, 1), speed = NumberRange.new(0.1, 0.5), size = NS(0.07, 0), texture = TEX_SPARK, accel = Vector3.new(0, 1, 0) },
	} }
	list = { steel, dark, gold, wrap, glow }

	-- ---- blade geometry ----
	local Y0, Y1 = 1.95, 13.6           -- blade from habaki to tip
	local L = Y1 - Y0
	local KISS = 0.88                   -- where the kissaki (tip section) starts
	local function u(y) return (y - Y0) / L end
	local function curveX(uu) return -0.6 * uu * uu end            -- sori: curves toward the spine (-x)
	local function fullW(uu) return 0.36 - 0.1 * uu end             -- edge-to-spine width
	local function width(uu)
		local w = fullW(uu)
		if uu > KISS then local k = (uu - KISS) / (1 - KISS); w = w * math.max(0.02, 1 - k ^ 1.7) end
		return w
	end
	local function thick(uu) return 0.075 - 0.03 * uu end
	-- spine stays a smooth line; the edge sweeps up to meet it in the tip (fukura)
	local function spineX(uu) return curveX(uu) - fullW(uu) / 2 end
	local function edgeX(uu) return spineX(uu) + width(uu) end
	local function shinogiX(uu) return spineX(uu) + width(uu) * 0.32 end
	local rings, cols = {}, {}
	local steps = 120
	for i = 0, steps do
		local uu = i / steps
		local y = Y0 + uu * L
		local w, t = width(uu), thick(uu) * (uu > KISS and math.max(0.15, 1 - ((uu - KISS) / (1 - KISS)) ^ 2) or 1)
		local sx, ex, shx = spineX(uu), edgeX(uu), shinogiX(uu)
		rings[#rings + 1] = {
			V(ex, y, 0), V(shx, y, t), V(sx + w * 0.04, y, t * 0.62), V(sx, y, 0), V(sx + w * 0.04, y, -t * 0.62), V(shx, y, -t),
		}
		cols[#cols + 1] = C(196, 202, 214):Lerp(C(232, 236, 244), uu)
	end
	steel:loft(rings, cols, true, true)
	-- polished edge band (ha) slightly brighter
	local haL = {}
	for i = 0, steps, 2 do local uu = i / steps; haL[#haL + 1] = V(edgeX(uu) - 0.004, Y0 + uu * L, 0) end
	steel:tube(haL, 0.009, C(245, 248, 255), { seg = 4, sub = 1 })
	-- hamon: wavy temper line between edge and ridge, both faces
	for _, sz in ipairs({ 1, -1 }) do
		local hm = {}
		for i = 0, 220 do
			local uu = i / 220 * 0.985
			local e, sh = edgeX(uu), shinogiX(uu)
			local depth = 0.28 + 0.12 * math.sin(uu * 70) + 0.06 * math.sin(uu * 23 + 1)
			local x = e + (sh - e) * math.clamp(depth, 0.1, 0.6)
			local t = thick(uu) * (uu > KISS and math.max(0.15, 1 - ((uu - KISS) / (1 - KISS)) ^ 2) or 1)
			local z = t * (e - x) / math.max(1e-3, e - sh)
			hm[#hm + 1] = V(x, Y0 + uu * L, sz * (z + 0.006))
		end
		glow:tube(hm, 0.008, C(190, 225, 255), { seg = 4, sub = 1 })
		-- yokote: the line across the blade where the tip starts
		local yy = Y0 + KISS * L
		local ys = { V(edgeX(KISS), yy, sz * 0.004), V(shinogiX(KISS), yy, sz * (thick(KISS) + 0.004)) }
		steel:tube(ys, 0.007, C(150, 155, 170), { seg = 4, sub = 1 })
		-- shinogi ridge line highlight
		local rl = {}
		for i = 0, steps, 3 do local uu = i / steps * KISS; rl[#rl + 1] = V(shinogiX(uu), Y0 + uu * L, sz * (thick(uu) + 0.002)) end
		steel:tube(rl, 0.006, C(250, 252, 255), { seg = 4, sub = 1 })
		-- bo-hi groove along the upper flat, near the spine
		local bh = {}
		for i = 2, math.floor(steps * 0.72), 2 do
			local uu = i / steps
			local x = spineX(uu) + width(uu) * 0.17
			bh[#bh + 1] = V(x, Y0 + uu * L, sz * thick(uu) * 0.78)
		end
		dark:tube(bh, 0.016, C(70, 75, 90), { seg = 5, sub = 1 })
		-- horimono: fox-fire flames engraved near the base, glowing
		for f = 0, 2 do
			local uu = 0.05 + f * 0.05
			local x0 = shinogiX(uu) + 0.02
			local yb = Y0 + uu * L
			local fl = { V(x0, yb, 0), V(x0 + 0.05, yb + 0.12, 0), V(x0 - 0.01, yb + 0.25, 0), V(x0 + 0.04, yb + 0.36, 0) }
			for i, p in ipairs(fl) do fl[i] = p + Vector3.new(0, 0, sz * (thick(uu) * 0.9 + 0.006)) end
			glow:tube(fl, { { 0, 0.012 }, { 0.6, 0.016 }, { 1, 0 } }, C(140, 200, 255), { seg = 4, sub = 4 })
		end
		-- surface height of the flat (between edge and shinogi), so engravings sit right on the steel
		local function flatZ(uu, x)
			local e, sh = edgeX(uu), shinogiX(uu)
			local t = thick(uu) * (uu > KISS and math.max(0.15, 1 - ((uu - KISS) / (1 - KISS)) ^ 2) or 1)
			return t * math.clamp((e - x) / math.max(1e-3, e - sh), 0, 1)
		end
		local function ridgeZ(uu, x) -- shinogi-ji, from the ridge toward the spine
			local sh, sp = shinogiX(uu), spineX(uu)
			local k = math.clamp((sh - x) / math.max(1e-3, sh - sp), 0, 1)
			return thick(uu) * (1 - 0.38 * k)
		end
		-- soe-hi: a second, thinner groove running beside the bo-hi
		local sg = {}
		for i = 4, math.floor(steps * 0.6), 2 do
			local uu = i / steps
			local x = spineX(uu) + width(uu) * 0.26
			sg[#sg + 1] = V(x, Y0 + uu * L, sz * (ridgeZ(uu, x) - 0.004))
		end
		dark:tube(sg, 0.007, C(80, 86, 104), { seg = 4, sub = 1 })
		-- fox-fire vine: a glowing engraved line weaving up the flat, throwing off little flame flicks
		local vine = {}
		for i = 0, 90 do
			local uu = 0.2 + 0.5 * i / 90
			local e, sh = edgeX(uu), shinogiX(uu)
			local x = sh + (e - sh) * (0.55 + 0.17 * math.sin(i * 0.42))
			vine[#vine + 1] = V(x, Y0 + uu * L, sz * (flatZ(uu, x) + 0.005))
			if i % 12 == 6 then
				local x2 = x + (e - sh) * 0.12 * math.cos(i * 0.42)
				local fp = { V(x, Y0 + uu * L, 0), V(x2, Y0 + uu * L + 0.09, 0), V(x2 - 0.01, Y0 + uu * L + 0.17, 0) }
				for k2, p in ipairs(fp) do fp[k2] = p + Vector3.new(0, 0, sz * (flatZ(uu, p.X) + 0.006)) end
				glow:tube(fp, { { 0, 0.009 }, { 0.5, 0.011 }, { 1, 0 } }, C(160, 215, 255), { seg = 4, sub = 3 })
			end
		end
		glow:tube(vine, 0.0065, C(150, 205, 255), { seg = 4, sub = 1 })
		-- curled fox-tail motif engraved on the ridge face near the base
		do
			local uu0 = 0.2
			local cx = (spineX(uu0) + shinogiX(uu0)) / 2
			local cy = Y0 + uu0 * L
			local spi = {}
			for i = 0, 40 do
				local a = i / 40 * math.pi * 3.2
				local r = 0.065 * (1 - i / 48)
				local x = cx + math.cos(a) * r * 0.55
				local y = cy + 0.3 * (i / 40) + math.sin(a) * r
				spi[#spi + 1] = V(x, y, sz * (ridgeZ(uu0 + 0.03 * i / 40, x) + 0.005))
			end
			glow:tube(spi, { { 0, 0.006 }, { 0.6, 0.012 }, { 1, 0 } }, C(170, 220, 255), { seg = 4, sub = 1 })
		end
		-- nie: tiny bright specks scattered along the temper line
		local rngN = Random.new(sz > 0 and 77 or 91)
		for _ = 1, 46 do
			local uu = 0.03 + rngN:NextNumber() * 0.9
			local e, sh = edgeX(uu), shinogiX(uu)
			local x = e + (sh - e) * (0.18 + rngN:NextNumber() * 0.3)
			glow:gem(V(x, Y0 + uu * L, sz * (flatZ(uu, x) + 0.004)), 0.007, 0.007, 0.003, C(225, 240, 255))
		end
		-- boshi: the temper line follows the curve of the tip and turns back toward the spine
		local bo = {}
		for i = 0, 24 do
			local uu = KISS - 0.01 + (0.995 - KISS + 0.01) * i / 24
			local e, sp = edgeX(uu), spineX(uu)
			local x = e - (e - sp) * (0.28 + 0.45 * (i / 24) ^ 2)
			bo[#bo + 1] = V(x, Y0 + uu * L, sz * (flatZ(uu, x) + 0.005))
		end
		glow:tube(bo, 0.007, C(200, 232, 255), { seg = 4, sub = 1 })
	end
	-- mune: a fine gold inlay along the spine
	local mune = {}
	for i = 0, steps, 2 do local uu = i / steps * 0.97; mune[#mune + 1] = V(spineX(uu) - 0.004, Y0 + uu * L, 0) end
	gold:tube(mune, 0.008, C(230, 190, 90), { seg = 4, sub = 1 })
	-- kissaki edge: a bright glowing edge on the tip
	local ke = {}
	for i = 0, 20 do local uu = KISS + (0.998 - KISS) * i / 20; ke[#ke + 1] = V(edgeX(uu), Y0 + uu * L, 0) end
	glow:tube(ke, 0.011, C(210, 238, 255), { seg = 4, sub = 1 })

	-- ---- habaki (gold collar) + seppa ----
	local function box(b, cy, hx, hy, hz, cx, col)
		cx = cx or 0
		b:loft({ { V(cx - hx, cy - hy, -hz), V(cx + hx, cy - hy, -hz), V(cx + hx, cy - hy, hz), V(cx - hx, cy - hy, hz) },
			{ V(cx - hx, cy + hy, -hz), V(cx + hx, cy + hy, -hz), V(cx + hx, cy + hy, hz), V(cx - hx, cy + hy, hz) } }, { col, col }, true, true)
	end
	box(gold, 1.8, 0.21, 0.17, 0.065, -0.0, C(220, 175, 70))
	for k = 0, 3 do steel:tube({ V(-0.21, 1.68 + k * 0.08, 0.067), V(0.21, 1.68 + k * 0.08, 0.067) }, 0.006, C(170, 130, 50), { seg = 3, sub = 1 }) end
	box(gold, 1.6, 0.27, 0.018, 0.2, 0, C(210, 165, 60))
	box(gold, 1.44, 0.27, 0.018, 0.2, 0, C(210, 165, 60))
	-- ---- tsuba: four-lobed iron guard with gold rim + inlays ----
	local tr = {}
	local function lobed(th) return 0.46 * (1 + 0.09 * math.cos(4 * th)) end
	local outer = {}
	for i = 0, 47 do local th = i / 48 * math.pi * 2; outer[#outer + 1] = Vector3.new(math.cos(th) * lobed(th), 0, math.sin(th) * lobed(th) * 0.8) end
	local function ringAt(y, s) local r = {} for i, p in ipairs(outer) do r[i] = Vector3.new(p.X * s, y, p.Z * s) end return r end
	dark:loft({ ringAt(1.47, 0.25), ringAt(1.47, 1), ringAt(1.57, 1), ringAt(1.57, 0.25) }, { C(35, 35, 45), C(45, 45, 55), C(45, 45, 55), C(35, 35, 45) }, true, false)
	local rim = {}
	for i = 0, 48 do local th = i / 48 * math.pi * 2; rim[#rim + 1] = Vector3.new(math.cos(th) * lobed(th), 1.52, math.sin(th) * lobed(th) * 0.8) end
	gold:tube(rim, 0.03, C(220, 175, 70), { seg = 5, sub = 1 })
	for k = 0, 8 do -- nine gold fox-flame inlays, one per tail
		local th = k / 9 * math.pi * 2
		local p = Vector3.new(math.cos(th) * 0.32, 1.58, math.sin(th) * 0.26)
		gold:tube({ p, p + Vector3.new(math.cos(th + 0.6) * 0.07, 0.004, math.sin(th + 0.6) * 0.06), p + Vector3.new(math.cos(th) * 0.1, 0.006, math.sin(th) * 0.08) }, { { 0, 0.018 }, { 1, 0 } }, C(240, 200, 90), { seg = 4 })
	end
	-- ---- tsuka: long two-hand grip with diamond ito wrap ----
	local GT, GB = 1.42, -1.95
	gold:tube({ V(0, GT), V(0, GT - 0.18) }, { { 0, 0.15 }, { 1, 0.145 } }, C(200, 160, 60), { seg = 12, sub = 1 })  -- fuchi
	wrap:tube({ V(0, GT - 0.16), V(0, (GT + GB) / 2), V(0, GB + 0.16) }, { { 0, 0.13 }, { 0.5, 0.122 }, { 1, 0.13 } }, C(240, 236, 228), { seg = 12, d = 1 }) -- samegawa
	local turns = 7
	for _, dir in ipairs({ 1, -1 }) do
		local pts = {}
		for i = 0, turns * 16 do
			local tt = i / (turns * 16)
			local a = dir * tt * turns * math.pi * 2
			local y = (GT - 0.2) + ((GB + 0.2) - (GT - 0.2)) * tt
			local r = 0.138 - 0.008 * math.sin(tt * math.pi)
			pts[#pts + 1] = V(math.cos(a) * r, y, math.sin(a) * r * 0.85)
		end
		wrap:tube(pts, 0.032, C(25, 30, 70), { seg = 4, sub = 1 })
	end
	for _, s in ipairs({ 1, -1 }) do -- menuki: little gold foxes under the wrap
		local c = V(0, s > 0 and 0.35 or -0.45, s * 0.14)
		gold:gem(c, 0.08, 0.035, 0.025, C(235, 190, 80))
		gold:tube({ c + V(-0.05, 0.02, s * 0.01), c + V(-0.08, 0.06, s * 0.015) }, { { 0, 0.015 }, { 1, 0 } }, C(235, 190, 80), { seg = 3 })
	end
	gold:tube({ V(0, GB + 0.18), V(0, GB - 0.02) }, { { 0, 0.15 }, { 1, 0.13 } }, C(200, 160, 60), { seg = 12, sub = 1 }) -- kashira
	dark:gem(V(0, GB - 0.04, 0), 0.11, 0.04, 0.09, C(30, 30, 40))
	-- red cord tying the bouquet
	local cord = M.newBuilder(Enum.Material.Fabric)
	torus(cord, V(0, GB - 0.1, 0), 0.12, 0.028, 18, 5, C(200, 30, 40))
	for _, s in ipairs({ 1, -1 }) do
		local rb = M.newBuilder(Enum.Material.Fabric)
		rb.anim = 'flap'; rb.axis = V(0, GB - 0.1, 0); rb.hinge = Vector3.zAxis; rb.amp = 0.25; rb.speed = 2.1; rb.phase = s
		rb:tube({ V(s * 0.1, GB - 0.12, 0.06), V(s * 0.2, GB - 0.45, 0.1), V(s * 0.17, GB - 0.8, 0.08) }, { { 0, 0.035 }, { 1, 0.025 } }, C(210, 35, 45), { seg = 5, w = 1.8 })
		list[#list + 1] = rb
	end
	list[#list + 1] = cord

	-- ---- five fox tails: a blooming bouquet from the pommel ----
	local root = V(0, GB - 0.12, 0)
	local layout = {}
	for k = 0, 4 do layout[#layout + 1] = { cone = (k % 2 == 0) and 26 or 40, az = k / 5 * math.pi * 2 + 0.2, len = 2.05 + (k % 2) * 0.2 } end
	-- each tail is a 6-joint chain; a travelling wave runs root -> tip on two axes, so they sway, curl and settle like real tails
	local SEGS = 6
	local function tailR(s)
		-- slim at the root, big fluffy middle, soft brush tip
		if s < 0.45 then local k = s / 0.45; return 0.07 + 0.31 * (k * k * (3 - 2 * k)) end
		local k = (s - 0.45) / 0.55
		return 0.38 * math.sqrt(math.max(0, 1 - k ^ 2.2)) + 0.015
	end
	local function tailC(s)
		if s < 0.78 then return C(255, 249, 238):Lerp(C(252, 252, 255), s / 0.78) end
		return C(252, 252, 255):Lerp(C(140, 205, 255), (s - 0.78) / 0.22)
	end
	for i, sp in ipairs(layout) do
		local ca, az = math.rad(sp.cone), sp.az
		local d = Vector3.new(math.sin(ca) * math.cos(az), -math.cos(ca), math.sin(ca) * math.sin(az)).Unit
		local out = Vector3.new(math.cos(az), 0, math.sin(az))
		local Lt = sp.len
		local function at(s) -- rest curve: out and down, then the tip curls back up
			return root + d * (Lt * s) + out * (Lt * 0.32 * s * s) + V(0, Lt * 0.22 * s * s * s, 0)
		end
		local function tangent(s) return (at(math.min(1, s + 0.01)) - at(math.max(0, s - 0.01))).Unit end
		local h1 = d:Cross(Vector3.yAxis); h1 = h1.Magnitude > 0.1 and h1.Unit or Vector3.xAxis
		local h2 = d:Cross(h1).Unit
		local joints, ampA, ampB = {}, {}, {}
		for j = 1, SEGS do
			joints[j] = at((j - 1) / SEGS)
			ampA[j] = 0.07 + 0.035 * j; ampB[j] = 0.05 + 0.025 * j
		end
		local chain = { joints = joints, h1 = h1, h2 = h2, ampA = ampA, ampB = ampB, lag = 0.6,
			speed = 1.5 + (i % 3) * 0.17, phase = az * 1.7 + i * 0.9, seed = i * 7.31 }
		local rng = Random.new(i * 1013)
		for s = 1, SEGS do
			-- Fabric gives a soft fur-like surface; the core is wrapped in fur tufts that sweep toward the tip
			local b = M.newBuilder(Enum.Material.Fabric)
			b.anim = 'chain'; b.chain = chain; b.seg = s
			local s0, s1 = math.max(0, (s - 1) / SEGS - 0.015), s / SEGS
			local pts, rs, cs = {}, {}, {}
			for q = 0, 4 do
				local ss = s0 + (s1 - s0) * q / 4
				pts[#pts + 1] = at(ss); rs[#rs + 1] = { q / 4, tailR(ss) * 0.9 }; cs[#cs + 1] = { q / 4, tailC(ss) }
			end
			b:tube(pts, rs, cs, { seg = 12, sub = 2 })
			if s < SEGS then sphere(b, at(s1), tailR(s1) * 0.88, tailC(s1), 6, 10) end -- joint ball hides the bend gap
			-- fur tufts
			local nT = (s == 1) and 6 or 16
			for _ = 1, nT do
				local ss = s0 + (s1 - s0) * rng:NextNumber()
				local r = tailR(ss)
				if r > 0.05 then
					local T = tangent(ss)
					local a1 = T:Cross(Vector3.yAxis); if a1.Magnitude < 0.1 then a1 = T:Cross(Vector3.xAxis) end
					a1 = a1.Unit
					local a2 = T:Cross(a1).Unit
					local th = rng:NextNumber() * math.pi * 2
					local n = a1 * math.cos(th) + a2 * math.sin(th)
					local base = at(ss) + n * (r * 0.72)
					local len = r * (0.55 + rng:NextNumber() * 0.45)
					local dir = (n * 0.55 + T * 0.85).Unit
					local tipP = base + dir * len
					local col = tailC(math.min(1, ss + 0.06)):Lerp(C(255, 255, 255), rng:NextNumber() * 0.3)
					b:tube({ base, base + dir * len * 0.5 + n * len * 0.08, tipP }, { { 0, r * 0.32 }, { 1, 0 } }, col, { seg = 5, sub = 2 })
				end
			end
			if s == SEGS then
				-- brush tip: a splay of tufts
				local T = tangent(0.97)
				local a1 = T:Cross(Vector3.yAxis).Unit
				local a2 = T:Cross(a1).Unit
				local tp = at(0.93)
				for q = 0, 6 do
					local th = q / 7 * math.pi * 2
					local n = a1 * math.cos(th) + a2 * math.sin(th)
					local dir = (T + n * 0.35).Unit
					b:tube({ tp + n * 0.04, tp + dir * 0.18 + n * 0.06, tp + dir * 0.34 }, { { 0, 0.06 }, { 1, 0 } }, C(150, 210, 255), { seg = 5, sub = 2 })
				end
			end
			list[#list + 1] = b
		end
	end

	-- ---- fox-fire orbs circling the longer blade ----
	-- kitsune-bi: drifting blue-white flames that wander on smooth noise around the blade and leave flame trails
	local flameCol = ColorSequence.new({ ColorSequenceKeypoint.new(0, C(240, 252, 255)), ColorSequenceKeypoint.new(0.25, C(120, 225, 255)),
		ColorSequenceKeypoint.new(0.7, C(60, 120, 255)), ColorSequenceKeypoint.new(1, C(70, 40, 200)) })
	local flameSize = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.42), NumberSequenceKeypoint.new(0.4, 0.3), NumberSequenceKeypoint.new(1, 0) })
	local flameT = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(0.15, 0.1), NumberSequenceKeypoint.new(0.75, 0.4), NumberSequenceKeypoint.new(1, 1) })
	for k = 1, 7 do
		local orb = M.newBuilder(Enum.Material.Neon)
		local y = 2.4 + k * 1.45
		local side = (k % 2 == 0) and 1 or -1
		orb.transparency = 1 -- no visible ball: just the flame
		orb.anim = 'wisp'; orb.amp = 0.75; orb.speed = 0.32 + (k % 3) * 0.07; orb.phase = k * 13.7
		orb.fx = { light = C(90, 170, 255), range = 7, brightness = 1.3, particles = {
			{ color = flameCol, rate = 45, life = NumberRange.new(0.35, 0.65), speed = NumberRange.new(0.05, 0.3), size = flameSize, transparency = flameT,
				texture = TEX_FIRE, accel = Vector3.new(0, 3.2, 0), drag = 2, rotSpeed = NumberRange.new(-40, 40), minEmission = 0.85 },
			{ color = ColorSequence.new(C(200, 240, 255), C(80, 120, 255)), rate = 10, life = NumberRange.new(0.6, 1.1), speed = NumberRange.new(0.2, 0.6),
				size = NS(0.06, 0), texture = TEX_SPARK, accel = Vector3.new(0, 1.6, 0), drag = 1, minEmission = 0.85 },
		} }
		sphere(orb, V(curveX(u(y)) + side * 0.75, y, (k % 3 - 1) * 0.5), 0.07, C(220, 245, 255), 6, 8)
		list[#list + 1] = orb
	end
	return list
end


-- 23) SOLAR SCEPTER: a long gold staff crowned by a living sun. Hold left click and the sun fires a
--     continuous laser that follows your mouse cursor (see MeshForge_Orrery.lua, "Solar Scepter laser").
M.themes['Solar Scepter'] = ColorSequence.new({ ColorSequenceKeypoint.new(0, C(255, 255, 235)), ColorSequenceKeypoint.new(0.35, C(255, 200, 60)), ColorSequenceKeypoint.new(1, C(230, 60, 10)) })
M.customs['Solar Scepter'] = function()
	local list = {}
	local gold = M.newBuilder(Enum.Material.Metal)
	local hot = M.newBuilder(Enum.Material.Neon)
	list[1] = gold; list[2] = hot
	local SUN = V(0, 9.6, 0)
	-- shaft: slim gold staff that thickens toward the head, with glowing bands
	gold:tube({ V(0, -1.1), V(0, 1.2), V(0, 4), V(0, 7.2), V(0, 8.3) }, { { 0, 0.11 }, { 0.5, 0.1 }, { 0.85, 0.13 }, { 1, 0.16 } }, C(205, 150, 50), { seg = 10, sub = 2 })
	for _, y in ipairs({ 1.5, 2.9, 4.3, 5.7, 7.1 }) do
		torus(gold, V(0, y, 0), 0.14, 0.035, 16, 4, C(240, 190, 80))
		torus(hot, V(0, y + 0.12, 0), 0.125, 0.018, 16, 3, C(255, 150, 40))
	end
	-- molten seam spiralling up the shaft
	helix(hot, 1.3, 8.1, 0.12, 5, 0.018, C(255, 170, 50))
	-- the cradle: a collar and six curved prongs that cup the sun
	torus(gold, V(0, 8.35, 0), 0.32, 0.07, 20, 5, C(225, 170, 60))
	for k = 0, 5 do
		local a = k / 6 * math.pi * 2
		local d = Vector3.new(math.cos(a), 0, math.sin(a))
		local pts = {}
		for i = 0, 6 do
			local t = i / 6
			local r = 0.3 + math.sin(t * math.pi * 0.8) * 0.85
			pts[#pts + 1] = V(0, 8.35 + t * 1.75, 0) + d * r
		end
		gold:tube(pts, { { 0, 0.07 }, { 1, 0.02 } }, C(230, 175, 65), { seg = 6, sub = 2 })
		crystal(hot, pts[#pts], (pts[#pts] - pts[#pts - 1]), 0.3, 0.035, C(255, 220, 120))
	end
	-- the sun: white-hot core inside a burning shell, throbbing
	local core = M.newBuilder(Enum.Material.Neon); core.anim = 'pulse'; core.amp = 0.12; core.speed = 3
	core.tag = 'SolarCore'
	core.fx = { light = C(255, 190, 80), range = 26, brightness = 5, particles = {
		{ color = ColorSequence.new(C(255, 250, 210), C(255, 70, 0)), rate = 70, life = NumberRange.new(0.3, 0.8), speed = NumberRange.new(1, 3), size = NS(1.1, 0.1), texture = TEX_FIRE, accel = Vector3.new(0, 3, 0) },
		{ color = ColorSequence.new(C(255, 255, 255), C(255, 170, 50)), rate = 35, life = NumberRange.new(0.5, 1.1), speed = NumberRange.new(3, 8), size = NS(0.16, 0), drag = 3, texture = TEX_SPARK },
	} }
	sphere(core, SUN, 0.62, { { 0, C(255, 255, 240) }, { 0.5, C(255, 235, 150) }, { 1, C(255, 255, 230) } }, 12, 16)
	list[#list + 1] = core
	local shell = M.newBuilder(Enum.Material.Neon); shell.transparency = 0.55; shell.anim = 'pulse'; shell.amp = 0.18; shell.speed = 2.2; shell.phase = 1
	sphere(shell, SUN, 0.85, { { 0, C(255, 150, 30) }, { 0.5, C(255, 90, 10) }, { 1, C(255, 170, 40) } }, 12, 16)
	list[#list + 1] = shell
	-- corona: two counter-spinning crowns of flare spikes
	for ring = 1, 2 do
		local cor = M.newBuilder(Enum.Material.Neon); cor.anim = 'spin'; cor.speed = ring == 1 and 1.4 or -2.1
		cor.axis = SUN; cor.tilt = ring == 1 and CFrame.Angles(math.rad(90), 0, 0) or CFrame.Angles(math.rad(90), math.rad(90), 0)
		local n = ring == 1 and 14 or 10
		for k = 0, n - 1 do
			local a = k / n * math.pi * 2
			local d = Vector3.new(math.cos(a), 0, math.sin(a))
			crystal(cor, SUN + d * 0.8, d, (k % 2 == 0) and (ring == 1 and 0.85 or 0.6) or 0.4, 0.06,
				(k % 2 == 0) and C(255, 210, 70) or C(255, 100, 20))
		end
		list[#list + 1] = cor
	end
	-- three little worlds on tilted orbits around the sun, each with its orbit line
	for k, spec in ipairs({ { 1.35, 2.4, 25, C(120, 200, 255), 0.09 }, { 1.65, -1.7, -40, C(255, 110, 70), 0.11 }, { 1.95, 1.1, 65, C(210, 160, 255), 0.08 } }) do
		local pl = M.newBuilder(Enum.Material.Neon)
		pl.anim = 'orbit'; pl.axis = SUN; pl.speed = spec[2]; pl.tilt = CFrame.Angles(math.rad(spec[3]), 0, math.rad(spec[3] * 0.5)); pl.phase = k * 2
		sphere(pl, SUN + V(spec[1], 0, 0), spec[5], spec[4], 6, 8)
		torus(pl, SUN, spec[1], 0.01, 48, 3, spec[4])
		list[#list + 1] = pl
	end
	-- grip and a glowing pommel
	grip(gold, C(60, 30, 15), C(255, 160, 50))
	sphere(hot, V(0, -1.2, 0), 0.15, C(255, 190, 70), 6, 8)
	return list
end

M.customOrder = { 'Magma Rift', 'Void Shard', 'Frostwyrm Fang', 'Runebound Eclipse', 'Rift Splitter', 'Rift Splitter (classic)', 'Singularity', 'Phoenix Ascendant', 'Celestial Orrery', 'Celestial Orrery (classic)', 'Prism Edge', 'Clockwork Regalia', 'Dragon Spine', 'Glitch.exe', 'Leviathan Tide', 'Tachyon Catalyst', 'Tachyon Catalyst (classic)', 'Supernova Cleaver', 'Abyssal Maw', 'Hydra Trinity', 'Stormcaller', 'Kitsune Ninetails', 'Solar Scepter' }

-- extra particles for wave 1
do
	local magma, void = M.customs['Magma Rift'], M.customs['Void Shard']
	M.customs['Magma Rift'] = function()
		local bs = magma()
		bs[2].fx.particles = { bs[2].fx.particles,
			{ color = ColorSequence.new(C(60, 40, 35), C(20, 15, 15)), rate = 10, life = NumberRange.new(1, 2), speed = NumberRange.new(0.3, 0.8), size = NS(0.4, 1.3), texture = TEX_SMOKE, transparency = NS(0.55, 1), emission = 0, accel = Vector3.new(0, 2, 0) },
			{ color = ColorSequence.new(C(255, 180, 60), C(255, 60, 0)), rate = 18, life = NumberRange.new(0.3, 0.6), speed = NumberRange.new(0, 0.4), size = NS(0.45, 0), texture = TEX_FIRE, transparency = NS(0.3, 1) } }
		return bs
	end
	M.customs['Void Shard'] = function()
		local bs = void()
		bs[2].fx.particles = { bs[2].fx.particles,
			{ color = ColorSequence.new(C(60, 0, 110), C(0, 0, 0)), rate = 12, life = NumberRange.new(1, 1.8), speed = NumberRange.new(0.1, 0.4), size = NS(0.4, 1.1), texture = TEX_SMOKE, transparency = NS(0.5, 1), emission = 0.3 } }
		return bs
	end
end

-- ---------- realise customs (fx + animation) ----------
-- glow dial: 1 = original look, lower = dimmer lights + less additive particle bloom (G.MFGlow)
G.MFGlow = G.MFGlow or 0.3
local function applyFx(mp, fx)
	local glow = G.MFGlow
	if fx.light then
		local l = Instance.new('PointLight'); l.Color = fx.light; l.Shadows = false
		l.Range = (fx.range or 10) * (0.4 + glow * 0.6); l.Brightness = (fx.brightness or 2) * glow * 0.6
		l:SetAttribute('MFBaseBright', fx.brightness or 2); l.Parent = mp
	end
	local list = fx.particles
	if list and list.color then list = { list } end
	for _, p in ipairs(list or {}) do
		local e = Instance.new('ParticleEmitter')
		e.Texture = p.texture or 'rbxasset://textures/particles/sparkles_main.dds'
		e.Color = p.color; e.Rate = p.rate; e.Lifetime = p.life; e.Speed = p.speed; e.Size = p.size
		e.Acceleration = p.accel or Vector3.zero; e.LightEmission = p.emission or 1
		-- fade in, hold, fade out (particles popping in/out at full opacity read as choppy)
		e.SpreadAngle = Vector2.new(180, 180)
		e.Transparency = p.transparency or NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.15, 0.15), NumberSequenceKeypoint.new(0.7, 0.35), NumberSequenceKeypoint.new(1, 1) })
		e.LightEmission = math.max(p.minEmission or 0, math.min(1, (p.emission or 1) * glow * 1.6))
		if p.minEmission then e:SetAttribute('MFMinEm', p.minEmission) end
		e:SetAttribute('MFBaseEm', p.emission or 1)
		e.Rate = p.rate * (0.6 + glow * 0.8)
		e.Lifetime = NumberRange.new(p.life.Min * 1.25, p.life.Max * 1.25)
		e.Rotation = NumberRange.new(0, 360); e.RotSpeed = p.rotSpeed or NumberRange.new(-90, 90)
		e.Drag = p.drag or 0; e.LightInfluence = p.lightInfluence or 0
		if p.lockedToPart then e.LockedToPart = true end
		e.Parent = mp
	end
end

-- ---------- weapon forms ----------
-- Reshapes a design into another weapon type without touching its theme, glow or animated pieces.
-- Static geometry is warped vertex by vertex (so blades really bend); animated pieces are moved rigidly
-- with the local rotation of the warp, so spinning rings / orbits / flaps stay on their part of the weapon.
-- Everything at or below the grip (y <= G0) is left alone, so the weapon still sits in your hand.
local G0 = 1.1
local function sstep(a, b, x) x = math.clamp((x - a) / (b - a), 0, 1) return x * x * (3 - 2 * x) end
-- straight for sStart, then arcs toward -x (side = 1) or +x (side = -1) with radius R
local function bend(x, y, z, YB, k, sStart, R, side)
	local s = (y - YB) * k
	if s <= sStart then return Vector3.new(x, YB + s, z) end
	local phi = (s - sStart) / R
	local r = R + side * x
	return Vector3.new(-side * R + r * side * math.cos(phi), YB + sStart + r * math.sin(phi), z)
end
local FORMS = {}
FORMS.katana = { hold = 'katana', f = function(p)
	if p.Y <= G0 then return p end
	local w = sstep(G0 + 0.3, G0 + 0.7, p.Y)
	return bend(p.X * (1 - 0.45 * w), p.Y, p.Z * (1 - 0.2 * w), G0, 1.12, 0, 24, 1)
end }
FORMS.greatsword = { f = function(p)
	-- two-handed: the grip is stretched downward so both hands fit, the blade grows much wider, longer, thicker
	if p.Y < 0 then return Vector3.new(p.X * 1.1, p.Y * 1.9, p.Z * 1.1) end
	if p.Y <= G0 - 0.2 then return Vector3.new(p.X * 1.1, p.Y, p.Z * 1.1) end
	local w = sstep(G0 - 0.2, G0 + 0.25, p.Y)
	return Vector3.new(p.X * (1.1 + 0.85 * w), G0 + (p.Y - G0) * (1 + 0.3 * w), p.Z * (1.1 + 0.45 * w))
end }
FORMS.rapier = { f = function(p)
	if p.Y <= G0 then return p end
	local w = sstep(G0 + 0.35, G0 + 0.8, p.Y)
	return Vector3.new(p.X * (1 - 0.65 * w), G0 + (p.Y - G0) * (1 + 0.18 * w), p.Z * (1 - 0.25 * w))
end }
local FORM_L = 8 -- tip height of the design being reshaped (set by applyForm)
FORMS.spear = { pole = 6.2, f = function(p)
	if p.Y <= G0 then return p end
	local lift = 6.2 * sstep(G0, G0 + 0.2, p.Y)
	return Vector3.new(p.X * 0.85, G0 + lift + (p.Y - G0) * 0.8, p.Z)
end }
FORMS.glaive = { pole = 5.2, f = function(p)
	if p.Y <= G0 then return p end
	local lift = 5.2 * sstep(G0, G0 + 0.2, p.Y)
	local q = bend(p.X, p.Y, p.Z, G0, 0.62, 1.2, 5.5, 1)
	return q + Vector3.new(0, lift, 0)
end }
-- scythe: the blade leaves the top of the pole through a sharp ~78 degree turn, then sweeps on in a long
-- gentle curve back down toward the wielder (two constant-curvature arcs, closed form)
local SC = { K = 0.62, NECK = 0.12, R1 = 1.0, PHI1 = math.rad(78), SWEEP = math.rad(55) }
local function scytheAt(s)
	if s <= SC.NECK then return 0, s, 0 end
	s = s - SC.NECK
	local S1 = SC.R1 * SC.PHI1
	if s <= S1 then
		local phi = s / SC.R1
		return SC.R1 * (1 - math.cos(phi)), SC.NECK + SC.R1 * math.sin(phi), phi
	end
	local L = math.max(S1 + 0.5, (FORM_L - (G0 + 0.35)) * SC.K - SC.NECK)
	local R2 = math.max(1.5, (L - S1) / SC.SWEEP)
	local x1, y1 = SC.R1 * (1 - math.cos(SC.PHI1)), SC.NECK + SC.R1 * math.sin(SC.PHI1)
	local phi = SC.PHI1 + (s - S1) / R2
	return x1 + R2 * (math.cos(SC.PHI1) - math.cos(phi)), y1 + R2 * (math.sin(phi) - math.sin(SC.PHI1)), phi
end
FORMS.scythe = { pole = 5.6, f = function(p)
	if p.Y <= G0 then return p end
	local lift = 5.6 * sstep(G0, G0 + 0.2, p.Y)
	local YB = G0 + 0.35
	if p.Y <= YB then return Vector3.new(p.X, p.Y + lift, p.Z) end
	local cx, cy, phi = scytheAt((p.Y - YB) * SC.K)
	local x = p.X * 1.2
	if x > 0 then x = x / (1 + x / (SC.R1 * 1.1)) end -- inner side of the tight turn: compress instead of folding
	return Vector3.new(cx + math.cos(phi) * x, YB + lift + cy - math.sin(phi) * x, p.Z * 1.1)
end }
FORMS.khopesh = { f = function(p)
	if p.Y <= G0 then return p end
	local w = sstep(G0 + 0.3, G0 + 0.7, p.Y)
	-- straight for the first half, then one sickle hook of about 65 degrees, whatever the blade length
	local len = math.max(1, (FORM_L - (G0 + 0.4)) * 0.85)
	local sStart = len * 0.5
	return bend(p.X * (1 + 0.25 * w), p.Y, p.Z, G0 + 0.4, 0.85, sStart, (len - sStart) / 1.15, -1)
end }
FORMS.twinblade = { twin = true }
M.formDefs = FORMS

local function rotAt(f, p)
	local e = 0.02
	local o = f(p)
	local X, Y = f(p + Vector3.new(e, 0, 0)) - o, f(p + Vector3.new(0, e, 0)) - o
	if Y.Magnitude < 1e-6 then return CFrame.identity end
	local Yn = Y.Unit
	local Xn = X - Yn * X:Dot(Yn)
	if Xn.Magnitude < 1e-6 then return CFrame.identity end
	Xn = Xn.Unit
	return CFrame.fromMatrix(Vector3.zero, Xn, Yn, Xn:Cross(Yn))
end
local function centroid(b)
	local c, n = Vector3.zero, #b.verts
	for _, v in ipairs(b.verts) do c += v end
	return n > 0 and c / n or Vector3.zero
end
local function copyBuilder(b)
	local nb = setmetatable({}, getmetatable(b))
	for k, v in pairs(b) do nb[k] = v end
	nb.verts = table.clone(b.verts); nb.cols = table.clone(b.cols); nb.tris = {}
	for i, t in ipairs(b.tris) do nb.tris[i] = { t[1], t[2], t[3] } end
	return nb
end

local function warpBuilder(b, f)
	if not b.anim then
		for i, v in ipairs(b.verts) do b.verts[i] = f(v) end
		return
	end
	if b.anim == 'chain' then
		local c = b.chain
		local root = c.joints[1]
		if not c._form then
			local R, fr = rotAt(f, root), f(root)
			c._form = { R = R, root = root, fr = fr }
			for j, p in ipairs(c.joints) do c.joints[j] = fr + R:VectorToWorldSpace(p - root) end
			c.h1 = R:VectorToWorldSpace(c.h1); c.h2 = R:VectorToWorldSpace(c.h2)
		end
		local F = c._form
		for i, v in ipairs(b.verts) do b.verts[i] = F.fr + F.R:VectorToWorldSpace(v - F.root) end
		return
	end
	local cen = centroid(b)
	if b.anim == 'spin' or b.anim == 'orbit' then
		local pivot = (b.anim == 'orbit') and (b.axis or Vector3.new(0, cen.Y, 0)) or cen
		local R, fp = rotAt(f, pivot), f(pivot)
		local d = fp - pivot
		for i, v in ipairs(b.verts) do b.verts[i] = v + d end
		b.tilt = R * (b.tilt or CFrame.identity)
		if b.anim == 'orbit' then b.axis = fp end
		return
	end
	-- long animated pieces (edge teeth, glow strips, runes along the blade) must bend with the blade,
	-- otherwise they stick out straight while the blade curves away from them
	local lo, hi = Vector3.new(math.huge, math.huge, math.huge), Vector3.new(-math.huge, -math.huge, -math.huge)
	for _, v in ipairs(b.verts) do lo = lo:Min(v); hi = hi:Max(v) end
	local long = (hi - lo).Magnitude > 0.8
	if b.anim == 'flap' then
		local pivot = b.axis or Vector3.new(0, cen.Y, 0)
		local R, fp = rotAt(f, pivot), f(pivot)
		if long then for i, v in ipairs(b.verts) do b.verts[i] = f(v) end
		else for i, v in ipairs(b.verts) do b.verts[i] = fp + R:VectorToWorldSpace(v - pivot) end end
		b.axis = fp
		b.hinge = R:VectorToWorldSpace(b.hinge or Vector3.zAxis)
		return
	end
	local R, fp = rotAt(f, cen), f(cen)
	if long then
		for i, v in ipairs(b.verts) do b.verts[i] = f(v) end
		if b.anim == 'pulse' then b.anim = 'swell' end -- a bent piece can't spin about the old straight axis
	else
		for i, v in ipairs(b.verts) do b.verts[i] = fp + R:VectorToWorldSpace(v - cen) end
	end
	if b.dir then b.dir = R:VectorToWorldSpace(b.dir) end
end

local function themeCol(name)
	local th = M.themes[name]
	return th and th.Keypoints[#th.Keypoints].Value or Color3.fromRGB(200, 200, 220)
end
local function addPole(list, top, name)
	local shaft = M.newBuilder(Enum.Material.Metal)
	shaft:tube({ Vector3.new(0, -1.5, 0), Vector3.new(0, top * 0.5, 0), Vector3.new(0, top, 0) }, { { 0, 0.1 }, { 1, 0.09 } },
		{ { 0, Color3.fromRGB(30, 30, 38) }, { 1, Color3.fromRGB(55, 55, 65) } }, { seg = 10, sub = 2 })
	shaft:gem(Vector3.new(0, -1.62, 0), 0.13, 0.22, 0.13, Color3.fromRGB(40, 40, 50))
	local accent = M.newBuilder(Enum.Material.Neon)
	local col = themeCol(name)
	for y = 1.6, top - 0.4, 1.4 do
		accent:tube({ Vector3.new(0, y - 0.05, 0), Vector3.new(0, y + 0.05, 0) }, 0.115, col, { seg = 10, sub = 1 })
	end
	accent:tube({ Vector3.new(0, top - 0.1, 0), Vector3.new(0, top + 0.05, 0) }, 0.13, col, { seg = 10, sub = 1 })
	list[#list + 1] = shaft; list[#list + 1] = accent
end

local function twin(list)
	local R = CFrame.Angles(0, 0, math.pi)
	local out = {}
	for _, b in ipairs(list) do
		if not b.anim then
			local tris, n0 = {}, #b.verts
			local map = {}
			for _, t in ipairs(b.tris) do
				local ya, yb, yc = b.verts[t[1]].Y, b.verts[t[2]].Y, b.verts[t[3]].Y
				if not (ya < -0.9 and yb < -0.9 and yc < -0.9) then tris[#tris + 1] = t end -- drop the old pommel
				if ya > 0.95 and yb > 0.95 and yc > 0.95 then
					local nt = {}
					for k = 1, 3 do
						local vi = t[k]
						if not map[vi] then
							b.verts[#b.verts + 1] = R:VectorToWorldSpace(b.verts[vi]); b.cols[#b.cols + 1] = b.cols[vi]
							map[vi] = #b.verts
						end
						nt[k] = map[vi]
					end
					tris[#tris + 1] = nt
				end
			end
			b.tris = tris
			out[#out + 1] = b
		else
			local cen = (b.anim == 'chain') and b.chain.joints[1] or centroid(b)
			if cen.Y >= -0.9 then out[#out + 1] = b end
			if cen.Y > 0.95 and b.anim ~= 'chain' then
				local nb = copyBuilder(b)
				for i, v in ipairs(nb.verts) do nb.verts[i] = R:VectorToWorldSpace(v) end
				if nb.axis then nb.axis = R:VectorToWorldSpace(nb.axis) end
				if nb.hinge then nb.hinge = R:VectorToWorldSpace(nb.hinge) end
				if nb.dir then nb.dir = R:VectorToWorldSpace(nb.dir) end
				nb.tilt = R * (nb.tilt or CFrame.identity)
				nb.phase = (nb.phase or 0) + 1.3
				out[#out + 1] = nb
			end
		end
	end
	return out
end

function M.applyForm(list, formName, name)
	local F = FORMS[formName]
	if not F then return list end
	if F.twin then return twin(list) end
	FORM_L = G0 + 1
	for _, b in ipairs(list) do
		if not b.anim then for _, v in ipairs(b.verts) do if v.Y > FORM_L then FORM_L = v.Y end end end
	end
	-- pole forms lift everything above the grip: triangles that straddle the lift would stretch into a long
	-- cone down the shaft, so drop them (the pole covers that span)
	local cut = G0 + 0.1
	for _, bb in ipairs(list) do
		if F.pole and not bb.anim then
			local lv = {}
			for i, v in ipairs(bb.verts) do lv[i] = (v.Y <= G0) and 0 or sstep(G0, G0 + 0.2, v.Y) end
			local keep = {}
			for _, t in ipairs(bb.tris) do
				local a1, a2, a3 = lv[t[1]], lv[t[2]], lv[t[3]]
				local lo, hi = math.min(a1, a2, a3), math.max(a1, a2, a3)
				if hi - lo < 0.02 and (hi < 0.02 or lo > 0.98) then keep[#keep + 1] = t end
			end
			bb.tris = keep
		end
		warpBuilder(bb, F.f)
	end
	if F.pole then addPole(list, G0 + F.pole + 0.15, name) end
	return list
end

-- each design's weapon type (Kitsune Ninetails is hand-built as a katana)
M.forms = {
	['Magma Rift'] = 'greatsword', ['Supernova Cleaver'] = 'greatsword',
	['Runebound Eclipse'] = 'scythe', ['Leviathan Tide'] = 'scythe', ['Abyssal Maw'] = 'scythe', ['Phoenix Ascendant'] = 'scythe',
	['Frostwyrm Fang'] = 'katana', ['Dragon Spine'] = 'katana', ['Glitch.exe'] = 'katana',
	['Void Shard'] = 'spear', ['Prism Edge'] = 'spear', ['Hydra Trinity'] = 'spear',
	['Singularity'] = 'glaive',
	['Rift Splitter'] = 'twinblade', ['Rift Splitter (classic)'] = 'twinblade', ['Stormcaller'] = 'twinblade',
	['Celestial Orrery (classic)'] = 'rapier', ['Tachyon Catalyst (classic)'] = 'rapier',
}
-- hand-shaped designs keep their own geometry but still get a weapon type for stance / combo
M.styleOf = { ['Kitsune Ninetails'] = 'katana', ['Clockwork Regalia'] = 'greatsword', ['Tachyon Catalyst'] = 'rapier', ['Celestial Orrery'] = 'rapier' }
function M.weaponType(name)
	name = name or G.MeshForgeDesign
	return name and (M.forms[name] or M.styleOf[name]) or nil
end
M.formsOn = (M.formsOn == nil) and true or M.formsOn

G.MFAnimParts = G.MFAnimParts or setmetatable({}, { __mode = 'k' })
local function buildCustom(name)
	local out = {}
	local blist = M.customs[name]()
	if M.formsOn and M.forms[name] then blist = M.applyForm(blist, M.forms[name], name) end
	for _, b in ipairs(blist) do
		for _, chunk in ipairs(b:build()) do
			local em, center = chunk[1], chunk[2]
			local mp = AS:CreateMeshPartAsync(Content.fromObject(em))
			mp.Material = b.material; mp.Color = Color3.new(1, 1, 1)
			mp.Transparency = b.transparency or 0
			mp.CanCollide = false; mp.CanTouch = false; mp.CanQuery = false
			mp.Massless = true; mp.CastShadow = false
			mp.Name = 'MeshForge_' .. b.material.Name
			mp:SetAttribute('_MeshForge', true)
			if b.tag then mp:SetAttribute('MFTag', b.tag) end
			if b.fx then applyFx(mp, b.fx) end
			if b.anim then
				G.MFAnimParts[mp] = { anim = b.anim, speed = b.speed or 1, phase = b.phase or 0, amp = b.amp or 0.06, center = center,
					dir = b.dir or Vector3.yAxis, axis = b.axis or Vector3.new(0, center.Y, 0), tilt = b.tilt or CFrame.identity,
					rate = b.rate or 0.35, baseT = b.transparency or 0, hinge = b.hinge or Vector3.zAxis, chain = b.chain, seg = b.seg }
			end
			out[#out + 1] = { part = mp, center = center }
		end
	end
	return out
end

-- always route through the latest buildCustom, so reloading this file takes effect immediately
M._buildCustom = buildCustom
if not M._customsHooked then
	local prev = M.buildParts
	M.buildParts = function(name)
		if M.customs[name] then return M._buildCustom(name) end
		return prev(name)
	end
	M._customsHooked = true
end

if not M._glowWrapped then
	local eq = M.equip
	M.equip = function(...)
		local r = table.pack(eq(...))
		task.defer(function() if M.applyGlow then M.applyGlow() end end)
		return table.unpack(r, 1, r.n)
	end
	M._glowWrapped = true
end

-- live glow: re-applies the dial to the equipped sword without rebuilding it.
-- Off: Neon becomes plain plastic (no bloom), no lights, particles stop adding light.
-- Low: Neon kept but partly transparent (much less bloom), dim lights. Medium/Full: progressively brighter.
function M.applyGlow(level)
	if level then G.MFGlow = level end
	local glow = G.MFGlow
	local ci = workspace:FindFirstChild('CharacterItems')
	local f = ci and ci:FindFirstChild(tostring(game:GetService('Players').LocalPlayer.UserId))
	local w = f and f:FindFirstChild('RightWeapon')
	if not w then return end
	for _, d in ipairs(w:GetDescendants()) do
		if d:IsA('BasePart') and d:GetAttribute('_MeshForge') then
			if d:GetAttribute('MFNeon') == nil then d:SetAttribute('MFNeon', d.Material == Enum.Material.Neon); d:SetAttribute('MFBaseT', d.Transparency) end
			if d:GetAttribute('MFNeon') then
				local bt = d:GetAttribute('MFBaseT') or 0
				d.Material = (glow < 0.15) and Enum.Material.SmoothPlastic or Enum.Material.Neon
				local extra = (glow < 0.15) and 0 or (glow < 0.5 and 0.45 or (glow < 0.9 and 0.2 or 0))
				d.Transparency = math.max(bt, extra)
				local a = G.MFAnimParts[d]; if a then a.baseT = d.Transparency end
			end
		elseif d:IsA('PointLight') and d.Parent:GetAttribute('_MeshForge') then
			local b = d:GetAttribute('MFBaseBright') or 2
			d.Enabled = glow > 0.05
			d.Brightness = b * glow * 0.6
		elseif d:IsA('ParticleEmitter') and d.Parent:GetAttribute('_MeshForge') then
			if d:GetAttribute('MFBaseEm') == nil then d:SetAttribute('MFBaseEm', d.LightEmission > 0 and 1 or 0) end
			d.LightEmission = math.max(d:GetAttribute('MFMinEm') or 0, math.min(1, d:GetAttribute('MFBaseEm') * glow * 1.6))
		end
	end
end

if G.MFAnimConn then G.MFAnimConn:Disconnect() end
G.MFAnimConn = RunService.RenderStepped:Connect(function()
	local t = os.clock()
	for mp, a in pairs(G.MFAnimParts) do
		if mp.Parent then
			local cf
			local ang = t * a.speed + a.phase
			if a.anim == 'spin' then cf = CFrame.new(a.center) * a.tilt * CFrame.Angles(0, ang, 0)
			elseif a.anim == 'orbit' then
				local rel = a.center - a.axis
				cf = CFrame.new(a.axis) * a.tilt * CFrame.Angles(0, ang, 0) * CFrame.new(rel)
			elseif a.anim == 'flap' then
				local rel = a.center - a.axis
				cf = CFrame.new(a.axis) * CFrame.fromAxisAngle(a.hinge, math.sin(ang) * a.amp) * CFrame.new(rel)
			elseif a.anim == 'pulse' then
				cf = CFrame.new(a.center) * CFrame.Angles(0, ang * 0.5, 0)
				a.baseSize = a.baseSize or mp.Size
				mp.Size = a.baseSize * (1 + math.sin(ang) * a.amp)
			elseif a.anim == 'swell' then
				cf = CFrame.new(a.center)
				a.baseSize = a.baseSize or mp.Size
				mp.Size = a.baseSize * (1 + math.sin(ang) * a.amp * 0.5)
			elseif a.anim == 'glitch' then
				if not a.next or t > a.next then
					if a.off and a.off.Magnitude > 0 then
						a.off = Vector3.zero; a.next = t + 0.15 + math.random() * 0.9
					else
						a.off = Vector3.new((math.random() - 0.5) * 2 * a.amp, (math.random() - 0.5) * a.amp * 0.6, (math.random() - 0.5) * a.amp)
						a.next = t + 0.04 + math.random() * 0.09
					end
				end
				cf = CFrame.new(a.center + (a.off or Vector3.zero))
			elseif a.anim == 'chain' then
				-- forward kinematics down a tail: each joint bends on two axes with a travelling-wave lag,
				-- amplitude grows toward the tip, plus a slow noise drift so it never loops mechanically
				local c = a.chain
				local T = CFrame.identity
				local w = t * c.speed + c.phase
				local drift = math.noise(t * 0.25, c.seed) * 0.9
				for j = 1, a.seg do
					local ph = w - j * c.lag
					local rot = CFrame.fromAxisAngle(c.h1, c.ampA[j] * (math.sin(ph) + 0.35 * math.sin(ph * 0.43 + 1.3) + drift * 0.5))
						* CFrame.fromAxisAngle(c.h2, c.ampB[j] * (math.sin(ph * 0.71 + 0.8) + drift))
					local p = c.joints[j]
					T = T * CFrame.new(p) * rot * CFrame.new(-p)
				end
				cf = T * CFrame.new(a.center)
			elseif a.anim == 'wisp' then
				-- smooth random wander (Perlin noise per axis), stretched vertically so flames drift up and down the blade
				local s = t * a.speed
				local n = Vector3.new(math.noise(s, a.phase, 0.5), math.noise(a.phase, s, 3.7), math.noise(s + 9.1, 7.3, a.phase))
				cf = CFrame.new(a.center + Vector3.new(n.X * a.amp * 2.2, n.Y * a.amp * 3.2, n.Z * a.amp * 2.2))
			elseif a.anim == 'flicker' then
				cf = CFrame.new(a.center)
				if not a.next or t > a.next then
					a.next = t + 0.04 + math.random() * 0.08
					mp.Transparency = (math.random() < a.rate) and 1 or a.baseT
				end
			else -- bob / breathe along dir
				cf = CFrame.new(a.center + a.dir * (math.sin(ang) * a.amp))
			end
			local w = mp:FindFirstChildOfClass('Weld')
			if w then w.C0 = cf
			elseif mp.Anchored then mp.CFrame = cf end
		end
	end
end)

-- Gallery: all customs side by side, each in its own lit viewport.
function M.gallery(names, opts)
	opts = opts or {}
	names = names or { 'Runebound Eclipse', 'Rift Splitter', 'Singularity' }
	if G.MeshForgePreview then pcall(function() G.MeshForgePreview:Destroy() end) end
	local gui = Instance.new('ScreenGui'); gui.Name = 'MeshForgeGallery'; gui.IgnoreGuiInset = true; gui.DisplayOrder = 9999
	local W, H = opts.w or 800, opts.h or 200
	for i, name in ipairs(names) do
		local vf = Instance.new('ViewportFrame', gui)
		vf.Size = UDim2.fromOffset(W, H); vf.AnchorPoint = Vector2.new(1, 0)
		vf.Position = UDim2.new(1, -10, 0, 30 + (i - 1) * (H + 8))
		vf.BackgroundColor3 = C(14, 14, 18); vf.BorderSizePixel = 0
		vf.Ambient = C(120, 120, 130); vf.LightColor = C(255, 250, 240); vf.LightDirection = Vector3.new(-0.3, -0.5, -1)
		local wm = Instance.new('WorldModel', vf)
		for _, e in ipairs(M.buildParts(name)) do
			e.part.Anchored = true; e.part.CFrame = CFrame.new(e.center); e.part.Parent = wm
		end
		local cam = Instance.new('Camera', vf); vf.CurrentCamera = cam; cam.FieldOfView = 30
		local focus = Vector3.new(0, 4.3, 0)
		cam.CFrame = CFrame.lookAt(focus + Vector3.new(0, 0, opts.dist or 10.5), focus) * CFrame.Angles(0, 0, math.rad(90))
		local lbl = Instance.new('TextLabel', vf)
		lbl.BackgroundTransparency = 1; lbl.Size = UDim2.fromOffset(300, 22); lbl.Position = UDim2.fromOffset(10, 6)
		lbl.Font = Enum.Font.GothamBold; lbl.TextSize = 16; lbl.TextXAlignment = Enum.TextXAlignment.Left
		lbl.TextColor3 = C(235, 235, 240); lbl.Text = name
	end
	gui.Parent = (gethui and gethui()) or game:GetService('CoreGui')
	G.MeshForgePreview = gui
	return gui
end

return M
