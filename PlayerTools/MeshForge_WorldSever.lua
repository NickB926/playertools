-- MeshForge: WORLD SEVER, the shared ultimate every weapon can use.
-- One vertical draw and the cut doesn't stop at what's in front of you: it runs out to the horizon and up into
-- the sky. A beat of silence, then the world comes apart along it. The sky tears open into void, the ground
-- cracks open from your feet to the horizon, the land on each side heaves up and slides apart over a
-- glowing chasm. Then it mends.
--   S.worldSever(key)  key = 'crimson' | 'frost' | 'gear' | 'void' | 'tempest' | 'scythe' | 'orrery'
-- It is also added to each weapon's random ultimate pool (except the Orrery sword, which picks its own).
local G = getgenv()
local M = G.MeshForge
local S = G.MFSwing
assert(M and S and S.orreryKit, 'load MeshForge_Orrery.lua first')
local K = S.orreryKit
local RunService = game:GetService('RunService')
local TweenService = game:GetService('TweenService')
local Debris = game:GetService('Debris')
local Lighting = game:GetService('Lighting')
local lp = game:GetService('Players').LocalPlayer
local rawSfx, rawSfxFx, sparkle, shake, fxPart, fadeOut = K.sfx, K.sfxFx, K.sparkle, K.shake, K.fxPart, K.fadeOut
local function VOL() return tonumber(G.MFWorldSeverVolume) or 0.45 end
local function sfx(name, vol, pitch, gap) return rawSfx(name, (vol or 1) * VOL(), pitch, gap) end
local function sfxFx(name, vol, pitch, o) return rawSfxFx(name, (vol or 1) * VOL(), pitch, o) end
local TEX_SMOKE = 'rbxasset://textures/particles/smoke_main.dds'
local groundBelow, IMPACTS, ringPart, crescentMesh, FX = K.groundBelow, K.IMPACTS, K.ringPart, K.crescent, K.fx
local SR = Random.new()
local TEX_SPARK = 'rbxasset://textures/particles/sparkles_main.dds'
local function C(r, g, b) return Color3.fromRGB(r, g, b) end
local function NS(a, b) return NumberSequence.new({ NumberSequenceKeypoint.new(0, a), NumberSequenceKeypoint.new(1, b) }) end

local CFG = {
	crimson = { design = 'Crimson Oath', flag = 'MFCrimsonUltimate', meter = 'MFCrimsonLust', list = 'crimsonUltimates', col = C(220, 18, 40), hot = C(255, 90, 100), deep = C(70, 4, 14), tint = C(255, 150, 150), tear = C(6, 0, 4) },
	frost = { design = 'Glacial Requiem', flag = 'MFFrostUltimate', meter = 'MFFrostChill', list = 'frostUltimates', col = C(100, 185, 255), hot = C(200, 240, 255), deep = C(15, 35, 80), tint = C(170, 210, 255), tear = C(0, 4, 14) },
	gear = { design = 'Gearbreaker', flag = 'MFGearUltimate', meter = 'MFGearPressure', list = 'gearUltimates', col = C(255, 160, 50), hot = C(255, 235, 170), deep = C(90, 40, 8), tint = C(255, 210, 160), tear = C(10, 5, 0) },
	void = { design = 'Voidrend Gauntlets', flag = 'MFVoidUltimate', meter = 'MFVoidMass', list = 'voidUltimates', col = C(150, 70, 255), hot = C(235, 120, 255), deep = C(30, 0, 60), tint = C(215, 185, 255), tear = C(2, 0, 6) },
	tempest = { design = 'Tempest Heart', flag = 'MFTempestUltimate', meter = 'MFTempestCharge', list = 'tempestUltimates', col = C(110, 180, 255), hot = C(240, 250, 255), deep = C(25, 30, 90), tint = C(185, 205, 255), tear = C(2, 2, 10) },
	scythe = { design = 'Celestial Orrery (scythe)', flag = 'MFScytheUltimate', meter = 'MFScytheHarvest', list = 'scytheUltimates', col = C(190, 110, 255), hot = C(245, 235, 255), deep = C(40, 15, 90), tint = C(215, 195, 255), tear = C(3, 0, 10) },
	orrery = { design = 'Celestial Orrery', flag = 'MFOrreryUltimate', col = C(170, 120, 255), hot = C(130, 230, 255), deep = C(25, 20, 80), tint = C(200, 200, 255), tear = C(2, 0, 10) },
}

-- its own animation: a low crouched draw stance, then one huge rising vertical cut that ends overhead
do
	local function sw(len, keys) return { len = len, keys = keys } end
	S.swings['WS Ready'] = sw(1.6, {
		{ t = 0.00, J = { Root = { 0, -10, 0 }, Waist = { 0, -10, 0 } } },
		{ t = 0.45, J = { Root = { 0, -30, 0, 0, -0.9, 0 }, Waist = { 14, -35, 0 }, Neck = { -6, 30, 0 }, RShoulder = { 12, 0, 30 }, RElbow = { 22, 0, 0 }, RWrist = { 0, 0, 30 }, LShoulder = { 42, 0, -30 }, LElbow = { 64, 0, 0 }, RHip = { 70, 0, 0 }, LHip = { -22, 0, 0 } } },
		{ t = 1.60, J = { Root = { 0, -36, 0, 0, -1.05, 0.15 }, Waist = { 18, -40, 0 }, Neck = { -8, 34, 0 }, RShoulder = { 6, 0, 34 }, RElbow = { 18, 0, 0 }, RWrist = { 0, 0, 34 }, LShoulder = { 46, 0, -32 }, LElbow = { 70, 0, 0 }, RHip = { 76, 0, 0 }, LHip = { -26, 0, 0 } } },
	})
	S.swings['WS Draw'] = sw(0.9, {
		{ t = 0.00, J = { Root = { 0, -36, 0, 0, -1.05, 0.15 }, Waist = { 18, -40, 0 }, Neck = { -8, 34, 0 }, RShoulder = { 6, 0, 34 }, RElbow = { 18, 0, 0 }, RWrist = { 0, 0, 34 }, LShoulder = { 46, 0, -32 }, LElbow = { 70, 0, 0 }, RHip = { 76, 0, 0 }, LHip = { -26, 0, 0 } } },
		{ t = 0.12, J = { Root = { 0, -40, 0, 0, -1.15, 0.25 }, Waist = { 20, -44, 0 }, Neck = { -8, 36, 0 }, RShoulder = { 2, 0, 38 }, RElbow = { 14, 0, 0 }, RWrist = { 0, 0, 38 }, LShoulder = { 48, 0, -34 }, LElbow = { 72, 0, 0 }, RHip = { 80, 0, 0 }, LHip = { -28, 0, 0 } } },
		{ t = 0.22, J = { Root = { -8, -4, 0, 0, -0.3, -0.5 }, Waist = { -8, -4, 0 }, Neck = { -10, 0, 0 }, RShoulder = { 96, 0, 8 }, RElbow = { 4, 0, 0 }, RWrist = { 0, 0, 0 }, LShoulder = { 22, 0, -58 }, LElbow = { 20, 0, 0 }, RHip = { 44, 0, 0 }, LHip = { -30, 0, 0 } } },
		{ t = 0.32, J = { Root = { -16, 8, 0, 0, 0.45, -0.9 }, Waist = { -24, 12, 0 }, Neck = { -18, -6, 0 }, RShoulder = { 178, 0, -4 }, RElbow = { 4, 0, 0 }, RWrist = { 0, 0, -22 }, LShoulder = { 10, 0, -82 }, LElbow = { 8, 0, 0 }, RHip = { 18, 0, 0 }, LHip = { -40, 0, 0 } } },
		{ t = 0.90, J = { Root = { -11, 6, 0, 0, 0.25, -0.75 }, Waist = { -18, 9, 0 }, Neck = { -14, -4, 0 }, RShoulder = { 170, 0, -6 }, RElbow = { 12, 0, 0 }, RWrist = { 0, 0, -18 }, LShoulder = { 14, 0, -72 }, LElbow = { 14, 0, 0 }, RHip = { 22, 0, 0 }, LHip = { -34, 0, 0 } } },
	})
end
local FLAGS = { 'MFCrimsonUltimate', 'MFFrostUltimate', 'MFGearUltimate', 'MFVoidUltimate', 'MFTempestUltimate', 'MFScytheUltimate', 'MFOrreryUltimate' }
local function anyUlt() for _, f in ipairs(FLAGS) do if G[f] then return true end end return false end

local function myRoot()
	local ch = lp.Character
	return ch and ch:FindFirstChild('HumanoidRootPart'), ch and ch:FindFirstChildOfClass('Humanoid')
end
local function flatLook(cf)
	local l = Vector3.new(cf.LookVector.X, 0, cf.LookVector.Z)
	return l.Magnitude > 0.01 and l.Unit or Vector3.zAxis
end
local function ground(pos) return groundBelow(pos) or (pos - Vector3.new(0, 3, 0)) end
local function groundInfo(pos)
	local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Exclude
	local ex = { FX, workspace.CurrentCamera }
	if lp.Character then ex[#ex + 1] = lp.Character end
	for _, n in ipairs({ 'CharacterItems', 'Characters' }) do local f = workspace:FindFirstChild(n); if f then ex[#ex + 1] = f end end
	rp.FilterDescendantsInstances = ex
	local r = workspace:Raycast(pos + Vector3.new(0, 40, 0), Vector3.new(0, -400, 0), rp)
	if not r then return pos - Vector3.new(0, 3, 0), C(70, 75, 60), Enum.Material.Slate, false end
	local col, mat = r.Instance.Color, r.Material
	local isT = r.Instance:IsA('Terrain') and mat ~= Enum.Material.Water
	if r.Instance:IsA('Terrain') then
		if mat == Enum.Material.Water then col = C(40, 70, 90)
		else local ok, c2 = pcall(function() return workspace.Terrain:GetMaterialColor(mat) end); col = ok and c2 or C(80, 90, 60) end
	end
	if mat == Enum.Material.Air or mat == Enum.Material.Water then mat = Enum.Material.Slate end
	return r.Position, col, mat, isT
end
local function cutLine(a, b, col, w, life)
	local d = b - a
	local p = fxPart({ Material = Enum.Material.Neon, Color = col, Size = Vector3.new(w, w, d.Magnitude), CFrame = CFrame.lookAt(a + d / 2, b) })
	TweenService:Create(p, TweenInfo.new(life, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Size = Vector3.new(0.01, w * 3, d.Magnitude * 1.05), Transparency = 1 }):Play()
	Debris:AddItem(p, life + 0.05)
end
local function flatRing(pos, col, r0, r1, life, tr0)
	local r = ringPart(); r.Color = col
	local bs = r.Size
	r.CFrame = CFrame.new(pos); r.Size = Vector3.new(bs.X * r0, bs.Y * 1.5, bs.Z * r0); r.Transparency = tr0 or 0.05; r.Parent = FX
	TweenService:Create(r, TweenInfo.new(life, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Size = Vector3.new(bs.X * r1, bs.Y * 3, bs.Z * r1), Transparency = 1 }):Play()
	Debris:AddItem(r, life + 0.05)
end
-- the weapon's own moves (whatever moveset it's using): a wind-up and the draw
local function moves()
	local ok, set, list, base = pcall(S.m1Resolve)
	if not ok or type(list) ~= 'table' then return function() end end
	return function(i, dur)
		local n = (type(i) == 'string') and i or list[i]
		if n and S.swings[n] then pcall(S.play, n, { replace = true, base = base, duration = dur }) end
	end
end

-- the damage: the terrain along the cut is carved out chunk by chunk (cliffs included, all the way up), and
-- map parts in its way are sliced away or thrown aside. Everything is remembered and put back later.
-- Only your own screen ever changes.
local function excludeList()
	local ex = { FX, workspace.CurrentCamera }
	if lp.Character then ex[#ex + 1] = lp.Character end
	for _, n in ipairs({ 'CharacterItems', 'Characters' }) do local f = workspace:FindFirstChild(n); if f then ex[#ex + 1] = f end end
	return ex
end
local function restoreCut(c)
	if not c then return end
	for _, ch in ipairs(c.chunks or {}) do
		if ch.region and ch.filled then pcall(function() workspace.Terrain:WriteVoxels(ch.region, 4, ch.mats, ch.occ) end) end
	end
	for _, r in ipairs(c.parts or {}) do
		pcall(function()
			local p = r.part
			if p.Parent then p.CFrame = r.cf; p.Transparency = r.tr; p.CanCollide = r.cc; p.Anchored = r.an end
		end)
	end
	for _, q in ipairs(c.scar or {}) do pcall(function() q:Destroy() end) end
end
G.MFWorldSeverRestore = restoreCut
local function surfaceTop(pos, rp)
	local r = workspace:Raycast(Vector3.new(pos.X, pos.Y + 900, pos.Z), Vector3.new(0, -1500, 0), rp)
	return r and r.Position.Y or pos.Y
end
-- read the terrain along the cut before cutting it (yields a little)
local function readCut(o, look, right, LEN, W)
	local c = { chunks = {}, parts = {}, seen = {}, pushes = {}, safe = {}, models = {} }
	-- never touch what you're standing on (or anything in the same model)
	pcall(function()
		local root = lp.Character and lp.Character:FindFirstChild('HumanoidRootPart')
		local rp0 = RaycastParams.new(); rp0.FilterType = Enum.RaycastFilterType.Exclude; rp0.FilterDescendantsInstances = excludeList()
		local hit = root and workspace:Raycast(root.Position, Vector3.new(0, -60, 0), rp0)
		if hit and hit.Instance and not hit.Instance:IsA('Terrain') then
			c.safe[hit.Instance] = true
			local m = hit.Instance:FindFirstAncestorWhichIsA('Model')
			if m and m ~= workspace then for _, d in ipairs(m:GetDescendants()) do if d:IsA('BasePart') then c.safe[d] = true end end end
		end
	end)
	local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Exclude; rp.FilterDescendantsInstances = excludeList()
	local CH = 64
	local n = 0
	for d = 6, LEN - 1, CH do -- starts 6 studs ahead of you so the ground under your feet stays
		local cen = o + look * (d + CH / 2)
		local here = surfaceTop(cen, rp)
		local top = math.max(here, surfaceTop(cen + right * W, rp), surfaceTop(cen - right * W, rp), surfaceTop(cen + look * CH * 0.4, rp), surfaceTop(cen - look * CH * 0.4, rp))
		local bottom = math.min(o.Y, here) - (G.MFWorldSeverDepth or 200)
		top = math.min(top + 8, bottom + 1500)
		local h = top - bottom
		local mid = Vector3.new(cen.X, bottom + h / 2, cen.Z)
		local ch = { cf = CFrame.lookAt(mid, mid + look), size = Vector3.new(W * 2, h, CH + 1), d = d }
		pcall(function()
			local hx = math.abs(right.X) * W + math.abs(look.X) * CH / 2 + 4
			local hz = math.abs(right.Z) * W + math.abs(look.Z) * CH / 2 + 4
			local region = Region3.new(Vector3.new(cen.X - hx, bottom - 4, cen.Z - hz), Vector3.new(cen.X + hx, top + 4, cen.Z + hz)):ExpandToGrid(4)
			ch.mats, ch.occ = workspace.Terrain:ReadVoxels(region, 4)
			ch.region = region
		end)
		c.chunks[#c.chunks + 1] = ch
		n += 1
		if n % 4 == 0 then task.wait() end
	end
	return c
end
-- the cut passes through one chunk: carve the terrain, slice or throw the parts
local function smashChunk(c, ch, o, right, W, col, hot)
	if ch.done then return end
	ch.done = true
	if ch.region then
		local ok = pcall(function() workspace.Terrain:FillBlock(ch.cf, ch.size, Enum.Material.Air) end)
		ch.filled = ok
	end
	local op = OverlapParams.new(); op.FilterType = Enum.RaycastFilterType.Exclude; op.FilterDescendantsInstances = excludeList()
	local ok, hits = pcall(function() return workspace:GetPartBoundsInBox(ch.cf, ch.size + Vector3.new(W * 2, 0, 0), op) end)
	if not ok or not hits then return end
	-- a hit part pulls in the rest of its model (a tree's trunk drags its leaves along)
	local list, inList = {}, {}
	local function add(q) if not inList[q] then inList[q] = true; list[#list + 1] = q end end
	for _, q in ipairs(hits) do
		add(q)
		local m = q:FindFirstAncestorWhichIsA('Model')
		if m and m ~= workspace and not c.models[m] then
			c.models[m] = true
			local parts = m:GetDescendants()
			if #parts < 400 then for _, d in ipairs(parts) do if d:IsA('BasePart') then add(d) end end end
		end
	end
	local done = 0
	for _, p in ipairs(list) do
		if #c.parts >= 4000 or done >= 400 then break end
		if p:IsA('BasePart') and not p:IsA('Terrain') and not c.safe[p] and not (p.Size.X >= 120 and p.Size.Z >= 120) and math.max(p.Size.X, p.Size.Y, p.Size.Z) < 600 and not string.find(string.lower(p.Name), 'baseplate', 1, true) and not c.seen[p] then
			local a, isChar = p, false
			while a and a ~= workspace do if a:FindFirstChildOfClass('Humanoid') then isChar = true break end a = a.Parent end
			if not isChar then
				c.seen[p] = true
				done += 1
				c.parts[#c.parts + 1] = { part = p, cf = p.CFrame, tr = p.Transparency, cc = p.CanCollide, an = p.Anchored }
				p.Anchored = true
				p.CanCollide = false
				local model = p:FindFirstAncestorWhichIsA('Model')
				if model == workspace then model = nil end
				local key = model or p
				local pivot = model and model:GetPivot() or p.CFrame
				local lat = (pivot.Position - o):Dot(right)
				if math.abs(lat) < W * 0.7 then
					-- right in the cut: sliced away into light
					if SR:NextNumber() < 0.3 then sparkle(p.Position, ColorSequence.new(hot, col), 6, NumberRange.new(8, 18), 0.4) end
					TweenService:Create(p, TweenInfo.new(0.45), { Transparency = 1 }):Play()
				else
					-- beside it: the whole thing is blasted up and away, tumbling, and fades out
					local push = c.pushes[key]
					if not push then
						local s = lat >= 0 and 1 or -1
						local newPivot = (pivot + right * s * SR:NextNumber(30, 70) + Vector3.new(0, SR:NextNumber(25, 60), 0)) * CFrame.Angles(SR:NextNumber(-1.2, 1.2), SR:NextNumber(-1, 1), -s * SR:NextNumber(1, 2.4))
						push = { from = pivot, to = newPivot, t = SR:NextNumber(0.9, 1.4) }
						c.pushes[key] = push
					end
					local target = push.to * push.from:ToObjectSpace(p.CFrame)
					TweenService:Create(p, TweenInfo.new(push.t, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { CFrame = target }):Play()
					TweenService:Create(p, TweenInfo.new(push.t * 0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, push.t * 0.5), { Transparency = 1 }):Play()
				end
			end
		end
	end
end

-- ---------- on-screen spectacle (your screen only) ----------
local function screenGui()
	local pg = lp:FindFirstChildOfClass('PlayerGui'); if not pg then return nil end
	local g = Instance.new('ScreenGui'); g.Name = 'MFWorldSeverScreen'; g.IgnoreGuiInset = true; g.ResetOnSpawn = false; g.DisplayOrder = 50
	g.Parent = pg
	return g
end
-- the name of the move, written across the screen, waiting to be cut in half
local function titleCard(text, col)
	local g = screenGui(); if not g then return { slice = function() end } end
	local holder = Instance.new('Frame'); holder.BackgroundTransparency = 1; holder.Size = UDim2.new(1, 0, 0, 150); holder.Position = UDim2.new(0, 0, 0.5, -75); holder.Parent = g
	local halves = {}
	for i = 1, 2 do
		local clip = Instance.new('Frame'); clip.BackgroundTransparency = 1; clip.ClipsDescendants = true
		clip.Size = UDim2.new(1, 0, 0.5, 0); clip.Position = UDim2.new(0, 0, (i - 1) * 0.5, 0); clip.Parent = holder
		local t = Instance.new('TextLabel'); t.BackgroundTransparency = 1; t.Size = UDim2.new(1, 0, 2, 0); t.Position = UDim2.new(0, 0, -(i - 1), 0)
		t.Font = Enum.Font.Antique; t.Text = text; t.TextScaled = true; t.TextColor3 = Color3.new(1, 1, 1); t.TextTransparency = 1; t.Parent = clip
		local st = Instance.new('UIStroke'); st.Color = col; st.Thickness = 3; st.Transparency = 1; st.Parent = t
		halves[i] = { clip = clip, t = t, st = st }
	end
	local sc = Instance.new('UIScale'); sc.Scale = 1.35; sc.Parent = holder
	TweenService:Create(sc, TweenInfo.new(1.2, Enum.EasingStyle.Quint), { Scale = 1 }):Play()
	for _, h in ipairs(halves) do
		TweenService:Create(h.t, TweenInfo.new(0.35), { TextTransparency = 0.05 }):Play()
		TweenService:Create(h.st, TweenInfo.new(0.35), { Transparency = 0 }):Play()
	end
	local o = {}
	function o.slice()
		local line = Instance.new('Frame'); line.BorderSizePixel = 0; line.BackgroundColor3 = Color3.new(1, 1, 1); line.AnchorPoint = Vector2.new(0, 0.5)
		line.Size = UDim2.new(0, 0, 0, 4); line.Position = UDim2.new(0, 0, 0.5, 0); line.Parent = holder
		TweenService:Create(line, TweenInfo.new(0.1, Enum.EasingStyle.Quart), { Size = UDim2.new(1, 0, 0, 4) }):Play()
		task.delay(0.12, function()
			TweenService:Create(line, TweenInfo.new(0.4), { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0) }):Play()
			for i, h in ipairs(halves) do
				local s = (i == 1) and -1 or 1
				TweenService:Create(h.clip, TweenInfo.new(0.9, Enum.EasingStyle.Quint), { Position = h.clip.Position + UDim2.new(0.06 * -s, 0, 0, 40 * s), Rotation = 0 }):Play()
				TweenService:Create(h.t, TweenInfo.new(0.9), { TextTransparency = 1 }):Play()
				TweenService:Create(h.st, TweenInfo.new(0.9), { Transparency = 1 }):Play()
			end
		end)
		Debris:AddItem(g, 1.3)
	end
	return o
end
-- the screen itself cracks like glass, then the pieces fall away
local function screenCrack(col)
	local g = screenGui(); if not g then return end
	local vp = workspace.CurrentCamera.ViewportSize
	local c = Vector2.new(vp.X * 0.5, vp.Y * 0.45)
	local segs = {}
	local function seg(a, b, w)
		local d = b - a
		local f = Instance.new('Frame'); f.BorderSizePixel = 0; f.BackgroundColor3 = Color3.new(1, 1, 1); f.AnchorPoint = Vector2.new(0.5, 0.5)
		f.Size = UDim2.fromOffset(d.Magnitude + 2, w); f.Position = UDim2.fromOffset((a.X + b.X) / 2, (a.Y + b.Y) / 2)
		f.Rotation = math.deg(math.atan2(d.Y, d.X)); f.Parent = g
		local st = Instance.new('UIStroke'); st.Color = col; st.Thickness = 1.5; st.Parent = f
		segs[#segs + 1] = f
	end
	for k = 1, 14 do
		local a = k / 14 * math.pi * 2 + SR:NextNumber(-0.2, 0.2)
		local p = c
		for s = 1, 4 do
			a += SR:NextNumber(-0.35, 0.35)
			local q = p + Vector2.new(math.cos(a), math.sin(a)) * SR:NextNumber(vp.Magnitude * 0.06, vp.Magnitude * 0.16)
			seg(p, q, math.max(1, 4 - s))
			p = q
		end
	end
	task.delay(0.55, function()
		for _, f in ipairs(segs) do
			if f.Parent then
				TweenService:Create(f, TweenInfo.new(SR:NextNumber(0.5, 0.9), Enum.EasingStyle.Quad, Enum.EasingDirection.In),
					{ Position = f.Position + UDim2.fromOffset(SR:NextNumber(-60, 60), SR:NextNumber(200, 500)), Rotation = f.Rotation + SR:NextNumber(-90, 90), BackgroundTransparency = 1 }):Play()
			end
		end
	end)
	Debris:AddItem(g, 1.6)
end
local function blurPulse(size, t)
	local b = Instance.new('BlurEffect'); b.Name = 'MFWorldSeverBlur'; b.Size = size; b.Parent = game:GetService('Lighting')
	TweenService:Create(b, TweenInfo.new(t), { Size = 0 }):Play()
	Debris:AddItem(b, t + 0.1)
end

local function sever(cfg)
	if anyUlt() then return false end
	local root, hum = myRoot()
	if not (root and hum) then return false end
	local cam = S.ultCam
	if cam then cam.claim() end
	G[cfg.flag] = true
	if S.clearAll and G.MFAutoClear ~= false then pcall(S.clearAll) end -- trees, flowers, rocks: gone from your screen
	local col, hot, deep = cfg.col, cfg.hot, cfg.deep
	local cc = Instance.new('ColorCorrectionEffect'); cc.Name = 'MFWorldSever'; cc.Parent = Lighting
	TweenService:Create(cc, TweenInfo.new(0.5), { TintColor = cfg.tint:Lerp(Color3.new(1, 1, 1), 0.5), Saturation = -0.5, Contrast = 0.3, Brightness = -0.08 }):Play()
	local function flashScreen(b, back)
		TweenService:Create(cc, TweenInfo.new(0.04), { Brightness = b }):Play()
		task.delay(0.08, function() if cc.Parent then TweenService:Create(cc, TweenInfo.new(back or 0.5), { Brightness = -0.05 }):Play() end end)
	end
	local spawned = {}
	local function keep(p) spawned[#spawned + 1] = p return p end
	task.spawn(function()
		local ok, err = pcall(function()
			local look = flatLook(root.CFrame)
			local right = look:Cross(Vector3.yAxis).Unit
			local o = ground(root.Position)
			local LEN, SKY, W, SEG = G.MFWorldSeverLen or 4040, 800, 22, 80
			local mid = o + look * (LEN / 2)
			local play = moves()
			local carved
			-- the camera: high and off to one side, so the sky tear reads as a wall and you look down the crack
			local side = (SR:NextNumber() < 0.5) and 1 or -1
			local camDir = (look * math.cos(math.rad(38)) + right * side * math.sin(math.rad(38))).Unit
			local camAt = o + look * 20
			local function shotOn()
				local t0 = os.clock()
				local s2 = side * 0.12
				local dir = (look + right * s2).Unit
				-- low behind you to see the wave leave, then a huge crane up and out to an aerial view of the whole cut
				local A = G.MFWorldSeverAerial or 1
				local nearPos = o - look * 40 + right * side * 12 + Vector3.new(0, 18, 0)
				local nearAt = o + look * 300 + Vector3.new(0, 40, 0)
				local farPos = o - look * 900 * A + right * side * 1100 * A + Vector3.new(0, 1000 * A, 0)
				local farAt = o + look * math.min(LEN * 0.35, 1400) + Vector3.new(0, 40, 0)
				if cam then pcall(cam.shot, 'path', 14, { hold = true, free = true, path = function(_, el)
					local k = math.clamp((el - 0.6) / 1.7, 0, 1)
					k = k * k * (3 - 2 * k)
					return nearPos:Lerp(farPos, k), nearAt:Lerp(farAt, k), 70 + 6 * k
				end }) end
			end
			local L = game:GetService('Lighting')
			local expo0 = G.MFWorldSeverExpo or L.ExposureCompensation
			G.MFWorldSeverExpo = expo0
			-- I. the stillness: energy rises off the ground and is drawn into the weapon
			if cam then pcall(cam.shot, 'low', 1.6, { hold = true, ahead = 6 }) end
			play('WS Ready', 1.6)
			sfxFx('portal', 0.8, 0.4, { reverb = 6 })
			sfx('chargeUp', 0.7, 0.55)
			local aura = fxPart({ Shape = Enum.PartType.Ball, Material = Enum.Material.Neon, Color = col, Transparency = 0.75, Size = Vector3.one * 2, CFrame = CFrame.new(root.Position) })
			TweenService:Create(aura, TweenInfo.new(1.5, Enum.EasingStyle.Quad), { Size = Vector3.one * 9, Transparency = 0.85 }):Play()
			for i = 1, 24 do
				local a = SR:NextNumber(0, math.pi * 2)
				local from = root.Position + Vector3.new(math.cos(a) * SR:NextNumber(6, 18), SR:NextNumber(-2, 1), math.sin(a) * SR:NextNumber(6, 18))
				cutLine(from, root.Position + Vector3.new(0, 1.2, 0), (i % 3 == 0) and hot or col, 0.1, 0.3)
				if i % 4 == 0 then flatRing(o + Vector3.new(0, 0.3, 0), col, 18, 2, 0.4, 0.4) end
				task.wait(0.055)
			end
			TweenService:Create(cc, TweenInfo.new(0.4), { Saturation = -0.85, Brightness = -0.15, Contrast = 0.4 }):Play()
			-- II. the draw: one vertical cut, ground to sky, out to the horizon
			if cam then pcall(cam.shot, 'low', 2.4, { hold = true, ahead = 26 }) end
			TweenService:Create(L, TweenInfo.new(0.6), { ExposureCompensation = expo0 - 1.2 }):Play()
			play('WS Draw', 0.9)
			task.wait(0.26)
			sfx('swoosh', 1, 0.45); sfx('laserCue', 0.7, 0.6)
			flashScreen(0.9, 0.15)
			fadeOut(aura, 0.2)
			local planeTo = CFrame.lookAt(mid + Vector3.new(0, SKY / 2 - 6, 0), mid + Vector3.new(0, SKY / 2 - 6, 0) + look)
			local plane = keep(fxPart({ Material = Enum.Material.Neon, Color = Color3.new(1, 1, 1), Size = Vector3.new(0.5, 1, 1), CFrame = CFrame.lookAt(o + look * 2, o + look * 3) }))
			TweenService:Create(plane, TweenInfo.new(0.14, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), { Size = Vector3.new(0.6, SKY, LEN), CFrame = planeTo }):Play()
			local arc = crescentMesh('thin')
			local bs = arc.Size
			arc.Color = Color3.new(1, 1, 1); arc.Transparency = 0.02
			arc.CFrame = CFrame.lookAt(root.Position + look * 3 + Vector3.new(0, 3, 0), root.Position + look * 4 + Vector3.new(0, 3, 0)) * CFrame.Angles(0, 0, math.pi / 2)
			arc.Size = Vector3.new(bs.X * 26, bs.Y * 3, bs.Z * 26); arc.Parent = FX
			TweenService:Create(arc, TweenInfo.new(0.4, Enum.EasingStyle.Quint), { Size = Vector3.new(bs.X * 36, bs.Y * 3, bs.Z * 36), Transparency = 1 }):Play()
			Debris:AddItem(arc, 0.45)
			-- the crack line on the ground races out to the horizon
			local crack = keep(fxPart({ Material = Enum.Material.Neon, Color = Color3.new(1, 1, 1), Size = Vector3.new(0.7, 0.4, 1), CFrame = CFrame.lookAt(o + Vector3.new(0, 0.25, 0), o + Vector3.new(0, 0.25, 0) + look) }))
			TweenService:Create(crack, TweenInfo.new(0.14, Enum.EasingStyle.Quart), { Size = Vector3.new(0.7, 0.4, LEN), CFrame = CFrame.lookAt(mid + Vector3.new(0, 0.25, 0), mid + Vector3.new(0, 0.25, 0) + look) }):Play()
			for k = -2, 2 do
				if k ~= 0 then
					local ghost = fxPart({ Material = Enum.Material.Neon, Color = hot, Transparency = 0.35, Size = Vector3.new(0.3, SKY, LEN), CFrame = planeTo * CFrame.Angles(0, math.rad(k * 1.6), math.rad(k * 2.5)) })
					TweenService:Create(ghost, TweenInfo.new(0.5 + math.abs(k) * 0.1), { Transparency = 1, Size = Vector3.new(0.05, SKY, LEN) }):Play()
					Debris:AddItem(ghost, 0.8)
				end
			end
			task.wait(0.14)
			TweenService:Create(plane, TweenInfo.new(0.6), { Size = Vector3.new(0.15, SKY, LEN), Color = hot }):Play()
			TweenService:Create(crack, TweenInfo.new(0.6), { Color = hot }):Play()
			-- III. silence
			local title = titleCard('WORLD SEVER', col)
			sfx('crackSkill', 0.6, 0.5)
			TweenService:Create(cc, TweenInfo.new(0.15), { Saturation = -1, Contrast = 0.55, Brightness = -0.2, TintColor = Color3.new(1, 1, 1) }):Play()
			local tRead = os.clock()
			sfxFx('laserCue', 0.7, 0.3, { slide = 2.6, slideT = 1.25, reverb = 4 })
			sfxFx('holeEnergy', 0.6, 0.4, { slide = 1.8, slideT = 1.25 })
			task.spawn(function() for _ = 1, 2 do sfxFx('bang', 0.9, 0.35, { reverb = 3 }); task.wait(0.55) end end)
			TweenService:Create(L, TweenInfo.new(1.2), { ExposureCompensation = expo0 - 2.2 }):Play()
			-- a cut from earlier still open? close it before reading the ground again
			if G.MFWorldSeverCarved then
				local c = G.MFWorldSeverCarved; G.MFWorldSeverCarved = nil
				restoreCut(c)
			end
			-- read the ground along the whole cut first, so it can be put back later
			carved = readCut(o, look, right, LEN, W)
			G.MFWorldSeverCarved = carved
			task.wait(math.max(0.2, 1.3 - (os.clock() - tRead)))
			pcall(title.slice)
			sfxFx('swoosh', 0.8, 0.5, { reverb = 3 })
			task.wait(1.05)
			-- the delayed reaction: the cut has landed but nothing breaks yet. Dead quiet, the line just hangs
			-- there flickering, a beat too long... then one sharp tick and it all goes
			-- (length: G.MFWorldSeverDelay, default 1.2s; 0 = none)
			local DELAY = tonumber(G.MFWorldSeverDelay) or 1.2
			if DELAY > 0 then
				TweenService:Create(cc, TweenInfo.new(0.3), { Saturation = -1, Brightness = -0.28, Contrast = 0.6 }):Play()
				TweenService:Create(plane, TweenInfo.new(0.3), { Size = Vector3.new(0.06, SKY, LEN), Transparency = 0.4 }):Play()
				TweenService:Create(crack, TweenInfo.new(0.3), { Size = Vector3.new(0.3, 0.4, LEN), Transparency = 0.3 }):Play()
				local tD = os.clock()
				local flick = 0
				while os.clock() - tD < DELAY do
					local el = os.clock() - tD
					-- the odd flicker and a stray spark along the line, more of them as it gets close
					if el - flick > (0.18 - 0.12 * (el / DELAY)) then
						flick = el
						local k = SR:NextNumber()
						pcall(function() plane.Transparency = (k < 0.5) and 0.1 or 0.55; crack.Transparency = (k < 0.5) and 0 or 0.4 end)
						local p = o + look * SR:NextNumber(4, math.min(LEN, 220)) + Vector3.new(0, 0.3, 0)
						cutLine(p, p + Vector3.new(SR:NextNumber(-1, 1), SR:NextNumber(1.5, 4), SR:NextNumber(-1, 1)), hot, 0.06, 0.15)
					end
					RunService.Heartbeat:Wait()
				end
				pcall(function() plane.Transparency = 0; crack.Transparency = 0 end)
				sfx('discHit', 0.8, 1.6)
				task.wait(0.06)
			end
			-- IV. the world comes apart

			shotOn()
			if cam then pcall(cam.punch, 34, 1) end
			pcall(blurPulse, 24, 0.7)
			flashScreen(1, 0.6)
			TweenService:Create(cc, TweenInfo.new(0.3), { Saturation = 0.35, Contrast = 0.45, Brightness = -0.05, TintColor = cfg.tint }):Play()
			sfxFx('nuke', 1, 0.45, { reverb = 6, distort = 0.45 })
			sfxFx('bigBoom', 1, 0.5, { reverb = 8, slide = 0.22, slideT = 2.5 })
			sfxFx('riftBlast', 1, 0.55, { echo = 0.28 })
			sfx('crackSkill', 1, 0.45)
			task.delay(0.35, function() sfxFx('beamBlast', 0.9, 0.5, { reverb = 5 }) end)
			L.ExposureCompensation = expo0 + 1.5
			TweenService:Create(L, TweenInfo.new(1.2), { ExposureCompensation = expo0 - 0.6 }):Play()
			pcall(K.setLite, true)
			plane.Color = col
			TweenService:Create(plane, TweenInfo.new(0.5), { Transparency = 1 }):Play()
			crack:Destroy()
			-- the tear in the sky: a rift hanging high over the far end of the cut, a ragged crack in the sky itself.
			-- Faces back down the cut at you, fattest in the middle and pinched at the ends, the dark inside
			-- see-through (the sky shows faintly behind it), burning lips and a soft glow around it
			local RH = G.MFWorldSeverRiftH or 640
			local riftAt = o + look * math.min(LEN * 0.5, 1800) + Vector3.new(0, 80 + RH / 2, 0)
			local tilt = math.rad(SR:NextNumber(-14, 14))
			local riftUp = (CFrame.fromAxisAngle(look, tilt) * Vector3.yAxis).Unit
			local riftSide = riftUp:Cross(look).Unit
			local tearCF = CFrame.fromMatrix(riftAt, riftSide, riftUp)
			local void = keep(fxPart({ Transparency = 1, Size = Vector3.new(60, RH, 2), CFrame = tearCF })) -- holds the stars and light
			local tearSegs = {}
			do
				local N, MAXW = 18, G.MFWorldSeverRiftW or 130
				local pts = {}
				for i = 0, N do
					local t = i / N
					local off = (i == 0 or i == N) and 0 or SR:NextNumber(-1, 1) * 46 * math.sin(math.pi * t)
					pts[i] = riftAt + riftUp * (RH * (t - 0.5)) + riftSide * off
				end
				for i = 1, N do
					local a, b = pts[i - 1], pts[i]
					local vy = (b - a).Unit
					local vx = vy:Cross(look).Unit
					local cf = CFrame.fromMatrix((a + b) / 2, vx, vy)
					local len = (b - a).Magnitude + 2
					local tc = (i - 0.5) / N
					local w = MAXW * math.sin(math.pi * tc) ^ 0.75 * SR:NextNumber(0.75, 1.15) + 4
					local s = {
						cf = cf, len = len, w = w,
						delay = 0.15 + math.abs(tc - 0.5) * 0.7, -- rips open from the middle outward
						void = keep(fxPart({ Material = Enum.Material.SmoothPlastic, Color = cfg.tear, Transparency = 1, Size = Vector3.new(0.1, len, 1), CFrame = cf })),
						eL = keep(fxPart({ Material = Enum.Material.Neon, Color = Color3.new(1, 1, 1), Transparency = 1, Size = Vector3.new(2.2, len, 1.2), CFrame = cf })),
						eR = keep(fxPart({ Material = Enum.Material.Neon, Color = Color3.new(1, 1, 1), Transparency = 1, Size = Vector3.new(2.2, len, 1.2), CFrame = cf })),
						glow = keep(fxPart({ Material = Enum.Material.Neon, Color = col, Transparency = 1, Size = Vector3.new(0.1, len, 0.6), CFrame = cf * CFrame.new(0, 0, 1.5) })),
					}
					function s.close(info)
						for _, e in ipairs({ s.void, s.eL, s.eR }) do if e.Parent then TweenService:Create(e, info, { CFrame = s.cf, Size = Vector3.new(0.05, s.len, e.Size.Z), Transparency = 1 }):Play() end end
						if s.glow.Parent then TweenService:Create(s.glow, info, { Size = Vector3.new(0.05, s.len, 0.6), Transparency = 1 }):Play() end
					end
					tearSegs[i] = s
				end
			end
			local OPEN = TweenInfo.new(0.6, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
			sfxFx('holeOpen', 0.8, 0.5, { reverb = 7 })
			for _, s in ipairs(tearSegs) do
				task.delay(s.delay, function()
					if not s.void.Parent then return end
					-- see-through: the void is dark glass, not a wall
					s.void.Transparency = tonumber(G.MFWorldSeverRiftAlpha) or 0.45
					s.eL.Transparency = 0.15; s.eR.Transparency = 0.15; s.glow.Transparency = 0.86
					TweenService:Create(s.void, OPEN, { Size = Vector3.new(s.w, s.len, 1) }):Play()
					TweenService:Create(s.eL, OPEN, { CFrame = s.cf * CFrame.new(-s.w / 2 - 0.8, 0, 0), Color = hot }):Play()
					TweenService:Create(s.eR, OPEN, { CFrame = s.cf * CFrame.new(s.w / 2 + 0.8, 0, 0), Color = hot }):Play()
					TweenService:Create(s.glow, OPEN, { Size = Vector3.new(s.w + 60, s.len, 0.6) }):Play()
					task.delay(0.6, function() if s.eL.Parent then TweenService:Create(s.eL, TweenInfo.new(0.8), { Color = col, Transparency = 0.3 }):Play(); TweenService:Create(s.eR, TweenInfo.new(0.8), { Color = col, Transparency = 0.3 }):Play() end end)
					-- cracks splinter off the lips into the sky around it
					if SR:NextNumber() < 0.6 then
						local side = (SR:NextNumber() < 0.5) and -1 or 1
						local p0 = s.cf * Vector3.new(side * s.w / 2, 0, 0)
						cutLine(p0, p0 + riftSide * side * SR:NextNumber(30, 90) + riftUp * SR:NextNumber(-40, 40), hot, 1.4, 1.6)
					end
				end)
			end
			local light = Instance.new('PointLight'); light.Color = col; light.Range = 60; light.Brightness = 4; light.Shadows = false; light.Parent = void
			-- the ground splits, from your feet out to the horizon: a chasm opens and the land on either side
			-- heaves up and slides away, its broken edges glowing
			local slabs, gaps = {}, {}
			local HALF, TH = 14, 5
			for k = 0, math.floor(LEN / SEG) - 1 do
				local along = 6 + k * SEG + SEG / 2
				local gp, _, _, onTerrain = groundInfo(o + look * along + right * (W + 3))
				-- the chasm: black depth with a glowing seam far below and embers rising out of it
				local gcf = CFrame.lookAt(gp + Vector3.new(0, 0.18, 0), gp + Vector3.new(0, 0.18, 0) + look)
				local carvedHere = carved and onTerrain
				-- on terrain the real trench shows; on parts a black floor stands in for the depth
				local gap = keep(fxPart({ Material = Enum.Material.SmoothPlastic, Color = C(4, 2, 4), Transparency = carvedHere and 1 or 0, Size = Vector3.new(0.1, 0.3, SEG + 0.5), CFrame = gcf }))
				local lava = keep(fxPart({ Material = Enum.Material.Neon, Color = hot, Size = Vector3.new(0.1, 0.32, SEG + 0.5), CFrame = carvedHere and (gcf - Vector3.new(0, (G.MFWorldSeverDepth or 200) - 6, 0)) or gcf }))
				local em = Instance.new('ParticleEmitter'); em.Texture = TEX_SPARK; em.Color = ColorSequence.new(hot, col); em.LightEmission = 1; em.LightInfluence = 0
				em.Size = NS(0.5, 0); em.Lifetime = NumberRange.new(0.8, 1.6); em.Speed = NumberRange.new(6, 16); em.EmissionDirection = Enum.NormalId.Top
				em.SpreadAngle = Vector2.new(15, 15); em.Rate = 0; em.Parent = gap
				if carvedHere and k % 2 == 0 then local L = Instance.new('PointLight'); L.Color = hot; L.Range = 60; L.Brightness = 4; L.Shadows = false; L.Parent = lava end
				gaps[#gaps + 1] = { gap = gap, lava = lava, em = em, delay = (along / LEN) * 2.2, carved = carvedHere }
				for s = -1, 1, 2 do
					local p, gcol, mat = groundInfo(o + look * along + right * s * (HALF + 0.5))
					local cf0 = CFrame.lookAt(p + Vector3.new(0, 0.3 - TH / 2, 0), p + Vector3.new(0, 0.3 - TH / 2, 0) + look)
					local slab = keep(fxPart({ Material = mat, Color = gcol, Size = Vector3.new(HALF * 2, TH, SEG + 0.4), CFrame = cf0 }))
					slab.Transparency = 1
					local lip = keep(fxPart({ Material = Enum.Material.Neon, Color = hot, Transparency = 1, Size = Vector3.new(0.7, TH + 0.1, SEG + 0.4), CFrame = cf0 * CFrame.new(-s * (HALF + 0.3), 0, 0) }))
					local piv = cf0 * CFrame.new(s * HALF, -TH / 2, 0)
					local ang = math.rad(SR:NextNumber(14, 30))
					local tCF = (piv * CFrame.Angles(0, 0, -s * ang) * piv:ToObjectSpace(cf0)) + right * s * W + Vector3.new(0, SR:NextNumber(2, 6), 0)
					slabs[#slabs + 1] = { slab = slab, lip = lip, cf0 = cf0, tCF = tCF, s = s, delay = (along / LEN) * 2.2, carved = carvedHere }
				end
			end
			for _, g in ipairs(gaps) do
				task.delay(g.delay, function()
					if not g.gap.Parent then return end
					TweenService:Create(g.gap, TweenInfo.new(0.6, Enum.EasingStyle.Quint), { Size = Vector3.new(W * 2 + 1, 0.3, SEG + 0.5) }):Play()
					TweenService:Create(g.lava, TweenInfo.new(0.6, Enum.EasingStyle.Quint), { Size = Vector3.new(g.carved and W * 1.4 or 1.6, 0.32, SEG + 0.5), Color = col }):Play()
					g.em.Rate = 22
				end)
			end
			for _, sl in ipairs(slabs) do
				task.delay(sl.delay, function()
					if not sl.slab.Parent then return end
					sl.slab.Transparency = 0; sl.lip.Transparency = 0.1
					local HEAVE = TweenInfo.new(0.7, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
					TweenService:Create(sl.slab, HEAVE, { CFrame = sl.tCF }):Play()
					TweenService:Create(sl.lip, HEAVE, { CFrame = sl.tCF * CFrame.new(-sl.s * (HALF + 0.3), 0, 0), Color = col }):Play()
					if SR:NextNumber() < 0.5 then sparkle(sl.cf0.Position + Vector3.new(0, 2, 0), ColorSequence.new(C(150, 140, 130), C(90, 80, 70)), 8, NumberRange.new(6, 14), 0.5) end
				end)
			end
			local stars = Instance.new('ParticleEmitter'); stars.Texture = TEX_SPARK; stars.Color = ColorSequence.new(Color3.new(1, 1, 1), hot)
			stars.LightEmission = 1; stars.LightInfluence = 0; stars.Size = NS(1.6, 0); stars.Lifetime = NumberRange.new(1.2, 2.2); stars.Speed = NumberRange.new(0, 0.5)
			stars.Rate = 160; stars.Parent = void
			-- a giant wave of the cut races down the line to the horizon, tearing the ground up as it goes
			task.spawn(function()
				local wave = crescentMesh('wide')
				local wb = wave.Size
				wave.Color = hot; wave.Transparency = 0.05; wave.Size = Vector3.new(wb.X * 70, wb.Y * 4, wb.Z * 70); wave.Parent = FX
				local t0 = os.clock()
				local lastD = 0
				while os.clock() - t0 < 2.2 do
					local e = (os.clock() - t0) / 2.2
					local d = 10 + (LEN - 20) * e
					wave.CFrame = CFrame.lookAt(o + look * d + Vector3.new(0, 30, 0), o + look * (d + 1) + Vector3.new(0, 30, 0)) * CFrame.Angles(0, 0, math.pi / 2)
					wave.Transparency = 0.05 + 0.5 * e
					if d - lastD > 200 then lastD = d; pcall(IMPACTS.shockwave, ground(o + look * d), col, 6); sfx('boom', 0.6, SR:NextNumber(0.45, 0.7), 0.05) end
					if carved then for _, ch in ipairs(carved.chunks) do if not ch.done and ch.d <= d then pcall(smashChunk, carved, ch, o, right, W, col, hot) end end end
					RunService.Heartbeat:Wait()
				end
				if carved then for _, ch in ipairs(carved.chunks) do if not ch.done then pcall(smashChunk, carved, ch, o, right, W, col, hot) end end end
				wave:Destroy()
			end)
			-- then a second cut, across the sky: the heavens are crossed out
			task.delay(0.55, function()
				sfxFx('swoosh', 1, 0.35, { reverb = 5 }); sfxFx('crackSkill', 1, 0.5, { reverb = 4 })
				-- a jagged crack slashed across the sky (not a straight bar): zigzag pieces that flash white, then
				-- split open dark with glowing lips, and close again
				local cy = o + look * 900 + Vector3.new(0, 340, 0)
				local NC, CL = 12, 1600
				local cpts = {}
				for i = 0, NC do
					local yo = (i == 0 or i == NC) and 0 or SR:NextNumber(-34, 34)
					cpts[i] = cy + right * (-CL / 2 + CL * i / NC) + Vector3.new(0, yo, 0) + look * SR:NextNumber(-10, 10)
				end
				local pieces = {}
				for i = 1, NC do
					local a, b = cpts[i - 1], cpts[i]
					local d = b - a
					local thick = SR:NextNumber(14, 34) * (1 - math.abs(i - NC / 2 - 0.5) / NC) + 4 -- fat in the middle, thin at the ends
					local cf = CFrame.lookAt((a + b) / 2, b)
					local core = keep(fxPart({ Material = Enum.Material.Neon, Color = Color3.new(1, 1, 1), Size = Vector3.new(2, 2, 1), CFrame = cf }))
					pieces[i] = { core = core, cf = cf, len = d.Magnitude + 4, thick = thick }
					TweenService:Create(core, TweenInfo.new(0.12, Enum.EasingStyle.Quart), { Size = Vector3.new(2, 3, d.Magnitude + 4) }):Play()
				end
				task.wait(0.4)
				flashScreen(0.6, 0.3)
				sfxFx('riftBlast', 1, 0.6, { reverb = 6 })
				for _, pc in ipairs(pieces) do
					TweenService:Create(pc.core, TweenInfo.new(0.5, Enum.EasingStyle.Quint), { Size = Vector3.new(2, pc.thick, pc.len), Color = cfg.tear, Transparency = tonumber(G.MFWorldSeverRiftAlpha) or 0.45 }):Play()
					pc.lipA = keep(fxPart({ Material = Enum.Material.Neon, Color = hot, Size = Vector3.new(2.4, 1.2, pc.len), CFrame = pc.cf }))
					pc.lipB = keep(fxPart({ Material = Enum.Material.Neon, Color = hot, Size = Vector3.new(2.4, 1.2, pc.len), CFrame = pc.cf }))
					pc.haze = keep(fxPart({ Material = Enum.Material.Neon, Color = col, Transparency = 1, Size = Vector3.new(1, pc.thick, pc.len), CFrame = pc.cf }))
					TweenService:Create(pc.lipA, TweenInfo.new(0.5, Enum.EasingStyle.Quint), { CFrame = pc.cf * CFrame.new(0, pc.thick / 2, 0) }):Play()
					TweenService:Create(pc.lipB, TweenInfo.new(0.5, Enum.EasingStyle.Quint), { CFrame = pc.cf * CFrame.new(0, -pc.thick / 2, 0) }):Play()
					TweenService:Create(pc.haze, TweenInfo.new(0.5), { Size = Vector3.new(1, pc.thick + 30, pc.len), Transparency = 0.84 }):Play()
				end
				task.delay(2.2, function()
					local CLOSE = TweenInfo.new(0.8, Enum.EasingStyle.Quint, Enum.EasingDirection.In)
					for _, pc in ipairs(pieces) do
						if pc.core.Parent then TweenService:Create(pc.core, CLOSE, { Size = Vector3.new(0.1, 0.1, pc.len) }):Play() end
						for _, p in ipairs({ pc.lipA, pc.lipB }) do if p and p.Parent then TweenService:Create(p, CLOSE, { CFrame = pc.cf, Transparency = 1 }):Play() end end
						if pc.haze and pc.haze.Parent then fadeOut(pc.haze, 0.8) end
					end
				end)
			end)
			-- lightning arcing across the chasm
			task.spawn(function()
				for k = 1, 26 do
					local d = SR:NextNumber(5, 420)
					local a = ground(o + look * d - right * (W + 1)) + Vector3.new(0, SR:NextNumber(0, 4), 0)
					local b2 = ground(o + look * (d + SR:NextNumber(-6, 6)) + right * (W + 1)) + Vector3.new(0, SR:NextNumber(0, 4), 0)
					local m1 = a:Lerp(b2, 0.33) + Vector3.new(SR:NextNumber(-2, 2), SR:NextNumber(-3, 3), 0)
					local m2 = a:Lerp(b2, 0.66) + Vector3.new(SR:NextNumber(-2, 2), SR:NextNumber(-3, 3), 0)
					cutLine(a, m1, hot, 0.35, 0.2); cutLine(m1, m2, hot, 0.35, 0.2); cutLine(m2, b2, hot, 0.35, 0.2)
					if k % 3 == 0 then sfx('lightning', 0.45, SR:NextNumber(0.7, 1.1), 0.1) end
					task.wait(0.09)
				end
			end)
			-- shards of sky fall out of the tear and shatter on the ground
			task.spawn(function()
				for k = 1, 16 do
					local d = SR:NextNumber(30, 1200)
					local from = o + look * d + right * SR:NextNumber(-W, W) + Vector3.new(0, SR:NextNumber(200, 420), 0)
					local land = ground(o + look * d + right * SR:NextNumber(-40, 40))
					local sh = fxPart({ Material = Enum.Material.Glass, Color = hot, Transparency = 0.15, Size = Vector3.new(SR:NextNumber(4, 9), SR:NextNumber(10, 22), 0.6), CFrame = CFrame.new(from) * CFrame.Angles(SR:NextNumber(0, 6), SR:NextNumber(0, 6), 0) })
					local tw = TweenService:Create(sh, TweenInfo.new(SR:NextNumber(0.9, 1.4), Enum.EasingStyle.Quad, Enum.EasingDirection.In), { CFrame = CFrame.new(land) * CFrame.Angles(SR:NextNumber(0, 6), SR:NextNumber(0, 6), 0) })
					tw.Completed:Connect(function()
						if sh.Parent then pcall(IMPACTS.shatter, land, hot, 2.4); sfx('shatter', 0.5, SR:NextNumber(0.6, 0.9), 0.05); sh:Destroy() end
					end)
					tw:Play()
					task.wait(0.15)
				end
			end)
			-- the sky cracks around the tear
			task.spawn(function()
				for k = 1, 30 do
					local a = o + look * SR:NextNumber(40, LEN - 40) + Vector3.new(0, SR:NextNumber(60, SKY - 40), 0)
					local b2 = a + right * SR:NextNumber(-60, 60) + Vector3.new(0, SR:NextNumber(-40, 40), 0) + look * SR:NextNumber(-30, 30)
					cutLine(a, b2, (k % 2 == 0) and hot or col, SR:NextNumber(1.2, 2.6), 2.4)
					task.wait(0.04)
				end
			end)
			-- rubble thrown up along the whole length
			for i = 0, 24 do
				local p = o + look * (8 + i * (LEN - 20) / 24)
				if i % 2 == 0 then pcall(IMPACTS.pillar, ground(p), col, 3) end
				sparkle(p + Vector3.new(0, 2, 0), ColorSequence.new(hot, col), 10, NumberRange.new(13, 26), 0.2)
				if i % 3 == 0 then
					for _ = 1, 3 do
						local p0 = p + right * SR:NextNumber(-8, 8)
						local r = fxPart({ Material = Enum.Material.Slate, Color = C(60, 55, 50), Size = Vector3.one * SR:NextNumber(1.5, 4), CFrame = CFrame.new(p0) })
						local v = Vector3.new(SR:NextNumber(-12, 12), SR:NextNumber(30, 55), SR:NextNumber(-12, 12))
						local t0 = os.clock()
						task.spawn(function()
							while r.Parent and os.clock() - t0 < 2.4 do
								local t = os.clock() - t0
								r.CFrame = CFrame.new(p0 + v * t + Vector3.new(0, -28, 0) * t * t * 0.5) * CFrame.Angles(t * 3, t * 2, t)
								RunService.Heartbeat:Wait()
							end
							if r.Parent then r:Destroy() end
						end)
					end
				end
				if i % 5 == 0 then sfx('boom', 0.5, SR:NextNumber(0.6, 0.9), 0.1); task.wait() end
			end
			-- a dome of force bursts out from you over the whole map
			do
				local dome = keep(fxPart({ Shape = Enum.PartType.Ball, Material = Enum.Material.ForceField, Color = hot, Size = Vector3.one * 10, CFrame = CFrame.new(o) }))
				local shell = keep(fxPart({ Shape = Enum.PartType.Ball, Material = Enum.Material.Neon, Color = col, Transparency = 0.82, Size = Vector3.one * 8, CFrame = CFrame.new(o) }))
				TweenService:Create(dome, TweenInfo.new(1.6, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Size = Vector3.one * 1600 }):Play()
				TweenService:Create(shell, TweenInfo.new(1.3, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Size = Vector3.one * 1200, Transparency = 1 }):Play()
				task.delay(1.2, function() if dome.Parent then TweenService:Create(dome, TweenInfo.new(0.8), { Transparency = 1 }):Play() end end)
			end
			-- giant rings stand in the sky along the cut, spinning, the slash running through their hearts
			task.spawn(function()
				local rings = {}
				for i = 1, 6 do
					local d = i * LEN / 7
					local pos = o + look * d + Vector3.new(0, SKY * 0.42, 0)
					for j = 1, 2 do
						local r = ringPart(); r.Color = (j == 1) and hot or col; r.Transparency = 0.1; r.Parent = FX
						keep(r)
						rings[#rings + 1] = { p = r, bs = r.Size, pos = pos, R = (j == 1) and 230 or 180, w = (j == 1 and 1 or -1.6) * (1 + i * 0.15), t0 = os.clock() + i * 0.08 }
					end
				end
				local t0 = os.clock()
				while os.clock() - t0 < 3.6 do
					for _, r in ipairs(rings) do
						local el = os.clock() - r.t0
						if el > 0 then
							local grow = 1 - (1 - math.min(1, el / 0.5)) ^ 3
							local fade = math.clamp((os.clock() - t0 - 2.9) / 0.7, 0, 1)
							local rr = r.R * grow * (1 - fade * 0.7)
							r.p.Size = Vector3.new(r.bs.X * rr, r.bs.Y * 6, r.bs.Z * rr)
							r.p.CFrame = CFrame.lookAt(r.pos, r.pos + look) * CFrame.Angles(math.pi / 2, el * r.w, 0)
							r.p.Transparency = 0.1 + 0.9 * fade
						else r.p.Transparency = 1 end
					end
					RunService.Heartbeat:Wait()
				end
				for _, r in ipairs(rings) do pcall(function() r.p:Destroy() end) end
			end)
			-- lightning out of the tear, striking down into the canyon all along its length
			task.spawn(function()
				for k = 1, 44 do
					local d = SR:NextNumber(60, LEN - 60)
					local a = riftAt + riftUp * (RH * SR:NextNumber(-0.4, 0.4)) -- out of the rift
					local b2 = ground(o + look * (d + SR:NextNumber(-40, 40)))
					local prev = a
					for s = 1, 6 do
						local q = a:Lerp(b2, s / 6) + (s < 6 and (right * SR:NextNumber(-18, 18) + look * SR:NextNumber(-18, 18)) or Vector3.zero)
						cutLine(prev, q, (k % 3 == 0) and Color3.new(1, 1, 1) or hot, SR:NextNumber(1.6, 3.2), 0.22)
						prev = q
					end
					if k % 2 == 0 then pcall(IMPACTS.shockwave, b2, col, 4) end
					if k % 6 == 0 then sfx('lightning', 0.5, SR:NextNumber(0.5, 0.8), 0.1) end
					task.wait(0.055)
				end
			end)
			-- the ground along the edges breaks loose into floating islands that hang in the air
			local islands = {}
			for i = 1, 26 do
				local d = SR:NextNumber(150, LEN - 100)
				local s = (i % 2 == 0) and 1 or -1
				local gp, gcol, mat = groundInfo(o + look * d + right * s * (W + SR:NextNumber(10, 45)))
				local sz = Vector3.new(SR:NextNumber(14, 38), SR:NextNumber(8, 18), SR:NextNumber(14, 38))
				local cf0 = CFrame.new(gp) * CFrame.Angles(0, SR:NextNumber(0, 6), 0)
				local isl = keep(fxPart({ Material = mat or Enum.Material.Slate, Color = gcol or C(90, 80, 70), Size = sz, CFrame = cf0 }))
				local under = keep(fxPart({ Material = Enum.Material.Neon, Color = hot, Transparency = 0.55, Size = Vector3.new(sz.X * 0.8, 1, sz.Z * 0.8), CFrame = cf0 * CFrame.new(0, -sz.Y / 2 - 0.6, 0) }))
				local up = cf0 * CFrame.new(0, SR:NextNumber(70, 240), 0) * CFrame.Angles(SR:NextNumber(-0.5, 0.5), SR:NextNumber(-1, 1), SR:NextNumber(-0.5, 0.5))
				local delay = (d / LEN) * 2.2
				islands[#islands + 1] = { p = isl, u = under, cf0 = cf0, up = up, h = sz.Y }
				task.delay(delay, function()
					if not isl.Parent then return end
					local RISE = TweenInfo.new(SR:NextNumber(1.6, 2.4), Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
					TweenService:Create(isl, RISE, { CFrame = up }):Play()
					TweenService:Create(under, RISE, { CFrame = up * CFrame.new(0, -sz.Y / 2 - 0.6, 0) }):Play()
					sparkle(gp + Vector3.new(0, 2, 0), ColorSequence.new(C(150, 140, 130), C(90, 80, 70)), 12, NumberRange.new(10, 22), 0.8)
					pcall(IMPACTS.shatter, gp, hot, 3)
				end)
			end
			-- the canyon erupts: colossal pillars of light burst out of it one after another, racing to the horizon
			task.spawn(function()
				for i = 0, 30 do
					local d = 120 + i * 170
					if d > LEN - 40 then break end
					local g = o + look * d
					g = Vector3.new(g.X, ground(g).Y, g.Z)
					local H = 900
					local outer = keep(fxPart({ Shape = Enum.PartType.Cylinder, Material = Enum.Material.Neon, Color = hot, Transparency = 0.15, Size = Vector3.new(10, 8, 8), CFrame = CFrame.new(g) * CFrame.Angles(0, 0, math.pi / 2) }))
					local inner = keep(fxPart({ Shape = Enum.PartType.Cylinder, Material = Enum.Material.Neon, Color = Color3.new(1, 1, 1), Size = Vector3.new(10, 3, 3), CFrame = CFrame.new(g) * CFrame.Angles(0, 0, math.pi / 2) }))
					local UP = TweenInfo.new(0.25, Enum.EasingStyle.Quart, Enum.EasingDirection.Out)
					local top = CFrame.new(g + Vector3.new(0, H / 2, 0)) * CFrame.Angles(0, 0, math.pi / 2)
					TweenService:Create(outer, UP, { Size = Vector3.new(H, W * 2.2, W * 2.2), CFrame = top }):Play()
					TweenService:Create(inner, UP, { Size = Vector3.new(H, W * 0.8, W * 0.8), CFrame = top }):Play()
					task.delay(0.4, function()
						if outer.Parent then TweenService:Create(outer, TweenInfo.new(0.8, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Size = Vector3.new(H, 0.3, 0.3), Transparency = 1, Color = col }):Play() end
						if inner.Parent then TweenService:Create(inner, TweenInfo.new(0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Size = Vector3.new(H, 0.1, 0.1), Transparency = 1 }):Play() end
					end)
					flatRing(g + Vector3.new(0, 1, 0), col, 2, 50, 0.8)
					if i % 2 == 0 then pcall(IMPACTS.nova, g, col, 5) end
					if i % 3 == 0 then sfxFx('bigBoom', 0.5 * (1 - i / 30), 0.55 - i * 0.008, { reverb = 5 }) end
					task.wait(0.07)
				end
			end)
			-- walls of dust and light boil up along both edges of the canyon
			for s = -1, 1, 2 do
				local edgeAt = Vector3.new(mid.X, o.Y, mid.Z) + right * s * (W + 8)
				local wall = keep(fxPart({ Transparency = 1, Size = Vector3.new(4, 2, LEN), CFrame = CFrame.lookAt(edgeAt, edgeAt + look) }))
				local em = Instance.new('ParticleEmitter'); em.Texture = TEX_SMOKE
				em.Color = ColorSequence.new(C(150, 135, 120):Lerp(hot, 0.25), C(80, 70, 65))
				em.LightEmission = 0.15; em.LightInfluence = 0.6
				em.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 14), NumberSequenceKeypoint.new(1, 46) })
				em.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(0.6, 0.6), NumberSequenceKeypoint.new(1, 1) })
				em.Lifetime = NumberRange.new(2, 3.2); em.Speed = NumberRange.new(30, 70); em.Drag = 1.2
				em.EmissionDirection = Enum.NormalId.Top; em.SpreadAngle = Vector2.new(12, 12); em.RotSpeed = NumberRange.new(-30, 30); em.Rotation = NumberRange.new(0, 360)
				em.Rate = 260; em.Parent = wall
				task.delay(1.6, function() if em.Parent then em.Rate = 0 end end)
			end
			-- two echo cuts slam down on either side: a triple sever
			task.delay(0.8, function()
				flashScreen(0.5, 0.3)
				blurPulse(14, 0.5)
				sfxFx('crackSkill', 0.8, 0.6, { reverb = 4 })
				for s = -1, 1, 2 do
					local off = right * s * 95
					local m2 = mid + off
					local ecf = CFrame.lookAt(m2 + Vector3.new(0, SKY * 0.35, 0), m2 + Vector3.new(0, SKY * 0.35, 0) + look)
					local ep = keep(fxPart({ Material = Enum.Material.Neon, Color = Color3.new(1, 1, 1), Size = Vector3.new(0.6, 1, 1), CFrame = CFrame.lookAt(o + off + look * 2, o + off + look * 3) }))
					TweenService:Create(ep, TweenInfo.new(0.16, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), { Size = Vector3.new(0.6, SKY * 0.7, LEN * 0.85), CFrame = ecf }):Play()
					task.delay(0.2, function() if ep.Parent then TweenService:Create(ep, TweenInfo.new(0.7), { Size = Vector3.new(0.05, SKY * 0.7, LEN * 0.85), Transparency = 1, Color = col }):Play() end end)
					local gl = keep(fxPart({ Material = Enum.Material.Neon, Color = hot, Size = Vector3.new(1.2, 0.4, LEN * 0.85), CFrame = CFrame.lookAt(Vector3.new(m2.X, o.Y - 2.6, m2.Z), Vector3.new(m2.X, o.Y - 2.6, m2.Z) + look) }))
					task.delay(1.2, function() if gl.Parent then fadeOut(gl, 1, { Size = Vector3.new(0.1, 0.1, LEN * 0.85) }) end end)
					for k = 1, 4 do pcall(IMPACTS.shockwave, ground(o + off + look * (k * LEN / 5)), col, 6) end
				end
			end)
			pcall(IMPACTS.nova, o + look * 6, col, 6)
			flatRing(o + Vector3.new(0, 0.3, 0), col, 3, 160, 1.4)
			shake(3, 40)
			task.wait(3.1)
			-- V. the world mends: the tear seals and the land settles back
			for _, isl in ipairs(islands) do
				task.delay(SR:NextNumber(0, 0.5), function()
					if not isl.p.Parent then return end
					local FALL = TweenInfo.new(0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
					TweenService:Create(isl.p, FALL, { CFrame = isl.cf0 }):Play()
					TweenService:Create(isl.u, FALL, { CFrame = isl.cf0 * CFrame.new(0, -isl.h / 2 - 0.6, 0), Transparency = 1 }):Play()
					task.delay(0.55, function()
						pcall(IMPACTS.shockwave, isl.cf0.Position, col, 5)
						sparkle(isl.cf0.Position + Vector3.new(0, 2, 0), ColorSequence.new(C(150, 140, 130), C(90, 80, 70)), 10, NumberRange.new(10, 20), 0.8)
						if isl.p.Parent then fadeOut(isl.p, 0.6) end
					end)
				end)
			end
			task.delay(0.6, function() sfxFx('bigBoom', 0.6, 0.6, { reverb = 4 }); shake(1.4, 16) end)
			
			sfxFx('holeEnergy', 0.9, 1.4, { slide = 0.3, slideT = 0.9, reverb = 4 }); sfxFx('portal', 0.8, 0.5, { reverb = 5 })
			local SEAL = TweenInfo.new(0.9, Enum.EasingStyle.Quint, Enum.EasingDirection.In)
			for _, s in ipairs(tearSegs) do s.close(SEAL) end
			local scar = {}
			for _, g in ipairs(gaps) do
				if g.carved then
					-- left behind: the glow at the bottom of the canyon, a few embers still rising
					g.em.Rate = 4
					scar[#scar + 1] = g.gap; scar[#scar + 1] = g.lava
				else
					g.em.Rate = 0
					TweenService:Create(g.gap, SEAL, { Size = Vector3.new(0.1, 0.3, SEG + 0.5) }):Play()
					TweenService:Create(g.lava, SEAL, { Size = Vector3.new(0.1, 0.32, SEG + 0.5) }):Play()
				end
			end
			for _, sl in ipairs(slabs) do
				if sl.carved then
					fadeOut(sl.slab, 1.2); fadeOut(sl.lip, 1.2)
				else
					TweenService:Create(sl.slab, SEAL, { CFrame = sl.cf0 }):Play()
					TweenService:Create(sl.lip, SEAL, { CFrame = sl.cf0 * CFrame.new(-sl.s * (HALF + 0.3), 0, 0), Transparency = 1 }):Play()
				end
			end
			task.wait(0.9)
			if carved then
				-- the canyon in the terrain stays open for a minute, then the ground grows back
				local keepSet = {}
				for _, q in ipairs(scar) do keepSet[q] = true end
				for i = #spawned, 1, -1 do if keepSet[spawned[i]] then table.remove(spawned, i) end end
				carved.scar = scar
				local c = carved
				task.delay(tonumber(G.MFWorldSeverScarTime) or 60, function()
					if G.MFWorldSeverCarved ~= c then return end
					G.MFWorldSeverCarved = nil
					for _, q in ipairs(c.scar) do pcall(function() fadeOut(q, 1) end) end
					task.wait(1)
					c.scar = {}
					restoreCut(c)
				end)
			end
			flashScreen(0.7)
			sfx('bigBoom', 0.9, 1.1)
			task.spawn(function()
				local sw = fxPart({ Material = Enum.Material.Neon, Color = Color3.new(1, 1, 1), Transparency = 0.1, Size = Vector3.new(W * 3, 70, 24), CFrame = CFrame.lookAt(o + Vector3.new(0, 30, 0), o + Vector3.new(0, 30, 0) + look) })
				local t0 = os.clock()
				while os.clock() - t0 < 0.9 do
					local e = (os.clock() - t0) / 0.9
					local q = o + look * (10 + (LEN - 20) * e) + Vector3.new(0, 30, 0)
					sw.CFrame = CFrame.lookAt(q, q + look); sw.Transparency = 0.1 + 0.85 * e; sw.Color = Color3.new(1, 1, 1):Lerp(hot, e)
					RunService.Heartbeat:Wait()
				end
				sw:Destroy()
			end)
			local seam = fxPart({ Material = Enum.Material.Neon, Color = hot, Size = Vector3.new(0.6, 0.3, LEN), CFrame = CFrame.lookAt(mid + Vector3.new(0, 0.3, 0), mid + Vector3.new(0, 0.3, 0) + look) })
			TweenService:Create(seam, TweenInfo.new(1.4), { Size = Vector3.new(0.05, 0.05, LEN), Transparency = 1, Color = col }):Play()
			Debris:AddItem(seam, 1.45)
			for _, sl in ipairs(slabs) do if not sl.carved then fadeOut(sl.slab, 0.4) end end
			shake(1.2, 14)
			task.wait(2.1)
		end)
		if not ok then warn('[MeshForge] world sever: ' .. tostring(err)) end
		if not ok and G.MFWorldSeverCarved then
			local c = G.MFWorldSeverCarved; G.MFWorldSeverCarved = nil
			restoreCut(c)
		end
		task.delay(0.6, function() for _, p in ipairs(spawned) do pcall(function() p:Destroy() end) end end)
		pcall(K.setLite, false)
		pcall(function() TweenService:Create(game:GetService('Lighting'), TweenInfo.new(1), { ExposureCompensation = G.MFWorldSeverExpo or 0 }):Play() end)
		task.delay(1.1, function() if not anyUlt() then G.MFWorldSeverExpo = nil end end)
		pcall(function() TweenService:Create(cc, TweenInfo.new(1), { Brightness = 0, Contrast = 0, Saturation = 0, TintColor = Color3.new(1, 1, 1) }):Play() end)
		Debris:AddItem(cc, 1.2)
		if cam then pcall(cam.release, 0.5) end
		if cfg.meter then G[cfg.meter] = 0 end
		G[cfg.flag] = false
	end)
	return true
end

S.worldSeverCfg = CFG
function S.worldSever(key)
	local cfg = CFG[key]
	if not cfg then
		for _, c in pairs(CFG) do if c.design == G.MeshForgeDesign then cfg = c end end
	end
	if not cfg then return false end
	if G.MeshForgeDesign ~= cfg.design then pcall(M.equip, cfg.design) end
	local t = os.clock()
	while G.MeshForgeDesign ~= cfg.design and os.clock() - t < 6 do task.wait(0.1) end
	return sever(cfg)
end
-- add it to every weapon's own random pool (their ultimate() looks it up by index, so it just works)
for key, cfg in pairs(CFG) do
	local list = cfg.list and S[cfg.list]
	if type(list) == 'table' then
		local have = false
		for _, u in ipairs(list) do if u.name == 'World Sever' then have = true; u.fn = function() return sever(cfg) end end end
		if not have then list[#list + 1] = { name = 'World Sever', fn = function() return sever(cfg) end } end
	end
end
print('[MeshForge] World Sever ready for every weapon')
return true
