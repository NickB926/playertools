--[[
	FreezeTimers: a panel above the mob you're fighting with
	  - its HP (current / max, and %)
	  - FROZEN countdown while it's frozen (Water Blast 7s via the OceanSickness tag,
	    Everfrost Strike 10s via the Frozen tag)
	  - its freeze cooldowns, one per skill: each WB / EF that freezes the mob starts that
	    skill's own 30s timer from the moment of use (anyone's cast; it's global on the mob)
	  - IMMUNE while the game holds a boss frozen for its phase change (SystemFrozen)
	  - a freeze timer per skill: WB 8s, EF 8s from when the freeze lands
	The mob you're fighting = the nearest boss within 400 studs (Boss tag, e.g. Kraken), else the
	biggest mob you've hit in the last 4s, else the one the panel is already on, else the
	nearest mob within 120 studs.
]]
local BUILD = 'freeze-timers-v4'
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
local hitLast = setmetatable({}, { __mode = 'k' }) -- hit mob -> { value, at }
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
	local boss, dBoss, bestHit, hpHit, bestAny, dAny
	for _, m in ipairs(mobs:GetChildren()) do
		local h = liveMob(m)
		local pos = h and mobPos(m)
		if pos then
			local d = (pos - root.Position).Magnitude
			if CS:HasTag(m, 'Boss') and d < 400 and (not dBoss or d < dBoss) then
				boss, dBoss = m, d
			end
			local mine = h:FindFirstChild(LP.Name)
			local hl = not mine and hitLivesOf(m)
			if hl then
				-- no per-player damage record on hit mobs: a drop in hits left counts as "being fought"
				local rec = hitLast[m]
				local v = tonumber(hl.Value) or 0
				if not rec then
					rec = { value = v, at = -math.huge }
					hitLast[m] = rec
				elseif v < rec.value then
					rec.value, rec.at = v, now
				end
				if d < 400 and now - rec.at < 4 and (not hpHit or hl.MaxValue > hpHit) then
					bestHit, hpHit = m, hl.MaxValue
				end
			end
			if mine then
				local rec = myLast[m]
				local v = tonumber(mine.Value) or 0
				if not rec then
					rec = { value = v, at = now }
					myLast[m] = rec
				elseif v > rec.value then
					rec.value, rec.at = v, now
				end
				if d < 400 and now - rec.at < 4 and (not hpHit or h.MaxValue > hpHit) then
					bestHit, hpHit = m, h.MaxValue
				end
			end
			if d < 120 and (not dAny or d < dAny) then
				bestAny, dAny = m, d
			end
		end
	end
	if boss then
		return boss
	end
	if bestHit then
		return bestHit
	end
	if current and current.Parent == mobs and liveMob(current) then
		local pos = mobPos(current)
		if pos and (pos - root.Position).Magnitude < 200 then
			return current
		end
	end
	return bestAny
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

-- billboard
local gui = Instance.new('BillboardGui')
gui.Name = 'SB2FreezeTimers'
gui.Size = UDim2.fromOffset(240, 110)
gui.StudsOffsetWorldSpace = Vector3.new(0, 4, 0)
gui.AlwaysOnTop = true
gui.LightInfluence = 0
gui.MaxDistance = 1000
gui.Enabled = false
local frame = Instance.new('Frame')
frame.Size = UDim2.fromScale(1, 1)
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

track(RunService.Heartbeat:Connect(function()
	if not alive then
		return
	end
	local char = LP.Character
	local root = char and char:FindFirstChild('HumanoidRootPart')
	local mob = root and pickMob(root)
	if not mob then
		gui.Enabled = false
		current = nil
		return
	end
	local _, part = mobPos(mob)
	if current ~= mob or gui.Adornee ~= part then
		current = mob
		gui.Adornee = part
	end
	gui.Enabled = G.SB2FreezeTimersOn ~= false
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

	if mob:GetAttribute('SystemFrozen') == true then
		freezeRow.Text = 'IMMUNE (boss phase)'
		freezeRow.TextColor3 = GREY
	elseif frozenBy then
		freezeRow.Text = ('FROZEN %.1fs (%s)'):format(frozenLeft, SHORT[frozenBy])
		freezeRow.TextColor3 = ICE
	elseif lastCast.mine and lastCast.skill and now - lastCast.at > 3 and now - lastCast.at < 6
		and not (i.cur[lastCast.skill] and i.cur[lastCast.skill].start >= lastCast.at - 0.5) then
		freezeRow.Text = ('your %s did NOT freeze it'):format(SHORT[lastCast.skill])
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
	cdRow.Text = mobCd(i, WB, now) .. '    ' .. mobCd(i, EF, now)
	-- each skill's freeze timer (8s WB, 8s EF from when it landed)
	local function freezeTimer(skill)
		local c = i.cur[skill]
		local left = c and c.landed and (c.landed + HOLD[skill] - now) or 0
		if left > 0 then
			return ('<font color="#78D2FF">%s %.1fs</font>'):format(SHORT[skill], left)
		end
		return ('<font color="#AAAAB4">%s -</font>'):format(SHORT[skill])
	end
	skillRow.Text = ('Freeze: %s   %s'):format(freezeTimer(WB), freezeTimer(EF))
	skillRow.TextColor3 = GREY
end))

G.SB2FreezeTimersUnload = function()
	alive = false
	for _, c in ipairs(conns) do
		pcall(function()
			c:Disconnect()
		end)
	end
	pcall(function()
		gui:Destroy()
	end)
	G.SB2FreezeTimersUnload = nil
end

print('[FreezeTimers] loaded ' .. BUILD)
