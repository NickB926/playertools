-- Sweeping Strike lag monitor. Casts the game's own Sweeping Strike handler whenever it is off
-- cooldown and records what every cast leaves behind, plus FPS / memory / instance counts over time.
-- Safe stops: getgenv().SB2SweepStop = true, MAX_SECS, FPS under 12 for 15s, memory +900 MB.
-- Log: PlayerTools/_sweep_monitor.txt
if game:GetService('Players').LocalPlayer.Name ~= 'NickB926' then return end
local G = getgenv()
if G.SB2SweepRunning then print('SWEEP already running') return end
G.SB2SweepRunning = true
G.SB2SweepStop = false
local TOKEN = {}
G.SB2SweepToken = TOKEN

local MAX_SECS = tonumber(G.SB2SweepMaxSecs) or 600
local SKILL = 'Sweeping Strike'
local LOG = 'PlayerTools/_sweep_monitor.txt'
local Players = game:GetService('Players')
local RunService = game:GetService('RunService')
local Stats = game:GetService('Stats')
local lp = Players.LocalPlayer

local lines = {}
local function log(s)
	local line = os.date('%H:%M:%S') .. ' ' .. s
	lines[#lines + 1] = line
	pcall(appendfile, LOG, line .. '\n')
end
pcall(writefile, LOG, '')

local skills = type(G.SB2RequiredServices) == 'table' and G.SB2RequiredServices.Skills
if type(skills) ~= 'table' or type(skills.skillHandlers) ~= 'table' or type(skills.skillHandlers[SKILL]) ~= 'function' then
	print('SWEEP no Sweeping Strike handler (is a 1H sword equipped?)')
	G.SB2SweepRunning = false
	return
end
local handler = skills.skillHandlers[SKILL]
local function cooldown()
	if type(skills.GetCooldown) ~= 'function' then return nil end
	local ok, cd = pcall(skills.GetCooldown, SKILL)
	return ok and tonumber(cd) or nil
end

-- ── what gets created and how long it lives ────────────────────────────────
local castWindowUntil = 0
local castNo = 0
local born = setmetatable({}, { __mode = 'k' })      -- inst -> {t, cast, name}
local aliveByName = {}                               -- name|class -> alive count (cast-born only)
local createdByName = {}                             -- name|class -> total created in cast windows
local removedBy = { janitor = 0, game = 0 }
local lifeSum, lifeN = {}, {}
local allAdded, allRemoved = 0, 0
local perCast = {}
local conns = {}

local function key(d)
	return d.Name .. '|' .. d.ClassName
end
conns[#conns + 1] = workspace.DescendantAdded:Connect(function(d)
	allAdded += 1
	if os.clock() <= castWindowUntil then
		local k = key(d)
		born[d] = { t = os.clock(), cast = castNo, k = k }
		createdByName[k] = (createdByName[k] or 0) + 1
		aliveByName[k] = (aliveByName[k] or 0) + 1
		local pc = perCast[castNo]
		if pc then pc.n += 1 end
	end
end)
conns[#conns + 1] = workspace.DescendantRemoving:Connect(function(d)
	allRemoved += 1
	local b = born[d]
	if b then
		born[d] = nil
		aliveByName[b.k] = math.max(0, (aliveByName[b.k] or 1) - 1)
		local life = os.clock() - b.t
		lifeSum[b.k] = (lifeSum[b.k] or 0) + life
		lifeN[b.k] = (lifeN[b.k] or 0) + 1
		if d:GetAttribute('SB2FxJ') ~= nil then
			removedBy.janitor += 1
		else
			removedBy.game += 1
		end
	end
end)

-- ── frame time ─────────────────────────────────────────────────────────────
local frames, frameT, worstDt = 0, 0, 0
conns[#conns + 1] = RunService.Heartbeat:Connect(function(dt)
	frames += 1
	frameT += dt
	if dt > worstDt then worstDt = dt end
end)

local function mem() local ok, v = pcall(function() return Stats:GetTotalMemoryUsageMb() end) return ok and v or -1 end
local function instCount() local ok, v = pcall(function() return Stats.InstanceCount end) return ok and v or -1 end
local function animTracks()
	local ok, n = pcall(function()
		return #lp.Character.Humanoid.Animator:GetPlayingAnimationTracks()
	end)
	return ok and n or -1
end
local function aliveTotal()
	local n = 0
	for _ in pairs(born) do n += 1 end
	return n
end
local function topAlive(limit)
	local arr = {}
	for k, v in pairs(aliveByName) do if v > 0 then arr[#arr + 1] = { k, v } end end
	table.sort(arr, function(a, b) return a[2] > b[2] end)
	local out = {}
	for i = 1, math.min(limit, #arr) do out[#out + 1] = arr[i][1] .. '=' .. arr[i][2] end
	return table.concat(out, ' ')
end

local mem0, inst0, ws0 = mem(), instCount(), #workspace:GetChildren()
log(('START mem=%.0fMB instances=%d wsChildren=%d gc=%.0fKB'):format(mem0, inst0, ws0, gcinfo()))

local t0 = os.clock()
local lowFpsSince = nil
local stopWhy = 'done'

-- sampler (every 5s)
task.spawn(function()
	while G.SB2SweepRunning and G.SB2SweepToken == TOKEN do
		task.wait(5)
		local fps = frameT > 0 and frames / frameT or 0
		local s = ('T+%3ds casts=%d fps=%.0f worstFrame=%.0fms mem=%.0fMB(+%.0f) inst=%d(+%d) wsChildren=%d alive=%d added=%d removed=%d anims=%d gc=%.0fKB | alive: %s'):format(
			os.clock() - t0, castNo, fps, worstDt * 1000, mem(), mem() - mem0, instCount(), instCount() - inst0,
			#workspace:GetChildren(), aliveTotal(), allAdded, allRemoved, animTracks(), gcinfo(), topAlive(6))
		log(s)
		frames, frameT, worstDt = 0, 0, 0
		if fps > 0 and fps < 12 then
			lowFpsSince = lowFpsSince or os.clock()
			if os.clock() - lowFpsSince > 15 then stopWhy = 'FPS under 12 for 15s' G.SB2SweepStop = true end
		else
			lowFpsSince = nil
		end
		if mem() - mem0 > 900 then stopWhy = 'memory +900MB' G.SB2SweepStop = true end
	end
end)

-- caster
task.spawn(function()
	local busy = false
	while not G.SB2SweepStop and G.SB2SweepToken == TOKEN and os.clock() - t0 < MAX_SECS do
		local cd = cooldown()
		local char = lp.Character
		local hrp = char and char:FindFirstChild('HumanoidRootPart')
		local alive = true
		pcall(function()
			local h = char.Entity.Health
			alive = tonumber(h.Value) == nil or h.Value > 0
		end)
		if not busy and hrp and alive and (cd == nil or cd >= 0) then
			busy = true
			castNo += 1
			perCast[castNo] = { n = 0, at = os.clock() }
			castWindowUntil = os.clock() + 3
			task.spawn(function()
				local ok, err = pcall(handler)
				if not ok then log('cast ' .. castNo .. ' error: ' .. tostring(err)) end
				busy = false
			end)
			if castNo <= 3 or castNo % 10 == 0 then
				task.delay(3.2, function()
					local pc = perCast[castNo]
					log(('cast %d made %d instances in 3s'):format(castNo, pc and pc.n or -1))
				end)
			end
			task.wait(1.5)
		else
			task.wait(0.2)
		end
	end
	if os.clock() - t0 >= MAX_SECS then stopWhy = 'time limit' end
	task.wait(4) -- let the last cast's effects land
	-- summary
	local arr = {}
	for k, n in pairs(createdByName) do arr[#arr + 1] = { k, n } end
	table.sort(arr, function(a, b) return a[2] > b[2] end)
	log(('STOP (%s) casts=%d  mem %+.0fMB  instances %+d  wsChildren %+d'):format(stopWhy, castNo, mem() - mem0, instCount() - inst0, #workspace:GetChildren() - ws0))
	log(('removed: by PlayerTools janitor=%d, by the game=%d, still alive=%d'):format(removedBy.janitor, removedBy.game, aliveTotal()))
	for i = 1, math.min(25, #arr) do
		local k, n = arr[i][1], arr[i][2]
		local avg = lifeN[k] and (lifeSum[k] / lifeN[k]) or nil
		log(('  %-40s created=%d alive=%d avgLife=%s'):format(k, n, aliveByName[k] or 0, avg and string.format('%.1fs', avg) or 'never removed'))
	end
	for _, c in ipairs(conns) do pcall(function() c:Disconnect() end) end
	G.SB2SweepRunning = false
	print('SWEEP STOP (' .. stopWhy .. ') casts=' .. castNo .. ' — see PlayerTools/_sweep_monitor.txt')
end)
print('SWEEP started, max ' .. MAX_SECS .. 's. Stop: getgenv().SB2SweepStop=true')
