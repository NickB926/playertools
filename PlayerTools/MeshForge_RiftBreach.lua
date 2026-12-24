-- MeshForge: RIFT BREACH, a shared ultimate every weapon can use.
-- Facing the camera, dead centre: a crystal-blue gauntlet forms on your left fist as you throw that arm out
-- to the side, light streaming back off it along the arm. You swing it round to point at the camera, a void
-- bursts out of the fist and races toward the screen while the camera is pulled back; it swallows the camera and
-- you hang inside a deep-blue warp tunnel of light streaks, stars and debris before it closes.
-- Everything is on your screen only.
--   S.riftBreach(key)  key = 'crimson' | 'frost' | 'gear' | 'void' | 'tempest' | 'scythe' | 'orrery'
-- It is also added to each weapon's random ultimate pool, like World Sever.
local G = getgenv()
local M = G.MeshForge
local S = G.MFSwing
assert(M and S and S.orreryKit and S.worldSeverCfg, 'load MeshForge_WorldSever.lua first')
local K = S.orreryKit
local CFG = S.worldSeverCfg
local RunService = game:GetService('RunService')
local TweenService = game:GetService('TweenService')
local Debris = game:GetService('Debris')
local Lighting = game:GetService('Lighting')
local lp = game:GetService('Players').LocalPlayer
local rawSfx, rawSfxFx, sparkle, shake, fxPart = K.sfx, K.sfxFx, K.sparkle, K.shake, K.fxPart
local IMPACTS, ringPart, FX = K.IMPACTS, K.ringPart, K.fx
local function VOL() return tonumber(G.MFRiftVolume) or 0.5 end
local function sfx(name, vol, pitch, gap) return rawSfx(name, (vol or 1) * VOL(), pitch, gap or 0) end
local function sfxFx(name, vol, pitch, o) return rawSfxFx(name, (vol or 1) * VOL(), pitch, o) end
local SR = Random.new()
local WHITE = Color3.new(1, 1, 1)
local function C(r, g, b) return Color3.fromRGB(r, g, b) end

-- the gauntlet's own colours (the clip's blue); the effects use each weapon's colours
local ARMOR, ARMOR2, GLOW, CORE = C(35, 85, 215), C(20, 45, 140), C(110, 185, 255), C(225, 240, 255)

-- the poses (facing the camera): left arm thrown straight out to the side, then swung round to point at the camera
do
	local function sw(len, keys) return { len = len, keys = keys } end
	local out = { Root = { 0, 6, 0 }, Waist = { 0, 4, 0 }, Neck = { -4, -10, 0 }, LShoulder = { 4, 0, -88 }, LElbow = { 0, 0, 0 }, LWrist = { 0, 0, 0 }, RShoulder = { -6, 0, 14 }, RElbow = { 20, 0, 0 }, RHip = { 4, 0, 0 }, LHip = { -4, 0, 0 } }
	local point = { Root = { 0, 22, 0 }, Waist = { -4, 12, 0 }, Neck = { -6, -18, 0 }, LShoulder = { 90, 0, -4 }, LElbow = { 0, 0, 0 }, LWrist = { 0, 0, 0 }, RShoulder = { -14, 0, 18 }, RElbow = { 30, 0, 0 }, RHip = { 10, 0, 0 }, LHip = { -10, 0, 0 } }
	S.swings['RB Out'] = sw(1.6, {
		{ t = 0.00, J = { Root = { 0, 0, 0 } } },
		{ t = 0.25, J = out },
		{ t = 1.60, J = out },
	})
	S.swings['RB Point'] = sw(2.4, {
		{ t = 0.00, J = out },
		{ t = 0.22, J = point },
		{ t = 2.40, J = point },
	})
end

local FLAGS = { 'MFCrimsonUltimate', 'MFFrostUltimate', 'MFGearUltimate', 'MFVoidUltimate', 'MFTempestUltimate', 'MFScytheUltimate', 'MFOrreryUltimate', 'MFRiftOrbUltimate' }
local function anyUlt() for _, f in ipairs(FLAGS) do if G[f] then return true end end return false end
local function myRoot()
	local ch = lp.Character
	return ch and ch:FindFirstChild('HumanoidRootPart'), ch and ch:FindFirstChildOfClass('Humanoid')
end
local function flatLook(cf)
	local l = Vector3.new(cf.LookVector.X, 0, cf.LookVector.Z)
	return l.Magnitude > 0.01 and l.Unit or Vector3.zAxis
end
local function moves()
	local ok, _, _, base = pcall(S.m1Resolve)
	return function(name, dur)
		if S.swings[name] then pcall(S.play, name, { replace = true, base = ok and base or nil, duration = dur }) end
	end
end

-- =====================================================================================================
-- THE GAUNTLET: crystal-blue armour over the right fist and forearm, a glowing ring round the knuckles
-- =====================================================================================================
local function armParts()
	local ch = lp.Character
	if not ch then return nil end
	local hand, fore = ch:FindFirstChild('LeftHand'), ch:FindFirstChild('LeftLowerArm')
	if hand and fore then return hand, fore, false end
	local arm = ch:FindFirstChild('Left Arm')
	if arm then return arm, arm, true end
	return nil
end
-- where the knuckles are (the fist points down the hand's -Y axis)
local function knuckles()
	local hand, _, r6 = armParts()
	if not hand then local root = myRoot(); return root and root.Position or Vector3.zero, Vector3.zAxis end
	local down = -hand.CFrame.UpVector
	return hand.Position + down * (r6 and 1.15 or 0.65), down
end
local function clearGauntlet()
	local ch = lp.Character
	local f = ch and ch:FindFirstChild('MFRiftGauntlet')
	if f then f:Destroy() end
end
-- builds the gauntlet welded to your arm; returns the folder, its glowing parts and the knuckle ring
local function buildGauntlet()
	clearGauntlet()
	local hand, fore, r6 = armParts()
	if not hand then return nil end
	local folder = Instance.new('Folder'); folder.Name = 'MFRiftGauntlet'; folder.Parent = lp.Character
	local parts = {}
	local function add(host, props, offset)
		local p = Instance.new('Part'); p.Anchored = false; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.Massless = true; p.CastShadow = false
		p.TopSurface = Enum.SurfaceType.Smooth; p.BottomSurface = Enum.SurfaceType.Smooth
		for k, v in pairs(props) do p[k] = v end
		p.CFrame = host.CFrame * offset
		local w = Instance.new('Weld'); w.Part0 = host; w.Part1 = p; w.C0 = offset; w.Parent = p
		p.Parent = folder
		parts[#parts + 1] = { p = p, tr = p.Transparency }
		p.Transparency = 1
		return p
	end
	-- on R6 the "hand" is the bottom of the one arm part
	local handOff = r6 and CFrame.new(0, -0.75, 0) or CFrame.new()
	local foreOff = r6 and CFrame.new(0, 0.1, 0) or CFrame.new()
	local hs = r6 and 1.1 or 1.0
	-- the fist: a heavy armoured shell, its knuckle plate and finger ridges
	add(hand, { Material = Enum.Material.Glass, Color = ARMOR, Transparency = 0.05, Size = Vector3.new(1.32, 1.1, 1.32) * hs }, handOff * CFrame.new(0, -0.05, 0))
	add(hand, { Material = Enum.Material.SmoothPlastic, Color = ARMOR2, Size = Vector3.new(1.4, 0.35, 1.4) * hs }, handOff * CFrame.new(0, 0.42, 0))
	add(hand, { Material = Enum.Material.Glass, Color = GLOW, Transparency = 0.15, Size = Vector3.new(1.22, 0.3, 1.36) * hs }, handOff * CFrame.new(0, -0.62, 0))
	for i = -1, 1 do
		add(hand, { Material = Enum.Material.Neon, Color = GLOW, Size = Vector3.new(0.18, 0.75, 0.18) }, handOff * CFrame.new(i * 0.4, -0.2, -0.7))
	end
	-- the core at the knuckles
	add(hand, { Shape = Enum.PartType.Ball, Material = Enum.Material.Neon, Color = CORE, Size = Vector3.one * 0.55 }, handOff * CFrame.new(0, -0.78, 0))
	-- the forearm: a long armoured bracer with glowing seams and crystal fins along the outside
	add(fore, { Material = Enum.Material.Glass, Color = ARMOR, Transparency = 0.05, Size = Vector3.new(1.25, 1.55, 1.25) * hs }, foreOff)
	add(fore, { Material = Enum.Material.SmoothPlastic, Color = ARMOR2, Size = Vector3.new(1.38, 0.3, 1.38) * hs }, foreOff * CFrame.new(0, 0.75, 0))
	for _, x in ipairs({ -0.64, 0.64 }) do
		add(fore, { Material = Enum.Material.Neon, Color = GLOW, Size = Vector3.new(0.08, 1.4, 0.3) }, foreOff * CFrame.new(x * hs, 0, 0))
	end
	add(fore, { Material = Enum.Material.Neon, Color = GLOW, Size = Vector3.new(0.3, 1.4, 0.08) }, foreOff * CFrame.new(0, 0, -0.64 * hs))
	for i = 0, 2 do
		local f = add(fore, { Material = Enum.Material.Glass, Color = GLOW, Transparency = 0.1, Size = Vector3.new(0.18, 0.9 - i * 0.18, 0.55) },
			foreOff * CFrame.new(-0.72 * hs, 0.45 - i * 0.45, 0.1) * CFrame.Angles(0, 0, math.rad(28)))
		f.Name = 'Fin'
	end
	-- the knuckle ring: a glowing halo round the fist, facing the way it punches
	local ring = ringPart()
	ring.Color = CORE; ring.Material = Enum.Material.Neon; ring.Anchored = false; ring.Massless = true; ring.CanCollide = false; ring.CanQuery = false
	local rb = ring.Size
	ring.Size = Vector3.new(rb.X * 1.9, rb.Y * 0.7, rb.Z * 1.9)
	local ringOff = handOff * CFrame.new(0, -0.55, 0)
	ring.CFrame = hand.CFrame * ringOff
	local w = Instance.new('Weld'); w.Part0 = hand; w.Part1 = ring; w.C0 = ringOff; w.Parent = ring
	ring.Parent = folder
	parts[#parts + 1] = { p = ring, tr = 0.05 }
	ring.Transparency = 1
	local light = Instance.new('PointLight'); light.Color = GLOW; light.Range = 10; light.Brightness = 2; light.Shadows = false; light.Parent = parts[1].p
	return { folder = folder, parts = parts, ring = ring, ringBase = rb, light = light, hand = hand, ringOff = ringOff, weld = w }
end
local function showGauntlet(g, on, t)
	for _, e in ipairs(g.parts) do
		if e.p.Parent then TweenService:Create(e.p, TweenInfo.new(t or 0.25), { Transparency = on and e.tr or 1 }):Play() end
	end
end

-- a white screen for the flash
local function screenFlash()
	local pg = lp:FindFirstChildOfClass('PlayerGui'); if not pg then return nil end
	local g = Instance.new('ScreenGui'); g.Name = 'MFRiftScreen'; g.IgnoreGuiInset = true; g.ResetOnSpawn = false; g.DisplayOrder = 60; g.Parent = pg
	local f = Instance.new('Frame'); f.BorderSizePixel = 0; f.Size = UDim2.fromScale(1, 1); f.BackgroundColor3 = WHITE; f.BackgroundTransparency = 1; f.Parent = g
	return g, f
end

local function breach(cfg)
	if anyUlt() then return false end
	local root, hum = myRoot()
	if not (root and hum) then return false end
	local cam = S.ultCam
	if cam then cam.claim() end
	G[cfg.flag] = true
	if S.clearAll and G.MFAutoClear ~= false then pcall(S.clearAll) end -- trees, flowers, rocks: gone from your screen
	local col, hot, deep = cfg.col, cfg.hot, cfg.deep
	local cc = Instance.new('ColorCorrectionEffect'); cc.Name = 'MFRiftBreach'; cc.Parent = Lighting
	TweenService:Create(cc, TweenInfo.new(0.4), { TintColor = cfg.tint:Lerp(WHITE, 0.4), Saturation = -0.25, Contrast = 0.25 }):Play()
	local spawned = {}
	local function keep(p) spawned[#spawned + 1] = p return p end
	local function P(props) return keep(fxPart(props)) end
	local gui, cover, gaunt
	task.spawn(function()
		local ok, err = pcall(function()
			local look = flatLook(root.CFrame)
			local play = moves()
			gui, cover = screenFlash()
			local function shot(dur, fn)
				if cam then pcall(cam.shot, 'path', dur, { hold = true, free = true, path = fn }) end
			end
			local c = root.Position
			local eye = c + Vector3.new(0, 1.2, 0)

			-- I. FACING YOU: dead centre, the left arm thrown straight out (to the right of the screen) as the
			-- gauntlet forms, light streaming back off the fist along the arm
			shot(1.7, function(e)
				return c + look * (13 - 2 * e) + Vector3.new(0, 0.9, 0), eye, 50
			end)
			play('RB Out', 1.6)
			gaunt = buildGauntlet()
			if gaunt then showGauntlet(gaunt, true, 0.3) end
			sfxFx('guardActivate', 0.6, 0.9, { reverb = 2 })
			sfxFx('laserCue', 0.6, 0.45, { slide = 1.7, slideT = 1.5, reverb = 3 })
			sfxFx('orbEnergy', 0.5, 0.6, { slide = 1.5, slideT = 1.5 })
			task.delay(0.25, function() sparkle(knuckles(), ColorSequence.new(CORE, GLOW), 24, NumberRange.new(4, 10), 0.25) end)
			local function trail(k)
				local kp, down = knuckles()
				local back = -down -- from the fist back up the arm
				for j = 1, 3 do
					local dark = (j == 3)
					local start = kp + Vector3.new(SR:NextNumber(-0.25, 0.25), SR:NextNumber(-0.2, 0.3), SR:NextNumber(-0.25, 0.25))
					local len = SR:NextNumber(1.5, 3) * (1 + k)
					local cl = dark and deep or ((SR:NextNumber() < 0.3) and WHITE or ((SR:NextNumber() < 0.5) and col or GLOW))
					local seg = fxPart({ Material = dark and Enum.Material.SmoothPlastic or Enum.Material.Neon, Color = cl,
						Transparency = dark and 0.3 or 0.05, Size = Vector3.new(dark and 0.9 or 0.3, dark and 0.9 or 0.3, len), CFrame = CFrame.lookAt(start, start + back) })
					local drift = back * SR:NextNumber(3, 5.5) * (1 + k * 0.6) + Vector3.new(0, dark and SR:NextNumber(-2.4, -0.8) or SR:NextNumber(-0.2, 1), 0) - look * SR:NextNumber(0, 0.8)
					local life = SR:NextNumber(0.5, 0.85)
					TweenService:Create(seg, TweenInfo.new(life, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
						{ CFrame = CFrame.lookAt(start + drift, start + drift + back), Size = Vector3.new(dark and 2.2 or 0.08, dark and 2.6 or 0.08, len * 2), Transparency = 1, Color = dark and deep or GLOW }):Play()
					Debris:AddItem(seg, life + 0.05)
				end
			end
			local function pulse(k, el)
				if not gaunt then return end
				local r = (1.9 + 1.4 * k) * (0.85 + 0.15 * math.sin(el * 28))
				gaunt.ring.Size = Vector3.new(gaunt.ringBase.X * r, gaunt.ringBase.Y * 0.8, gaunt.ringBase.Z * r)
				gaunt.weld.C0 = gaunt.ringOff * CFrame.Angles(0, el * 8, 0)
				gaunt.light.Range = 10 + 22 * k; gaunt.light.Brightness = 2 + 5 * k
			end
			local t0, lastTrail = os.clock(), 0
			while os.clock() - t0 < 1.6 do
				local el = os.clock() - t0
				local k = el / 1.6
				pulse(k, el)
				if el > 0.25 and el - lastTrail > 0.02 then lastTrail = el; trail(k) end
				if SR:NextNumber() < 0.1 then sparkle(knuckles(), ColorSequence.new(WHITE, GLOW), 4, NumberRange.new(4, 10), 0.18) end
				RunService.Heartbeat:Wait()
			end

			-- II. POINT: the arm swings round to aim the fist straight at the camera
			play('RB Point', 2.4)
			sfx('swoosh', 0.7, 0.9)
			task.wait(0.22)
			local kp = knuckles()
			if cam then pcall(cam.punch, 10, 0.4) end
			sfx('discHit', 0.8, 0.7); sfxFx('chargeUp', 0.6, 1.3, { reverb = 2 })
			local flare = ringPart(); flare.Color = CORE; flare.Transparency = 0.05; flare.Parent = FX; keep(flare)
			local fb = flare.Size
			flare.CFrame = CFrame.lookAt(kp, kp + look) * CFrame.Angles(math.pi / 2, 0, 0)
			flare.Size = Vector3.new(fb.X * 0.6, fb.Y, fb.Z * 0.6)
			TweenService:Create(flare, TweenInfo.new(0.4, Enum.EasingStyle.Quint), { Size = Vector3.new(fb.X * 3.5, fb.Y * 1.5, fb.Z * 3.5), Transparency = 1 }):Play()
			t0 = os.clock()
			while os.clock() - t0 < 0.35 do pulse(1, os.clock() - t0 + 2); RunService.Heartbeat:Wait() end

			-- III. THE VOID: one continuous ~5s effect. Deep-blue space bursts out of the fist full of light lines
			-- streaming out of its middle; it keeps swelling, rolls over the camera (which keeps pulling back) and
			-- the same lines carry on rushing past, stars and debris drifting in it, until it closes
			kp = knuckles()
			sfxFx('holeOpen', 1, 0.7, { reverb = 6 })
			sfxFx('bigBoom', 0.8, 0.5, { reverb = 7, slide = 0.3, slideT = 1.2 })
			sfxFx('riftBlast', 0.7, 0.6, { echo = 0.22 })
			sfxFx('windRush', 0.7, 0.6, { reverb = 4, slide = 1.3, slideT = 4 })
			sfxFx('holeEnergy', 0.6, 0.5, { slide = 0.25, slideT = 4.5, reverb = 5 })
			if cam then pcall(cam.punch, 20, 0.5) end
			TweenService:Create(cc, TweenInfo.new(0.4), { Saturation = 0.05, Contrast = 0.25, Brightness = 0, TintColor = C(190, 205, 255) }):Play()
			-- the void's own blues (the same for every weapon, like the clip)
			local SPACE, BLUE, CYAN, VIO = C(6, 10, 42), C(60, 110, 255), C(150, 205, 255), C(150, 90, 255)
			local STREAK = { WHITE, CYAN, CYAN, BLUE, BLUE, BLUE, VIO }
			local camObj = workspace.CurrentCamera
			-- an inside-out sphere: the deep-blue space shows from outside AND once you're in it
			local shell = P({ Shape = Enum.PartType.Ball, Material = Enum.Material.Neon, Color = SPACE, Size = Vector3.one, CFrame = CFrame.new(kp) })
			-- the whole world goes dark for the entire void: a deep-blue backdrop always stands behind you facing
			-- the camera, and the floor is covered, so the map vanishes and only the void, its lines and you remain
			-- (this game locks the sun's brightness, so it has to be done with parts)
			local feetY = root.Position.Y - hum.HipHeight - root.Size.Y / 2
			local backdrop = P({ Material = Enum.Material.Neon, Color = SPACE, Transparency = 1, Size = Vector3.new(1800, 1800, 2), CFrame = CFrame.new(kp) })
			local floorCover = P({ Material = Enum.Material.Neon, Color = SPACE, Transparency = 1, Size = Vector3.new(900, 0.2, 900), CFrame = CFrame.new(kp.X, feetY + 0.12, kp.Z) })
			local walls = { backdrop, floorCover }
			for _, w in ipairs(walls) do TweenService:Create(w, TweenInfo.new(0.3), { Transparency = 0 }):Play() end
			local function placeBackdrop()
				local cp = workspace.CurrentCamera.CFrame.Position
				local f = Vector3.new(cp.X - eye.X, 0, cp.Z - eye.Z)
				f = f.Magnitude > 0.1 and f.Unit or look
				local at = eye - f * 14
				backdrop.CFrame = CFrame.lookAt(at, at + f)
			end
			placeBackdrop()
			if G.MFRiftLightRestore then pcall(G.MFRiftLightRestore) end
			local save = { Ambient = Lighting.Ambient,
				EnvironmentDiffuseScale = Lighting.EnvironmentDiffuseScale, EnvironmentSpecularScale = Lighting.EnvironmentSpecularScale }
			G.MFRiftLightRestore = function()
				G.MFRiftLightRestore = nil
				for k, v in pairs(save) do pcall(function() Lighting[k] = v end) end
			end
			TweenService:Create(Lighting, TweenInfo.new(0.35), { Ambient = C(8, 12, 34), EnvironmentDiffuseScale = 0, EnvironmentSpecularScale = 0 }):Play()
			-- a soft blue light on you so you still show up in the middle
			local youLight = Instance.new('PointLight'); youLight.Color = BLUE; youLight.Range = 14; youLight.Brightness = 1.5; youLight.Shadows = false; youLight.Parent = root
			keep(youLight)
			local rim = P({ Shape = Enum.PartType.Ball, Material = Enum.Material.Neon, Color = BLUE, Transparency = 0.8, Size = Vector3.one * 1.1, CFrame = CFrame.new(kp) })
			local light = Instance.new('PointLight'); light.Color = CYAN; light.Range = 40; light.Brightness = 4; light.Shadows = false; light.Parent = shell
			if gaunt then showGauntlet(gaunt, false, 0.3) end
			local function streak(a, b, life, w, len, cl)
				local dir = (b - a).Unit
				local s = P({ Material = Enum.Material.Neon, Color = cl, Transparency = 0.05, Size = Vector3.new(w, w, len), CFrame = CFrame.lookAt(a, a + dir) })
				TweenService:Create(s, TweenInfo.new(life, Enum.EasingStyle.Linear), { CFrame = CFrame.lookAt(b, b + dir), Size = Vector3.new(w * 0.6, w * 0.6, len * 1.8), Transparency = 0.5 }):Play()
				Debris:AddItem(s, life + 0.05)
			end
			-- stars streaming toward the camera (only inside the void)
			local starBox = P({ Transparency = 1, Size = Vector3.new(1, 1, 1), CFrame = CFrame.new(kp) })
			local stars = Instance.new('ParticleEmitter')
			stars.Texture = 'rbxasset://textures/particles/sparkles_main.dds'
			stars.Color = ColorSequence.new(WHITE, BLUE); stars.LightEmission = 1; stars.LightInfluence = 0
			stars.Size = NumberSequence.new(0.22, 0.03); stars.Lifetime = NumberRange.new(0.5, 0.9); stars.Speed = NumberRange.new(50, 100)
			stars.Rate = 160; stars.EmissionDirection = Enum.NormalId.Front; stars.Shape = Enum.ParticleEmitterShape.Box
			stars.Parent = starBox
			-- debris and glowing motes hanging in the void, appearing as it reaches them
			local bits = {}
			for i = 1, 24 do
				local glowing = i > 15
				local sz = glowing and SR:NextNumber(0.3, 0.8) or SR:NextNumber(0.6, 2.4)
				local cl = glowing and ((SR:NextNumber() < 0.5) and C(255, 200, 90) or (SR:NextNumber() < 0.5) and C(255, 70, 110) or CYAN) or C(20, 26, 60)
				local p = P({ Shape = glowing and Enum.PartType.Ball or Enum.PartType.Block, Material = glowing and Enum.Material.Neon or Enum.Material.Slate, Color = cl, Transparency = 1,
					Size = Vector3.new(sz, sz * SR:NextNumber(0.5, 1), sz * SR:NextNumber(0.6, 1.2)) })
				bits[#bits + 1] = { p = p, ang = SR:NextNumber(0, math.pi * 2), rr = SR:NextNumber(6, 30), hy = SR:NextNumber(-10, 14),
					w = SR:NextNumber(0.15, 0.5) * (SR:NextNumber() < 0.5 and -1 or 1), spin = Vector3.new(SR:NextNumber(-2, 2), SR:NextNumber(-2, 2), SR:NextNumber(-2, 2)) }
			end
			-- one long camera move: pulled back away from it the whole time, the lens slowly widening
			local DUR = 5
			local camFrom = c + look * 11 + Vector3.new(0, 0.9, 0)
			shot(DUR + 0.1, function(e)
				local el = math.min(1, e * (DUR + 0.1) / DUR)
				local q = 1 - (1 - el) ^ 2.2
				return camFrom + look * 60 * q + Vector3.new(0, 6 * q, 0), eye:Lerp(kp, 0.5), 50 + 40 * q
			end)
			t0 = os.clock()
			local inside, covered, R = false, false, 1
			while os.clock() - t0 < DUR do
				local el = os.clock() - t0
				-- races out to the camera in about a second, then keeps swelling
				R = el < 1.1 and (1 + 60 * (el / 1.1) ^ 1.5) or (61 + 70 * (el - 1.1))
				shell.Size = Vector3.one * math.min(2040, R * 2)
				rim.Size = Vector3.one * math.min(2040, R * 2.05)
				light.Range = math.min(60, 30 + R)
				placeBackdrop()
				local cp = camObj.CFrame.Position
				local toCam = cp - kp
				local dist = toCam.Magnitude
				local fwd = toCam.Unit
				local right = fwd:Cross(Vector3.yAxis).Unit
				local up = right:Cross(fwd).Unit
				if not inside and R > dist then
					inside = true
					TweenService:Create(rim, TweenInfo.new(0.2), { Transparency = 1 }):Play()
					sfxFx('swoosh', 0.7, 0.6, { reverb = 3 })
				end
				-- the lines: they pour out of the middle toward (and, once inside, past) the camera
				local reach = inside and (dist + 15) or R * 0.98
				for _ = 1, 9 do
					local d
					if SR:NextNumber() < 0.8 then
						local a2, spread = SR:NextNumber(0, math.pi * 2), SR:NextNumber(0.15, 1.1)
						d = (fwd + (right * math.cos(a2) + up * math.sin(a2)) * spread).Unit
					else
						d = Vector3.new(SR:NextNumber(-1, 1), SR:NextNumber(-1, 1), SR:NextNumber(-1, 1)).Unit
					end
					local r0 = SR:NextNumber(0, 0.35) * math.min(R, reach)
					local w = inside and SR:NextNumber(0.06, 0.18) or SR:NextNumber(0.05, 0.14) * (1 + R * 0.01)
					streak(kp + d * r0, kp + d * reach, SR:NextNumber(0.25, 0.45), w, SR:NextNumber(6, 22) * (inside and 1 or math.min(1, 0.3 + R / 60)), STREAK[SR:NextInteger(1, #STREAK)])
				end
				-- stars only once you're inside it
				stars.Enabled = inside
				starBox.Size = Vector3.new(70, 70, 4)
				starBox.CFrame = CFrame.lookAt(cp - fwd * 60, cp)
				for _, b in ipairs(bits) do
					if b.p.Parent then
						b.ang += b.w * 0.016
						local pos = eye + Vector3.new(math.cos(b.ang) * b.rr, b.hy + math.sin(el * 1.3 + b.rr) * 0.8, math.sin(b.ang) * b.rr)
						b.p.CFrame = CFrame.new(pos) * CFrame.Angles(b.spin.X * el, b.spin.Y * el, b.spin.Z * el)
						b.p.Transparency = ((pos - kp).Magnitude < R) and 0 or 1
					end
				end
				-- it closes: fade to deep blue at the very end
				if not covered and el > DUR - 0.3 and cover then
					covered = true
					cover.BackgroundColor3 = SPACE
					TweenService:Create(cover, TweenInfo.new(0.28), { BackgroundTransparency = 0 }):Play()
				end
				RunService.Heartbeat:Wait()
			end
			stars.Enabled = false
			for _, p in ipairs({ shell, rim, starBox, youLight }) do pcall(function() p:Destroy() end) end
			for _, w in ipairs(walls) do pcall(function() w:Destroy() end) end
			if G.MFRiftLightRestore then pcall(G.MFRiftLightRestore) end
			for _, b in ipairs(bits) do pcall(function() b.p:Destroy() end) end
			if cover then TweenService:Create(cover, TweenInfo.new(0.5), { BackgroundTransparency = 1 }):Play() end
			sfx('shatter', 0.4, 0.6)
			task.wait(0.5)
		end)
		if not ok then warn('[MeshForge] rift breach: ' .. tostring(err)) end
		-- always put things back
		if G.MFRiftLightRestore then pcall(G.MFRiftLightRestore) end
		for _, p in ipairs(spawned) do pcall(function() p:Destroy() end) end
		task.delay(0.3, clearGauntlet)
		if gui then pcall(function() gui:Destroy() end) end
		pcall(function() TweenService:Create(cc, TweenInfo.new(0.8), { Brightness = 0, Contrast = 0, Saturation = 0, TintColor = WHITE }):Play() end)
		Debris:AddItem(cc, 1)
		if cam then pcall(cam.release, 0.6) end
		if cfg.meter then G[cfg.meter] = 0 end
		G[cfg.flag] = false
	end)
	return true
end

function S.riftBreach(key)
	local cfg = CFG[key]
	if not cfg then
		for _, c in pairs(CFG) do if c.design == G.MeshForgeDesign then cfg = c end end
	end
	if not cfg then return false end
	if G.MeshForgeDesign ~= cfg.design then pcall(M.equip, cfg.design) end
	local t = os.clock()
	while G.MeshForgeDesign ~= cfg.design and os.clock() - t < 6 do task.wait(0.1) end
	return breach(cfg)
end
G.MFRiftClear = clearGauntlet
for _, cfg in pairs(CFG) do
	local list = cfg.list and S[cfg.list]
	if type(list) == 'table' then
		local have = false
		for _, u in ipairs(list) do if u.name == 'Rift Breach' then have = true; u.fn = function() return breach(cfg) end end end
		if not have then list[#list + 1] = { name = 'Rift Breach', fn = function() return breach(cfg) end } end
	end
end
print('[MeshForge] Rift Breach ready for every weapon')
return true
