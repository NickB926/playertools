--[[
	FreezeTimers: a panel for the mob you're fighting, with
	  - its HP (current / max, and %)
	  - FROZEN countdown while it's frozen (Water Blast 7s via the OceanSickness tag,
	    Everfrost Strike 10s via the Frozen tag)
	  - its freeze cooldowns, one per skill: each WB / EF that freezes the mob starts that
	    skill's own 30s timer from the moment of use (anyone's cast; it's global on the mob)
	  - IMMUNE while the game holds a boss frozen for its phase change (SystemFrozen)
	  - a freeze timer per skill: WB 8s, EF 8s from when the freeze lands
	The mob you're fighting = the one YOUR hits land on (the game tallies each player's hits in
	Entity.Health.<name>, also on hit-count mobs): a boss first, else the closest, and it stays
	there until another is clearly closer. Not hitting anything: the last one you hit, else the
	nearest boss within 400 studs, else the nearest mob within 120 studs.
	Bosses with a bar at the top get all this on the bar instead (BossLook.lua asks SB2FreezeState), and no panel.
	Where it sits: getgenv().SB2FreezeTimersPlace
	  'side' (default): stays in one place; drag it anywhere, the spot is remembered.
	  'above': over that mob, sliding along the screen edge when the mob is out of view.
]]
local BUILD = 'freeze-timers-v11-each'
local G = getgenv()
if type(G.SB2FreezeTimersUnload) == 'function' then
	pcall(G.SB2FreezeTimersUnload)
end

local Players = game:GetService('Players')
local RS = game:GetService('ReplicatedStorage')
local RunService = game:GetService('RunService')
local CS = game:GetService('CollectionService')
local LP = Players.LocalPlayer

local WB, EF = 'Water Blast', 'Everfrost Strike'
-- freeze length once it lands
local HOLD = { [WB] = 8, [EF] = 8 } -- measured in game: both end 8s after they land
local SHORT = { [WB] = 'WB', [EF] = 'EF' }
local FREEZE_CD = 30 -- per skill, from the moment of use
-- what the game puts on the mob for each skill (measured on Kraken / Aeganatos):
--   WB: 'OceanSickness' tag while frozen, 'OceanSicknessCooldown' attribute during its cooldown
--   EF: 'Frozen' tag while frozen,        'RecentlyFrozen' attribute during its cooldown
local TAG = { [WB] = 'OceanSickness', [EF] = 'Frozen' }
local CD_ATTR = { [WB] = 'OceanSicknessCooldown', [EF] = 'RecentlyFrozen' }

local alive = true
local conns = {}
local function track(c)
	conns[#conns + 1] = c
	return c
end

-- casts: mine from SetCooldown, anyone's from the SkillEffects broadcast
local myCd = {} -- skill -> os.clock when my skill is ready
local lastCast = { skill = nil, at = -1e9, mine = false }
local ev = RS:FindFirstChild('Event')
if ev then
	track(ev.OnClientEvent:Connect(function(kind, a, b, c)
		local op, x, y = a, b, c
		if type(a) == 'table' then
			op, x, y = a[1], a[2], a[3]
		end
		if kind == 'Skills' and op == 'SetCooldown' and HOLD[x] then
			myCd[x] = os.clock() + (tonumber(y) or 0)
			lastCast.skill, lastCast.at, lastCast.mine = x, os.clock(), true
		elseif kind == 'SkillEffects' and HOLD[op] then
			-- another player's (or my) WB / EF effect
			if not (lastCast.skill == op and os.clock() - lastCast.at < 1) then
				lastCast.skill, lastCast.at, lastCast.mine = op, os.clock(), false
			end
		end
	end))
end

-- per mob: the current freeze and each skill's cooldown end
local info = setmetatable({}, { __mode = 'k' }) -- mob -> { cur = {[skill]={start,endedAt}}, cd = {[skill]=clock} }
local function infoOf(mob)
	local i = info[mob]
	if not i then
		i = { cur = {}, cd = {} }
		info[mob] = i
	end
	return i
end
local function onFrozen(mob, skill)
	local now = os.clock()
	local i = infoOf(mob)
	-- the cooldown runs from the moment of use: the cast, if I saw it (the effect lands ~1-2s later)
	local castAt = (lastCast.skill == skill and now - lastCast.at < 4) and lastCast.at or now
	i.cur[skill] = { start = castAt, landed = now }
	i.cd[skill] = castAt + FREEZE_CD
end
local function onThawed(mob, skill)
	local i = info[mob]
	local c = i and i.cur[skill]
	if c and not c.endedAt then
		c.endedAt = os.clock()
	end
end
local function mobOf(inst)
	local mobs = workspace:FindFirstChild('Mobs')
	while inst and mobs and inst.Parent ~= mobs do
		inst = inst.Parent
	end
	return inst
end
for skill, tag in pairs(TAG) do
	track(CS:GetInstanceAddedSignal(tag):Connect(function(inst)
		local m = mobOf(inst)
		if m then
			onFrozen(m, skill)
		end
	end))
	track(CS:GetInstanceRemovedSignal(tag):Connect(function(inst)
		local m = mobOf(inst)
		if m then
			onThawed(m, skill)
		end
	end))
end

-- the mob I'm fighting
local function mobPos(m)
	local p = m.PrimaryPart or m:FindFirstChild('HumanoidRootPart') or m:FindFirstChildWhichIsA('BasePart', true)
	return p and p.Position, p
end
local function healthOf(m)
	local e = m:FindFirstChild('Entity')
	return e and e:FindFirstChild('Health')
end
-- Hit-based mobs (Spooky Dungeon etc.): Health stays full, Entity.HitLives counts hits left.
local function hitLivesOf(m)
	local e = m:FindFirstChild('Entity')
	local hl = e and e:FindFirstChild('HitLives')
	if hl and hl:IsA('IntConstrainedValue') and (tonumber(hl.MaxValue) or 0) > 0 then
		return hl
	end
	return nil
end
local current
local myLast = setmetatable({}, { __mode = 'k' }) -- mob -> { value, at }
local radius = setmetatable({}, { __mode = 'k' }) -- mob -> { half width, at }
local function radiusOf(m, now)
	local rec = radius[m]
	if not rec or now - rec.at > 5 then
		local ok, size = pcall(m.GetExtentsSize, m)
		rec = { r = ok and math.min(math.max(size.X, size.Z) / 2, 40) or 0, at = now }
		radius[m] = rec
	end
	return rec.r
end
local function liveMob(m)
	local h = healthOf(m)
	if not h or h.Value <= 0 or m:GetAttribute('Died') == true then
		return nil
	end
	local hl = hitLivesOf(m)
	if hl and hl.Value <= 0 then
		return nil
	end
	return h
end
local function pickMob(root)
	local mobs = workspace:FindFirstChild('Mobs')
	if not mobs then
		return nil
	end
	local now = os.clock()
	local boss, dBoss, bestHit, scoreHit, currentScore, bestAny, dAny
	for _, m in ipairs(mobs:GetChildren()) do
		local h = liveMob(m)
		local pos = h and mobPos(m)
		if pos then
			-- distance to its body, so a big mob you stand next to is not "far"
			local d = math.max(0, (pos - root.Position).Magnitude - radiusOf(m, now))
			local isBoss = CS:HasTag(m, 'Boss')
			if isBoss and d < 400 and (not dBoss or d < dBoss) then
				boss, dBoss = m, d
			end
			local mine = h:FindFirstChild(LP.Name)
			if mine then
				local rec = myLast[m]
				local v = tonumber(mine.Value) or 0
				if not rec then
					rec = { value = v, at = now }
					myLast[m] = rec
				elseif v > rec.value then
					rec.value, rec.at = v, now
				end
				if d < 400 and now - rec.at < 2.5 then
					local score = d - (isBoss and 1000 or 0)
					if m == current then
						currentScore = score
					end
					if not scoreHit or score < scoreHit then
						bestHit, scoreHit = m, score
					end
				end
			end
			if d < 120 and (not dAny or d < dAny) then
				bestAny, dAny = m, d
			end
		end
	end
	if bestHit then
		-- hitting several at once: do not hop between them unless one is clearly closer
		if currentScore and currentScore - scoreHit < 10 then
			return current
		end
		return bestHit
	end
	if current and current.Parent == mobs and liveMob(current) then
		local rec, pos = myLast[current], mobPos(current)
		if rec and now - rec.at < 10 and pos and (pos - root.Position).Magnitude < 200 then
			return current
		end
	end
	return boss or bestAny
end

local function short(n)
	n = tonumber(n) or 0
	if n >= 1e9 then
		return ('%.2fB'):format(n / 1e9)
	elseif n >= 1e6 then
		return ('%.2fM'):format(n / 1e6)
	elseif n >= 1e3 then
		return ('%.1fK'):format(n / 1e3)
	end
	return tostring(math.floor(n))
end

-- panel (on the screen, not a billboard, so it can stay in view)
local gui = Instance.new('ScreenGui')
gui.Name = 'SB2FreezeTimers'
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 40
gui.Enabled = false
local W, H = 240, 110
local frame = Instance.new('Frame')
frame.Size = UDim2.fromOffset(W, H)
frame.BorderSizePixel = 0
frame.BackgroundColor3 = Color3.fromRGB(12, 14, 20)
frame.BackgroundTransparency = 0.3
frame.Parent = gui
Instance.new('UICorner', frame).CornerRadius = UDim.new(0, 6)
local pad = Instance.new('UIPadding', frame)
pad.PaddingLeft, pad.PaddingRight, pad.PaddingTop = UDim.new(0, 6), UDim.new(0, 6), UDim.new(0, 3)
local list = Instance.new('UIListLayout', frame)
list.SortOrder = Enum.SortOrder.LayoutOrder
local function row(order, size)
	local t = Instance.new('TextLabel')
	t.LayoutOrder = order
	t.Size = UDim2.new(1, 0, 0, size + 4)
	t.BackgroundTransparency = 1
	t.Font = Enum.Font.GothamBold
	t.TextSize = size
	t.TextXAlignment = Enum.TextXAlignment.Left
	t.TextColor3 = Color3.new(1, 1, 1)
	t.TextStrokeTransparency = 0.4
	t.RichText = true
	t.Text = ''
	t.Parent = frame
	return t
end
local nameRow = row(1, 13)
local hpRow = row(2, 15)
local freezeRow = row(3, 15)
local cdRow = row(4, 14)
local skillRow = row(5, 13)
pcall(function()
	gui.Parent = (gethui and gethui()) or game:GetService('CoreGui')
end)
if not gui.Parent then
	gui.Parent = LP:WaitForChild('PlayerGui')
end

local ICE = Color3.fromRGB(120, 210, 255)
local OK = Color3.fromRGB(110, 235, 120)
local GREY = Color3.fromRGB(170, 170, 180)
local BAD = Color3.fromRGB(255, 90, 90)

local function mobCd(i, skill, now)
	local untilAt = i and i.cd[skill]
	local left = untilAt and untilAt - now or 0
	if left > 0.05 then
		return ('<font color="#FFAA46">%s CD %ds</font>'):format(SHORT[skill], math.ceil(left))
	end
	return ('<font color="#6EEB78">%s ready</font>'):format(SHORT[skill])
end
local function myText(skill, now)
	local left = (myCd[skill] or 0) - now
	if left > 0.05 then
		return ('%s %ds'):format(SHORT[skill], math.ceil(left))
	end
	return SHORT[skill] .. ' ready'
end

local UserInputService = game:GetService('UserInputService')
local POS_FILE = 'PlayerTools/mobpanel_pos_' .. LP.Name:lower() .. '.txt'
local spot -- where you dragged it (Vector2), nil = right side, a bit above the middle
pcall(function()
	local x, y = readfile(POS_FILE):match('^(%-?%d+),(%-?%d+)')
	spot = Vector2.new(tonumber(x), tonumber(y))
end)
local function above()
	return G.SB2FreezeTimersPlace == 'above'
end
local function place()
	if above() then
		return
	end
	local view = gui.AbsoluteSize
	if view.X < 50 then
		view = workspace.CurrentCamera.ViewportSize
	end
	local at = spot or Vector2.new(view.X - W - 16, view.Y * 0.36)
	local x, y = math.clamp(at.X, 0, math.max(0, view.X - W)), at.Y
	-- the party list (PartyLook.lua) in the top right pushes it down while it is there
	local bottom = G.SB2PartyBottom or 0
	if bottom > 0 and x + W > view.X - 236 then
		y = math.max(y, bottom + game:GetService('GuiService'):GetGuiInset().Y + 6)
	end
	frame.Position = UDim2.fromOffset(x, math.clamp(y, 0, math.max(0, view.Y - H)))
end
place()
track(gui:GetPropertyChangedSignal('AbsoluteSize'):Connect(place))
local drag
track(frame.InputBegan:Connect(function(input)
	if not above() and (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) then
		drag = { from = input.Position, x = frame.Position.X.Offset, y = frame.Position.Y.Offset }
	end
end))
track(UserInputService.InputChanged:Connect(function(input)
	if drag and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
		local d = input.Position - drag.from
		spot = Vector2.new(drag.x + d.X, drag.y + d.Y)
		place()
	end
end))
track(UserInputService.InputEnded:Connect(function(input)
	if drag and (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) then
		drag = nil
		if spot then
			spot = Vector2.new(math.max(0, frame.Position.X.Offset), math.max(0, spot.Y))
			pcall(writefile, POS_FILE, ('%d,%d'):format(spot.X, spot.Y))
		end
	end
end))

-- runs after the camera has moved, so the panel does not trail behind the mob
local STEP = 'SB2FreezeTimersPlace'
local wasAbove, shownFor
pcall(RunService.UnbindFromRenderStep, RunService, STEP)
RunService:BindToRenderStep(STEP, Enum.RenderPriority.Camera.Value + 1, function()
	if not alive then
		return
	end
	local isAbove = above()
	if isAbove ~= wasAbove then
		wasAbove, shownFor, drag = isAbove, nil, nil
		frame.Active = not isAbove -- over the mob it must not catch your clicks
		place()
	end
	local cam = workspace.CurrentCamera
	if not isAbove or not gui.Enabled or not cam or not current or not current.Parent then
		return
	end
	local pos = mobPos(current)
	if not pos then
		return
	end
	local view = cam.ViewportSize
	local p = cam:WorldToViewportPoint(pos + Vector3.new(0, 4, 0))
	local x, y = p.X, p.Y
	if p.Z <= 0 then
		-- behind you: the projection is mirrored; park it on the edge it is nearest to
		x, y = x < view.X / 2 and view.X or 0, view.Y / 2
	end
	x = math.clamp(x - W / 2, 8, math.max(8, view.X - W - 8))
	y = math.clamp(y - H / 2, 44, math.max(44, view.Y - H - 90))
	-- glide to a new mob, stick to the same one
	local to = Vector2.new(x, y)
	local here = Vector2.new(frame.Position.X.Offset, frame.Position.Y.Offset)
	if shownFor ~= current then
		here = here:Lerp(to, 0.3)
		if (here - to).Magnitude < 6 then
			shownFor = current
		end
	else
		here = to
	end
	frame.Position = UDim2.fromOffset(here.X, here.Y)
end)

-- keep one mob's timers right; returns them, and which skill holds it frozen for how long
local function watch(mob, part, now)
	local i = infoOf(mob)
	local frozenBy, frozenLeft = nil, -1
	for skill, tag in pairs(TAG) do
		local tagged = CS:HasTag(mob, tag) or (part and CS:HasTag(part, tag))
		local c = i.cur[skill]
		if tagged and not (c and not c.endedAt) then
			onFrozen(mob, skill) -- frozen before we started watching, or the signal was missed
			c = i.cur[skill]
		elseif not tagged and c and not c.endedAt and now > c.start + 2.5 then
			c.endedAt = now
		end
		if tagged then
			local left = math.max(0, (c.landed or c.start) + HOLD[skill] - now)
			if left > frozenLeft then
				frozenBy, frozenLeft = skill, left
			end
		end
		-- game's own cooldown flag: trust it when it's gone; when it's there but we have no timer, start one
		local flag = mob:GetAttribute(CD_ATTR[skill]) == true
		if not flag and i.cd[skill] and now < i.cd[skill] and now > (c and c.start or 0) + 3 then
			i.cd[skill] = now
		elseif flag and not (i.cd[skill] and now < i.cd[skill]) then
			i.cd[skill] = now + FREEZE_CD
		end
	end
	return i, frozenBy, frozenLeft
end
local function castMissed(i, now) -- my last WB / EF hit nothing
	local skill = lastCast.mine and lastCast.skill
	if skill and now - lastCast.at > 3 and now - lastCast.at < 6 and not (i.cur[skill] and i.cur[skill].start >= lastCast.at - 0.5) then
		return SHORT[skill]
	end
end
-- the game marks mobs that can never be frozen (Terror Incarnatus); should a skill land anyway, it counts as working
local function never(mob, i, skill)
	return mob:GetAttribute('FrozenImmune') == true and not i.cur[skill]
end
-- for the boss bars: everything about one mob
G.SB2FreezeState = function(mob)
	local now = os.clock()
	local _, part = mobPos(mob)
	local i = watch(mob, part, now)
	local never = { WB = never(mob, i, WB), EF = never(mob, i, EF) }
	local missed = mob == current and castMissed(i, now) or nil
	local ice = {} -- each skill's own freeze, while it holds: seconds left
	for skill, tag in pairs(TAG) do
		local c = i.cur[skill]
		if c and not c.endedAt and (CS:HasTag(mob, tag) or (part and CS:HasTag(part, tag))) then
			ice[SHORT[skill]] = math.max(0, (c.landed or c.start) + HOLD[skill] - now)
		end
	end
	return {
		never = never, ice = ice,
		WB = math.max(0, (i.cd[WB] or 0) - now), EF = math.max(0, (i.cd[EF] or 0) - now), cooldown = FREEZE_CD,
		hold = HOLD[WB],
		immune = mob:GetAttribute('SystemFrozen') == true and not (never.WB and never.EF),
		missed = missed and not never[missed] and missed or nil,
	}
end

local picked, pickedAt = nil, 0
track(RunService.Heartbeat:Connect(function()
	if not alive then
		return
	end
	local char = LP.Character
	local root = char and char:FindFirstChild('HumanoidRootPart')
	-- going through every mob each frame cost 2 ms with 107 of them (F11); 8 times a second is plenty
	local pickNow = os.clock()
	if not root or pickNow - pickedAt >= 0.12 or (picked and not picked.Parent) then
		pickedAt, picked = pickNow, root and pickMob(root) or nil
	end
	local mob = picked
	if mob and not healthOf(mob) then
		mob, picked = nil, nil
	end
	if not mob then
		gui.Enabled = false
		current = nil
		return
	end
	local _, part = mobPos(mob)
	current = mob
	if not drag then
		place()
	end
	local look = G.SB2BossLook
	local onBar = type(look) == 'table' and look.on and type(look.mobs) == 'table' and look.mobs[mob] -- its bar shows it all
	gui.Enabled = G.SB2FreezeTimersOn ~= false and not onBar
	local h = healthOf(mob)
	local now = os.clock()
	nameRow.Text = mob.Name
	nameRow.TextColor3 = GREY
	local hl = hitLivesOf(mob)
	if hl then
		hpRow.Text = ('HITS %d / %d  (%.0f%%)'):format(hl.Value, hl.MaxValue, hl.Value / hl.MaxValue * 100)
	else
		hpRow.Text = ('HP %s / %s  (%.1f%%)'):format(short(h.Value), short(h.MaxValue), h.MaxValue > 0 and h.Value / h.MaxValue * 100 or 0)
	end

	local i, frozenBy, frozenLeft = watch(mob, part, now)
	local missed = castMissed(i, now)

	local neverWB, neverEF = never(mob, i, WB), never(mob, i, EF)
	if neverWB and neverEF then
		freezeRow.Text = 'Can\'t be frozen'
		freezeRow.TextColor3 = GREY
	elseif mob:GetAttribute('SystemFrozen') == true then
		freezeRow.Text = 'IMMUNE (boss phase)'
		freezeRow.TextColor3 = GREY
	elseif frozenBy then
		freezeRow.Text = ('FROZEN %.1fs (%s)'):format(frozenLeft, SHORT[frozenBy])
		freezeRow.TextColor3 = ICE
	elseif missed then
		freezeRow.Text = ('your %s did NOT freeze it'):format(missed)
		freezeRow.TextColor3 = BAD
	elseif (function()
		for _, c in pairs(i.cur) do
			if c.endedAt and now - c.endedAt < 3 then
				return true
			end
		end
	end)() then
		freezeRow.Text = 'UNFROZEN'
		freezeRow.TextColor3 = OK
	else
		freezeRow.Text = 'Not frozen'
		freezeRow.TextColor3 = OK
	end
	cdRow.Text = neverWB and neverEF and '' or mobCd(i, WB, now) .. '    ' .. mobCd(i, EF, now)
	-- each skill's freeze timer (8s WB, 8s EF from when it landed)
	local function freezeTimer(skill)
		local c = i.cur[skill]
		local left = c and c.landed and (c.landed + HOLD[skill] - now) or 0
		if left > 0 then
			return ('<font color="#78D2FF">%s %.1fs</font>'):format(SHORT[skill], left)
		end
		return ('<font color="#AAAAB4">%s -</font>'):format(SHORT[skill])
	end
	skillRow.Text = neverWB and neverEF and '' or ('Freeze: %s   %s'):format(freezeTimer(WB), freezeTimer(EF))
	skillRow.TextColor3 = GREY
end))

-- for checks: which mob the panel is on
G.SB2FreezeTimersMob = function()
	return current, frame, myLast
end

G.SB2FreezeTimersUnload = function()
	alive = false
	for _, c in ipairs(conns) do
		pcall(function()
			c:Disconnect()
		end)
	end
	pcall(RunService.UnbindFromRenderStep, RunService, STEP)
	pcall(function()
		gui:Destroy()
	end)
	G.SB2FreezeTimersUnload = nil
	G.SB2FreezeState = nil
end

print('[FreezeTimers] loaded ' .. BUILD)
