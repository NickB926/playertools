-- MeshForge swings: procedural custom swing animations layered on top of the game's animations
-- (client-side only: only you see them). Joints are R15 AnimationConstraints; offsets are applied
-- to Transform every Stepped, after the Animator has written its pose.
--   local S = loadstring(readfile('PlayerTools/MeshForge_Swings.lua'))()
--   S.play('Meteor Slam')    S.auto(true)    S.auto(false)    S.list()
local RunService = game:GetService('RunService')
local TweenService = game:GetService('TweenService')
local Players = game:GetService('Players')
local RS = game:GetService('ReplicatedStorage')
local G = getgenv()
local S = G.MFSwing or {}
G.MFSwing = S
local lp = Players.LocalPlayer
local rad = math.rad

local function C(r, g, b) return Color3.fromRGB(r, g, b) end

-- ---------- swing library ----------
-- keys: { t = seconds, J = { joint = {rx, ry, rz [, px, py, pz]} } }  (degrees / studs, joint-local)
-- joints: Root Waist Neck RShoulder RElbow RWrist LShoulder LElbow RHip LHip Grip
-- events: { t = seconds, fn = 'shock'|'burst'|'thrust'|'spinring' }
S.swings = {}

S.swings['Crescent Cleave'] = { len = 1.15, keys = {
	{ t = 0.00, J = {} },
	{ t = 0.22, J = { Root = { 0, -40, 0, 0, -0.25, 0 }, Waist = { -8, -55, 0 }, Neck = { 0, 30, 0 }, RShoulder = { 70, 0, 60 }, RElbow = { 45, 0, 0 }, LShoulder = { 40, 0, -25 }, RHip = { 25, 0, 0 }, LHip = { -10, 0, 0 } } },
	{ t = 0.40, J = { Root = { 0, 90, 0, 0, 0.2, 0 }, Waist = { 0, 20, 0 }, Neck = { 0, -10, 0 }, RShoulder = { 88, 0, 88 }, RElbow = { 5, 0, 0 }, LShoulder = { 25, 0, -70 } } },
	{ t = 0.62, J = { Root = { 0, 270, 0, 0, 0.45, 0 }, Waist = { 0, 25, 0 }, RShoulder = { 90, 0, 90 }, RElbow = { 0, 0, 0 }, LShoulder = { 20, 0, -75 } } },
	{ t = 0.80, J = { Root = { 0, 385, 0, 0, 0.1, 0 }, Waist = { -5, 35, 0 }, RShoulder = { 75, 0, 55 }, RElbow = { 15, 0, 0 }, LShoulder = { 25, 0, -30 } } },
	{ t = 1.15, J = { Root = { 0, 360, 0 } } },
}, events = { { t = 0.45, fn = 'spinring' } } }

S.swings['Meteor Slam'] = { len = 1.45, keys = {
	{ t = 0.00, J = {} },
	{ t = 0.16, J = { Root = { 0, 0, 0, 0, -0.5, 0 }, Waist = { -12, 0, 0 }, RShoulder = { 30, 0, 15 }, RElbow = { 40, 0, 0 }, LShoulder = { 25, 0, -15 }, RHip = { 45, 0, 0 }, LHip = { 35, 0, 0 } } },
	{ t = 0.42, J = { Root = { 0, 0, 0, 0, 2.6, 0 }, Waist = { 24, 0, 0 }, Neck = { 18, 0, 0 }, RShoulder = { 178, 0, 8 }, RElbow = { 35, 0, 0 }, LShoulder = { 168, 0, -8 }, LElbow = { 35, 0, 0 }, RHip = { 45, 0, 0 }, LHip = { -25, 0, 0 } } },
	{ t = 0.52, J = { Root = { 0, 0, 0, 0, 2.3, 0 }, Waist = { 28, 0, 0 }, Neck = { 20, 0, 0 }, RShoulder = { 185, 0, 8 }, RElbow = { 25, 0, 0 }, LShoulder = { 175, 0, -8 }, LElbow = { 25, 0, 0 }, RHip = { 40, 0, 0 }, LHip = { -20, 0, 0 } } },
	{ t = 0.66, J = { Root = { 0, 0, 0, 0, -0.8, 0 }, Waist = { -45, 0, 0 }, Neck = { -12, 0, 0 }, RShoulder = { 50, 0, 0 }, RElbow = { 0, 0, 0 }, LShoulder = { 45, 0, 0 }, RHip = { 75, 0, 0 }, LHip = { -45, 0, 0 } } },
	{ t = 1.05, J = { Root = { 0, 0, 0, 0, -0.65, 0 }, Waist = { -38, 0, 0 }, RShoulder = { 48, 0, 0 }, LShoulder = { 42, 0, 0 }, RHip = { 65, 0, 0 }, LHip = { -38, 0, 0 } } },
	{ t = 1.45, J = {} },
}, events = { { t = 0.66, fn = 'shock' } } }

S.swings['Tempest Flurry'] = { len = 1.3, keys = {
	{ t = 0.00, J = {} },
	{ t = 0.12, J = { Waist = { 0, -45, 0 }, Neck = { 0, 20, 0 }, RShoulder = { 155, 0, 60 }, RElbow = { 35, 0, 0 }, RWrist = { 0, 0, 30 }, LShoulder = { 30, 0, -20 } } },
	{ t = 0.28, J = { Waist = { -10, 42, 0 }, RShoulder = { 30, 0, -20 }, RElbow = { 10, 0, 0 }, RWrist = { 0, 0, -35 }, LShoulder = { 20, 0, -40 } } },
	{ t = 0.42, J = { Waist = { 0, 38, 0 }, RShoulder = { 150, 0, -30 }, RElbow = { 40, 0, 0 }, RWrist = { 0, 0, -45 } } },
	{ t = 0.58, J = { Waist = { -10, -45, 0 }, RShoulder = { 35, 0, 75 }, RElbow = { 5, 0, 0 }, RWrist = { 0, 0, 45 } } },
	{ t = 0.72, J = { Root = { 0, -20, 0 }, Waist = { 0, -35, 0 }, RShoulder = { 95, 0, 90 }, RElbow = { 45, 0, 0 } } },
	{ t = 0.88, J = { Root = { 0, 25, 0, 0, 0.35, 0 }, Waist = { 0, 48, 0 }, RShoulder = { 90, 0, -15 }, RElbow = { 0, 0, 0 } } },
	{ t = 1.00, J = { Root = { 0, 10, 0, 0, 0.5, 0 }, Waist = { 15, 10, 0 }, RShoulder = { 175, 0, 15 }, RElbow = { 20, 0, 0 } } },
	{ t = 1.12, J = { Waist = { -30, 0, 0 }, RShoulder = { 40, 0, 5 }, RElbow = { 0, 0, 0 }, RHip = { 35, 0, 0 } } },
	{ t = 1.30, J = {} },
}, events = { { t = 0.28, fn = 'burst' }, { t = 0.58, fn = 'burst' }, { t = 0.88, fn = 'burst' }, { t = 1.12, fn = 'burst' } } }

S.swings['Twirl Thrust'] = { len = 1.35, keys = {
	{ t = 0.00, J = {} },
	{ t = 0.14, J = { RShoulder = { 80, 0, 25 }, RElbow = { 20, 0, 0 }, Grip = { 0, 0, 0 } } },
	{ t = 0.56, J = { RShoulder = { 88, 0, 30 }, RElbow = { 15, 0, 0 }, Grip = { 1080, 0, 0 }, Waist = { 0, -15, 0 } } },
	{ t = 0.72, J = { Root = { 0, -25, 0, 0, -0.2, 0 }, Waist = { 8, -40, 0 }, RShoulder = { 60, 0, 15 }, RElbow = { 115, 0, 0 }, Grip = { 1150, 0, 0 }, RHip = { 20, 0, 0 } } },
	{ t = 0.84, J = { Root = { 0, 25, 0, 0, 0, -1.4 }, Waist = { -12, 32, 0 }, RShoulder = { 96, 0, 0 }, RElbow = { 0, 0, 0 }, Grip = { 1170, 0, 0 }, RHip = { 55, 0, 0 }, LHip = { -35, 0, 0 } } },
	{ t = 1.05, J = { Root = { 0, 22, 0, 0, 0, -1.3 }, Waist = { -10, 28, 0 }, RShoulder = { 94, 0, 0 }, Grip = { 1170, 0, 0 }, RHip = { 50, 0, 0 }, LHip = { -30, 0, 0 } } },
	{ t = 1.35, J = { Grip = { 1080, 0, 0 } } },
}, events = { { t = 0.84, fn = 'thrust' } } }

S.swings['Vortex Rise'] = { len = 1.6, keys = {
	{ t = 0.00, J = {} },
	{ t = 0.18, J = { Root = { 0, -30, 0, 0, -0.6, 0 }, Waist = { -15, -30, 0 }, RShoulder = { 20, 0, 40 }, RElbow = { 60, 0, 0 }, RHip = { 50, 0, 0 }, LHip = { 40, 0, 0 } } },
	{ t = 0.50, J = { Root = { 0, 300, 0, 0, 2.5, 0 }, Waist = { 10, 0, 0 }, RShoulder = { 120, 0, 80 }, RElbow = { 0, 0, 0 }, LShoulder = { 60, 0, -80 }, RHip = { 30, 0, 0 }, LHip = { 10, 0, 0 } } },
	{ t = 0.80, J = { Root = { 0, 720, 0, 0, 4.0, 0 }, Waist = { 15, 0, 0 }, RShoulder = { 170, 0, 30 }, RElbow = { 10, 0, 0 }, LShoulder = { 120, 0, -60 }, RHip = { 20, 0, 0 } } },
	{ t = 0.95, J = { Root = { 0, 760, 0, 0, 3.8, 0 }, Waist = { 25, 0, 0 }, RShoulder = { 185, 0, 10 }, RElbow = { 20, 0, 0 }, LShoulder = { 170, 0, -10 } } },
	{ t = 1.12, J = { Root = { 0, 720, 0, 0, -0.7, 0 }, Waist = { -40, 0, 0 }, RShoulder = { 45, 0, 0 }, RElbow = { 0, 0, 0 }, LShoulder = { 40, 0, 0 }, RHip = { 70, 0, 0 }, LHip = { -40, 0, 0 } } },
	{ t = 1.6, J = { Root = { 0, 720, 0 } } },
}, events = { { t = 0.35, fn = 'spinring' }, { t = 0.7, fn = 'spinring' }, { t = 1.12, fn = 'shock' } } }

S.order = { 'Crescent Cleave', 'Tempest Flurry', 'Twirl Thrust', 'Meteor Slam', 'Vortex Rise' }
function S.list() return S.order end

-- ---------- rig access ----------
local JOINTS = {
	Root = { 'LowerTorso', 'Root' }, Waist = { 'UpperTorso', 'Waist' }, Neck = { 'Head', 'Neck' },
	RShoulder = { 'RightUpperArm', 'RightShoulder' }, RElbow = { 'RightLowerArm', 'RightElbow' }, RWrist = { 'RightHand', 'RightWrist' },
	LShoulder = { 'LeftUpperArm', 'LeftShoulder' }, LElbow = { 'LeftLowerArm', 'LeftElbow' }, LWrist = { 'LeftHand', 'LeftWrist' },
	RHip = { 'RightUpperLeg', 'RightHip' }, LHip = { 'LeftUpperLeg', 'LeftHip' },
	Grip = { 'RightHand', 'Handle' },
}
local function joint(name)
	local ch = lp.Character
	local spec = JOINTS[name]
	local p = ch and ch:FindFirstChild(spec[1])
	return p and p:FindFirstChild(spec[2])
end

-- ---------- interpolation ----------
-- Cubic Hermite (Catmull-Rom style) through the keys: velocity carries through each key instead of
-- stopping dead at every key (that stop-start is what made the old swings look chopped).
local TENSION = 0.85
local function sample(sw, t, name)
	local keys = sw.keys
	local n = #keys
	local function v(i, k) local J = keys[i].J[name] return J and J[k] or 0 end
	local out = {}
	if t <= keys[1].t then for k = 1, 6 do out[k] = v(1, k) end return out end
	if t >= keys[n].t then for k = 1, 6 do out[k] = v(n, k) end return out end
	local i = 1
	while i < n - 1 and t > keys[i + 1].t do i += 1 end
	local t0, t1 = keys[i].t, keys[i + 1].t
	local h = math.max(1e-3, t1 - t0)
	local u = (t - t0) / h
	local u2, u3 = u * u, u * u * u
	local h00, h10, h01, h11 = 2 * u3 - 3 * u2 + 1, u3 - 2 * u2 + u, -2 * u3 + 3 * u2, u3 - u2
	for k = 1, 6 do
		local p0, p1 = v(i, k), v(i + 1, k)
		local function tan(ia, ib, ic)
			-- monotone slope at key ib: zero at peaks/valleys so the curve never overshoots a key
			local da = (v(ib, k) - v(ia, k)) / math.max(1e-3, keys[ib].t - keys[ia].t)
			local db = (v(ic, k) - v(ib, k)) / math.max(1e-3, keys[ic].t - keys[ib].t)
			if da * db <= 0 then return 0 end
			return 2 / (1 / da + 1 / db)
		end
		local m0 = (i > 1) and tan(i - 1, i, i + 1) or 0
		local m1 = (i + 1 < n) and tan(i, i + 1, i + 2) or 0
		out[k] = h00 * p0 + h10 * h * m0 + h01 * p1 + h11 * h * m1
	end
	return out
end
local function toCF(v) return CFrame.new(v[4] or 0, v[5] or 0, v[6] or 0) * CFrame.Angles(rad(v[1]), rad(v[2]), rad(v[3])) end

-- ---------- effects ----------
local function theme()
	local M = G.MeshForge
	local d = G.MeshForgeDesign
	return (M and M.themes and d and M.themes[d]) or ColorSequence.new(C(255, 255, 255), C(170, 200, 255))
end
local function themeColor() return theme().Keypoints[#theme().Keypoints].Value end
local function themeHot() return theme().Keypoints[1].Value end

local trail
local function ensureTrail()
	local f = workspace:FindFirstChild('CharacterItems')
	f = f and f:FindFirstChild(tostring(lp.UserId))
	local h = f and f:FindFirstChild('RightWeapon') and f.RightWeapon:FindFirstChild('Handle', true)
	if not h then return nil end
	if trail and trail.Parent == h then return trail end
	local a0 = Instance.new('Attachment'); a0.Name = 'MFTrail0'; a0.Position = Vector3.new(0, 1.8, 0); a0.Parent = h
	local a1 = Instance.new('Attachment'); a1.Name = 'MFTrail1'; a1.Position = Vector3.new(0, 10, 0); a1.Parent = h
	a0.Position = Vector3.new(0, 6.5, 0); a1.Position = Vector3.new(0, 10.2, 0) -- outer part of the blade only: a crisp arc, not a sheet
	trail = Instance.new('Trail')
	trail.Attachment0 = a0; trail.Attachment1 = a1
	trail.Lifetime = 0.3; trail.MinLength = 0; trail.LightEmission = 1; trail.LightInfluence = 0
	trail.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.05), NumberSequenceKeypoint.new(0.35, 0.45), NumberSequenceKeypoint.new(1, 1) })
	trail.WidthScale = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 0) }); trail.FaceCamera = false; trail.Enabled = false
	trail:SetAttribute('_MeshForge', true); a0:SetAttribute('_MeshForge', true); a1:SetAttribute('_MeshForge', true)
	trail.Parent = h
	return trail
end

local fxFolder = workspace.CurrentCamera:FindFirstChild('MFSwingFX') or Instance.new('Folder')
fxFolder.Name = 'MFSwingFX'; fxFolder.Parent = workspace.CurrentCamera -- under the Camera so dodge scripts skip it

local ringTemplate
local function ring()
	if ringTemplate then return ringTemplate:Clone() end
	local M = G.MeshForge
	local b = M.newBuilder(Enum.Material.Neon)
	local rings, cols = {}, {}
	for i = 0, 48 do
		local u = i / 48 * math.pi * 2
		local radial = Vector3.new(math.cos(u), 0, math.sin(u))
		local rr = {}
		for j = 0, 5 do
			local v = j / 6 * math.pi * 2
			rr[#rr + 1] = radial * 1 + radial * math.cos(v) * 0.06 + Vector3.yAxis * math.sin(v) * 0.06
		end
		rings[#rings + 1] = rr; cols[#cols + 1] = Color3.new(1, 1, 1)
	end
	b:loft(rings, cols, false, false)
	local chunk = b:build()[1]
	local mp = game:GetService('AssetService'):CreateMeshPartAsync(Content.fromObject(chunk[1]))
	mp.Material = Enum.Material.Neon; mp.Anchored = true; mp.CanCollide = false; mp.CanQuery = false; mp.CanTouch = false; mp.CastShadow = false
	ringTemplate = mp
	return mp:Clone()
end

local function burstAt(pos, color, n, speed, size, tex)
	local p = Instance.new('Part'); p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false
	p.Transparency = 1; p.Size = Vector3.new(0.2, 0.2, 0.2); p.CFrame = CFrame.new(pos); p.Parent = fxFolder
	local e = Instance.new('ParticleEmitter')
	e.Texture = tex or 'rbxasset://textures/particles/sparkles_main.dds'
	e.Color = color; e.LightEmission = math.min(1, (G.MFGlow or 0.3) * 1.6); e.LightInfluence = 0
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size or 0.3), NumberSequenceKeypoint.new(0.3, (size or 0.3) * 0.8), NumberSequenceKeypoint.new(1, 0) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.6, 0.3), NumberSequenceKeypoint.new(1, 1) })
	e.Speed = speed or NumberRange.new(6, 14); e.Lifetime = NumberRange.new(0.45, 0.9); e.Drag = 4
	e.SpreadAngle = Vector2.new(180, 180); e.Rate = 0; e.Rotation = NumberRange.new(0, 360)
	e.Parent = p
	e:Emit(n or 40)
	game:GetService('Debris'):AddItem(p, 1.5)
end

local function shockwave(pos, color, maxSize, dur, tiltCF)
	local ok, r = pcall(ring)
	if not ok or not r then return end
	r.Color = color; r.Size = Vector3.new(1, 0.12, 1); r.CFrame = CFrame.new(pos) * (tiltCF or CFrame.identity); r.Transparency = 0
	r.Parent = fxFolder
	local ti = TweenInfo.new(dur or 0.6, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
	TweenService:Create(r, ti, { Size = Vector3.new(maxSize, 0.5, maxSize), Transparency = 1 }):Play()
	game:GetService('Debris'):AddItem(r, (dur or 0.6) + 0.1)
	local gl = G.MFGlow or 0.3
	local l = Instance.new('PointLight'); l.Color = color; l.Range = 18 * (0.4 + gl * 0.6); l.Brightness = 4 * gl * 0.5; l.Parent = r
	r.Transparency = 0.35
end

local function groundBelow(pos)
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = { lp.Character, workspace:FindFirstChild('CharacterItems'), fxFolder }
	params.FilterType = Enum.RaycastFilterType.Exclude
	local hit = workspace:Raycast(pos, Vector3.new(0, -30, 0), params)
	return hit and hit.Position or (pos - Vector3.new(0, 3, 0))
end

local EVENTS = {}
EVENTS.shock = function(root)
	local g = groundBelow(root.Position) + Vector3.new(0, 0.15, 0)
	local front = g + root.CFrame.LookVector * 3
	shockwave(front, themeColor(), 26, 0.7)
	shockwave(front, themeHot(), 14, 0.45)
	burstAt(front, theme(), 90, NumberRange.new(10, 22), 0.45)
	burstAt(front + Vector3.new(0, 0.5, 0), ColorSequence.new(C(60, 60, 60), C(20, 20, 20)), 25, NumberRange.new(3, 7), 1.6, 'rbxasset://textures/particles/smoke_main.dds')
	local cam = workspace.CurrentCamera
	task.spawn(function()
		for i = 1, 10 do
			cam.CFrame = cam.CFrame * CFrame.new((math.random() - 0.5) * 0.5 * (1 - i / 10), (math.random() - 0.5) * 0.5 * (1 - i / 10), 0)
			RunService.RenderStepped:Wait()
		end
	end)
end
EVENTS.burst = function(root)
	burstAt(root.Position + root.CFrame.LookVector * 4 + Vector3.new(0, 1, 0), theme(), 30, NumberRange.new(6, 12), 0.3)
end
EVENTS.thrust = function(root)
	local p = root.Position + root.CFrame.LookVector * 7 + Vector3.new(0, 0.6, 0)
	shockwave(p, themeColor(), 9, 0.4, CFrame.lookAt(Vector3.zero, root.CFrame.LookVector) * CFrame.Angles(rad(90), 0, 0))
	burstAt(p, theme(), 60, NumberRange.new(8, 18), 0.35)
end
-- afterimage: a glowing translucent copy of the character + sword, fading out where it stood
EVENTS.ghost = function(root)
	local ch = lp.Character; if not ch then return end
	local col = themeColor()
	local srcs = {}
	for _, d in ipairs(ch:GetDescendants()) do if d:IsA('BasePart') and d.Transparency < 0.9 and d.Name ~= 'HumanoidRootPart' then srcs[#srcs + 1] = d end end
	local f = workspace:FindFirstChild('CharacterItems'); f = f and f:FindFirstChild(tostring(lp.UserId))
	if f then for _, d in ipairs(f:GetDescendants()) do if d:IsA('BasePart') and d.LocalTransparencyModifier < 0.9 and d.Transparency < 0.9 then srcs[#srcs + 1] = d end end end
	for i = 1, math.min(#srcs, 60) do
		local s = srcs[i]
		local ok, c = pcall(function()
			local p
			if s:IsA('MeshPart') then p = s:Clone(); p:ClearAllChildren() else p = Instance.new('Part'); p.Size = s.Size end
			return p
		end)
		if ok and c then
			c.Anchored = true; c.CanCollide = false; c.CanQuery = false; c.CanTouch = false; c.CastShadow = false
			c.CFrame = s.CFrame; c.Material = Enum.Material.Neon; c.Color = col; c.Transparency = 0.55; c.LocalTransparencyModifier = 0
			if c:IsA('MeshPart') then pcall(function() c.TextureID = '' end) end
			c.Parent = fxFolder
			TweenService:Create(c, TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Transparency = 1 }):Play()
			game:GetService('Debris'):AddItem(c, 0.5)
		end
	end
end
EVENTS.slash = function(root)
	local p = root.Position + root.CFrame.LookVector * 3 + Vector3.new(0, 1.2, 0)
	shockwave(p, themeHot(), 11, 0.28, CFrame.lookAt(Vector3.zero, root.CFrame.LookVector) * CFrame.Angles(0, 0, math.rad(math.random(-35, 35))))
	burstAt(p, theme(), 22, NumberRange.new(6, 12), 0.25)
end
S.events = EVENTS -- lets moveset files add their own effects (e.g. MeshForge_M1_Chronos.lua)
EVENTS.spinring = function(root)
	shockwave(root.Position, themeColor(), 22, 0.55)
	burstAt(root.Position, theme(), 50, NumberRange.new(8, 16), 0.35)
end

-- ---------- player (v2: cross-faded, no snapping) ----------
-- Every swing blends in from whatever pose was showing (the game's or the previous swing's), holds its
-- final pose briefly, then blends back out to the game's animation. Consecutive combo steps flow into
-- each other instead of snapping through the default rig pose.
S.current = nil
S.recover = nil
local state = {}
local BLEND_IN, HOLD, BLEND_OUT = 0.09, 0.1, 0.24
local function smooth(x) x = math.clamp(x, 0, 1) return x * x * x * (x * (x * 6 - 15) + 10) end
function S.play(name, opts)
	opts = opts or {}
	local sw = S.swings[name or S.order[1]]
	if not sw then return false end
	local from = {}
	for j, st in pairs(state) do if st.last and j.Parent then from[j] = st.last end end
	if not sw.used then
		sw.used = {}
		for _, k in ipairs(sw.keys) do for jn in pairs(k.J) do sw.used[jn] = true end end
	end
	S.current = { sw = sw, t0 = os.clock(), fired = {}, replace = opts.replace, base = opts.base or sw.base,
		rate = (opts.duration and (sw.len / opts.duration) or 1) * (S.speed or 1), from = from }
	S.recover = nil
	local tr = ensureTrail()
	if tr then tr.Color = theme(); tr.Enabled = true end
	return true
end

-- ---------- held stances ----------
-- A design can rest in its own stance between swings (e.g. a two-handed katana guard). Arms and grip are
-- replaced outright; torso/neck are added on top of the game's pose so walking still looks natural.
S.holds = S.holds or {}
S.holds.katana = {
	Waist = { 0, 14, 0 }, Neck = { 0, -10, 0 },
	RShoulder = { 48, 0, -18 }, RElbow = { 52, 0, 0 }, RWrist = { 0, 0, 0 },
	LShoulder = { 58, 0, 34 }, LElbow = { 62, 0, 0 },
	Grip = { -55, 0, 0 },
}
-- per weapon type, solved in game: the grip aims the weapon (blade along a chosen direction, edge facing
-- forward) and the left arm is searched so the left hand lands on the handle / shaft for two-handed types
S.holds.scythe = { -- two-handed reaper guard: shaft diagonal across the body, head high and forward-left, blade facing out
	Waist = { 0, 15, 0 }, Neck = { 0, -10, 0 },
	RShoulder = { 15, 0, 15 }, RElbow = { 55, 0, 0 }, RWrist = { 0, 0, 0 },
	LShoulder = { 30, 60, 102 }, LElbow = { 0, 0, 0 },
	Grip = { 7, 14, -16 },
}
S.holds.greatsword = { -- two-handed high guard: big blade raised up and forward, both hands on the long grip
	Waist = { 0, -10, 0 }, Neck = { 0, 6, 0 },
	RShoulder = { 35, 0, -10 }, RElbow = { 80, 0, 0 }, RWrist = { 0, 0, 0 },
	LShoulder = { 78, -30, 76 }, LElbow = { 0, 0, 0 },
	Grip = { -45, 28, -29 },
}
S.holds.spear = { -- two-handed low thrust guard, shaft across the body pointing forward
	Waist = { 0, 30, 0 }, Neck = { 0, -22, 0 },
	RShoulder = { 25, 0, 10 }, RElbow = { 70, 0, 0 }, RWrist = { 0, 0, 0 },
	LShoulder = { 40, 35, 74 }, LElbow = { 0, 0, 0 },
	Grip = { -72, 28, 164 },
}
S.holds.glaive = { -- like the spear but the head raised
	Waist = { 0, 30, 0 }, Neck = { 0, -22, 0 },
	RShoulder = { 25, 0, 10 }, RElbow = { 70, 0, 0 }, RWrist = { 0, 0, 0 },
	LShoulder = { 134, -30, 74 }, LElbow = { 0, 0, 0 },
	Grip = { -56, 20, 156 },
}
S.holds.twinblade = { -- staff held level across the front with both hands, a blade out each side
	RShoulder = { 35, 0, 5 }, RElbow = { 60, 0, 0 }, RWrist = { 0, 0, 0 },
	LShoulder = { 134, -55, 112 }, LElbow = { 62, 0, 0 },
	Grip = { -94, -46, 173 },
}
S.holds.rapier = { -- one-handed en garde: side-on, point at the opponent, off hand raised behind
	Waist = { 0, -30, 0 }, Neck = { 0, 25, 0 },
	RShoulder = { 75, 0, 5 }, RElbow = { 25, 0, 0 }, RWrist = { 0, 0, 0 },
	LShoulder = { 30, 0, -75 }, LElbow = { 90, 0, 0 },
	Grip = { -56, 64, 139 },
}
S.holdAdd = { Waist = true, Neck = true }
S.designHold = S.designHold or {}
S.designHold['Kitsune Ninetails'] = 'katana'
-- Celestial Orrery: low guard, point aimed forward and down, fist right on the grip (solved in game for
-- the handle motor, which hangs off the UpperTorso: the Grip value carries a position as well)
S.holds.orrery = {
	Waist = { 0, -15, 0 }, Neck = { 0, 10, 0 },
	RShoulder = { 26, -73, -41 }, RElbow = { -10, 0, 0 }, RWrist = { -43, -13, 4 },
	LShoulder = { 30, 0, -75 }, LElbow = { 90, 0, 0 },
	Grip = { -125.3, -10.8, -121, 0.138, -1.677, -2.166 },
}
-- the fist sits 0.5 up the grip and the blade tips 32.5 degrees down inside it (see S.gripHand above)
local function gripInHand(tilt, fistY)
	return CFrame.new(0, -0.135, 0) * CFrame.Angles(math.rad(-tilt), 0, 0)
		* CFrame.fromMatrix(Vector3.zero, Vector3.yAxis, -Vector3.zAxis, -Vector3.xAxis) * CFrame.new(0, -fistY, 0)
end
S.gripInHand = gripInHand
S.gripHand = S.gripHand or {}
S.gripHand[S.holds.orrery] = gripInHand(32.47, 0.5)
S.designHold['Celestial Orrery'] = 'orrery'
-- Celestial Orrery (classic): sword in the right hand, point about 10 degrees below level, angled across the
-- body, left hand laid palm-down on the blade just above the guard (both arms solved in game)
S.holds.orreryClassic = {
	Waist = { -15, -41.5, 0 }, Neck = { 8, 30, 0 },
	RShoulder = { 13, 78, 40.3 }, RElbow = { 95.8, 0, 0 }, RWrist = { -60, -2.7, 3.3 },
	LShoulder = { -44.2, -57.5, -119.8 }, LElbow = { 0.5, 0, 0 }, LWrist = { 0, 16.8, -21.2 },
	Grip = { 0, 0, 0 },
}
S.holdAdd.Waist = true
S.gripHand[S.holds.orreryClassic] = gripInHand(40, 0.5)
S.designHold['Celestial Orrery (classic)'] = 'orreryClassic'
local JNAME = { Root = 'Root', Waist = 'Waist', Neck = 'Neck', RightShoulder = 'RShoulder', RightElbow = 'RElbow', RightWrist = 'RWrist',
	LeftShoulder = 'LShoulder', LeftElbow = 'LElbow', LeftWrist = 'LWrist', RightHip = 'RHip', LeftHip = 'LHip', Handle = 'Grip' }
local function currentHold()
	if S.holdOff then return nil end
	local d = G.MeshForgeDesign or ''
	local MF = G.MeshForge
	if d == '' and not S.forceHold then return nil end
	local typ = MF and MF.weaponType and MF.weaponType(d)
	local k = S.forceHold or S.designHold[d] or typ
	local h = k and S.holds[k]
	if h then for name in pairs(h) do if not JOINTS[name] then return nil end end end -- never let a bad key break the loop
	return h
end
local holdW = 0

local function baseOf(j)
	local st = state[j]
	local b = j.Transform
	if st and st.last and b == st.last then b = st.base or CFrame.identity end
	return b
end
local function write(j, base, cf)
	local st = state[j] or {}
	st.base = base; st.last = cf
	j.Transform = cf
	state[j] = st
end
if G.MFSwingConn then G.MFSwingConn:Disconnect() end
-- puts every joint this file touched back to the game's own pose (used when MeshForge is unloaded)
function S.resetJoints()
	for j, st in pairs(state) do
		if j.Parent and j.Transform == st.last then j.Transform = st.base or CFrame.identity end
		state[j] = nil
	end
end
local lastStep = os.clock()
-- the pose a joint settles into when no swing is playing: the hold stance (weighted), else the game's pose
-- S.gripHand[hold] = where the weapon's Handle sits in the RIGHT HAND's space. The game hangs the handle
-- motor off the UpperTorso out of combat and off the hand (RightGrip) in combat, so a fixed Transform only
-- fits one of them; this works out the Transform from whatever the motor is attached to right now.
S.gripHand = S.gripHand or {}
local function gripFromHand(j, gh)
	local p0 = j.Part0
	local hand = lp.Character and lp.Character:FindFirstChild('RightHand')
	if not (p0 and hand) then return nil end
	local rel = (p0 == hand) and CFrame.identity or p0.CFrame:ToObjectSpace(hand.CFrame)
	return j.C0:Inverse() * rel * gh * j.C1
end
local function restOf(j, base, hold, w)
	local name = JNAME[j.Name]
	local v = hold and name and hold[name]
	if not v or w <= 0 then return base end
	local gh = name == 'Grip' and S.gripHand[hold]
	local cf = (gh and gripFromHand(j, gh)) or (S.holdAdd[name] and (base * toCF(v)) or toCF(v))
	return w >= 1 and cf or base:Lerp(cf, w)
end
G.MFSwingConn = RunService.Stepped:Connect(function()
	local now = os.clock()
	local dt = now - lastStep; lastStep = now
	local cur, rec = S.current, S.recover
	local ch = lp.Character
	local root = ch and ch:FindFirstChild('HumanoidRootPart')
	local hum = ch and ch:FindFirstChildOfClass('Humanoid')
	local hold = currentHold()
	-- the game's own attack animations (Action priority and up) get the whole body: the stance steps aside
	-- quickly while they play and eases back in afterwards, so their swings are never cut in half
	local attacking = false
	local an = hum and hum:FindFirstChildOfClass('Animator')
	if hold and an and not cur then
		for _, tr in ipairs(an:GetPlayingAnimationTracks()) do
			local p = tr.Priority
			local id = tr.Animation and tr.Animation.AnimationId
			local isSwing = id and S.gameSwingIds and S.gameSwingIds[id]
			if tr.WeightCurrent > 0.05 and (isSwing or (p ~= Enum.AnimationPriority.Core and p.Value >= Enum.AnimationPriority.Action.Value)) then
				attacking = true; break
			end
		end
	end
	if attacking then S.lastGameAttack = now end
	local suppress = S.lastGameAttack and (now - S.lastGameAttack < 0.12)
	local target = (hold and not suppress) and 1 or 0
	holdW = holdW + (target - holdW) * (1 - math.exp(-dt * (target < holdW and 22 or 7)))
	S.holdW = holdW
	if hold and holdW < 0.995 and not cur and not rec then holdW = math.max(holdW, 0) end
	if not cur and not rec then
		if hold or holdW > 0.01 then
			local h = hold or S.lastHold
			S.lastHold = h
			local done = {}
			for name in pairs(h or {}) do
				local j = joint(name)
				if j then write(j, baseOf(j), restOf(j, baseOf(j), h, holdW)); done[j] = true end
			end
			for j, st in pairs(state) do
				if not done[j] then
					if j.Parent and j.Transform == st.last then j.Transform = st.base end
					state[j] = nil
				end
			end
			return
		end
		for j, st in pairs(state) do
			if j.Parent and j.Transform == st.last then j.Transform = st.base end
			state[j] = nil
		end
		return
	end
	if cur then
		local t = (now - cur.t0) * (cur.rate or 1)
		if t >= cur.sw.len then
			-- finish: hold the last pose, then blend out (handled below, same frame, so no one-frame pop)
			local pose = {}
			for j, st in pairs(state) do pose[j] = st.last end
			-- stance joints the swing left alone also ease back in (instead of snapping when the swing ends)
			for name in pairs(hold or {}) do local j = joint(name); if j and not pose[j] then pose[j] = j.Transform end end
			rec = { pose = pose, start = now }
			S.recover = rec; S.current = nil; cur = nil
			if trail then trail.Enabled = false end
		else
			local moving = hum and hum.MoveDirection.Magnitude > 0.1
			local w = smooth((now - cur.t0) / BLEND_IN)
			local written = {}
			for name in pairs(JOINTS) do
				local j = joint(name)
				local apply = j and (cur.sw.used[name] or (cur.replace and cur.base and cur.base[name]))
				if apply and cur.replace and moving and (name == 'RHip' or name == 'LHip') and not cur.sw.used[name] then apply = false end
				if apply then
					local base = baseOf(j)
					local v = sample(cur.sw, t, name)
					if cur.base and cur.base[name] and not cur.sw.used[name] then v = cur.base[name] end
					local off = toCF(v)
					local target = cur.replace and off or (base * off)
					-- designs held by the hand (S.gripHand) stay locked in the fist while the arms swing
					local gh = name == 'Grip' and hold and not (S.gripIdleOnly and S.gripIdleOnly[hold]) and S.gripHand[hold]
					if gh then target = gripFromHand(j, gh) or target end
					local from = cur.from[j]
					if w < 1 then target = (from or base):Lerp(target, w) end
					write(j, base, target)
					written[j] = true
				end
			end
			-- joints the previous swing drove but this one does not: fade them back to the game pose
			for j, from in pairs(cur.from) do
				if not written[j] and j.Parent then
					local base = baseOf(j)
					if w < 1 then write(j, base, from:Lerp(base, w)) else write(j, base, base) end
				end
			end
			if root then
				for i, ev in ipairs(cur.sw.events or {}) do
					if not cur.fired[i] and t >= ev.t then
						cur.fired[i] = true
						pcall(EVENTS[ev.fn], root)
					end
				end
			end
			return
		end
	end
	if rec then
		local e = now - rec.start
		local w = (e <= HOLD) and 0 or smooth((e - HOLD) / BLEND_OUT)
		for j, pose in pairs(rec.pose) do
			if j.Parent then
				local base = baseOf(j)
				local rest = restOf(j, base, hold, holdW)
				write(j, base, w <= 0 and pose or pose:Lerp(rest, w))
			end
		end
		if w >= 1 then S.recover = nil end
	end
end)

-- ---------- auto mode: chain swings while you are fighting ----------
local prof = RS:FindFirstChild('Profiles') and RS.Profiles:FindFirstChild(lp.Name)
local lastKills, lastKillAt = -1, 0
function S.auto(on, opts)
	opts = opts or {}
	S.autoOn = on
	S.always = opts.always
	if not on then return end
	if S.autoThread then return end
	S.autoThread = task.spawn(function()
		local i = 0
		while S.autoOn do
			local k = prof and ((tonumber(prof:GetAttribute('Seasonal_MobKills')) or 0) + (tonumber(prof:GetAttribute('Seasonal_BossKills')) or 0)) or 0
			if k ~= lastKills then lastKills = k; lastKillAt = os.clock() end
			local fighting = S.always or (os.clock() - lastKillAt < 8)
			if fighting and not S.current then
				i = i % #S.order + 1
				S.play(S.order[i])
				task.wait(S.swings[S.order[i]].len / (S.speed or 1) + (opts.gap or 0.35))
			else
				task.wait(0.2)
			end
		end
		S.autoThread = nil
	end)
end

return S
