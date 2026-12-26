--[[
	HitCounter.lua: small on-screen counter for YOUR hits: hits per second, DPS, total hits.
	Hits  = the server's "Combat Hit" messages with you as the attacker (landed hits only).
	DPS   = the game's own tally of your damage on each mob (mob.Entity.Health.<your name>).
	Mobs that die by number of hits (HitLives) tally lives instead, shown as "Lives/s".
	XP    = the mob's own XP (mob.Entity.Exp) each time a mob you damaged dies, so it also counts at max
	        level, where your real Exp stands still. Per hour = over the last 10 minutes.
	Drag it anywhere; the spot is remembered. Click Reset to zero the totals.
	  getgenv().SB2HitCounter.set(true/false)
]]
local G = getgenv()
if type(G.SB2HitCounter) == 'table' and type(G.SB2HitCounter.unload) == 'function' then
	pcall(G.SB2HitCounter.unload)
end
local Players = game:GetService('Players')
local ReplicatedStorage = game:GetService('ReplicatedStorage')
local UserInputService = game:GetService('UserInputService')
local LP = Players.LocalPlayer
local WINDOW = 3 -- seconds DPS and Lives/s are averaged over
-- Hits/s: the server pauses for ~0.3 s every ~1.2 s, so a 3 s average jumped around and Best kept its spikes.
local HIT_WINDOW = 10 -- seconds of hits it is timed over
local HIT_BREAK = 2.5 -- no hit for this long: the fight is over, start fresh
local BEST_AFTER = 5 -- Best only counts stretches at least this long
local POS_FILE = 'PlayerTools/hitcounter_pos_' .. LP.Name:lower() .. '.txt'

local S = { on = false, version = 'hit-counter-v5-timed', kills = 0, xp = 0, lastXp = 0, xph = 0, hits = 0, damage = 0, lives = 0, bestDps = 0, bestHits = 0, hps = 0, dps = 0, lps = 0 }
G.SB2HitCounter = S
local conns, mobConns, gui, labels, gen = {}, {}, nil, {}, 0
local hitLog, dmgLog, lifeLog = {}, {}, {}
local XP_WINDOW = 600
local xpLog, xpStart = {}, nil

local function short(n)
	if n >= 1e12 then
		return ('%.2fT'):format(n / 1e12)
	elseif n >= 1e9 then
		return ('%.2fB'):format(n / 1e9)
	elseif n >= 1e6 then
		return ('%.2fM'):format(n / 1e6)
	elseif n >= 1e4 then
		return ('%.1fK'):format(n / 1e3)
	end
	return ('%d'):format(n + 0.5)
end
-- sum of the last WINDOW seconds, per second
local function rate(log, now)
	while log[1] and now - log[1][1] > WINDOW do
		table.remove(log, 1)
	end
	local sum = 0
	for _, e in ipairs(log) do
		sum += e[2]
	end
	return sum / WINDOW
end
-- Hits per second, timed from the first hit to the last one instead of counted per fixed window.
-- Returns the rate and how many seconds it covers.
local function hitRate(now)
	local last = hitLog[#hitLog]
	if not last or now - last[1] > HIT_BREAK then
		table.clear(hitLog)
		return 0, 0
	end
	while last[1] - hitLog[1][1] > HIT_WINDOW do
		table.remove(hitLog, 1)
	end
	local first = hitLog[1][1]
	local span = last[1] - first
	if span < 0.5 then
		return 0, span
	end
	local n = 0
	for _, e in ipairs(hitLog) do
		if e[1] - first > 0.02 then -- several mobs hit in the same instant all start the clock
			n += 1
		end
	end
	return n / span, span
end
-- XP per hour over the last 10 minutes (or since the first gain, at least 30 s, so one kill can't read as millions)
local function xpPerHour(now)
	while xpLog[1] and now - xpLog[1][1] > XP_WINDOW do
		table.remove(xpLog, 1)
	end
	if not xpStart or not xpLog[1] then
		return 0
	end
	local sum = 0
	for _, e in ipairs(xpLog) do
		sum += e[2]
	end
	return sum / math.clamp(now - xpStart, 30, XP_WINDOW) * 3600
end
local function addKill(gain)
	local now = os.clock()
	xpStart = xpStart or now
	S.kills += 1
	S.xp += gain
	if gain > 0 then
		S.lastXp = gain
	end
	xpLog[#xpLog + 1] = { now, gain }
end
local function dropMob(mob)
	for _, c in ipairs(mobConns[mob] or {}) do
		c:Disconnect()
	end
	mobConns[mob] = nil
end
local function watchMob(mob)
	if mobConns[mob] or not mob:IsA('Model') then
		return
	end
	local list = {}
	mobConns[mob] = list
	local seenAt = os.clock()
	task.spawn(function()
		local ent = mob:WaitForChild('Entity', 5)
		local hp = ent and ent:WaitForChild('Health', 5)
		if not hp or mobConns[mob] ~= list then
			return
		end
		-- a mob you damaged died: add its XP once (the killing blow can be tallied a moment late)
		local counted = false
		local function died()
			if counted or not (hp.Value <= 0 or mob:GetAttribute('Died')) then
				return
			end
			counted = true
			local my, expVal = gen, ent:FindFirstChild('Exp')
			local worth = expVal and tonumber(expVal.Value) or 0
			task.delay(0.6, function()
				local mine = hp:FindFirstChild(LP.Name)
				if gen == my and mine and mine.Value > 0 then
					addKill(worth)
				end
			end)
		end
		local alive = hp.Value > 0 and not mob:GetAttribute('Died')
		if alive then
			list[#list + 1] = hp:GetPropertyChangedSignal('Value'):Connect(died)
			list[#list + 1] = mob:GetAttributeChangedSignal('Died'):Connect(died)
		end
		local function tally(v, fresh)
			local last = fresh and 0 or v.Value
			local function changed()
				local gain = v.Value - last
				last = v.Value
				if gain <= 0 then
					return
				end
				local at, my = os.clock(), gen
				local function put()
					if gen ~= my then
						return
					end
					local isLives = ent:FindFirstChild('HitLives') ~= nil
					local log = isLives and lifeLog or dmgLog
					log[#log + 1] = { at, gain }
					if isLives then
						S.lives += gain
					else
						S.damage += gain
					end
				end
				-- HitLives shows up a moment after a mob spawns: wait before calling it damage
				if ent:FindFirstChild('HitLives') or at - seenAt > 1.2 then
					put()
				else
					task.delay(0.8, put)
				end
			end
			list[#list + 1] = v:GetPropertyChangedSignal('Value'):Connect(changed)
			changed()
		end
		list[#list + 1] = hp.ChildAdded:Connect(function(v)
			if v.Name == LP.Name and v:IsA('ValueBase') then
				tally(v, true)
			end
		end)
		local mine = hp:FindFirstChild(LP.Name)
		if mine and mine:IsA('ValueBase') then
			tally(mine, false)
		end
	end)
end

local function build()
	gui = Instance.new('ScreenGui')
	gui.Name = 'SB2HitCounter'
	S.gui = gui -- SaoMenu hides it while the menu is open
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 50
	local box = Instance.new('Frame')
	box.Size = UDim2.fromOffset(190, 134)
	box.Position = UDim2.new(0, 16, 0.42, 0)
	box.BackgroundColor3 = Color3.fromRGB(16, 16, 20)
	box.BackgroundTransparency = 0.25
	box.BorderSizePixel = 0
	box.Active = true
	box.Parent = gui
	Instance.new('UICorner', box).CornerRadius = UDim.new(0, 6)
	pcall(function()
		local x, y = readfile(POS_FILE):match('^(%-?%d+),(%-?%d+)')
		local view = workspace.CurrentCamera.ViewportSize
		box.Position = UDim2.fromOffset(math.clamp(tonumber(x), 0, math.max(0, view.X - 190)), math.clamp(tonumber(y), 0, math.max(0, view.Y - 134)))
	end)
	local function text(y, size, color, align, w)
		local t = Instance.new('TextLabel')
		t.BackgroundTransparency = 1
		t.Position = UDim2.fromOffset(10, y)
		t.Size = UDim2.fromOffset(w or 172, size + 4)
		t.Font = Enum.Font.GothamMedium
		t.TextSize = size
		t.TextColor3 = color
		t.TextXAlignment = align or Enum.TextXAlignment.Left
		t.Parent = box
		return t
	end
	local white, dim = Color3.fromRGB(240, 240, 240), Color3.fromRGB(165, 165, 175)
	labels.hps = text(6, 17, white)
	labels.dps = text(28, 17, Color3.fromRGB(255, 110, 100))
	labels.total = text(53, 12, dim)
	labels.best = text(71, 12, dim)
	labels.xp = text(92, 13, Color3.fromRGB(130, 220, 140))
	labels.xpLast = text(111, 12, dim)
	local reset = Instance.new('TextButton')
	reset.BackgroundTransparency = 1
	reset.Position = UDim2.new(1, -46, 0, 51)
	reset.Size = UDim2.fromOffset(40, 18)
	reset.Font = Enum.Font.GothamMedium
	reset.TextSize = 11
	reset.TextColor3 = Color3.fromRGB(120, 170, 255)
	reset.Text = 'Reset'
	reset.Parent = box
	conns[#conns + 1] = reset.MouseButton1Click:Connect(function()
		S.reset()
	end)
	local from, start
	conns[#conns + 1] = box.InputBegan:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
			from, start = i.Position, box.AbsolutePosition + game:GetService('GuiService'):GetGuiInset()
		end
	end)
	conns[#conns + 1] = UserInputService.InputChanged:Connect(function(i)
		if from and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
			box.Position = UDim2.fromOffset(start.X + i.Position.X - from.X, start.Y + i.Position.Y - from.Y)
		end
	end)
	conns[#conns + 1] = UserInputService.InputEnded:Connect(function(i)
		if from and (i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch) then
			from = nil
			pcall(writefile, POS_FILE, ('%d,%d'):format(box.Position.X.Offset, box.Position.Y.Offset))
		end
	end)
	gui.Parent = (gethui and gethui()) or game:GetService('CoreGui')
end

function S.reset()
	S.hits, S.damage, S.lives, S.bestDps, S.bestHits = 0, 0, 0, 0, 0
	hitLog, dmgLog, lifeLog = {}, {}, {}
	S.xp, S.lastXp, S.xph, S.kills, xpLog, xpStart = 0, 0, 0, 0, {}, nil
end
local function refresh()
	local now = os.clock()
	S.dps, S.lps = rate(dmgLog, now), rate(lifeLog, now)
	S.hps, S.hpsOver = hitRate(now)
	if S.hpsOver >= BEST_AFTER then
		S.bestHits = math.max(S.bestHits, S.hps)
	end
	S.bestDps = math.max(S.bestDps, S.dps)
	labels.hps.Text = ('Hits/s  %.2f'):format(S.hps)
	if S.lps > S.dps then
		labels.dps.Text = ('Lives/s  %.1f'):format(S.lps)
	else
		labels.dps.Text = 'DPS  ' .. short(S.dps)
	end
	labels.total.Text = ('Hits  %s'):format(short(S.hits))
	labels.best.Text = ('Best  %.2f/s  |  %s DPS'):format(S.bestHits, short(S.bestDps))
	S.xph = xpPerHour(now)
	labels.xp.Text = ('XP  %s  |  %s/hr'):format(short(S.xp), short(S.xph))
	labels.xpLast.Text = ('Kills  %s  |  last +%s'):format(short(S.kills), short(S.lastXp))
end

function S.set(on)
	gen += 1
	S.on = on == true
	for _, c in ipairs(conns) do
		c:Disconnect()
	end
	conns = {}
	for mob in pairs(table.clone(mobConns)) do
		dropMob(mob)
	end
	if gui then
		gui:Destroy()
		gui = nil
	end
	if not S.on then
		return
	end
	local my = gen
	build()
	refresh()
	conns[#conns + 1] = ReplicatedStorage:WaitForChild('Event').OnClientEvent:Connect(function(kind, data)
		if kind ~= 'Graphics' or type(data) ~= 'table' or data[1] ~= 'Combat Hit' or type(data[2]) ~= 'table' then
			return
		end
		local a = data[2].EntityA
		if (typeof(a) == 'Instance' and a.Name or tostring(a)) == LP.Name then
			S.hits += 1
			hitLog[#hitLog + 1] = { os.clock(), 1 }
		end
	end)
	task.spawn(function()
		local mobs = workspace:WaitForChild('Mobs', 60)
		if not mobs or gen ~= my then
			return
		end
		conns[#conns + 1] = mobs.ChildAdded:Connect(watchMob)
		conns[#conns + 1] = mobs.ChildRemoved:Connect(function(m)
			task.delay(1, dropMob, m) -- the killing blow can be tallied a moment later
		end)
		for _, m in ipairs(mobs:GetChildren()) do
			watchMob(m)
		end
	end)
	task.spawn(function()
		while S.on and gen == my do
			pcall(refresh)
			task.wait(0.25)
		end
	end)
end
function S.unload()
	S.set(false)
end
return S
