--[[
	PlayerTools/SpookyLog.lua  (spooky-log-v4-boost)

	Spooky Dungeon, per account. Only three things:
	  1. runs     start, end, how long
	  2. rewards  what each run gave (the server's end-of-run reward list)
	  3. bags     how many runs gave 0/1/2/3/4/5/6+ candy bags, all kinds and per kind

	  PlayerTools/spooky_log_<name>.txt     one line per run start / end / rewards
	  PlayerTools/spooky_summary_<name>.txt runs, every reward, then bags (rewritten each run)
	  PlayerTools/spooky_stats_<name>.json  the counts (kept across rejoins)

	getgenv().SB2SpookyLog.writeSummary() / .unload()
]]
local VERSION = 'spooky-log-v4-boost'

local G = getgenv()
if type(G.SB2SpookyLog) == 'table' and type(G.SB2SpookyLog.unload) == 'function' then
	pcall(G.SB2SpookyLog.unload)
end

local Players = game:GetService('Players')
local RS = game:GetService('ReplicatedStorage')
local HttpService = game:GetService('HttpService')
local LP = Players.LocalPlayer
local S = { version = VERSION, conns = {}, alive = true }
G.SB2SpookyLog = S

local name = LP.Name:lower()
local LOG = 'PlayerTools/spooky_log_' .. name .. '.txt'
local STATS = 'PlayerTools/spooky_stats_' .. name .. '.json'
local SUMMARY = 'PlayerTools/spooky_summary_' .. name .. '.txt'

local BAGS = { 'Small Candy Bag', 'Big Candy Bag', 'Nightmare Candy Bag', 'Enchanted Candy Bag' }
local isBag = {}
for _, b in ipairs(BAGS) do
	isBag[b] = true
end

local function log(kind, msg)
	local line = os.date('%Y-%m-%d %H:%M:%S') .. '\t' .. kind .. '\t' .. tostring(msg) .. '\n'
	pcall(function()
		if isfile(LOG) and type(appendfile) == 'function' then
			appendfile(LOG, line)
		elseif isfile(LOG) then
			writefile(LOG, readfile(LOG) .. line)
		else
			writefile(LOG, '# Spooky Dungeon log for ' .. LP.Name .. ' (' .. VERSION .. ')\n' .. line)
		end
	end)
end
S.log = log

-- ---------- counts ----------
local stats = {}
pcall(function()
	if isfile(STATS) then
		local d = HttpService:JSONDecode(readfile(STATS))
		if type(d) == 'table' then
			stats = d
		end
	end
end)
stats.runs = stats.runs or 0
stats.countedRuns = stats.countedRuns or 0
stats.failedRuns = stats.failedRuns or 0
stats.bagRuns = stats.bagRuns or {}
stats.bagRunsByType = stats.bagRunsByType or {}
stats.rewardRuns = stats.rewardRuns or {}
stats.rewardTotals = stats.rewardTotals or {}
stats.firstSeen = stats.firstSeen or os.date('%Y-%m-%d %H:%M:%S')
-- dropped in v2: mobs, deaths, scythes, drops
stats.scythes, stats.runsSinceScythe, stats.deaths, stats.drops = nil, nil, nil, nil
S.stats = stats

-- Bag rates were boosted on 2026-12-24: count from that day on its own, next to the old rates.
local BOOST_DAY, BOOST_BAG = '2026-12-24', 'Enchanted Candy Bag'
local OLD_BAGS_PER_RUN = 2.44 -- NickB926's own 18,819 runs, Dec 12-23
local OLD = { -- per bag, from the wiki page (6,159 bags, before the boost)
	{ 'Candy Corn', 0.38 }, { 'Chocolate Bar', 0.36 }, { 'Lollipop', 0.36 }, { 'Sweeties', 0.34 },
	{ 'Common Upgrade Crystal', 10.1 }, { 'Nightmare Incarnate', 0.026 }, { 'Bloody Tear', 0.018 },
	{ 'Spiked Strike', 0.015 }, { 'Blue Wisp', 0.0097 }, { 'Sustained Sorrow', 0.0045 }, { 'Hellfire Dye', 0.0019 },
}
if type(stats.boost) ~= 'table' or stats.boost.since ~= BOOST_DAY then
	local B = { since = BOOST_DAY, runs = 0, bags = 0, opened = 0, items = {} }
	pcall(function() -- what the log already has from that day
		if not isfile(LOG) then
			return
		end
		for line in readfile(LOG):sub(-300000):gmatch('[^\n]+') do
			local day, kind, msg = line:match('^(%d+%-%d+%-%d+) [%d:]+\t(%u+)\t(.*)$')
			if day and day >= BOOST_DAY then
				if kind == 'REWARDS' then
					B.runs += 1
					B.bags += tonumber(msg:match(BOOST_BAG .. ' x(%d+)')) or 0
				elseif kind == 'BAGOPEN' and msg:sub(1, #BOOST_BAG) == BOOST_BAG then
					B.opened += tonumber(msg:match('x(%d+) %->')) or 0
					for part in (msg:match('%-> (.-) |') or ''):gmatch('[^,]+') do
						local item, n = part:match('^%s*(.-) x(%d+)$')
						if item then
							B.items[item] = (B.items[item] or 0) + tonumber(n)
						end
					end
				end
			end
		end
	end)
	stats.boost = B
end

local function saveStats()
	pcall(writefile, STATS, HttpService:JSONEncode(stats))
end
local function bump(t, k)
	k = tostring(k)
	t[k] = (t[k] or 0) + 1
end
local KEYS = { '0', '1', '2', '3', '4', '5', '6+' }

local function writeSummary()
	local L = {}
	local function add(s)
		L[#L + 1] = s
	end
	add(('Spooky Dungeon - %s (since %s, updated %s)'):format(LP.Name, tostring(stats.firstSeen), os.date('%Y-%m-%d %H:%M:%S')))
	add('')
	add('RUNS')
	add(('  completed %d | ended without rewards %d'):format(stats.countedRuns, stats.failedRuns))
	add('')
	add('REWARDS (total | runs by amount per run)')
	local names = {}
	for n in pairs(stats.rewardTotals) do
		names[#names + 1] = n
	end
	table.sort(names, function(a, b)
		return stats.rewardTotals[a] > stats.rewardTotals[b]
	end)
	for _, n in ipairs(names) do
		local t = stats.rewardRuns[n] or {}
		local ks = {}
		for k in pairs(t) do
			ks[#ks + 1] = k
		end
		table.sort(ks, function(a, b)
			return (tonumber(a) or 1e9) < (tonumber(b) or 1e9)
		end)
		local parts = {}
		for _, k in ipairs(ks) do
			parts[#parts + 1] = ('%sx: %d'):format(k, t[k])
		end
		add(('  %s: %d | %s'):format(n, stats.rewardTotals[n], table.concat(parts, ', ')))
	end
	if #names == 0 then
		add('  (none yet)')
	end
	add('')
	add('BAGS PER RUN (all kinds together)')
	for _, k in ipairs(KEYS) do
		add(('  %s bag%s: %d runs'):format(k, k == '1' and '' or 's', stats.bagRuns[k] or 0))
	end
	for _, b in ipairs(BAGS) do
		local t = stats.bagRunsByType[b]
		if t and (stats.rewardTotals[b] or 0) > 0 then
			local parts = {}
			for _, k in ipairs(KEYS) do
				if t[k] then
					parts[#parts + 1] = k .. ': ' .. t[k]
				end
			end
			add(('  %s -> %s | total %d'):format(b, table.concat(parts, ', '), stats.rewardTotals[b]))
		end
	end
	add('')
	add('BAG LOOT (from opening bags: total | per bag)')
	local any = false
	for _, b in ipairs(BAGS) do
		local rec = stats.bagLoot and stats.bagLoot[b]
		if rec and rec.opened > 0 then
			any = true
			add(('  %s - opened %d'):format(b, rec.opened))
			local items = {}
			for item in pairs(rec.items) do
				items[#items + 1] = item
			end
			table.sort(items, function(x, y)
				return rec.items[x] > rec.items[y]
			end)
			for _, item in ipairs(items) do
				add(('    %s: %d | %.2f per bag'):format(item, rec.items[item], rec.items[item] / rec.opened))
			end
			if rec.tricks ~= nil then
				add(('    Tricks (Tricked sound): %d | 1 in %s bags (counted on %d bags)'):format(rec.tricks,
					rec.tricks > 0 and ('%.0f'):format((rec.trickBags or 0) / rec.tricks) or '-', rec.trickBags or 0))
			end
		end
	end
	if not any then
		add('  (no bags opened yet)')
	end
	local B = stats.boost
	add('')
	add(('SINCE THE BAG BOOST (%s) vs before'):format(B.since))
	add(('  Bags per run: %s | before %.2f (%d bags in %d runs)'):format(B.runs > 0 and ('%.2f'):format(B.bags / B.runs) or '-', OLD_BAGS_PER_RUN, B.bags, B.runs))
	add(('  Bags opened: %d (item: total | per bag | wiki per bag | expected at the wiki rate)'):format(B.opened))
	if B.opened > 0 then
		local candy, known = 0, {}
		for i, o in ipairs(OLD) do
			local n = B.items[o[1]] or 0
			known[o[1]] = true
			if i <= 4 then
				candy += n
			end
			add(('    %s: %d | %.4g | %.4g | %.1f'):format(o[1], n, n / B.opened, o[2], o[2] * B.opened))
		end
		add(('    All candy together: %d | %.2f | 1.44 | %.1f'):format(candy, candy / B.opened, 1.44 * B.opened))
		for item, n in pairs(B.items) do
			if not known[item] then
				add(('    %s: %d | %.4g | not on the wiki page'):format(item, n, n / B.opened))
			end
		end
	end
	pcall(writefile, SUMMARY, table.concat(L, '\n') .. '\n')
end
S.writeSummary = writeSummary

-- ---------- runs ----------
local run = nil
local function startRun()
	if run then
		local dur = os.clock() - run.start
		log('RUN', ('run #%d ended without rewards after %dm%02ds'):format(stats.runs, dur // 60, math.floor(dur % 60)))
		stats.failedRuns += 1
	end
	stats.runs += 1
	run = { start = os.clock() }
	saveStats()
	log('RUN', ('run #%d start'):format(stats.runs))
end

local function countRewards(info)
	local list = type(info) == 'table' and info.Rewards
	if type(list) ~= 'table' then
		return
	end
	local dur = run and (os.clock() - run.start) or nil
	run = nil
	if type(G.SB2SpookyRuns) == 'table' and type(G.SB2SpookyRuns.finished) == 'function' then
		pcall(G.SB2SpookyRuns.finished, dur) -- the run counter
	end
	local gained = {}
	for _, item in pairs(list) do
		item = tostring(item)
		gained[item] = (gained[item] or 0) + 1
	end
	local parts, bagTotal = {}, 0
	for item, n in pairs(gained) do
		parts[#parts + 1] = item .. ' x' .. n
		if isBag[item] then
			bagTotal += n
		end
	end
	table.sort(parts)
	log('RUN', ('run #%d end | %s'):format(stats.runs, tostring(info.CompletionTime or (dur and ('%.0fs'):format(dur)) or '?')))
	log('REWARDS', ('run #%d | %s | %d bag(s)'):format(stats.runs, #parts > 0 and table.concat(parts, ', ') or 'nothing', bagTotal))

	if type(S.noteRunRewards) == 'function' then
		pcall(S.noteRunRewards, gained)
	end
	stats.countedRuns += 1
	stats.boost.runs += 1
	stats.boost.bags += gained[BOOST_BAG] or 0
	bump(stats.bagRuns, bagTotal >= 6 and '6+' or bagTotal)
	for _, b in ipairs(BAGS) do
		local n = gained[b] or 0
		stats.bagRunsByType[b] = stats.bagRunsByType[b] or {}
		bump(stats.bagRunsByType[b], n >= 6 and '6+' or n)
	end
	for item, n in pairs(gained) do
		stats.rewardTotals[item] = (stats.rewardTotals[item] or 0) + n
		stats.rewardRuns[item] = stats.rewardRuns[item] or {}
		bump(stats.rewardRuns[item], n)
	end
	saveStats()
	writeSummary()
end
S.countRewards = countRewards

-- ---------- candy bag loot (opening bags) ----------
-- A bag's stack going DOWN = bags opened. Everything that lands in the inventory until 3s after
-- the last open counts as that bag's loot (dungeon run rewards arriving meanwhile are taken out).
stats.bagLoot = stats.bagLoot or {} -- [bag] = { opened = n, items = { [item] = total } }
local profile = RS:FindFirstChild('Profiles') and RS.Profiles:FindFirstChild(LP.Name)
local inv = profile and profile:FindFirstChild('Inventory')
local opening = nil -- { bag, opened, first, last, minus = {} }
-- Every inventory gain, timestamped (kept ~30s): new entry = 1, stack going up = the increase.
local gains = {}
local function noteGain(item, d)
	if isBag[item] or d <= 0 then
		return
	end
	local now = os.clock()
	gains[#gains + 1] = { t = now, item = item, d = d }
	while gains[1] and now - gains[1].t > 30 do
		table.remove(gains, 1)
	end
end
local function watchStack(x)
	if not x:IsA('ValueBase') or isBag[x.Name] then
		return
	end
	-- stackables keep their amount in a "Count" child (the entry's own Value is an id)
	local c = x:FindFirstChild('Count')
	if not c then
		return
	end
	local last = tonumber(c.Value) or 0
	table.insert(S.conns, c.Changed:Connect(function(v)
		v = tonumber(v) or 0
		if v > last then
			noteGain(x.Name, v - last)
		end
		last = v
	end))
end
local function closeOpening()
	local o = opening
	opening = nil
	if not o then
		return
	end
	local got = {}
	for _, g in ipairs(gains) do
		if g.t >= o.first - 1 then -- loot can land a moment before the bag count drops
			got[g.item] = (got[g.item] or 0) + g.d
		end
	end
	for item, n in pairs(o.minus) do -- dungeon rewards that came in during the window
		if got[item] then
			got[item] = got[item] - n
			if got[item] <= 0 then
				got[item] = nil
			end
		end
	end
	local rec = stats.bagLoot[o.bag] or { opened = 0, items = {} }
	stats.bagLoot[o.bag] = rec
	rec.opened += o.opened
	if o.bag == BOOST_BAG then
		stats.boost.opened += o.opened
		for item, n in pairs(got) do
			stats.boost.items[item] = (stats.boost.items[item] or 0) + n
		end
	end
	-- Tricks: the game plays its "Tricked" UI sound when a bag tricks you.
	local tricks = 0
	for _, t in ipairs(S.trickTimes) do
		if t >= o.first - 1 and t <= (o.last or o.first) + 3 then
			tricks += 1
		end
	end
	rec.tricks = (rec.tricks or 0) + tricks
	rec.trickBags = (rec.trickBags or 0) + o.opened
	local parts = {}
	for item, n in pairs(got) do
		rec.items[item] = (rec.items[item] or 0) + n
		parts[#parts + 1] = item .. ' x' .. n
	end
	table.sort(parts)
	log('BAGOPEN', ('%s x%d -> %s | tricks %d'):format(o.bag, o.opened, #parts > 0 and table.concat(parts, ', ') or 'nothing seen', tricks))
	saveStats()
	writeSummary()
end
S.closeOpening = closeOpening
local bagLast = {} -- bag entry -> its last Count
-- Count tricks by the game's "Tricked" sound (ReplicatedStorage...Graphics.Sounds.UI.Tricked),
-- played directly or as a copy. Each play is logged with your health so we can see what a trick does.
S.trickTimes = {}
do
	local lastAt = {}
	local function onTrick(snd)
		local now = os.clock()
		if now - (lastAt[snd] or -1) < 0.05 then
			return
		end
		lastAt[snd] = now
		table.insert(S.trickTimes, now)
		while S.trickTimes[1] and now - S.trickTimes[1] > 60 do
			table.remove(S.trickTimes, 1)
		end
		local hp = '?'
		pcall(function()
			local e = LP.Character and LP.Character:FindFirstChild('Entity')
			local h = e and e:FindFirstChild('Health')
			hp = h and (tostring(h.Value) .. '/' .. tostring(h.MaxValue)) or hp
		end)
		log('TRICK', ('Tricked sound played%s | hp %s'):format(opening and (' while opening ' .. opening.bag) or '', hp))
	end
	local function hook(snd)
		if snd:IsA('Sound') and snd.Name == 'Tricked' then
			table.insert(S.conns, snd.Played:Connect(function()
				onTrick(snd)
			end))
			if snd.IsPlaying then
				onTrick(snd)
			end
		end
	end
	task.spawn(function() -- hundreds of thousands of objects: a bit per frame
		local at = os.clock()
		local places = { game:GetService('SoundService'), LP:FindFirstChild('PlayerGui') }
		for _, c in ipairs(RS:GetChildren()) do -- not the profiles: every item of every player, and no sounds
			if c.Name ~= 'Profiles' and c.Name ~= 'Database' then
				places[#places + 1] = c
			end
		end
		local all = {}
		for _, p in ipairs(places) do
			local list = p:GetDescendants()
			table.move(list, 1, #list, #all + 1, all)
			task.wait()
		end
		for i, d in ipairs(all) do
			if d.Name == 'Tricked' then
				pcall(hook, d)
			end
			if i % 500 == 0 and os.clock() - at > 0.003 then
				task.wait()
				if not S.alive then
					return
				end
				at = os.clock()
			end
		end
	end)
	table.insert(S.conns, game.DescendantAdded:Connect(function(d)
		if d.Name == 'Tricked' then
			pcall(hook, d)
		end
	end))
end
local function opened(bag, d)
	if d <= 0 then
		return
	end
	if opening and opening.bag ~= bag then
		closeOpening()
	end
	if not opening then
		opening = { bag = bag, opened = 0, first = os.clock(), minus = {} }
	end
	opening.opened += d
	opening.last = os.clock()
end
local function watchBag(x)
	if not (x:IsA('ValueBase') and isBag[x.Name]) then
		return
	end
	local c = x:FindFirstChild('Count') or x:WaitForChild('Count', 3)
	if not c then
		return
	end
	bagLast[x] = tonumber(c.Value) or 0
	table.insert(S.conns, c.Changed:Connect(function(v)
		v = tonumber(v) or 0
		local d = (bagLast[x] or v) - v
		bagLast[x] = v
		opened(x.Name, d)
	end))
end
if inv then
	for _, x in ipairs(inv:GetChildren()) do
		task.spawn(watchBag, x)
		watchStack(x)
	end
	table.insert(S.conns, inv.ChildAdded:Connect(function(x)
		if isBag[x.Name] then
			task.spawn(watchBag, x)
		elseif x:IsA('ValueBase') then
			local c = x:FindFirstChild('Count') or x:WaitForChild('Count', 1)
			noteGain(x.Name, c and (tonumber(c.Value) or 1) or 1)
			watchStack(x)
		end
	end))
	-- opening your last bag of a kind removes the entry
	table.insert(S.conns, inv.ChildRemoved:Connect(function(x)
		if isBag[x.Name] and bagLast[x] then
			opened(x.Name, bagLast[x])
			bagLast[x] = nil
		end
	end))
end
S.noteRunRewards = function(gained)
	if opening then
		for item, n in pairs(gained) do
			opening.minus[item] = (opening.minus[item] or 0) + n
		end
	end
end
task.spawn(function()
	while S.alive do
		task.wait(0.5)
		if opening and os.clock() - opening.last > 3 then
			pcall(closeOpening)
		end
	end
end)

-- Run start: the dungeon timer attribute appears (not logged itself).
local hadTimer = workspace:GetAttribute('DungeonTimeLimitFormatted') ~= nil
table.insert(S.conns, workspace:GetAttributeChangedSignal('DungeonTimeLimitFormatted'):Connect(function()
	local has = workspace:GetAttribute('DungeonTimeLimitFormatted') ~= nil
	if has and not hadTimer then
		startRun()
	end
	hadTimer = has
end))

-- Run end + rewards: Event:FireClient('UI', {'Dungeon', 'Rewards', {Rewards = {item, ...}, CompletionTime = ...}})
local ev = RS:FindFirstChild('Event')
if ev and ev:IsA('RemoteEvent') then
	table.insert(S.conns, ev.OnClientEvent:Connect(function(a, b)
		if a == 'UI' and type(b) == 'table' and b[1] == 'Dungeon' and b[2] == 'Rewards' then
			pcall(countRewards, b[3])
		end
	end))
end

function S.unload()
	S.alive = false
	for _, c in ipairs(S.conns) do
		pcall(function()
			c:Disconnect()
		end)
	end
	S.conns = {}
	saveStats()
end

writeSummary()
print('[SpookyLog] loaded ' .. VERSION .. ' -> ' .. SUMMARY)
return S
