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
	-- planet speed wanders: every few seconds a new random multiplier (sometimes reversed), eased in
	local PS = G.MFOrreryPlanetSpeed or { mul = 1, from = 1, goal = 1, t0 = 0, dur = 1, nextAt = 0 }
	G.MFOrreryPlanetSpeed = PS
	local nowP = os.clock()
	if nowP >= PS.nextAt then
		PS.from = PS.mul; PS.goal = (math.random() < 0.25 and -1 or 1) * (0.25 + math.random() * 2.75)
		PS.t0 = nowP; PS.dur = 1.5 + math.random() * 1.5; PS.nextAt = nowP + PS.dur + 2 + math.random() * 4
	end
	do local e = math.clamp((nowP - PS.t0) / PS.dur, 0, 1); e = e * e * (3 - 2 * e); PS.mul = PS.from + (PS.goal - PS.from) * e end
	for _, p in ipairs(aura.planets) do
		p.acc = (p.acc or (t * p.pl.speed)) + p.pl.speed * PS.mul * dt
		local ang = p.acc + p.phase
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
-- ULT_LITE: on while an ultimate plays; the per-hit FX (craters, rocks, sparkles, rings) are trimmed so
-- dozens of impacts in a few seconds do not tank the frame rate. The finale slam turns it off for full detail.
local ULT_LITE = false
-- sound effects: the game's own skill sounds (always loadable). G.MFOrrerySfx = false mutes, G.MFOrrerySfxVolume scales.
local SFX = {
	launch = { 91007221371504, 0.6 }, soar = { 5113213873, 0.5 }, portal = { 9117389195, 0.35 },
	boom = { 9114362943, 0.45 }, bigBoom = { 134825578212679, 0.9 }, judgement = { 123410783666130, 0.8 },
	holeEnergy = { 6878476054, 0.7 }, holeOpen = { 72594294649022, 0.9 }, shatter = { 9125635297, 0.35 },
	swoosh = { 1192402877, 0.6 }, bang = { 120714138513879, 1.0 }, spear = { 134109300978408, 0.8 },
	roarLev = { 9069546509, 0.8 }, roarDragon = { 511715134, 0.8 }, eyeLaser = { 9126069873, 0.6 }, laserSinister = { 1841352043, 0.7 },
	laserCue = { 117166473587029, 0.8 }, shadowBeam = { 9114314266, 0.6 }, beamBlast = { 1836245851, 0.7 }, lightning = { 9120985853, 0.6 },
	crimson = { 379557765, 0.7 },
	guardActivate = { 72730271950581, 0.8 }, orbStart = { 134450140425012, 0.8 }, rubShoot = { 137510557013265, 0.9 },
	rubBeam = { 126321934365548, 0.8 }, redElectric = { 86261914368076, 0.6 }, discHit = { 90789171931196, 0.5 },
	crackSkill = { 159218913, 1.0 }, nuke = { 132218659554859, 1.0 }, riftBlast = { 114554896083794, 0.9 }, flameBlast = { 138948055097789, 0.9 },
	chargeUp = { 9125974386, 0.9 }, orbEnergy = { 131589952776019, 0.8 }, windRush = { 126941244422484, 0.8 },
	burnLoop = { 101541820780066, 0.9 }, spray = { 9120620637, 0.7 }, elecLoop = { 5509750509, 0.7 },
}
local sfxLast = {}
local function sfx(name, vol, pitch, minGap)
	if G.MFOrrerySfx == false then return end
	local def = SFX[name]; if not def then return end
	local now = os.clock()
	if now - (sfxLast[name] or 0) < (minGap or 0.08) then return end
	sfxLast[name] = now
	local snd = Instance.new('Sound')
	snd.SoundId = 'rbxassetid://' .. def[1]
	snd.Volume = def[2] * (vol or 1) * (tonumber(G.MFOrrerySfxVolume) or 1)
	snd.PlaybackSpeed = pitch or 1
	snd.Parent = game:GetService('SoundService')
	snd:Play()
	snd.Ended:Connect(function() snd:Destroy() end)
	Debris:AddItem(snd, 15)
	return snd
end
S.orrerySfx = sfx
-- a sound bent into something new: distortion / echo / reverb, a pitch slide, a fade-out
local function sfxFx(name, vol, pitch, o)
	local snd = sfx(name, vol, pitch, 0)
	if not snd then return end
	o = o or {}
	if o.distort then local e = Instance.new('DistortionSoundEffect'); e.Level = o.distort; e.Parent = snd end
	if o.echo then local e = Instance.new('EchoSoundEffect'); e.Delay = o.echo; e.Feedback = 0.45; e.WetLevel = -4; e.Parent = snd end
	if o.reverb then local e = Instance.new('ReverbSoundEffect'); e.DecayTime = o.reverb; e.WetLevel = 0; e.Parent = snd end
	if o.slide then TweenService:Create(snd, TweenInfo.new(o.slideT or 1, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { PlaybackSpeed = o.slide }):Play() end
	if o.fadeAfter then task.delay(o.fadeAfter, function() if snd.Parent then TweenService:Create(snd, TweenInfo.new(o.fadeT or 0.4), { Volume = 0 }):Play() end end) end
	return snd
end
local function sparkle(pos, colors, n, speed, size)
	if ULT_LITE then n = math.ceil(n * 0.45) end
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
	return axis.Unit * ORNG:NextNumber(0.8, 7)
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
			speed = ORNG:NextNumber(0.3, 2.4) * dirSign,
			w = randomSpin(),
			-- tilt drifts a limited amount from where it is, never a big jump
			tx = math.clamp(cur.tx + ORNG:NextNumber(-18, 18), -32, 32),
			tz = math.clamp(cur.tz + ORNG:NextNumber(-18, 18), -32, 32),
		}
		oT0 = now
		oDur = ORNG:NextNumber(1.4, 3)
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
	local n = ULT_LITE and 5 or SR:NextInteger(10, 16)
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
	for i = 1, ULT_LITE and 3 or SR:NextInteger(6, 10) do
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
	em.SpreadAngle = Vector2.new(25, 25); em.Rate = ULT_LITE and 10 or 30; em.Shape = Enum.ParticleEmitterShape.Box; em.EmissionDirection = Enum.NormalId.Top
	em.Parent = src
	local smoke = Instance.new('ParticleEmitter')
	smoke.Texture = 'rbxasset://textures/particles/smoke_main.dds'; smoke.Color = ColorSequence.new(C(70, 60, 75), C(40, 35, 45))
	smoke.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 1) })
	smoke.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size * 0.4), NumberSequenceKeypoint.new(1, size * 1.2) })
	smoke.Speed = NumberRange.new(1, 3); smoke.Lifetime = NumberRange.new(1.5, 2.5); smoke.Rate = 6; smoke.RotSpeed = NumberRange.new(-30, 30)
	smoke.Shape = Enum.ParticleEmitterShape.Box; smoke.EmissionDirection = Enum.NormalId.Top
	if not ULT_LITE then smoke.Parent = src end
	task.delay(life * 0.6, function() em.Enabled = false; smoke.Enabled = false end)
	Debris:AddItem(src, life + 2.5)
end

-- impact styles: each slam picks one at random, on top of the crater and the shared base hit
local IMPACTS = {}
IMPACTS.shockwave = function(pos, col, size)
	for i, c in ipairs(ULT_LITE and { Color3.new(1, 1, 1), col } or { Color3.new(1, 1, 1), col, C(150, 110, 255), col }) do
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
	local style = ULT_LITE and ({ 'shockwave', 'pillar', 'nova' })[SR:NextInteger(1, 3)] or IMPACT_NAMES[SR:NextInteger(1, #IMPACT_NAMES)]
	-- flash (lights are expensive: skipped for the many hits inside an ultimate)
	if not ULT_LITE then
		local flash = fxPart({ Transparency = 1, Size = Vector3.one * 0.2, CFrame = CFrame.new(pos + Vector3.new(0, 3, 0)) })
		local l = Instance.new('PointLight'); l.Color = col; l.Range = 50; l.Brightness = 10; l.Parent = flash
		TweenService:Create(l, TweenInfo.new(0.9), { Brightness = 0 }):Play()
		Debris:AddItem(flash, 1)
	end
	-- rock chunks thrown up, biased the way the planet was travelling
	for _ = 1, ULT_LITE and 5 or SR:NextInteger(10, 18) do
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
	if not ULT_LITE then sparkle(pos + Vector3.new(0, 0.5, 0), ColorSequence.new(C(200, 180, 160), C(120, 100, 90)), 40, NumberRange.new(4, 10), 1) end
	sfx('boom', ULT_LITE and 0.7 or 0.5, SR:NextNumber(0.9, 1.15), 0.18)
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
local function ultConjunction(root)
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
	local pinned = typeof(G.SB2DivePinPos) == 'Vector3' or G.SB2CombatAnchorHolding == true or G.SB2AutoFloorDodgeOn == true or G.MFOrreryAllAtOnce == true -- auto dodge on: never lift you, or it reads the ult as a fling and dodges
	local UP = pinned and 0 or 24
	local skyPos = ground + Vector3.new(0, hipOff + UP, 0)
	task.spawn(function()
		local ok, err = pcall(function()
			-- 1) launch: burst off the ground
			ULT_LITE = true
			sfx('launch'); sfx('soar', 1, 1.1)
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
			sfx('portal', 1, 0.9)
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
			ULT_LITE = false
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
			sfx('judgement'); sfx('bigBoom', 1, 0.85)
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
		ULT_LITE = false
		if not ok then warn('[MeshForge] orrery ultimate: ' .. tostring(err)) end
		if not pinned then pcall(function() root.AssemblyLinearVelocity = Vector3.zero end) end
		Debris:AddItem(cc, 1.5)
		-- the solar system comes back
		task.wait(1.6)
		if G.MFOrreryAura then restoreAura(G.MFOrreryAura) end
		ultimateOn = false
		G.MFOrreryUltimate = false
	end)
	return true
end

-- ---------- ULTIMATE II: Event Horizon -> Big Bang ----------
-- the world goes dark, you float up while a black hole tears open in front of you with a blazing
-- accretion disk; starlight streams into it, every planet is dragged in on a death spiral and swallowed,
-- it collapses to a point... a beat of silence... then the universe is reborn: a big bang that floods
-- the screen, rings and light beams in every direction, a rain of newborn stars cratering the ground
-- all around you, and you slam down through the middle of it
local function ultBigBang(root)
	local aura = G.MFOrreryAura
	local ch = lp.Character
	local hum = ch and ch:FindFirstChildOfClass('Humanoid')
	if ultimateOn or not (aura and root and hum) then return false end
	ultimateOn = true
	G.MFOrreryUltimate = true
	local Lighting = game:GetService('Lighting')
	local cc = Instance.new('ColorCorrectionEffect'); cc.Name = 'MFBigBang'; cc.Parent = Lighting
	TweenService:Create(cc, TweenInfo.new(0.9), { TintColor = C(130, 100, 210), Brightness = -0.28, Contrast = 0.45, Saturation = -0.25 }):Play()
	local ground = groundBelow(root.Position) or (root.Position - Vector3.new(0, 3, 0))
	local hipOff = root.Position.Y - ground.Y
	local startCF = root.CFrame
	local facing = startCF - startCF.Position
	local look = Vector3.new(startCF.LookVector.X, 0, startCF.LookVector.Z)
	look = look.Magnitude > 0.01 and look.Unit or Vector3.zAxis
	local pinned = typeof(G.SB2DivePinPos) == 'Vector3' or G.SB2CombatAnchorHolding == true or G.SB2AutoFloorDodgeOn == true or G.MFOrreryAllAtOnce == true -- auto dodge on: never lift you, or it reads the ult as a fling and dodges
	local UP = pinned and 0 or 28
	local skyPos = ground + Vector3.new(0, hipOff + UP, 0)
	local holeC = skyPos + Vector3.new(0, pinned and 16 or 9, 0) + look * 20
	local made, conns = {}, {}
	local function keep(p) made[#made + 1] = p; return p end
	local function hold(cf)
		if pinned then return end
		root.AssemblyLinearVelocity = Vector3.zero
		root.AssemblyAngularVelocity = Vector3.zero
		root.CFrame = cf
	end
	task.spawn(function()
		local ok, err = pcall(function()
			-- 1) a slow, spinning float up into the dark
			gesture('ultUp', { hold = 5.2 })
			ULT_LITE = true
			sfx('holeEnergy'); sfx('soar', 0.8, 0.8)
			sparkle(ground + Vector3.new(0, 0.5, 0), ColorSequence.new(C(200, 180, 255), C(60, 30, 140)), 50, NumberRange.new(3, 9), 0.6)
			IMPACTS.shockwave(ground, C(120, 80, 255), 2)
			local t0 = os.clock()
			local from = root.Position
			while true do
				local e = math.min(1, (os.clock() - t0) / 1.0)
				local ee = easeIO(e)
				hold(CFrame.new(from:Lerp(skyPos, ee)) * facing * CFrame.Angles(0, ee * math.pi * 4, 0))
				if e >= 1 then break end
				RunService.Heartbeat:Wait()
			end
			-- 2) the black hole tears open
			local hole = keep(fxPart({ Shape = Enum.PartType.Ball, Material = Enum.Material.SmoothPlastic, Color = Color3.new(0, 0, 0), Size = Vector3.one * 0.2, CFrame = CFrame.new(holeC) }))
			local lens = keep(fxPart({ Shape = Enum.PartType.Ball, Material = Enum.Material.Neon, Color = C(120, 70, 255), Transparency = 0.82, Size = Vector3.one * 0.3, CFrame = CFrame.new(holeC) }))
			local light = Instance.new('PointLight'); light.Color = C(255, 170, 90); light.Range = 60; light.Brightness = 0; light.Parent = lens
			local photon = keep(ringPart()); photon.Color = C(255, 245, 220); photon.Transparency = 0; photon.Parent = fx
			local DISK = {
				{ col = C(255, 250, 225), tilt = CFrame.Angles(math.rad(78), 0, math.rad(8)), r = 1.25, w = 2.5, spd = 5.5 },
				{ col = C(255, 180, 70), tilt = CFrame.Angles(math.rad(76), 0, math.rad(10)), r = 1.6, w = 4, spd = 4 },
				{ col = C(255, 90, 50), tilt = CFrame.Angles(math.rad(74), 0, math.rad(12)), r = 2.0, w = 5, spd = 2.8 },
				{ col = C(190, 70, 255), tilt = CFrame.Angles(math.rad(72), 0, math.rad(14)), r = 2.5, w = 3, spd = 1.9 },
			}
			for _, d in ipairs(DISK) do d.part = keep(ringPart()); d.part.Color = d.col; d.part.Transparency = 0.1; d.part.Parent = fx end
			local HR, scale, tStart = 7, 0, os.clock()
			local bs = ringT.Size
			local spawnAcc = 0
			conns[#conns + 1] = RunService.RenderStepped:Connect(function(dt)
				local t = os.clock() - tStart
				local r = HR * scale
				hole.Size = Vector3.one * math.max(0.05, r * 2); hole.CFrame = CFrame.new(holeC)
				lens.Size = Vector3.one * math.max(0.06, r * 3.1); lens.CFrame = CFrame.new(holeC)
				local cam = workspace.CurrentCamera
				photon.Size = Vector3.new(bs.X * r * 1.08, bs.Y * math.max(0.05, r * 0.6), bs.Z * r * 1.08)
				photon.CFrame = CFrame.lookAt(holeC, cam.CFrame.Position) * CFrame.Angles(math.rad(90), 0, 0)
				for _, d in ipairs(DISK) do
					d.part.Size = Vector3.new(bs.X * r * d.r, bs.Y * math.max(0.05, r * d.w * 0.25), bs.Z * r * d.r)
					d.part.CFrame = CFrame.new(holeC) * d.tilt * CFrame.Angles(0, t * d.spd, 0)
				end
				-- starlight streaming in from every direction
				if scale > 0.3 then
					spawnAcc += dt * 28
					while spawnAcc >= 1 do
						spawnAcc -= 1
						local dir = Vector3.new(SR:NextNumber(-1, 1), SR:NextNumber(-0.6, 1), SR:NextNumber(-1, 1)).Unit
						local p0 = holeC + dir * SR:NextNumber(35, 60)
						local len = SR:NextNumber(3, 7)
						local st = fxPart({ Material = Enum.Material.Neon, Color = (SR:NextNumber() < 0.5) and Color3.new(1, 1, 1) or C(180, 150, 255),
							Size = Vector3.new(0.12, 0.12, len), CFrame = CFrame.lookAt(p0, holeC) })
						TweenService:Create(st, TweenInfo.new(SR:NextNumber(0.45, 0.8), Enum.EasingStyle.Quad, Enum.EasingDirection.In),
							{ CFrame = CFrame.lookAt(holeC, holeC + (holeC - p0)), Size = Vector3.new(0.03, 0.03, len * 2.5), Transparency = 0.6 }):Play()
						Debris:AddItem(st, 0.85)
					end
				end
				if scale > 0.2 then
					local s = 0.12 * scale
					cam.CFrame = cam.CFrame * CFrame.new(SR:NextNumber(-s, s), SR:NextNumber(-s, s), 0)
				end
			end)
			sparkle(holeC, ColorSequence.new(Color3.new(1, 1, 1), C(140, 90, 255)), 70, NumberRange.new(10, 26), 0.6)
			sfx('holeOpen')
			local tg = os.clock()
			while true do
				local e = math.min(1, (os.clock() - tg) / 0.9)
				scale = 1 - (1 - e) ^ 4 + math.sin(e * math.pi) * 0.12
				light.Brightness = e * 8
				if e >= 1 then break end
				RunService.Heartbeat:Wait()
			end
			scale = 1
			-- 3) every planet is dragged in on a death spiral and swallowed
			restoreAura(aura)
			task.wait(0.05)
			local n = #aura.planets
			local doneCount = 0
			for i, p in ipairs(aura.planets) do
				p.out = true
				local saved = p.saved or {}; p.saved = saved
				for _, part in ipairs({ p.body, p.extra or false }) do
					if part and saved[part] == nil then saved[part] = part.Transparency; part.Transparency = 1 end
				end
				local big = p.body:Clone(); big.Transparency = saved[p.body] or 0; big.Parent = fx; keep(big)
				local col = M.lerpList(p.pl.col, 0.5)
				local a0 = Instance.new('Attachment'); a0.Position = Vector3.new(0, big.Size.Y * 0.4, 0); a0.Parent = big
				local a1 = Instance.new('Attachment'); a1.Position = Vector3.new(0, -big.Size.Y * 0.4, 0); a1.Parent = big
				local tr = Instance.new('Trail'); tr.Attachment0 = a0; tr.Attachment1 = a1; tr.Lifetime = 0.5; tr.LightEmission = 1
				tr.Color = ColorSequence.new(Color3.new(1, 1, 1), col); tr.Transparency = NumberSequence.new(0.1, 1); tr.Parent = big
				local GROW = SR:NextNumber(5, 8)
				local bodySize = p.body.Size
				local start = p.body.Position
				local plane = CFrame.Angles(math.rad(SR:NextNumber(-35, 35)), SR:NextNumber(0, math.pi * 2), math.rad(SR:NextNumber(-35, 35)))
				local ang0 = (i - 1) / n * math.pi * 2
				local delayT = (i - 1) * 0.16
				local T = 2.1
				task.spawn(function()
					task.wait(delayT)
					local ts = os.clock()
					while big.Parent do
						local e = math.min(1, (os.clock() - ts) / T)
						local rad = 26 * (1 - e) ^ 1.6 + HR * 0.55 * (1 - e)
						local ang = ang0 + 2.5 * e + 16 * e * e * e
						local orbitPos = holeC + plane:VectorToWorldSpace(Vector3.new(math.cos(ang) * rad, 0, math.sin(ang) * rad))
						local pos = e < 0.12 and start:Lerp(orbitPos, e / 0.12) or orbitPos
						-- spaghettified as it nears the horizon: stretched along its path, squeezed thin
						local g = GROW * (e < 0.85 and 1 or math.max(0.05, 1 - (e - 0.85) / 0.15))
						local stretch = 1 + e * e * 2.2
						big.Size = Vector3.new(bodySize.X * g * stretch, bodySize.Y * g / stretch, bodySize.Z * g / math.sqrt(stretch))
						big.CFrame = CFrame.lookAt(pos, holeC) * CFrame.Angles(0, math.rad(90), 0)
						if e >= 1 then break end
						RunService.RenderStepped:Wait()
					end
					sparkle(holeC, ColorSequence.new(Color3.new(1, 1, 1), col), 40, NumberRange.new(8, 20), 0.4)
					sfx('shatter', 1, SR:NextNumber(0.8, 1.2), 0.12)
					local r = ringPart(); r.Color = col; r.Transparency = 0.05; r.Parent = fx
					r.CFrame = CFrame.lookAt(holeC, workspace.CurrentCamera.CFrame.Position) * CFrame.Angles(math.rad(90), 0, 0); r.Size = ringT.Size * HR * 1.2
					TweenService:Create(r, TweenInfo.new(0.4, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Size = ringT.Size * HR * 3, Transparency = 1 }):Play()
					Debris:AddItem(r, 0.45)
					scale = scale + 0.06
					shake(0.4, 6)
					pcall(function() big:Destroy() end)
					doneCount += 1
				end)
			end
			local waitUntil = os.clock() + (n - 1) * 0.16 + 2.1 + 0.6
			while os.clock() < waitUntil and doneCount < n do
				local e = os.clock() - t0
				hold(CFrame.new(skyPos + Vector3.new(0, math.sin(e * 5) * 0.4, 0)) * CFrame.lookAt(Vector3.zero, look))
				RunService.Heartbeat:Wait()
			end
			-- 4) collapse to a point ... and a beat of total silence
			local s0 = scale
			local tc = os.clock()
			while true do
				local e = math.min(1, (os.clock() - tc) / 0.35)
				scale = s0 * (1 - e * e * e) + (e < 0.3 and math.sin(e / 0.3 * math.pi) * 0.25 or 0)
				if e >= 1 then break end
				RunService.Heartbeat:Wait()
			end
			sfx('swoosh', 1, 0.7)
			scale = 0
			light.Brightness = 0
			TweenService:Create(cc, TweenInfo.new(0.12), { Brightness = -0.6, Saturation = -1, Contrast = 0.8 }):Play()
			task.wait(0.35)
			sfx('bang'); sfx('spear', 0.9); sfx('bigBoom', 1, 0.7)
			-- 5) BIG BANG
			for _, c in ipairs(conns) do c:Disconnect() end; conns = {}
			for _, p in ipairs(made) do pcall(function() p:Destroy() end) end; made = {}
			cc.TintColor = Color3.new(1, 1, 1); cc.Brightness = 1.1; cc.Saturation = 0.7; cc.Contrast = 0.2
			TweenService:Create(cc, TweenInfo.new(1.6, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Brightness = 0.05, Saturation = 0.25, TintColor = C(240, 225, 255) }):Play()
			-- (huge see-through neon spheres cost a lot of fill; kept to 2 layers, smaller)
			for i, spec in ipairs({ { Color3.new(1, 1, 1), 0.05, 95, 0.8 }, { C(160, 100, 255), 0.45, 140, 1.3 } }) do
				local ball = fxPart({ Shape = Enum.PartType.Ball, Material = Enum.Material.Neon, Color = spec[1], Transparency = spec[2], Size = Vector3.one * 2, CFrame = CFrame.new(holeC) })
				TweenService:Create(ball, TweenInfo.new(spec[4], Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Size = Vector3.one * spec[3], Transparency = 1 }):Play()
				Debris:AddItem(ball, spec[4] + 0.1)
			end
			for i = 1, 6 do
				task.delay((i - 1) * 0.06, function()
					local r = ringPart(); r.Color = (i % 2 == 0) and C(170, 120, 255) or C(255, 235, 200); r.Transparency = 0; r.Parent = fx
					r.CFrame = CFrame.new(holeC) * CFrame.Angles(SR:NextNumber(0, math.pi), SR:NextNumber(0, math.pi), SR:NextNumber(0, math.pi))
					r.Size = ringT.Size * 2
					TweenService:Create(r, TweenInfo.new(1 + i * 0.1, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Size = Vector3.new(ringT.Size.X * 70, ringT.Size.Y * 8, ringT.Size.Z * 70), Transparency = 1 }):Play()
					Debris:AddItem(r, 1.7)
				end)
			end
			for i = 1, 10 do
				local dir = Vector3.new(SR:NextNumber(-1, 1), SR:NextNumber(-0.5, 1), SR:NextNumber(-1, 1)).Unit
				local w = SR:NextNumber(0.6, 1.6)
				local beam = fxPart({ Shape = Enum.PartType.Cylinder, Material = Enum.Material.Neon, Color = (i % 3 == 0) and C(190, 140, 255) or C(255, 245, 220), Transparency = 0.1,
					Size = Vector3.new(1, w, w), CFrame = CFrame.lookAt(holeC, holeC + dir) * CFrame.Angles(0, math.rad(90), 0) })
				local L = SR:NextNumber(60, 110)
				TweenService:Create(beam, TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
					{ Size = Vector3.new(L, w, w), CFrame = CFrame.lookAt(holeC + dir * L / 2, holeC + dir * L) * CFrame.Angles(0, math.rad(90), 0) }):Play()
				task.delay(0.3, function() if beam.Parent then fadeOut(beam, 0.7, { Size = Vector3.new(L, 0.05, 0.05) }) end end)
			end
			sparkle(holeC, ColorSequence.new(Color3.new(1, 1, 1), C(255, 200, 120)), 120, NumberRange.new(25, 60), 0.8)
			local flash = fxPart({ Transparency = 1, Size = Vector3.one * 0.2, CFrame = CFrame.new(holeC) })
			local fl = Instance.new('PointLight'); fl.Color = C(255, 240, 220); fl.Range = 60; fl.Brightness = 20; fl.Parent = flash
			TweenService:Create(fl, TweenInfo.new(2), { Brightness = 0 }):Play()
			Debris:AddItem(flash, 2.1)
			shake(3, 32)
			-- 6) a rain of newborn stars cratering the ground all around
			local STARS = 12
			for i = 1, STARS do
				task.delay(0.05 + i * 0.09, function()
					local a = SR:NextNumber(0, math.pi * 2)
					local rr = SR:NextNumber(7, 34)
					local aim = ground + Vector3.new(math.cos(a) * rr, 0, math.sin(a) * rr)
					local land = groundBelow(aim) or aim
					local col = ({ C(255, 240, 200), C(180, 140, 255), C(120, 200, 255), C(255, 150, 90) })[SR:NextInteger(1, 4)]
					local star = fxPart({ Shape = Enum.PartType.Ball, Material = Enum.Material.Neon, Color = col, Size = Vector3.one * SR:NextNumber(1.6, 3), CFrame = CFrame.new(holeC) })
					local s0a = Instance.new('Attachment'); s0a.Position = Vector3.new(0, 0.8, 0); s0a.Parent = star
					local s1a = Instance.new('Attachment'); s1a.Position = Vector3.new(0, -0.8, 0); s1a.Parent = star
					local tr = Instance.new('Trail'); tr.Attachment0 = s0a; tr.Attachment1 = s1a; tr.Lifetime = 0.35; tr.LightEmission = 1
					tr.Color = ColorSequence.new(Color3.new(1, 1, 1), col); tr.Transparency = NumberSequence.new(0, 1); tr.WidthScale = NumberSequence.new(1, 0); tr.Parent = star
					local peak = holeC:Lerp(land, 0.5) + Vector3.new(0, SR:NextNumber(10, 22), 0)
					local T = SR:NextNumber(0.55, 0.85)
					local ts = os.clock()
					while star.Parent do
						local e = math.min(1, (os.clock() - ts) / T)
						local pos = holeC:Lerp(peak, e):Lerp(peak:Lerp(land, e), e)
						star.CFrame = CFrame.new(pos)
						if e >= 1 then break end
						RunService.RenderStepped:Wait()
					end
					pcall(function() star:Destroy() end)
					if i % 4 == 0 then
						smashImpact(land, col, 4, Vector3.new(0, -1, 0), 0.5)
					else
						if i % 2 == 1 then crater(land, col, SR:NextNumber(2, 3.5)) end
						IMPACTS.shockwave(land, col, 1.6)
						sparkle(land + Vector3.new(0, 0.5, 0), ColorSequence.new(Color3.new(1, 1, 1), col), 24, NumberRange.new(6, 14), 0.4)
						sfx('boom', 0.55, SR:NextNumber(1.05, 1.3), 0.2)
						shake(0.3, 5)
					end
				end)
			end
			-- 7) you slam down through the middle of it
			task.wait(0.55)
			gesture('ultSlam')
			ULT_LITE = false
			local t1 = os.clock()
			local landPos = ground + Vector3.new(0, hipOff, 0)
			local fromP = pinned and landPos or skyPos
			while true do
				local e = math.min(1, (os.clock() - t1) / 0.22)
				hold(CFrame.new(fromP:Lerp(landPos, e * e)) * facing * CFrame.Angles(0, e * math.pi * 2, 0))
				if e >= 1 then break end
				RunService.Heartbeat:Wait()
			end
			hold(CFrame.new(landPos) * facing)
			sfx('judgement'); sfx('boom', 1, 0.8)
			IMPACTS.nova(ground, C(255, 230, 190), 11)
			IMPACTS.pillar(ground, C(180, 130, 255), 7)
			IMPACTS.spikes(ground, C(160, 120, 255), 8)
			crater(ground, C(210, 160, 255), 12)
			cosmicSlashAt(ground + Vector3.new(0, 1, 0), look, 3.5)
			cosmicSlashAt(ground + Vector3.new(0, 1, 0), -look, 3.5)
			shake(2.6, 28)
			task.wait(1.4)
		end)
		ULT_LITE = false
		if not ok then warn('[MeshForge] orrery ultimate II: ' .. tostring(err)) end
		for _, c in ipairs(conns) do pcall(function() c:Disconnect() end) end
		for _, p in ipairs(made) do pcall(function() p:Destroy() end) end
		if not pinned then pcall(function() root.AssemblyLinearVelocity = Vector3.zero end) end
		pcall(function() TweenService:Create(cc, TweenInfo.new(1), { Brightness = 0, TintColor = Color3.new(1, 1, 1), Contrast = 0, Saturation = 0 }):Play() end)
		Debris:AddItem(cc, 1.2)
		task.wait(0.8)
		if G.MFOrreryAura then restoreAura(G.MFOrreryAura) end
		ultimateOn = false
		G.MFOrreryUltimate = false
	end)
	return true
end

-- glowing cracks racing out across the ground in jagged lines
local function fissures(center, col, n, len, life)
	for i = 1, n do
		local a = i / n * math.pi * 2 + SR:NextNumber(-0.25, 0.25)
		local p = center
		local L = len * SR:NextNumber(0.7, 1.2)
		for s = 1, 3 do
			a += SR:NextNumber(-0.45, 0.45)
			local q = p + Vector3.new(math.cos(a), 0, math.sin(a)) * (L / 3)
			local w = 0.55 * (1 - (s - 1) / 3) + 0.12
			local segLen = (q - p).Magnitude
			local cr = fxPart({ Material = Enum.Material.Neon, Color = col, Transparency = 0.05, Size = Vector3.new(w, 0.08, 0.1),
				CFrame = CFrame.lookAt((p + q) / 2 + Vector3.new(0, 0.08, 0), q + Vector3.new(0, 0.08, 0)) })
			task.delay((s - 1) * 0.06, function() if cr.Parent then TweenService:Create(cr, TweenInfo.new(0.08), { Size = Vector3.new(w, 0.08, segLen) }):Play() end end)
			task.delay(life, function() if cr.Parent then fadeOut(cr, 0.8) end end)
			p = q
		end
	end
end

-- map-wide cracks: jagged glowing lines racing out across the ground up to `radius` studs, following the terrain,
-- getting wider with distance so they still read from far away, with a few side branches
local function worldCracks(center, col, n, radius, life)
	local SPEED = 420 -- studs per second they race outward
	local made = 0
	local function crack(p, a, dist, maxD, w0, depth)
		local lastY = p.Y
		while dist < maxD and made < 420 do
			a += SR:NextNumber(-0.35, 0.35)
			local step = 5 + dist * 0.11
			local q = p + Vector3.new(math.cos(a), 0, math.sin(a)) * step
			local g = groundBelow(Vector3.new(q.X, lastY, q.Z))
			q = g and Vector3.new(q.X, g.Y, q.Z) or Vector3.new(q.X, lastY, q.Z)
			lastY = q.Y
			local w = w0 + dist * 0.006
			local a1, b1 = p + Vector3.new(0, 0.1, 0), q + Vector3.new(0, 0.1, 0)
			local L = (b1 - a1).Magnitude
			local cr = fxPart({ Material = Enum.Material.Neon, Color = col, Transparency = 0.05, Size = Vector3.new(w, 0.1, 0.1), CFrame = CFrame.lookAt((a1 + b1) / 2, b1) })
			made += 1
			task.delay(dist / SPEED, function()
				if cr.Parent then TweenService:Create(cr, TweenInfo.new(step / SPEED), { Size = Vector3.new(w, 0.1, L) }):Play() end
			end)
			task.delay(life + dist / SPEED * 0.5, function() if cr.Parent then fadeOut(cr, 1.2, { Color = C(120, 20, 10) }) end end)
			if depth == 0 and SR:NextNumber() < 0.09 then
				task.spawn(crack, q, a + (SR:NextNumber() < 0.5 and -1 or 1) * SR:NextNumber(0.5, 1.1), dist, math.min(maxD, dist + SR:NextNumber(40, 140)), w0 * 0.6, 1)
			end
			p = q
			dist += step
		end
	end
	for i = 1, n do
		local a = i / n * math.pi * 2 + SR:NextNumber(-0.2, 0.2)
		task.spawn(crack, center, a, 2, radius * SR:NextNumber(0.75, 1), 0.7, 0)
	end
end

-- the effects kit, shared with MeshForge_OrreryScythe.lua
S.orreryKit = { sfx = sfx, sfxFx = sfxFx, sparkle = sparkle, shake = shake, fxPart = fxPart, fadeOut = fadeOut, groundBelow = groundBelow,
	crater = crater, IMPACTS = IMPACTS, smashImpact = smashImpact, ringPart = ringPart, planetPart = planetPart, cosmicSlashAt = cosmicSlashAt,
	crescent = crescent, meshOf = meshOf, gesture = gesture, fissures = fissures, worldCracks = worldCracks, fx = fx, PCOLS = PCOLS,
	setLite = function(v) ULT_LITE = v and true or false end }

-- ---------- ULTIMATE III (rare): Dying Sun ----------
-- the sky tears open with a scream and bleeds red, glowing fissures race across the ground and you are
-- wrenched into the air; a sun ignites overhead and the whole system is flung into orbit around it,
-- spinning faster and faster while it shrieks; the planets snap into a line, the sun fires a lance down
-- through all of them and carves a burning spiral around you, the planets bursting one by one; the sun
-- swells into a red giant, collapses... silence... and goes supernova while you come down like a meteor
local function ultDyingSun(root)
	local aura = G.MFOrreryAura
	local ch = lp.Character
	local hum = ch and ch:FindFirstChildOfClass('Humanoid')
	if ultimateOn or not (aura and root and hum) then return false end
	ultimateOn = true
	G.MFOrreryUltimate = true
	local Lighting = game:GetService('Lighting')
	local cc = Instance.new('ColorCorrectionEffect'); cc.Name = 'MFDyingSun'; cc.Parent = Lighting
	local ground = groundBelow(root.Position) or (root.Position - Vector3.new(0, 3, 0))
	local hipOff = root.Position.Y - ground.Y
	local startCF = root.CFrame
	local facing = startCF - startCF.Position
	local look = Vector3.new(startCF.LookVector.X, 0, startCF.LookVector.Z)
	look = look.Magnitude > 0.01 and look.Unit or Vector3.zAxis
	local pinned = typeof(G.SB2DivePinPos) == 'Vector3' or G.SB2CombatAnchorHolding == true or G.SB2AutoFloorDodgeOn == true or G.MFOrreryAllAtOnce == true -- auto dodge on: never lift you, or it reads the ult as a fling and dodges
	local UP = pinned and 0 or 30
	local skyPos = ground + Vector3.new(0, hipOff + UP, 0)
	local sunC = ground + Vector3.new(0, hipOff + (pinned and 34 or 52), 0) + look * 30
	local made, conns = {}, {}
	local function keep(p) made[#made + 1] = p; return p end
	local function hold(cf)
		if pinned then return end
		root.AssemblyLinearVelocity = Vector3.zero
		root.AssemblyAngularVelocity = Vector3.zero
		root.CFrame = cf
	end
	task.spawn(function()
		local ok, err = pcall(function()
			-- 1) the sky tears: colour drains to blood red, a scream rips through, you are wrenched upward
			ULT_LITE = true
			gesture('ultUp', { hold = 6.4 })
			TweenService:Create(cc, TweenInfo.new(0.25), { TintColor = C(255, 125, 110), Saturation = -0.7, Contrast = 0.7, Brightness = -0.15 }):Play()
			sfxFx('roarLev', 1, 1.85, { distort = 0.55, slide = 2.5, slideT = 1.1, echo = 0.12 }) -- the screech
			sfxFx('eyeLaser', 0.7, 2.3, { distort = 0.4, fadeAfter = 1.2 })
			sfxFx('roarDragon', 1, 0.5, { reverb = 3 }) -- and the deep groan under it
			fissures(ground, C(255, 70, 40), 10, 26, 5)
			-- ... and on across the whole map (G.MFDyingSunCrackRadius, max 500)
			worldCracks(ground, C(255, 70, 40), 14, math.clamp(tonumber(G.MFDyingSunCrackRadius) or 500, 30, 500), 6)
			sfxFx('crackSkill', 1, 0.7, { reverb = 2 }); sfxFx('shatter', 1, 0.55, { distort = 0.4 })
			IMPACTS.shockwave(ground, C(255, 90, 60), 3)
			shake(1.2, 18)
			local t0 = os.clock()
			local from = root.Position
			while true do
				local e = math.min(1, (os.clock() - t0) / 0.7)
				local ee = easeIO(e)
				hold(CFrame.new(from:Lerp(skyPos, ee)) * facing * CFrame.Angles(math.sin(e * 20) * 0.15 * (1 - e), ee * math.pi * 6, 0))
				if e >= 1 then break end
				RunService.Heartbeat:Wait()
			end
			-- 2) a sun ignites overhead
			local corona = keep(ringPart()); corona.Color = C(255, 205, 130); corona.Transparency = 0.15; corona.Parent = fx
			local bs = ringT.Size
			local sun = keep(fxPart({ Shape = Enum.PartType.Ball, Material = Enum.Material.Neon, Color = C(255, 245, 210), Size = Vector3.one * 0.2, CFrame = CFrame.new(sunC) }))
			local shell = keep(fxPart({ Shape = Enum.PartType.Ball, Material = Enum.Material.Neon, Color = C(255, 150, 50), Transparency = 0.6, Size = Vector3.one * 0.3, CFrame = CFrame.new(sunC) }))
			local sl = Instance.new('PointLight'); sl.Color = C(255, 190, 120); sl.Range = 60; sl.Brightness = 0; sl.Parent = sun
			local spikes = {}
			for i = 1, 8 do
				local dir = Vector3.new(SR:NextNumber(-1, 1), SR:NextNumber(-1, 1), SR:NextNumber(-1, 1)).Unit
				local sp = keep(fxPart({ Shape = Enum.PartType.Cylinder, Material = Enum.Material.Neon, Color = i % 2 == 0 and C(255, 230, 160) or C(255, 120, 50), Transparency = 0.2, Size = Vector3.new(0.1, 0.1, 0.1), CFrame = CFrame.new(sunC) }))
				spikes[i] = { part = sp, dir = dir }
			end
			local beamCore, beamOuter
			local sunR, spinMul, beamOn, shakeAmt = 0, 1, false, 0
			local STAR_R = 24 -- the laser draws a pentagram this big around you, first point straight ahead
			local beamEnd = groundBelow(ground + look * STAR_R) or (ground + look * STAR_R)
			local orb = {}
			local tS = os.clock()
			conns[#conns + 1] = RunService.RenderStepped:Connect(function(dt)
				local now = os.clock()
				local t = now - tS
				local cam = workspace.CurrentCamera
				local r = math.max(0.05, sunR * (1 + math.sin(t * 9) * 0.04))
				sun.Size = Vector3.one * r * 2; sun.CFrame = CFrame.new(sunC)
				shell.Size = Vector3.one * r * 2.5; shell.CFrame = CFrame.new(sunC)
				corona.Size = Vector3.new(bs.X * r * 1.5, bs.Y * math.max(0.05, r * 0.5), bs.Z * r * 1.5)
				corona.CFrame = CFrame.lookAt(sunC, cam.CFrame.Position) * CFrame.Angles(math.rad(90), 0, 0)
				local rot = CFrame.Angles(0, t * 1.3, 0) * CFrame.Angles(t * 0.4, 0, 0)
				for i, sp in ipairs(spikes) do
					local dir = rot:VectorToWorldSpace(sp.dir)
					local len = math.max(0.05, r * (1.2 + 0.6 * math.sin(t * 7 + i)))
					local w = math.max(0.05, r * 0.14)
					local pos = sunC + dir * (r * 0.7 + len / 2)
					sp.part.Size = Vector3.new(len, w, w)
					sp.part.CFrame = CFrame.lookAt(pos, pos + dir) * CFrame.Angles(0, math.rad(90), 0)
				end
				for _, o in ipairs(orb) do
					if o.big.Parent then
						o.ang += dt * o.spd * spinMul
						local orbitPos = sunC + o.plane:VectorToWorldSpace(Vector3.new(math.cos(o.ang) * o.R, 0, math.sin(o.ang) * o.R))
						local pos
						if o.lock then
							local e = math.min(1, (now - o.lock) / 0.25)
							pos = orbitPos:Lerp(sunC:Lerp(beamEnd, o.lineT), e * e)
						else
							local e = math.min(1, (now - o.t0) / 0.5)
							pos = e < 1 and o.start:Lerp(orbitPos, easeIO(e)) or orbitPos
						end
						o.big.Size = o.bodySize * o.GROW
						o.big.CFrame = CFrame.new(pos) * CFrame.Angles(t * 2, t * 3 + o.ang, 0)
						o.pos = pos
					end
				end
				if beamOn and beamCore then
					local len = (beamEnd - sunC).Magnitude
					local cf = CFrame.lookAt((sunC + beamEnd) / 2, beamEnd) * CFrame.Angles(0, math.rad(90), 0)
					local pul = 1 + math.sin(t * 40) * 0.12
					beamCore.Size = Vector3.new(len, 1.6 * pul, 1.6 * pul); beamCore.CFrame = cf
					beamOuter.Size = Vector3.new(len, 4.2 * pul, 4.2 * pul); beamOuter.CFrame = cf
				end
				if shakeAmt > 0 then cam.CFrame = cam.CFrame * CFrame.new(SR:NextNumber(-shakeAmt, shakeAmt), SR:NextNumber(-shakeAmt, shakeAmt), 0) end
			end)
			sfx('holeOpen', 1, 1.25); sfxFx('beamBlast', 0.6, 0.55, { reverb = 2, fadeAfter = 2.4, fadeT = 0.6 }) -- the sun roaring alight
			sparkle(sunC, ColorSequence.new(Color3.new(1, 1, 1), C(255, 170, 70)), 70, NumberRange.new(12, 30), 0.7)
			local tg = os.clock()
			while true do
				local e = math.min(1, (os.clock() - tg) / 0.8)
				sunR = 8 * (1 - (1 - e) ^ 4) + math.sin(e * math.pi) * 1.5
				sl.Brightness = e * 9
				local ee = os.clock() - t0
				hold(CFrame.new(skyPos + Vector3.new(0, math.sin(ee * 5) * 0.4, 0)) * CFrame.lookAt(Vector3.zero, look))
				if e >= 1 then break end
				RunService.Heartbeat:Wait()
			end
			sunR = 8
			TweenService:Create(cc, TweenInfo.new(0.5), { TintColor = C(255, 200, 150), Saturation = -0.2, Contrast = 0.45, Brightness = 0.05 }):Play()
			-- the whole system is flung into orbit around it, spinning faster and faster while it shrieks
			restoreAura(aura)
			task.wait(0.05)
			local n = #aura.planets
			for i, p in ipairs(aura.planets) do
				p.out = true
				local saved = p.saved or {}; p.saved = saved
				for _, part in ipairs({ p.body, p.extra or false }) do
					if part and saved[part] == nil then saved[part] = part.Transparency; part.Transparency = 1 end
				end
				local big = p.body:Clone(); big.Transparency = saved[p.body] or 0; big.Parent = fx; keep(big)
				for _, d in ipairs(big:GetChildren()) do if d:IsA('PointLight') then d:Destroy() end end
				local col = M.lerpList(p.pl.col, 0.5)
				local a0 = Instance.new('Attachment'); a0.Position = Vector3.new(0, big.Size.Y * 0.4, 0); a0.Parent = big
				local a1 = Instance.new('Attachment'); a1.Position = Vector3.new(0, -big.Size.Y * 0.4, 0); a1.Parent = big
				local tr = Instance.new('Trail'); tr.Attachment0 = a0; tr.Attachment1 = a1; tr.Lifetime = 0.4; tr.LightEmission = 1
				tr.Color = ColorSequence.new(Color3.new(1, 1, 1), col); tr.Transparency = NumberSequence.new(0.1, 1); tr.Parent = big
				orb[i] = { big = big, col = col, start = p.body.Position, bodySize = p.body.Size, GROW = SR:NextNumber(4, 6),
					R = 12 + i * 2.1, ang = (i - 1) / n * math.pi * 2, spd = 1.5 - i * 0.08, t0 = os.clock() + (i - 1) * 0.04,
					plane = CFrame.Angles(math.rad(SR:NextNumber(-25, 25)), 0, math.rad(SR:NextNumber(-25, 25))), lineT = 0.12 + (i - 1) / math.max(1, n - 1) * 0.7 }
			end
			sfx('portal', 1, 0.7)
			sfxFx('roarLev', 0.75, 1.4, { distort = 0.7, slide = 3, slideT = 1.7, fadeAfter = 1.5, fadeT = 0.3 }) -- rising shriek as they whip round
			sfxFx('laserCue', 0.9, 0.8, { echo = 0.1 })
			local tw = os.clock()
			while os.clock() - tw < 1.7 do
				local e = (os.clock() - tw) / 1.7
				spinMul = 1 + 7 * e * e
				shakeAmt = 0.05 + 0.12 * e
				local ee = os.clock() - t0
				hold(CFrame.new(skyPos + Vector3.new(0, math.sin(ee * 5) * 0.4, 0)) * CFrame.lookAt(Vector3.zero, look))
				RunService.Heartbeat:Wait()
			end
			-- 3) syzygy: the planets snap into a line between the sun and the ground
			sfx('lightning', 1, 0.75); sfxFx('crimson', 1, 0.8, { echo = 0.15 })
			-- the laser charging: a whine climbing to a scream
			sfxFx('guardActivate', 1, 0.7, { echo = 0.1 })
			sfxFx('orbStart', 1, 0.8, { slide = 2.4, slideT = 0.8, distort = 0.3 })
			sfxFx('laserCue', 0.8, 0.6, { slide = 2.6, slideT = 0.8, fadeAfter = 0.75, fadeT = 0.1 })
			for i, o in ipairs(orb) do
				task.delay((i - 1) * 0.04, function()
					o.lock = os.clock()
					task.delay(0.25, function()
						if not o.big.Parent or not o.pos then return end
						local r = ringPart(); r.Color = o.col; r.Transparency = 0.05; r.Parent = fx
						r.CFrame = CFrame.lookAt(o.pos, o.pos + (beamEnd - sunC)) * CFrame.Angles(math.rad(90), 0, 0); r.Size = ringT.Size * 2
						TweenService:Create(r, TweenInfo.new(0.4, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Size = ringT.Size * 9, Transparency = 1 }):Play()
						Debris:AddItem(r, 0.45)
					end)
				end)
			end
			spinMul = 0.2
			task.wait(0.55)
			-- 4) the solar lance: down through every planet, carving a burning spiral around you
			beamCore = keep(fxPart({ Shape = Enum.PartType.Cylinder, Material = Enum.Material.Neon, Color = C(255, 250, 235), Transparency = 0, Size = Vector3.one * 0.1, CFrame = CFrame.new(sunC) }))
			beamOuter = keep(fxPart({ Shape = Enum.PartType.Cylinder, Material = Enum.Material.Neon, Color = C(255, 110, 40), Transparency = 0.45, Size = Vector3.one * 0.1, CFrame = CFrame.new(sunC) }))
			beamOn = true
			shakeAmt = 0.22
			-- the laser: five beam sounds looped and stacked, warbling and climbing in pitch while it carves
			sfx('rubShoot', 1, 0.8); sfx('bang', 0.6, 1.4)
			local laserS = {
				{ sfxFx('rubBeam', 1, 0.9, { distort = 0.7 }), 0.9 },
				{ sfxFx('beamBlast', 1, 1.05, { distort = 0.5 }), 1.05 },
				{ sfxFx('redElectric', 0.9, 1.2, { distort = 0.5, echo = 0.08 }), 1.2 },
				{ sfxFx('laserSinister', 0.9, 0.8, { echo = 0.15 }), 0.8 },
				{ sfxFx('shadowBeam', 0.7, 0.6, { distort = 0.6 }), 0.6 },
			}
			for _, L in ipairs(laserS) do if L[1] then L[1].Looped = true; keep(L[1]) end end
			local a0 = math.atan2(look.Z, look.X)
			local SWEEP = 2.2
			-- star order 0 -> 2 -> 4 -> 1 -> 3 -> 0: five straight cuts, each burned into the ground as it goes
			local pts = {}
			for k = 0, 5 do
				local v = (k * 2) % 5
				local a = a0 + v / 5 * math.pi * 2
				pts[k + 1] = ground + Vector3.new(math.cos(a) * STAR_R, 0, math.sin(a) * STAR_R)
			end
			local burnSeg, burnPart = 0, nil
			local burnCol = C(255, 150, 60)
			local tl, nextHit, hitN, burst = os.clock(), 0, 0, 0
			while true do
				local el = os.clock() - tl
				local e = math.min(1, el / SWEEP)
				local sf = math.min(4.9999, e * 5)
				local seg = math.floor(sf)
				local u = easeIO(sf - seg)
				local aim = pts[seg + 1]:Lerp(pts[seg + 2], e >= 1 and 1 or u)
				beamEnd = groundBelow(aim) or aim
				if seg ~= burnSeg or not burnPart then
					-- a corner: a heavy hit, and a new burn line starts
					if burnPart then
						smashImpact(pts[seg + 1], C(255, 120, 50), 3.6, Vector3.new(0, -1, 0), 0.5)
						sfxFx('crimson', 0.8, SR:NextNumber(0.8, 1.1))
					end
					burnSeg = seg
					burnPart = fxPart({ Material = Enum.Material.Neon, Color = burnCol, Transparency = 0.05, Size = Vector3.new(0.9, 0.1, 0.1), CFrame = CFrame.new(pts[seg + 1] + Vector3.new(0, 0.12, 0)) })
					local bp = burnPart
					task.delay(4.5, function() if bp.Parent then fadeOut(bp, 1, { Color = C(255, 70, 30) }) end end)
				end
				do
					local a, b = pts[seg + 1], Vector3.new(aim.X, pts[seg + 1].Y, aim.Z)
					local L = math.max(0.1, (b - a).Magnitude)
					burnPart.Size = Vector3.new(0.9, 0.1, L)
					burnPart.CFrame = CFrame.lookAt((a + b) / 2 + Vector3.new(0, 0.12, 0), b + Vector3.new(0, 0.12, 0) + (L < 0.2 and Vector3.new(0.01, 0, 0) or Vector3.zero))
				end
				for k, L in ipairs(laserS) do
					local snd = L[1]
					if snd and snd.Parent then snd.PlaybackSpeed = L[2] * (1 + 0.6 * e * e) + math.sin(el * (22 + k * 5)) * 0.07 * L[2] end
				end
				if el >= nextHit then
					nextHit = el + 0.17
					hitN += 1
					sfx('discHit', 0.8, SR:NextNumber(0.7, 1.5), 0.1)
					local col = hitN % 2 == 0 and C(255, 120, 50) or C(255, 200, 120)
					if hitN % 3 == 0 then
						smashImpact(beamEnd, col, 3.2, Vector3.new(0, -1, 0), 0.35)
					else
						crater(beamEnd, col, SR:NextNumber(2.2, 3.2))
						IMPACTS.shockwave(beamEnd, col, 1.8)
						sfx('boom', 0.5, SR:NextNumber(1.05, 1.3), 0.15)
					end
				end
				-- the planets burst one by one as it carves
				while burst < n and e >= (burst + 1) / (n + 1) do
					burst += 1
					local o = orb[burst]
					if o and o.big.Parent then
						local pos = o.pos or o.big.Position
						IMPACTS.nova(pos, o.col, 2.4)
						sfx('shatter', 1, SR:NextNumber(0.8, 1.2), 0.05)
						if burst % 3 == 0 then sfxFx('roarDragon', 0.7, 1.7, { distort = 0.6, fadeAfter = 0.6 }) end
						pcall(function() o.big:Destroy() end)
					end
				end
				local ee = os.clock() - t0
				hold(CFrame.new(skyPos + Vector3.new(0, math.sin(ee * 5) * 0.4, 0)) * CFrame.lookAt(Vector3.zero, Vector3.new(beamEnd.X - skyPos.X, 0, beamEnd.Z - skyPos.Z).Unit))
				if e >= 1 then break end
				RunService.Heartbeat:Wait()
			end
			for _, o in ipairs(orb) do if o.big.Parent then pcall(function() o.big:Destroy() end) end end
			smashImpact(pts[6], C(255, 120, 50), 3.6, Vector3.new(0, -1, 0), 0.5)
			-- the star is closed: a burning circle flares up around it
			for i, col in ipairs({ C(255, 230, 180), C(255, 110, 40) }) do
				local ring = ringPart(); ring.Color = col; ring.Transparency = 0.05; ring.Parent = fx
				ring.CFrame = CFrame.new(ground + Vector3.new(0, 0.2 + i * 0.1, 0)); ring.Size = Vector3.new(ringT.Size.X * STAR_R * 0.6, ringT.Size.Y * 3, ringT.Size.Z * STAR_R * 0.6)
				TweenService:Create(ring, TweenInfo.new(0.25, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Size = Vector3.new(ringT.Size.X * STAR_R * (1 + i * 0.04), ringT.Size.Y * 4, ringT.Size.Z * STAR_R * (1 + i * 0.04)) }):Play()
				task.delay(1.6, function() if ring.Parent then fadeOut(ring, 1.2) end end)
			end
			sfx('judgement', 0.8, 1.2)
			beamOn = false
			-- the laser powers down: every layer dives in pitch and dies
			for _, L in ipairs(laserS) do
				local snd = L[1]
				if snd and snd.Parent then snd.Looped = false; TweenService:Create(snd, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Volume = 0, PlaybackSpeed = L[2] * 0.35 }):Play(); Debris:AddItem(snd, 0.4) end
			end
			sfx('rubShoot', 0.6, 0.5)
			fadeOut(beamCore, 0.25, { Size = Vector3.new(beamCore.Size.X, 0.05, 0.05) }); fadeOut(beamOuter, 0.25, { Size = Vector3.new(beamOuter.Size.X, 0.05, 0.05) })
			-- 5) the sun swells into a red giant ... and collapses
			sfxFx('roarLev', 1, 0.6, { reverb = 4, distort = 0.3 })
			shakeAmt = 0.12
			local tr0 = os.clock()
			while true do
				local e = math.min(1, (os.clock() - tr0) / 0.75)
				sunR = 8 + 8 * easeIO(e)
				sun.Color = C(255, 245, 210):Lerp(C(255, 80, 40), e)
				shell.Color = C(255, 150, 50):Lerp(C(190, 25, 20), e)
				sl.Color = C(255, 190, 120):Lerp(C(255, 60, 30), e)
				cc.TintColor = C(255, 200, 150):Lerp(C(255, 110, 90), e)
				local ee = os.clock() - t0
				hold(CFrame.new(skyPos + Vector3.new(0, math.sin(ee * 5) * 0.4, 0)) * CFrame.lookAt(Vector3.zero, look))
				if e >= 1 then break end
				RunService.Heartbeat:Wait()
			end
			sfx('swoosh', 1, 0.5)
			local tc = os.clock()
			while true do
				local e = math.min(1, (os.clock() - tc) / 0.3)
				sunR = 16 * (1 - e * e * e) + 0.2
				if e >= 1 then break end
				RunService.Heartbeat:Wait()
			end
			sunR = 0.25; sl.Brightness = 0; shakeAmt = 0
			sfxFx('eyeLaser', 0.5, 3, { fadeAfter = 0.3, fadeT = 0.1 }) -- a thin whine in the silence
			TweenService:Create(cc, TweenInfo.new(0.1), { Brightness = -0.65, Saturation = -1, Contrast = 0.9 }):Play()
			task.wait(0.4)
			-- 6) SUPERNOVA
			for _, c in ipairs(conns) do c:Disconnect() end; conns = {}
			for _, p in ipairs(made) do pcall(function() p:Destroy() end) end; made = {}
			sfx('bang'); sfx('bigBoom', 1, 0.6); sfx('lightning', 1, 0.7)
			sfxFx('roarDragon', 1, 1.25, { distort = 0.8, echo = 0.2 }) -- the death scream
			cc.TintColor = C(255, 235, 220); cc.Brightness = 1.1; cc.Saturation = 0.6; cc.Contrast = 0.25
			TweenService:Create(cc, TweenInfo.new(1.6, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Brightness = 0.05, Saturation = 0.3, TintColor = C(255, 220, 200) }):Play()
			for _, spec in ipairs({ { Color3.new(1, 1, 1), 0.05, 100, 0.8 }, { C(255, 90, 40), 0.45, 145, 1.3 } }) do
				local ball = fxPart({ Shape = Enum.PartType.Ball, Material = Enum.Material.Neon, Color = spec[1], Transparency = spec[2], Size = Vector3.one * 2, CFrame = CFrame.new(sunC) })
				TweenService:Create(ball, TweenInfo.new(spec[4], Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Size = Vector3.one * spec[3], Transparency = 1 }):Play()
				Debris:AddItem(ball, spec[4] + 0.1)
			end
			for i = 1, 6 do
				task.delay((i - 1) * 0.06, function()
					local r = ringPart(); r.Color = (i % 2 == 0) and C(255, 110, 50) or C(255, 235, 190); r.Transparency = 0; r.Parent = fx
					r.CFrame = CFrame.new(sunC) * CFrame.Angles(SR:NextNumber(0, math.pi), SR:NextNumber(0, math.pi), SR:NextNumber(0, math.pi))
					r.Size = ringT.Size * 2
					TweenService:Create(r, TweenInfo.new(1 + i * 0.1, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Size = Vector3.new(ringT.Size.X * 75, ringT.Size.Y * 8, ringT.Size.Z * 75), Transparency = 1 }):Play()
					Debris:AddItem(r, 1.7)
				end)
			end
			for i = 1, 10 do
				local dir = Vector3.new(SR:NextNumber(-1, 1), SR:NextNumber(-0.6, 1), SR:NextNumber(-1, 1)).Unit
				local w = SR:NextNumber(0.6, 1.6)
				local beam = fxPart({ Shape = Enum.PartType.Cylinder, Material = Enum.Material.Neon, Color = (i % 3 == 0) and C(255, 100, 50) or C(255, 240, 210), Transparency = 0.1,
					Size = Vector3.new(1, w, w), CFrame = CFrame.lookAt(sunC, sunC + dir) * CFrame.Angles(0, math.rad(90), 0) })
				local L = SR:NextNumber(60, 110)
				TweenService:Create(beam, TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
					{ Size = Vector3.new(L, w, w), CFrame = CFrame.lookAt(sunC + dir * L / 2, sunC + dir * L) * CFrame.Angles(0, math.rad(90), 0) }):Play()
				task.delay(0.3, function() if beam.Parent then fadeOut(beam, 0.7, { Size = Vector3.new(L, 0.05, 0.05) }) end end)
			end
			sparkle(sunC, ColorSequence.new(Color3.new(1, 1, 1), C(255, 140, 60)), 120, NumberRange.new(25, 60), 0.8)
			local flash = fxPart({ Transparency = 1, Size = Vector3.one * 0.2, CFrame = CFrame.new(sunC) })
			local fl = Instance.new('PointLight'); fl.Color = C(255, 200, 160); fl.Range = 60; fl.Brightness = 20; fl.Parent = flash
			TweenService:Create(fl, TweenInfo.new(2), { Brightness = 0 }):Play()
			Debris:AddItem(flash, 2.1)
			shake(3, 32)
			-- burning debris rains down all around
			for i = 1, 10 do
				task.delay(0.05 + i * 0.08, function()
					local a = SR:NextNumber(0, math.pi * 2)
					local rr = SR:NextNumber(8, 34)
					local aim = ground + Vector3.new(math.cos(a) * rr, 0, math.sin(a) * rr)
					local land = groundBelow(aim) or aim
					local col = ({ C(255, 230, 180), C(255, 140, 60), C(255, 80, 40), C(255, 190, 110) })[SR:NextInteger(1, 4)]
					local star = fxPart({ Shape = Enum.PartType.Ball, Material = Enum.Material.Neon, Color = col, Size = Vector3.one * SR:NextNumber(1.6, 3), CFrame = CFrame.new(sunC) })
					local s0a = Instance.new('Attachment'); s0a.Position = Vector3.new(0, 0.8, 0); s0a.Parent = star
					local s1a = Instance.new('Attachment'); s1a.Position = Vector3.new(0, -0.8, 0); s1a.Parent = star
					local tr = Instance.new('Trail'); tr.Attachment0 = s0a; tr.Attachment1 = s1a; tr.Lifetime = 0.35; tr.LightEmission = 1
					tr.Color = ColorSequence.new(Color3.new(1, 1, 1), col); tr.Transparency = NumberSequence.new(0, 1); tr.WidthScale = NumberSequence.new(1, 0); tr.Parent = star
					local peak = sunC:Lerp(land, 0.5) + Vector3.new(0, SR:NextNumber(8, 18), 0)
					local T = SR:NextNumber(0.5, 0.8)
					local ts = os.clock()
					while star.Parent do
						local e = math.min(1, (os.clock() - ts) / T)
						star.CFrame = CFrame.new(sunC:Lerp(peak, e):Lerp(peak:Lerp(land, e), e))
						if e >= 1 then break end
						RunService.RenderStepped:Wait()
					end
					pcall(function() star:Destroy() end)
					if i % 2 == 1 then crater(land, col, SR:NextNumber(2, 3.5)) end
					IMPACTS.shockwave(land, col, 1.6)
					sfx('boom', 0.55, SR:NextNumber(1.05, 1.3), 0.2)
				end)
			end
			-- 7) you come down like a meteor
			task.wait(0.5)
			gesture('ultSlam')
			ULT_LITE = false
			local ball = fxPart({ Shape = Enum.PartType.Ball, Material = Enum.Material.Neon, Color = C(255, 150, 70), Transparency = 0.35, Size = Vector3.one * 5, CFrame = root.CFrame })
			local b0 = Instance.new('Attachment'); b0.Position = Vector3.new(0, 2, 0); b0.Parent = ball
			local b1 = Instance.new('Attachment'); b1.Position = Vector3.new(0, -2, 0); b1.Parent = ball
			local btr = Instance.new('Trail'); btr.Attachment0 = b0; btr.Attachment1 = b1; btr.Lifetime = 0.4; btr.LightEmission = 1
			btr.Color = ColorSequence.new(C(255, 240, 200), C(255, 70, 30)); btr.Transparency = NumberSequence.new(0, 1); btr.Parent = ball
			sfx('soar', 1, 1.3)
			local t1 = os.clock()
			local landPos = ground + Vector3.new(0, hipOff, 0)
			local fromP = pinned and landPos or skyPos
			while true do
				local e = math.min(1, (os.clock() - t1) / 0.26)
				local pos = fromP:Lerp(landPos, e * e)
				hold(CFrame.new(pos) * facing * CFrame.Angles(0, e * math.pi * 3, 0))
				ball.CFrame = CFrame.new(root.Position)
				if e >= 1 then break end
				RunService.Heartbeat:Wait()
			end
			hold(CFrame.new(landPos) * facing)
			fadeOut(ball, 0.3, { Size = Vector3.one * 12 })
			-- the landing blast: nuke + rift explosion + fire burst + the usual booms, crushed and stretched
			sfx('judgement'); sfx('boom', 1, 0.7)
			sfxFx('nuke', 1, 0.75, { distort = 0.6, reverb = 3 })
			sfxFx('riftBlast', 1, 0.6, { distort = 0.5, echo = 0.18 })
			sfxFx('flameBlast', 1, 0.9, { reverb = 4, fadeAfter = 2.5, fadeT = 1 })
			sfxFx('bigBoom', 1, 0.45, { distort = 0.8 })
			sfxFx('bang', 1, 0.6, { echo = 0.25 })
			IMPACTS.nova(ground, C(255, 210, 160), 12)
			IMPACTS.pillar(ground, C(255, 90, 50), 8)
			IMPACTS.spikes(ground, C(255, 120, 70), 9)
			crater(ground, C(255, 110, 50), 14)
			fissures(ground, C(255, 170, 70), 12, 40, 3)
			for k = 0, 2 do
				local a = k / 3 * math.pi * 2
				cosmicSlashAt(ground + Vector3.new(0, 1, 0), (CFrame.Angles(0, a, 0) * CFrame.lookAt(Vector3.zero, look)).LookVector, 3.5)
			end
			for k = 1, 3 do
				task.delay(k * 0.25, function()
					IMPACTS.shockwave(ground, k % 2 == 0 and C(255, 220, 170) or C(255, 100, 50), 6 + k * 3)
					sfx('boom', 0.8, 0.8 - k * 0.08, 0.05)
					shake(1.2, 10)
				end)
			end
			shake(3.2, 34)
			task.wait(1.6)
		end)
		ULT_LITE = false
		if not ok then warn('[MeshForge] orrery ultimate III: ' .. tostring(err)) end
		for _, c in ipairs(conns) do pcall(function() c:Disconnect() end) end
		for _, p in ipairs(made) do pcall(function() p:Destroy() end) end
		if not pinned then pcall(function() root.AssemblyLinearVelocity = Vector3.zero end) end
		pcall(function() TweenService:Create(cc, TweenInfo.new(1), { Brightness = 0, TintColor = Color3.new(1, 1, 1), Contrast = 0, Saturation = 0 }):Play() end)
		Debris:AddItem(cc, 1.2)
		task.wait(0.8)
		if G.MFOrreryAura then restoreAura(G.MFOrreryAura) end
		ultimateOn = false
		G.MFOrreryUltimate = false
	end)
	return true
end

-- ---------- ULTIMATE IV: Colossus (the sword alone) ----------
-- the sword tears free and climbs into the sky, swelling to ten times its size while starlight pours into
-- it; it turns over, tip down, trembling over a glowing mark on the ground... then drops like a guillotine,
-- buries itself in the earth with a world-shaking slam, quivers, and shatters into light
local function ultColossus(root)
	local ch = lp.Character
	local hum = ch and ch:FindFirstChildOfClass('Humanoid')
	if ultimateOn or not (root and hum) then return false end
	local _, parts = weaponParts()
	if #parts == 0 then return false end
	local w0 = parts[1]:FindFirstChildOfClass('Weld')
	local ref = w0 and w0.Part0
	if not ref then return false end
	ultimateOn = true
	G.MFOrreryUltimate = true
	local refCF = ref.CFrame
	-- a copy of the sword that can be scaled freely; the real one hides until it is over
	local model = Instance.new('Folder'); model.Name = 'MFColossus'; model.Parent = fx
	local copies, hidden = {}, {}
	for _, p in ipairs(parts) do
		local c = p:Clone()
		for _, d in ipairs(c:GetDescendants()) do
			if d:IsA('JointInstance') or d:IsA('WeldConstraint') or d:IsA('Light') or d:IsA('Trail') or d:IsA('ParticleEmitter') or d:IsA('Beam') then d:Destroy() end
		end
		c.Anchored = true; c.CanCollide = false; c.CanQuery = false; c.CanTouch = false; c.CastShadow = false; c.LocalTransparencyModifier = 0
		c.Parent = model
		copies[#copies + 1] = { part = c, rel = refCF:ToObjectSpace(p.CFrame), size = p.Size }
		hidden[p] = 0; p.LocalTransparencyModifier = 1
		for _, d in ipairs(p:GetDescendants()) do
			if (d:IsA('ParticleEmitter') or d:IsA('Light') or d:IsA('Trail') or d:IsA('Beam')) and d.Enabled then hidden[d] = true; d.Enabled = false end
		end
	end
	local Lighting = game:GetService('Lighting')
	local cc = Instance.new('ColorCorrectionEffect'); cc.Name = 'MFColossus'; cc.Parent = Lighting
	local ground = groundBelow(root.Position) or (root.Position - Vector3.new(0, 3, 0))
	local hipOff = root.Position.Y - ground.Y
	local startCF = root.CFrame
	local facing = startCF - startCF.Position
	local look = Vector3.new(startCF.LookVector.X, 0, startCF.LookVector.Z)
	look = look.Magnitude > 0.01 and look.Unit or Vector3.zAxis
	local pinned = typeof(G.SB2DivePinPos) == 'Vector3' or G.SB2CombatAnchorHolding == true or G.SB2AutoFloorDodgeOn == true or G.MFOrreryAllAtOnce == true -- auto dodge on: never lift you, or it reads the ult as a fling and dodges
	local UP = pinned and 0 or 14
	local skyPos = ground + Vector3.new(0, hipOff + UP, 0)
	local BIG = tonumber(G.MFColossusScale) or 10
	local LEN = 10.7 + 1.25 -- pommel to tip at normal size
	local tipD = 10.7 - CY -- centre to tip
	local landAim = ground + look * 30
	local landC = groundBelow(landAim) or landAim
	local hangC = landC + Vector3.new(0, tipD * BIG + 26, 0)
	local finalC = landC + Vector3.new(0, tipD * BIG - LEN * BIG * 0.15, 0) -- buried 15% deep
	local function hold(cf)
		if pinned then return end
		root.AssemblyLinearVelocity = Vector3.zero
		root.AssemblyAngularVelocity = Vector3.zero
		root.CFrame = cf
	end
	local function faceSword(pos)
		local d = Vector3.new(landC.X - pos.X, 0, landC.Z - pos.Z)
		return d.Magnitude > 0.1 and CFrame.lookAt(Vector3.zero, d.Unit) or facing
	end
	-- the sword's centre frame (+Y towards the tip) and its size
	local CF = refCF * CFrame.new(0, CY, 0)
	local scale = 1
	local anchor = fxPart({ Transparency = 1, Size = Vector3.one * 0.2, CFrame = CF }); anchor.Parent = model
	local a0 = Instance.new('Attachment'); a0.Parent = anchor
	local a1 = Instance.new('Attachment'); a1.Parent = anchor
	local trail = Instance.new('Trail'); trail.Attachment0 = a0; trail.Attachment1 = a1; trail.Lifetime = 0.25; trail.LightEmission = 1; trail.LightInfluence = 0
	trail.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)), ColorSequenceKeypoint.new(0.5, C(220, 150, 255)), ColorSequenceKeypoint.new(1, C(90, 170, 255)) })
	trail.Transparency = NumberSequence.new(0.2, 1); trail.Enabled = false; trail.Parent = anchor
	local glow = Instance.new('PointLight'); glow.Color = C(210, 180, 255); glow.Range = 0; glow.Brightness = 0; glow.Parent = anchor
	local shakeAmt, streaks = 0, false
	local spawnAcc = 0
	local conn = RunService.RenderStepped:Connect(function(dt)
		local h = CF * CFrame.new(0, -CY * scale, 0)
		for _, c in ipairs(copies) do
			if c.part.Parent and not c.free then
				c.part.Size = c.size * scale
				c.part.CFrame = h * CFrame.new(c.rel.Position * scale) * c.rel.Rotation
			end
		end
		anchor.CFrame = CF
		a0.Position = Vector3.new(0, (-1.25 - CY) * scale, 0); a1.Position = Vector3.new(0, tipD * scale, 0)
		glow.Range = math.min(60, 8 + scale * 5)
		-- starlight pouring into the blade while it grows
		if streaks then
			spawnAcc += dt * 20
			while spawnAcc >= 1 do
				spawnAcc -= 1
				local tgt = CF * Vector3.new(0, SR:NextNumber(-CY, tipD) * scale, 0)
				local dir = Vector3.new(SR:NextNumber(-1, 1), SR:NextNumber(-0.5, 1), SR:NextNumber(-1, 1)).Unit
				local p0 = tgt + dir * SR:NextNumber(30, 55)
				local len = SR:NextNumber(3, 7)
				local st = fxPart({ Material = Enum.Material.Neon, Color = (SR:NextNumber() < 0.5) and Color3.new(1, 1, 1) or C(200, 160, 255),
					Size = Vector3.new(0.12, 0.12, len), CFrame = CFrame.lookAt(p0, tgt) })
				TweenService:Create(st, TweenInfo.new(SR:NextNumber(0.4, 0.7), Enum.EasingStyle.Quad, Enum.EasingDirection.In),
					{ CFrame = CFrame.lookAt(tgt, tgt + (tgt - p0)), Size = Vector3.new(0.03, 0.03, len * 2), Transparency = 0.6 }):Play()
				Debris:AddItem(st, 0.75)
			end
		end
		if shakeAmt > 0 then
			local cam = workspace.CurrentCamera
			cam.CFrame = cam.CFrame * CFrame.new(SR:NextNumber(-shakeAmt, shakeAmt), SR:NextNumber(-shakeAmt, shakeAmt), 0)
		end
	end)
	task.spawn(function()
		local ok, err = pcall(function()
			-- 1) the sword tears free and leaps up in front of you, spinning
			ULT_LITE = true
			gesture('ultUp', { hold = 3.4 })
			TweenService:Create(cc, TweenInfo.new(0.6), { TintColor = C(225, 210, 255), Contrast = 0.3, Saturation = 0.15, Brightness = -0.05 }):Play()
			sfx('swoosh', 1, 0.8); sfx('launch')
			sfxFx('orbStart', 1, 0.7, { slide = 1.6, slideT = 0.6 })
			trail.Enabled = true
			local CF0 = CF
			local riseC = skyPos + look * 7 + Vector3.new(0, 9, 0)
			local up = bladeFrame(riseC, Vector3.yAxis, 0)
			local from = root.Position
			local t0 = os.clock()
			while true do
				local e = math.min(1, (os.clock() - t0) / 0.55)
				local ee = ease(e)
				CF = CF0:Lerp(up, ee) * CFrame.Angles(0, ee * math.pi * 4, 0)
				scale = 1 + 0.6 * ee
				local p = from:Lerp(skyPos, easeIO(e))
				hold(CFrame.new(p) * faceSword(p))
				if e >= 1 then break end
				RunService.Heartbeat:Wait()
			end
			-- 2) it climbs into the sky, swelling to ten times its size while starlight pours in
			sfxFx('beamBlast', 0.7, 0.45, { reverb = 3, fadeAfter = 1.5, fadeT = 0.5 }) -- a deep rumble as it swells
			sfx('holeEnergy', 1, 1.2)
			sfxFx('rubBeam', 0.6, 0.5, { distort = 0.4, fadeAfter = 1.4, fadeT = 0.4 })
			sfxFx('orbStart', 0.8, 0.6, { slide = 2.2, slideT = 1.4, echo = 0.1 })
			streaks = true
			local spinA = 0
			local t1, last, nextRing = os.clock(), os.clock(), 0
			while true do
				local now = os.clock()
				local el = now - t1
				local e = math.min(1, el / 1.5)
				spinA += (now - last) * (9 - 7 * e); last = now
				local ee = 1 - (1 - e) ^ 3
				scale = 1.6 + (BIG - 1.6) * ee + math.sin(e * math.pi) * 0.6
				CF = bladeFrame(riseC:Lerp(hangC, easeIO(e)), Vector3.yAxis, spinA)
				glow.Brightness = 2 + e * 6
				shakeAmt = 0.04 + 0.1 * e
				if el >= nextRing then
					nextRing = el + 0.25
					local guard = (CF * CFrame.new(0, -CY * scale, 0)).Position
					local r = ringPart(); r.Color = (math.floor(el / 0.25) % 2 == 0) and C(255, 240, 210) or C(180, 130, 255); r.Transparency = 0.1; r.Parent = fx
					r.CFrame = CFrame.new(guard); r.Size = ringT.Size * scale * 0.5
					TweenService:Create(r, TweenInfo.new(0.6, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Size = ringT.Size * scale * 2.5, Transparency = 1 }):Play()
					Debris:AddItem(r, 0.65)
				end
				hold(CFrame.new(skyPos + Vector3.new(0, math.sin(el * 5) * 0.4, 0)) * faceSword(skyPos))
				if e >= 1 then break end
				RunService.Heartbeat:Wait()
			end
			scale = BIG
			streaks = false
			sparkle(CF.Position, ColorSequence.new(Color3.new(1, 1, 1), C(190, 150, 255)), 80, NumberRange.new(20, 45), 1.2)
			-- 3) it turns over, tip down, trembling over a glowing mark on the ground
			sfx('swoosh', 1, 0.5)
			sfxFx('laserCue', 0.9, 0.7, { slide = 2, slideT = 0.6 })
			local axis = look:Cross(Vector3.yAxis).Unit
			local base = CFrame.fromMatrix(Vector3.zero, -axis, Vector3.yAxis) -- tip up, flat side facing you
			local mark = ringPart(); mark.Color = C(255, 200, 120); mark.Transparency = 0.1; mark.Parent = fx
			mark.CFrame = CFrame.new(landC + Vector3.new(0, 0.3, 0)); mark.Size = ringT.Size * 2
			TweenService:Create(mark, TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = Vector3.new(ringT.Size.X * 12, ringT.Size.Y * 3, ringT.Size.Z * 12) }):Play()
			local guide = fxPart({ Material = Enum.Material.Neon, Color = C(255, 230, 190), Transparency = 0.5, Size = Vector3.new(0.25, 0.1, 0.25), CFrame = CFrame.new(landC) })
			local t2 = os.clock()
			local turned
			while true do
				local el = os.clock() - t2
				local e = math.min(1, el / 0.55)
				local ee = easeIO(e)
				turned = CFrame.new(hangC + Vector3.new(0, math.sin(ee * math.pi) * 6, 0)) * CFrame.fromAxisAngle(axis, ee * math.pi) * base
				CF = turned
				local tip = CF * Vector3.new(0, tipD * scale, 0)
				guide.Size = Vector3.new(0.25, math.max(0.1, (tip - landC).Magnitude * ee), 0.25)
				guide.CFrame = CFrame.new(landC + Vector3.new(0, guide.Size.Y / 2, 0))
				hold(CFrame.new(skyPos + Vector3.new(0, math.sin(el * 5) * 0.4, 0)) * faceSword(skyPos))
				if e >= 1 then break end
				RunService.Heartbeat:Wait()
			end
			sfxFx('crimson', 1, 0.7, { echo = 0.15 }); sfx('lightning', 1, 0.8)
			sfxFx('redElectric', 0.9, 0.7, { fadeAfter = 0.45, fadeT = 0.1 }) -- it hums and crackles, about to drop
			sfxFx('guardActivate', 0.9, 0.6, { slide = 1.2, slideT = 0.45 })
			local t3 = os.clock()
			while os.clock() - t3 < 0.45 do
				local el = os.clock() - t3
				CF = turned * CFrame.new(SR:NextNumber(-0.3, 0.3) * el * 3, SR:NextNumber(-0.2, 0.2), SR:NextNumber(-0.3, 0.3) * el * 3)
				shakeAmt = 0.15 + el * 0.3
				hold(CFrame.new(skyPos) * faceSword(skyPos))
				RunService.Heartbeat:Wait()
			end
			-- 4) the drop
			gesture('ultSlam')
			sfx('soar', 1, 1.4)
			fadeOut(guide, 0.15)
			local hangCF = turned
			local finalCF = CFrame.new(finalC) * (turned - turned.Position)
			local landPos = ground + Vector3.new(0, hipOff, 0)
			local fromP = pinned and landPos or skyPos
			local t4 = os.clock()
			while true do
				local e = math.min(1, (os.clock() - t4) / 0.3)
				CF = hangCF:Lerp(finalCF, e * e * e)
				hold(CFrame.new(fromP:Lerp(landPos, e * e)) * faceSword(landPos))
				if e >= 1 then break end
				RunService.Heartbeat:Wait()
			end
			CF = finalCF
			hold(CFrame.new(landPos) * faceSword(landPos))
			trail.Enabled = false
			pcall(function() mark:Destroy() end)
			-- 5) IMPACT
			ULT_LITE = false
			shakeAmt = 0
			sfx('bang'); sfx('bigBoom', 1, 0.6); sfx('judgement')
			sfxFx('crackSkill', 1, 0.5, { reverb = 3 }) -- the ground splitting
			sfxFx('nuke', 0.8, 0.95, { reverb = 2 })
			sfxFx('lightning', 0.7, 0.6, { echo = 0.2 })
			IMPACTS.nova(landC, C(255, 235, 200), 14)
			IMPACTS.pillar(landC, C(190, 140, 255), 9)
			IMPACTS.spikes(landC, C(170, 130, 255), 10)
			crater(landC, C(200, 160, 255), 16)
			fissures(landC, C(220, 170, 255), 14, 50, 4)
			for k = 0, 3 do
				cosmicSlashAt(landC + Vector3.new(0, 1.5, 0), (CFrame.Angles(0, k / 4 * math.pi * 2, 0) * CFrame.lookAt(Vector3.zero, look)).LookVector, 4)
			end
			for k = 1, 3 do
				task.delay(k * 0.22, function()
					IMPACTS.shockwave(landC, k % 2 == 0 and C(255, 230, 200) or C(170, 120, 255), 7 + k * 3)
					sfx('boom', 0.8, 0.85 - k * 0.08, 0.05)
					shake(1.2, 10)
				end)
			end
			local flash = fxPart({ Transparency = 1, Size = Vector3.one * 0.2, CFrame = CFrame.new(landC + Vector3.new(0, 5, 0)) })
			local fl = Instance.new('PointLight'); fl.Color = C(230, 210, 255); fl.Range = 60; fl.Brightness = 16; fl.Parent = flash
			TweenService:Create(fl, TweenInfo.new(1.4), { Brightness = 0 }):Play()
			Debris:AddItem(flash, 1.5)
			cc.Brightness = 0.7
			TweenService:Create(cc, TweenInfo.new(1.2), { Brightness = 0, Contrast = 0.15 }):Play()
			shake(3.4, 36)
			-- it stands buried and quivering ...
			local t5 = os.clock()
			while os.clock() - t5 < 1.1 do
				local el = os.clock() - t5
				local wob = math.max(0, 1 - el / 1.1)
				CF = finalCF * CFrame.fromAxisAngle(Vector3.xAxis, math.sin(el * 38) * 0.03 * wob)
				RunService.Heartbeat:Wait()
			end
			CF = finalCF
			-- 6) ... then turns white and shatters into light
			sfxFx('shatter', 1, 0.6, { reverb = 2 }); sfxFx('shatter', 1, 1.1); sfx('crimson', 0.8, 1.3)
			for _, c in ipairs(copies) do
				TweenService:Create(c.part, TweenInfo.new(0.15), { Color = Color3.new(1, 1, 1) }):Play()
				c.part.Material = Enum.Material.Neon
			end
			task.wait(0.15)
			local axisPos = CF.Position
			local axisDir = CF.UpVector
			for _, c in ipairs(copies) do
				local p = c.part
				c.free = true
				local rel = p.Position - axisPos
				local along = axisDir * rel:Dot(axisDir)
				local out = rel - along
				out = (out.Magnitude > 0.1 and out.Unit or Vector3.new(SR:NextNumber(-1, 1), 0, SR:NextNumber(-1, 1)).Unit) * SR:NextNumber(10, 30)
				local T = SR:NextNumber(0.6, 1)
				TweenService:Create(p, TweenInfo.new(T, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
					{ CFrame = p.CFrame * CFrame.Angles(SR:NextNumber(-3, 3), SR:NextNumber(-3, 3), 0) + out + Vector3.new(0, SR:NextNumber(4, 14), 0), Transparency = 1, Size = p.Size * 0.4 }):Play()
			end
			for k = 0, 4 do
				sparkle(CF * Vector3.new(0, (-CY + k / 4 * LEN) * scale * 0.9, 0), ColorSequence.new(Color3.new(1, 1, 1), C(190, 150, 255)), 40, NumberRange.new(10, 25), 1)
			end
			shake(1, 12)
			task.wait(1.1)
		end)
		ULT_LITE = false
		if not ok then warn('[MeshForge] orrery ultimate IV: ' .. tostring(err)) end
		pcall(function() conn:Disconnect() end)
		pcall(function() model:Destroy() end)
		for k, v in pairs(hidden) do
			pcall(function() if k:IsA('BasePart') then k.LocalTransparencyModifier = v else k.Enabled = true end end)
		end
		if not pinned then pcall(function() root.AssemblyLinearVelocity = Vector3.zero end) end
		pcall(function() TweenService:Create(cc, TweenInfo.new(0.8), { Brightness = 0, TintColor = Color3.new(1, 1, 1), Contrast = 0, Saturation = 0 }):Play() end)
		Debris:AddItem(cc, 1)
		-- the sword comes back to you in a flash
		pcall(function()
			local _, ps = weaponParts()
			if ps[1] then sparkle(ps[1].Position, ColorSequence.new(Color3.new(1, 1, 1), C(180, 140, 255)), 30, NumberRange.new(4, 10), 0.4) end
		end)
		sfx('portal', 0.8, 1.2)
		task.wait(0.3)
		if G.MFOrreryAura then restoreAura(G.MFOrreryAura) end
		ultimateOn = false
		G.MFOrreryUltimate = false
	end)
	return true
end

-- ---------- ULTIMATE V: Starblade Storm (the sword alone) ----------
-- the sword rises over you and bursts into a dozen copies that wheel round in a halo, linked like a
-- constellation; one by one they rain down and stab into the ground all around you, a field of swords;
-- then they tear free, fly back and fuse into one sword six times the size, you whirl it round in a
-- huge sweep, and every spot a blade struck erupts in a pillar of light
-- crazy = Blade Storm II: 36 blades in three tilted halos spinning against each other, a spiral barrage,
-- a ten-times sword swept round twice, then raised and slammed down point-first, a chain of pillars
-- racing out through the field of blades and cracks across the map, and the giant shatters
local function ultStarblade(root, crazy)
	local ch = lp.Character
	local hum = ch and ch:FindFirstChildOfClass('Humanoid')
	if ultimateOn or not (root and hum) then return false end
	local _, parts = weaponParts()
	if #parts == 0 then return false end
	local w0 = parts[1]:FindFirstChildOfClass('Weld')
	local ref = w0 and w0.Part0
	if not ref then return false end
	ultimateOn = true
	G.MFOrreryUltimate = true
	local refCF = ref.CFrame
	-- template of the sword (tiny bits skipped for the many copies) and the real sword hidden
	local tpl, tplAll, hidden = {}, {}, {}
	for _, p in ipairs(parts) do
		local t = { src = p, rel = refCF:ToObjectSpace(p.CFrame), size = p.Size }
		tplAll[#tplAll + 1] = t
		if p.Size.Magnitude >= (crazy and 0.8 or 0.25) then tpl[#tpl + 1] = t end
		hidden[p] = 0; p.LocalTransparencyModifier = 1
		for _, d in ipairs(p:GetDescendants()) do
			if (d:IsA('ParticleEmitter') or d:IsA('Light') or d:IsA('Trail') or d:IsA('Beam')) and d.Enabled then hidden[d] = true; d.Enabled = false end
		end
	end
	local folder = Instance.new('Folder'); folder.Name = 'MFStarblade'; folder.Parent = fx
	local trailCol = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)), ColorSequenceKeypoint.new(0.5, C(220, 150, 255)), ColorSequenceKeypoint.new(1, C(90, 170, 255)) })
	local function spawnCopy(list, trailLife)
		local cp = { parts = {}, rels = {}, sizes = {}, scale = 1 }
		local bi, by = 1, 0
		for i, t in ipairs(list) do
			local c = t.src:Clone()
			for _, d in ipairs(c:GetDescendants()) do
				if d:IsA('JointInstance') or d:IsA('WeldConstraint') or d:IsA('Light') or d:IsA('Trail') or d:IsA('ParticleEmitter') or d:IsA('Beam') then d:Destroy() end
			end
			c.Anchored = true; c.CanCollide = false; c.CanQuery = false; c.CanTouch = false; c.CastShadow = false; c.LocalTransparencyModifier = 0
			c.Parent = folder
			cp.parts[i] = c; cp.rels[i] = t.rel; cp.sizes[i] = t.size
			if t.size.Y > by then bi, by = i, t.size.Y end
		end
		-- a trail along the blade (the longest piece)
		local blade = cp.parts[bi]
		cp.a0 = Instance.new('Attachment'); cp.a0.Position = Vector3.new(0, by * 0.45, 0); cp.a0.Parent = blade
		cp.a1 = Instance.new('Attachment'); cp.a1.Position = Vector3.new(0, -by * 0.45, 0); cp.a1.Parent = blade
		cp.by = by
		local tr = Instance.new('Trail'); tr.Attachment0 = cp.a0; tr.Attachment1 = cp.a1; tr.Lifetime = trailLife or 0.2; tr.LightEmission = 1; tr.LightInfluence = 0
		tr.Color = trailCol; tr.Transparency = NumberSequence.new(0.25, 1); tr.Enabled = false; tr.Parent = blade
		cp.trail = tr
		return cp
	end
	local function setScale(cp, s)
		if cp.scale == s then return end
		cp.scale = s
		for i, c in ipairs(cp.parts) do c.Size = cp.sizes[i] * s end
		cp.a0.Position = Vector3.new(0, cp.by * s * 0.45, 0); cp.a1.Position = Vector3.new(0, -cp.by * s * 0.45, 0)
	end
	local function place(cp, CFc) -- CFc = the sword's centre frame, +Y towards the tip
		local s = cp.scale
		local h = CFc * CFrame.new(0, -CY * s, 0)
		local list = {}
		for i, r in ipairs(cp.rels) do list[i] = h * CFrame.new(r.Position * s) * r.Rotation end
		workspace:BulkMoveTo(cp.parts, list, Enum.BulkMoveMode.FireCFrameChanged)
		cp.cf = CFc
	end
	local function destroyCopy(cp) for _, c in ipairs(cp.parts) do pcall(function() c:Destroy() end) end; cp.dead = true end

	local Lighting = game:GetService('Lighting')
	local cc = Instance.new('ColorCorrectionEffect'); cc.Name = 'MFStarblade'; cc.Parent = Lighting
	local ground = groundBelow(root.Position) or (root.Position - Vector3.new(0, 3, 0))
	local hipOff = root.Position.Y - ground.Y
	local startCF = root.CFrame
	local facing = startCF - startCF.Position
	local look = Vector3.new(startCF.LookVector.X, 0, startCF.LookVector.Z)
	look = look.Magnitude > 0.01 and look.Unit or Vector3.zAxis
	local pinned = typeof(G.SB2DivePinPos) == 'Vector3' or G.SB2CombatAnchorHolding == true or G.SB2AutoFloorDodgeOn == true or G.MFOrreryAllAtOnce == true -- auto dodge on: never lift you, or it reads the ult as a fling and dodges
	local UP = pinned and 0 or 8
	local skyPos = ground + Vector3.new(0, hipOff + UP, 0)
	local haloC = ground + Vector3.new(0, hipOff + UP + 11, 0)
	local function hold(cf)
		if pinned then return end
		root.AssemblyLinearVelocity = Vector3.zero
		root.AssemblyAngularVelocity = Vector3.zero
		root.CFrame = cf
	end
	local N = crazy and math.clamp(tonumber(G.MFStarblade2Count) or 36, 6, 48) or math.clamp(tonumber(G.MFStarbladeCount) or 12, 4, 24)
	local VS = crazy and 1.9 or 1.6 -- size of the volley blades
	local GAP = crazy and 0.045 or 0.1 -- time between blades firing
	local RINGS = crazy and {
		{ r = 11, h = 0, spin = 1, tilt = CFrame.identity },
		{ r = 17, h = 6, spin = -1.35, tilt = CFrame.Angles(math.rad(16), 0, 0) },
		{ r = 23, h = -4, spin = 0.8, tilt = CFrame.Angles(0, 0, math.rad(-14)) },
	} or { { r = 13, h = 0, spin = 1, tilt = CFrame.identity } }
	local tipD = 10.7 - CY
	local blades, links = {}, {}
	local haloSpin, haloR, haloOn = 0, 0, false
	local giant
	local conn
	task.spawn(function()
		local ok, err = pcall(function()
			-- 1) the sword rises over you and bursts into a dozen copies
			gesture('ultUp', { hold = 3.6 })
			TweenService:Create(cc, TweenInfo.new(0.5), { TintColor = C(220, 215, 255), Contrast = 0.3, Saturation = 0.2, Brightness = -0.05 }):Play()
			sfx('swoosh', 1, 1.1); sfxFx('guardActivate', 1, 1.1, { echo = 0.1 })
			local lead = spawnCopy(tplAll, 0.2)
			lead.trail.Enabled = true
			local CF0 = refCF * CFrame.new(0, CY, 0)
			local upCF = bladeFrame(haloC, Vector3.yAxis, 0)
			local from = root.Position
			local t0 = os.clock()
			while true do
				local e = math.min(1, (os.clock() - t0) / 0.5)
				local ee = ease(e)
				place(lead, CF0:Lerp(upCF, ee) * CFrame.Angles(0, ee * math.pi * 6, 0))
				local pp = from:Lerp(skyPos, easeIO(e))
				hold(CFrame.new(pp) * facing)
				if e >= 1 then break end
				RunService.Heartbeat:Wait()
			end
			destroyCopy(lead)
			sfx('shatter', 1, 1.4); sfx('portal', 1, 1.1); sfx('crimson', 0.8, 1.3)
			sparkle(haloC, ColorSequence.new(Color3.new(1, 1, 1), C(190, 150, 255)), 70, NumberRange.new(10, 26), 0.6)
			IMPACTS.shockwave(haloC - Vector3.new(0, 0.5, 0), C(200, 160, 255), 2)
			ULT_LITE = true
			-- targets all around you: each blade gets its own spot
			for i = 1, N do
				local a = crazy and (math.atan2(look.Z, look.X) + i * 2.39996) or ((i - 0.5) / N * math.pi * 2 + SR:NextNumber(-0.2, 0.2))
				local r = crazy and (8 + 34 * math.sqrt(i / N)) or SR:NextNumber(9, 30)
				local aim = ground + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
				local cp = spawnCopy(tpl, 0.18)
				setScale(cp, VS)
				local ri = (i - 1) % #RINGS + 1
				blades[i] = { cp = cp, k = i, target = groundBelow(aim) or aim, mode = 'halo', ring = ri, slot = math.floor((i - 1) / #RINGS) }
				local ln = fxPart({ Material = Enum.Material.Neon, Color = C(200, 180, 255), Transparency = 1, Size = Vector3.new(0.12, 0.12, 0.1), CFrame = CFrame.new(haloC) })
				links[i] = ln
			end
			-- ring sizes and each blade's neighbour in its ring (for the constellation lines)
			for _, R in ipairs(RINGS) do R.m = 0 end
			for _, b in ipairs(blades) do RINGS[b.ring].m += 1 end
			for i, b in ipairs(blades) do
				local j = i + #RINGS
				if j > N or blades[j].ring ~= b.ring then j = b.ring end
				b.nxt = blades[j]
			end
			haloOn = true
			local tStart = os.clock()
			conn = RunService.RenderStepped:Connect(function(dt)
				local now = os.clock()
				haloSpin += dt * (1.2 + 2.5 * math.min(1, (now - tStart) / 1.6))
				for i, b in ipairs(blades) do
					if not b.cp.dead then
						if b.mode == 'halo' then
							local R = RINGS[b.ring]
							local a = b.slot / R.m * math.pi * 2 + haloSpin * R.spin
							local out = R.tilt:VectorToWorldSpace(Vector3.new(math.cos(a), 0, math.sin(a)))
							local pos = haloC + Vector3.new(0, R.h, 0) + out * R.r * haloR + Vector3.new(0, math.sin(now * 3 + i) * 0.4, 0)
							-- tips swing from pointing outward to aiming at their spot on the ground
							local aimDir = (b.target - pos).Unit
							local idle = (out * 0.55 + Vector3.new(0, -0.8, 0)).Unit
							local w = math.clamp((now - tStart - 0.5) / 0.9, 0, 1)
							local dir = idle:Lerp(aimDir, w).Unit
							b.pos = pos
							place(b.cp, bladeFrame(pos, dir, 0))
						elseif b.mode == 'fly' then
							local e = math.min(1, (now - b.t0) / 0.17)
							place(b.cp, bladeFrame(b.from:Lerp(b.stuck, e * e), b.dir, 0))
							if e >= 1 then
								b.mode = 'stuck'
								b.cp.trail.Enabled = false
								IMPACTS.shockwave(b.target, C(200, 160, 255), 1.4)
								crater(b.target, C(190, 150, 255), 1.8)
								sparkle(b.target + Vector3.new(0, 0.5, 0), ColorSequence.new(Color3.new(1, 1, 1), C(190, 150, 255)), 24, NumberRange.new(5, 12), 0.35)
								sfx('spear', 0.6, SR:NextNumber(1, 1.3), 0.04)
								sfx('discHit', 0.7, SR:NextNumber(0.8, 1.3), 0.04)
								if crazy and b.k % 6 == 0 then smashImpact(b.target, C(255, 210, 150), 2.6, b.dir, 0.4) end
								shake(0.35, 5)
							end
						elseif b.mode == 'stuck' then
							local q = math.max(0, 1 - (now - b.t0 - 0.17) / 0.4)
							place(b.cp, bladeFrame(b.stuck, b.dir, 0) * CFrame.Angles(math.sin(now * 50) * 0.04 * q, 0, 0))
						elseif b.mode == 'recall' then
							local e = math.min(1, (now - b.t0) / 0.32)
							local pos = b.stuck:Lerp(b.goal, e * e)
							place(b.cp, bladeFrame(pos, (b.goal - b.stuck).Unit, e * math.pi * 4))
							if e >= 1 then destroyCopy(b.cp) end
						end
					end
				end
				-- constellation lines between neighbours still in the halo
				for i, ln in ipairs(links) do
					local a = blades[i]; local b = a.nxt
					if ln.Parent and a.mode == 'halo' and b.mode == 'halo' and a.pos and b.pos then
						local d = (b.pos - a.pos).Magnitude
						ln.Transparency = 0.25
						ln.Size = Vector3.new(0.12, 0.12, d)
						ln.CFrame = CFrame.lookAt((a.pos + b.pos) / 2, b.pos)
					elseif ln.Parent then
						ln.Transparency = 1
					end
				end
				if giant and giant.cf and not giant.dead and not giant.free then place(giant, giant.cf) end
			end)
			-- 2) they wheel out into a halo, linked like a constellation, and take aim
			sfxFx('orbStart', 0.9, 0.8, { slide = 1.8, slideT = 1.3 })
			sfxFx('redElectric', 0.5, 1.4, { fadeAfter = 1.3, fadeT = 0.3 })
			sfx('holeEnergy', 0.7, 1.5)
			if crazy then sfxFx('lightning', 0.8, 1.2, { echo = 0.15 }); sfxFx('beamBlast', 0.5, 0.7, { fadeAfter = 1.4, fadeT = 0.4 }) end
			local t1 = os.clock()
			while os.clock() - t1 < 1.4 do
				local e = math.min(1, (os.clock() - t1) / 0.45)
				haloR = ease(e)
				hold(CFrame.new(skyPos + Vector3.new(0, math.sin((os.clock() - t1) * 5) * 0.4, 0)) * facing)
				RunService.Heartbeat:Wait()
			end
			-- 3) one by one they rain down and stab into the ground
			for i, b in ipairs(blades) do
				task.delay((i - 1) * GAP, function()
					if b.cp.dead or not b.pos then return end
					local dir = (b.target - b.pos).Unit
					b.dir = dir
					b.from = b.pos
					b.stuck = b.target + dir * 1.5 - dir * tipD * VS
					b.cp.trail.Enabled = true
					b.t0 = os.clock()
					b.mode = 'fly'
					sfx('swoosh', 0.6, SR:NextNumber(1.2, 1.6), 0.04)
					if crazy then sfx('rubShoot', 0.35, SR:NextNumber(1, 1.4), 0.09) end
				end)
			end
			local t2 = os.clock()
			local barrage = (N - 1) * GAP + 0.6
			while os.clock() - t2 < barrage do
				hold(CFrame.new(skyPos + Vector3.new(0, math.sin((os.clock() - t2) * 5) * 0.4, 0)) * facing)
				RunService.Heartbeat:Wait()
			end
			for _, ln in ipairs(links) do pcall(function() ln:Destroy() end) end
			-- 4) they tear free and fly back to fuse into one giant sword at your side
			local landPos = ground + Vector3.new(0, hipOff, 0)
			local fromP = pinned and landPos or skyPos
			local fuse = landPos + Vector3.new(0, 2, 0) + look * 4
			sfx('portal', 1, 0.8); sfxFx('swoosh', 1, 0.6, { echo = 0.1 })
			for i, b in ipairs(blades) do
				if b.mode == 'stuck' and not b.cp.dead then
					sparkle(b.target + Vector3.new(0, 0.5, 0), ColorSequence.new(Color3.new(1, 1, 1), C(190, 150, 255)), 16, NumberRange.new(4, 9), 0.3)
					b.goal = fuse; b.t0 = os.clock() + (i - 1) * 0.015; b.mode = 'recall'
					b.cp.trail.Enabled = true
				end
			end
			local t3 = os.clock()
			while os.clock() - t3 < 0.38 do
				local e = (os.clock() - t3) / 0.38
				hold(CFrame.new(fromP:Lerp(landPos, e * e)) * facing)
				RunService.Heartbeat:Wait()
			end
			hold(CFrame.new(landPos) * facing)
			ULT_LITE = false
			sfx('crimson', 1, 1.2); sfx('bang', 0.6, 1.5)
			IMPACTS.nova(fuse, C(220, 190, 255), 2.5)
			giant = spawnCopy(tplAll, 0.35)
			local BIGS = crazy and (tonumber(G.MFStarblade2Scale) or 10) or (tonumber(G.MFStarbladeScale) or 6)
			local sideA = math.atan2(look.Z, look.X) - math.rad(100) -- start out to your right-back
			local function sweepFrame(a, s)
				local dir = Vector3.new(math.cos(a), -0.06, math.sin(a)).Unit
				return bladeFrame(landPos + Vector3.new(0, 1.2, 0) + dir * (2 + CY * s), dir, math.rad(90))
			end
			-- it swells to six times its size
			local t4 = os.clock()
			while true do
				local e = math.min(1, (os.clock() - t4) / 0.3)
				local s = 1 + (BIGS - 1) * ease(e)
				setScale(giant, s)
				giant.cf = sweepFrame(sideA - e * 0.4, s)
				hold(CFrame.new(landPos) * facing)
				if e >= 1 then break end
				RunService.Heartbeat:Wait()
			end
			-- 5) the sweep: one and a quarter turns, a slash ring all around
			giant.trail.Enabled = true
			sfxFx('swoosh', 1, 0.45, { reverb = 2 }); sfxFx('beamBlast', 0.6, 1.3, { fadeAfter = 0.7, fadeT = 0.2 }); sfx('soar', 1, 1.5)
			local a0 = sideA - 0.4
			local TURN = crazy and math.pi * 4 or math.pi * 2.5
			local t5 = os.clock()
			local nextSlash = 0
			while true do
				local el = os.clock() - t5
				local e = math.min(1, el / (crazy and 1.1 or 0.75))
				local a = a0 + TURN * easeIO(e)
				giant.cf = sweepFrame(a, BIGS)
				local dir = Vector3.new(math.cos(a), 0, math.sin(a))
				hold(CFrame.new(landPos) * CFrame.lookAt(Vector3.zero, dir))
				if el >= nextSlash then
					nextSlash = el + 0.11
					cosmicSlashAt(landPos + Vector3.new(0, 0.5, 0) + dir * 8, dir, 2.2)
					sfx('swoosh', 0.7, SR:NextNumber(0.6, 0.8), 0.08)
				end
				if e >= 1 then break end
				RunService.Heartbeat:Wait()
			end
			if crazy then
				-- 6) THREE SLAMS, each bigger: the giant is hurled up, turns tip down and is slammed into the
				-- same spot, ripped out, grown, slammed again ... and the third one breaks the world
				local LEN = 10.7 + 1.25
				local landAim = ground + look * 28
				local landC = groundBelow(landAim) or landAim
				local faceL = CFrame.lookAt(Vector3.zero, look)
				local cam = workspace.CurrentCamera
				local fov0 = cam.FieldOfView
				local DOWN = bladeFrame(Vector3.zero, -Vector3.yAxis, 0)
				local function hangAt(s, h) return DOWN + landC + Vector3.new(0, tipD * s + h, 0) end
				local function buriedAt(s) return DOWN + landC + Vector3.new(0, tipD * s - LEN * s * 0.15, 0) end
				local LV = {
					{ s = BIGS, h = 22, rise = 0.5, tremble = 0.25, drop = 0.22 },
					{ s = BIGS * 1.5, h = 40, rise = 0.6, tremble = 0.35, drop = 0.2 },
					{ s = BIGS * 2.5, h = 70, rise = 0.85, tremble = 0.55, drop = 0.18 },
				}
				local mark = ringPart(); mark.Color = C(255, 210, 140); mark.Transparency = 0.1; mark.Parent = fx
				mark.CFrame = CFrame.new(landC + Vector3.new(0, 0.3, 0)); mark.Size = ringT.Size * 2
				local lingering = {}
				local function streaksInto(n, spread)
					for _ = 1, n do
						local tgt = giant.cf * Vector3.new(0, SR:NextNumber(-CY, tipD) * giant.scale, 0)
						local dir = Vector3.new(SR:NextNumber(-1, 1), SR:NextNumber(-0.6, 1), SR:NextNumber(-1, 1)).Unit
						local p0 = tgt + dir * SR:NextNumber(spread * 0.6, spread)
						local len = SR:NextNumber(4, 10)
						local st = fxPart({ Material = Enum.Material.Neon, Color = (SR:NextNumber() < 0.5) and Color3.new(1, 1, 1) or C(255, 190, 120), Size = Vector3.new(0.18, 0.18, len), CFrame = CFrame.lookAt(p0, tgt) })
						TweenService:Create(st, TweenInfo.new(SR:NextNumber(0.35, 0.6), Enum.EasingStyle.Quad, Enum.EasingDirection.In), { CFrame = CFrame.lookAt(tgt, tgt + (tgt - p0)), Size = Vector3.new(0.04, 0.04, len * 2), Transparency = 0.6 }):Play()
						Debris:AddItem(st, 0.65)
					end
				end
				local function pillarRing(n, r, col, size, delay)
					task.delay(delay, function()
						for k = 1, n do
							local a = k / n * math.pi * 2 + SR:NextNumber(-0.15, 0.15)
							local aim = landC + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
							IMPACTS.pillar(groundBelow(aim) or aim, col, size)
						end
						sfx('boom', 0.7, 0.8, 0.05)
					end)
				end
				local function impact(lv)
					ULT_LITE = false
					if lv == 1 then
						sfx('bang'); sfx('bigBoom', 1, 0.7); sfxFx('crackSkill', 1, 0.6, { reverb = 2 })
						IMPACTS.nova(landC, C(255, 235, 200), 12)
						IMPACTS.pillar(landC, C(190, 140, 255), 8)
						crater(landC, C(200, 160, 255), 14)
						fissures(landC, C(220, 170, 255), 12, 45, 4)
						for k = 0, 3 do cosmicSlashAt(landC + Vector3.new(0, 1.5, 0), (CFrame.Angles(0, k / 4 * math.pi * 2, 0) * faceL).LookVector, 3.5) end
						for k = 1, 2 do task.delay(k * 0.2, function() IMPACTS.shockwave(landC, C(190, 140, 255), 7 + k * 3) end) end
						cc.Brightness = 0.5
						TweenService:Create(cc, TweenInfo.new(0.9), { Brightness = 0 }):Play()
						shake(2.6, 28)
						-- a chain of pillars races out through the field of blades
						ULT_LITE = true
						for i, b in ipairs(blades) do
							local d = (b.target - landC).Magnitude
							task.delay(0.12 + d / 90, function()
								IMPACTS.pillar(b.target, (i % 2 == 0) and C(190, 140, 255) or C(255, 235, 200), 2.4)
								sfx('boom', 0.5, SR:NextNumber(0.9, 1.25), 0.06)
							end)
						end
					elseif lv == 2 then
						sfx('bang'); sfx('judgement'); sfxFx('nuke', 1, 0.85, { reverb = 2 }); sfxFx('bigBoom', 1, 0.55, { distort = 0.5 }); sfxFx('crackSkill', 1, 0.45, { reverb = 3 })
						TweenService:Create(cc, TweenInfo.new(0.3), { TintColor = C(255, 225, 185), Saturation = 0.3 }):Play()
						IMPACTS.nova(landC, C(255, 220, 170), 18)
						IMPACTS.pillar(landC, C(255, 200, 120), 12)
						IMPACTS.spikes(landC, C(255, 180, 110), 13)
						crater(landC, C(255, 170, 90), 20)
						fissures(landC, C(255, 190, 110), 14, 60, 4)
						worldCracks(landC, C(255, 180, 100), 8, 150, 3.5)
						for k = 0, 5 do cosmicSlashAt(landC + Vector3.new(0, 2, 0), (CFrame.Angles(0, k / 6 * math.pi * 2, 0) * faceL).LookVector, 4.5) end
						for k = 1, 3 do task.delay(k * 0.18, function() IMPACTS.shockwave(landC, k % 2 == 0 and C(255, 235, 200) or C(255, 170, 90), 10 + k * 4); sfx('boom', 0.8, 0.8 - k * 0.07, 0.05) end) end
						local flash = fxPart({ Transparency = 1, Size = Vector3.one * 0.2, CFrame = CFrame.new(landC + Vector3.new(0, 6, 0)) })
						local fl = Instance.new('PointLight'); fl.Color = C(255, 220, 170); fl.Range = 60; fl.Brightness = 18; fl.Parent = flash
						TweenService:Create(fl, TweenInfo.new(1.3), { Brightness = 0 }):Play()
						Debris:AddItem(flash, 1.4)
						cc.Brightness = 0.9
						TweenService:Create(cc, TweenInfo.new(1.1), { Brightness = 0 }):Play()
						shake(3.4, 34)
						ULT_LITE = true
						pillarRing(6, 24, C(255, 210, 140), 3.5, 0.12)
					else
						-- BREAK THE WORLD
						sfx('bang'); sfx('judgement'); sfx('lightning', 1, 0.6)
						sfxFx('bigBoom', 1, 0.45, { distort = 0.8 })
						sfxFx('nuke', 1, 0.7, { distort = 0.6, reverb = 4 })
						sfxFx('riftBlast', 1, 0.5, { echo = 0.22 })
						sfxFx('flameBlast', 1, 0.8, { reverb = 4, fadeAfter = 3, fadeT = 1 })
						sfxFx('crackSkill', 1, 0.4, { reverb = 4 })
						sfxFx('beamBlast', 0.7, 0.5, { distort = 0.6, fadeAfter = 2.2, fadeT = 0.8 })
						-- whiteout and a camera punch
						cc.TintColor = Color3.new(1, 1, 1); cc.Brightness = 1.6; cc.Contrast = 0.5; cc.Saturation = 0.8
						TweenService:Create(cc, TweenInfo.new(2.4, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Brightness = 0.08, Contrast = 0.2, Saturation = 0.3, TintColor = C(255, 225, 200) }):Play()
						cam.FieldOfView = math.max(30, fov0 - 18)
						TweenService:Create(cam, TweenInfo.new(1.5, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { FieldOfView = fov0 }):Play()
						for _, spec in ipairs({ { Color3.new(1, 1, 1), 0.05, 150, 0.9 }, { C(255, 130, 60), 0.45, 230, 1.5 } }) do
							local ball = fxPart({ Shape = Enum.PartType.Ball, Material = Enum.Material.Neon, Color = spec[1], Transparency = spec[2], Size = Vector3.one * 4, CFrame = CFrame.new(landC) })
							TweenService:Create(ball, TweenInfo.new(spec[4], Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Size = Vector3.one * spec[3], Transparency = 1 }):Play()
							Debris:AddItem(ball, spec[4] + 0.1)
						end
						IMPACTS.nova(landC, Color3.new(1, 1, 1), 26)
						IMPACTS.pillar(landC, C(255, 200, 120), 20)
						IMPACTS.spikes(landC, C(255, 150, 90), 20)
						crater(landC, C(255, 120, 60), 32)
						fissures(landC, C(255, 180, 90), 18, 90, 5)
						worldCracks(landC, C(255, 130, 50), 16, 500, 6)
						for i = 1, 8 do
							task.delay((i - 1) * 0.05, function()
								local r = ringPart(); r.Color = (i % 2 == 0) and C(255, 120, 50) or C(255, 240, 210); r.Transparency = 0; r.Parent = fx
								r.CFrame = CFrame.new(landC + Vector3.new(0, 20, 0)) * CFrame.Angles(SR:NextNumber(0, math.pi), SR:NextNumber(0, math.pi), SR:NextNumber(0, math.pi))
								r.Size = ringT.Size * 4
								TweenService:Create(r, TweenInfo.new(1.1 + i * 0.1, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Size = Vector3.new(ringT.Size.X * 110, ringT.Size.Y * 10, ringT.Size.Z * 110), Transparency = 1 }):Play()
								Debris:AddItem(r, 2.1)
							end)
						end
						for i = 1, 12 do
							local dir = Vector3.new(SR:NextNumber(-1, 1), SR:NextNumber(0.2, 1), SR:NextNumber(-1, 1)).Unit
							local w = SR:NextNumber(1.2, 3)
							local beam = fxPart({ Shape = Enum.PartType.Cylinder, Material = Enum.Material.Neon, Color = (i % 3 == 0) and C(255, 110, 50) or C(255, 240, 210), Transparency = 0.1,
								Size = Vector3.new(1, w, w), CFrame = CFrame.lookAt(landC, landC + dir) * CFrame.Angles(0, math.rad(90), 0) })
							local L = SR:NextNumber(120, 220)
							TweenService:Create(beam, TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
								{ Size = Vector3.new(L, w, w), CFrame = CFrame.lookAt(landC + dir * L / 2, landC + dir * L) * CFrame.Angles(0, math.rad(90), 0) }):Play()
							task.delay(0.35, function() if beam.Parent then fadeOut(beam, 0.9, { Size = Vector3.new(L, 0.05, 0.05) }) end end)
						end
						for k = 0, 7 do cosmicSlashAt(landC + Vector3.new(0, 3, 0), (CFrame.Angles(0, k / 8 * math.pi * 2, 0) * faceL).LookVector, 6) end
						for k = 1, 5 do task.delay(k * 0.14, function() IMPACTS.shockwave(landC, k % 2 == 0 and C(255, 240, 210) or C(255, 120, 50), 10 + k * 6); sfx('boom', 0.9, 0.85 - k * 0.07, 0.05) end) end
						local flash = fxPart({ Transparency = 1, Size = Vector3.one * 0.2, CFrame = CFrame.new(landC + Vector3.new(0, 8, 0)) })
						local fl = Instance.new('PointLight'); fl.Color = C(255, 230, 200); fl.Range = 60; fl.Brightness = 25; fl.Parent = flash
						TweenService:Create(fl, TweenInfo.new(2.2), { Brightness = 0 }):Play()
						Debris:AddItem(flash, 2.3)
						shake(5, 50)
						ULT_LITE = true
						pillarRing(8, 30, C(255, 220, 160), 4, 0.15)
						pillarRing(10, 60, C(255, 140, 70), 4, 0.4)
						-- burning debris rains back down out of the sky
						for i = 1, 8 do
							task.delay(0.3 + i * 0.12, function()
								local a = SR:NextNumber(0, math.pi * 2)
								local rr = SR:NextNumber(12, 60)
								local aim = landC + Vector3.new(math.cos(a) * rr, 0, math.sin(a) * rr)
								local land = groundBelow(aim) or aim
								local from = land + Vector3.new(SR:NextNumber(-30, 30), SR:NextNumber(90, 130), SR:NextNumber(-30, 30))
								local col = ({ C(255, 230, 180), C(255, 140, 60), C(255, 90, 40) })[SR:NextInteger(1, 3)]
								local rock = fxPart({ Shape = Enum.PartType.Ball, Material = Enum.Material.Neon, Color = col, Size = Vector3.one * SR:NextNumber(2, 3.5), CFrame = CFrame.new(from) })
								local q0 = Instance.new('Attachment'); q0.Position = Vector3.new(0, 1, 0); q0.Parent = rock
								local q1 = Instance.new('Attachment'); q1.Position = Vector3.new(0, -1, 0); q1.Parent = rock
								local tr = Instance.new('Trail'); tr.Attachment0 = q0; tr.Attachment1 = q1; tr.Lifetime = 0.35; tr.LightEmission = 1
								tr.Color = ColorSequence.new(Color3.new(1, 1, 1), col); tr.Transparency = NumberSequence.new(0, 1); tr.WidthScale = NumberSequence.new(1, 0); tr.Parent = rock
								local T = SR:NextNumber(0.45, 0.65)
								local ts = os.clock()
								while rock.Parent do
									local e = math.min(1, (os.clock() - ts) / T)
									rock.CFrame = CFrame.new(from:Lerp(land, e * e))
									if e >= 1 then break end
									RunService.RenderStepped:Wait()
								end
								pcall(function() rock:Destroy() end)
								if i % 2 == 1 then crater(land, col, SR:NextNumber(2.5, 4)) end
								IMPACTS.shockwave(land, col, 2)
								sfx('boom', 0.6, SR:NextNumber(1, 1.3), 0.08)
							end)
						end
						-- aftershocks
						for k = 1, 3 do
							task.delay(0.6 + (k - 1) * 0.5, function()
								IMPACTS.shockwave(landC, C(255, 170, 90), 26 + k * 6)
								sparkle(landC + Vector3.new(0, 2, 0), ColorSequence.new(Color3.new(1, 1, 1), C(255, 150, 70)), 60, NumberRange.new(20, 45), 1)
								sfx('boom', 1, 0.6, 0.05); sfxFx('crackSkill', 0.6, 0.5)
								shake(1.6, 14)
							end)
						end
					end
				end
				local cur = giant.cf
				for lv, P in ipairs(LV) do
					local hangCF, finalCF = hangAt(P.s, P.h), buriedAt(P.s)
					-- up it goes (the first time out of the sweep, then ripped out of the ground), growing
					if lv == 1 then
						sfx('soar', 1, 1.2); sfxFx('guardActivate', 1, 0.6, { slide = 1.4, slideT = 0.5 }); sfxFx('redElectric', 0.8, 0.8, { fadeAfter = 0.8, fadeT = 0.2 })
					else
						sfxFx('crackSkill', 1, 0.7, { reverb = 2 }); sfx('spear', 1, 0.6); sfx('soar', 1, 1.1 - lv * 0.15)
						sfxFx('orbStart', 1, 0.7 - lv * 0.05, { slide = 1.6, slideT = P.rise })
						IMPACTS.shockwave(landC, C(255, 200, 140), 4 + lv * 3)
						sparkle(landC + Vector3.new(0, 2, 0), ColorSequence.new(C(200, 180, 160), C(120, 100, 90)), 50, NumberRange.new(10, 25), 1)
						shake(1, 10)
					end
					TweenService:Create(mark, TweenInfo.new(P.rise, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = Vector3.new(ringT.Size.X * (8 + lv * 7), ringT.Size.Y * (2 + lv), ringT.Size.Z * (8 + lv * 7)), Transparency = 0.1 }):Play()
					giant.trail.Enabled = true
					local s0, from = giant.scale, cur
					local tr0 = os.clock()
					while true do
						local e = math.min(1, (os.clock() - tr0) / P.rise)
						local ee = easeIO(e)
						setScale(giant, s0 + (P.s - s0) * ee)
						giant.cf = from:Lerp(hangCF, ee) + Vector3.new(0, math.sin(e * math.pi) * (8 + lv * 8), 0)
						hold(CFrame.new(landPos) * faceL)
						if e >= 1 then break end
						RunService.Heartbeat:Wait()
					end
					giant.cf = hangCF
					giant.trail.Enabled = false
					if lv == 3 then
						-- the world holds its breath: the sky goes dark, a pentagram burns into the ground,
						-- a pillar of light splits the sky and everything pours into the blade
						TweenService:Create(cc, TweenInfo.new(0.3), { Brightness = -0.5, Saturation = -0.8, Contrast = 0.6, TintColor = C(255, 200, 190) }):Play()
						TweenService:Create(cam, TweenInfo.new(1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { FieldOfView = math.min(110, fov0 + 12) }):Play()
						sfxFx('orbStart', 1, 0.6, { slide = 2.4, slideT = 1.1 }); sfxFx('guardActivate', 1, 0.5, { reverb = 2 })
						sfxFx('laserCue', 0.9, 0.5, { slide = 2.2, slideT = 1.1 }); sfxFx('redElectric', 1, 0.6, { echo = 0.12, fadeAfter = 1.6, fadeT = 0.3 })
						sfx('holeEnergy', 1, 0.8); sfx('lightning', 1, 0.7)
						local SR_ = 38
						local a0 = math.atan2(look.Z, look.X)
						local pts = {}
						for k = 0, 5 do local v = (k * 2) % 5; local a = a0 + v / 5 * math.pi * 2; pts[k + 1] = landC + Vector3.new(math.cos(a) * SR_, 0.15, math.sin(a) * SR_) end
						for k = 1, 5 do
							local p, q = pts[k], pts[k + 1]
							local strip = fxPart({ Material = Enum.Material.Neon, Color = C(255, 120, 60), Transparency = 0.05, Size = Vector3.new(1.4, 0.12, 0.1), CFrame = CFrame.lookAt(p, q) })
							lingering[#lingering + 1] = strip
							task.delay((k - 1) * 0.09, function()
								local L = (q - p).Magnitude
								TweenService:Create(strip, TweenInfo.new(0.09), { Size = Vector3.new(1.4, 0.12, L), CFrame = CFrame.lookAt((p + q) / 2, q) }):Play()
							end)
						end
						for i, rr in ipairs({ SR_ * 1.02, SR_ * 1.12 }) do
							local ring = ringPart(); ring.Color = i == 1 and C(255, 120, 60) or C(255, 220, 170); ring.Transparency = 0.05; ring.Parent = fx
							ring.CFrame = CFrame.new(landC + Vector3.new(0, 0.2, 0)); ring.Size = ringT.Size * 2
							TweenService:Create(ring, TweenInfo.new(0.45, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Size = Vector3.new(ringT.Size.X * rr, ringT.Size.Y * 4, ringT.Size.Z * rr) }):Play()
							lingering[#lingering + 1] = ring
						end
						local column = fxPart({ Shape = Enum.PartType.Cylinder, Material = Enum.Material.Neon, Color = C(255, 235, 210), Transparency = 0.35, Size = Vector3.new(600, 0.5, 0.5),
							CFrame = CFrame.new(landC + Vector3.new(0, 300, 0)) * CFrame.Angles(0, 0, math.rad(90)) })
						TweenService:Create(column, TweenInfo.new(1, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Size = Vector3.new(600, 9, 9), Transparency = 0.15 }):Play()
						local tw = os.clock()
						local acc = 0
						while os.clock() - tw < 1.1 do
							acc += 1
							if acc % 2 == 0 then streaksInto(3, 70) end
							hold(CFrame.new(landPos) * faceL)
							RunService.Heartbeat:Wait()
						end
						task.delay(P.tremble + P.drop, function() if column.Parent then column:Destroy() end end)
					end
					-- trembling over the mark
					local tt = os.clock()
					while os.clock() - tt < P.tremble do
						local el = os.clock() - tt
						local amp = (0.3 + lv * 0.25) * el * 4
						giant.cf = hangCF + Vector3.new(SR:NextNumber(-amp, amp), SR:NextNumber(-0.2, 0.2) * lv, SR:NextNumber(-amp, amp))
						local js = 0.06 * lv * (el / P.tremble)
						cam.CFrame = cam.CFrame * CFrame.new(SR:NextNumber(-js, js), SR:NextNumber(-js, js), 0)
						RunService.Heartbeat:Wait()
					end
					-- the drop
					giant.trail.Enabled = true
					sfx('swoosh', 1, 0.45 - lv * 0.05)
					if lv == 3 then TweenService:Create(cam, TweenInfo.new(P.drop, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { FieldOfView = math.min(115, fov0 + 28) }):Play() end
					local td = os.clock()
					while true do
						local e = math.min(1, (os.clock() - td) / P.drop)
						giant.cf = hangCF:Lerp(finalCF, e * e * e)
						if e >= 1 then break end
						RunService.Heartbeat:Wait()
					end
					giant.cf = finalCF
					giant.trail.Enabled = false
					cur = finalCF
					impact(lv)
					-- it quivers in the ground
					local Q = lv == 3 and 1.1 or 0.4
					local tq = os.clock()
					while os.clock() - tq < Q do
						local el = os.clock() - tq
						local wob = math.max(0, 1 - el / Q)
						giant.cf = finalCF * CFrame.fromAxisAngle(Vector3.xAxis, math.sin(el * 38) * 0.03 * wob)
						RunService.Heartbeat:Wait()
					end
					giant.cf = finalCF
				end
				pcall(function() mark:Destroy() end)
				-- it turns white and shatters into light
				sfxFx('shatter', 1, 0.5, { reverb = 3 }); sfxFx('shatter', 1, 0.9); sfxFx('shatter', 1, 1.3); sfx('crimson', 1, 1.1)
				for _, c in ipairs(giant.parts) do
					TweenService:Create(c, TweenInfo.new(0.15), { Color = Color3.new(1, 1, 1) }):Play()
					c.Material = Enum.Material.Neon
				end
				task.wait(0.15)
				giant.free = true
				local finalCF = cur
				local axisPos, axisDir = finalCF.Position, finalCF.UpVector
				for _, c in ipairs(giant.parts) do
					local rel = c.Position - axisPos
					local out = rel - axisDir * rel:Dot(axisDir)
					out = (out.Magnitude > 0.1 and out.Unit or Vector3.new(SR:NextNumber(-1, 1), 0, SR:NextNumber(-1, 1)).Unit) * SR:NextNumber(30, 90)
					TweenService:Create(c, TweenInfo.new(SR:NextNumber(0.8, 1.3), Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
						{ CFrame = c.CFrame * CFrame.Angles(SR:NextNumber(-3, 3), SR:NextNumber(-3, 3), 0) + out + Vector3.new(0, SR:NextNumber(10, 40), 0), Transparency = 1, Size = c.Size * 0.4 }):Play()
				end
				for k = 0, 5 do
					sparkle(finalCF * Vector3.new(0, (-CY + k / 5 * LEN) * giant.scale * 0.9, 0), ColorSequence.new(Color3.new(1, 1, 1), C(255, 170, 90)), 50, NumberRange.new(20, 50), 1.6)
				end
				shake(1.4, 14)
				for _, p in ipairs(lingering) do if p.Parent then fadeOut(p, 1.2) end end
				task.wait(1.3)
				pcall(function() cam.FieldOfView = fov0 end)
			else
				giant.trail.Enabled = false
				-- 6) every spot a blade struck erupts
				sfx('bang'); sfx('judgement'); sfxFx('nuke', 0.8, 1.1, { reverb = 2 })
				IMPACTS.nova(ground, C(230, 210, 255), 9)
				crater(ground, C(200, 160, 255), 10)
				IMPACTS.shockwave(ground, C(200, 160, 255), 8)
				shake(2.6, 28)
				ULT_LITE = true
				for i, b in ipairs(blades) do
					task.delay(0.08 + (i - 1) * 0.035, function()
						IMPACTS.pillar(b.target, (i % 2 == 0) and C(190, 140, 255) or C(255, 235, 200), 2.4)
						sfx('boom', 0.6, SR:NextNumber(0.9, 1.2), 0.05)
					end)
				end
				-- the giant sword shrinks and flies back to you
				task.wait(0.35)
				local gFrom = giant.cf
				local t6 = os.clock()
				while true do
					local e = math.min(1, (os.clock() - t6) / 0.35)
					local _, ps = weaponParts()
					local home = (ps[1] and ps[1]:FindFirstChildOfClass('Weld') and ps[1]:FindFirstChildOfClass('Weld').Part0)
					local homeCF = home and home.CFrame * CFrame.new(0, CY, 0) or gFrom
					setScale(giant, BIGS + (1 - BIGS) * easeIO(e))
					giant.cf = gFrom:Lerp(homeCF, easeIO(e))
					if e >= 1 then break end
					RunService.Heartbeat:Wait()
				end
			end
			task.wait(0.4)
		end)
		ULT_LITE = false
		if not ok then warn('[MeshForge] orrery ultimate V: ' .. tostring(err)) end
		if conn then pcall(function() conn:Disconnect() end) end
		pcall(function() folder:Destroy() end)
		for _, ln in ipairs(links) do pcall(function() ln:Destroy() end) end
		for k, v in pairs(hidden) do
			pcall(function() if k:IsA('BasePart') then k.LocalTransparencyModifier = v else k.Enabled = true end end)
		end
		if not pinned then pcall(function() root.AssemblyLinearVelocity = Vector3.zero end) end
		pcall(function() TweenService:Create(cc, TweenInfo.new(0.8), { Brightness = 0, TintColor = Color3.new(1, 1, 1), Contrast = 0, Saturation = 0 }):Play() end)
		Debris:AddItem(cc, 1)
		sfx('portal', 0.7, 1.3)
		task.wait(0.3)
		if G.MFOrreryAura then restoreAura(G.MFOrreryAura) end
		ultimateOn = false
		G.MFOrreryUltimate = false
	end)
	return true
end

-- the ultimate is an even pick between Conjunction, Big Bang, Colossus, Starblade Storm and Blade Storm II
-- ... except a 3% chance (G.MFOrreryUlt3Chance) of the rare Dying Sun
local ULTS = { { name = 'Grand Conjunction', fn = ultConjunction }, { name = 'Big Bang', fn = ultBigBang }, { name = 'Dying Sun', fn = ultDyingSun }, { name = 'Colossus', fn = ultColossus }, { name = 'Starblade Storm', fn = ultStarblade }, { name = 'Blade Storm II', fn = function(r) return ultStarblade(r, true) end } }
local function ultimate(root, force)
	local pick = force and ULTS[force]
		or (SR:NextNumber() < (tonumber(G.MFOrreryUlt3Chance) or 0.03) and ULTS[3])
		or ULTS[({ 1, 2, 4, 5, 6 })[SR:NextInteger(1, 5)]]
	local ok = pick.fn(root)
	if ok then G.MFOrreryLastUltimate = pick.name end
	return ok
end

S.orreryPlanetSmash = function()
	local ch = lp.Character
	return planetSmash(ch and ch:FindFirstChild('HumanoidRootPart'))
end
S.orreryUltimate = function(force)
	local ch = lp.Character
	return ultimate(ch and ch:FindFirstChild('HumanoidRootPart'), force)
end
S.orreryPlanetsLeft = planetsLeft
-- every ultimate AT THE SAME TIME, for fun: nobody lifts you (they would fight over your character),
-- the rest just piles up on top of each other
S.orreryUltimateAllAtOnce = function()
	local ch = lp.Character
	local root = ch and ch:FindFirstChild('HumanoidRootPart')
	if not root or not G.MFOrreryAura then return false end
	G.MFOrreryAllAtOnce = true
	local n = 0
	for _, u in ipairs(ULTS) do
		ultimateOn = false
		local ok, res = pcall(u.fn, root)
		if ok and res then n += 1 end
	end
	G.MFOrreryAllAtOnce = nil
	G.MFOrreryLastUltimate = 'ALL OF THEM'
	return n
end
-- every ultimate back to back, building up to the biggest (stops if the Orrery is unequipped)
S.orreryUltimateAll = function()
	if G.MFOrreryAllRunning then return false end
	G.MFOrreryAllRunning = true
	task.spawn(function()
		local ok, err = pcall(function()
			local function waitFree()
				local t = os.clock()
				while G.MFOrreryUltimate and os.clock() - t < 30 do task.wait(0.1) end
			end
			for _, idx in ipairs({ 1, 2, 4, 5, 3, 6 }) do
				if G.MeshForgeDesign ~= DESIGN or G.MFOrreryAllStop then break end
				waitFree()
				local ch = lp.Character
				ultimate(ch and ch:FindFirstChild('HumanoidRootPart'), idx)
				task.wait(0.3)
				waitFree()
				task.wait(0.5)
			end
		end)
		if not ok then warn('[MeshForge] all ultimates: ' .. tostring(err)) end
		G.MFOrreryAllRunning = false
		G.MFOrreryAllStop = nil
	end)
	return true
end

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
	elseif m == 'path' then
		local s = math.min(1, el / O.dur)
		local ok, pf = pcall(O.path, s, el, root)
		if not ok then warn('[MeshForge] orrery attack: ' .. tostring(pf)); pf = orbitFrame(now) end
		local b = math.min(1, el / 0.1)
		F = b < 1 and O.from:Lerp(pf, ease(b)) or pf
		for _, ev in ipairs(O.events) do
			if not ev.done and s >= ev.at then
				ev.done = true
				local ok2, err = pcall(ev.fn, F, root)
				if not ok2 then warn('[MeshForge] orrery attack fx: ' .. tostring(err)) end
			end
		end
		if s >= 1 then throwTrail.Enabled = false; O.mode = 'return'; O.t0 = now; O.from = F end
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
-- ---------- extra orbit attacks (scripted flight paths) ----------
-- each returns: duration, path(s 0..1, elapsed, root) -> CFrame of the blade middle, timed fx events, body gesture
local STAR = ColorSequence.new(Color3.new(1, 1, 1), C(180, 140, 255))
local function flatLook(root) local l = root.CFrame.LookVector; l = Vector3.new(l.X, 0, l.Z); return l.Magnitude > 0.01 and l.Unit or Vector3.zAxis end
local function tipOf(F) return F.Position + F.UpVector * (10.7 - CY) end
local ATTACKS = {}
-- Spiral Drill: corkscrews forward in a tightening helix, spinning like a drill, bursts at full reach
ATTACKS.spiral = function(root)
	local look = flatLook(root); local side = look:Cross(Vector3.yAxis).Unit; local up = side:Cross(look).Unit
	local origin = root.Position + Vector3.new(0, 1.5, 0)
	return 0.5, function(s, el)
		local e = easeIO(s); local a = el * 24
		local rad = 2.4 * (1 - e) + 0.25
		local pos = origin + look * (1 + e * (REACH + 2)) + (side * math.cos(a) + up * math.sin(a)) * rad
		return bladeFrame(pos, look, a * 1.6)
	end, {
		{ at = 0.15, fn = function() throwTrail.Enabled = true end },
		{ at = 0.92, fn = function(F) impact(tipOf(F), look); sparkle(tipOf(F), STAR, 26, NumberRange.new(6, 14), 0.3) end },
	}, 'lunge'
end
-- Boomerang: spins flat out in a wide loop in front of you and curves back in from the other side
ATTACKS.boomerang = function(root)
	local look = flatLook(root); local side = look:Cross(Vector3.yAxis).Unit
	local sgn = rng:NextNumber() < 0.5 and -1 or 1
	local origin = root.Position + Vector3.new(0, 1.4, 0)
	return 0.75, function(s, el)
		local a = s * math.pi * 2
		local pos = origin + look * (math.sin(a * 0.5) * (REACH - 1)) + side * (math.sin(a) * 6.5 * sgn) + Vector3.new(0, math.sin(a) * 1.2, 0)
		local dir = (CFrame.Angles(0, el * 28 * sgn, 0) * CFrame.lookAt(Vector3.zero, look)).LookVector
		return bladeFrame(pos, dir, math.rad(90))
	end, {
		{ at = 0.05, fn = function() throwTrail.Enabled = true end },
		{ at = 0.3, fn = function(F) cosmicSlashAt(F.Position, look, 1.1) end },
		{ at = 0.5, fn = function(F) impact(F.Position, look); shake(0.15, 5) end },
		{ at = 0.7, fn = function(F) cosmicSlashAt(F.Position, -look, 1.1) end },
	}, 'sweep'
end
-- Meteor Fall: shoots straight up, hangs spinning among the stars, then dives point-first into the ground
ATTACKS.meteor = function(root)
	local look = flatLook(root)
	local spot = root.Position + look * 9
	local ground = groundBelow(spot) or (spot - Vector3.new(0, 3, 0))
	local top = ground + Vector3.new(0, 18, 0)
	local stuck = ground + Vector3.new(0, CY - 2.2, 0)
	local down = (-Vector3.yAxis + look * 0.05).Unit
	return 1.0, function(s, el, r)
		if s < 0.4 then
			local e = ease(s / 0.4)
			return bladeFrame((r.Position + Vector3.new(0, 2, 0)):Lerp(top, e), (Vector3.yAxis + look * 0.02).Unit, el * 30)
		elseif s < 0.55 then
			local e = easeIO((s - 0.4) / 0.15) -- flips over to point down
			local th = math.pi * e
			return bladeFrame(top, Vector3.yAxis * math.cos(th) + look * math.sin(th) + look * 0.02, el * 12)
		elseif s < 0.72 then
			local e = (s - 0.55) / 0.17
			return bladeFrame(top:Lerp(stuck, e * e), down, 0)
		end
		local w = math.max(0, 1 - (s - 0.72) / 0.15)
		return bladeFrame(stuck + look * math.sin(el * 70) * 0.1 * w, down, 0)
	end, {
		{ at = 0.05, fn = function() throwTrail.Enabled = true end },
		{ at = 0.42, fn = function(F) sparkle(F.Position, STAR, 30, NumberRange.new(3, 8), 0.4) end },
		{ at = 0.72, fn = function() crater(ground, C(200, 150, 255), 5); impact(ground + Vector3.new(0, 0.5, 0), Vector3.yAxis); shake(0.35, 8) end },
	}, 'lunge'
end
-- Whirlwind: two fast tight circles around you, blade pointing out, slicing everything around
ATTACKS.whirl = function(root)
	local look = flatLook(root)
	local a0 = math.atan2(look.X, look.Z)
	local sgn = rng:NextNumber() < 0.5 and -1 or 1
	local evs = { { at = 0.02, fn = function() throwTrail.Enabled = true end } }
	for i = 1, 4 do
		evs[#evs + 1] = { at = i / 4 - 0.05, fn = function(F, r)
			local d = F.UpVector * Vector3.new(1, 0, 1)
			if d.Magnitude > 0.01 then cosmicSlashAt(r.Position + Vector3.new(0, 1.3, 0) + d.Unit * 4, d.Unit, 1.2) end
		end }
	end
	evs[#evs + 1] = { at = 0.99, fn = function() shake(0.15, 4) end }
	return 0.65, function(s, el, r)
		local a = a0 + easeIO(s) * math.pi * 4 * sgn
		local d = Vector3.new(math.sin(a), -0.05, math.cos(a))
		return bladeFrame(r.Position + Vector3.new(0, 1.3, 0) + d.Unit * (CY + 1.4), d, math.rad(90))
	end, evs, 'sweep'
end
-- Rising Arc: comes up out of the ground in front of you and slices up in a huge vertical crescent
ATTACKS.uppercut = function(root)
	local look = flatLook(root)
	local hub = root.Position + look * 3 + Vector3.new(0, 1, 0)
	return 0.55, function(s, el)
		local th = math.rad(-110 + 200 * easeIO(s))
		local d = look * math.cos(th) + Vector3.yAxis * math.sin(th)
		return bladeFrame(hub + d * (CY + 0.6), d, 0)
	end, {
		{ at = 0.05, fn = function() throwTrail.Enabled = true end },
		{ at = 0.45, fn = function(F) cosmicSlashAt(hub + look * 4, look, 1.5); impact(tipOf(F), (look + Vector3.yAxis).Unit); shake(0.2, 6) end },
		{ at = 0.9, fn = function(F) sparkle(tipOf(F), STAR, 20, NumberRange.new(4, 9), 0.3) end },
	}, 'lunge'
end
-- Starfall Triple: three dives from above-left, above-right and straight overhead into one spot
ATTACKS.triple = function(root)
	local look = flatLook(root); local side = look:Cross(Vector3.yAxis).Unit
	local target = root.Position + look * 10 + Vector3.new(0, 0.5, 0)
	local starts = {
		target - side * 9 + Vector3.new(0, 8, 0) - look * 3,
		target + side * 9 + Vector3.new(0, 8, 0) - look * 3,
		target + Vector3.new(0, 13, 0) - look * 5,
	}
	local evs = { { at = 0.02, fn = function() throwTrail.Enabled = true end } }
	for i = 1, 3 do
		evs[#evs + 1] = { at = i / 3 - 0.06, fn = function() impact(target, (target - starts[i]).Unit); shake(0.15 + i * 0.05, 5) end }
	end
	return 0.8, function(s, el)
		local i = math.min(3, math.floor(s * 3) + 1)
		local f = math.clamp(s * 3 - (i - 1), 0, 1)
		local dir = (target - starts[i]).Unit
		local endPos = target - dir * (10.7 - CY)
		return bladeFrame(starts[i]:Lerp(endPos, math.min(1, f / 0.8) ^ 2), dir, el * 10)
	end, evs, 'lunge'
end
local KINDS = { 'lunge', 'sweep', 'quick', 'spiral', 'boomerang', 'meteor', 'whirl', 'uppercut', 'triple' }
-- fully random, except one attack can show up at most twice in a row (tracked across combos too)
local lastKind, runLen = nil, 0
local function buildCombo()
	local out, total = {}, rng:NextInteger(3, 6)
	while #out < total do
		local pick = KINDS[rng:NextInteger(1, #KINDS)]
		while pick == lastKind and runLen >= 2 do pick = KINDS[rng:NextInteger(1, #KINDS)] end
		if pick == lastKind then runLen += 1 else lastKind, runLen = pick, 1 end
		out[#out + 1] = pick
	end
	return out
end
S.orreryComboTest = function(n) local all = {} for _ = 1, n do for _, k in ipairs(buildCombo()) do all[#all + 1] = k end end return all end
S.orreryCombo = function() return seq, seqI end -- for testing
local function throw(root, fromQueue)
	local now = os.clock()
	if not fromQueue and now - lastThrow < 0.12 then return end
	lastThrow = now
	lastSwingAt = now
	local busy = O.mode == 'recall' or O.mode == 'fly' or O.mode == 'sweepIn' or O.mode == 'sweep' or O.mode == 'path'
	if busy or O.mode == 'hit' then O.queued = root return end
	if now - lastCombo > 1.6 or seqI >= #seq then seq = buildCombo(); seqI = 0 end
	lastCombo = now
	combo += 1
	seqI += 1
	local kind = seq[seqI]
	if kind == 'quick' then stabI += 1 else stabI = 0 end
	O.k = kind == 'quick' and 0.55 or 1
	G.MFOrreryLastAttack = kind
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
	if ATTACKS[kind] then
		local dur, path, evs, g = ATTACKS[kind](root)
		O.dur, O.path, O.events = dur, path, evs
		O.from = O.cur or path(0, 0, root)
		O.mode = 'path'; O.t0 = now
		gesture(g)
		return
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
-- Starlight Waltz (classic Orrery M1 combo) effects
local WSTAR = ColorSequence.new(Color3.new(1, 1, 1), C(140, 170, 255))
EV.comet = function(root) pcall(comet, root) end
EV.starSlash = function(root) pcall(cosmicSlash, root) end
EV.starburst = function(root)
	local look = root.CFrame.LookVector
	local p = root.Position + look * 7 + Vector3.new(0, 1.2, 0)
	sparkle(p, WSTAR, 22, NumberRange.new(5, 12), 0.3)
	pcall(impact, p, look)
end
EV.starfall = function(root)
	local look = root.CFrame.LookVector
	local spot = root.Position + Vector3.new(look.X, 0, look.Z) * 3
	local g = groundBelow(spot) or (spot - Vector3.new(0, 3, 0))
	crater(g, C(140, 170, 255), 4)
	pcall(IMPACTS.shockwave, g, C(140, 170, 255), 2.2)
	pcall(IMPACTS.pillar, g, C(170, 190, 255), 1.6)
	pcall(cosmicSlashAt, g + Vector3.new(0, 1, 0), Vector3.new(look.X, 0, look.Z).Unit, 1.6)
	sparkle(g + Vector3.new(0, 1, 0), WSTAR, 50, NumberRange.new(8, 20), 0.4)
	shake(0.7, 12)
end
S.orreryAttacks = ATTACKS

-- ---------- Solar Scepter laser ----------
-- with 'Solar Scepter' equipped the staff is hidden and a huge sun floats above your head instead.
-- Holding left click fires a continuous laser from that sun toward your mouse cursor; it follows the cursor
-- while held. After 5s of holding the beam charges up and swells, and once fully charged it burns blue-hot.
-- Visual only (no damage). No swing animations play while it's equipped.
do
	local SOLAR = 'Solar Scepter'
	local TEX_FIRE = 'rbxasset://textures/particles/fire_main.dds'
	-- looped beam sounds: made here, not through sfx(), which auto-deletes every sound after 15s
	local function loopSfx(name, vol, pitch)
		if G.MFOrrerySfx == false then return end
		local def = SFX[name]; if not def then return end
		local snd = Instance.new('Sound')
		snd.SoundId = 'rbxassetid://' .. def[1]
		snd.Volume = def[2] * (vol or 1) * (tonumber(G.MFOrrerySfxVolume) or 1)
		snd.PlaybackSpeed = pitch or 1; snd.Looped = true
		snd.Parent = game:GetService('SoundService')
		snd:Play()
		return snd
	end
	local UIS = game:GetService('UserInputService')
	if G.MFSolarConns then for _, c in ipairs(G.MFSolarConns) do pcall(function() c:Disconnect() end) end end
	if G.MFSolarStop then pcall(G.MFSolarStop) end
	if G.MFSolarSunKill then pcall(G.MFSolarSunKill) end
	G.MFSolarConns = {}
	local GOLD = { core = C(255, 255, 235), mid = C(255, 200, 70), outer = C(255, 90, 20), ember = C(255, 140, 30), sun = C(255, 235, 150), shell = C(255, 120, 20) }
	local BLUE = { core = C(240, 250, 255), mid = C(110, 200, 255), outer = C(50, 80, 255), ember = C(150, 220, 255), sun = C(210, 235, 255), shell = C(70, 120, 255) }
	local GREEN = { core = C(240, 255, 240), mid = C(90, 255, 120), outer = C(20, 200, 60), ember = C(170, 255, 140), sun = C(215, 255, 215), shell = C(40, 220, 80) }
	-- colour at a point on the gold -> blue -> green path (b = blue amount, g = green amount)
	local function palAt(b, g)
		local t = {}
		for k, v in pairs(GOLD) do t[k] = v:Lerp(BLUE[k], b):Lerp(GREEN[k], g) end
		return t
	end
	-- a jagged lightning bolt from the sky down to a point
	local function skyBolt(target, col, w)
		local top = target + Vector3.new(SR:NextNumber(-25, 25), SR:NextNumber(110, 160), SR:NextNumber(-25, 25))
		local prev = top
		for i = 1, 8 do
			local p = top:Lerp(target, i / 8) + (i < 8 and Vector3.new(SR:NextNumber(-7, 7), 0, SR:NextNumber(-7, 7)) or Vector3.zero)
			local L = (p - prev).Magnitude
			local seg = fxPart({ Material = Enum.Material.Neon, Color = col, Size = Vector3.new(w, w, L), CFrame = CFrame.lookAt((prev + p) / 2, p) })
			fadeOut(seg, 0.3)
			prev = p
		end
	end

	-- ===== the floating sun =====
	local sunObj
	local function killSun()
		if sunObj then
			for _, p in ipairs(sunObj.parts) do pcall(function() p:Destroy() end) end
			sunObj = nil
		end
		local f = workspace.CurrentCamera:FindFirstChild('MFSolarSun'); if f then f:Destroy() end
	end
	G.MFSolarSunKill = killSun
	local function buildSun()
		killSun()
		local K = tonumber(G.MFSolarSunScale) or 5
		local folder = Instance.new('Folder'); folder.Name = 'MFSolarSun'; folder.Parent = workspace.CurrentCamera
		local o = { K = K, parts = { folder }, swell = 1, t0 = os.clock(), pos = nil, blue = 0 }
		local function ball(r, col, tr)
			local p = Instance.new('Part'); p.Shape = Enum.PartType.Ball; p.Material = Enum.Material.Neon; p.Color = col; p.Transparency = tr
			p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.CastShadow = false
			p.Size = Vector3.one * r * 2; p.Parent = folder
			o.parts[#o.parts + 1] = p
			return p
		end
		o.core = ball(0.62 * K, GOLD.sun, 0); o.coreR = 0.62 * K
		o.shell = ball(0.85 * K, GOLD.shell, 0.55); o.shellR = 0.85 * K
		o.haze = ball(1.15 * K, GOLD.outer, 0.85); o.hazeR = 1.15 * K
		local light = Instance.new('PointLight'); light.Color = GOLD.mid; light.Range = 45; light.Brightness = 3; light.Parent = o.core; o.light = light
		local fire = Instance.new('ParticleEmitter')
		fire.Texture = TEX_FIRE; fire.Color = ColorSequence.new(C(255, 250, 210), C(255, 70, 0)); fire.LightEmission = 1; fire.LightInfluence = 0
		fire.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.9 * K), NumberSequenceKeypoint.new(1, 0.1 * K) })
		fire.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) })
		fire.Lifetime = NumberRange.new(0.4, 0.9); fire.Speed = NumberRange.new(0.4 * K, 1 * K); fire.Rate = 50
		fire.SpreadAngle = Vector2.new(180, 180); fire.Acceleration = Vector3.new(0, 0.6 * K, 0); fire.Parent = o.core; o.fire = fire
		-- coronas: two crowns of flare spikes spinning opposite ways
		o.coronas = {}
		for ring = 1, 2 do
			local b = M.newBuilder(Enum.Material.Neon)
			local n = ring == 1 and 14 or 10
			for k = 0, n - 1 do
				local a = k / n * math.pi * 2
				local d = Vector3.new(math.cos(a), 0, math.sin(a))
				local len = ((k % 2 == 0) and (ring == 1 and 0.85 or 0.6) or 0.4) * K
				local base = d * 0.8 * K
				b:tube({ base, base + d * len * 0.5, base + d * len }, { { 0, 0.07 * K }, { 0.7, 0.05 * K }, { 1, 0 } }, (k % 2 == 0) and C(255, 210, 70) or C(255, 100, 20), { seg = 6, sub = 1 })
			end
			local mp = meshOf(b); mp.Name = 'Corona'; mp.Parent = folder
			o.parts[#o.parts + 1] = mp
			o.coronas[ring] = { part = mp, speed = ring == 1 and 1.2 or -1.8, tilt = ring == 1 and CFrame.identity or CFrame.Angles(math.rad(90), 0, 0), size = mp.Size }
		end
		-- three worlds on tilted orbits, with their orbit lines
		o.planets = {}
		for k, spec in ipairs({ { 1.45, 1.6, 25, C(120, 200, 255), 0.11 }, { 1.8, -1.1, -40, C(255, 110, 70), 0.14 }, { 2.15, 0.75, 65, C(210, 160, 255), 0.1 } }) do
			local R = spec[1] * K
			local pl = ball(spec[5] * K, spec[4], 0)
			local lb = M.newBuilder(Enum.Material.Neon); lb.transparency = 0.6
			torus(lb, Vector3.zero, R, 0.012 * K, 64, 3, spec[4])
			local line = meshOf(lb); line.Name = 'Orbit'; line.Parent = folder
			o.parts[#o.parts + 1] = line
			o.planets[k] = { part = pl, line = line, R = R, speed = spec[2], tilt = CFrame.Angles(math.rad(spec[3]), 0, math.rad(spec[3] * 0.5)), phase = k * 2 }
		end
		sunObj = o
		return o
	end
	-- recolour the sun between gold (0) and blue-hot (1)
	local function tintSun(o, b, g)
		g = g or 0
		o.blue = b; o.green = g
		local P = palAt(b, g)
		o.core.Color = P.sun; o.shell.Color = P.shell; o.haze.Color = P.outer; o.light.Color = P.mid
		o.fire.Color = ColorSequence.new(C(255, 250, 210):Lerp(C(235, 245, 255), b):Lerp(C(235, 255, 235), g), C(255, 70, 0):Lerp(C(40, 90, 255), b):Lerp(C(20, 220, 60), g))
		for _, c in ipairs(o.coronas) do c.part.Color = Color3.new(1, 1, 1):Lerp(C(150, 200, 255), b):Lerp(C(150, 255, 160), g) end
	end
	-- hide the held staff (and its fx) while the sun floats
	local function hideHeld()
		local ci = workspace:FindFirstChild('CharacterItems')
		local f = ci and ci:FindFirstChild(tostring(lp.UserId))
		local w = f and f:FindFirstChild('RightWeapon')
		if not w then return end
		for _, d in ipairs(w:GetDescendants()) do
			if d:IsA('BasePart') and d:GetAttribute('_MeshForge') then d.LocalTransparencyModifier = 1
			elseif (d:IsA('ParticleEmitter') or d:IsA('PointLight') or d:IsA('Trail')) and d.Parent:GetAttribute('_MeshForge') then d.Enabled = false end
		end
	end
	local lastHide = 0
	G.MFSolarConns[#G.MFSolarConns + 1] = RunService.RenderStepped:Connect(function(dt)
		local ch = lp.Character
		local head = ch and ch:FindFirstChild('Head')
		if G.MeshForgeDesign ~= SOLAR or not G.MeshForgeConn or not head then if sunObj then killSun() end return end
		local o = sunObj or buildSun()
		local now = os.clock()
		if now - lastHide > 0.5 then lastHide = now; hideHeld() end
		local t = now - o.t0
		local want = head.Position + Vector3.new(0, (tonumber(G.MFSolarSunHeight) or 20) + math.sin(t * 1.6) * 0.5, 0) -- studs above your head
		o.pos = o.pos and o.pos:Lerp(want, 1 - math.exp(-dt * 8)) or want
		local s = o.swell * (1 + math.sin(t * 3) * 0.04)
		local c = o.pos
		o.core.Size = Vector3.one * o.coreR * 2 * s; o.core.CFrame = CFrame.new(c)
		o.shell.Size = Vector3.one * o.shellR * 2 * s * (1 + math.sin(t * 2.2 + 1) * 0.05); o.shell.CFrame = CFrame.new(c)
		o.haze.Size = Vector3.one * o.hazeR * 2 * s * (1 + math.sin(t * 1.3) * 0.06); o.haze.CFrame = CFrame.new(c)
		for _, cr in ipairs(o.coronas) do
			cr.part.Size = cr.size * s
			cr.part.CFrame = CFrame.new(c) * cr.tilt * CFrame.Angles(0, t * cr.speed * (1 + (o.spin or 0)), 0)
		end
		for _, pl in ipairs(o.planets) do
			local a = t * pl.speed * (1 + (o.spin or 0)) + pl.phase
			pl.part.CFrame = CFrame.new(c + pl.tilt:VectorToWorldSpace(Vector3.new(math.cos(a), 0, math.sin(a)) * pl.R * s))
			pl.line.Size = Vector3.new(pl.R * 2, pl.line.Size.Y, pl.R * 2) * Vector3.new(s, 1, s)
			pl.line.CFrame = CFrame.new(c) * pl.tilt
		end
	end)

	-- ===== the laser =====
	local rayParams = RaycastParams.new(); rayParams.FilterType = Enum.RaycastFilterType.Exclude
	local function filter() return { lp.Character, workspace.CurrentCamera, workspace:FindFirstChild('CharacterItems'), workspace:FindFirstChild('MFOrreryOrbit') } end
	local function cursorTarget()
		local cam = workspace.CurrentCamera
		local mp = UIS:GetMouseLocation()
		local ray = cam:ViewportPointToRay(mp.X, mp.Y)
		rayParams.FilterDescendantsInstances = filter()
		local hit = workspace:Raycast(ray.Origin, ray.Direction * 900, rayParams)
		if hit then return hit.Position, hit.Normal, true end
		return ray.Origin + ray.Direction * 600, nil, false
	end
	local function cyl(col, t)
		return fxPart({ Shape = Enum.PartType.Cylinder, Material = Enum.Material.Neon, Color = col, Transparency = t, Size = Vector3.one })
	end
	local function blastRing(pos, up, col, from, to, t)
		local ring = ringPart(); ring.Color = col; ring.Transparency = 0.15
		ring.CFrame = CFrame.lookAt(pos + up * 0.2, pos + up * 2) * CFrame.Angles(math.rad(-90), 0, 0)
		ring.Size = Vector3.new(ringT.Size.X * from, ringT.Size.Y, ringT.Size.Z * from); ring.Parent = fx
		TweenService:Create(ring, TweenInfo.new(t, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = Vector3.new(ringT.Size.X * to, ringT.Size.Y * 0.4, ringT.Size.Z * to), Transparency = 1 }):Play()
		Debris:AddItem(ring, t + 0.05)
	end

	local active
	local function stop(now)
		local st = active; if not st then return end
		active = nil
		if st.conn then st.conn:Disconnect() end
		G.MFSolarFiring = false
		for _, s in ipairs(st.loops) do
			if s.Parent then
				TweenService:Create(s, TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { PlaybackSpeed = s.PlaybackSpeed * 0.3, Volume = 0 }):Play()
				Debris:AddItem(s, 0.55)
			end
		end
		if not now then sfxFx('shadowBeam', 0.5, 0.7, { slide = 0.35, slideT = 0.4, fadeAfter = 0.25, fadeT = 0.2 }) end
		for _, p in ipairs(st.beam) do
			if p.Parent then
				TweenService:Create(p, TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Size = Vector3.new(p.Size.X, 0.05, 0.05), Transparency = 1 }):Play()
				Debris:AddItem(p, 0.3)
			end
		end
		for _, p in ipairs(st.extra) do if p.Parent then fadeOut(p, 0.3) end end
		-- the sun settles back to gold and normal size
		local o = sunObj
		if o then
			local b0, g0, s0 = o.blue, o.green or 0, o.swell
			task.spawn(function()
				local t0 = os.clock()
				while os.clock() - t0 < 0.8 and sunObj == o and not active do
					local k = (os.clock() - t0) / 0.8
					o.swell = s0 + (1 - s0) * k; o.spin = (o.spin or 0) * (1 - k)
					tintSun(o, b0 * (1 - k), g0 * (1 - k))
					task.wait()
				end
				if sunObj == o and not active then o.swell = 1; o.spin = 0; tintSun(o, 0, 0) end
			end)
		end
	end
	G.MFSolarStop = function() stop(true) end

	local function start()
		if active or G.MeshForgeDesign ~= SOLAR then return end
		local o = sunObj; if not o or not o.pos then return end
		local ch = lp.Character
		local root = ch and ch:FindFirstChild('HumanoidRootPart'); if not root then return end
		G.MFSolarFiring = true
		local st = { loops = {}, beam = {}, extra = {}, lastBurn = 0, lastBlast = 0, lastHit = 0, lastCrater = 0, phase = 0 }
		active = st
		local K = o.K / 5
		sfx('orbStart', 0.8, 1.15, 0)
		sfxFx('rubShoot', 1, 1, { distort = 0.25 })
		sparkle(o.pos, ColorSequence.new(GOLD.core, GOLD.outer), 30, NumberRange.new(10, 22), 0.6)
		local flare = fxPart({ Shape = Enum.PartType.Ball, Material = Enum.Material.Neon, Color = GOLD.mid, Transparency = 0.2, Size = Vector3.one * o.hazeR * 2, CFrame = CFrame.new(o.pos) })
		TweenService:Create(flare, TweenInfo.new(0.35), { Size = Vector3.one * o.hazeR * 4, Transparency = 1 }):Play(); Debris:AddItem(flare, 0.4)
		for _, spec in ipairs({ { 'burnLoop', 0.9, 1.0 }, { 'spray', 0.6, 1.15 }, { 'elecLoop', 0.5, 1.0 } }) do
			local s = loopSfx(spec[1], spec[2], spec[3])
			if s then
				local d = Instance.new('DistortionSoundEffect'); d.Level = 0.3; d.Parent = s
				st.loops[#st.loops + 1] = s; s:SetAttribute('basePitch', spec[3]); s:SetAttribute('baseVol', s.Volume)
			end
		end
		local core = cyl(GOLD.core, 0)
		local mid = cyl(GOLD.mid, 0.35)
		local outer = cyl(GOLD.outer, 0.72)
		st.beam = { core, mid, outer }
		local hitGlow = fxPart({ Shape = Enum.PartType.Ball, Material = Enum.Material.Neon, Color = GOLD.mid, Transparency = 0.25, Size = Vector3.one * 3 })
		local light = Instance.new('PointLight'); light.Color = GOLD.mid; light.Range = 35; light.Brightness = 6; light.Parent = hitGlow
		local spray = Instance.new('ParticleEmitter')
		spray.Texture = TEX_SPARK; spray.Color = ColorSequence.new(GOLD.core, GOLD.outer); spray.LightEmission = 1; spray.LightInfluence = 0
		spray.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 0) })
		spray.Speed = NumberRange.new(12, 30); spray.Lifetime = NumberRange.new(0.25, 0.6); spray.SpreadAngle = Vector2.new(70, 70)
		spray.Acceleration = Vector3.new(0, -40, 0); spray.Rate = 140; spray.Parent = hitGlow
		local smoke = Instance.new('ParticleEmitter')
		smoke.Texture = 'rbxasset://textures/particles/smoke_main.dds'; smoke.Color = ColorSequence.new(C(90, 60, 50), C(30, 25, 25))
		smoke.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2), NumberSequenceKeypoint.new(1, 7) })
		smoke.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 1) })
		smoke.Speed = NumberRange.new(2, 5); smoke.Lifetime = NumberRange.new(0.8, 1.6); smoke.Rate = 18; smoke.Acceleration = Vector3.new(0, 6, 0); smoke.Parent = hitGlow
		st.extra = { hitGlow }
		local tgt = (cursorTarget())
		local fireT = 0
		local CHARGE_AT = tonumber(G.MFSolarChargeAt) or 5
		local CHARGE_LEN = tonumber(G.MFSolarChargeTime) or 2
		local GREEN_AT = CHARGE_AT + CHARGE_LEN + (tonumber(G.MFSolarGreenAfter) or 4) -- 3rd stage starts charging
		local GREEN_LEN = tonumber(G.MFSolarGreenTime) or 2
		st.conn = RunService.RenderStepped:Connect(function(dt)
			if active ~= st then return end
			if G.MeshForgeDesign ~= SOLAR or sunObj ~= o or not root.Parent then stop() return end
			fireT += dt
			local now = os.clock()
			-- charge: 0 until CHARGE_AT seconds, then climbs to 1 over CHARGE_LEN
			local charge = math.clamp((fireT - CHARGE_AT) / CHARGE_LEN, 0, 1)
			if st.phase == 0 and fireT >= CHARGE_AT then
				st.phase = 1
				-- charge-up: a power-up surge, wind rushing in, and an energy hum climbing in pitch
				sfxFx('chargeUp', 1, 0.85, { reverb = 1.5 })
				sfxFx('windRush', 0.9, 0.9, { slide = 1.3, slideT = CHARGE_LEN, fadeAfter = CHARGE_LEN, fadeT = 0.2 })
				sfxFx('holeEnergy', 0.8, 0.8, { slide = 1.7, slideT = CHARGE_LEN, fadeAfter = CHARGE_LEN, fadeT = 0.2 })
				sparkle(o.pos, ColorSequence.new(GOLD.core, GOLD.mid), 40, NumberRange.new(14, 30), 0.7)
			end
			if st.phase == 1 and charge >= 1 then
				st.phase = 2 -- fully charged: blue-hot
				sfxFx('beamBlast', 1, 0.8, { distort = 0.5, reverb = 2 })
				sfx('nuke', 0.6, 1.2, 0)
				sfxFx('crimson', 0.8, 0.7, { echo = 0.15 })
				shake(0.8, 14)
				local flash = fxPart({ Shape = Enum.PartType.Ball, Material = Enum.Material.Neon, Color = BLUE.mid, Transparency = 0.1, Size = Vector3.one * o.hazeR * 2, CFrame = CFrame.new(o.pos) })
				TweenService:Create(flash, TweenInfo.new(0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = Vector3.one * o.hazeR * 8, Transparency = 1 }):Play(); Debris:AddItem(flash, 0.65)
				sparkle(o.pos, ColorSequence.new(BLUE.core, BLUE.outer), 70, NumberRange.new(20, 45), 0.9)
				st.blueT = now
				st.detonate = true -- the next frame with a solid hit point sets off the overcharge detonation
				-- one more looped layer for the overcharged hum
				local s = loopSfx('orbEnergy', 0.7, 0.7)
				if s then st.loops[#st.loops + 1] = s; s:SetAttribute('basePitch', 0.7); s:SetAttribute('baseVol', s.Volume) end
			end
			-- 3rd stage: keep holding past blue and it charges again, turning green
			local charge2 = math.clamp((fireT - GREEN_AT) / GREEN_LEN, 0, 1)
			if st.phase == 2 and fireT >= GREEN_AT then
				st.phase = 3
				-- deeper, distorted charge-up for the green stage
				sfxFx('chargeUp', 1, 0.6, { distort = 0.4, echo = 0.18 })
				sfxFx('orbEnergy', 1, 0.6, { distort = 0.35, slide = 1.6, slideT = GREEN_LEN, fadeAfter = GREEN_LEN, fadeT = 0.2 })
				sfxFx('windRush', 1, 0.65, { slide = 1.2, slideT = GREEN_LEN, fadeAfter = GREEN_LEN, fadeT = 0.2 })
				sparkle(o.pos, ColorSequence.new(GREEN.core, GREEN.mid), 60, NumberRange.new(18, 40), 0.9)
			end
			if st.phase == 3 and charge2 >= 1 then
				st.phase = 4 -- stage 3: green
				st.greenT = now; st.detonate2 = true
				sfxFx('nuke', 1, 0.8, { reverb = 3 }); sfxFx('flameBlast', 1, 0.7, { distort = 0.5 }); sfxFx('roarDragon', 0.7, 0.6, { echo = 0.25, distort = 0.3 })
				shake(1.6, 24)
				local flash = fxPart({ Shape = Enum.PartType.Ball, Material = Enum.Material.Neon, Color = GREEN.mid, Transparency = 0.05, Size = Vector3.one * o.hazeR * 2, CFrame = CFrame.new(o.pos) })
				TweenService:Create(flash, TweenInfo.new(0.8, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = Vector3.one * o.hazeR * 12, Transparency = 1 }):Play(); Debris:AddItem(flash, 0.85)
				sparkle(o.pos, ColorSequence.new(GREEN.core, GREEN.outer), 100, NumberRange.new(25, 60), 1.1)
				local s = loopSfx('elecLoop', 0.7, 0.55)
				if s then local d = Instance.new('DistortionSoundEffect'); d.Level = 0.5; d.Parent = s; st.loops[#st.loops + 1] = s; s:SetAttribute('basePitch', 0.55); s:SetAttribute('baseVol', s.Volume) end
			end
			-- colour: gold, then blue-hot at full charge, then green at stage 3
			local blue = st.blueT and math.clamp((now - st.blueT) / 0.35, 0, 1) or 0
			local green = st.greenT and math.clamp((now - st.greenT) / 0.35, 0, 1) or 0
			local P = palAt(blue, green)
			local cc, cm, co, ce = P.core, P.mid, P.outer, P.ember
			core.Color = cc; mid.Color = cm; outer.Color = co; hitGlow.Color = cm; light.Color = cm
			local tk = blue + green * 2
			if st.tintK ~= tk then
				st.tintK = tk
				spray.Color = ColorSequence.new(cc, co); tintSun(o, blue, green)
			end
			-- the sun swells and spins faster while charging
			o.swell = 1 + charge * 0.35 + charge2 * 0.35 + (st.phase >= 2 and math.sin(now * (20 + charge2 * 15)) * (0.03 + charge2 * 0.03) or 0)
			o.spin = charge * 2.5 + charge2 * 3
			local from = o.pos
			local want, normal, solid = cursorTarget()
			tgt = tgt:Lerp(want, 1 - math.exp(-dt * 22))
			rayParams.FilterDescendantsInstances = filter()
			local dir = tgt - from
			local block = dir.Magnitude > 0.1 and workspace:Raycast(from, dir.Unit * (dir.Magnitude + 2), rayParams)
			local hitPos = block and block.Position or tgt
			if block then normal, solid = block.Normal, true end
			local len = math.max(0.1, (hitPos - from).Magnitude)
			local cf = CFrame.lookAt((from + hitPos) / 2, hitPos) * CFrame.Angles(0, math.rad(90), 0)
			-- width: swell on ignite, flicker, slight growth to 5s, then the charge swells it ~2.8x
			local grow = math.min(1, fireT / 0.18) * (1 + math.min(fireT, CHARGE_AT) * 0.05) * (1 + charge * 1.8) * (1 + charge2 * 1.3) * K
			local fl = 1 + math.sin(now * 55) * 0.12 + SR:NextNumber(-0.08, 0.08) * (1 + charge)
			core.Size = Vector3.new(len, 0.9 * grow * fl, 0.9 * grow * fl); core.CFrame = cf
			mid.Size = Vector3.new(len, 2 * grow * fl, 2 * grow * fl); mid.CFrame = cf
			outer.Size = Vector3.new(len, 4 * grow * (2 - fl), 4 * grow * (2 - fl)); outer.CFrame = cf
			outer.Transparency = 0.72 - charge * 0.2
			hitGlow.CFrame = CFrame.new(hitPos); hitGlow.Size = Vector3.one * (3 + math.sin(now * 33) * 0.6) * grow
			spray.Enabled = solid; smoke.Enabled = solid
			spray.Rate = 140 + charge * 160
			for i, s in ipairs(st.loops) do
				local bp = s:GetAttribute('basePitch') or 1
				s.PlaybackSpeed = bp * (1 + math.min(fireT, CHARGE_AT) * 0.04 + charge * 0.35 + charge2 * 0.3) + math.sin(now * (6 + i * 3)) * (0.05 + charge * 0.06 + charge2 * 0.08)
				s.Volume = (s:GetAttribute('baseVol') or s.Volume) * (1 + charge * 0.6 + charge2 * 0.4)
			end
			if G.MFSolarFace ~= false and not G.SB2DivePinPos and not G.SB2CombatAnchorHolding then
				local flat = Vector3.new(hitPos.X - root.Position.X, 0, hitPos.Z - root.Position.Z)
				if flat.Magnitude > 1 then
					root.CFrame = root.CFrame:Lerp(CFrame.lookAt(root.Position, root.Position + flat), 1 - math.exp(-dt * 14))
				end
			end
			if not solid then return end
			local up = normal or Vector3.yAxis
			if now - st.lastBurn > 0.045 then
				st.lastBurn = now
				local r = 2.6 * grow
				local mark = fxPart({ Shape = Enum.PartType.Cylinder, Material = Enum.Material.Neon, Color = cm, Transparency = 0.1,
					Size = Vector3.new(0.12, r, r), CFrame = CFrame.lookAt(hitPos + up * 0.06, hitPos + up * 2) * CFrame.Angles(0, math.rad(90), 0) })
				local cool = blue > 0.5 and C(20, 30, 120) or C(120, 25, 10)
				TweenService:Create(mark, TweenInfo.new(1.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Color = cool, Size = Vector3.new(0.12, r * 0.65, r * 0.65) }):Play()
				task.delay(1.2, function() if mark.Parent then fadeOut(mark, 1.2, { Color = C(30, 20, 20) }) end end)
			end
			if now - st.lastHit > 0.12 - charge * 0.05 then
				st.lastHit = now
				sfx('discHit', 0.35 + charge * 0.3, SR:NextNumber(0.85, 1.25), 0)
				sparkle(hitPos, ColorSequence.new(cc, ce), 8 + math.floor(charge * 12), NumberRange.new(8, 18 + charge * 20), 0.3 + charge * 0.4)
			end
			if now - st.lastBlast > 0.55 - charge * 0.3 then
				st.lastBlast = now
				sfx('boom', 0.5 + charge * 0.5, SR:NextNumber(0.9, 1.15) - charge * 0.2, 0)
				blastRing(hitPos, up, co, 1.5 * K, (9 + charge * 14) * K, 0.45 + charge * 0.2)
				shake(0.25 + charge * 0.45, 4 + math.floor(charge * 6))
			end
			if st.phase >= 2 then
				-- overcharge detonation, once: blinding flash, shock rings, map cracks, a ring of pillars
				if st.detonate then
					st.detonate = false
					sfxFx('riftBlast', 1, 0.9, { reverb = 3 }); sfxFx('bigBoom', 1, 0.7, { distort = 0.4, echo = 0.2 }); sfx('crackSkill', 1, 1, 0)
					shake(1.4, 22)
					local boom = fxPart({ Shape = Enum.PartType.Ball, Material = Enum.Material.Neon, Color = BLUE.core, Transparency = 0, Size = Vector3.one * 6, CFrame = CFrame.new(hitPos) })
					TweenService:Create(boom, TweenInfo.new(0.7, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), { Size = Vector3.one * 90 * K, Transparency = 1, Color = BLUE.outer }):Play(); Debris:AddItem(boom, 0.75)
					for i = 1, 5 do task.delay(i * 0.07, function() blastRing(hitPos, up, i % 2 == 0 and BLUE.mid or BLUE.core, 2, (20 + i * 14) * K, 0.7 + i * 0.1) end) end
					pcall(worldCracks, hitPos, BLUE.mid, 14, 160, 3)
					for i = 1, 8 do
						local a = i / 8 * math.pi * 2
						local p = hitPos + Vector3.new(math.cos(a), 0, math.sin(a)) * 18 * K
						local g = groundBelow(p) or p
						task.delay(0.15 + i * 0.04, function() pcall(IMPACTS.pillar, g, BLUE.mid, 2 * K) end)
					end
				end
				-- a blue fire column standing where the beam lands
				if not st.column then
					st.column = fxPart({ Shape = Enum.PartType.Cylinder, Material = Enum.Material.Neon, Color = BLUE.mid, Transparency = 0.45, Size = Vector3.new(80, 8, 8) })
					st.extra[#st.extra + 1] = st.column
				end
				local cw = (7 + math.sin(now * 18) * 1.5) * K
				cw = cw * (1 + charge2 * 0.8)
				st.column.Color = cm
				st.column.Size = Vector3.new(80 * K * (1 + charge2), cw, cw)
				st.column.CFrame = CFrame.new(hitPos + Vector3.new(0, 40 * K * (1 + charge2), 0)) * CFrame.Angles(0, 0, math.rad(90))
				-- constant devastation: smash impacts, craters, pillars, cracks racing out, lightning
				if now - st.lastCrater > 0.45 then
					st.lastCrater = now
					local off = Vector3.new(SR:NextNumber(-6, 6), 0, SR:NextNumber(-6, 6)) * K
					local g = groundBelow(hitPos + off) or hitPos
					local prevLite = ULT_LITE; ULT_LITE = true
					pcall(smashImpact, g, cm, 2.2 * K, (hitPos - from).Unit, 0.4)
					ULT_LITE = prevLite
					pcall(crater, hitPos, cm, 5 * K)
					pcall(IMPACTS.pillar, hitPos, cc, 2 * K)
					sfx('lightning', 0.7, SR:NextNumber(0.85, 1.1), 0)
				end
				if now - (st.lastCracks or 0) > 1.2 then
					st.lastCracks = now
					pcall(fissures, hitPos, cm, 6, 14 * K, 1.5)
					blastRing(hitPos, up, cc, 2, 34 * K, 0.6)
					sfx('bang', 0.6, SR:NextNumber(0.8, 1), 0)
				end
			end
			if st.phase == 4 then
				-- green detonation, once: everything at once
				if st.detonate2 then
					st.detonate2 = false
					sfxFx('riftBlast', 1, 0.7, { reverb = 4 }); sfxFx('bigBoom', 1, 0.55, { distort = 0.6, echo = 0.25 }); sfx('crackSkill', 1, 0.8, 0); sfxFx('beamBlast', 1, 0.6, { distort = 0.6 })
					shake(2, 32)
					local boom = fxPart({ Shape = Enum.PartType.Ball, Material = Enum.Material.Neon, Color = GREEN.core, Transparency = 0, Size = Vector3.one * 8, CFrame = CFrame.new(hitPos) })
					TweenService:Create(boom, TweenInfo.new(0.9, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), { Size = Vector3.one * 170 * K, Transparency = 1, Color = GREEN.outer }):Play(); Debris:AddItem(boom, 0.95)
					local dome = fxPart({ Shape = Enum.PartType.Ball, Material = Enum.Material.ForceField, Color = GREEN.mid, Transparency = 0, Size = Vector3.one * 10, CFrame = CFrame.new(hitPos) })
					TweenService:Create(dome, TweenInfo.new(1.6, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = Vector3.one * 240 * K, Transparency = 1 }):Play(); Debris:AddItem(dome, 1.65)
					for i = 1, 8 do task.delay(i * 0.06, function() blastRing(hitPos, up, i % 2 == 0 and GREEN.mid or GREEN.core, 2, (30 + i * 22) * K, 0.8 + i * 0.12) end) end
					pcall(worldCracks, hitPos, GREEN.mid, 20, 350, 4)
					for ringN, rad in ipairs({ 22, 45 }) do
						local n = ringN == 1 and 10 or 16
						for i = 1, n do
							local a = i / n * math.pi * 2 + ringN
							local pp = hitPos + Vector3.new(math.cos(a), 0, math.sin(a)) * rad * K
							local g = groundBelow(pp) or pp
							task.delay(0.1 + ringN * 0.2 + i * 0.02, function() pcall(IMPACTS.pillar, g, GREEN.mid, 2.4 * K) end)
						end
					end
					for i = 1, 10 do task.delay(i * 0.05, function() skyBolt(hitPos + Vector3.new(SR:NextNumber(-30, 30), 0, SR:NextNumber(-30, 30)) * K, GREEN.core, 1.2 * K) end) end
				end
				-- a second, wider column that keeps pulsing
				if not st.column2 then
					st.column2 = fxPart({ Shape = Enum.PartType.Cylinder, Material = Enum.Material.Neon, Color = GREEN.outer, Transparency = 0.75, Size = Vector3.new(200, 30, 30) })
					st.extra[#st.extra + 1] = st.column2
				end
				local w2 = (26 + math.sin(now * 9) * 4) * K
				st.column2.Size = Vector3.new(220 * K, w2, w2)
				st.column2.CFrame = CFrame.new(hitPos + Vector3.new(0, 110 * K, 0)) * CFrame.Angles(0, 0, math.rad(90))
				-- lightning raining down all around the beam
				if now - (st.lastBolt or 0) > 0.18 then
					st.lastBolt = now
					local tp = hitPos + Vector3.new(SR:NextNumber(-25, 25), 0, SR:NextNumber(-25, 25)) * K
					local g = groundBelow(tp) or tp
					skyBolt(g, SR:NextNumber() < 0.5 and GREEN.core or GREEN.mid, 0.9 * K)
					if SR:NextNumber() < 0.4 then sfx('lightning', 0.6, SR:NextNumber(0.8, 1.2), 0) end
					sparkle(g, ColorSequence.new(GREEN.core, GREEN.outer), 10, NumberRange.new(10, 25), 0.5)
				end
				-- explosions blooming everywhere around the hit point
				if now - (st.lastSmash2 or 0) > 0.2 then
					st.lastSmash2 = now
					local off = Vector3.new(SR:NextNumber(-18, 18), 0, SR:NextNumber(-18, 18)) * K
					local g = groundBelow(hitPos + off) or (hitPos + off)
					local prevLite = ULT_LITE; ULT_LITE = true
					pcall(smashImpact, g, GREEN.mid, 2.6 * K, Vector3.new(off.X, -20, off.Z).Unit, 0.3)
					ULT_LITE = prevLite
				end
				-- spinning crown of pillars around the beam
				if now - (st.lastCrown or 0) > 0.8 then
					st.lastCrown = now
					local rot = now * 2
					for i = 1, 6 do
						local a = i / 6 * math.pi * 2 + rot
						local pp = hitPos + Vector3.new(math.cos(a), 0, math.sin(a)) * 14 * K
						pcall(IMPACTS.pillar, groundBelow(pp) or pp, GREEN.core, 1.8 * K)
					end
					pcall(IMPACTS.nova, hitPos, GREEN.mid, 3 * K)
				end
				-- cracks racing across the map and a giant shock ring
				if now - (st.lastCracks2 or 0) > 1.6 then
					st.lastCracks2 = now
					pcall(worldCracks, hitPos, GREEN.mid, 8, 140, 2)
					blastRing(hitPos, up, GREEN.core, 4, 80 * K, 0.9)
					sfxFx('bigBoom', 0.6, SR:NextNumber(0.7, 0.9), { distort = 0.3 })
				end
				shake(0.35, 2)
			end
		end)
	end
	G.MFSolarStart = start

	G.MFSolarConns[#G.MFSolarConns + 1] = UIS.InputBegan:Connect(function(input, processed)
		if processed or input.UserInputType ~= Enum.UserInputType.MouseButton1 then return end
		if G.MeshForgeDesign == SOLAR and G.MFSolarLaser ~= false then task.spawn(start) end
	end)
	G.MFSolarConns[#G.MFSolarConns + 1] = UIS.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then stop() end
	end)
	G.MFSolarConns[#G.MFSolarConns + 1] = lp.CharacterRemoving:Connect(function() stop(true) end)

	-- no swing animations with the sun: M1 moveset steps, auto-swings and the game's own swing tracks
	local prevStrike = S.orreryStrike
	S.orreryStrike = function(...)
		if G.MeshForgeDesign == SOLAR then return true end
		return prevStrike(...)
	end
	S._solarPlayOrig = S._solarPlayOrig or S.play
	S.play = function(...)
		if G.MeshForgeDesign == SOLAR then return false end
		return S._solarPlayOrig(...)
	end
	local function hookAnims(ch)
		local hum = ch and ch:WaitForChild('Humanoid', 10)
		local an = hum and hum:WaitForChild('Animator', 10)
		if not an then return end
		G.MFSolarConns[#G.MFSolarConns + 1] = an.AnimationPlayed:Connect(function(tr)
			if G.MeshForgeDesign ~= SOLAR then return end
			local id = tr.Animation and tr.Animation.AnimationId
			if id and S.gameSwingIds and S.gameSwingIds[id] then
				-- keep the game's swing running (its timing) but invisible on your body
				pcall(function() tr:AdjustWeight(0.001, 0) end)
			end
		end)
	end
	G.MFSolarConns[#G.MFSolarConns + 1] = lp.CharacterAdded:Connect(function(ch) task.defer(hookAnims, ch) end)
	if lp.Character then task.spawn(hookAnims, lp.Character) end
end
print('[MeshForge] Celestial Orrery aura, orbiting sword + cosmic slash ready')
return true
