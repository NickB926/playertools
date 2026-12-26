--[[
	PlayerTools/PlayerMover.lua  (player-mover-v8-nodrag)

	Sticks you to a WHITELISTED player (the one you picked, or the nearest) and pushes them the way you walk,
	at your own walkspeed. Not a fling: your body stays right against theirs and presses into them.

	Only ever whitelisted players: S.allowed is the menu's whitelist check, asked again every frame, and with
	no check set nobody is allowed. If anyone else is close enough to be bumped, it lets go until they move.

	  getgenv().SB2PlayerMover.set(true/false)
	  getgenv().SB2PlayerMover.around = 4   -- how fast you go around them, 1 slow - 10 fast
	  getgenv().SB2PlayerMover.wait = 3     -- seconds they must stay put before you are brought back
	  getgenv().SB2PlayerMover.pick("username")   -- nil = nearest; also switches while it is on
	  getgenv().SB2PlayerMover.onStop = function(reason) end
]]
local VERSION = 'player-mover-v8-nodrag'
local START_RANGE = 40 -- must be this close to lock on
local LOSE_RANGE = 70 -- they teleported or got away
local BYSTANDER = 7 -- pause when someone not whitelisted is this close to you
local TOUCH = 0.95 -- studs between the two middles; bodies are 1 thick, so this is right against them
local MEAN_IT = 0.35 -- seconds you must hold a new direction before you go around them
local ROUND = 2.1 -- while swinging to another side
local MAX_SPEED = 40 -- faster than this just goes through people
local LEAVE = 6 -- studs/s backing off before going round
local SETTLE = 5 -- studs/s closing in on them after you let go
local MAX_POWER = 45 -- hardest push, studs/s. Walkfling uses 10000; this only slides them
local FALL = 70 -- studs/s down: they went off an edge, don't follow

local G = getgenv()
if type(G.SB2PlayerMover) == 'table' and type(G.SB2PlayerMover.set) == 'function' then
	pcall(G.SB2PlayerMover.set, false)
end
local Players = game:GetService('Players')
local RunService = game:GetService('RunService')
local LP = Players.LocalPlayer

local S = { on = false, version = VERSION, around = 4, wait = 3, choice = nil, target = nil, paused = false, allowed = nil, pushedFor = 0, movedThem = 0 }
G.SB2PlayerMover = S

local conn, st
local ownAntiFling = false

local function bodyOf(plr)
	local char = plr and plr.Character
	local hum = char and char:FindFirstChildOfClass('Humanoid')
	local root = char and char:FindFirstChild('HumanoidRootPart')
	if hum and root and hum.Health > 0 then
		return root, hum
	end
end

local function allowed(plr)
	if plr == LP or type(S.allowed) ~= 'function' then
		return false
	end
	local ok, yes = pcall(S.allowed, plr)
	return ok and yes == true
end

local function nearest(root)
	local best, bestD
	for _, plr in ipairs(Players:GetPlayers()) do
		local r = plr ~= LP and bodyOf(plr)
		local d = r and (r.Position - root.Position).Magnitude
		if d and d <= START_RANGE and (not bestD or d < bestD) and allowed(plr) then
			best, bestD = plr, d
		end
	end
	return best
end

local function bystander(pos)
	for _, plr in ipairs(Players:GetPlayers()) do
		if plr ~= LP and plr ~= S.target then
			local r = bodyOf(plr)
			if r and (r.Position - pos).Magnitude < BYSTANDER and not allowed(plr) then
				return true
			end
		end
	end
	return false
end

local function flat(v)
	v = Vector3.new(v.X, 0, v.Z)
	return v.Magnitude > 0.05 and v.Unit or nil
end

-- One step of the math, no game objects (so it can be tested on its own).
-- We see them late and they see us late: what we see now is their answer to where we stood `loop` seconds ago,
-- so "are we still behind them?" compares them with our OLD spot.
-- pos = where we see them, dir = held direction or nil, speed = your own walkspeed.
-- Returns our spot (flat) and the push velocity.
function S.step(state, pos, dir, dt, loop, speed)
	pos = Vector3.new(pos.X, 0, pos.Z)
	local turnRate = math.clamp(S.around, 1, 10) * 0.5 -- radians/s; 4 = half a circle in about 2 s
	state.t = (state.t or 0) + dt
	local t, h = state.t, state.heading
	state.me = state.me or pos - h * TOUCH
	local trail = state.trail or {}
	state.trail = trail
	trail[#trail + 1] = { t, state.me }
	while #trail > 1 and trail[2][1] <= t - loop do
		table.remove(trail, 1)
	end
	-- how fast they move the way we push, smoothed
	local last = state.seen or pos
	local seen = dt > 0 and (pos - last):Dot(h) / dt or 0
	state.seen = pos
	state.going = (state.going or 0) + (math.clamp(seen, 0, speed * 2) - (state.going or 0)) * math.min(1, dt * 6)
	-- still being pushed? Only once this has been false for a moment are you brought back behind them.
	if state.going > math.max(0.3, speed * 0.15) then
		state.movedAt = t
	end
	-- counted from when you started pressing on them too, so every try gets the full time
	if not dir or state.swing then
		state.pressAt = nil
	else
		state.pressAt = state.pressAt or t
	end
	if dir then
		state.letGo = nil
	else
		state.letGo = state.letGo or t
	end
	local stopped = t - math.max(state.movedAt or -math.huge, state.pressAt or state.letGo or -math.huge) > S.wait

	local turn = dir and math.atan2(h.X * dir.Z - h.Z * dir.X, h:Dot(dir)) or 0
	-- a quick tap the other way doesn't send you round, only holding it
	if not dir or math.abs(turn) <= 0.6 then
		state.turnAt = nil
	elseif not state.swing then
		state.turnAt = state.turnAt or t
		if t - state.turnAt < MEAN_IT then
			return state.me, Vector3.zero
		end
	end
	if dir and math.abs(turn) > 0.6 and not state.swing then
		state.swing, state.spin = turnRate, 0 -- you want to go another way
		-- back off first, but only if they see us behind them. Past them, that would drag them along.
		state.leave = (pos - trail[1][2]):Dot(h) > 0 and h or nil
		state.leaveBy = t + 1
	end
	if not dir then
		state.swing, state.leave, state.back = nil, nil, nil
		if not stopped and (state.me - pos).Magnitude < 4 then
			state.power = nil
			return state.me, Vector3.zero -- you let go: stay where you are for a bit
		end
	end

	-- walking round them to the side we push from. Moves with them, and speeds up and slows down softly.
	if state.swing and state.leave then
		-- first back off the way we came. On their screen we are still behind them, even if ours shows us
		-- in front already, so stepping forward or sideways now would shove them.
		state.power = nil
		local rel = state.me - pos
		local gap = state.leave * -ROUND - rel
		local most = LEAVE * dt
		state.me = pos + (gap.Magnitude > most and rel + gap.Unit * most or state.leave * -ROUND)
		if gap.Magnitude <= most or t > state.leaveBy or (pos - last):Dot(state.leave) < -0.02 then
			state.leave = nil -- there, or they are being dragged back with us: go round from here
		end
		return state.me, Vector3.zero
	end
	if state.swing then
		state.power = nil
		local rel = state.me - last
		if rel.Magnitude > 0.05 then
			-- don't chase them when they slide away from us: that would keep shoving them the wrong way
			local away = (pos - last):Dot(rel.Unit * -1)
			if away > 0 then
				rel += rel.Unit * away
			end
		end
		local r = rel.Magnitude
		local out = r > 0.05 and rel.Unit or h * -1
		local left = math.atan2(out.X * -dir.Z + out.Z * dir.X, -out:Dot(dir))
		local want = math.clamp(math.abs(left) * 4, 0.35, state.swing)
		state.spin = math.min(want, (state.spin or 0) + 6 * dt)
		-- step out first, so you don't knock them sideways
		local step = math.min(state.spin * dt * math.min(1, r / ROUND) ^ 2, math.abs(left))
		step = left < 0 and -step or step
		local c, s = math.cos(step), math.sin(step)
		out = Vector3.new(out.X * c - out.Z * s, 0, out.X * s + out.Z * c).Unit
		local arrived = math.abs(left) < 0.06
		local goalR = arrived and TOUCH or math.abs(left) < 0.8 and ROUND or math.clamp(r, ROUND, 6)
		r += math.clamp(goalR - r, -5 * dt, 5 * dt)
		state.me = pos + out * r
		state.heading = out * -1 -- look at them
		if arrived and r <= TOUCH + 0.05 then
			state.swing, state.spin = nil, nil
			state.trail, state.bad = nil, nil -- old spots were on another side, they'd look like we slipped past
			state.heading = dir
			state.hold = t + (state.back and loop or 0)
			state.back = nil
		end
		return state.me, Vector3.zero
	end

	if not dir then
		-- no key: settle right against them, on the side you are already on
		state.power = nil
		local rel = state.me + (pos - last) - pos
		local gap = h * -TOUCH - rel
		local most = SETTLE * dt
		state.me = pos + (gap.Magnitude > most and rel + gap.Unit * most or h * -TOUCH)
		return state.me, Vector3.zero
	end

	if turn ~= 0 then -- small corrections: just steer
		local step = math.clamp(turn, -turnRate * dt, turnRate * dt)
		local c, s = math.cos(step), math.sin(step)
		h = Vector3.new(h.X * c - h.Z * s, 0, h.X * s + h.Z * c).Unit
		state.heading = h
	end

	-- the push builds up until they move at about your walkspeed, and drops off when they are faster
	local power = state.power or speed * 1.5
	if state.going < speed * 0.8 then
		power += speed * dt
	elseif state.going > speed then
		power -= speed * 3 * dt
	end
	state.power = math.clamp(power, speed, math.max(speed, MAX_POWER))

	if state.hold and t < state.hold then -- just came round: wait until they see you there
		state.me = pos - h * TOUCH
		return state.me, Vector3.zero
	end

	-- walk at your own speed; ease off only if they are stuck, so you press on them and don't walk through
	local ahead = (pos - trail[1][2]):Dot(h)
	if ahead < 0.1 and stopped then
		state.bad = (state.bad or 0) + dt
		if state.bad > 0.05 then
			state.swing, state.spin, state.back, state.bad = turnRate * 0.7, 0, true, nil
			return state.me, Vector3.zero
		end
	else
		state.bad = nil
	end
	local v = math.clamp(3 * (ahead - 0.3) + 1.3 * state.going, 0, speed)
	local along = (state.me - pos):Dot(h) + v * dt
	along = math.clamp(along, -TOUCH, speed * loop + 0.5) -- never further back than touching
	local side = state.me - pos
	side -= h * side:Dot(h)
	side *= math.max(0, 1 - dt * 10)
	local goal = pos + h * along + side
	local gap = goal - state.me
	local most = (speed + 30) * dt
	state.me = gap.Magnitude > most and state.me + gap.Unit * most or goal
	return state.me, h * state.power
end

local function stop(reason)
	if not S.on then
		return
	end
	S.set(false)
	if type(S.onStop) == 'function' then
		task.spawn(pcall, S.onStop, reason)
	end
end

local function tick(dt)
	local root, hum = bodyOf(LP)
	if not root or root ~= st.root then
		return stop('you died')
	end
	local target = S.target
	if not target or target.Parent ~= Players then
		return stop('they left')
	end
	if not allowed(target) then
		return stop('they are not whitelisted')
	end
	local tRoot, tHum = bodyOf(target)
	if not tRoot then
		return stop('they died')
	end
	if (tRoot.Position - root.Position).Magnitude > LOSE_RANGE then
		return stop('they got too far away')
	end
	if tRoot.AssemblyLinearVelocity.Y < -FALL then
		return stop('they fell')
	end
	local pos = tRoot.Position
	if root.Anchored or hum.Sit or bystander(root.Position) or bystander(pos) then
		if not S.paused then
			S.paused = true
			root.AssemblyLinearVelocity = Vector3.zero
		end
		return -- you walk normally until it is clear
	end
	if S.paused then
		S.paused = false
		st = { root = root, heading = st.heading, me = Vector3.new(root.Position.X, 0, root.Position.Z) }
	end
	local ping = 0.1
	pcall(function()
		ping = math.clamp(LP:GetNetworkPing(), 0, 0.4)
	end)
	dt = math.min(dt, 0.1)
	-- us -> server -> them and back (their ping is unknown, so count ours twice) plus Roblox's smoothing
	local speed = math.clamp(hum.WalkSpeed, 0, MAX_SPEED)
	local dir = flat(hum.MoveDirection)
	local before = st.seen
	local spot, push = S.step(st, pos, dir, dt, 4 * ping + 0.1, speed)
	if dir and before then -- did it work? read by hand when someone says it doesn't
		S.pushedFor += dt
		S.movedThem += (st.seen - before):Dot(st.heading)
	end
	-- same ground level as them, even if one of you is taller
	local up = (hum.HipHeight + root.Size.Y / 2) - (tHum.HipHeight + tRoot.Size.Y / 2)
	local goal = Vector3.new(spot.X, pos.Y + up, spot.Z)
	local gap = goal - root.Position
	local most = (speed + 50) * dt -- glide over at first instead of jumping there
	if gap.Magnitude > most then
		goal = root.Position + gap.Unit * most
		push = Vector3.zero
	end
	root.CFrame = CFrame.lookAt(goal, goal + st.heading)
	root.AssemblyLinearVelocity = push
	root.AssemblyAngularVelocity = Vector3.zero
end

local function antiFling(on)
	local a = G.SB2AntiFling
	if on then
		if type(a) ~= 'table' and type(isfile) == 'function' and isfile('PlayerTools/AntiFling.lua') then
			pcall(function()
				(loadstring or load)(readfile('PlayerTools/AntiFling.lua'), '=AntiFling.lua')()
			end)
			a = G.SB2AntiFling
		end
		if type(a) == 'table' and not a.on then
			ownAntiFling = true
			pcall(a.set, true)
		end
	elseif ownAntiFling then
		ownAntiFling = false
		-- leave it on if you switched it on in the menu meanwhile
		local lib = G.SB2PlayerToolsLibrary
		local t = lib and lib.Toggles and lib.Toggles.AntiFling
		if type(a) == 'table' and not (t and t.Value) then
			pcall(a.set, false)
		end
	end
end

-- everyone here you may push, by username
function S.list()
	local out = {}
	for _, plr in ipairs(Players:GetPlayers()) do
		if allowed(plr) then
			out[#out + 1] = plr.Name
		end
	end
	table.sort(out)
	return out
end

-- nil = the nearest one. Returns true, or false and why if it was on and couldn't switch.
function S.pick(name)
	S.choice = name
	if not S.on or (S.target and S.target.Name == name) then
		return true
	end
	S.set(false)
	return S.set(true)
end

-- returns true, or false and why not
function S.set(on)
	on = on == true
	if on == S.on then
		return S.on
	end
	if not on then
		S.on = false
		if conn then
			conn:Disconnect()
			conn = nil
		end
		local root = bodyOf(LP)
		if root and not root.Anchored then
			root.AssemblyLinearVelocity = Vector3.zero
		end
		S.target, S.paused = nil, false
		antiFling(false)
		return false
	end
	local root = bodyOf(LP)
	if not root then
		return false, 'you are not alive'
	end
	if G.SB2WalkFlingOn then
		return false, 'turn Walkfling off first, it would launch them'
	end
	local target
	if S.choice then
		target = Players:FindFirstChild(S.choice)
		local r = bodyOf(target)
		if not target or not allowed(target) then
			return false, S.choice .. ' is not here or not whitelisted'
		elseif not r then
			return false, S.choice .. ' is not alive'
		elseif (r.Position - root.Position).Magnitude > START_RANGE then
			return false, ('%s is %d studs away, get within %d'):format(S.choice, (r.Position - root.Position).Magnitude, START_RANGE)
		end
	else
		target = nearest(root)
		if not target then
			return false, 'no whitelisted player within ' .. START_RANGE .. ' studs'
		end
	end
	S.pushedFor, S.movedThem = 0, 0
	S.target = target
	local toThem = bodyOf(target).Position - root.Position
	st = {
		root = root,
		heading = flat(toThem) or flat(root.CFrame.LookVector) or Vector3.new(0, 0, -1),
		me = Vector3.new(root.Position.X, 0, root.Position.Z),
	}
	S.on = true
	antiFling(true)
	conn = RunService.Heartbeat:Connect(function(dt)
		if G.SB2WalkFlingOn then
			return stop('Walkfling was turned on')
		end
		local ok, err = pcall(tick, dt)
		if not ok then
			stop('error: ' .. tostring(err))
		end
	end)
	return true
end

print('[PlayerMover] loaded ' .. VERSION)
return S
