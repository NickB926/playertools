-- MeshForge: builds smooth custom weapon meshes with EditableMesh (curved tapered tubes, lofted blades,
-- per-vertex colour fades) and welds them onto the equipped weapon. Coordinates are in Handle space,
-- +Y = blade direction (same convention as the Weapon modifier designs).
local AS = game:GetService('AssetService')
local RunService = game:GetService('RunService')
local Players = game:GetService('Players')
local G = getgenv()

local M = {}

-- ---------- builder ----------
local Builder = {}
Builder.__index = Builder
function M.newBuilder(material)
	return setmetatable({ verts = {}, cols = {}, tris = {}, material = material or Enum.Material.Metal }, Builder)
end
function Builder:v(p, c)
	local i = #self.verts + 1
	self.verts[i] = p
	self.cols[i] = c
	return i
end
function Builder:tri(a, b, c) self.tris[#self.tris + 1] = { a, b, c } end

-- Loft closed rings (each ring = list of Vector3, same count). colors[i] = Color3 for ring i.
function Builder:loft(rings, colors, capStart, capEnd)
	local idx = {}
	for i, ring in ipairs(rings) do
		idx[i] = {}
		for j, p in ipairs(ring) do idx[i][j] = self:v(p, colors[i]) end
	end
	local n = #rings[1]
	for i = 1, #rings - 1 do
		for j = 1, n do
			local j2 = j % n + 1
			local a, b, c, d = idx[i][j], idx[i][j2], idx[i + 1][j], idx[i + 1][j2]
			self:tri(a, c, d); self:tri(a, d, b)
		end
	end
	local function cap(ri, flip)
		local ring = rings[ri]
		local cen = Vector3.zero
		for _, p in ipairs(ring) do cen += p end
		cen /= #ring
		local ci = self:v(cen, colors[ri])
		for j = 1, n do
			local j2 = j % n + 1
			if flip then self:tri(ci, idx[ri][j2], idx[ri][j]) else self:tri(ci, idx[ri][j], idx[ri][j2]) end
		end
	end
	if capStart then cap(1, false) end
	if capEnd then cap(#rings, true) end
end

-- Catmull-Rom smoothing of a control polyline.
function M.smooth(pts, sub)
	sub = sub or 6
	if #pts < 3 then return pts end
	local out = {}
	for i = 1, #pts - 1 do
		local p0 = pts[math.max(1, i - 1)]
		local p1, p2 = pts[i], pts[i + 1]
		local p3 = pts[math.min(#pts, i + 2)]
		for s = 0, sub - 1 do
			local t = s / sub
			local t2, t3 = t * t, t * t * t
			out[#out + 1] = 0.5 * ((2 * p1) + (-p0 + p2) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t2 + (-p0 + 3 * p1 - 3 * p2 + p3) * t3)
		end
	end
	out[#out + 1] = pts[#pts]
	return out
end

local function lerpList(list, t)
	-- list = { {t, value}, ... } sorted by t; value is number or Color3
	if t <= list[1][1] then return list[1][2] end
	for i = 1, #list - 1 do
		local a, b = list[i], list[i + 1]
		if t <= b[1] then
			local u = (t - a[1]) / (b[1] - a[1])
			if typeof(a[2]) == 'Color3' then return a[2]:Lerp(b[2], u) end
			return a[2] + (b[2] - a[2]) * u
		end
	end
	return list[#list][2]
end
M.lerpList = lerpList

-- Tube along control points (smoothed). radius = list {{t,r},...} over t in [0,1]; color = Color3 or list.
-- opts.w / opts.d scale the cross-section in-plane / depth; opts.up = depth axis (default Z).
function Builder:tube(ctrl, radius, color, opts)
	opts = opts or {}
	local pts = M.smooth(ctrl, opts.sub or 6)
	local seg = opts.seg or 10
	local w, d = opts.w or 1, opts.d or 1
	local up = opts.up or Vector3.zAxis
	local total, acc = 0, { 0 }
	for i = 2, #pts do total += (pts[i] - pts[i - 1]).Magnitude; acc[i] = total end
	local rings, cols = {}, {}
	for i, p in ipairs(pts) do
		local tan = (pts[math.min(#pts, i + 1)] - pts[math.max(1, i - 1)]).Unit
		local b = tan:Cross(up)
		if b.Magnitude < 1e-4 then b = tan:Cross(Vector3.xAxis) end
		b = b.Unit
		local n = b:Cross(tan).Unit
		local t = total > 0 and acc[i] / total or 0
		local r = type(radius) == 'number' and radius or lerpList(radius, t)
		local ring = {}
		for j = 0, seg - 1 do
			local a = (j / seg) * math.pi * 2
			ring[#ring + 1] = p + b * (math.cos(a) * r * w) + n * (math.sin(a) * r * d)
		end
		rings[i] = ring
		cols[i] = typeof(color) == 'Color3' and color or lerpList(color, t)
	end
	self:loft(rings, cols, opts.capStart ~= false, opts.capEnd ~= false)
end

-- Octahedron (gems).
function Builder:gem(c, rx, ry, rz, color)
	local px, nx = self:v(c + Vector3.new(rx, 0, 0), color), self:v(c - Vector3.new(rx, 0, 0), color)
	local py, ny = self:v(c + Vector3.new(0, ry, 0), color), self:v(c - Vector3.new(0, ry, 0), color)
	local pz, nz = self:v(c + Vector3.new(0, 0, rz), color), self:v(c - Vector3.new(0, 0, rz), color)
	local f = { { px, py, pz }, { py, nx, pz }, { nx, ny, pz }, { ny, px, pz }, { py, px, nz }, { nx, py, nz }, { ny, nx, nz }, { px, ny, nz } }
	for _, t in ipairs(f) do self:tri(t[1], t[2], t[3]) end
end

-- Build EditableMeshes (both windings, explicit normals so it renders regardless of facing).
-- Split into chunks because a MeshPart is capped at ~20k triangles. Returns { {em, center}, ... }.
local CHUNK_TRIS = 9000
function Builder:build()
	-- per-vertex normals (area weighted)
	local nrm = {}
	for i = 1, #self.verts do nrm[i] = Vector3.zero end
	for _, t in ipairs(self.tris) do
		local a, b, c = self.verts[t[1]], self.verts[t[2]], self.verts[t[3]]
		local fn = (b - a):Cross(c - a)
		nrm[t[1]] += fn; nrm[t[2]] += fn; nrm[t[3]] += fn
	end
	local out = {}
	for start = 1, #self.tris, CHUNK_TRIS do
		local tris = {}
		for i = start, math.min(#self.tris, start + CHUNK_TRIS - 1) do tris[#tris + 1] = self.tris[i] end
		local used, list = {}, {}
		for _, t in ipairs(tris) do for k = 1, 3 do if not used[t[k]] then used[t[k]] = true; list[#list + 1] = t[k] end end end
		local lo, hi = Vector3.one * math.huge, -Vector3.one * math.huge
		for _, i in ipairs(list) do lo = lo:Min(self.verts[i]); hi = hi:Max(self.verts[i]) end
		local center = (lo + hi) / 2
		local em = AS:CreateEditableMesh()
		for _, sign in ipairs({ 1, -1 }) do
			local vid, nid, cid = {}, {}, {}
			for _, i in ipairs(list) do
				vid[i] = em:AddVertex(self.verts[i] - center)
				local n = nrm[i]
				n = n.Magnitude > 1e-9 and n.Unit * sign or Vector3.yAxis
				nid[i] = em:AddNormal(n)
				cid[i] = em:AddColor(self.cols[i] or Color3.new(1, 1, 1), 1)
			end
			for _, t in ipairs(tris) do
				local a, b, c = t[1], t[2], t[3]
				if sign < 0 then b, c = c, b end
				local f = em:AddTriangle(vid[a], vid[b], vid[c])
				pcall(function() em:SetFaceNormals(f, { nid[a], nid[b], nid[c] }) end)
				pcall(function() em:SetFaceColors(f, { cid[a], cid[b], cid[c] }) end)
			end
		end
		out[#out + 1] = { em, center }
	end
	return out
end

-- ---------- designs ----------
M.designs = {}

local function C(r, g, b) return Color3.fromRGB(r, g, b) end
local function V(x, y, z) return Vector3.new(x, y, z or 0) end
local function scale(pts, o, k) local r = {} for i, p in ipairs(pts) do r[i] = o + (p - o) * k end return r end
local function mirror(pts) local o = {} for i, p in ipairs(pts) do o[i] = Vector3.new(-p.X, p.Y, p.Z) end return o end

M.designs['Vermillion Glory'] = function()
	local metal = M.newBuilder(Enum.Material.Metal)
	local neon = M.newBuilder(Enum.Material.Neon)
	local GOLD, GOLDD = C(226, 186, 104), C(170, 130, 62)

	-- Blade: diamond cross-section loft, notched shoulders, long taper, black -> red fade.
	local hwKeys = { { 1.5, 0.27 }, { 1.68, 0.36 }, { 1.88, 0.33 }, { 1.98, 0.29 }, { 2.6, 0.3 }, { 6.5, 0.2 }, { 11.2, 0.0 } }
	local colKeys = { { 1.5, C(70, 3, 8) }, { 2.6, C(120, 6, 14) }, { 4.5, C(185, 14, 24) }, { 7.5, C(205, 18, 28) }, { 11.2, C(160, 10, 20) } }
	local function hw(y) return lerpList(hwKeys, y) end
	local function th(y) return 0.07 * math.min(1, hw(y) / 0.3) end
	local ys = {}
	for _, k in ipairs(hwKeys) do ys[#ys + 1] = k[1] end
	for y = 1.6, 11.0, 0.25 do ys[#ys + 1] = y end
	table.sort(ys)
	local rings, cols, last = {}, {}, -1
	for _, y in ipairs(ys) do
		if y - last > 0.01 then
			last = y
			local h, t = hw(y), th(y)
			rings[#rings + 1] = { V(-h, y, 0.006), V(0, y, t), V(h, y, 0.006), V(h, y, -0.006), V(0, y, -t), V(-h, y, -0.006) }
			cols[#cols + 1] = lerpList(colKeys, y)
		end
	end
	metal:loft(rings, cols, true, false)

	-- Gold fuller inlays on both faces (centre longest, sides shorter), tapering to points.
	for _, sz in ipairs({ 1, -1 }) do
		local function onFace(x, y) return V(x, y, sz * (th(y) * (1 - math.abs(x) / hw(y)) + 0.012)) end
		metal:tube({ onFace(0, 1.62), onFace(0, 3.0), onFace(0, 4.9) }, { { 0, 0.045 }, { 0.75, 0.032 }, { 1, 0 } }, GOLD, { d = 0.35, seg = 8 })
		for _, sx in ipairs({ -1, 1 }) do
			metal:tube({ onFace(sx * 0.15, 1.66), onFace(sx * 0.11, 2.4), onFace(sx * 0.1, 3.8) }, { { 0, 0.03 }, { 0.7, 0.024 }, { 1, 0 } }, GOLD, { d = 0.35, seg = 8 })
		end
	end

	-- Grip: flattened black core with gold edge trims and a gold collar tapering down from the guard.
	metal:tube({ V(0, 1.05), V(0, 0), V(0, -0.98) }, 0.13, C(60, 8, 12), { d = 0.58, seg = 12 })
	for _, sx in ipairs({ -1, 1 }) do
		metal:tube({ V(sx * 0.128, 0.95), V(sx * 0.128, 0), V(sx * 0.128, -0.92) }, 0.024, GOLD, { d = 1.6, seg = 8 })
	end
	metal:tube({ V(0, 1.36), V(0, 1.0), V(0, 0.52) }, { { 0, 0.2 }, { 0.45, 0.16 }, { 1, 0 } }, GOLD, { d = 0.5, seg = 12 })
	for _, side in ipairs({ 1, -1 }) do
		local pts = { V(-0.14, 1.0), V(-0.24, 0.84), V(-0.23, 0.66) }
		metal:tube(side == 1 and pts or mirror(pts), { { 0, 0.04 }, { 1, 0 } }, GOLD, { d = 0.6 })
	end

	-- Guard core (gold lens) + gem.
	metal:tube({ V(0, 1.24), V(0, 1.45), V(0, 1.66) }, { { 0, 0.02 }, { 0.3, 0.2 }, { 0.6, 0.2 }, { 1, 0.02 } }, GOLD, { w = 1.25, d = 0.6, seg = 14 })
	neon:gem(V(0, 1.45, 0), 0.09, 0.14, 0.12, C(255, 70, 40))

	local flameCol = { { 0, C(110, 6, 14) }, { 1, C(240, 45, 42) } }
	for _, side in ipairs({ 1, -1 }) do
		local function S(pts) return side == 1 and pts or mirror(pts) end
		-- Crossbar: straight-ish gold bar perpendicular to the blade.
		metal:tube(S({ V(-0.1, 1.45), V(-0.4, 1.44), V(-0.72, 1.47) }), { { 0, 0.085 }, { 0.6, 0.07 }, { 1, 0.06 } }, GOLD, { d = 0.6 })
		-- Ornate cross-like finial: outward spike, curl toward the blade, curl toward the pommel.
		metal:tube(S({ V(-0.7, 1.47), V(-0.88, 1.5), V(-1.02, 1.52) }), { { 0, 0.065 }, { 1, 0 } }, GOLD, { d = 0.6 })
		metal:tube(S({ V(-0.72, 1.5), V(-0.8, 1.66), V(-0.76, 1.8), V(-0.64, 1.84), V(-0.57, 1.76) }), { { 0, 0.06 }, { 0.7, 0.04 }, { 1, 0 } }, GOLD, { d = 0.6 })
		metal:tube(S({ V(-0.72, 1.44), V(-0.79, 1.3), V(-0.74, 1.18), V(-0.64, 1.16) }), { { 0, 0.055 }, { 1, 0 } }, GOLD, { d = 0.6 })
		-- Long swept gold wings hugging the blade base.
		metal:tube(S({ V(-0.16, 1.55), V(-0.4, 1.72), V(-0.42, 2.05), V(-0.34, 2.6), V(-0.22, 3.25) }), { { 0, 0.09 }, { 0.35, 0.085 }, { 0.75, 0.05 }, { 1, 0 } }, GOLD, { d = 0.5, sub = 8 })
		metal:tube(S({ V(-0.1, 1.6), V(-0.27, 1.9), V(-0.28, 2.3), V(-0.2, 2.75) }), { { 0, 0.05 }, { 1, 0 } }, GOLDD, { d = 0.6 })
		-- Red flame feathers: up toward the blade between the wings, and down/out toward the pommel side.
		local flames = {
			{ V(-0.05, 1.5, 0.03), V(-0.14, 1.78, 0.04), V(-0.1, 2.05, 0.04), V(-0.18, 2.3, 0.04) },
			{ V(-0.08, 1.5, 0.03), V(-0.3, 1.72, 0.04), V(-0.42, 1.95, 0.04), V(-0.38, 2.2, 0.04) },
			{ V(-0.1, 1.47, 0.03), V(-0.38, 1.6, 0.04), V(-0.58, 1.78, 0.04), V(-0.66, 2.0, 0.04) },
			{ V(-0.1, 1.4, 0.03), V(-0.32, 1.3, 0.04), V(-0.48, 1.16, 0.04), V(-0.5, 0.98, 0.04) },
			{ V(-0.06, 1.36, 0.03), V(-0.16, 1.18, 0.04), V(-0.14, 1.0, 0.04) },
		}
		for _, f in ipairs(flames) do metal:tube(S(f), { { 0, 0.1 }, { 0.5, 0.075 }, { 1, 0 } }, flameCol, { d = 0.45, seg = 8 }) end
	end

	-- Pommel: gold cap, red ember, gold trident with red inner prongs.
	metal:tube({ V(0, -0.9), V(0, -1.0), V(0, -1.1) }, { { 0, 0.05 }, { 0.5, 0.16 }, { 1, 0.05 } }, GOLD, { d = 0.6, seg = 12 })
	neon:gem(V(0, -1.12, 0), 0.07, 0.1, 0.08, C(255, 70, 40))
	metal:tube({ V(0, -1.12), V(0, -1.4), V(0, -1.75) }, { { 0, 0.07 }, { 1, 0 } }, { { 0, C(150, 10, 18) }, { 1, C(230, 40, 40) } }, { d = 0.7 })
	local prong = { V(-0.05, -1.07), V(-0.18, -1.15), V(-0.27, -1.32), V(-0.27, -1.5), V(-0.2, -1.63) }
	local inner = { V(-0.03, -1.1), V(-0.1, -1.2), V(-0.13, -1.37) }
	prong = scale(prong, V(0, -1.1), 1.6); inner = scale(inner, V(0, -1.1), 1.7)
	for _, side in ipairs({ 1, -1 }) do
		metal:tube(side == 1 and prong or mirror(prong), { { 0, 0.06 }, { 0.6, 0.05 }, { 1, 0 } }, { { 0, C(150, 10, 18) }, { 1, C(230, 40, 40) } }, { d = 0.65 })
		metal:tube(side == 1 and inner or mirror(inner), { { 0, 0.04 }, { 1, 0 } }, GOLD, { d = 0.65 })
	end
	return { metal, neon }
end

-- ---------- realise ----------
function M.buildParts(name)
	local fn = M.designs[name]
	assert(fn, 'no design ' .. tostring(name))
	local out = {}
	for _, b in ipairs(fn()) do
	for _, chunk in ipairs(b:build()) do
		local em, center = chunk[1], chunk[2]
		local mp = AS:CreateMeshPartAsync(Content.fromObject(em))
		mp.Material = b.material
		mp.Color = Color3.new(1, 1, 1)
		mp.CanCollide = false; mp.CanTouch = false; mp.CanQuery = false
		mp.Massless = true; mp.CastShadow = false
		mp.Name = 'MeshForge_' .. b.material.Name
		mp:SetAttribute('_MeshForge', true)
		out[#out + 1] = { part = mp, center = center }
	end
	end
	return out
end

local function weaponFolder()
	local lp = Players.LocalPlayer
	local root = workspace:FindFirstChild('CharacterItems')
	root = root and root:FindFirstChild(tostring(lp.UserId))
	return root and root:FindFirstChild('RightWeapon')
end

-- Silence the native weapon's effects (swing trails, sparkles, aura highlight, lights) while a design is on.
-- The game toggles .Enabled itself during swings, so mute the visual strength instead and remember the
-- original values for unequip.
G.MFHidFx = G.MFHidFx or setmetatable({}, { __mode = 'k' })
local NS1 = NumberSequence.new(1)
local function underMF(d, root)
	local p = d.Parent
	while p and p ~= root do if p:GetAttribute('_MeshForge') or p:GetAttribute('_SB2CustomPart') then return true end p = p.Parent end
	return false
end
local function muteFx(d, root)
	if G.MFHidFx[d] or underMF(d, root) then return end
	local s
	if d:IsA('ParticleEmitter') or d:IsA('Trail') or d:IsA('Beam') then
		s = { Transparency = d.Transparency }; d.Transparency = NS1
		if d:IsA('ParticleEmitter') then pcall(function() d:Clear() end) end
	elseif d:IsA('Highlight') then
		s = { FillTransparency = d.FillTransparency, OutlineTransparency = d.OutlineTransparency }
		d.FillTransparency = 1; d.OutlineTransparency = 1
	elseif d:IsA('Light') then
		s = { Brightness = d.Brightness }; d.Brightness = 0
	elseif d:IsA('Fire') or d:IsA('Smoke') or d:IsA('Sparkles') then
		s = { Enabled = d.Enabled }; d.Enabled = false
	end
	if s then G.MFHidFx[d] = s end
end
-- cosmetics that clash with a custom design: back items (wings) on the character and body-aura items
M.hideCosmetics = (M.hideCosmetics == nil) and true or M.hideCosmetics
local function cosmeticRoots()
	local out = {}
	local lp = Players.LocalPlayer
	local cs = workspace:FindFirstChild('Characters')
	local ch = (cs and cs:FindFirstChild(lp.Name)) or lp.Character
	if ch then for _, c in ipairs(ch:GetChildren()) do if c.Name == 'Wings' or c.Name:find('Wing') then out[#out + 1] = c end end end
	local ci = workspace:FindFirstChild('CharacterItems')
	local f = ci and ci:FindFirstChild(tostring(lp.UserId))
	if f then for _, c in ipairs(f:GetChildren()) do if c.Name:find('Aura') then out[#out + 1] = c end end end
	return out
end
local function muteCosmetic(d)
	if G.MFHidFx[d] then
		-- the camera's transparency controller can reset this on character parts: keep it hidden
		if d:IsA('BasePart') and d.LocalTransparencyModifier < 1 then d.LocalTransparencyModifier = 1 end
		return
	end
	if d:IsA('BasePart') then
		G.MFHidFx[d] = { LocalTransparencyModifier = d.LocalTransparencyModifier }; d.LocalTransparencyModifier = 1
	elseif d:IsA('Decal') then
		G.MFHidFx[d] = { Transparency = d.Transparency }; d.Transparency = 1
	else
		muteFx(d, nil)
	end
end
local function hideFx(f)
	for _, d in ipairs(f:GetDescendants()) do muteFx(d, f) end
	if M.hideCosmetics then
		for _, r in ipairs(cosmeticRoots()) do
			if r:IsA('BasePart') then muteCosmetic(r) end
			for _, d in ipairs(r:GetDescendants()) do muteCosmetic(d) end
		end
	end
end
local function restoreFx()
	for d, s in pairs(G.MFHidFx) do
		if d.Parent then for k, v in pairs(s) do pcall(function() d[k] = v end) end end
		G.MFHidFx[d] = nil
	end
end
M.hideNativeFx, M.restoreNativeFx = hideFx, restoreFx

function M.unequip()
	if G.MeshForgeConn then G.MeshForgeConn:Disconnect(); G.MeshForgeConn = nil end
	if G.MeshForgeFxConn then G.MeshForgeFxConn:Disconnect(); G.MeshForgeFxConn = nil end
	G.MeshForgeGen = (G.MeshForgeGen or 0) + 1 -- cancels any build still in flight
	restoreFx()
	local f = weaponFolder()
	if f then
		for _, d in ipairs(f:GetDescendants()) do
			if d:GetAttribute('_MeshForge') then d:Destroy()
			elseif d:IsA('BasePart') and d:GetAttribute('_MeshForgeHid') then
				d.LocalTransparencyModifier = 0; d:SetAttribute('_MeshForgeHid', nil)
				if d:GetAttribute('_MFQuery') ~= nil then d.CanQuery = d:GetAttribute('_MFQuery'); d:SetAttribute('_MFQuery', nil) end
			end
		end
	end
end

-- Weld the design onto the right-hand weapon and keep it there (re-applies on re-equip / respawn).
function M.equip(name)
	M.unequip()
	G.MeshForgeDesign = name
	G.MeshForgeGen = (G.MeshForgeGen or 0) + 1
	local gen = G.MeshForgeGen
	local applied, building
	local function apply()
		if building or gen ~= G.MeshForgeGen then return end -- big designs take seconds to build: never start a second build
		local f = weaponFolder()
		local h = f and f:FindFirstChild('Handle', true)
		if not h then return end
		if applied and applied.handle == h and applied.parts[1].part.Parent then
			-- keep native meshes and their effects hidden
			for _, d in ipairs(f:GetDescendants()) do
				if d:IsA('BasePart') and not d:GetAttribute('_MeshForge') and not d:GetAttribute('_SB2CustomPart') then
					d.LocalTransparencyModifier = 1; d:SetAttribute('_MeshForgeHid', true)
					-- hidden parts must never be stood on (the humanoid's floor check is a raycast)
					if d:GetAttribute('_MFQuery') == nil then d:SetAttribute('_MFQuery', d.CanQuery) end
					d.CanQuery = false
				end
			end
			hideFx(f)
			if applied.fxFolder ~= f then
				if G.MeshForgeFxConn then G.MeshForgeFxConn:Disconnect() end
				G.MeshForgeFxConn = f.DescendantAdded:Connect(function(d) task.defer(muteFx, d, f) end)
				applied.fxFolder = f
			end
			return
		end
		building = true
		local ok, parts = pcall(M.buildParts, name)
		building = false
		if not ok then warn('[MeshForge] build failed: ' .. tostring(parts)) return end
		-- equipped something else (or unequipped) while this was building: throw it away
		if gen ~= G.MeshForgeGen or not h.Parent then for _, e in ipairs(parts) do e.part:Destroy() end return end
		for _, e in ipairs(parts) do
			local w = Instance.new('Weld')
			w.Part0 = h; w.Part1 = e.part; w.C0 = CFrame.new(e.center)
			w.Parent = e.part
			e.part.CFrame = h.CFrame * w.C0
			e.part.Parent = h.Parent
		end
		applied = { handle = h, parts = parts }
	end
	local t = 0
	G.MeshForgeConn = RunService.Heartbeat:Connect(function(dt)
		t += dt
		if t < 0.5 then return end
		t = 0
		pcall(apply)
	end)
	pcall(apply)
end

-- Static preview window (own camera/light), tilted like the reference renders.
function M.preview(name, opts)
	opts = opts or {}
	if G.MeshForgePreview then pcall(function() G.MeshForgePreview:Destroy() end) end
	local gui = Instance.new('ScreenGui'); gui.Name = 'MeshForgePreview'; gui.IgnoreGuiInset = true; gui.DisplayOrder = 9999
	local vf = Instance.new('ViewportFrame', gui)
	vf.Size = UDim2.fromOffset(opts.w or 560, opts.h or 760); vf.Position = UDim2.new(0.62, -(opts.w or 560) / 2, 0.5, -(opts.h or 760) / 2)
	vf.BackgroundColor3 = opts.bg or Color3.fromRGB(235, 235, 238); vf.BorderSizePixel = 0
	vf.Ambient = Color3.fromRGB(165, 160, 155); vf.LightColor = Color3.fromRGB(255, 248, 235)
	vf.LightDirection = Vector3.new(-0.5, -0.6, -1)
	local model = Instance.new('Model', vf)
	for _, e in ipairs(M.buildParts(name)) do
		e.part.Anchored = true
		e.part.CFrame = CFrame.new(e.center)
		e.part.Parent = model
	end
	local cam = Instance.new('Camera', vf); vf.CurrentCamera = cam; cam.FieldOfView = 40
	local focus = opts.focus or Vector3.new(0, 4.8, 0)
	local dist = opts.dist or 24
	local yaw = math.rad(opts.yaw or 0)
	cam.CFrame = CFrame.lookAt(focus + Vector3.new(math.sin(yaw) * dist, 0, math.cos(yaw) * dist), focus) * CFrame.Angles(0, 0, math.rad(opts.roll or 90))
	gui.Parent = (gethui and gethui()) or game:GetService('CoreGui')
	G.MeshForgePreview = gui
	return gui
end

-- ---------- image designs: the reference render itself, as a texture on a thin layered card ----------
-- spec: file (raw RGBA, tip at top), w, h, length (studs), gripRow (pixel row held at the Handle)
M.imageDesigns = {
	['Vermillion Glory'] = { file = 'PlayerTools/vg_tex.rgba', w = 108, h = 528, length = 12.5, gripRow = 464, layers = 9, thick = 0.14 },
}
local function buildImagePart(spec)
	local W, H = spec.w, spec.h
	local buf = buffer.fromstring(readfile(spec.file))
	local img = AS:CreateEditableImage({ Size = Vector2.new(W, H) })
	img:WritePixelsBuffer(Vector2.zero, Vector2.new(W, H), buf)
	local row, sx, n = spec.gripRow, 0, 0
	for x = 0, W - 1 do
		if buffer.readu8(buf, (row * W + x) * 4 + 3) > 128 then sx += x; n += 1 end
	end
	local gx = n > 0 and sx / n or W / 2
	local S = spec.length / H
	local x0, x1 = (0 - gx) * S, (W - gx) * S
	local yt, yb = row * S, (row - H) * S
	local em = AS:CreateEditableMesh()
	local uv = { em:AddUV(Vector2.new(0, 1)), em:AddUV(Vector2.new(1, 1)), em:AddUV(Vector2.new(1, 0)), em:AddUV(Vector2.new(0, 0)) }
	local nf, nb = em:AddNormal(Vector3.new(0, 0, 1)), em:AddNormal(Vector3.new(0, 0, -1))
	local L = spec.layers or 7
	for i = 0, L - 1 do
		local z = -spec.thick / 2 + spec.thick * i / math.max(1, L - 1)
		local a = em:AddVertex(Vector3.new(x0, yb, z))
		local b = em:AddVertex(Vector3.new(x1, yb, z))
		local c = em:AddVertex(Vector3.new(x1, yt, z))
		local d = em:AddVertex(Vector3.new(x0, yt, z))
		for _, f in ipairs({ { { a, b, c }, { 1, 2, 3 }, nf }, { { a, c, d }, { 1, 3, 4 }, nf }, { { a, c, b }, { 1, 3, 2 }, nb }, { { a, d, c }, { 1, 4, 3 }, nb } }) do
			local fid = em:AddTriangle(f[1][1], f[1][2], f[1][3])
			em:SetFaceUVs(fid, { uv[f[2][1]], uv[f[2][2]], uv[f[2][3]] })
			em:SetFaceNormals(fid, { f[3], f[3], f[3] })
		end
	end
	local mp = AS:CreateMeshPartAsync(Content.fromObject(em))
	local sa = Instance.new('SurfaceAppearance'); sa.AlphaMode = Enum.AlphaMode.Transparency; sa.ColorMapContent = Content.fromObject(img); sa.Parent = mp
	mp.Material = Enum.Material.SmoothPlastic
	mp.Color = Color3.new(1, 1, 1)
	mp.CanCollide = false; mp.CanTouch = false; mp.CanQuery = false
	mp.Massless = true; mp.CastShadow = false
	mp.Name = 'MeshForge_Image'
	mp:SetAttribute('_MeshForge', true)
	return { part = mp, center = Vector3.new((x0 + x1) / 2, (yt + yb) / 2, 0) }
end
-- ---------- imported real models (converted from .glb by glb2rbx.py) ----------
-- .mesh: u32 nv, u32 nt, f32 pos[nv*3], f32 nrm[nv*3], f32 uv[nv*2], u32 idx[nt*3]; textures raw RGBA
M.importDesigns = {
	['Majestic Sword'] = { base = 'PlayerTools/imports/majestic', tex = 1024, chunk = 8000 },
}
local function loadImage(path, size)
	if not isfile(path) then return nil end
	local img = AS:CreateEditableImage({ Size = Vector2.new(size, size) })
	img:WritePixelsBuffer(Vector2.zero, Vector2.new(size, size), buffer.fromstring(readfile(path)))
	return img
end
local function buildImport(spec)
	local b = buffer.fromstring(readfile(spec.base .. '.mesh'))
	local nv, nt = buffer.readu32(b, 0), buffer.readu32(b, 4)
	local oP, oN, oU = 8, 8 + nv * 12, 8 + nv * 24
	local oI = oU + nv * 8
	local function P(i) local o = oP + i * 12 return Vector3.new(buffer.readf32(b, o), buffer.readf32(b, o + 4), buffer.readf32(b, o + 8)) end
	local function N(i) local o = oN + i * 12 return Vector3.new(buffer.readf32(b, o), buffer.readf32(b, o + 4), buffer.readf32(b, o + 8)) end
	local function U(i) local o = oU + i * 8 return Vector2.new(buffer.readf32(b, o), buffer.readf32(b, o + 4)) end
	local T = spec.tex
	local imgs = {
		color = spec.imgCache and spec.imgCache[spec.colorPath or (spec.base .. '_color.rgba')] or loadImage(spec.colorPath or (spec.base .. '_color.rgba'), T), normal = loadImage(spec.base .. '_normal.rgba', T),
		rough = loadImage(spec.base .. '_rough.rgba', T), metal = loadImage(spec.base .. '_metal.rgba', T),
	}
	local out = {}
	local per = spec.chunk or 8000
	for c0 = 0, nt - 1, per do
		local em = AS:CreateEditableMesh()
		local map = {}
		local mn, mx = Vector3.new(math.huge, math.huge, math.huge), Vector3.new(-math.huge, -math.huge, -math.huge)
		local function vid(i)
			local e = map[i]
			if e then return e end
			local p = P(i)
			mn = mn:Min(p); mx = mx:Max(p)
			e = { em:AddVertex(p), em:AddNormal(N(i)), em:AddUV(U(i)) }
			map[i] = e
			return e
		end
		for t = c0, math.min(nt, c0 + per) - 1 do
			local o = oI + t * 12
			local a, bb, c = vid(buffer.readu32(b, o)), vid(buffer.readu32(b, o + 4)), vid(buffer.readu32(b, o + 8))
			if spec.flip then a, c = c, a end
			local f = em:AddTriangle(a[1], bb[1], c[1])
			em:SetFaceNormals(f, { a[2], bb[2], c[2] })
			em:SetFaceUVs(f, { a[3], bb[3], c[3] })
		end
		local mp = AS:CreateMeshPartAsync(Content.fromObject(em))
		local sa = Instance.new('SurfaceAppearance')
		sa.AlphaMode = Enum.AlphaMode.Transparency
		if imgs.color then sa.ColorMapContent = Content.fromObject(imgs.color) end
		if imgs.normal and spec.normal ~= false then sa.NormalMapContent = Content.fromObject(imgs.normal) end
		if imgs.rough then sa.RoughnessMapContent = Content.fromObject(imgs.rough) end
		if imgs.metal then sa.MetalnessMapContent = Content.fromObject(imgs.metal) end
		sa.Parent = mp
		mp.Color = Color3.new(1, 1, 1); mp.Material = Enum.Material.SmoothPlastic
		mp.CanCollide = false; mp.CanTouch = false; mp.CanQuery = false
		mp.Massless = true; mp.CastShadow = false
		mp.Name = 'MeshForge_Import'; mp:SetAttribute('_MeshForge', true)
		out[#out + 1] = { part = mp, center = (mn + mx) / 2 }
	end
	return out
end

M.buildImportSpec = buildImport

local meshBuildParts = M.buildParts
function M.buildParts(name)
	local ispec = M.importDesigns[name]
	if ispec then return buildImport(ispec) end
	local spec = M.imageDesigns[name]
	if spec and (M.useImage ~= false) then return { buildImagePart(spec) } end
	return meshBuildParts(name)
end

G.MeshForge = M
return M
