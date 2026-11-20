-- Celestial Orrery extras (load after MeshForge_Customs.lua and MeshForge_Swings.lua):
--   * a planet aura: seven planets on tilted orbits around you, faint orbit lines and drifting stardust,
--     shown only while 'Celestial Orrery' is equipped
--   * cosmic slashes: the swing slash becomes a double star crescent with planets whipping along it and a
--     burst of stars; thrusts fire a comet
local G = getgenv()
local M = G.MeshForge
local S = G.MFSwing
local RunService = game:GetService('RunService')
local TweenService = game:GetService('TweenService')
local AS = game:GetService('AssetService')
local Debris = game:GetService('Debris')
local lp = game:GetService('Players').LocalPlayer
local DESIGN = 'Celestial Orrery'
local function C(r, g, b) return Color3.fromRGB(r, g, b) end
local sphere, torus = M.shapes.sphere, M.shapes.torus
local TEX_SPARK = 'rbxasset://textures/particles/sparkles_main.dds'

local function meshOf(b, material)
	local chunk = b:build()[1]
	local mp = AS:CreateMeshPartAsync(Content.fromObject(chunk[1]))
	mp.Material = material or b.material; mp.Color = Color3.new(1, 1, 1)
	mp.Anchored = true; mp.CanCollide = false; mp.CanQuery = false; mp.CanTouch = false; mp.CastShadow = false; mp.Massless = true
	mp.Transparency = b.transparency or 0
	return mp
end

-- ---------- aura ----------
local PLANETS = {
	{ R = 2.7, r = 0.22, col = { { 0, C(210, 130, 95) }, { 1, C(130, 65, 45) } }, speed = 1.05, tilt = { 14, 0, 6 } },
	{ R = 3.3, r = 0.3, col = { { 0, C(255, 215, 150) }, { 1, C(215, 140, 70) } }, speed = 0.82, tilt = { -10, 0, 18 } },
	{ R = 3.9, r = 0.34, col = { { 0, C(80, 170, 255) }, { 0.45, C(60, 200, 120) }, { 0.6, C(70, 150, 255) }, { 1, C(40, 90, 230) } }, speed = 0.66, tilt = { 20, 0, -12 }, moon = true },
	{ R = 4.5, r = 0.26, col = { { 0, C(255, 110, 80) }, { 1, C(160, 45, 35) } }, speed = 0.52, tilt = { -18, 0, -6 } },
	{ R = 5.2, r = 0.55, col = { { 0, C(240, 210, 165) }, { 0.25, C(195, 145, 100) }, { 0.5, C(240, 205, 155) }, { 0.75, C(190, 130, 85) }, { 1, C(230, 190, 140) } }, speed = 0.38, tilt = { 8, 0, 24 }, ringed = true },
	{ R = 5.9, r = 0.36, col = { { 0, C(170, 240, 255) }, { 1, C(90, 160, 255) } }, speed = 0.3, tilt = { -24, 0, 10 }, ringed = 'thin' },
	{ R = 6.5, r = 0.3, col = { { 0, C(200, 150, 255) }, { 1, C(110, 60, 220) } }, speed = 0.24, tilt = { 26, 0, -20 }, glow = true },
}
local function stopAura()
	if G.MFOrreryAura then
		for _, p in ipairs(G.MFOrreryAura.parts) do pcall(function() p:Destroy() end) end
		pcall(function() G.MFOrreryAura.folder:Destroy() end)
	end
	G.MFOrreryAura = nil
	local f = workspace.CurrentCamera:FindFirstChild('MFOrreryAura'); if f then f:Destroy() end
end
local function startAura()
	stopAura()
	local folder = Instance.new('Folder'); folder.Name = 'MFOrreryAura'; folder.Parent = workspace.CurrentCamera -- under the Camera so dodge scripts never read it as an attack
	local aura = { folder = folder, parts = {}, planets = {}, lines = {}, t0 = os.clock() }
	G.MFOrreryAura = aura
	for k, pl in ipairs(PLANETS) do
		local tilt = CFrame.Angles(math.rad(pl.tilt[1]), math.rad(pl.tilt[2]), math.rad(pl.tilt[3]))
		-- orbit line
		local lb = M.newBuilder(Enum.Material.Neon); lb.transparency = 0.82
		torus(lb, Vector3.zero, pl.R, 0.018, 96, 3, C(150, 160, 255))
		local line = meshOf(lb); line.Name = 'OrbitLine'; line.Parent = folder
		aura.lines[k] = { part = line, tilt = tilt }
		-- planet (and its ring / moon) built around the origin so it can spin in place
		local pb = M.newBuilder(pl.glow and Enum.Material.Neon or Enum.Material.SmoothPlastic)
		sphere(pb, Vector3.zero, pl.r, pl.col, 10, 14)
		local body = meshOf(pb); body.Name = 'Planet'; body.Parent = folder
		local light = Instance.new('PointLight'); light.Range = 5; light.Brightness = 0.6
		light.Color = M.lerpList(pl.col, 0.5); light.Parent = body
		local extra
		if pl.ringed then
			local rb = M.newBuilder(Enum.Material.Neon); rb.transparency = pl.ringed == 'thin' and 0.4 or 0.15
			torus(rb, Vector3.zero, pl.r * 1.8, pl.r * 0.06, 40, 4, C(245, 225, 185))
			if pl.ringed ~= 'thin' then torus(rb, Vector3.zero, pl.r * 1.5, pl.r * 0.05, 40, 4, C(205, 170, 130)) end
			extra = meshOf(rb); extra.Name = 'Rings'; extra.Parent = folder
		elseif pl.moon then
			local mb = M.newBuilder(Enum.Material.SmoothPlastic)
			sphere(mb, Vector3.zero, pl.r * 0.28, C(225, 225, 235), 6, 8)
			extra = meshOf(mb); extra.Name = 'Moon'; extra.Parent = folder
		end
		aura.planets[k] = { body = body, extra = extra, pl = pl, tilt = tilt, phase = k * 2.1 }
	end
	-- stardust drifting through the system
	local dust = Instance.new('Part'); dust.Name = 'Stardust'; dust.Anchored = true; dust.CanCollide = false; dust.CanQuery = false; dust.CanTouch = false
	dust.Transparency = 1; dust.Size = Vector3.new(12, 6, 12); dust.Parent = folder
	local e = Instance.new('ParticleEmitter')
	e.Texture = TEX_SPARK; e.Shape = Enum.ParticleEmitterShape.Box; e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	e.Color = ColorSequence.new(C(255, 255, 255), C(170, 150, 255)); e.LightEmission = 1; e.LightInfluence = 0
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.5, 0.14), NumberSequenceKeypoint.new(1, 0) })
	e.Transparency = NumberSequence.new(0.1); e.Lifetime = NumberRange.new(1.5, 3); e.Rate = 18
	e.Speed = NumberRange.new(0, 0.3); e.Rotation = NumberRange.new(0, 360); e.RotSpeed = NumberRange.new(-60, 60)
	e.Parent = dust
	aura.dust = dust
	for _, p in ipairs(folder:GetChildren()) do p:SetAttribute('_MeshForge', true) end
end

local center
if G.MFOrreryConn then G.MFOrreryConn:Disconnect() end
G.MFOrreryConn = RunService.RenderStepped:Connect(function(dt)
	local ch = lp.Character
	local root = ch and ch:FindFirstChild('HumanoidRootPart')
	local want = G.MeshForgeDesign == DESIGN and G.MFOrreryAuraOn ~= false and root ~= nil
	local aura = G.MFOrreryAura
	if not want then
		if aura then stopAura() end
		center = nil
		return
	end
	if not aura then
		if not G.MFOrreryBuilding then
			G.MFOrreryBuilding = true
			task.spawn(function()
				local ok, err = pcall(startAura)
				if not ok then warn('[MeshForge] orrery aura: ' .. tostring(err)); stopAura() end
				G.MFOrreryBuilding = false
			end)
		end
		return
	end
	-- follow the body smoothly (position only, so the orbits stay level while you turn)
	local target = root.Position + Vector3.new(0, 0.4, 0)
	center = center and center:Lerp(target, 1 - math.exp(-dt * 14)) or target
	local t = os.clock() - aura.t0
	local base = CFrame.new(center)
	for k, ln in ipairs(aura.lines) do
		if ln.part.Parent then ln.part.CFrame = base * ln.tilt end
	end
	for _, p in ipairs(aura.planets) do
		local ang = t * p.pl.speed + p.phase
		local pos = (base * p.tilt * CFrame.Angles(0, ang, 0) * CFrame.new(p.pl.R, 0, 0)).Position
		local spin = CFrame.Angles(0, t * 1.4, 0)
		if p.body.Parent then p.body.CFrame = CFrame.new(pos) * p.tilt * spin end
		if p.extra and p.extra.Parent then
			if p.extra.Name == 'Moon' then
				p.extra.CFrame = CFrame.new(pos) * p.tilt * CFrame.Angles(0, t * 2.6, 0) * CFrame.new(p.pl.r * 2.1, 0, 0)
			else
				p.extra.CFrame = CFrame.new(pos) * p.tilt * CFrame.Angles(math.rad(22), 0, math.rad(8))
			end
		end
	end
	if aura.dust and aura.dust.Parent then aura.dust.CFrame = base end
end)

-- ---------- cosmic slash ----------
local fx = workspace.CurrentCamera:FindFirstChild('MFSwingFX') or Instance.new('Folder')
fx.Name = 'MFSwingFX'; fx.Parent = workspace.CurrentCamera
local crescentT, planetT = {}, nil
local function crescent(kind)
	if crescentT[kind] then return crescentT[kind]:Clone() end
	local b = M.newBuilder(Enum.Material.Neon)
	local rings, cols = {}, {}
	local n = 40
	for i = 0, n do
		local s = i / n
		local a = math.rad(-85 + 170 * s)
		local radial = Vector3.new(math.sin(a), 0, -math.cos(a))
		local w = math.sin(s * math.pi) ^ 0.7 * (kind == 'wide' and 0.32 or 0.16)
		local h = math.sin(s * math.pi) * 0.03 + 0.005
		rings[#rings + 1] = { radial * (1 - w), radial * 1 + Vector3.new(0, h, 0), radial * (1 + w * 0.25), radial * 1 - Vector3.new(0, h, 0) }
		local edge = math.abs(s - 0.5) * 2
		cols[#cols + 1] = kind == 'wide' and C(150, 90, 255):Lerp(C(60, 170, 255), edge) or Color3.new(1, 1, 1):Lerp(C(190, 170, 255), edge)
	end
	b:loft(rings, cols, false, false)
	crescentT[kind] = meshOf(b)
	return crescentT[kind]:Clone()
end
local function planetPart(col)
	if not planetT then
		local b = M.newBuilder(Enum.Material.Neon)
		sphere(b, Vector3.zero, 0.5, Color3.new(1, 1, 1), 8, 10)
		planetT = meshOf(b)
	end
	local p = planetT:Clone(); p.Color = col; p.Size = planetT.Size * 0.45
	return p
end
local function sparkle(pos, colors, n, speed, size)
	local p = Instance.new('Part'); p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false
	p.Transparency = 1; p.Size = Vector3.new(0.2, 0.2, 0.2); p.CFrame = CFrame.new(pos); p.Parent = fx
	local e = Instance.new('ParticleEmitter')
	e.Texture = TEX_SPARK; e.Color = colors; e.LightEmission = 1; e.LightInfluence = 0
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size), NumberSequenceKeypoint.new(1, 0) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.7, 0.2), NumberSequenceKeypoint.new(1, 1) })
	e.Speed = speed; e.Lifetime = NumberRange.new(0.4, 0.9); e.Drag = 5; e.SpreadAngle = Vector2.new(180, 180)
	e.Rate = 0; e.Rotation = NumberRange.new(0, 360); e.RotSpeed = NumberRange.new(-200, 200)
	e.Parent = p; e:Emit(n)
	Debris:AddItem(p, 1.4)
end
local PCOLS = { C(255, 180, 90), C(90, 180, 255), C(255, 110, 80), C(200, 150, 255), C(240, 210, 160) }
-- a double star crescent with planets whipping along it; mid = centre, look = which way it faces
local function cosmicSlashAt(mid, look, scale)
	scale = scale or 1
	local roll = math.rad(math.random(-40, 40))
	local cf = CFrame.lookAt(mid, mid + look) * CFrame.Angles(0, 0, roll)
	local dur = 0.32
	for i, kind in ipairs({ 'wide', 'thin' }) do
		local c = crescent(kind)
		local bs = crescentT[kind].Size
		c.CFrame = cf; c.Size = Vector3.new(bs.X * 3.2 * scale, bs.Y, bs.Z * 3.2 * scale); c.Transparency = kind == 'wide' and 0.25 or 0
		c.Parent = fx
		local grow = (kind == 'wide' and 6.2 or 5.6) * scale
		TweenService:Create(c, TweenInfo.new(dur + i * 0.05, Enum.EasingStyle.Quint, Enum.EasingDirection.Out),
			{ Size = Vector3.new(bs.X * grow, bs.Y * 1.4, bs.Z * grow), Transparency = 1 }):Play()
		Debris:AddItem(c, dur + 0.2)
		if kind == 'thin' then
			local l = Instance.new('PointLight'); l.Color = C(190, 160, 255); l.Range = 16; l.Brightness = 3; l.Parent = c
		end
	end
	for k = 1, 3 do
		local p = planetPart(PCOLS[math.random(1, #PCOLS)])
		p.Parent = fx
		local R = (3.6 + k * 0.5) * scale
		local a0, a1 = math.rad(-95 - k * 8), math.rad(95 + k * 8)
		local t0 = os.clock()
		local life = 0.24 + k * 0.03
		task.spawn(function()
			while p.Parent do
				local s = math.clamp((os.clock() - t0) / life, 0, 1)
				local e = 1 - (1 - s) ^ 2
				local a = a0 + (a1 - a0) * e
				p.CFrame = cf * CFrame.new(math.sin(a) * R, 0, -math.cos(a) * R)
				p.Transparency = s > 0.8 and (s - 0.8) * 5 or 0
				if s >= 1 then
					sparkle(p.Position, ColorSequence.new(p.Color, Color3.new(1, 1, 1)), 14, NumberRange.new(3, 7), 0.25)
					p:Destroy(); break
				end
				RunService.RenderStepped:Wait()
			end
		end)
	end
	for k = 1, 6 do
		local a = math.rad(-70 + 140 * (k - 0.5) / 6)
		sparkle((cf * CFrame.new(math.sin(a) * 4.4 * scale, 0, -math.cos(a) * 4.4 * scale)).Position, ColorSequence.new(Color3.new(1, 1, 1), C(160, 150, 255)), 6, NumberRange.new(2, 6), 0.22)
	end
end
local function cosmicSlash(root)
	return cosmicSlashAt(root.Position + Vector3.new(0, 1.1, 0), root.CFrame.LookVector)
end
local function comet(root)
	local look = root.CFrame.LookVector
	local from = root.Position + Vector3.new(0, 0.6, 0) + look * 1.5
	local p = planetPart(C(220, 235, 255)); p.CFrame = CFrame.new(from); p.Parent = fx
	local a0 = Instance.new('Attachment'); a0.Position = Vector3.new(0, 0.25, 0); a0.Parent = p
	local a1 = Instance.new('Attachment'); a1.Position = Vector3.new(0, -0.25, 0); a1.Parent = p
	local tr = Instance.new('Trail'); tr.Attachment0 = a0; tr.Attachment1 = a1; tr.Lifetime = 0.35; tr.LightEmission = 1; tr.FaceCamera = true
	tr.Color = ColorSequence.new(Color3.new(1, 1, 1), C(140, 110, 255))
	tr.Transparency = NumberSequence.new(0, 1); tr.WidthScale = NumberSequence.new(1, 0); tr.Parent = p
	TweenService:Create(p, TweenInfo.new(0.28, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { CFrame = CFrame.new(from + look * 9) }):Play()
	task.delay(0.28, function()
		if p.Parent then sparkle(p.Position, ColorSequence.new(Color3.new(1, 1, 1), C(150, 140, 255)), 30, NumberRange.new(5, 11), 0.3) end
	end)
	Debris:AddItem(p, 0.7)
end

-- ---------- orbiting sword + throw ----------
-- While 'Celestial Orrery' is out, the sword leaves your hand and circles you on a wide orbit, spinning
-- like a pinwheel (its pieces are re-welded to an invisible anchor that this loop moves). Every swing
-- recalls it to your side, hurls it forward like a thrown blade, it bites in with an impact burst, then
-- curves back out into its orbit. G.MFOrreryOrbit = false keeps it in your hand instead.
local ORBIT = { R = 9, height = 1.6, speed = 0.7, spin = 2.4, tilt = CFrame.Angles(math.rad(10), 0, math.rad(-6)), ang = 0, spinAng = 0 }
-- the orbit wanders: every few seconds it picks a new radius, tilt, height, speed and sometimes direction,
-- and eases into it, so the sword never circles the same way for long
local ORNG = Random.new()
-- each new orbit blends in from the current one with an ease-in-out, so the sword glides between them
-- (no snap at the start, no sudden swing of the orbit plane)
local OFROM, OGOAL = nil, nil
local oT0, oDur, oNext = 0, 1, 0
ORBIT.w = ORBIT.w or Vector3.new(0.4, 2.4, 0.3) -- the sword's own spin: axis * speed (rad/s), tumbles in 3D
ORBIT.rot = ORBIT.rot or CFrame.Angles(0, 0, math.rad(90))
local function snapOrbit() return { R = ORBIT.R, height = ORBIT.height, speed = ORBIT.speed, w = ORBIT.w, tx = ORBIT.tx or 10, tz = ORBIT.tz or -6 } end
local function randomSpin()
	local axis = Vector3.new(ORNG:NextNumber(-1, 1), ORNG:NextNumber(-1, 1), ORNG:NextNumber(-1, 1))
	if axis.Magnitude < 0.2 then axis = Vector3.yAxis end
	return axis.Unit * ORNG:NextNumber(1.6, 4.2)
end
local function wanderOrbit(dt, now)
	if now >= oNext then
		OFROM = snapOrbit()
		local cur = OFROM
		local dirSign = cur.speed >= 0 and 1 or -1
		if ORNG:NextNumber() < 0.4 then dirSign = -dirSign end -- orbit direction around you flips often
		OGOAL = {
			R = math.clamp(cur.R + ORNG:NextNumber(-2.5, 2.5), 6.5, 12),
			height = math.clamp(cur.height + ORNG:NextNumber(-1, 1), 0.6, 3.2),
			speed = ORNG:NextNumber(0.5, 1.1) * dirSign,
			w = randomSpin(),
			-- tilt drifts a limited amount from where it is, never a big jump
			tx = math.clamp(cur.tx + ORNG:NextNumber(-18, 18), -32, 32),
			tz = math.clamp(cur.tz + ORNG:NextNumber(-18, 18), -32, 32),
		}
		oT0 = now
		oDur = ORNG:NextNumber(2.2, 3.2)
		oNext = now + oDur + ORNG:NextNumber(1.5, 3.5)
	end
	if OGOAL then
		local e = math.clamp((now - oT0) / oDur, 0, 1)
		e = e * e * e * (e * (e * 6 - 15) + 10) -- smootherstep: gentle start and finish
		for _, k in ipairs({ 'R', 'height', 'speed', 'tx', 'tz' }) do
			ORBIT[k] = OFROM[k] + (OGOAL[k] - OFROM[k]) * e
		end
		ORBIT.w = OFROM.w:Lerp(OGOAL.w, e) -- the spin axis glides from one to the next, never snaps
		ORBIT.tilt = CFrame.Angles(math.rad(ORBIT.tx), 0, math.rad(ORBIT.tz))
	end
	ORBIT.ang += ORBIT.speed * dt
	local wm = ORBIT.w.Magnitude
	if wm > 1e-3 then ORBIT.rot = (CFrame.fromAxisAngle(ORBIT.w / wm, wm * dt) * ORBIT.rot) end
	ORBIT.rot = ORBIT.rot:Orthonormalize()
end
S.orreryOrbitDebug = function() return ORBIT, oT0, oDur, center end
local CY = 4.7 -- middle of the design along its length (pommel -1.25 .. tip 10.7)
local REACH = 15 -- how far the throw goes
S.holds.orbit = {} -- empty hand while the sword flies
G.MFOrreryOrbit = (G.MFOrreryOrbit == nil) and true or G.MFOrreryOrbit
local O = { mode = 'orbit' }
G.MFOrreryOrbitState = O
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
local function bladeFrame(pos, dir, spin)
	dir = dir.Unit
	local side = Vector3.yAxis:Cross(dir)
	if side.Magnitude < 0.05 then side = Vector3.xAxis end
	side = side.Unit
	return CFrame.fromMatrix(pos, side, dir) * CFrame.Angles(0, spin or 0, 0)
end
local function ease(s) return 1 - (1 - s) ^ 3 end
local function easeIO(s) return s * s * (3 - 2 * s) end
local function shake(amount, frames)
	local cam = workspace.CurrentCamera
	task.spawn(function()
		for i = 1, frames do
			local k = amount * (1 - i / frames)
			cam.CFrame = cam.CFrame * CFrame.new((math.random() - 0.5) * k, (math.random() - 0.5) * k, 0)
			RunService.RenderStepped:Wait()
		end
	end)
end
local ringT
local function ringPart()
	if not ringT then
		local b = M.newBuilder(Enum.Material.Neon)
		torus(b, Vector3.zero, 1, 0.05, 48, 4, Color3.new(1, 1, 1))
		ringT = meshOf(b)
	end
	return ringT:Clone()
end
local function impact(pos, dir)
	-- two shockwave rings facing the throw, a flash, stars, planets bursting outward and a crescent
	for i, col in ipairs({ C(255, 255, 255), C(170, 110, 255) }) do
		local r = ringPart(); r.Color = col
		local bs = ringT.Size
		r.CFrame = CFrame.lookAt(pos, pos + dir) * CFrame.Angles(math.rad(90), 0, 0)
		r.Size = bs * 0.4; r.Transparency = 0.1; r.Parent = fx
		TweenService:Create(r, TweenInfo.new(0.35 + i * 0.1, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Size = Vector3.new(bs.X * (5 + i * 2), bs.Y * 2, bs.Z * (5 + i * 2)), Transparency = 1 }):Play()
		Debris:AddItem(r, 0.6)
	end
	local flash = Instance.new('Part'); flash.Anchored = true; flash.CanCollide = false; flash.CanQuery = false; flash.CanTouch = false
	flash.Transparency = 1; flash.Size = Vector3.one * 0.2; flash.CFrame = CFrame.new(pos); flash.Parent = fx
	local l = Instance.new('PointLight'); l.Color = C(200, 170, 255); l.Range = 24; l.Brightness = 6; l.Parent = flash
	TweenService:Create(l, TweenInfo.new(0.4), { Brightness = 0 }):Play()
	Debris:AddItem(flash, 0.5)
	sparkle(pos, ColorSequence.new(Color3.new(1, 1, 1), C(170, 140, 255)), 45, NumberRange.new(8, 18), 0.35)
	sparkle(pos, ColorSequence.new(C(255, 120, 220), C(80, 200, 255)), 25, NumberRange.new(3, 8), 0.5)
	for k = 1, 4 do
		local p = planetPart(PCOLS[math.random(1, #PCOLS)]); p.CFrame = CFrame.new(pos); p.Parent = fx
		local out = (Vector3.new(math.random() - 0.5, math.random() * 0.6, math.random() - 0.5)).Unit * (3 + math.random() * 2)
		TweenService:Create(p, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { CFrame = CFrame.new(pos + out), Transparency = 1 }):Play()
		task.delay(0.33, function() if p.Parent then sparkle(p.Position, ColorSequence.new(p.Color, Color3.new(1, 1, 1)), 10, NumberRange.new(2, 5), 0.2) end end)
		Debris:AddItem(p, 0.4)
	end
	cosmicSlashAt(pos, dir, 0.7)
	shake(0.35, 8)
end

-- ---------- hand gestures ----------
-- the body plays no swing while the sword flies, just a quick hand motion that "directs" each move.
-- Layered on top of whatever pose the game is playing (multiplied onto the joint Transform each frame).
local gestures = {}
local gestState = {}
local GJ = {
	RShoulder = { 'RightUpperArm', 'RightShoulder' }, RElbow = { 'RightLowerArm', 'RightElbow' }, RWrist = { 'RightHand', 'RightWrist' },
	LShoulder = { 'LeftUpperArm', 'LeftShoulder' }, LElbow = { 'LeftLowerArm', 'LeftElbow' }, LWrist = { 'LeftHand', 'LeftWrist' },
	Waist = { 'UpperTorso', 'Waist' }, Neck = { 'Head', 'Neck' },
}
local function gjoint(key)
	local ch = lp.Character
	local spec = GJ[key]
	local p = ch and ch:FindFirstChild(spec[1])
	return p and p:FindFirstChild(spec[2])
end
local function sm(x) x = math.clamp(x, 0, 1); return x * x * (3 - 2 * x) end
-- 0 -> 1 over `a`, hold `h`, back to 0 over `r`
local function env(t, a, h, r)
	if t < a then return sm(t / a) end
	if t < a + h then return 1 end
	return 1 - sm((t - a - h) / r)
end
local R = math.rad
local POSES = {}
-- lunge: right hand thrusts forward to point the throw
POSES.lunge = { len = 0.42, f = function(t)
	local w = env(t, 0.07, 0.07, 0.28)
	return {
		RShoulder = CFrame.Angles(R(85 * w), 0, R(-8 * w)),
		RElbow = CFrame.Angles(R(10 * w), 0, 0),
		RWrist = CFrame.Angles(R(-25 * w), 0, 0),
		Waist = CFrame.Angles(0, R(14 * w), 0),
	}
end }
-- quick stab: a short flick, alternating hands
POSES.stabR = { len = 0.26, f = function(t)
	local w = env(t, 0.045, 0.035, 0.18)
	return { RShoulder = CFrame.Angles(R(70 * w), 0, R(-6 * w)), RWrist = CFrame.Angles(R(-30 * w), 0, 0), Waist = CFrame.Angles(0, R(9 * w), 0) }
end }
POSES.stabL = { len = 0.26, f = function(t)
	local w = env(t, 0.045, 0.035, 0.18)
	return { LShoulder = CFrame.Angles(R(70 * w), 0, R(6 * w)), LWrist = CFrame.Angles(R(-30 * w), 0, 0), Waist = CFrame.Angles(0, R(-9 * w), 0) }
end }
-- sweep: right arm held out and swept across with the sword (a0 -> a1 like the blade)
POSES.sweep = { len = 0.62, f = function(t, o)
	local w = env(t, 0.1, 0.32, 0.2)
	local p = sm((t - 0.12) / 0.3)
	local a = (o.a0 + (o.a1 - o.a0) * p) * 0.6
	-- (measured on the sword-hold pose: Y -20 = out to the right, 45 = straight ahead, 110 = across to the left)
	local arm = CFrame.Angles(0, R(45) + a, 0) * CFrame.Angles(R(75), 0, 0)
	return {
		RShoulder = CFrame.identity:Lerp(arm, w),
		RWrist = CFrame.Angles(0, 0, R(-20 * w)),
		Waist = CFrame.Angles(0, a * 0.35 * w, 0),
	}
end }
-- planet smash: left hand rises, then yanks down as the planet dives
POSES.smash = { len = 1.1, f = function(t)
	local up = sm(t / 0.3)
	local down = sm((t - 0.55) / 0.2)
	local back = sm((t - 0.8) / 0.3)
	local lift = (150 * up - 110 * down) * (1 - back)
	return {
		LShoulder = CFrame.Angles(R(lift), 0, R(12 * up * (1 - back))),
		LWrist = CFrame.Angles(R(-30 * down * (1 - back)), 0, 0),
		Neck = CFrame.Angles(R(18 * up * (1 - down)), 0, 0),
	}
end }
-- ultimate: both arms overhead while you rise and hang ...
POSES.ultUp = { len = 9, f = function(t, o)
	local w = env(t, 0.3, o.hold or 1.5, 0.12)
	return {
		RShoulder = CFrame.Angles(R(165 * w), 0, R(-15 * w)), LShoulder = CFrame.Angles(R(165 * w), 0, R(15 * w)),
		RElbow = CFrame.Angles(R(10 * w), 0, 0), LElbow = CFrame.Angles(R(10 * w), 0, 0),
		Neck = CFrame.Angles(R(20 * w), 0, 0),
	}
end }
-- ... then slammed down as you crash
POSES.ultSlam = { len = 0.8, f = function(t)
	local w = env(t, 0.08, 0.25, 0.45)
	return {
		RShoulder = CFrame.Angles(R(40 * w), 0, R(-35 * w)), LShoulder = CFrame.Angles(R(40 * w), 0, R(35 * w)),
		Waist = CFrame.Angles(R(-18 * w), 0, 0), Neck = CFrame.Angles(R(-10 * w), 0, 0),
	}
end }
local stabHand = false
local function gesture(kind, o)
	if kind == 'quick' then stabHand = not stabHand; kind = stabHand and 'stabR' or 'stabL' end
	local P = POSES[kind]
	if not P then return end
	gestures[#gestures + 1] = { P = P, t0 = os.clock(), o = o or {} }
end
S.orreryGesture = gesture
if G.MFGestureConn then G.MFGestureConn:Disconnect() end
G.MFGestureConn = RunService.Stepped:Connect(function()
	local now = os.clock()
	local offs = {}
	for i = #gestures, 1, -1 do
		local gs = gestures[i]
		local t = now - gs.t0
		if t >= gs.P.len then
			table.remove(gestures, i)
		else
			local ok, res = pcall(gs.P.f, t, gs.o)
			if ok then for k, cf in pairs(res) do offs[k] = (offs[k] or CFrame.identity) * cf end end
		end
	end
	-- joints we touched last frame but not now: put them back exactly as the game had them
	for j, st in pairs(gestState) do
		if not offs[st.key] then
			if j.Parent and j.Transform:FuzzyEq(st.last, 1e-3) then j.Transform = st.base end
			gestState[j] = nil
		end
	end
	for k, off in pairs(offs) do
		local j = gjoint(k)
		if j then
			local st = gestState[j]
			-- if nothing else rewrote the joint since our last write, build on the same base (no stacking)
			-- (fuzzy: the value read back is not bit-identical, an exact == made the offsets stack up)
			local base = (st and j.Transform:FuzzyEq(st.last, 1e-3)) and st.base or j.Transform
			local cf = base * off
			j.Transform = cf
			gestState[j] = { key = k, base = base, last = cf }
		end
	end
end)

-- ---------- planet smash ----------
-- now and then a planet leaves the aura, rises overhead swelling into a giant, then slams down at an
-- angle into the ground: a random impact style plus a crater that lingers for a few seconds
local smashCD = 0
local SR = Random.new()
local lastSwingAt = os.clock() -- after 5s without swinging, used planets drift back into the aura
local function groundBelow(pos)
	local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Exclude
	rp.FilterDescendantsInstances = { lp.Character, workspace.CurrentCamera, workspace:FindFirstChild('CharacterItems'), workspace:FindFirstChild('Mobs'), workspace:FindFirstChild('MFOrreryOrbit') }
	local hit = workspace:Raycast(pos + Vector3.new(0, 25, 0), Vector3.new(0, -60, 0), rp)
	return hit and hit.Position, hit and hit.Normal
end
local function fxPart(props)
	local p = Instance.new('Part'); p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.CastShadow = false
	for k, v in pairs(props) do p[k] = v end
	p.Parent = fx
	return p
end
local function fadeOut(p, t, props)
	props = props or {}; props.Transparency = 1
	TweenService:Create(p, TweenInfo.new(t, Enum.EasingStyle.Quad, Enum.EasingDirection.In), props):Play()
	Debris:AddItem(p, t + 0.05)
end

-- the crater: scorched pit, glowing rim, rubble ring, cracks across the floor and embers; stays ~4s
local function crater(pos, col, size)
	local floor = CFrame.new(pos) * CFrame.Angles(0, SR:NextNumber(0, math.pi * 2), 0)
	local life = SR:NextNumber(3.5, 5)
	-- scorched pit and glowing rim
	local pit = fxPart({ Shape = Enum.PartType.Cylinder, Material = Enum.Material.Slate, Color = C(25, 20, 30), Transparency = 0.05,
		Size = Vector3.new(0.12, size * 2, size * 2), CFrame = floor * CFrame.new(0, 0.06, 0) * CFrame.Angles(0, 0, math.rad(90)) })
	local glow = fxPart({ Shape = Enum.PartType.Cylinder, Material = Enum.Material.Neon, Color = col, Transparency = 0.15,
		Size = Vector3.new(0.1, size * 1.3, size * 1.3), CFrame = floor * CFrame.new(0, 0.1, 0) * CFrame.Angles(0, 0, math.rad(90)) })
	TweenService:Create(glow, TweenInfo.new(life * 0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Color = C(255, 120, 40), Size = Vector3.new(0.1, size * 0.6, size * 0.6) }):Play()
	task.delay(life * 0.6, function() if glow.Parent then fadeOut(glow, life * 0.4) end end)
	task.delay(life - 1, function() if pit.Parent then fadeOut(pit, 1) end end)
	local rim = ringPart(); rim.Color = col; rim.Transparency = 0.2
	rim.Size = Vector3.new(ringT.Size.X * size, ringT.Size.Y * 2.5, ringT.Size.Z * size); rim.CFrame = floor * CFrame.new(0, 0.2, 0); rim.Parent = fx
	fadeOut(rim, life * 0.7)
	-- rubble around the rim, tilted outward
	local n = SR:NextInteger(10, 16)
	for i = 1, n do
		local a = i / n * math.pi * 2 + SR:NextNumber(-0.2, 0.2)
		local r = size * SR:NextNumber(0.95, 1.25)
		local sz = size * SR:NextNumber(0.12, 0.28)
		local rock = fxPart({ Material = Enum.Material.Slate, Color = C(85, 75, 90):Lerp(C(40, 35, 45), SR:NextNumber()),
			Size = Vector3.new(sz * 1.3, sz, sz * 1.1),
			CFrame = floor * CFrame.new(math.cos(a) * r, -sz, math.sin(a) * r) * CFrame.Angles(SR:NextNumber(-0.4, 0.4), -a, math.rad(-35 + SR:NextNumber(-15, 15))) })
		local up = rock.CFrame + Vector3.new(0, sz * 1.2, 0)
		TweenService:Create(rock, TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { CFrame = up }):Play()
		task.delay(life - 0.8, function()
			if rock.Parent then fadeOut(rock, 0.8, { CFrame = up - Vector3.new(0, sz * 1.5, 0) }) end
		end)
	end
	-- glowing cracks running out across the floor
	for i = 1, SR:NextInteger(6, 10) do
		local a = SR:NextNumber(0, math.pi * 2)
		local len = size * SR:NextNumber(1.2, 2.6)
		local seg1 = len * SR:NextNumber(0.45, 0.65)
		local bend = a + SR:NextNumber(-0.5, 0.5)
		local p0 = Vector3.new(math.cos(a), 0, math.sin(a)) * size * 0.5
		local p1 = p0 + Vector3.new(math.cos(a), 0, math.sin(a)) * seg1
		local p2 = p1 + Vector3.new(math.cos(bend), 0, math.sin(bend)) * (len - seg1)
		for _, seg in ipairs({ { p0, p1 }, { p1, p2 } }) do
			local m = (seg[1] + seg[2]) / 2
			local w = SR:NextNumber(0.12, 0.3)
			local crack = fxPart({ Material = Enum.Material.Neon, Color = col:Lerp(Color3.new(1, 1, 1), 0.3), Transparency = 0.1,
				Size = Vector3.new(w, 0.06, 0.1),
				CFrame = floor * CFrame.lookAt(m + Vector3.new(0, 0.07, 0), seg[2] + Vector3.new(0, 0.07, 0)) })
			-- cracks race outward
			TweenService:Create(crack, TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = Vector3.new(w, 0.06, (seg[2] - seg[1]).Magnitude) }):Play()
			TweenService:Create(crack, TweenInfo.new(life * 0.7, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Color = C(255, 110, 40) }):Play()
			task.delay(life * 0.55, function() if crack.Parent then fadeOut(crack, life * 0.45) end end)
		end
	end
	-- embers and smoke rising out of the pit
	local src = fxPart({ Transparency = 1, Size = Vector3.new(size * 1.6, 0.2, size * 1.6), CFrame = floor * CFrame.new(0, 0.3, 0) })
	local em = Instance.new('ParticleEmitter')
	em.Texture = TEX_SPARK; em.Color = ColorSequence.new(C(255, 200, 120), col); em.LightEmission = 1; em.LightInfluence = 0
	em.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(1, 0) })
	em.Speed = NumberRange.new(2, 6); em.Acceleration = Vector3.new(0, 3, 0); em.Lifetime = NumberRange.new(0.8, 1.6)
	em.SpreadAngle = Vector2.new(25, 25); em.Rate = 30; em.Shape = Enum.ParticleEmitterShape.Box; em.EmissionDirection = Enum.NormalId.Top
	em.Parent = src
	local smoke = Instance.new('ParticleEmitter')
	smoke.Texture = 'rbxasset://textures/particles/smoke_main.dds'; smoke.Color = ColorSequence.new(C(70, 60, 75), C(40, 35, 45))
	smoke.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 1) })
	smoke.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size * 0.4), NumberSequenceKeypoint.new(1, size * 1.2) })
	smoke.Speed = NumberRange.new(1, 3); smoke.Lifetime = NumberRange.new(1.5, 2.5); smoke.Rate = 6; smoke.RotSpeed = NumberRange.new(-30, 30)
	smoke.Shape = Enum.ParticleEmitterShape.Box; smoke.EmissionDirection = Enum.NormalId.Top; smoke.Parent = src
	task.delay(life * 0.6, function() em.Enabled = false; smoke.Enabled = false end)
	Debris:AddItem(src, life + 2.5)
end

-- impact styles: each slam picks one at random, on top of the crater and the shared base hit
local IMPACTS = {}
IMPACTS.shockwave = function(pos, col, size)
	for i, c in ipairs({ Color3.new(1, 1, 1), col, C(150, 110, 255), col }) do
		task.delay((i - 1) * 0.07, function()
			local r = ringPart(); r.Color = c
			local bs = ringT.Size
			r.CFrame = CFrame.new(pos + Vector3.new(0, 0.3 + i * 0.1, 0)); r.Size = bs * size * 0.4; r.Transparency = 0.05; r.Parent = fx
			TweenService:Create(r, TweenInfo.new(0.5 + i * 0.12, Enum.EasingStyle.Quint, Enum.EasingDirection.Out),
				{ Size = Vector3.new(bs.X * size * (3 + i), bs.Y * 3, bs.Z * size * (3 + i)), Transparency = 1 }):Play()
			Debris:AddItem(r, 1)
		end)
	end
end
IMPACTS.pillar = function(pos, col, size)
	-- a column of light shooting up out of the impact
	for i, w in ipairs({ size * 1.4, size * 0.7 }) do
		local beam = fxPart({ Shape = Enum.PartType.Cylinder, Material = Enum.Material.Neon, Color = i == 1 and col or Color3.new(1, 1, 1), Transparency = i == 1 and 0.35 or 0.05,
			Size = Vector3.new(1, w, w), CFrame = CFrame.new(pos) * CFrame.Angles(0, 0, math.rad(90)) })
		TweenService:Create(beam, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = Vector3.new(90, w, w), CFrame = CFrame.new(pos + Vector3.new(0, 45, 0)) * CFrame.Angles(0, 0, math.rad(90)) }):Play()
		task.delay(0.2, function() if beam.Parent then fadeOut(beam, 0.6, { Size = Vector3.new(90, w * 0.1, w * 0.1) }) end end)
	end
	IMPACTS.shockwave(pos, col, size * 0.6)
end
IMPACTS.nova = function(pos, col, size)
	-- an expanding sphere of light, like a tiny star going off
	for i, c in ipairs({ Color3.new(1, 1, 1), col }) do
		local ball = fxPart({ Shape = Enum.PartType.Ball, Material = Enum.Material.Neon, Color = c, Transparency = i == 1 and 0.1 or 0.4,
			Size = Vector3.one * size * 0.6, CFrame = CFrame.new(pos) })
		TweenService:Create(ball, TweenInfo.new(0.45 + i * 0.15, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Size = Vector3.one * size * (3.5 + i * 1.5), Transparency = 1 }):Play()
		Debris:AddItem(ball, 0.8)
	end
	sparkle(pos + Vector3.new(0, 2, 0), ColorSequence.new(Color3.new(1, 1, 1), col), 80, NumberRange.new(15, 35), 0.6)
end
IMPACTS.spikes = function(pos, col, size)
	-- crystal spikes burst up through the floor in a ring
	local n = SR:NextInteger(8, 13)
	for i = 1, n do
		local a = i / n * math.pi * 2 + SR:NextNumber(-0.25, 0.25)
		local r = size * SR:NextNumber(1.1, 2)
		local h = size * SR:NextNumber(1, 2.2)
		local base = pos + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
		local tilt = CFrame.Angles(0, -a, 0) * CFrame.Angles(0, 0, math.rad(-20 - SR:NextNumber(0, 20)))
		local spike = Instance.new('WedgePart'); spike.Anchored = true; spike.CanCollide = false; spike.CanQuery = false; spike.CanTouch = false
		spike.Material = Enum.Material.Glass; spike.Color = col:Lerp(Color3.new(1, 1, 1), 0.35); spike.Transparency = 0.15
		spike.Size = Vector3.new(size * 0.35, 0.1, size * 0.35)
		spike.CFrame = CFrame.new(base) * tilt; spike.Parent = fx
		task.delay(SR:NextNumber(0, 0.12), function()
			TweenService:Create(spike, TweenInfo.new(0.14, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
				{ Size = Vector3.new(size * 0.35, h, size * 0.35), CFrame = CFrame.new(base) * tilt * CFrame.new(0, h / 2, 0) }):Play()
			task.delay(SR:NextNumber(1.2, 2), function() if spike.Parent then fadeOut(spike, 0.5, { Size = Vector3.new(size * 0.35, 0.1, size * 0.35), CFrame = CFrame.new(base) * tilt }) end end)
		end)
	end
	IMPACTS.shockwave(pos, col, size * 0.5)
end
IMPACTS.shatter = function(pos, col, size)
	-- the planet bursts into a spray of glowing chunks
	for k = 1, 16 do
		local sh = planetPart(k % 3 == 0 and Color3.new(1, 1, 1) or col)
		sh.Size = sh.Size * SR:NextNumber(1.5, 3.5); sh.CFrame = CFrame.new(pos + Vector3.new(0, 1, 0)); sh.Parent = fx
		local out = Vector3.new(SR:NextNumber(-1, 1), SR:NextNumber(0.2, 1.2), SR:NextNumber(-1, 1)).Unit * size * SR:NextNumber(2, 4)
		local t0, T = os.clock(), SR:NextNumber(0.6, 0.9)
		task.spawn(function()
			while sh.Parent do
				local e = (os.clock() - t0) / T
				if e >= 1 then break end
				sh.CFrame = CFrame.new(pos + Vector3.new(out.X * e, out.Y * 2 * e * (1 - e) * 2, out.Z * e))
				sh.Transparency = math.max(0, (e - 0.5) / 0.5)
				RunService.RenderStepped:Wait()
			end
			sh:Destroy()
		end)
	end
	IMPACTS.shockwave(pos, col, size * 0.7)
end
local IMPACT_NAMES = { 'shockwave', 'pillar', 'nova', 'spikes', 'shatter' }

local function smashImpact(pos, col, size, dir, shakeAmt)
	local style = IMPACT_NAMES[SR:NextInteger(1, #IMPACT_NAMES)]
	-- flash
	local flash = fxPart({ Transparency = 1, Size = Vector3.one * 0.2, CFrame = CFrame.new(pos + Vector3.new(0, 3, 0)) })
	local l = Instance.new('PointLight'); l.Color = col; l.Range = 50; l.Brightness = 10; l.Parent = flash
	TweenService:Create(l, TweenInfo.new(0.9), { Brightness = 0 }):Play()
	Debris:AddItem(flash, 1)
	-- rock chunks thrown up, biased the way the planet was travelling
	for _ = 1, SR:NextInteger(10, 18) do
		local sz = SR:NextNumber(0.4, 1.4)
		local rock = fxPart({ Material = Enum.Material.Slate, Color = C(70, 60, 80):Lerp(col, 0.2), Size = Vector3.new(sz, sz * 0.8, sz * 1.1), CFrame = CFrame.new(pos) })
		local a = SR:NextNumber(0, math.pi * 2)
		local out = (Vector3.new(math.cos(a), 0, math.sin(a)) + Vector3.new(dir.X, 0, dir.Z) * 0.8) * SR:NextNumber(4, 11)
		local up = SR:NextNumber(3, 9)
		local t0 = os.clock()
		task.spawn(function()
			while rock.Parent do
				local e = (os.clock() - t0) / 0.9
				if e >= 1 then break end
				rock.CFrame = CFrame.new(pos + out * e + Vector3.new(0, up * 4 * e * (1 - e), 0)) * CFrame.Angles(e * 9, e * 7, 0)
				rock.Transparency = math.max(0, (e - 0.6) / 0.4)
				RunService.RenderStepped:Wait()
			end
			rock:Destroy()
		end)
	end
	sparkle(pos + Vector3.new(0, 1, 0), ColorSequence.new(Color3.new(1, 1, 1), col), 50, NumberRange.new(10, 24), 0.5)
	sparkle(pos + Vector3.new(0, 0.5, 0), ColorSequence.new(C(200, 180, 160), C(120, 100, 90)), 40, NumberRange.new(4, 10), 1)
	pcall(IMPACTS[style], pos, col, size)
	crater(pos, col, size)
	shake(shakeAmt or SR:NextNumber(0.8, 1.3), 16)
	return style
end

-- one planet: a giant copy rises from the aura to `top`, hangs, then dives at an angle into `land`.
-- The aura planet stays used up (hidden) until the ultimate brings the whole system back.
local function launchPlanet(p, land, top, o)
	o = o or {}
	local saved = p.saved or {}
	p.saved = saved
	for _, part in ipairs({ p.body, p.extra or false }) do
		if part and saved[part] == nil then saved[part] = part.Transparency; part.Transparency = 1 end
	end
	local big = p.body:Clone(); big.Transparency = saved[p.body] or 0; big.Parent = fx
	for _, d in ipairs(big:GetChildren()) do if d:IsA('PointLight') then d.Range = 24; d.Brightness = 3 end end
	local ring = p.extra and p.extra.Name == 'Rings' and p.extra:Clone() or nil
	if ring then ring.Transparency = saved[p.extra] or 0; ring.Parent = fx end
	local col = M.lerpList(p.pl.col, 0.5)
	local a0 = Instance.new('Attachment'); a0.Position = Vector3.new(0, p.body.Size.Y * 0.4, 0); a0.Parent = big
	local a1 = Instance.new('Attachment'); a1.Position = Vector3.new(0, -p.body.Size.Y * 0.4, 0); a1.Parent = big
	local tr = Instance.new('Trail'); tr.Attachment0 = a0; tr.Attachment1 = a1; tr.Lifetime = 0.3; tr.LightEmission = 1; tr.LightInfluence = 0
	tr.Color = ColorSequence.new(Color3.new(1, 1, 1), col); tr.Transparency = NumberSequence.new(0.15, 1); tr.WidthScale = NumberSequence.new(1, 0)
	tr.Enabled = false; tr.Parent = big
	local GROW = o.grow or SR:NextNumber(8, 12)
	local bodySize = p.body.Size
	local ringSize = ring and p.extra.Size
	local radius = bodySize.Y * GROW * 0.5
	local start = p.body.Position
	local rest = land + Vector3.new(0, radius * 0.45, 0)
	local RISE, HANG, DIVE = o.rise or 0.45, o.hang or 0.18, o.dive or 0.28
	local height = (top - land).Y
	local t0 = os.clock()
	sparkle(start, ColorSequence.new(Color3.new(1, 1, 1), col), 24, NumberRange.new(4, 10), 0.35)
	task.spawn(function()
		local ok, err = pcall(function()
			local spinA, last = 0, os.clock()
			while true do
				local now = os.clock()
				local el = now - t0
				spinA += (now - last) * (el < RISE + HANG and 3 or 10); last = now
				local pos, g
				if el < RISE then
					local e = el / RISE
					local ee = 1 - (1 - e) ^ 3
					g = 1 + (GROW - 1) * ee
					local mid = start:Lerp(top, 0.5) + Vector3.new(0, height * 0.25, 0)
					pos = start:Lerp(mid, ee):Lerp(mid:Lerp(top, ee), ee)
				elseif el < RISE + HANG then
					g = GROW
					pos = top + Vector3.new(0, math.sin((el - RISE) / HANG * math.pi) * 0.8, 0)
				else
					if not tr.Enabled then tr.Enabled = true end
					local e = math.min(1, (el - RISE - HANG) / DIVE)
					g = GROW
					pos = top:Lerp(rest, e * e) -- straight angled dive, speeding up
				end
				local cf = CFrame.new(pos) * p.tilt * CFrame.Angles(spinA * 0.6, spinA, 0)
				big.Size = bodySize * g; big.CFrame = cf
				if ring then ring.Size = ringSize * g; ring.CFrame = cf * CFrame.Angles(math.rad(22), 0, math.rad(8)) end
				if el >= RISE + HANG + DIVE then break end
				RunService.RenderStepped:Wait()
			end
			p.lastStyle = smashImpact(land, col, radius, (rest - top).Unit, o.shake)
			TweenService:Create(big, TweenInfo.new(0.4, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
				{ Size = Vector3.new(bodySize.X * GROW * 1.4, bodySize.Y * GROW * 0.2, bodySize.Z * GROW * 1.4), CFrame = CFrame.new(land + Vector3.new(0, radius * 0.1, 0)), Transparency = 1 }):Play()
			if ring then TweenService:Create(ring, TweenInfo.new(0.35), { Size = ring.Size * 1.8, Transparency = 1 }):Play() end
		end)
		if not ok then warn('[MeshForge] planet smash: ' .. tostring(err)); pcall(function() big:Destroy() end) end
		Debris:AddItem(big, 0.45); if ring then Debris:AddItem(ring, 0.45) end
	end)
	return RISE + HANG + DIVE
end

local function restoreAura(aura)
	for _, p in ipairs(aura.planets) do
		for part, tv in pairs(p.saved or {}) do if part.Parent then part.Transparency = tv end end
		p.saved = nil; p.out = false
		if p.body.Parent then sparkle(p.body.Position, ColorSequence.new(Color3.new(1, 1, 1), M.lerpList(p.pl.col, 0.5)), 16, NumberRange.new(2, 6), 0.3) end
	end
end

local function planetSmash(root)
	local aura = G.MFOrreryAura
	if not (aura and aura.planets and root) then return false end
	local pool = {}
	for _, pp in ipairs(aura.planets) do if not pp.out and pp.body.Parent then pool[#pool + 1] = pp end end
	if #pool == 0 then return false end
	local p = pool[SR:NextInteger(1, #pool)]
	p.out = true -- used: it does not come back until the ultimate
	gesture('smash')
	local look = root.CFrame.LookVector
	local flatLook = Vector3.new(look.X, 0, look.Z).Unit
	local dir = (CFrame.Angles(0, math.rad(SR:NextNumber(-65, 65)), 0) * CFrame.lookAt(Vector3.zero, flatLook)).LookVector
	local aim = root.Position + dir * SR:NextNumber(10, 20)
	local land = groundBelow(aim) or (aim - Vector3.new(0, 3, 0))
	-- climbs up and back from the landing spot, then dives down at an angle into it
	local diveAng = math.rad(SR:NextNumber(30, 55))
	local sideways = (CFrame.Angles(0, math.rad(SR:NextNumber(-50, 50)), 0) * CFrame.lookAt(Vector3.zero, -dir)).LookVector
	local height = SR:NextNumber(18, 26)
	local top = land + Vector3.new(0, height, 0) + sideways * height * math.tan(diveAng)
	launchPlanet(p, land, top)
	return true, p
end
local function planetsLeft()
	local aura = G.MFOrreryAura
	if not aura then return -1 end
	local n = 0
	for _, pp in ipairs(aura.planets) do if not pp.out then n += 1 end end
	return n
end

-- ---------- ULTIMATE: Grand Conjunction ----------
-- every planet used: you are hurled into the sky, the whole solar system re-forms around you as giants,
-- they rain down in a ring, and you crash down in the middle in a supernova
local ultimateOn = false
local function ultimate(root)
	local aura = G.MFOrreryAura
	local ch = lp.Character
	local hum = ch and ch:FindFirstChildOfClass('Humanoid')
	if ultimateOn or not (aura and root and hum) then return false end
	ultimateOn = true
	G.MFOrreryUltimate = true
	local cam = workspace.CurrentCamera
	local Lighting = game:GetService('Lighting')
	local cc = Instance.new('ColorCorrectionEffect'); cc.Name = 'MFConjunction'; cc.Parent = Lighting
	TweenService:Create(cc, TweenInfo.new(0.5), { TintColor = C(190, 170, 255), Contrast = 0.25, Saturation = 0.3 }):Play()
	local ground = groundBelow(root.Position) or (root.Position - Vector3.new(0, 3, 0))
	local hipOff = root.Position.Y - ground.Y
	local startCF = root.CFrame
	local facing = startCF - startCF.Position
	-- a PlayerTools wave/dive automation holding you in place wins: then you stay put and only the planets fly
	local pinned = typeof(G.SB2DivePinPos) == 'Vector3' or G.SB2CombatAnchorHolding == true
	local UP = pinned and 0 or 24
	local skyPos = ground + Vector3.new(0, hipOff + UP, 0)
	task.spawn(function()
		local ok, err = pcall(function()
			-- 1) launch: burst off the ground
			sparkle(ground + Vector3.new(0, 0.5, 0), ColorSequence.new(Color3.new(1, 1, 1), C(170, 140, 255)), 60, NumberRange.new(8, 20), 0.5)
			IMPACTS.shockwave(ground, C(170, 140, 255), 3)
			shake(0.6, 10)
			local function hold(cf)
				if pinned then return end
				root.AssemblyLinearVelocity = Vector3.zero
				root.AssemblyAngularVelocity = Vector3.zero
				root.CFrame = cf
			end
			gesture('ultUp', { hold = 1.9 + #aura.planets * 0.09 })
			local t0 = os.clock()
			local from = root.Position
			while true do
				local e = math.min(1, (os.clock() - t0) / 0.45)
				local ee = 1 - (1 - e) ^ 3
				hold(CFrame.new(from:Lerp(skyPos, ee)) * facing * CFrame.Angles(0, ee * math.pi * 2, 0))
				if e >= 1 then break end
				RunService.Heartbeat:Wait()
			end
			-- 2) the system re-forms around you in the sky, then rains down in a ring
			local n = #aura.planets
			local ringR = 16
			local spinBase = SR:NextNumber(0, math.pi * 2)
			local longest = 0
			restoreAura(aura) -- they flash back into the aura for a beat...
			task.wait(0.05)
			for i, p in ipairs(aura.planets) do
				p.out = true
				local a = spinBase + (i - 1) / n * math.pi * 2
				local landXZ = ground + Vector3.new(math.cos(a) * ringR, 0, math.sin(a) * ringR)
				local land = groundBelow(landXZ) or landXZ
				local top = skyPos + Vector3.new(math.cos(a) * 9, 6 + SR:NextNumber(-2, 4), math.sin(a) * 9)
				local d = launchPlanet(p, land, top, { grow = SR:NextNumber(9, 13), rise = 0.35, hang = 0.35 + i * 0.09, dive = 0.22, shake = 0.5 })
				longest = math.max(longest, d)
			end
			-- hover while they drop
			local hoverUntil = os.clock() + longest + 0.05
			while os.clock() < hoverUntil do
				local e = os.clock() - t0
				hold(CFrame.new(skyPos + Vector3.new(0, math.sin(e * 6) * 0.3, 0)) * facing)
				RunService.Heartbeat:Wait()
			end
			-- 3) you crash down into the middle
			gesture('ultSlam')
			local t1 = os.clock()
			local landPos = ground + Vector3.new(0, hipOff, 0)
			while true do
				local e = math.min(1, (os.clock() - t1) / 0.2)
				hold(CFrame.new(skyPos:Lerp(landPos, e * e)) * facing)
				if e >= 1 then break end
				RunService.Heartbeat:Wait()
			end
			hold(CFrame.new(landPos) * facing)
			-- 4) supernova
			IMPACTS.nova(ground, C(255, 220, 160), 9)
			IMPACTS.pillar(ground, C(170, 130, 255), 5)
			IMPACTS.spikes(ground, C(150, 120, 255), 6)
			crater(ground, C(200, 150, 255), 9)
			cosmicSlashAt(ground + Vector3.new(0, 1, 0), Vector3.new(0, 1, 0), 3)
			local flash = fxPart({ Transparency = 1, Size = Vector3.one * 0.2, CFrame = CFrame.new(ground + Vector3.new(0, 4, 0)) })
			local l = Instance.new('PointLight'); l.Color = C(255, 230, 200); l.Range = 60; l.Brightness = 14; l.Parent = flash
			TweenService:Create(l, TweenInfo.new(1.2), { Brightness = 0 }):Play()
			Debris:AddItem(flash, 1.3)
			TweenService:Create(cc, TweenInfo.new(0.08), { Brightness = 0.6 }):Play()
			task.delay(0.1, function() TweenService:Create(cc, TweenInfo.new(1.2), { Brightness = 0, TintColor = Color3.new(1, 1, 1), Contrast = 0, Saturation = 0 }):Play() end)
			shake(2.2, 26)
		end)
		if not ok then warn('[MeshForge] orrery ultimate: ' .. tostring(err)) end
		pcall(function() root.AssemblyLinearVelocity = Vector3.zero end)
		Debris:AddItem(cc, 1.5)
		-- the solar system comes back
		task.wait(1.6)
		if G.MFOrreryAura then restoreAura(G.MFOrreryAura) end
		ultimateOn = false
		G.MFOrreryUltimate = false
	end)
	return true
end

S.orreryPlanetSmash = function()
	local ch = lp.Character
	return planetSmash(ch and ch:FindFirstChild('HumanoidRootPart'))
end
S.orreryUltimate = function()
	local ch = lp.Character
	return ultimate(ch and ch:FindFirstChild('HumanoidRootPart'))
end
S.orreryPlanetsLeft = planetsLeft

local pivot, tipTrail, throwTrail
local function ensurePivot()
	if pivot and pivot.Parent then return pivot end
	local folder = workspace:FindFirstChild('MFOrreryOrbit') or Instance.new('Folder')
	folder.Name = 'MFOrreryOrbit'; folder.Parent = workspace
	for _, old in ipairs(folder:GetChildren()) do old:Destroy() end -- leftovers from an earlier load
	pivot = Instance.new('Part'); pivot.Name = 'Pivot'; pivot.Anchored = true; pivot.CanCollide = false; pivot.CanQuery = false; pivot.CanTouch = false
	pivot.Transparency = 1; pivot.Size = Vector3.one * 0.2; pivot.Parent = folder
	local function trail(y0, y1, life, col, tr0)
		local a0 = Instance.new('Attachment'); a0.Position = Vector3.new(0, y0, 0); a0.Parent = pivot
		local a1 = Instance.new('Attachment'); a1.Position = Vector3.new(0, y1, 0); a1.Parent = pivot
		local t = Instance.new('Trail'); t.Attachment0 = a0; t.Attachment1 = a1; t.Lifetime = life; t.LightEmission = 1; t.LightInfluence = 0
		t.Color = col; t.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, tr0), NumberSequenceKeypoint.new(1, 1) })
		t.MinLength = 0; t.Parent = pivot
		return t
	end
	tipTrail = trail(9.3, 10.7, 0.3, ColorSequence.new(C(255, 255, 255), C(140, 120, 255)), 0.35)
	throwTrail = trail(1.9, 10.6, 0.22, ColorSequence.new({ ColorSequenceKeypoint.new(0, C(255, 255, 255)), ColorSequenceKeypoint.new(0.4, C(220, 110, 255)), ColorSequenceKeypoint.new(1, C(70, 180, 255)) }), 0.1)
	throwTrail.Enabled = false
	return pivot
end
local function release()
	local h, parts = weaponParts()
	if h then for _, p in ipairs(parts) do local w = p:FindFirstChildOfClass('Weld'); if w and w.Part0 ~= h then w.Part0 = h end end end
	local f = workspace:FindFirstChild('MFOrreryOrbit'); if f then f:Destroy() end
	pivot = nil
	O.mode = 'orbit'; O.cur = nil
	if S.designHold['Celestial Orrery'] == 'orbit' then S.designHold['Celestial Orrery'] = 'orrery' end
end

local center, lastScan, cached, cachedH = nil, 0, {}, nil
local function orbitFrame(t)
	local th = ORBIT.ang
	local p = center + ORBIT.tilt:VectorToWorldSpace(Vector3.new(math.cos(th) * ORBIT.R, 0, math.sin(th) * ORBIT.R)) + Vector3.new(0, math.sin(t * 1.3) * 0.4, 0)
	return CFrame.new(p) * ORBIT.rot
end
if G.MFOrbitConn then G.MFOrbitConn:Disconnect() end
G.MFOrbitConn = RunService.RenderStepped:Connect(function(dt)
	local ch = lp.Character
	local root = ch and ch:FindFirstChild('HumanoidRootPart')
	local on = G.MeshForgeDesign == DESIGN and G.MFOrreryOrbit and root ~= nil
	if not on then
		if pivot then release() end
		center = nil
		return
	end
	local now = os.clock()
	if now - lastScan > 0.4 then lastScan = now; cachedH, cached = weaponParts() end
	if #cached == 0 then return end -- the design is still building
	ensurePivot()
	S.designHold['Celestial Orrery'] = 'orbit'
	for _, p in ipairs(cached) do
		local w = p:FindFirstChildOfClass('Weld')
		if w and w.Part0 ~= pivot then w.Part0 = pivot end
	end
	-- the hand swing trail from MeshForge_Swings would streak from an empty hand
	if cachedH then for _, d in ipairs(cachedH:GetChildren()) do if d:IsA('Trail') and d.Enabled then d.Enabled = false end end end
	wanderOrbit(dt, now)
	if not G.MFOrreryUltimate and now - lastSwingAt > 5 and planetsLeft() > 0 and G.MFOrreryAura then
		local used = false
		for _, pp in ipairs(G.MFOrreryAura.planets) do if pp.out then used = true break end end
		if used then restoreAura(G.MFOrreryAura) end
	end
	local target = root.Position + Vector3.new(0, ORBIT.height, 0)
	center = center and center:Lerp(target, 1 - math.exp(-dt * 10)) or target
	local F
	local m = O.mode
	local el = now - (O.t0 or now)
	if m == 'recall' then
		local s = math.min(1, el / (0.13 * (O.k or 1)))
		F = O.from:Lerp(O.launch, ease(s))
		if s >= 1 then
			O.mode = 'fly'; O.t0 = now
			throwTrail.Enabled = true
			pcall(cosmicSlash, root)
			sparkle(O.launch.Position, ColorSequence.new(Color3.new(1, 1, 1), C(180, 140, 255)), 20, NumberRange.new(4, 9), 0.3)
		end
	elseif m == 'fly' then
		local s = math.min(1, el / (0.2 * (O.k or 1)))
		local pos = O.launch.Position:Lerp(O.hitPos, ease(s))
		F = bladeFrame(pos, O.dir, s * math.pi * 5)
		if s >= 1 then
			O.mode = 'hit'; O.t0 = now; O.hitUntil = now + 0.24 * (O.k or 1)
			pcall(impact, O.hitPos + O.dir * (10.7 - CY), O.dir)
		end
	elseif m == 'hit' then
		local wob = math.max(0, 1 - el / 0.25)
		F = bladeFrame(O.hitPos + O.dir * math.sin(el * 60) * 0.12 * wob, O.dir, math.pi * 5 + math.sin(el * 40) * 0.15 * wob)
		if O.again then
			O.again = false
			pcall(impact, O.hitPos + O.dir * (10.7 - CY), O.dir)
		end
		if now >= O.hitUntil then O.mode = 'return'; O.t0 = now; O.from = F end
	elseif m == 'sweepIn' then
		local s = math.min(1, el / 0.12)
		F = O.from:Lerp(O.sweepStart, ease(s))
		if s >= 1 then
			O.mode = 'sweep'; O.t0 = now
			throwTrail.Enabled = true
			pcall(cosmicSlashAt, root.Position + Vector3.new(0, 1.3, 0), root.CFrame.LookVector, 1.6)
			shake(0.2, 6)
		end
	elseif m == 'sweep' then
		-- the sword swings round in front of you, tip outward, like a giant blade swung by the orbit itself
		local s = math.min(1, el / 0.3)
		local e = easeIO(s)
		local a = O.a0 + (O.a1 - O.a0) * e
		local dir = (O.sweepBase * CFrame.Angles(0, a, 0)).LookVector + Vector3.new(0, -0.08, 0)
		F = bladeFrame(root.Position + Vector3.new(0, 1.3, 0) + dir.Unit * (CY + 1.8), dir, O.roll)
		if not O.sparked and s > 0.5 then
			O.sparked = true
			sparkle(F.Position + dir.Unit * (10.7 - CY), ColorSequence.new(Color3.new(1, 1, 1), C(170, 140, 255)), 30, NumberRange.new(6, 14), 0.3)
		end
		if s >= 1 then O.mode = 'return'; O.t0 = now; O.from = F end
	elseif m == 'return' then
		local s = math.min(1, el / (0.5 * (O.k or 1)))
		local goal = orbitFrame(now)
		local e = easeIO(s)
		local ctrl = O.from.Position + Vector3.new(0, 5, 0) + (goal.Position - O.from.Position) * 0.3
		local pos = O.from.Position:Lerp(ctrl, e):Lerp(ctrl:Lerp(goal.Position, e), e)
		F = O.from:Lerp(goal, e) - O.from:Lerp(goal, e).Position + pos
		if s > 0.6 then throwTrail.Enabled = false end
		if s >= 1 then O.mode = 'orbit' end
	end
	-- a strike that came in while the sword was busy goes off as soon as it is free
	if O.queued and (O.mode == 'return' or O.mode == 'orbit') then
		local qr = O.queued; O.queued = nil
		O.cur = F
		pcall(S.orreryThrow, qr, true)
		return
	end
	if not F then F = orbitFrame(now) end
	O.cur = F
	pivot.CFrame = F * CFrame.new(0, -CY, 0)
end)
local lastThrow, combo, lastCombo, sweepSide = 0, 0, 0, 1
-- combo: a random string of up to 6 attacks, picked from a lunge, a sweep, or a burst of 1-5
-- quick stabs. A new random combo starts when one runs out or after a short pause.
local rng = Random.new()
local seq, seqI, stabI = {}, 0, 0
local function buildCombo()
	local out, total = {}, rng:NextInteger(3, 6)
	local last
	while #out < total do
		local pick = ({ 'lunge', 'sweep', 'quick' })[rng:NextInteger(1, 3)]
		if pick == last and pick ~= 'lunge' then pick = 'lunge' end -- no sweep-sweep or burst-burst
		if pick == 'quick' then
			for _ = 1, math.min(rng:NextInteger(1, 5), total - #out) do out[#out + 1] = 'quick' end
		else
			out[#out + 1] = pick
		end
		last = pick
	end
	return out
end
S.orreryCombo = function() return seq, seqI end -- for testing
local function throw(root, fromQueue)
	local now = os.clock()
	if not fromQueue and now - lastThrow < 0.12 then return end
	lastThrow = now
	lastSwingAt = now
	local busy = O.mode == 'recall' or O.mode == 'fly' or O.mode == 'sweepIn' or O.mode == 'sweep'
	if busy or O.mode == 'hit' then O.queued = root return end
	if now - lastCombo > 1.6 or seqI >= #seq then seq = buildCombo(); seqI = 0 end
	lastCombo = now
	combo += 1
	seqI += 1
	local kind = seq[seqI]
	if kind == 'quick' then stabI += 1 else stabI = 0 end
	O.k = kind == 'quick' and 0.55 or 1
	-- planets: each one can be thrown once; when the aura is empty the next strike is the ultimate
	if G.MFOrreryUltimate then return end
	if now >= smashCD then
		local left = planetsLeft()
		if left == 0 then
			if ultimate(root) then smashCD = now + 6 end
		elseif left > 0 and math.random() < 0.35 then
			if planetSmash(root) then smashCD = now + 2 end
		end
	end
	if kind == 'sweep' then
		sweepSide = -sweepSide
		local look = root.CFrame.LookVector
		O.sweepBase = CFrame.lookAt(Vector3.zero, Vector3.new(look.X, 0, look.Z))
		O.a0, O.a1 = math.rad(110) * sweepSide, math.rad(-110) * sweepSide
		O.roll = math.rad(90)
		local dir = (O.sweepBase * CFrame.Angles(0, O.a0, 0)).LookVector + Vector3.new(0, -0.08, 0)
		O.sweepStart = bladeFrame(root.Position + Vector3.new(0, 1.3, 0) + dir.Unit * (CY + 1.8), dir, O.roll)
		O.from = O.cur or O.sweepStart
		O.sparked = false
		O.mode = 'sweepIn'; O.t0 = now
		gesture('sweep', { a0 = O.a0, a1 = O.a1 })
		return
	end
	local look = root.CFrame.LookVector
	if kind == 'quick' then
		local off = ({ -0.18, 0.18, 0 })[((stabI - 1) % 3) + 1]
		look = (CFrame.Angles(0, off, 0) * CFrame.lookAt(Vector3.zero, look)).LookVector
	end
	local dir = (look - Vector3.new(0, 0.06, 0)).Unit
	local launchPos = root.Position + root.CFrame.RightVector * 1.2 + Vector3.new(0, 1.7, 0) + look * (CY - 2)
	O.dir = dir
	O.launch = bladeFrame(launchPos, dir, 0)
	O.hitPos = launchPos + dir * REACH
	O.from = O.cur or O.launch
	O.mode = 'recall'; O.t0 = now
	gesture(kind == 'quick' and 'quick' or 'lunge')
end
S.orreryThrow = throw

local EV = S.events
S._orreryOrig = S._orreryOrig or { slash = EV.slash, thrust = EV.thrust }
local function orbiting() return G.MeshForgeDesign == DESIGN and G.MFOrreryOrbit and pivot ~= nil end
EV.slash = function(root)
	if orbiting() then return pcall(throw, root) end
	if G.MeshForgeDesign == DESIGN then
		local ok, err = pcall(cosmicSlash, root)
		if not ok then warn('[MeshForge] cosmic slash: ' .. tostring(err)) end
		return
	end
	return S._orreryOrig.slash(root)
end
EV.thrust = function(root)
	if orbiting() then return pcall(throw, root) end
	if G.MeshForgeDesign == DESIGN then
		pcall(comet, root)
		pcall(cosmicSlash, root)
		return
	end
	if S._orreryOrig.thrust then return S._orreryOrig.thrust(root) end
end
-- while the sword orbits, it attacks on its own: your character plays no swing at all
S.orreryOrbiting = orbiting
S.orreryStrike = function()
	if not orbiting() then return false end
	local ch = game:GetService('Players').LocalPlayer.Character
	local root = ch and ch:FindFirstChild('HumanoidRootPart')
	if root then pcall(throw, root) end
	return true
end
S.orrerySlash = cosmicSlash -- for testing
print('[MeshForge] Celestial Orrery aura, orbiting sword + cosmic slash ready')
return true
