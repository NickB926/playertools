-- MeteorAim: Meteor Shot auto-aim for SB2 (all accounts that load PlayerTools).
-- The game fires Meteor Shot along your character's facing (HumanoidRootPart LookVector), and
-- the meteors land on that fixed point ~2s later, so anything not dead ahead is missed.
-- This replaces the game's own "Meteor Shot" skill handler so every cast (your key press,
-- the boss combo, auto skill) is aimed at the best target instead:
--   bosses first, then the nearest live mob, within MAX_RANGE studs.
-- No target in range = the game's normal behaviour.
-- getgenv().SB2MeteorAimOff() restores the original handler.
-- getgenv().SB2MeteorAimLog = true writes each cast to PlayerTools/_meteor_log.txt.
local MODULE = 'meteor-aim-v18d-lowlift'
local g = getgenv()
if type(g.SB2MeteorAimOff) == 'function' then
	pcall(g.SB2MeteorAimOff)
end

local Players = game:GetService('Players')
local ReplicatedStorage = game:GetService('ReplicatedStorage')
local LocalPlayer = Players.LocalPlayer
-- Measured: the server honours Direction exactly and its LENGTH sets the distance —
-- length 1 = 80 studs out, 0.45 = 36 studs. Blast radius 30, so targets out to ~110 can be hit.
local METEOR_RANGE = 80
local MAX_RANGE = 110

local function logLine(s)
	if g.SB2MeteorAimLog ~= true then
		return
	end
	local line = os.date('%H:%M:%S') .. ' ' .. s .. '\n'
	pcall(function()
		if isfile('PlayerTools/_meteor_log.txt') then
			appendfile('PlayerTools/_meteor_log.txt', line)
		else
			writefile('PlayerTools/_meteor_log.txt', line)
		end
	end)
end

local function mobAlive(mob)
	if not mob or not mob.Parent or mob:GetAttribute('Died') == true then
		return false
	end
	local e = mob:FindFirstChild('Entity')
	local h = e and e:FindFirstChild('Health')
	return h ~= nil and type(h.Value) == 'number' and h.Value > 0
end

local function mobRoot(mob)
	return mob:FindFirstChild('HumanoidRootPart') or mob.PrimaryPart or mob:FindFirstChildWhichIsA('BasePart')
end

local function isBossMob(mob)
	local fn = g.SB2IsBossMob
	if type(fn) == 'function' then
		local ok, r = pcall(fn, mob)
		if ok then
			return r == true
		end
	end
	-- Fallback: bosses carry far more health than trash mobs.
	local e = mob:FindFirstChild('Entity')
	local h = e and e:FindFirstChild('Health')
	local mx = e and e:FindFirstChild('MaxHealth')
	local v = (mx and mx.Value) or (h and h.Value) or 0
	return type(v) == 'number' and v >= 20000000
end

-- Same skip rules as the kill aura (TerrorRules: masks first, no Terror while marked).
local function skipByHook(mob)
	if g.SB2SkipRifts == true and mob.Name == 'Rift' then -- Farm > Wave Defense > Leave rifts alone
		return true
	end
	local hook = g.SB2MobSkipHook
	if type(hook) ~= 'function' then
		return false
	end
	local ok, skip = pcall(hook, mob)
	return ok and skip == true
end
local VERTICAL_REACH = 400 -- v5: mobs far below/above still count (floating over them)

local function pickTarget(fromPos)
	local mobs = workspace:FindFirstChild('Mobs')
	if not mobs then
		return nil
	end
	local best, bestScore = nil, math.huge
	for _, mob in ipairs(mobs:GetChildren()) do
		if mobAlive(mob) then
			local r = mobRoot(mob)
			if r then
				local off = r.Position - fromPos
				local d = Vector3.new(off.X, 0, off.Z).Magnitude -- sideways range only
				if d <= MAX_RANGE and math.abs(off.Y) <= VERTICAL_REACH and not skipByHook(mob) then
					-- Masks, then bosses, win over any trash mob in range.
					local mask = string.find(mob.Name, 'Visage', 1, true) ~= nil
					local score = d + ((mask or isBossMob(mob)) and 0 or 100000)
					if score < bestScore then
						best, bestScore = mob, score
					end
				end
			end
		end
	end
	return best
end

local skillsModule = ReplicatedStorage:FindFirstChild('CardinalClient')
skillsModule = skillsModule and skillsModule:FindFirstChild('MainModule')
skillsModule = skillsModule and skillsModule:FindFirstChild('Services')
skillsModule = skillsModule and skillsModule:FindFirstChild('Skills')
if not skillsModule then
	warn('[MeteorAim] Skills module not found')
	return
end
local okReq, Skills = pcall(require, skillsModule)
if not okReq or type(Skills) ~= 'table' or type(Skills.skillHandlers) ~= 'table' then
	warn('[MeteorAim] Skills.skillHandlers not found')
	return
end
local original = Skills.skillHandlers['Meteor Shot']
if type(original) ~= 'function' then
	warn('[MeteorAim] no Meteor Shot handler')
	return
end
-- Keep the true original across reloads.
if type(g.SB2MeteorAimOriginal) ~= 'function' then
	g.SB2MeteorAimOriginal = original
end
original = g.SB2MeteorAimOriginal

local function aimedDirection()
	local char = LocalPlayer.Character
	local hrp = char and char:FindFirstChild('HumanoidRootPart')
	if not hrp then
		return nil
	end
	local target = pickTarget(hrp.Position)
	if not target then
		return nil, nil, hrp
	end
	local r = mobRoot(target)
	-- v5: full 3D vector, so it aims DOWN at mobs below you. Length = distance / 80.
	local off = r.Position - hrp.Position
	local dist = off.Magnitude
	if dist < 0.5 then
		return nil, target, hrp
	end
	return off.Unit * math.clamp(dist / METEOR_RANGE, 0.05, g.SB2MeteorMaxLen or 6), target, hrp
end

local function aimedHandler(...)
	local dir, target, hrp = aimedDirection()
	if not dir then
		logLine('no target in range — game default aim')
		return original(...)
	end
	-- Face the target too: the cast animation and anything server-side that reads the
	-- character's facing then agree with the Direction we send.
	pcall(function()
		local f = Vector3.new(dir.X, 0, dir.Z)
		if f.Magnitude > 0.01 then
			hrp.CFrame = CFrame.lookAt(hrp.Position, hrp.Position + f.Unit)
		end
	end)
	local r = mobRoot(target)
	g.SB2MeteorAimLast = { target = target.Name, at = os.clock(), targetPos = r.Position, from = hrp.Position }
	logLine(('aim %s dist=%.0f'):format(target.Name, (r.Position - hrp.Position).Magnitude))
	ReplicatedStorage.Event:FireServer('Skills', {
		'UseSkill',
		'Meteor Shot',
		{ Direction = dir },
	})
end
Skills.skillHandlers['Meteor Shot'] = aimedHandler
g.SB2MeteorAimDirection = aimedDirection -- PlayerTools remote casts use this too

-- Log where the meteors actually land (the effect gets the server's CastedPosition).
local effConn = nil
pcall(function()
	local effMod = skillsModule.Parent:FindFirstChild('SkillEffects')
	effMod = effMod and effMod:FindFirstChild('MeteorShot')
	if not effMod then
		return
	end
	local Eff = require(effMod)
	if type(Eff) ~= 'table' or type(Eff.new) ~= 'function' then
		return
	end
	if type(g.SB2MeteorEffNewOriginal) ~= 'function' then
		g.SB2MeteorEffNewOriginal = Eff.new
	end
	local effOrig = g.SB2MeteorEffNewOriginal
	Eff.new = function(rig, data, ...)
		pcall(function()
			if rig == LocalPlayer.Character and type(data) == 'table' and typeof(data.CastedPosition) == 'Vector3' then
				local last = g.SB2MeteorAimLast
				local hrp = rig:FindFirstChild('HumanoidRootPart')
				local s = ('landing at %.0f studs from you'):format(hrp and (data.CastedPosition - hrp.Position).Magnitude or -1)
				if last and os.clock() - last.at < 3 then
					s = s .. (' | target was %.0f away, miss by %.0f (blast radius 30)'):format(
						(last.targetPos - last.from).Magnitude,
						(Vector3.new(data.CastedPosition.X, 0, data.CastedPosition.Z) - Vector3.new(last.targetPos.X, 0, last.targetPos.Z)).Magnitude
					)
				end
				s = s .. (' travel=%.2f charge=%.2f'):format(tonumber(data.TravelTime) or -1, tonumber(data.ChargeTime) or -1)
				logLine(s)
				g.SB2MeteorLastLanding = s
			end
		end)
		return effOrig(rig, data, ...)
	end
	effConn = function()
		Eff.new = effOrig
	end
end)

-- ---------------------------------------------------------------- Gun skills
-- Summon Pistol sends your facing as Direction once; Summon Rifle / Minigun send nothing and
-- shoot along your facing for a ~3s channel. So: turn to the target before the cast, and for
-- Rifle / Minigun keep turning to it every frame of the channel (AutoRotate off meanwhile so
-- movement doesn't turn you away).
local RunService = game:GetService('RunService')
local GUN_RANGE = 150
local GUN_CHANNEL = { ['Summon Pistol'] = 1.6, ['Summon Rifle'] = 3.2, ['Summon Minigun'] = 3.2 }
g.SB2GunAimOriginals = type(g.SB2GunAimOriginals) == 'table' and g.SB2GunAimOriginals or {}

-- Where my hits land: the game sends a 'Damage Text' graphic at each hit position. Keep the
-- last ~3s of them and match them to a mob by flat distance to its root part.
local recentHits = {}
if g.SB2HitAimConn then
	pcall(function()
		g.SB2HitAimConn:Disconnect()
	end)
end
g.SB2HitAimConn = ReplicatedStorage.Event.OnClientEvent:Connect(function(kind, data)
	if kind == 'Graphics' and type(data) == 'table' and data[1] == 'Damage Text'
		and type(data[2]) == 'table' and typeof(data[2].Position) == 'Vector3' then
		recentHits[#recentHits + 1] = { p = data[2].Position, t = os.clock() }
		if #recentHits > 80 then
			table.remove(recentHits, 1)
		end
	end
end)
-- Only for mobs whose body never loaded on this client (every part invisible, e.g. Aeganatos):
-- normal mobs keep aiming at their root part (damage numbers also pop on you when you get hit).
local invisCache = setmetatable({}, { __mode = 'k' })
local function hasNoVisibleBody(mob)
	local c = invisCache[mob]
	if c and os.clock() - c.at < 2 then
		return c.v
	end
	local v = true
	for _, d in ipairs(mob:GetDescendants()) do
		if d:IsA('BasePart') and d.Transparency < 0.95 then
			v = false
			break
		end
	end
	invisCache[mob] = { v = v, at = os.clock() }
	return v
end
g.SB2HitAimPoint = function(mob, root)
	root = root or mobRoot(mob)
	if not root then
		return nil
	end
	if not hasNoVisibleBody(mob) then
		return root.Position
	end
	local now, sum, n = os.clock(), Vector3.zero, 0
	local rp = root.Position
	for i = #recentHits, 1, -1 do
		local h = recentHits[i]
		if now - h.t > 3 then
			break
		end
		if Vector3.new(h.p.X - rp.X, 0, h.p.Z - rp.Z).Magnitude < 60 and math.abs(h.p.Y - rp.Y) < 120 then
			sum += h.p
			n += 1
		end
	end
	if n >= 2 then
		return sum / n
	end
	return rp
end

-- v16 pitch search (see faceGunTarget). Returns a tilt in degrees, or nil for normal mobs.
g.SB2GunPitchMemo = type(g.SB2GunPitchMemo) == 'table' and g.SB2GunPitchMemo or {}
local SWEEP = { 0, -10, 10, -20, 20, -30, 30, -40 } -- around the start angle
local search = nil
g.SB2GunPitchSearch = function(mob, hrp)
	if g.SB2GunPitchSweep == false or not hasNoVisibleBody(mob) then
		return nil
	end
	local now = os.clock()
	local s = search
	if not s or s.mob ~= mob or now - s.lastCall > 1.5 then
		local start = tonumber(g.SB2GunPitchMemo[mob.Name]) or 45
		s = { mob = mob, start = start, step = 1, stepAt = now, lock = nil, lockHitAt = 0, hist = {}, seen = now }
		search = s
	end
	s.lastCall = now
	-- my hits since last frame (numbers popping on me are damage I took: skip those)
	local root = mobRoot(mob)
	local rp = root and root.Position
	for i = #recentHits, 1, -1 do
		local h = recentHits[i]
		if h.t <= s.seen then
			break
		end
		if (h.p - hrp.Position).Magnitude > 6 and (not rp or Vector3.new(h.p.X - rp.X, 0, h.p.Z - rp.Z).Magnitude < 60) then
			-- the shot left ~0.2s before its number came back: use the tilt from then
			local used
			for j = #s.hist, 1, -1 do
				used = s.hist[j].p
				if s.hist[j].t <= h.t - 0.2 then
					break
				end
			end
			if used then
				if not s.lock then
					s.lock = used
					g.SB2GunPitchMemo[mob.Name] = used
					print(('[MeteorAim] gun angle found for %s: %.0f deg'):format(mob.Name, used))
				end
				s.lockHitAt = now
			end
		end
	end
	s.seen = now
	local p
	if s.lock and now - s.lockHitAt < 1.2 then
		p = s.lock
	else
		if s.lock then
			-- stopped hitting: search again around the last good angle
			s.start, s.lock, s.step, s.stepAt = s.lock, nil, 1, now
		end
		if now - s.stepAt > 0.35 then
			s.step = s.step % #SWEEP + 1
			s.stepAt = now
		end
		p = math.clamp(s.start + SWEEP[s.step], 5, 80)
	end
	s.hist[#s.hist + 1] = { t = now, p = p }
	if #s.hist > 90 then
		table.remove(s.hist, 1)
	end
	return p
end

local function gunTarget(hrp)
	local mobs = workspace:FindFirstChild('Mobs')
	if not mobs or not hrp then
		return nil
	end
	local best, bestScore = nil, math.huge
	for _, mob in ipairs(mobs:GetChildren()) do
		if mobAlive(mob) then
			local r = mobRoot(mob)
			if r then
				local off = r.Position - hrp.Position
				local d = Vector3.new(off.X, 0, off.Z).Magnitude
				if d <= GUN_RANGE and math.abs(off.Y) <= VERTICAL_REACH and not skipByHook(mob) then
					local score = d + (isBossMob(mob) and 0 or 100000)
					if score < bestScore then
						best, bestScore = mob, score
					end
				end
			end
		end
	end
	return best
end

-- Turn to the gun target. Returns the flat unit direction, or nil if nothing is in range.
local function faceGunTarget(target)
	local char = LocalPlayer.Character
	local hrp = char and char:FindFirstChild('HumanoidRootPart')
	if not hrp then
		return nil
	end
	target = (target and mobAlive(target)) and target or gunTarget(hrp)
	local r = target and mobRoot(target)
	if not r then
		return nil
	end
	-- v10: aim where my hits on this mob actually land (some bosses, e.g. Aeganatos, keep their
	-- root part well away from the body), falling back to the root part.
	local off = (g.SB2HitAimPoint and g.SB2HitAimPoint(target, r) or r.Position) - hrp.Position
	local flat = Vector3.new(off.X, 0, off.Z)
	-- v7: guns fire along your full facing, so pitch down/up at the mob (you float over them).
	-- Directly below: keep the current heading and cap the tilt at ~85 deg so lookAt stays valid.
	local lk = hrp.CFrame.LookVector
	local flatU = (flat.Magnitude > 0.5 and flat.Unit)
		or (Vector3.new(lk.X, 0, lk.Z).Magnitude > 0.05 and Vector3.new(lk.X, 0, lk.Z).Unit)
		or Vector3.new(0, 0, -1)
	local dir = flatU
	if g.SB2GunAimPitch ~= false then
		local horiz = math.max(flat.Magnitude, math.abs(off.Y) * 0.09)
		dir = (flatU * horiz + Vector3.new(0, off.Y, 0)).Unit
		-- v14: full pitch everywhere; the ragdoll this caused on the ground is blocked during the
		-- gun burst instead (see startHold / endHold).
		-- v16: a mob with no visible body here (Aeganatos) gives no real aim point: the root part
		-- sits ~35 up, so aiming at it shot over the boss (74 deg, 0 hits). Sweep the tilt and lock
		-- the angle that produces my damage numbers; remember it per mob for the next cast.
		-- v18: Aeganatos' root part IS its hitbox: a 17x77x13 box from the floor up. Shoot at the
		-- point of that box nearest to me (at my height = nearly level). Test-cast the bullet ray
		-- (25 studs from my center); only if it can't reach the box fall back to the sweep.
		local direct = false
		if hasNoVisibleBody(target) and g.SB2GunBoxAim ~= false then
			-- v18b: level shots hit the client box low down but never counted on the server; hits only
			-- counted when the bullet struck it 5-8 studs above me. Aim at the face ~10 up.
			local lp = r.CFrame:PointToObjectSpace(hrp.Position + Vector3.new(0, tonumber(g.SB2GunBoxAimUp) or 10, 0))
			local hs = r.Size / 2
			local inset = 0.8
			local near = r.CFrame:PointToWorldSpace(Vector3.new(
				math.clamp(lp.X, -hs.X + inset, hs.X - inset),
				math.clamp(lp.Y, -hs.Y + inset, hs.Y - inset),
				math.clamp(lp.Z, -hs.Z + inset, hs.Z - inset)))
			local toward = near - hrp.Position
			if toward.Magnitude > 0.5 and toward.Magnitude < 24 then
				local rp = RaycastParams.new()
				rp.FilterType = Enum.RaycastFilterType.Exclude
				rp.FilterDescendantsInstances = { char }
				local hit = workspace:Raycast(hrp.Position, toward.Unit * 25, rp)
				if hit and hit.Instance:IsDescendantOf(target) then
					dir = toward.Unit
					direct = true
				end
			end
		end
		local p = (not direct) and g.SB2GunPitchSearch and g.SB2GunPitchSearch(target, hrp)
		if p then
			local rad = math.rad(p)
			dir = (flatU * math.cos(rad) + Vector3.new(0, math.sin(rad), 0)).Unit
		end
	end
	pcall(function()
		hrp.CFrame = CFrame.lookAt(hrp.Position, hrp.Position + dir)
	end)
	return dir, target
end
-- v8: while a gun hold runs, publish the aim so the hub's upright/float writes keep the pitch
-- (they used to flatten it every frame, so the server saw you flip level <-> tilted).
local hold = nil
-- v9: the Humanoid's own upright balance re-levels you every physics step, and the server
-- gets that post-physics facing. A temporary rigid AlignOrientation holds the pitch through
-- physics for the burst only (removed in endHold). The hub's dive align is paused meanwhile.
local function gunAlign(create)
	local a = g.SB2GunAimAlign
	if a and a.Parent == nil and not create then
		return nil
	end
	if create then
		local hrp = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild('HumanoidRootPart')
		if not hrp then
			return nil
		end
		if not a then
			a = Instance.new('AlignOrientation')
			a.Name = 'SB2GunAimAlign'
			a.Mode = Enum.OrientationAlignmentMode.OneAttachment
			a.RigidityEnabled = true
			g.SB2GunAimAlign = a
		end
		local att = hrp:FindFirstChild('RootAttachment') or hrp:FindFirstChildWhichIsA('Attachment')
		if not att then
			return nil
		end
		a.Attachment0 = att
		a.Parent = hrp
		local dive = g.SB2DiveAlign
		if dive and dive.Parent and dive.Enabled then
			dive.Enabled = false
			g.SB2GunAimPausedDive = dive
		end
	end
	return a
end
local function dropGunAlign()
	local a = g.SB2GunAimAlign
	if a then
		pcall(function()
			a.Parent = nil
			a.Attachment0 = nil
		end)
	end
	local dive = g.SB2GunAimPausedDive
	g.SB2GunAimPausedDive = nil
	if dive then
		pcall(function()
			dive.Enabled = true
		end)
	end
end
local function publishHoldDir(dir)
	g.SB2GunAimHoldDir = dir
	if typeof(dir) == 'Vector3' and hold then
		local a = gunAlign(true)
		if a then
			a.CFrame = CFrame.lookAt(Vector3.zero, dir)
		end
	end
end
g.SB2GunAimDirection = function()
	return faceGunTarget(nil)
end
-- Read-only: the mob a gun would aim at right now (nil = nothing in gun range). Auto skills
-- use this to hold gun casts until a target is in range, like Meteor.
g.SB2GunAimTarget = function()
	local char = LocalPlayer.Character
	local hrp = char and char:FindFirstChild('HumanoidRootPart')
	return hrp and gunTarget(hrp) or nil
end

local gunHoldToken = 0
-- One shared hold: a new hold while one is running just extends it / retargets it, and the
-- player's own AutoRotate setting (saved once, before any hold) always comes back at the end.
-- Ends early when the target dies or leaves, or the character changes.
hold = nil -- { target, stopAt, hum, prevAuto, conn } (declared above publishHoldDir)
local function endHold()
	local h = hold
	hold = nil
	g.SB2GunAimHoldDir = nil
	dropGunAlign()
	if not h then
		return
	end
	pcall(function()
		h.conn:Disconnect()
	end)
	pcall(function()
		h.conn2:Disconnect()
	end)
	pcall(function()
		RunService:UnbindFromRenderStep('SB2GunAimHold')
	end)
	if h.hover then
		pcall(function()
			h.hover:Destroy()
		end)
	end
	if h.hum and h.hum.Parent then
		h.hum.AutoRotate = (h.prevAuto ~= false)
		if h.hover then
			h.hum.PlatformStand = (h.prevPlatform == true)
			-- stand back up straight
			pcall(function()
				local hrp = h.hum.Parent:FindFirstChild('HumanoidRootPart')
				local lk = hrp.CFrame.LookVector
				local flat = Vector3.new(lk.X, 0, lk.Z)
				if flat.Magnitude > 0.05 then
					hrp.CFrame = CFrame.lookAt(hrp.Position, hrp.Position + flat.Unit)
				end
				h.hum:ChangeState(Enum.HumanoidStateType.GettingUp)
			end)
		end
		-- v14: give ragdoll / falling down back
		for st, was in pairs(h.prevStates or {}) do
			pcall(function()
				h.hum:SetStateEnabled(st, was)
			end)
		end
	end
end
-- States that knock you over; off for the length of a gun burst.
local NO_RAGDOLL = { Enum.HumanoidStateType.FallingDown, Enum.HumanoidStateType.Ragdoll, Enum.HumanoidStateType.Physics }
local function holdGunFacing(target, sec)
	gunHoldToken += 1
	local char = LocalPlayer.Character
	local hum = char and char:FindFirstChildOfClass('Humanoid')
	if hold and hold.hum ~= hum then
		endHold()
	end
	if hold then
		hold.target = target or hold.target
		hold.stopAt = math.max(hold.stopAt, os.clock() + sec)
		return
	end
	if not hum then
		return
	end
	local h = { target = target, stopAt = os.clock() + sec, hum = hum, prevAuto = hum.AutoRotate, prevStates = {} }
	-- v14: no ragdoll while the gun turns / tilts you
	for _, st in ipairs(NO_RAGDOLL) do
		pcall(function()
			h.prevStates[st] = hum:GetStateEnabled(st)
			hum:SetStateEnabled(st, false)
		end)
	end
	-- v15: standing on the ground, the floor and the Humanoid's balance fight the tilt (you tip
	-- over and the server sees a flatter aim). Hold you in place, still, with the Humanoid's
	-- own control off for the burst: the tilt then works like it does mid-air. No jumping.
	pcall(function()
		local hrp = char:FindFirstChild('HumanoidRootPart')
		local att = hrp and (hrp:FindFirstChild('RootAttachment') or hrp:FindFirstChildWhichIsA('Attachment'))
		if hrp and att and hum.FloorMaterial ~= Enum.Material.Air and g.SB2GunAimHover ~= false then
			local ap = Instance.new('AlignPosition')
			ap.Name = 'SB2GunAimHover'
			ap.Mode = Enum.PositionAlignmentMode.OneAttachment
			ap.Attachment0 = att
			ap.RigidityEnabled = true
			-- v17: gun bullets are a 25-stud ray from the root part's CENTER. Some arenas have a
			-- surface just above that center when you stand (Castle Arena 'Hollow Cylinder', 0.5 up):
			-- every bullet hit it and landed at your feet; jumping cleared it. Lift only as far as the
			-- surface over your center needs (+0.6), max 3 studs; 0 on open ground.
			local lift = 0
			local rp = RaycastParams.new()
			rp.FilterType = Enum.RaycastFilterType.Exclude
			local ex = { char }
			local ci = workspace:FindFirstChild('CharacterItems')
			if ci then
				ex[#ex + 1] = ci
			end
			rp.FilterDescendantsInstances = ex
			-- cast UP from the center: bullets hit faces from below (the arena bowl's bottom face
			-- only blocks rays coming up; a ray from above passes it)
			local up = workspace:Raycast(hrp.Position, Vector3.new(0, 2.4, 0), rp)
			if up then
				lift = math.clamp(up.Position.Y + (tonumber(g.SB2GunLiftMargin) or 0.05) - hrp.Position.Y, 0, 3)
			end
			h.lift = lift
			ap.Position = hrp.Position + Vector3.new(0, lift, 0)
			ap.Parent = hrp
			h.hover = ap
			h.prevPlatform = hum.PlatformStand
			hum.PlatformStand = true
		end
	end)
	pcall(function()
		local s = hum:GetState()
		if s == Enum.HumanoidStateType.FallingDown or s == Enum.HumanoidStateType.Ragdoll then
			hum:ChangeState(Enum.HumanoidStateType.GettingUp)
		end
	end)
	hold = h
	publishHoldDir((faceGunTarget(target)))
	hum.AutoRotate = false
	h.conn = RunService.Heartbeat:Connect(function()
		if hold ~= h then
			return
		end
		if os.clock() >= h.stopAt or not hum.Parent or LocalPlayer.Character ~= char then
			endHold()
			return
		end
		-- v6: target died/left mid-burst -> swing to the next one in range instead of
		-- letting the rest of the Rifle/Minigun channel fire straight ahead.
		if h.target and not mobAlive(h.target) then
			h.target = nil
		end
		local d, t = faceGunTarget(h.target)
		h.target = t
		publishHoldDir(d)
	end)
	-- v7: other frame loops level the character after Heartbeat, so re-apply the pitched
	-- facing before physics (Stepped) and at the very end of the render step too.
	local function reapply()
		if hold ~= h or not hum.Parent or LocalPlayer.Character ~= char then
			return
		end
		local ok, d = pcall(faceGunTarget, h.target)
		if ok then
			publishHoldDir(d)
		end
	end
	h.conn2 = RunService.Stepped:Connect(reapply)
	pcall(function()
		RunService:BindToRenderStep('SB2GunAimHold', Enum.RenderPriority.Last.Value + 50, reapply)
	end)
end
g.SB2GunAimEndHold = endHold
g.SB2GunAimHold = holdGunFacing

for gunName, channel in pairs(GUN_CHANNEL) do
	local cur = Skills.skillHandlers[gunName]
	if type(cur) == 'function' then
		if type(g.SB2GunAimOriginals[gunName]) ~= 'function' then
			g.SB2GunAimOriginals[gunName] = cur
		end
		local orig = g.SB2GunAimOriginals[gunName]
		Skills.skillHandlers[gunName] = function(...)
			local dir, target = faceGunTarget(nil)
			if dir then
				logLine(('%s aim %s'):format(gunName, target.Name))
				holdGunFacing(target, channel)
			end
			-- The original reads your (now aimed) facing for its Direction / channel.
			return orig(...)
		end
	end
end

g.SB2MeteorAimOff = function()
	pcall(function()
		Skills.skillHandlers['Meteor Shot'] = g.SB2MeteorAimOriginal
		for n, f in pairs(g.SB2GunAimOriginals or {}) do
			Skills.skillHandlers[n] = f
		end
	end)
	gunHoldToken += 1
	endHold()
	g.SB2GunAimDirection = nil
	g.SB2GunAimHold = nil
	if effConn then
		pcall(effConn)
	end
	g.SB2MeteorAimDirection = nil
end
g.SB2MeteorAimBuild = MODULE
print('[MeteorAim] on — Meteor Shot + gun skills aim at the nearest boss/mob (' .. MODULE .. ')')
