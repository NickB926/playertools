-- MobLeakFix: SB2 never forgets mobs that die before their health bar is built.
-- Graphics.RunHealthbars keeps a "watching" entry (ChildAdded + AncestryChanged connections)
-- for every such mob, and EnemySkills.RiggedEnemies keeps every rigged mob, long after the
-- server deleted them. With Spooky Dungeon clear spam (~12 mobs/s) that is ~40k dead mobs
-- after 8h (Dec 15: 6 fps, 8-10 GB per client). Every 20s this drops entries whose mob has
-- been out of the game for two sweeps in a row and is dead (Died / health 0 / emptied),
-- the same way the game itself cleans up: disconnect + nil, and EnemySkills.RemoveEnemy.
local G = getgenv()
local BUILD = 'mob-leak-fix-v2-spawnloop'
if G.SB2MobLeakFix and G.SB2MobLeakFix.stop then
	pcall(G.SB2MobLeakFix.stop)
end
local S = { build = BUILD, freedBars = 0, freedRigs = 0, freedCF = 0, sweeps = 0 }
G.SB2MobLeakFix = S
local running = true
function S.stop()
	running = false
end

local function isDead(m)
	if typeof(m) ~= 'Instance' or m.Parent ~= nil then
		return false
	end
	if m:GetAttribute('Died') == true then
		return true
	end
	local e = m:FindFirstChild('Entity')
	local hp = e and e:FindFirstChild('Health')
	if not hp then
		return true -- emptied by the engine: nothing left to come back
	end
	return hp:IsA('ValueBase') and tonumber(hp.Value) ~= nil and hp.Value <= 0
end

local function findModules()
	local bars, es
	for _, m in ipairs(getloadedmodules()) do
		if not bars and m.Name == 'Graphics' then
			local ok, r = pcall(require, m)
			if ok and type(r) == 'table' and type(r.RunHealthbars) == 'function' then
				local okU, ups = pcall(debug.getupvalues, r.RunHealthbars)
				if okU then
					for _, u in pairs(ups) do
						if type(u) == 'table' then
							local k, v = next(u)
							-- the watch table: Model -> { childAdded = conn, ancestry = conn }
							if k == nil or (typeof(k) == 'Instance' and type(v) == 'table' and (v.ancestry ~= nil or v.childAdded ~= nil)) then
								if k ~= nil then
									bars = u
									break
								end
							end
						end
					end
				end
			end
		elseif not es and m.Name == 'EnemySkills' then
			local ok, r = pcall(require, m)
			if ok and type(r) == 'table' and type(r.RiggedEnemies) == 'table' and type(r.RemoveEnemy) == 'function' then
				es = r
			end
		end
		if bars and es then
			break
		end
	end
	return bars, es
end

local prevBars, prevRigs, prevCF = {}, {}, {}
local function sweep()
	local bars, es = findModules()
	local n = 0
	local function tick()
		n += 1
		if n % 2000 == 0 then
			task.wait()
		end
	end
	if bars then
		local now, drop = {}, {}
		for m in next, bars do
			if isDead(m) then
				if prevBars[m] then
					drop[#drop + 1] = m
				else
					now[m] = true
				end
			end
			tick()
		end
		for _, m in ipairs(drop) do
			local entry = bars[m]
			if type(entry) == 'table' then
				for _, c in pairs(entry) do
					if typeof(c) == 'RBXScriptConnection' then
						pcall(c.Disconnect, c)
					end
				end
			end
			bars[m] = nil
			S.freedBars += 1
			tick()
		end
		prevBars = now
	end
	if es then
		local now, drop = {}, {}
		for m in next, es.RiggedEnemies do
			if isDead(m) then
				if prevRigs[m] then
					drop[#drop + 1] = m
				else
					now[m] = true
				end
			end
			tick()
		end
		for _, m in ipairs(drop) do
			pcall(es.RemoveEnemy, m)
			S.freedRigs += 1
			tick()
		end
		prevRigs = now
	end
	local cf = G.SB2MobRealCF
	if type(cf) == 'table' then
		local now, drop = {}, {}
		for m in next, cf do
			if isDead(m) then
				if prevCF[m] then
					drop[#drop + 1] = m
				else
					now[m] = true
				end
			end
			tick()
		end
		for _, m in ipairs(drop) do
			cf[m] = nil
			S.freedCF += 1
		end
		prevCF = now
	end
	S.sweeps += 1
	S.found = (bars and 'bars ' or '') .. (es and 'rigs' or '')
end


---------------------------------------------------------------------------
-- v2 (Dec 16): game bug in Services.Spawn (InitMobPatches, line 85):
--   Mobs.ChildAdded -> repeat wait(1) until mob:FindFirstChild('HumanoidRootPart')
-- A mob removed before its root part arrives (fast resets) leaves that loop running forever:
-- it wakes every second and keeps the dead mob shell alive (~40k new shells an hour, and
-- hundreds of thousands of loops waking each second after a few hours = the slow FPS slide).
-- Fix: switch off the game's handler and use the same patch with a 15s limit, then end the
-- loops already stuck (they only ever wait; ending them changes nothing in game).
---------------------------------------------------------------------------
S.stuckKilled = 0
S.spawnPatched = false
local disabledSpawnConns = {}
local myMobsConn = nil
local function isSpawnSource(fn)
	local ok, src = pcall(debug.info, fn, 's')
	return ok and type(src) == 'string' and src:sub(-15) == '.Services.Spawn'
end
local function hookAnchored(m)
	local hrp = m:FindFirstChild('HumanoidRootPart')
	if not hrp then
		return
	end
	hrp.Changed:Connect(function(p)
		if p == 'Anchored' and hrp.Anchored == true then
			local e = m:FindFirstChild('Entity')
			local h = e and e:FindFirstChild('Health')
			if h and h.Value > 0 then
				hrp.Anchored = false
				pcall(function()
					game:GetService('ReplicatedStorage').Event:FireServer('Combat', { 'LogMobBug' })
				end)
			end
		end
	end)
end
local function patchSpawn()
	if not running or G.SB2MobLeakFix ~= S then
		return -- an older copy after a reload: do nothing
	end
	local mobs = workspace:FindFirstChild('Mobs')
	if not mobs or type(getconnections) ~= 'function' then
		return
	end
	local found = false
	for _, c in ipairs(getconnections(mobs.ChildAdded)) do
		local fn = c.Function
		if fn and isSpawnSource(fn) then
			found = true
			if c.Enabled ~= false then
				pcall(function()
					c:Disable()
				end)
				disabledSpawnConns[#disabledSpawnConns + 1] = c
			end
		end
	end
	if found and (not myMobsConn or not myMobsConn.Connected) then
		myMobsConn = mobs.ChildAdded:Connect(function(m)
			task.spawn(function()
				for _ = 1, 15 do
					if m:FindFirstChild('HumanoidRootPart') then
						break
					end
					if not m.Parent or not running then
						return
					end
					task.wait(1)
				end
				hookAnchored(m)
			end)
		end)
	end
	S.spawnPatched = found
end
local function killStuckLoops()
	if type(getgc) ~= 'function' then
		return 0
	end
	local n = 0
	local function try(v)
		if type(v) == 'thread' and coroutine.status(v) == 'suspended' then
			local ok, src, line = pcall(debug.info, v, 1, 'sl')
			if ok and type(src) == 'string' and src:sub(-15) == '.Services.Spawn' and tonumber(line) and line >= 84 and line <= 90 then
				if pcall(task.cancel, v) then
					n += 1
				end
			end
		end
	end
	-- getgc does not list threads here; they sit in a big list of threads (found by scanning)
	local gc = getgc(true)
	local lists = {}
	for i, v in ipairs(gc) do
		local t = type(v)
		if t == 'thread' then
			try(v)
		elseif t == 'table' and rawlen(v) > 10000 and type(rawget(v, 1)) == 'thread' then
			lists[#lists + 1] = v
		end
		if i % 50000 == 0 then
			task.wait()
		end
	end
	gc = nil
	for _, l in ipairs(lists) do
		for j = 1, rawlen(l) do
			try(rawget(l, j))
			if j % 20000 == 0 then
				task.wait()
			end
		end
	end
	S.stuckKilled += n
	return n
end
S.patchSpawn = patchSpawn
S.killStuckLoops = killStuckLoops
local oldStop = S.stop
function S.stop()
	if myMobsConn then
		pcall(function()
			myMobsConn:Disconnect()
		end)
	end
	for _, c in ipairs(disabledSpawnConns) do
		pcall(function()
			c:Enable()
		end)
	end
	return oldStop()
end
task.spawn(function()
	pcall(patchSpawn)
	local ok, err = pcall(killStuckLoops)
	if not ok then
		S.lastError = tostring(err)
	end
	task.wait(60) -- catch loops that were mid-wait when the patch went in
	if running then
		pcall(patchSpawn)
		pcall(killStuckLoops)
	end
	while running and G.SB2MobLeakFix == S do
		task.wait(60)
		pcall(patchSpawn) -- in case the game hooks it again
	end
end)

task.spawn(function()
	while running and G.SB2MobLeakFix == S do
		local ok, err = pcall(sweep)
		if not ok then
			S.lastError = tostring(err)
		end
		for _ = 1, 20 do
			if not running then
				break
			end
			task.wait(1)
		end
	end
end)
return S
