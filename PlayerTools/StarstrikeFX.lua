--[[
	PlayerTools/StarstrikeFX.lua  (starstrike-fx-v5)

	Local imitation of the sword Starstrike on YOUR weapon. Nothing is sent to the server
	and combat / damage is never touched. Taken from the game's own weapon module:
	  ReplicatedStorage.CardinalClient.MainModule.Services.Tagged.Weapons.Starstrike

	  hit burst + sound   (OnContact)   on every hit of yours the server confirms
	  star swirl          (CreateStars / OnSwing)  stars drift along the blade, then rush
	                      to the tip while you swing or hit
	  sword glow          the real beams and sparkles, copied from a real Starstrike (GLOW)
	  blue weapon aura    (TrackColors) the real sword repaints every effect inside the
	                      weapon, so ANY weapon aura takes the sword's color. Steps aside
	                      while AuraColor.lua has a weapon color picked

	Hits come from the server's own "Combat Hit" message with you as the attacker, so
	manual swings and every killaura mode count. The killaura fast path may also call
	.fire(); the cooldowns below make double calls harmless.

	API (getgenv().SB2StarstrikeFX):
	  .on                  boolean
	  .setEnabled(bool)    everything on / off (off undoes it all)
	  .setVolume(0..10)    hit sound volume (default 0.6)
	  .setBodyAura(bool)   also turn the BODY aura blue through AuraColor.lua (default off;
	                       the real sword only colors the weapon)
	  .fire(target)        target = mob Model / character / BasePart / Vector3
	  .stats               counters: hits (server), bursts, sounds
]]

local RS = game:GetService('ReplicatedStorage')
local RunService = game:GetService('RunService')
local SoundService = game:GetService('SoundService')
local TweenService = game:GetService('TweenService')
local LP = game:GetService('Players').LocalPlayer

local M = getgenv().SB2StarstrikeFX
if type(M) ~= 'table' then
	M = {}
	getgenv().SB2StarstrikeFX = M
end
local wasOn = M.on == true
if type(M.stop) == 'function' then
	pcall(M.stop) -- an earlier load: undo its effects before replacing it
end
M.on = false
M.version = 'starstrike-fx-v5'
M.volume = tonumber(M.volume) or 0.6
M.bodyAura = M.bodyAura == true
M.aura, M.setAura, M.auraNames = nil, nil, nil -- v3's stand-in aura
M.stats = { hits = 0, bursts = 0, sounds = 0 }

-- tuning
local PER_TARGET_COOLDOWN = 0.35 -- seconds between bursts on the same target
local MAX_BURSTS_PER_SEC = 12 -- global throttle
local MAX_LIVE = 14 -- concurrent effect attachments
local SOUND_GAP = 0.12 -- seconds between hit sounds
local SOUND_VOICES = 4
local STAR_COUNT = 10 -- same as the real sword
local STAR_SCALE = 2 -- the real stars are tiny; without the real sword's own glow they were hard to see
local STAR_TRAIL = 0.6 -- seconds a star's trail stays (real: 0.3)
local TRAVEL_TIME = 5 -- seconds for the stars to drift from one end of the blade to the other
local HIT_SWING_TIME = 0.35 -- a hit counts as a swing for this long (killaura plays no swing)

-- the exact colors on the real sword this was copied from
local BLUE = Color3.fromRGB(16, 55, 160)
local BLUE_LIGHT = Color3.fromRGB(19, 142, 194)
local BLUE_SEQ = ColorSequence.new(BLUE, BLUE_LIGHT)

-- Read off a real Starstrike in game (full copy: starstrike_real.json, not needed here).
local GLOW = {
	size = Vector3.new(0.2888,7.866,1.216),
	rel = CFrame.new(0,0,-1.32214,0,0,-1,-1,0,0,0,1,0), -- where it sits on the real sword's blade
	bladeLength = 5.83274,
	points = {
		Middle = CFrame.new(0,-1.82734,0,0,0,-1,-1,0,0,0,1,0),
		Top = CFrame.new(0,3.49366,0,0,0,-1,-1,0,0,0,1,0),
		Accent = CFrame.new(0,-4.8271,0,0,0,-1,-1,0,0,0,1,0),
		BottomHandle = CFrame.new(0,-4.0901,0,0,0,-1,-1,0,0,0,1,0),
	},
	effects = {
		{ class = 'Beam', name = 'Stars', from = 'Top', to = 'Middle', props = {
			FaceCamera = false,
			CurveSize1 = 0,
			ZOffset = -0.1,
			LightInfluence = 0,
			Width0 = 0.36184,
			Width1 = 1.80918,
			Brightness = 3,
			TextureMode = Enum.TextureMode.Static,
			Texture = "rbxassetid://2316283203",
			Enabled = true,
			TextureSpeed = 3,
			CurveSize0 = 0,
			TextureLength = 0.90459,
			LightEmission = 0.2,
			Segments = 20,
			Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0,0.49375,0), NumberSequenceKeypoint.new(1,0,0) }),
		} },
		{ class = 'Beam', name = 'AccentTop', from = 'Top', to = 'Middle', props = {
			FaceCamera = false,
			CurveSize1 = 0,
			ZOffset = 0,
			LightInfluence = 0,
			Width0 = 0.6,
			Width1 = 1,
			Brightness = 3,
			TextureMode = Enum.TextureMode.Static,
			Texture = "rbxassetid://12251459424",
			Enabled = true,
			TextureSpeed = 1,
			CurveSize0 = 0,
			TextureLength = 15,
			LightEmission = 0.2,
			Segments = 20,
			Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0,1,0), NumberSequenceKeypoint.new(0.59989,0,0), NumberSequenceKeypoint.new(0.69704,0.90625,0), NumberSequenceKeypoint.new(1,1,0) }),
		} },
		{ class = 'Beam', name = 'Accent', from = 'BottomHandle', to = 'Accent', props = {
			FaceCamera = false,
			CurveSize1 = 0,
			ZOffset = 0,
			LightInfluence = 0,
			Width0 = 0.72367,
			Width1 = 0.04523,
			Brightness = 3,
			TextureMode = Enum.TextureMode.Static,
			Texture = "rbxassetid://12251459424",
			Enabled = true,
			TextureSpeed = 0.5,
			CurveSize0 = 0,
			TextureLength = 1.80918,
			LightEmission = 0.2,
			Segments = 20,
			Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0,1,0), NumberSequenceKeypoint.new(0.59989,0,0), NumberSequenceKeypoint.new(0.69704,0.90625,0), NumberSequenceKeypoint.new(1,1,0) }),
		} },
		{ class = 'ParticleEmitter', name = 'Stars', props = {
			WindAffectsDrag = false,
			ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume,
			FlipbookStartRandom = false,
			FlipbookFramerate = NumberRange.new(1,1),
			Drag = 5,
			ZOffset = 0,
			TimeScale = 1,
			LightInfluence = 0,
			FlipbookMode = Enum.ParticleFlipbookMode.OneShot,
			ShapePartial = 2,
			Lifetime = NumberRange.new(3,5),
			Speed = NumberRange.new(0.4523,0.4523),
			Brightness = 10,
			FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4,
			Texture = "rbxassetid://16940423887",
			Enabled = true,
			Acceleration = Vector3.new(0,-0.09046,0),
			RotSpeed = NumberRange.new(-15,15),
			ShapeInOut = Enum.ParticleEmitterShapeInOut.Inward,
			SpreadAngle = Vector2.new(360,360),
			LockedToPart = true,
			Rate = 15,
			Orientation = Enum.ParticleOrientation.FacingCamera,
			Rotation = NumberRange.new(0,360),
			Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0,0,0), NumberSequenceKeypoint.new(1,0,0) }),
			EmissionDirection = Enum.NormalId.Top,
			VelocityInheritance = 0,
			LightEmission = 0.5,
			Squash = NumberSequence.new({ NumberSequenceKeypoint.new(0,0,0), NumberSequenceKeypoint.new(1,0,0) }),
			Shape = Enum.ParticleEmitterShape.Sphere,
			Size = NumberSequence.new({ NumberSequenceKeypoint.new(0,0,0), NumberSequenceKeypoint.new(0.49867,0.06728,0.06728), NumberSequenceKeypoint.new(1,0,0) }),
		} },
		{ class = 'Beam', name = 'HandleStars', from = 'Middle', to = 'BottomHandle', props = {
			FaceCamera = true,
			CurveSize1 = 0,
			ZOffset = -0.05,
			LightInfluence = 0,
			Width0 = 0.4523,
			Width1 = 0.54276,
			Brightness = 3,
			TextureMode = Enum.TextureMode.Static,
			Texture = "rbxassetid://2316283203",
			Enabled = true,
			TextureSpeed = 1,
			CurveSize0 = 0,
			TextureLength = 0.90459,
			LightEmission = 0.2,
			Segments = 20,
			Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0,0.49375,0), NumberSequenceKeypoint.new(0.80077,0.1375,0), NumberSequenceKeypoint.new(1,1,0) }),
		} },
		{ class = 'Beam', name = 'Stardust', from = 'Top', to = 'Middle', props = {
			FaceCamera = false,
			CurveSize1 = 0,
			ZOffset = -0.09,
			LightInfluence = 0,
			Width0 = 0.36184,
			Width1 = 1.17597,
			Brightness = 3,
			TextureMode = Enum.TextureMode.Static,
			Texture = "rbxassetid://12781806168",
			Enabled = true,
			TextureSpeed = 0.5,
			CurveSize0 = 0,
			TextureLength = 1.80918,
			LightEmission = 0.2,
			Segments = 20,
			Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0,1,0), NumberSequenceKeypoint.new(1,0,0) }),
		} },
		{ class = 'Beam', name = 'HandleBeam', from = 'BottomHandle', to = 'Middle', props = {
			FaceCamera = true,
			CurveSize1 = 0,
			ZOffset = -0.1,
			LightInfluence = 0,
			Width0 = 0.36184,
			Width1 = 0.54276,
			Brightness = 3,
			TextureMode = Enum.TextureMode.Static,
			Texture = "rbxassetid://12781806168",
			Enabled = true,
			TextureSpeed = 0.5,
			CurveSize0 = 0,
			TextureLength = 1.80918,
			LightEmission = 0.2,
			Segments = 20,
			Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0,0,0), NumberSequenceKeypoint.new(1,0,0) }),
		} },
	},
}

local conns = {}

-- blue version of one effect; the module's own emitters are grey until they are colored
local function blueFor(inst)
	if inst:IsA('ParticleEmitter') or inst:IsA('Trail') or inst:IsA('Beam') then
		return BLUE_SEQ
	elseif inst:IsA('Light') then
		return BLUE_LIGHT
	end
	return nil
end

local function scaled(seq, by)
	local keys = {}
	for i, k in ipairs(seq.Keypoints) do
		keys[i] = NumberSequenceKeypoint.new(k.Time, k.Value * by, k.Envelope * by)
	end
	return NumberSequence.new(keys)
end

-- ---- locate + cache the real effect templates ----------------------------
local templates
local function buildTemplates()
	if templates then
		return templates
	end
	local mod
	pcall(function()
		mod = RS.CardinalClient.MainModule.Services.Tagged.Weapons:FindFirstChild('Starstrike')
	end)
	local impact = mod and mod:FindFirstChild('Impact')
	if not impact then
		return nil
	end
	local emitters, maxLife = {}, 0
	for _, c in ipairs(impact:GetChildren()) do
		if c:IsA('ParticleEmitter') then
			local clone = c:Clone()
			clone.Rate = 0 -- burst only (no continuous stream) = lighter
			clone.Color = BLUE_SEQ
			emitters[#emitters + 1] = { em = clone, count = c:GetAttribute('EmitCount') or 1 }
			maxLife = math.max(maxLife, clone.Lifetime.Max)
		end
	end
	if #emitters == 0 then
		return nil
	end
	local light = mod:FindFirstChild('PointLight')
	if light then
		light = light:Clone()
		light.Color = BLUE_LIGHT
		light.Brightness = 0
	end
	local star = mod:FindFirstChild('Star')
	if star then
		star = star:Clone()
		star.Anchored = true
		star.CanCollide, star.CanQuery, star.CanTouch, star.CastShadow = false, false, false, false
		for _, d in ipairs(star:GetDescendants()) do
			local col = blueFor(d)
			if col then
				d.Color = col
			end
			if d:IsA('Light') then
				d.Shadows = false
			elseif d:IsA('ParticleEmitter') then
				d.Size = scaled(d.Size, STAR_SCALE)
			elseif d:IsA('Trail') then
				d.Lifetime = STAR_TRAIL
			end
		end
	end
	templates = {
		emitters = emitters,
		sound = mod:FindFirstChild('Sound'),
		light = light,
		star = star,
		maxLife = math.max(maxLife, 0.5),
	}
	return templates
end

-- ---- hit sound -------------------------------------------------------------
-- The real sound sits on the target at volume 0.15 and fades past 10 studs from the CAMERA,
-- which makes it close to silent at a normal zoom. These play flat (no distance fade).
local voices, voiceAt, lastSound = {}, 0, 0

local function buildVoices()
	local t = buildTemplates()
	if #voices > 0 or not (t and t.sound) then
		return
	end
	for i = 1, SOUND_VOICES do
		local s = t.sound:Clone()
		s.Name = 'SB2StarstrikeHit'
		s.Volume = M.volume
		s.Parent = SoundService
		voices[i] = s
	end
end

local function playSound(now)
	if #voices == 0 or M.volume <= 0 or now - lastSound < SOUND_GAP then
		return
	end
	lastSound = now
	voiceAt = voiceAt % #voices + 1
	voices[voiceAt]:Play()
	M.stats.sounds += 1
end

function M.setVolume(v)
	M.volume = math.clamp(tonumber(v) or M.volume, 0, 10)
	for _, s in ipairs(voices) do
		s.Volume = M.volume
	end
	return M.volume
end

-- ---- hit burst -------------------------------------------------------------
local function posOf(target)
	if typeof(target) == 'Vector3' then
		return target
	end
	if typeof(target) ~= 'Instance' then
		return nil
	end
	if target:IsA('BasePart') then
		return target.Position
	end
	if target:IsA('Model') then
		return target:GetPivot().Position
	end
	return nil
end

local lastHit = setmetatable({}, { __mode = 'k' }) -- target -> os.clock()
local winStart, winCount = 0, 0
local liveAtts, live = {}, 0
local swingUntil = 0

local function dropBurst(att)
	if liveAtts[att] then
		liveAtts[att] = nil
		live -= 1
		att:Destroy()
	end
end

local function spawnBurst(pos)
	local t = buildTemplates()
	if not t then
		return
	end
	local att = Instance.new('Attachment')
	liveAtts[att] = true
	live += 1
	task.delay(t.maxLife + 0.15, dropBurst, att)
	att.Parent = workspace.Terrain
	att.WorldPosition = pos
	if t.light then
		local l = t.light:Clone()
		l.Parent = att
		TweenService:Create(l, TweenInfo.new(0.5, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), {
			Range = 0,
			Brightness = 4,
		}):Play()
	end
	for _, rec in ipairs(t.emitters) do
		local e = rec.em:Clone()
		e.Parent = att
		e:Emit(rec.count)
	end
	M.stats.bursts += 1
end

function M.fire(target)
	if not M.on or target == nil then
		return
	end
	local now = os.clock()
	swingUntil = math.max(swingUntil, now + HIT_SWING_TIME)
	pcall(playSound, now)
	local lt = lastHit[target]
	if lt and now - lt < PER_TARGET_COOLDOWN then
		return
	end
	if now - winStart >= 1 then
		winStart, winCount = now, 0
	end
	if winCount >= MAX_BURSTS_PER_SEC or live >= MAX_LIVE then
		return
	end
	local ok, pos = pcall(posOf, target)
	if not ok or not pos then
		return
	end
	lastHit[target] = now
	winCount += 1
	pcall(spawnBurst, pos)
end

-- ---- blue weapon aura ------------------------------------------------------
local painted = {} -- effect -> its own color
local tool, toolConn

-- the color an effect had before the blue, for AuraColor.lua
function M.ownColor(d)
	return painted[d]
end

local function paint(d)
	local a = getgenv().SB2AuraColor
	if type(a) == 'table' and type(a.weaponActive) == 'function' and a.weaponActive() then
		return -- you picked a weapon aura color: that one wins
	end
	local gh = getgenv().SB2GlacierHeart
	if type(gh) == 'table' and type(gh.active) == 'function' and gh.active() and d:GetAttribute('_SB2AuraPreviewClone') then
		return -- Glacier Heart has its own colors
	end
	local col = blueFor(d)
	if col and d.Color ~= col then
		painted[d] = d.Color -- also refreshed when a dye repaints the weapon meanwhile
		d.Color = col
	end
end

local function unpaint()
	for d, old in pairs(painted) do
		pcall(function()
			if d.Color == blueFor(d) then
				d.Color = old
			end
		end)
	end
	table.clear(painted)
end

-- body aura (optional), through AuraColor.lua
local auraWas
local function bodyAura(on)
	local a = getgenv().SB2AuraColor
	if on then
		if not auraWas and type(a) == 'table' and type(a.setByName) == 'function' then
			auraWas = { api = a, on = a.on == true, index = a.index }
			pcall(a.setByName, 'Blue')
		end
		return
	end
	local was = auraWas
	auraWas = nil
	-- leave it alone if AuraColor was reloaded or you picked another color meanwhile
	if was and was.api == a and a.names and a.names[a.index] == 'Blue' then
		a.index = was.index
		if was.on then
			pcall(a.apply)
		else
			pcall(a.set, false)
		end
	end
end

function M.setBodyAura(v)
	M.bodyAura = v == true
	bodyAura(M.on and M.bodyAura)
	return M.bodyAura
end

-- ---- star swirl ------------------------------------------------------------
local starFolder
local starParts, starInfo, starCFs = {}, {}, {}
local blade, tipPos, basePos
local glowPart, glowOffset

local function clearStars()
	if starFolder then
		starFolder:Destroy()
		starFolder = nil
	end
	table.clear(starParts)
	table.clear(starInfo)
	table.clear(starCFs)
	glowPart, glowOffset = nil, nil
end

-- The real glow on an anchored invisible part that follows the blade, stretched to its length.
-- Nothing is attached to your character.
local function buildGlow()
	local len = math.max(blade.Size.X, blade.Size.Y, blade.Size.Z)
	local k = math.clamp(len / GLOW.bladeLength, 0.3, 4)
	local p = Instance.new('Part')
	p.Name = 'Glow'
	p.Size = GLOW.size * k
	p.Transparency = 1
	p.Anchored = true
	p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = false, false, false, false
	local points = {}
	for name, cf in pairs(GLOW.points) do
		local a = Instance.new('Attachment')
		a.Name = name
		a.CFrame = cf.Rotation + cf.Position * k
		a.Parent = p
		points[name] = a
	end
	for _, rec in ipairs(GLOW.effects) do
		local e = Instance.new(rec.class)
		e.Name = rec.name
		for prop, value in pairs(rec.props) do
			pcall(function()
				e[prop] = value
			end)
		end
		e.Color = BLUE_SEQ
		if rec.from then
			e.Attachment0, e.Attachment1 = points[rec.from], points[rec.to]
			e.Width0 *= k
			e.Width1 *= k
			e.CurveSize0 *= k
			e.CurveSize1 *= k
		else
			e.Size = scaled(e.Size, k)
		end
		e.Parent = p
	end
	-- the real blade points its tip along +Z; turn that onto this blade's tip
	local z = tipPos.Unit
	local up = math.abs(z.Y) > 0.9 and Vector3.xAxis or Vector3.yAxis
	local x = up:Cross(z).Unit
	local turn = CFrame.fromMatrix(Vector3.zero, x, z:Cross(x), z)
	glowOffset = turn * (GLOW.rel.Rotation + GLOW.rel.Position * k)
	p.CFrame = blade.CFrame * glowOffset
	p.Parent = starFolder
	glowPart = p
end

local function buildStars()
	clearStars()
	local t = buildTemplates()
	if not (t and t.star and blade) then
		return
	end
	-- under the Camera: the map / skill-effect cleaners never look there
	starFolder = Instance.new('Folder')
	starFolder.Name = 'SB2StarstrikeStars'
	for i = 1, STAR_COUNT do
		local p = t.star:Clone()
		p.CFrame = CFrame.new(blade.Position)
		p.Parent = starFolder
		starParts[i] = p
		starCFs[i] = p.CFrame
		starInfo[i] = {
			speed = 1 + math.random() * 2,
			offset = Vector3.new(math.random(-1, 1), math.random(-1, 1), math.random(-1, 1)),
			trail = p:FindFirstChildOfClass('Trail'),
		}
	end
	pcall(buildGlow)
	starFolder.Parent = workspace.CurrentCamera
end

-- the two ends of the blade in its own space; the tip is the end away from the handle
local function measureBlade(rw)
	local s = blade.Size
	local axis = (s.X >= s.Y and s.X >= s.Z) and Vector3.xAxis or (s.Y >= s.Z and Vector3.yAxis or Vector3.zAxis)
	local half = axis * (math.max(s.X, s.Y, s.Z) / 2)
	local handle = rw:FindFirstChild('Handle')
	if handle and handle:IsA('BasePart') and blade.CFrame:PointToObjectSpace(handle.Position):Dot(axis) > 0 then
		half = -half
	end
	tipPos, basePos = half, -half
end

local noiseT = 0
local function stepStars(dt)
	if #starParts == 0 or not (blade and blade.Parent) then
		return
	end
	if glowPart then
		glowPart.CFrame = blade.CFrame * glowOffset
	end
	dt = math.min(dt, 0.1)
	noiseT += dt * 0.35
	local now = os.clock()
	local swinging = now < swingUntil
	local spot = tipPos
	if not swinging then
		local a = (now / TRAVEL_TIME) % 2
		spot = tipPos:Lerp(basePos, a > 1 and 2 - a or a)
	end
	local goal = blade.CFrame * spot
	for i, info in ipairs(starInfo) do
		local cf = starCFs[i]
		local to = goal
			+ info.offset
			+ Vector3.new(math.noise(noiseT, i, 0), math.noise(0, noiseT, i), math.noise(i, 0, noiseT)) * 0.75
		if (to - cf.Position).Magnitude > 60 then
			-- you teleported: jump along instead of drawing a streak across the map
			starCFs[i] = CFrame.new(to)
			if info.trail then
				info.trail:Clear()
			end
		else
			starCFs[i] = cf:Lerp(CFrame.new(to), 1 - math.exp(-info.speed * (swinging and 3 or 1) * dt))
		end
	end
	workspace:BulkMoveTo(starParts, starCFs, Enum.BulkMoveMode.FireCFrameChanged)
end

-- ---- follow the equipped weapon and the character --------------------------
local function dropTool()
	if toolConn then
		toolConn:Disconnect()
		toolConn = nil
	end
	unpaint()
	clearStars()
	tool, blade = nil, nil
end

local function rightWeapon()
	local ci = workspace:FindFirstChild('CharacterItems')
	local mine = ci and ci:FindFirstChild(tostring(LP.UserId))
	return mine and mine:FindFirstChild('RightWeapon')
end

local human, humanConn
local function onAnim(track)
	local anim = track.Animation
	if anim and string.sub(anim.Name, 1, 5) == 'Swing' then
		local len = track.Length / math.max(track.Speed, 0.1)
		swingUntil = math.max(swingUntil, os.clock() + math.clamp(len, 0.3, 1.5))
	end
end

-- twice a second: cheap, and it needs no listeners on things the game replaces
local function check()
	local rw = rightWeapon()
	local now = rw and rw:FindFirstChild('Tool')
	if now ~= tool then
		dropTool()
		tool = now
		if tool then
			toolConn = tool.DescendantAdded:Connect(function(d)
				if M.on then
					pcall(paint, d)
				end
			end)
		end
	end
	if tool then
		for _, d in ipairs(tool:GetDescendants()) do
			paint(d)
		end
		if not (blade and blade.Parent) then
			local b = tool:FindFirstChild('Blade') or tool:FindFirstChild('BladeMesh')
			blade = b and b:IsA('BasePart') and b or nil
			if blade then
				measureBlade(rw)
			end
		end
		if blade and not (starFolder and starFolder.Parent) then
			buildStars()
		end
	end
	local ch = LP.Character
	local h = ch and ch:FindFirstChildOfClass('Humanoid')
	if h ~= human then
		if humanConn then
			humanConn:Disconnect()
			humanConn = nil
		end
		human = h
		if h then
			humanConn = h.AnimationPlayed:Connect(onAnim)
		end
	end
	if M.bodyAura then
		bodyAura(true) -- AuraColor may be loaded later than this
	end
end

-- ---- on / off --------------------------------------------------------------
local function stop()
	M.on = false
	for _, c in ipairs(conns) do
		c:Disconnect()
	end
	table.clear(conns)
	if humanConn then
		humanConn:Disconnect()
	end
	human, humanConn = nil, nil
	dropTool()
	bodyAura(false)
	for att in pairs(table.clone(liveAtts)) do
		dropBurst(att)
	end
	for _, s in ipairs(voices) do
		s:Destroy()
	end
	table.clear(voices)
end
M.stop = stop

local function start()
	M.on = true
	buildVoices()
	local ev = RS:FindFirstChild('Event')
	if ev then
		conns[#conns + 1] = ev.OnClientEvent:Connect(function(kind, data)
			if kind ~= 'Graphics' or type(data) ~= 'table' or data[1] ~= 'Combat Hit' then
				return
			end
			local hit = data[2]
			local a = type(hit) == 'table' and hit.EntityA
			if a and (a == LP.Character or (typeof(a) == 'Instance' and a.Name or tostring(a)) == LP.Name) then
				M.stats.hits += 1
				M.fire(hit.EntityB)
			end
		end)
	end
	local lastCheck = 0
	conns[#conns + 1] = RunService.Heartbeat:Connect(function(dt)
		local now = os.clock()
		if now - lastCheck >= 0.5 then
			lastCheck = now
			pcall(check)
		end
		stepStars(dt)
	end)
end

function M.setEnabled(v)
	v = v == true
	if v ~= M.on then
		if v then
			start()
		else
			stop()
		end
	end
	return M.on
end

if wasOn then
	start() -- reloaded while in use: carry on
end

print('[StarstrikeFX] loaded ' .. M.version)
return M
