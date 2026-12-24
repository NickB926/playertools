-- MeshForge M1 Chronos: a moveset of its own for Clockwork Regalia (picked automatically by both
-- 'By weapon' options while that design is equipped, or by hand as 'Chronos'). Built on the greatsword guard.
--   1 Second Hand   the blade ticks across in three hard snaps, like a second hand
--   2 Rewind        a cut, then time runs backwards: you snap back to the wind-up and cut again, harder
--   3 Twelve O'Clock  the blade rises to twelve, a clock face winds up behind it, then it drops at midnight
--   4 Time Stop     a thrust freezes the world for a moment, then three quick cuts land at once
-- Loaded after MeshForge_M1_Grounded.lua by MeshForge_Load.lua; safe to reload.
local G = getgenv()
local S = G.MFSwing
assert(S and S.m1Sets and S.holds, 'load MeshForge_M1.lua first')
local RunService = game:GetService('RunService')
local TweenService = game:GetService('TweenService')
local Lighting = game:GetService('Lighting')
local W = S.swings
local EV = S.events or {}
local rad = math.rad
local function C(r, g, b) return Color3.fromRGB(r, g, b) end
local GOLD, PALE, CYAN = C(255, 205, 110), C(255, 240, 200), C(80, 230, 255)

-- ---------- keyframe helper: every key starts from the guard and lists only what changes ----------
local function E(x) return { x, 0, 0 } end
local function typed(hold, len, keys, events)
	local used = {}
	for _, k in ipairs(keys) do for jn in pairs(k) do if jn ~= 't' then used[jn] = true end end end
	local out = {}
	for _, k in ipairs(keys) do
		local J = {}
		for jn, v in pairs(hold) do J[jn] = table.clone(v) end
		if used.Root then J.Root = { 0, 0, 0, 0, 0, 0 } end
		if used.RHip then J.RHip = J.RHip or { 0, 0, 0 } end
		if used.LHip then J.LHip = J.LHip or { 0, 0, 0 } end
		for jn, v in pairs(k) do if jn ~= 't' then J[jn] = v end end
		out[#out + 1] = { t = k.t, J = J }
	end
	return { len = len, keys = out, events = events }
end

-- ---------- clock effects ----------
local function fxFolder() return workspace.CurrentCamera:FindFirstChild('MFSwingFX') or workspace.CurrentCamera end
local function neon(size, color, tr)
	local p = Instance.new('Part')
	p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.CastShadow = false
	p.Material = Enum.Material.Neon; p.Color = color; p.Size = size; p.Transparency = tr or 0
	return p
end
local function sparks(pos, color, n)
	local p = neon(Vector3.new(0.2, 0.2, 0.2), color, 1); p.CFrame = CFrame.new(pos); p.Parent = fxFolder()
	local e = Instance.new('ParticleEmitter')
	e.Texture = 'rbxasset://textures/particles/sparkles_main.dds'
	e.Color = ColorSequence.new(PALE, color); e.LightEmission = 0.6; e.LightInfluence = 0
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.22), NumberSequenceKeypoint.new(1, 0) })
	e.Speed = NumberRange.new(5, 11); e.Lifetime = NumberRange.new(0.25, 0.5); e.Drag = 5
	e.SpreadAngle = Vector2.new(180, 180); e.Rate = 0; e.Parent = p
	e:Emit(n or 18)
	game:GetService('Debris'):AddItem(p, 1)
end

-- a glowing clock face in front of you: 12 hour marks, an hour and a minute hand.
-- spin(f) gives the minute hand's angle (radians, clockwise from twelve) at life fraction f.
local function clockface(root, opts)
	opts = opts or {}
	local look = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z).Unit
	local centre = root.Position + look * (opts.ahead or 3) + Vector3.new(0, opts.up or 1.6, 0)
	local base = CFrame.lookAt(centre, centre + look)
	local R = opts.radius or 2.6
	local col = opts.color or GOLD
	local parts = {}
	local disc = neon(Vector3.new(0.05, R * 2, R * 2), col, 0.82); disc.Shape = Enum.PartType.Cylinder
	disc.CFrame = base * CFrame.Angles(0, rad(90), 0)
	parts[#parts + 1] = { p = disc, tr = 0.82 }
	for k = 0, 11 do
		local big = (k % 3 == 0)
		local m = neon(Vector3.new(big and 0.14 or 0.08, big and 0.5 or 0.3, 0.06), PALE, 0.1)
		m.CFrame = base * CFrame.Angles(0, 0, -k * rad(30)) * CFrame.new(0, R * 0.84, 0)
		parts[#parts + 1] = { p = m, tr = 0.1 }
	end
	local minute = neon(Vector3.new(0.09, R * 0.82, 0.06), col, 0.05)
	local hour = neon(Vector3.new(0.13, R * 0.52, 0.07), col, 0.05)
	local hub = neon(Vector3.new(0.3, 0.3, 0.3), CYAN, 0); hub.Shape = Enum.PartType.Ball; hub.CFrame = base
	parts[#parts + 1] = { p = minute, tr = 0.05 }; parts[#parts + 1] = { p = hour, tr = 0.05 }; parts[#parts + 1] = { p = hub, tr = 0 }
	for _, e in ipairs(parts) do e.p.Parent = fxFolder() end
	local light = Instance.new('PointLight'); light.Color = col; light.Range = 14; light.Brightness = 1.5; light.Parent = hub
	local dur = opts.dur or 0.8
	local spin = opts.spin or function(f) return f * math.pi * 2 end
	task.spawn(function()
		local t0 = os.clock()
		while true do
			local f = (os.clock() - t0) / dur
			if f >= 1 then break end
			local a = spin(f)
			minute.CFrame = base * CFrame.Angles(0, 0, -a) * CFrame.new(0, R * 0.41, -0.03)
			hour.CFrame = base * CFrame.Angles(0, 0, -a / 12 - (opts.hourAt or 0)) * CFrame.new(0, R * 0.26, -0.04)
			-- pop in fast, hang, fade out over the last third
			local vis = math.min(1, f / 0.12) * math.min(1, (1 - f) / 0.35)
			local grow = 0.7 + 0.3 * math.min(1, f / 0.15)
			for _, e in ipairs(parts) do e.p.Transparency = 1 - (1 - e.tr) * vis end
			disc.Size = Vector3.new(0.05, R * 2 * grow, R * 2 * grow)
			RunService.Heartbeat:Wait()
		end
		for _, e in ipairs(parts) do e.p:Destroy() end
	end)
end

EV.tick = function(root)
	local look = root.CFrame.LookVector
	sparks(root.Position + look * 3 + Vector3.new(0, 1.1, 0), GOLD, 16)
end
EV.clockface = function(root)
	-- the hands wind round and stop dead on twelve
	clockface(root, { ahead = 1.2, up = 3.4, radius = 2.4, dur = 1.0, spin = function(f) local k = math.min(1, f / 0.55) return (1 - (1 - k) ^ 3) * math.pi * 4 end })
end
EV.midnight = function(root)
	if EV.shock then pcall(EV.shock, root) end
	sparks(root.Position + root.CFrame.LookVector * 3, PALE, 40)
end
EV.rewind = function(root)
	if EV.ghost then pcall(EV.ghost, root) end
	-- a cyan face whose hands spin backwards
	clockface(root, { ahead = 2.4, up = 1.5, radius = 1.9, dur = 0.55, color = CYAN, spin = function(f) return -f * math.pi * 6 end })
end
EV.timestop = function(root)
	-- the world drains of colour for a moment, a still clock face hangs in the air, then it all starts again
	local cc = Lighting:FindFirstChild('MFTimeStop') or Instance.new('ColorCorrectionEffect')
	cc.Name = 'MFTimeStop'; cc.Saturation = -0.85; cc.Contrast = 0.12; cc.TintColor = C(225, 235, 255); cc.Parent = Lighting
	clockface(root, { ahead = 3.6, up = 1.5, radius = 2.2, dur = 0.75, color = PALE, spin = function() return rad(30) end })
	task.delay(0.36, function()
		TweenService:Create(cc, TweenInfo.new(0.3, Enum.EasingStyle.Quad), { Saturation = 0, Contrast = 0, TintColor = C(255, 255, 255) }):Play()
		task.delay(0.35, function() if cc.Parent and cc.Saturation > -0.01 then cc:Destroy() end end)
	end)
end
EV.release = function(root)
	if EV.slash then pcall(EV.slash, root) end
	sparks(root.Position + root.CFrame.LookVector * 3 + Vector3.new(0, 1, 0), CYAN, 30)
end

-- ---------- the moves (greatsword guard) ----------
local GS = S.holds.greatsword
W['CH1 Second Hand'] = typed(GS, 0.95, {
	{ t = 0.00 },
	{ t = 0.16, Root = { 0, 30, 0, 0, -0.15, -0.3 }, Waist = { 0, 46, 0 }, RShoulder = { 88, 0, 42 }, RElbow = E(28), LShoulder = { 96, -10, 90 } },
	-- tick
	{ t = 0.22, Root = { 0, 12, 0, 0, -0.2, -0.5 }, Waist = { 0, 18, 0 }, RShoulder = { 90, 0, 18 }, RElbow = E(14), LShoulder = { 92, -18, 78 }, RHip = { 16, 0, 0 }, LHip = { -8, 0, 0 } },
	{ t = 0.36, Root = { 0, 11, 0, 0, -0.21, -0.5 }, Waist = { 0, 16, 0 }, RShoulder = { 90, 0, 16 }, RElbow = E(15), LShoulder = { 92, -18, 77 }, RHip = { 16, 0, 0 }, LHip = { -8, 0, 0 } },
	-- tock
	{ t = 0.42, Root = { 0, -8, 0, 0, -0.22, -0.6 }, Waist = { 0, -12, 0 }, RShoulder = { 90, 0, -6 }, RElbow = E(12), LShoulder = { 88, -28, 64 }, RHip = { 22, 0, 0 }, LHip = { -12, 0, 0 } },
	{ t = 0.56, Root = { 0, -9, 0, 0, -0.23, -0.6 }, Waist = { 0, -14, 0 }, RShoulder = { 90, 0, -8 }, RElbow = E(13), LShoulder = { 88, -28, 63 }, RHip = { 22, 0, 0 }, LHip = { -12, 0, 0 } },
	-- tick
	{ t = 0.62, Root = { 0, -26, 0, 0, -0.26, -0.75 }, Waist = { -4, -40, 0 }, RShoulder = { 88, 0, -30 }, RElbow = E(8), LShoulder = { 82, -40, 50 }, RHip = { 30, 0, 0 }, LHip = { -18, 0, 0 } },
	{ t = 0.95, Root = { 0, -22, 0, 0, -0.22, -0.7 }, Waist = { -2, -34, 0 }, RShoulder = { 80, 0, -24 }, RElbow = E(20), LShoulder = { 78, -40, 56 }, RHip = { 24, 0, 0 }, LHip = { -14, 0, 0 } },
}, { { t = 0.22, fn = 'tick' }, { t = 0.42, fn = 'tick' }, { t = 0.62, fn = 'tick' }, { t = 0.62, fn = 'slash' } })

local WIND = { Root = { 0, 14, 0, 0, 0, -0.3 }, Waist = { 6, 20, 0 }, RShoulder = { 158, 0, 20 }, RElbow = E(40), LShoulder = { 165, -30, 70 }, RHip = { 14, 0, 0 }, LHip = { -6, 0, 0 } }
local function k(t, J) local o = { t = t } for n, v in pairs(J) do o[n] = v end return o end
W['CH2 Rewind'] = typed(GS, 1.08, {
	{ t = 0.00, Root = { 0, -22, 0, 0, -0.22, -0.7 }, Waist = { -2, -34, 0 } },
	k(0.18, WIND),
	{ t = 0.30, Root = { 0, -14, 0, 0, -0.35, -0.9 }, Waist = { -20, -24, 0 }, RShoulder = { 50, 0, -30 }, RElbow = E(8), LShoulder = { 60, -34, 64 }, RHip = { 40, 0, 0 }, LHip = { -24, 0, 0 } },
	{ t = 0.40, Root = { 0, -14, 0, 0, -0.36, -0.9 }, Waist = { -21, -25, 0 }, RShoulder = { 48, 0, -30 }, RElbow = E(10), LShoulder = { 58, -34, 65 }, RHip = { 40, 0, 0 }, LHip = { -24, 0, 0 } },
	-- time runs backwards: straight back up the same path to the wind-up
	k(0.54, WIND),
	k(0.62, WIND),
	{ t = 0.76, Root = { 0, -16, 0, 0, -0.42, -1.2 }, Waist = { -26, -28, 0 }, RShoulder = { 44, 0, -32 }, RElbow = E(4), LShoulder = { 54, -34, 66 }, RHip = { 50, 0, 0 }, LHip = { -30, 0, 0 } },
	{ t = 1.08, Root = { 0, -14, 0, 0, -0.36, -1.1 }, Waist = { -20, -24, 0 }, RShoulder = { 44, 0, -28 }, RElbow = E(18), LShoulder = { 54, -34, 68 }, RHip = { 42, 0, 0 }, LHip = { -26, 0, 0 } },
}, { { t = 0.28, fn = 'slash' }, { t = 0.42, fn = 'rewind' }, { t = 0.74, fn = 'slash' } })

W["CH3 Twelve O'Clock"] = typed(GS, 1.22, {
	{ t = 0.00, Root = { 0, -14, 0, 0, -0.36, -1.0 } },
	{ t = 0.30, Root = { 0, 0, 0, 0, 0.05, -0.2 }, Waist = { -8, 0, 0 }, Neck = { -10, 0, 0 }, RShoulder = { 172, 0, 0 }, RElbow = E(10), LShoulder = { 172, -30, 50 } },
	{ t = 0.64, Root = { 0, 0, 0, 0, 0.07, -0.2 }, Waist = { -10, 0, 0 }, Neck = { -12, 0, 0 }, RShoulder = { 175, 0, 0 }, RElbow = E(8), LShoulder = { 175, -30, 48 } },
	-- midnight
	{ t = 0.76, Root = { 0, 0, 0, 0, -0.5, -1.0 }, Waist = { -30, 0, 0 }, Neck = { -6, 0, 0 }, RShoulder = { 38, 0, -6 }, RElbow = E(4), LShoulder = { 48, -30, 72 }, RHip = { 55, 0, 0 }, LHip = { -32, 0, 0 } },
	{ t = 1.22, Root = { 0, 0, 0, 0, -0.42, -0.9 }, Waist = { -24, 0, 0 }, RShoulder = { 40, 0, -6 }, RElbow = E(18), LShoulder = { 50, -30, 74 }, RHip = { 46, 0, 0 }, LHip = { -26, 0, 0 } },
}, { { t = 0.28, fn = 'clockface' }, { t = 0.76, fn = 'midnight' } })

W['CH4 Time Stop'] = typed(GS, 1.32, {
	{ t = 0.00, Root = { 0, 0, 0, 0, -0.42, -0.9 } },
	{ t = 0.16, Root = { 0, 20, 0, 0, -0.2, 0.2 }, Waist = { 6, 34, 0 }, RShoulder = { 40, 0, 10 }, RElbow = E(100), LShoulder = { 60, -30, 80 } },
	{ t = 0.28, Root = { 0, -6, 0, 0, -0.4, -1.6 }, Waist = { -10, 8, 0 }, RShoulder = { 88, 0, -4 }, RElbow = E(4), LShoulder = { 90, -30, 60 }, RHip = { 55, 0, 0 }, LHip = { -34, 0, 0 } },
	-- frozen in time
	{ t = 0.62, Root = { 0, -6, 0, 0, -0.4, -1.6 }, Waist = { -10, 8, 0 }, RShoulder = { 88, 0, -4 }, RElbow = E(4), LShoulder = { 90, -30, 60 }, RHip = { 55, 0, 0 }, LHip = { -34, 0, 0 } },
	-- and three cuts land at once
	{ t = 0.70, Root = { 0, 10, 0, 0, -0.2, -1.3 }, Waist = { -4, 20, 0 }, RShoulder = { 150, 0, 10 }, RElbow = E(8), LShoulder = { 155, -30, 66 }, RHip = { 40, 0, 0 }, LHip = { -24, 0, 0 } },
	{ t = 0.80, Root = { 0, -10, 0, 0, -0.45, -1.5 }, Waist = { -24, -12, 0 }, RShoulder = { 45, 0, -20 }, RElbow = E(4), LShoulder = { 55, -30, 70 }, RHip = { 52, 0, 0 }, LHip = { -32, 0, 0 } },
	{ t = 0.90, Root = { 0, -26, 0, 0, -0.35, -1.4 }, Waist = { -6, -40, 0 }, RShoulder = { 88, 0, -30 }, RElbow = E(6), LShoulder = { 82, -40, 50 }, RHip = { 44, 0, 0 }, LHip = { -26, 0, 0 } },
	{ t = 1.32, Root = { 0, -22, 0, 0, -0.3, -1.3 }, Waist = { -4, -34, 0 }, RShoulder = { 80, 0, -24 }, RElbow = E(20), LShoulder = { 78, -40, 56 }, RHip = { 36, 0, 0 }, LHip = { -20, 0, 0 } },
}, { { t = 0.28, fn = 'thrust' }, { t = 0.28, fn = 'timestop' }, { t = 0.70, fn = 'tick' }, { t = 0.80, fn = 'tick' }, { t = 0.90, fn = 'release' } })

-- ---------- register ----------
S.m1Sets['Chronos'] = { 'CH1 Second Hand', 'CH2 Rewind', "CH3 Twelve O'Clock", 'CH4 Time Stop' }
S.m1Bases = S.m1Bases or {}
S.m1Bases['Chronos'] = GS
-- designs with a moveset of their own: both 'By weapon' options use it while that design is equipped
S.m1ByDesign = S.m1ByDesign or {}
S.m1ByDesign['Clockwork Regalia'] = 'Chronos'
local inner = (S.m1Resolve == S._m1ResolveDesign and S._m1ResolveDesignInner) or S.m1Resolve
S._m1ResolveDesignInner = inner
function S._m1ResolveDesign(name)
	name = name or S.m1Set
	if name == 'By weapon' or name == 'By weapon (grounded)' then
		local own = G.MeshForgeDesign and S.m1ByDesign[G.MeshForgeDesign]
		if own and S.m1Sets[own] then return own, S.m1Sets[own], S.m1Bases[own] end
	end
	return inner(name)
end
S.m1Resolve = S._m1ResolveDesign
if not table.find(S.m1Order, 'Chronos') then S.m1Order[#S.m1Order + 1] = 'Chronos' end
print('[MeshForge] Chronos moveset ready (Clockwork Regalia)')
