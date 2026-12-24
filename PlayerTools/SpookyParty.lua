--[[
	PlayerTools/SpookyParty.lua (spooky-party-v1)
	Auto party for the Spooky Dungeon: when you're not in a party it creates one for the
	Spooky Dungeon (Database.Locations index 26), and keeps your Spooky party set to Public.
	Uses the game's own party calls (same as BetweenParty.lua):
	  Event:FireServer('UniqueFloorTypes', { 'Parties', 'CreateParty', 26 })
	  Event:FireServer('UniqueFloorTypes', { 'Parties', 'ToggleStatus' })   -- Public > Friends > Game Party > Private
	It never leaves or touches a party for another place, and only changes Status when you're host.
	  getgenv().SB2SpookyParty.set(true|false)
	v3: when Ignitus, The Headless Horseman DIES, start the next party run right away (party
	    leader only, once per Ignitus). Never before he's dead. SB2SpookyParty.setIgnitusStart(true|false)
]]
local G = getgenv()
local OLD = G.SB2SpookyParty
local wasOn = type(OLD) == 'table' and OLD.on == true
if type(OLD) == 'table' and type(OLD.set) == 'function' then
	pcall(OLD.set, false, true) -- stop an older copy (keep the saved setting)
end

local RS = game:GetService('ReplicatedStorage')
local LP = game:GetService('Players').LocalPlayer
local SPOOKY_PLACE = 90146846345660
local FALLBACK_INDEX = 26
local FILE = 'PlayerTools/spooky_autoparty.txt'

local S = { on = false, token = 0, status = 'off', build = 'spooky-party-v5-thenelite' }
G.SB2SpookyParty = S

local function log(msg)
	S.status = msg
	warn('[SpookyParty] ' .. msg)
end

local function spookyIndex()
	local ok, idx = pcall(function()
		local floors = require(RS.Database.Locations).floors
		for i, e in pairs(floors) do
			if type(e) == 'table' and tonumber(e.PlaceId) == SPOOKY_PLACE then
				return i, e
			end
		end
	end)
	if ok and idx then
		return idx
	end
	return FALLBACK_INDEX
end

local function fire(action, extra)
	local ev = RS:FindFirstChild('Event')
	if not ev then
		return
	end
	local payload = { 'Parties', action }
	if extra ~= nil then
		payload[3] = extra
	end
	pcall(function()
		ev:FireServer('UniqueFloorTypes', payload)
	end)
end

local function myParty()
	local pid = LP:GetAttribute('PartyID')
	local root = RS:FindFirstChild('LobbyParties')
	return pid ~= nil and root and root:FindFirstChild(tostring(pid)) or nil
end

local function step()
	local party = myParty()
	if not party then
		if LP:GetAttribute('PartyID') ~= nil then
			return -- party folder still replicating
		end
		local idx = spookyIndex()
		log('no party — creating a Spooky Dungeon party')
		fire('CreateParty', idx)
		local t0 = os.clock()
		repeat
			task.wait(0.2)
			party = myParty()
		until party or os.clock() - t0 > 8
		if not party then
			log('create did not go through, will retry')
			return 6
		end
	end
	if tonumber(party:GetAttribute('PlaceId')) ~= SPOOKY_PLACE then
		S.status = 'in a party for another place — leaving it alone'
		return
	end
	if party:GetAttribute('Host') ~= LP.UserId then
		S.status = 'in a Spooky party (not host)'
		return
	end
	for _ = 1, 4 do
		local cur = party:GetAttribute('Status')
		if cur == 'Public' then
			S.status = 'Spooky party is Public'
			return
		end
		log('party is ' .. tostring(cur) .. ' — switching toward Public')
		fire('ToggleStatus')
		local t0 = os.clock()
		while os.clock() - t0 < 1.5 and party.Parent and party:GetAttribute('Status') == cur do
			task.wait(0.1)
		end
		if not party.Parent then
			return
		end
	end
end

-- v3: Ignitus dead -> Start the next party run
local IGNITUS = 'Ignitus, The Headless Horseman'
local IGN_FILE = 'PlayerTools/spooky_ignitusstart.txt'
S.ignitusStart = true
S.ignitusDelay = 5 -- seconds after Ignitus dies before the next run starts
pcall(function()
	if isfile(IGN_FILE) then
		S.ignitusStart = tostring(readfile(IGN_FILE)):gsub('%s+', '') ~= 'false'
	end
end)
function S.setIgnitusStart(on, keepFile)
	S.ignitusStart = on == true
	if not keepFile then
		pcall(writefile, IGN_FILE, S.ignitusStart and 'true' or 'false')
	end
end

local function ignitusDead(m, low)
	if m.Parent == nil then
		return low -- gone: only counts if we last saw him nearly dead
	end
	if m:GetAttribute('Died') == true then
		return true
	end
	local e = m:FindFirstChild('Entity')
	local hl = e and e:FindFirstChild('HitLives')
	local hp = e and e:FindFirstChild('Health')
	return (hl and tonumber(hl.Value) and hl.Value <= 0) or (hp and tonumber(hp.Value) and hp.Value <= 0) or false
end

local function startNextRun()
	local fn = RS:FindFirstChild('Function')
	local results = {}
	for _, payload in ipairs({ { 'Parties', 'Start' }, { 'Parties', 'Start', spookyIndex() } }) do
		local ok, r = pcall(function()
			return fn:InvokeServer('UniqueFloorTypes', payload)
		end)
		results[#results + 1] = tostring(ok) .. ':' .. tostring(r)
		if ok and r then
			return true, table.concat(results, ' ')
		end
		task.wait(0.3)
	end
	return false, table.concat(results, ' ')
end

local function ignitusWatch(my)
	local seen, low, fired = nil, false, {}
	while S.on and S.token == my do
		if game.PlaceId == SPOOKY_PLACE and S.ignitusStart then
			local mobs = workspace:FindFirstChild('Mobs')
			if not (seen and seen.Parent) and mobs then
				local m = mobs:FindFirstChild(IGNITUS)
				if m and not fired[m] and not ignitusDead(m, false) then
					seen, low = m, false
				end
			end
			if seen then
				local e = seen:FindFirstChild('Entity')
				local hl = e and e:FindFirstChild('HitLives')
				if hl and tonumber(hl.Value) then
					local mx = tonumber(hl:GetAttribute('Max')) or 582
					low = hl.Value <= math.max(3, mx * 0.05)
				end
				if ignitusDead(seen, low) then
					fired[seen] = true
					seen = nil
					local party = myParty()
					if party and party:GetAttribute('Host') == LP.UserId then
						-- v4: wait 5s after he dies before starting (loot / kill credit)
						log(('Ignitus is dead — starting the next run in %ds'):format(S.ignitusDelay))
						local t0 = os.clock()
						while os.clock() - t0 < S.ignitusDelay and S.on and S.token == my and S.ignitusStart do
							task.wait(0.1)
						end
						if not (S.on and S.token == my and S.ignitusStart) then
							log('Ignitus start cancelled (turned off)')
							continue
						end
						if type(G.SB2SpookyRuns) == 'table' and G.SB2SpookyRuns.blocked() then
							log('not starting: the number of runs you picked is done')
							continue
						end
						local ok, info = startNextRun()
						log((ok and 'start sent ' or 'start did not go through ') .. info)
					else
						log('Ignitus is dead, but you are not the party leader — not starting')
					end
				elseif seen.Parent == nil then
					seen = nil -- despawned without dying: ignore
				end
			end
		end
		task.wait(0.15)
	end
end

function S.set(on, keepFile)
	on = on == true
	S.token += 1
	S.on = on
	if not keepFile then
		pcall(writefile, FILE, on and 'true' or 'false')
	end
	if not on then
		S.status = 'off'
		return
	end
	local my = S.token
	task.spawn(function()
		local ok, err = pcall(ignitusWatch, my)
		if not ok then
			log('ignitus watch error: ' .. tostring(err))
		end
	end)
	task.spawn(function()
		while S.on and S.token == my do
			local ok, extra = pcall(step)
			if not ok then
				log('error: ' .. tostring(extra))
			end
			local wait = (ok and tonumber(extra)) or 1
			local t0 = os.clock()
			while S.on and S.token == my and os.clock() - t0 < wait do
				task.wait(0.25)
			end
		end
	end)
end

function S.saved()
	local ok, v = pcall(function()
		return isfile(FILE) and tostring(readfile(FILE)):gsub('%s+', '') == 'true'
	end)
	return ok and v == true
end

-- true when Auto retry may press Start: feature off, or our Spooky party exists and is Public
function S.ready()
	if not S.on then
		return true
	end
	local party = myParty()
	if not party or tonumber(party:GetAttribute('PlaceId')) ~= SPOOKY_PLACE then
		return party ~= nil -- a party for elsewhere: don't block
	end
	return party:GetAttribute('Host') ~= LP.UserId or party:GetAttribute('Status') == 'Public'
end

if wasOn then
	S.set(true, true)
end

-- v5: when Ignitus's hidden 1-in-400 drop lands (his 150 pity counter resets), stop the Spooky
-- loop and switch to Wave Defense Elite on repeat (Between Auto create + Auto chain, Elite).
-- Armed while PlayerTools/spooky_then_elite.txt says 'armed'; writes 'done' once it fires.
local ELITE_FILE = 'PlayerTools/spooky_then_elite.txt'
local ELITE_LOG = 'PlayerTools/spooky_then_elite_log.txt'
local function eliteLog(s)
	pcall(function()
		local line = os.date('%m-%d %H:%M:%S ') .. s .. '\n'
		if isfile(ELITE_LOG) then appendfile(ELITE_LOG, line) else writefile(ELITE_LOG, line) end
	end)
	warn('[SpookyParty→Elite] ' .. s)
end
local function eliteArmed()
	local ok, v = pcall(function()
		return isfile(ELITE_FILE) and tostring(readfile(ELITE_FILE)):gsub('%s+', '') == 'armed'
	end)
	return ok and v == true
end
local function uiToggles()
	local lib = G.SB2PlayerToolsLibrary or G.Library
	return lib and lib.Toggles, lib and lib.Options
end
local function setToggle(name, val)
	local T = uiToggles()
	local t = T and T[name]
	if t and type(t.SetValue) == 'function' then
		pcall(function() t:SetValue(val) end)
		return true
	end
	return false
end
local function switchToElite()
	pcall(writefile, ELITE_FILE, 'done')
	-- 1) stop everything that would start another Spooky run (before Ignitus start's 5s / retry's 3s)
	pcall(S.setIgnitusStart, false)
	pcall(S.set, false)
	local d = G.SB2DungeonEndGround
	if type(d) == 'table' and type(d.setAutoRetry) == 'function' then pcall(d.setAutoRetry, false) end
	for _, n in ipairs({ 'SpookyIgnitusStart', 'SpookyAutoParty', 'SpookyAutoRetry' }) do
		eliteLog(n .. ' off ' .. (setToggle(n, false) and '(menu)' or '(no menu toggle)'))
	end
	-- 2) leave the Spooky party so Between Auto create can make its own
	task.wait(1)
	local party = myParty()
	if party and tonumber(party:GetAttribute('PlaceId')) == SPOOKY_PLACE then
		fire('LeaveParty')
		eliteLog('left the Spooky party')
	end
	-- 3) Between: Elite, Auto difficulty off (so it never drops to Hard), Auto chain + Auto create on
	local _, O = uiToggles()
	if O and O.BetweenDifficulty and type(O.BetweenDifficulty.SetValue) == 'function' then
		pcall(function() O.BetweenDifficulty:SetValue('Elite') end)
		eliteLog('Between difficulty = Elite')
	else
		eliteLog('Between difficulty dropdown not found')
	end
	for _, pair in ipairs({ { 'BetweenAutoDifficulty', false }, { 'BetweenAutoChain', true }, { 'BetweenAutoCreate', true } }) do
		eliteLog(pair[1] .. ' ' .. tostring(pair[2]) .. ' ' .. (setToggle(pair[1], pair[2]) and '(menu)' or '(no menu toggle)'))
	end
	eliteLog('done — Wave Defense Elite on repeat')
end
G.SB2SpookyThenElite = (tonumber(G.SB2SpookyThenElite) or 0) + 1
local eliteGen = G.SB2SpookyThenElite
task.spawn(function()
	if game.PlaceId ~= SPOOKY_PLACE then
		return
	end
	local IGN = 'Ignitus, The Headless Horseman'
	local function pity()
		local p = RS:FindFirstChild('Profiles')
		p = p and p:FindFirstChild(LP.Name)
		local m = p and p:FindFirstChild('Mobs')
		m = m and m:FindFirstChild(IGN)
		local v = m and m:FindFirstChild('150')
		return v and tonumber(v.Value), m ~= nil
	end
	local last
	while G.SB2SpookyThenElite == eliteGen do
		if eliteArmed() then
			local v, mobKnown = pity()
			if v then
				if last and v < last then
					eliteLog(('Ignitus pity %d -> %d: the drop landed'):format(last, v))
					switchToElite()
					return
				end
				last = v
			elseif last and mobKnown then
				eliteLog('Ignitus pity counter gone (was ' .. last .. '): treating as the drop')
				switchToElite()
				return
			end
		else
			last = nil
		end
		task.wait(0.2)
	end
end)
warn('[SpookyParty] loaded ' .. S.build)
