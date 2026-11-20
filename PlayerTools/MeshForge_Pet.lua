-- MeshForge Pet: replaces the look of your Mini Atheon companion with an imported, animated model.
-- Client-side only: only your game renders it.
-- Model: "Agnes Tachyon - Uma Musume" by Alexandra on Sketchfab, marked CC BY.
--   loadstring(readfile('PlayerTools/MeshForge_Pet.lua'))()   G.MFPet.enable(true/false)
-- Pieces (body / head / arms / tail) come from fbx2rbx.py with the arms posed down via the skin weights.
-- She stands on the ground next to the pet's spot (the Atheon's hop is ignored) with idle + walk animation.
local G = getgenv()
local Players = game:GetService('Players')
local RunService = game:GetService('RunService')
local Http = game:GetService('HttpService')
local lp = Players.LocalPlayer
local M = G.MeshForge
assert(M and M.buildImportSpec, 'load MeshForge.lua first')

local P = G.MFPet or {}
G.MFPet = P
P.accessory = P.accessory or 'Mini Atheon'
P.yaw = P.yaw or 180 -- model faces +Z; turn to face the pet's forward

local BASE = 'PlayerTools/imports/tachyon_'
local rig = Http:JSONDecode(readfile(BASE .. 'rig.json'))
local PIV = {}
for k, v in pairs(rig.pivots) do PIV[k] = Vector3.new(v[1], v[2], v[3]) end

local folder = workspace.CurrentCamera:FindFirstChild('MFPet') or Instance.new('Folder')
folder.Name = 'MFPet'; folder.Parent = workspace.CurrentCamera

local function build()
	if P.parts and P.parts[1] and P.parts[1].part.Parent and P.rigVersion == 3 then return P.parts end
	for _, c in ipairs(folder:GetChildren()) do if c.Name ~= 'MFPetBubbleAnchor' then c:Destroy() end end
	local parts = {}
	for _, pc in ipairs(rig.pieces) do
		-- textures are shared per material: point the importer at <tex>_color.rgba via a base alias
		local spec = { base = BASE .. pc.key, tex = pc.texsize, chunk = 8000, normal = false, colorPath = BASE .. pc.tex .. '_color.rgba' }
		local ok, res = pcall(M.buildImportSpec, spec)
		if ok then
			for _, e in ipairs(res) do
				e.part.Anchored = true
				e.part.Name = 'Tachyon_' .. pc.key
				e.limb = pc.limb
				e.part.Parent = folder
				parts[#parts + 1] = e
			end
		else
			warn('[MFPet] ' .. pc.key .. ': ' .. tostring(res))
		end
	end
	P.parts = parts
	P.rigVersion = 3 -- v3: thighs and shins are their own pieces, so she can actually walk
	return parts
end

-- ---------- hide the original pet ----------
local hidden = {}
local function companion()
	local ci = workspace:FindFirstChild('CharacterItems')
	local f = ci and ci:FindFirstChild(tostring(lp.UserId))
	local acc = f and f:FindFirstChild(P.accessory)
	local comp = acc and acc:FindFirstChild('Companion', true)
	return comp, comp and comp:FindFirstChild('RootPart')
end
local function hideOriginal(comp)
	for _, d in ipairs(comp:GetDescendants()) do
		if d:IsA('BasePart') then
			if d.LocalTransparencyModifier ~= 1 then
				if hidden[d] == nil then hidden[d] = d.LocalTransparencyModifier end
				d.LocalTransparencyModifier = 1
			end
		elseif (d:IsA('ParticleEmitter') or d:IsA('Beam') or d:IsA('Trail') or d:IsA('Light')) and d.Enabled then
			hidden[d] = true; d.Enabled = false
		end
	end
end
local function restoreOriginal()
	for d, v in pairs(hidden) do
		if d.Parent then if d:IsA('BasePart') then d.LocalTransparencyModifier = v else d.Enabled = true end end
	end
	table.clear(hidden)
end

-- ---------- grounding (no Atheon hop) ----------
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
local function groundY(pos, fallback)
	local ex = { folder, lp.Character, workspace:FindFirstChild('CharacterItems'), workspace.CurrentCamera:FindFirstChild('MFSwingFX') }
	for _, plr in ipairs(Players:GetPlayers()) do if plr.Character then ex[#ex + 1] = plr.Character end end
	rayParams.FilterDescendantsInstances = ex
	local hit = workspace:Raycast(pos + Vector3.new(0, 4, 0), Vector3.new(0, -40, 0), rayParams)
	return hit and hit.Position.Y or fallback
end

local rad, sin, cos = math.rad, math.sin, math.cos
local function about(p, cf) return CFrame.new(p) * cf * CFrame.new(-p) end
-- damped spring (s = { value, velocity }): gives secondary motion a little lag and overshoot instead of
-- snapping straight to its goal; w = stiffness (natural frequency), z = damping (1 = no overshoot)
local function spring(s, goal, w, z, dt)
	local h = math.min(dt, 1 / 30)
	s[2] = s[2] + (w * w * (goal - s[1]) - 2 * z * w * s[2]) * h
	s[1] = s[1] + s[2] * h
	return s[1]
end

-- ---------- emotes ----------
-- Each emote returns additive angles (degrees) per limb plus body offsets, for local time tt (seconds).
-- Model faces +Z: arm raise sideways = +Z (left) / -Z (right); reach forward = -X.
local function sm(x) x = math.clamp(x, 0, 1) return x * x * (3 - 2 * x) end
local EM = {}
EM.Wave = { dur = 2.6, f = function(tt) return {
	armR = Vector3.new(-20, 0, -150 + sin(tt * 9) * 22), head = Vector3.new(0, -10, 9), body = Vector3.new(0, 0, -3) } end }
EM.Stretch = { dur = 2.8, f = function(tt) local k = sm(tt / 1.1) return {
	armL = Vector3.new(0, 0, 165 * k), armR = Vector3.new(0, 0, -165 * k), head = Vector3.new(-14 * k, 0, 0),
	body = Vector3.new(-8 * k, 0, sin(tt * 2) * 3), tail = Vector3.new(-25 * k, 0, 0), up = 0.06 * k } end }
EM.Think = { dur = 3.2, f = function(tt) return {
	armR = Vector3.new(-105, 0, -30), armL = Vector3.new(-25, 0, 20), head = Vector3.new(10, -12, 13 + sin(tt * 1.5) * 3),
	tail = Vector3.new(0, sin(tt * 1.3) * 10, 0) } end }
EM.Experiment = { dur = 3.6, f = function(tt) local shake = sin(tt * 22) * 7 * sm((tt - 0.6) / 0.3) return {
	armR = Vector3.new(-80 + shake, 0, -15), armL = Vector3.new(10, 0, 35), head = Vector3.new(-6, -18, 10),
	body = Vector3.new(0, 0, 4), tail = Vector3.new(0, sin(tt * 6) * 18, 0) } end }
EM.Hop = { dur = 2.2, f = function(tt) local h = sin(tt * 8.5) ^ 2 return {
	armL = Vector3.new(0, 0, 40 + h * 30), armR = Vector3.new(0, 0, -40 - h * 30), head = Vector3.new(-8 * h, 0, 0),
	tail = Vector3.new(-15, sin(tt * 14) * 30, 0), up = h * 0.38 - (1 - h) * 0.08, knee = (1 - h) * 34 } end }
EM.Twirl = { dur = 1.9, f = function(tt) local k = sm(tt / 1.5) return {
	armL = Vector3.new(0, 0, 70), armR = Vector3.new(0, 0, -70), head = Vector3.new(-6, 0, 0), tail = Vector3.new(-30, 0, 0),
	yaw = k * math.pi * 2, up = sin(math.clamp(tt / 1.5, 0, 1) * math.pi) * 0.15 } end }
EM.Sleepy = { dur = 4.2, f = function(tt) local m = tt % 1.4; local nod = sm(m / 1.1) * (1 - sm((m - 1.15) / 0.12)) return {
	armL = Vector3.new(6, 0, -5), armR = Vector3.new(6, 0, 5), head = Vector3.new(26 * nod, 0, 6 * nod),
	body = Vector3.new(5 * nod, 0, 0), tail = Vector3.new(20, 0, 0), up = -0.04 * nod } end }
EM.Cheer = { dur = 2.4, f = function(tt) local p = sin(tt * 7) ^ 2 return {
	armL = Vector3.new(-30, 0, 150 + p * 15), armR = Vector3.new(-30, 0, -150 - p * 15), head = Vector3.new(-12, 0, 0),
	tail = Vector3.new(-20, sin(tt * 16) * 35, 0), up = p * 0.18 - (1 - p) * 0.04, knee = (1 - p) * 18 } end }
EM.Bow = { dur = 2.4, f = function(tt) local k = sm(tt / 0.6) * (1 - sm((tt - 1.5) / 0.6)) return {
	armL = Vector3.new(-15 * k, 0, -8 * k), armR = Vector3.new(-15 * k, 0, 8 * k), head = Vector3.new(20 * k, 0, 0),
	body = Vector3.new(28 * k, 0, 0) } end }
P.emotes = { 'Wave', 'Stretch', 'Think', 'Experiment', 'Hop', 'Twirl', 'Sleepy', 'Cheer', 'Bow' }
-- upper-body emotes she can also do while walking beside you
local WALKABLE = { Wave = true, Think = true, Experiment = true, Cheer = true }
local current -- { name, t0 }
local lastEmote
function P.emote(name) if EM[name] then current = { name = name, t0 = os.clock() }; lastEmote = name end end
local function pickEmote(walking)
	local pool = {}
	for _, n in ipairs(P.emotes) do
		if n ~= lastEmote and (not walking or WALKABLE[n]) then pool[#pool + 1] = n end
	end
	return pool[math.random(#pool)]
end

local function angles(v) return CFrame.Angles(rad(v.X), rad(v.Y), rad(v.Z)) end

-- ---------- speech bubbles ----------
-- A small white bubble floats above her head now and then; text types itself in, then fades.
local TweenService = game:GetService('TweenService')
P.lines = P.lines or {
	'Guinea pig-kun~!', "Let's run an experiment!", "Drink this. It's perfectly safe~", 'Fascinating...',
	'My hypothesis was correct!', 'Hold still, I just need a tiny sample.', 'Your stamina data is... intriguing.',
	'The pursuit of speed has no limit!', 'The side effects are temporary. Probably.', 'Another variable to record~',
	'Could you go a little faster? For science.', 'Results inconclusive... again!', 'Hehe, you make a fine test subject.',
	'I forgot to sleep again, didn\'t I...', 'Tea? I only added a little something.', 'Ooh, what happens if I mix these two?',
}
P.emoteLines = P.emoteLines or {
	Experiment = { "Drink this. It's perfectly safe~", "Now then, let's see what this one does...", 'A few more drops... perfect.' },
	Think = { 'Fascinating...', 'Hmm, a curious result.', 'If I adjust the formula...' },
	Sleepy = { "I forgot to sleep again, didn't I...", 'Five more minutes... of research...' },
	Cheer = { 'My hypothesis was correct!', 'Eureka~!' },
	Wave = { 'Guinea pig-kun~!', "Oh, there you are!" },
	Hop = { 'Hehe, the formula works!' },
	Stretch = { 'Mmm, back to the lab soon...' },
	Twirl = { 'Faster, faster~!' },
	Bow = { 'Thank you for your cooperation~' },
}
local anchorPart = folder:FindFirstChild('MFPetBubbleAnchor') or Instance.new('Part')
anchorPart.Name = 'MFPetBubbleAnchor'; anchorPart.Size = Vector3.new(0.2, 0.2, 0.2); anchorPart.Transparency = 1
anchorPart.Anchored = true; anchorPart.CanCollide = false; anchorPart.CanQuery = false; anchorPart.CanTouch = false
anchorPart.Parent = folder
local function makeBubble()
	local old = anchorPart:FindFirstChild('MFPetBubble'); if old then old:Destroy() end
	local bb = Instance.new('BillboardGui')
	bb.Name = 'MFPetBubble'; bb.Adornee = anchorPart; bb.Size = UDim2.fromOffset(260, 90)
	bb.SizeOffset = Vector2.new(0, 0.5); bb.MaxDistance = 80; bb.LightInfluence = 0; bb.AlwaysOnTop = false; bb.ResetOnSpawn = false
	local cg = Instance.new('CanvasGroup')
	cg.Name = 'Group'; cg.BackgroundTransparency = 1; cg.Size = UDim2.fromScale(1, 1); cg.GroupTransparency = 1; cg.Parent = bb
	local box = Instance.new('Frame')
	box.Name = 'Box'; box.AnchorPoint = Vector2.new(0.5, 1); box.Position = UDim2.new(0.5, 0, 1, -10)
	box.AutomaticSize = Enum.AutomaticSize.XY; box.Size = UDim2.fromOffset(0, 0)
	box.BackgroundColor3 = Color3.fromRGB(255, 255, 255); box.BorderSizePixel = 0; box.Parent = cg
	Instance.new('UICorner', box).CornerRadius = UDim.new(0, 12)
	local st = Instance.new('UIStroke', box); st.Color = Color3.fromRGB(120, 85, 160); st.Thickness = 2
	local pad = Instance.new('UIPadding', box)
	pad.PaddingLeft = UDim.new(0, 10); pad.PaddingRight = UDim.new(0, 10); pad.PaddingTop = UDim.new(0, 6); pad.PaddingBottom = UDim.new(0, 6)
	local tl = Instance.new('TextLabel')
	tl.Name = 'Text'; tl.BackgroundTransparency = 1; tl.AutomaticSize = Enum.AutomaticSize.XY; tl.Size = UDim2.fromOffset(0, 0)
	tl.Font = Enum.Font.GothamMedium; tl.TextSize = 15; tl.TextColor3 = Color3.fromRGB(40, 30, 55); tl.TextWrapped = true
	tl.Parent = box
	local lim = Instance.new('UISizeConstraint', tl); lim.MaxSize = Vector2.new(230, 200)
	local tail = Instance.new('Frame') -- little pointer under the bubble
	tail.Name = 'Tail'; tail.AnchorPoint = Vector2.new(0.5, 0.5); tail.Position = UDim2.new(0.5, 0, 1, -10)
	tail.Size = UDim2.fromOffset(12, 12); tail.Rotation = 45; tail.BackgroundColor3 = Color3.fromRGB(255, 255, 255); tail.BorderSizePixel = 0
	tail.ZIndex = 0; tail.Parent = cg
	local ts = Instance.new('UIStroke', tail); ts.Color = Color3.fromRGB(120, 85, 160); ts.Thickness = 2
	bb.Parent = anchorPart
	return bb
end
local bubble = makeBubble()
local sayToken = 0
P.speaking = false
function P.say(text, hold)
	if not (bubble and bubble.Parent) then bubble = makeBubble() end
	sayToken += 1
	local my = sayToken
	local cg, tl = bubble.Group, bubble.Group.Box.Text
	tl.Text = text; tl.MaxVisibleGraphemes = 0
	P.speaking = true
	TweenService:Create(cg, TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { GroupTransparency = 0 }):Play()
	task.spawn(function()
		local n = utf8.len(text) or #text
		for i = 1, n do
			if sayToken ~= my then return end
			tl.MaxVisibleGraphemes = i
			task.wait(0.03)
		end
		tl.MaxVisibleGraphemes = -1
		task.wait(hold or math.clamp(1.6 + n * 0.05, 2.2, 4.5))
		if sayToken ~= my then return end
		TweenService:Create(cg, TweenInfo.new(0.4, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { GroupTransparency = 1 }):Play()
		task.wait(0.45)
		if sayToken == my then P.speaking = false end
	end)
end
local function randomLine(pool) return pool[math.random(#pool)] end

function P.enable(on)
	pcall(function() RunService:UnbindFromRenderStep('MFPet') end)
	if not on then
		restoreOriginal()
		for _, e in ipairs(P.parts or {}) do e.part.Parent = nil end
		sayToken += 1; P.speaking = false
		pcall(function() bubble.Group.GroupTransparency = 1 end)
		P.on = false
		return
	end
	local parts = build()
	for _, e in ipairs(parts) do e.part.Parent = folder end
	P.on = true
	local t0, lastHide, lastRay = os.clock(), 0, 0
	local pos, yaw, gy, speed, walkPhase = nil, 0, nil, 0, 0
	local lookT, lookYaw, lookGoal = 0, 0, 0
	local idleFor, nextEmote = 0, 5 + math.random() * 4
	local prevSpeed, skidT = 0, -10
	local wanderGoal, nextWander = nil, os.clock() + 3
	local nextLine = os.clock() + 6 + math.random() * 6
	-- momentum: turning speed, acceleration and the springs that react to them
	local prevYaw, prevSp, accS, turnStep = 0, 0, 0, 0
	local SP = { lean = { 0, 0 }, bank = { 0, 0 }, head = { 0, 0 }, arm = { 0, 0 }, tail = { 0, 0 }, sway = { 0, 0 } }
	RunService:BindToRenderStep('MFPet', Enum.RenderPriority.Last.Value + 5, function(dt)
		local comp, root = companion()
		if not root then
			-- Mini Atheon unequipped: hide her and cut off whatever she was saying
			for _, e in ipairs(parts) do e.part.Transparency = 1 end
			if P.speaking then
				sayToken += 1; P.speaking = false
				-- a new tween on the same property replaces a fade-in that may still be playing
				pcall(function() TweenService:Create(bubble.Group, TweenInfo.new(0.15), { GroupTransparency = 1 }):Play() end)
			end
			return
		end
		local now = os.clock()
		local t = now - t0
		if now - lastHide > 0.5 then lastHide = now; hideOriginal(comp) end
		local target = root.Position
		pos = pos or target
		local prev = pos
		-- follow the pet spot while you move; when you stand still she wanders around it on her own,
		-- never more than ~6 studs out, and heads straight back if she drifts too far or you set off
		local hrp0 = lp.Character and lp.Character:FindFirstChild('HumanoidRootPart')
		local pv = hrp0 and hrp0.AssemblyLinearVelocity or Vector3.zero
		local playerMoving = Vector3.new(pv.X, 0, pv.Z).Magnitude > 3
		local flatPos, flatT = Vector3.new(pos.X, 0, pos.Z), Vector3.new(target.X, 0, target.Z)
		local busy = current and not WALKABLE[current.name]
		if playerMoving or (flatPos - flatT).Magnitude > 7 then
			wanderGoal = nil; nextWander = now + 2.5 + math.random() * 3
			local k = 1 - math.exp(-dt * 8)
			pos = Vector3.new(pos.X + (target.X - pos.X) * k, 0, pos.Z + (target.Z - pos.Z) * k)
		else
			if not wanderGoal and not busy and now > nextWander then
				local a, r = math.random() * math.pi * 2, 1.5 + math.random() * 3
				wanderGoal = flatT + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
			end
			if wanderGoal and not busy then
				local d = wanderGoal - flatPos
				local L = d.Magnitude
				if L < 0.25 then
					wanderGoal = nil; nextWander = now + 3 + math.random() * 5
				else
					local v = math.min(5, 1 + L * 2) -- stroll, easing in to a stop
					pos = pos + d.Unit * math.min(L, v * dt)
				end
			end
		end
		if now - lastRay > 0.1 or not gy then
			lastRay = now
			local g = groundY(Vector3.new(pos.X, target.Y, pos.Z), (gy or target.Y - root.Size.Y / 2))
			gy = gy and (gy + (g - gy) * 0.5) or g
		end
		local vel = (Vector3.new(pos.X, 0, pos.Z) - Vector3.new(prev.X, 0, prev.Z)) / math.max(dt, 1e-3)
		local sp = vel.Magnitude
		speed = speed + (math.clamp(sp / 16, 0, 1) - speed) * (1 - math.exp(-dt * 6))
		-- skid: a quick lean back when she stops after running
		if prevSpeed > 0.55 and speed < 0.3 then skidT = now end
		prevSpeed = speed
		local skid = math.max(0, 1 - (now - skidT) / 0.45)
		skid = skid * skid

		-- face where she's walking; when idle, turn toward the player
		local lv
		if sp > 1.5 then lv = vel.Unit
		else
			local ch = lp.Character
			local hrp = ch and ch:FindFirstChild('HumanoidRootPart')
			local toP = hrp and (hrp.Position - Vector3.new(pos.X, hrp.Position.Y, pos.Z))
			lv = (toP and toP.Magnitude > 0.5 and toP.Magnitude < 30) and toP.Unit or root.CFrame.LookVector
		end
		local goalYaw = math.atan2(-lv.X, -lv.Z)
		local dy = (goalYaw - yaw + math.pi) % (2 * math.pi) - math.pi
		yaw = yaw + dy * (1 - math.exp(-dt * 5))
		local idt = 1 / math.max(dt, 1e-3)
		local yawVel = ((yaw - prevYaw + math.pi) % (2 * math.pi) - math.pi) * idt
		prevYaw = yaw
		accS = accS + (math.clamp((sp - prevSp) * idt, -60, 60) - accS) * (1 - math.exp(-dt * 5))
		prevSp = sp
		-- turning on the spot: she shuffles her feet instead of spinning like a statue
		turnStep = turnStep + (math.clamp(math.abs(yawVel) * 0.5, 0, 1) - turnStep) * (1 - math.exp(-dt * 6))
		-- step cadence follows the distance actually covered, so her feet don't skate
		walkPhase = walkPhase + dt * math.min(15, sp * 1.05) + dt * 7 * turnStep * (1 - math.min(1, speed * 3))
		if now > lookT then lookT = now + 2.5 + math.random() * 3; lookGoal = (math.random() - 0.5) * 0.9 end
		lookYaw = lookYaw + (lookGoal - lookYaw) * (1 - math.exp(-dt * 3))

		-- random emotes every now and again (8-20 s), never the same one twice in a row.
		-- Standing still: any emote. Walking: only upper-body ones; full-body ones fade out if she starts moving.
		local walking = speed > 0.2
		idleFor = idleFor + dt * (walking and 0.6 or 1)
		if current and walking and not WALKABLE[current.name] and not current.fading then
			current.fading = true; current.t0 = math.min(current.t0, now - math.max(0, EM[current.name].dur - 0.7)) -- jump to its fade-out
		end
		if not current and idleFor > nextEmote then
			P.emote(pickEmote(walking))
			idleFor = 0; nextEmote = 8 + math.random() * 12
			-- often says something that goes with the emote
			local pool = current and P.emoteLines[current.name]
			if pool and not P.speaking and math.random() < 0.6 then P.say(randomLine(pool)); nextLine = now + 12 + math.random() * 10 end
		end
		if now > nextLine then
			nextLine = now + 15 + math.random() * 20
			if not P.speaking then P.say(randomLine(P.lines)) end
		end
		local E, env = nil, 0
		if current then
			local def = EM[current.name]
			local tt = now - current.t0
			if tt >= def.dur then current = nil
			else
				E = def.f(tt)
				env = sm(tt / 0.6) * sm((def.dur - tt) / 0.7) -- long, soft ease in/out
			end
		end
		-- every emote channel is low-pass filtered, so starting, ending and switching emotes always glides
		local kf = 1 - math.exp(-dt * 7)
		P._f = P._f or {}
		local F = P._f
		for _, key in ipairs({ 'armL', 'armR', 'head', 'tail', 'body' }) do
			local goal = (E and E[key]) and E[key] * env or Vector3.zero
			F[key] = (F[key] or Vector3.zero):Lerp(goal, kf)
		end
		for _, key in ipairs({ 'up', 'yaw', 'knee' }) do
			-- yaw is a full turn: never scale it by the fade (that would unwind the twirl)
			local goal = (E and E[key]) and (key == 'yaw' and E[key] or E[key] * env) or 0
			F[key] = (F[key] or 0) + (goal - (F[key] or 0)) * ((key == 'yaw') and 1 or kf) -- twirl spin stays crisp
		end
		local function eA(key) return F[key] end
		local function eN(key) return F[key] end

		local idle = (1 - speed) * (1 - env * 0.8)
		local breathe = sin(t * 2.1)
		-- gait weight: full walk, or a small shuffle while turning in place
		local gw = math.max(math.clamp(speed * 3.5, 0, 1), turnStep * 0.45)
		local swing = sin(walkPhase)
		local cph = cos(walkPhase)
		-- weight shift between the feet when idle: two slow waves so it never looks like a metronome
		local shift = (sin(t * 0.45) + 0.45 * sin(t * 1.17 + 1.3)) / 1.45 * idle
		-- momentum springs: lean with acceleration, bank into turns, and the loose parts trail behind
		local lean = spring(SP.lean, math.clamp(-accS * 0.018, -0.28, 0.28), 8, 0.42, dt)
		local bank = spring(SP.bank, math.clamp(-yawVel * 0.07 * (0.35 + speed), -0.22, 0.22), 7, 0.45, dt)
		local headLead = spring(SP.head, math.clamp(yawVel * 0.11, -0.45, 0.45), 6, 0.55, dt)
		local armLag = spring(SP.arm, math.clamp(-accS * 0.03 + yawVel * 0.04, -0.5, 0.5), 7, 0.3, dt)
		local tailLag = spring(SP.tail, math.clamp(-yawVel * 0.28, -0.8, 0.8), 5, 0.3, dt)
		-- the hips sway over the planted foot, gently, with a spring so it rolls rather than ticks
		local sway = spring(SP.sway, swing * 0.045 * gw + shift * 0.035, 10, 0.6, dt)
		-- the body is highest as the legs pass each other and lowest when they're spread
		local bounce = (cph * cph - 0.55) * 0.075 * gw
		local bodyA = eA('body')
		local base = CFrame.new(pos.X, gy + bounce + eN('up'), pos.Z) * CFrame.Angles(0, yaw + rad(P.yaw) + eN('yaw'), 0)
			* CFrame.Angles(rad(-6) * speed + rad(-12) * skid + lean + rad(bodyA.X), rad(bodyA.Y) + swing * rad(4) * gw,
				swing * rad(2.5) * gw - shift * rad(1.6) + sin(t * 0.8) * rad(1) * idle + bank + rad(bodyA.Z))
			* CFrame.new(sway, 0, 0)
		local hA, lA, rA, tA = eA('head'), eA('armL'), eA('armR'), eA('tail')
		-- arms swing a beat behind the legs, flare out a touch at speed and swing out with the turn
		local aSw = sin(walkPhase - 0.55)
		local flare = rad(7) * speed
		local pose = {
			body = CFrame.identity,
			-- the head steadies itself against the body's bob, lean and bank, and leads into turns
			head = about(PIV.head, CFrame.Angles(rad(4) * breathe * idle + rad(5) * speed - lean * 0.6 - cph * cph * rad(3) * gw,
				lookYaw * idle + headLead - swing * rad(3) * gw,
				sin(t * 0.7) * rad(5) * idle - bank * 0.55 + shift * rad(3)) * angles(hA)),
			armL = about(PIV.armL, CFrame.Angles(rad(4) * sin(t * 1.3) * idle + rad(30) * aSw * speed - rad(20) * skid + armLag, 0,
				rad(-3) * (1 + breathe) * idle + rad(25) * skid + flare - bank * 0.8 + shift * rad(2)) * angles(lA)),
			armR = about(PIV.armR, CFrame.Angles(rad(4) * sin(t * 1.3 + 1.7) * idle - rad(30) * aSw * speed - rad(20) * skid + armLag, 0,
				rad(3) * (1 + breathe) * idle - rad(25) * skid - flare - bank * 0.8 + shift * rad(2)) * angles(rA)),
			-- the tail swishes with a lag, swings out on turns and bounces with each step
			tail = about(PIV.tail, CFrame.Angles(rad(10) + rad(6) * speed - cph * cph * rad(8) * gw - lean * 0.8,
				sin(t * (2.4 + speed * 4)) * rad(22) * (1 - env * 0.6) + tailLag,
				sin(t * 1.2) * rad(6)) * angles(tA)),
		}
		-- legs: thighs swing opposite each other (left leg forward while the left arm swings back), the knee
		-- folds while that foot is in the air, and a little weight shift between feet when she stands still.
		-- Model faces +Z, so a negative X rotation brings the foot forward.
		if PIV.thighL and PIV.shinL then
			local amp = rad(30) * gw
			local kneeE = eN('knee') or 0
			local function leg(side, s, air)
				local th = about(PIV['thigh' .. side], CFrame.Angles(-s * amp * swing - rad(kneeE * 0.55), 0, rad(1.5) * shift))
				local bend = rad(6) * gw + rad(52) * math.max(0, air) * gw + rad(kneeE) + rad(7) * math.max(0, s * shift)
				pose['thigh' .. side] = th
				pose['shin' .. side] = th * about(PIV['shin' .. side], CFrame.Angles(bend, 0, 0))
			end
			leg('L', 1, cph)
			leg('R', -1, -cph)
		end
		local chest = CFrame.new(0, breathe * 0.012 * idle, 0)
		for _, e in ipairs(parts) do
			e.part.Transparency = 0
			local lp_ = pose[e.limb] or CFrame.identity
			if e.limb ~= 'body' and not e.limb:find('^thigh') and not e.limb:find('^shin') then lp_ = chest * lp_ end
			e.part.CFrame = base * lp_
		end
		-- speech bubble rides just above her head
		local headTop = base * (pose.head * (PIV.head + Vector3.new(0, 1.15, 0)))
		anchorPart.CFrame = CFrame.new(headTop)
	end)
end

P.enable(true)
print('[MFPet] Tachyon pet on (' .. #(P.parts or {}) .. ' parts, animated). Credit: "Agnes Tachyon - Uma Musume" by Alexandra, CC BY')
return P
