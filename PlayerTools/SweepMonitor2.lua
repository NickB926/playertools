-- Sweeping Strike monitor v2: exact counters for the effect objects, per cast path.
-- getgenv().SB2SweepMode = 'client' (the game's key-press handler) or 'server' (remote only, like PlayerTools auto skill)
-- getgenv().SB2SweepMaxSecs (default 180). Stop: getgenv().SB2SweepStop = true. Log: PlayerTools/_sweep_monitor2.txt
if game:GetService('Players').LocalPlayer.Name ~= 'NickB926' then return end
local G = getgenv()
G.SB2SweepStop = false
local TOKEN = {}
G.SB2SweepToken = TOKEN
local MODE = G.SB2SweepMode == 'server' and 'server' or 'client'
local MAX_SECS = tonumber(G.SB2SweepMaxSecs) or 180
local SKILL = 'Sweeping Strike'
local LOG = 'PlayerTools/_sweep_monitor2.txt'
local RS = game:GetService('ReplicatedStorage')
local RunService = game:GetService('RunService')
local Stats = game:GetService('Stats')
local lp = game:GetService('Players').LocalPlayer
local function live() return G.SB2SweepToken == TOKEN end
local function log(s) pcall(appendfile, LOG, os.date('%H:%M:%S') .. ' [' .. MODE .. '] ' .. s .. '\n') end

local skills = G.SB2RequiredServices and G.SB2RequiredServices.Skills
local handler = skills and skills.skillHandlers and skills.skillHandlers[SKILL]
if type(handler) ~= 'function' then print('SWEEP2 no handler') return end
local function ready()
	local ok, cd = pcall(skills.GetCooldown, SKILL)
	return not ok or type(cd) ~= 'number' or cd >= 0
end

-- effect objects: the SweepingStrike mesh and the invisible ball hitbox part (both parented to workspace)
local alive = { mesh = 0, ball = 0, light = 0 }
local made = { mesh = 0, ball = 0 }
local life = { mesh = { 0, 0 }, ball = { 0, 0 } }
local oldest = setmetatable({}, { __mode = 'k' })
local conns = {}
local function isBall(c)
	return c:IsA('Part') and c.Name == 'Part' and c.Shape == Enum.PartType.Ball and c.Transparency >= 1
end
conns[#conns + 1] = workspace.ChildAdded:Connect(function(c)
	local kind = c.Name == 'SweepingStrike' and 'mesh' or nil
	if not kind then
		-- the BodyVelocity is parented right after the ball part
		task.defer(function()
			if c.Parent == workspace and isBall(c) and c:FindFirstChildOfClass('BodyVelocity') then
				made.ball += 1
				alive.ball += 1
				oldest[c] = { t = os.clock(), k = 'ball' }
			end
		end)
		return
	end
	made[kind] += 1
	alive[kind] += 1
	oldest[c] = { t = os.clock(), k = kind }
end)
conns[#conns + 1] = workspace.ChildRemoved:Connect(function(c)
	local o = oldest[c]
	if o then
		oldest[c] = nil
		alive[o.k] = math.max(0, alive[o.k] - 1)
		local l = life[o.k]
		l[1] += os.clock() - o.t
		l[2] += 1
	end
end)

-- what the server / game asks the client to draw
local fxCalls = {}
local function wrapDoEffect(mod, tag)
	local ok, M = pcall(require, mod)
	if not ok or type(M) ~= 'table' or type(M.DoEffect) ~= 'function' then return end
	local old = M.DoEffect
	M.DoEffect = function(name, ...)
		if live() then
			local k = tag .. ':' .. tostring(name)
			fxCalls[k] = (fxCalls[k] or 0) + 1
		end
		return old(name, ...)
	end
end
wrapDoEffect(RS.CardinalClient.MainModule.Services.Graphics, 'Graphics')
wrapDoEffect(RS.CardinalClient.MainModule.Services.SkillEffects, 'SkillEffects')

local frames, frameT, worst = 0, 0, 0
conns[#conns + 1] = RunService.Heartbeat:Connect(function(dt)
	frames += 1 frameT += dt if dt > worst then worst = dt end
end)
local renderConns0
local function mem() local ok, v = pcall(function() return Stats:GetTotalMemoryUsageMb() end) return ok and v or -1 end
local function inst() local ok, v = pcall(function() return Stats.InstanceCount end) return ok and v or -1 end
local function oldestAge()
	local a = 0
	for _, o in pairs(oldest) do a = math.max(a, os.clock() - o.t) end
	return a
end

local mem0, inst0 = mem(), inst()
local t0 = os.clock()
local casts, sent = 0, 0
log(('START mem=%.0fMB inst=%d'):format(mem0, inst0))

task.spawn(function()
	while live() and not G.SB2SweepStop do
		task.wait(10)
		if not live() then break end
		local fps = frameT > 0 and frames / frameT or 0
		local fx = {}
		for k, v in pairs(fxCalls) do fx[#fx + 1] = k .. '=' .. v end
		table.sort(fx)
		log(('T+%3ds casts=%d fps=%.0f worst=%.0fms mem=%+.0fMB inst=%+d | alive mesh=%d ball=%d (oldest %.1fs) made mesh=%d ball=%d | fx: %s'):format(
			os.clock() - t0, casts, fps, worst * 1000, mem() - mem0, inst() - inst0, alive.mesh, alive.ball, oldestAge(), made.mesh, made.ball, table.concat(fx, ' ')))
		frames, frameT, worst = 0, 0, 0
		if fps > 0 and fps < 12 then G.SB2SweepStop = true log('stopping: FPS under 12') end
		if mem() - mem0 > 900 then G.SB2SweepStop = true log('stopping: memory +900MB') end
	end
end)

task.spawn(function()
	local busy = false
	while live() and not G.SB2SweepStop and os.clock() - t0 < MAX_SECS do
		local char = lp.Character
		local hrp = char and char:FindFirstChild('HumanoidRootPart')
		local hpf = 1
		pcall(function()
			local h = char.Entity.Health
			hpf = h.Value / h.MaxValue
		end)
		if hpf < 0.35 then
			log(('stopping: HP %.0f%%'):format(hpf * 100))
			G.SB2SweepStop = true
			break
		end
		if hpf < 0.5 then
			task.wait(0.5) -- let HP regen before the next cast
			continue
		end
		if not busy and hrp and ready() then
			busy = true
			casts += 1
			if MODE == 'client' then
				task.spawn(function() pcall(handler) busy = false end)
			else
				local look = hrp.CFrame.LookVector
				local dir = Vector3.new(look.X, 0, look.Z)
				dir = dir.Magnitude > 0.05 and dir.Unit or Vector3.new(0, 0, -1)
				pcall(function() RS.Event:FireServer('Skills', { 'UseSkill', SKILL, { Direction = dir } }) end)
				sent += 1
				task.delay(1.4, function() busy = false end)
			end
			task.wait(1.5)
		else
			task.wait(0.2)
		end
	end
	task.wait(5)
	local function avg(l) return l[2] > 0 and string.format('%.2fs', l[1] / l[2]) or 'n/a' end
	log(('STOP casts=%d mem=%+.0fMB inst=%+d | made mesh=%d ball=%d | still alive mesh=%d ball=%d | avg life mesh=%s ball=%s'):format(
		casts, mem() - mem0, inst() - inst0, made.mesh, made.ball, alive.mesh, alive.ball, avg(life.mesh), avg(life.ball)))
	for _, c in ipairs(conns) do pcall(function() c:Disconnect() end) end
	if live() then G.SB2SweepToken = nil end
	print(('SWEEP2 %s done casts=%d made mesh=%d ball=%d alive mesh=%d ball=%d'):format(MODE, casts, made.mesh, made.ball, alive.mesh, alive.ball))
end)
print('SWEEP2 started mode=' .. MODE .. ' max ' .. MAX_SECS .. 's')
