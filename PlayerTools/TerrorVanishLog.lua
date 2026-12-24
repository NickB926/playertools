--[[
	PlayerTools/TerrorVanishLog.lua
	Spooky Dungeon: records Terror Incarnatus 4x a second (position, health, hit lives, state)
	plus your own position/health and the run counters. When Terror's model leaves the game
	WITHOUT dying and the server still counts a mob alive, it appends his last ~15 seconds
	to PlayerTools/_terror_vanish_log.txt so we can see what triggers it.
]]
local VERSION = 'terror-vanish-log-v2-guard'
local G = getgenv()
if type(G.SB2TerrorVanish) == 'table' and G.SB2TerrorVanish.stop then
	pcall(G.SB2TerrorVanish.stop)
end
local M = { version = VERSION, vanishes = 0, kills = 0 }
G.SB2TerrorVanish = M

local SPOOKY = 90146846345660
local LP = game:GetService('Players').LocalPlayer
local FILE = LP.Name == 'NickB926' and 'PlayerTools/_terror_vanish_log.txt'
	or ('PlayerTools/_terror_vanish_log_%s.txt'):format(LP.Name:lower())
if game.PlaceId ~= SPOOKY then
	M.stop = function() end
	return M
end

local running = true
local conns = {}
local ring, RING = {}, 60

local function isTerror(m)
	return typeof(m) == 'Instance' and m:IsA('Model') and m.Name:lower():find('terror', 1, true) ~= nil
end
local function num(v)
	return v and tonumber(v.Value)
end
local function fmtV(v)
	return v and ('%.0f,%.0f,%.0f'):format(v.X, v.Y, v.Z) or '?'
end

local function sample(m)
	local e = m and m:FindFirstChild('Entity')
	local p = m and (m.PrimaryPart or m:FindFirstChild('HumanoidRootPart') or m:FindFirstChildWhichIsA('BasePart', true))
	local ch = LP.Character
	local r = ch and ch:FindFirstChild('HumanoidRootPart')
	local h = ch and ch:FindFirstChildOfClass('Humanoid')
	local anim = '-'
	local hum = m and m:FindFirstChildOfClass('Humanoid')
	local an = hum and hum:FindFirstChildOfClass('Animator')
	if an then
		local names = {}
		for _, t in ipairs(an:GetPlayingAnimationTracks()) do
			names[#names + 1] = t.Animation and t.Animation.Name or '?'
		end
		anim = table.concat(names, '+')
	end
	return ('%s | T pos %s vel %s hp %s lives %s died %s anch %s anim %s | me pos %s hp %s dist %s | area %s alive %s/%s timer %s'):format(
		os.date('%H:%M:%S') .. ('.%02d'):format(math.floor((os.clock() % 1) * 100)),
		p and fmtV(p.Position) or '?',
		p and fmtV(p.AssemblyLinearVelocity) or '?',
		tostring(num(e and e:FindFirstChild('Health'))),
		tostring(num(e and e:FindFirstChild('HitLives'))),
		tostring(m and m:GetAttribute('Died')),
		tostring(p and p.Anchored),
		anim,
		r and fmtV(r.Position) or '?',
		h and ('%.0f'):format(h.Health) or '?',
		(p and r) and ('%.0f'):format((p.Position - r.Position).Magnitude) or '?',
		tostring(workspace:GetAttribute('CurrentArea')),
		tostring(workspace:GetAttribute('MobsAlive')),
		tostring(workspace:GetAttribute('MobsToClear')),
		tostring(workspace:GetAttribute('DungeonTimeLimitFormatted'))
	)
end

local function dead(m)
	if m:GetAttribute('Died') == true then
		return true
	end
	local e = m:FindFirstChild('Entity')
	local hp, hl = num(e and e:FindFirstChild('Health')), num(e and e:FindFirstChild('HitLives'))
	return (hp and hp <= 0) or (hl and hl <= 0) or false
end

local function write(lines)
	local old = ''
	pcall(function()
		if isfile(FILE) then
			old = readfile(FILE)
		end
	end)
	pcall(writefile, FILE, old .. table.concat(lines, '\n') .. '\n\n')
end

-- v2: every frame for the last ~4s: where he is, how fast, whether THIS client controls his
-- physics, and where every player is. Plus a guard: he always vanishes within ~12s of a player
-- dying, by ending up in the void. If this client controls him when he is flung or dropped, put
-- him back. (If another client or the server does it, this can only record it.)
local GUARD_DROP, GUARD_SPEED = 60, 400
M.saves = 0
local frames, FRAMES = {}, 240
local function fastWatch(m)
	frames = {}
	local good, goodAt, t0 = nil, 0, os.clock()
	local jumpPos, jumpAt = nil, nil
	local cs = {}
	local function note(s)
		frames[#frames + 1] = ('%.3f %s'):format(os.clock() - t0, s)
		if #frames > FRAMES then
			table.remove(frames, 1)
		end
	end
	cs[1] = m.DescendantRemoving:Connect(function(d)
		if d:IsA('BasePart') and (d.Name == 'HumanoidRootPart' or d == m.PrimaryPart) then
			note(('ROOT REMOVED at %s vel %s'):format(fmtV(d.Position), fmtV(d.AssemblyLinearVelocity)))
		end
	end)
	cs[2] = game:GetService('RunService').Heartbeat:Connect(function()
		local r = m:FindFirstChild('HumanoidRootPart') or m.PrimaryPart
		if not r or not m.Parent then
			return
		end
		local p, v = r.Position, r.AssemblyLinearVelocity
		local okO, own = pcall(function()
			return isnetworkowner(r)
		end)
		own = okO and own == true
		local ppl = {}
		for _, pl in ipairs(game:GetService('Players'):GetPlayers()) do
			local c = pl.Character
			local pr, ph = c and c:FindFirstChild('HumanoidRootPart'), c and c:FindFirstChildOfClass('Humanoid')
			ppl[#ppl + 1] = ('%s %s hp%s'):format(pl.Name, pr and fmtV(pr.Position) or 'gone', ph and math.floor(ph.Health) or '?')
		end
		note(('T %s vel %s mine=%s | %s'):format(fmtV(p), fmtV(v), tostring(own), table.concat(ppl, ' | ')))
		if good and (p.Y < good.Position.Y - GUARD_DROP or v.Magnitude > GUARD_SPEED) then
			if own and M.guard ~= false then
				pcall(function()
					m:PivotTo(good)
					r.AssemblyLinearVelocity = Vector3.zero
					r.AssemblyAngularVelocity = Vector3.zero
				end)
				M.saves += 1
				note('GUARD put him back')
			end
			return
		end
		-- remember where he is while he behaves; a sudden far jump must hold for 0.5s first
		if good and (p - good.Position).Magnitude > 60 then
			if not jumpPos or (p - jumpPos).Magnitude > 60 then
				jumpPos, jumpAt = p, os.clock()
			end
			if os.clock() - jumpAt < 0.5 then
				return
			end
		end
		jumpPos = nil
		if v.Magnitude < 150 and p.Y > workspace.FallenPartsDestroyHeight + 150 then
			good = m:GetPivot()
		end
	end)
	for _, c in ipairs(cs) do
		table.insert(conns, c)
	end
	return function()
		for _, c in ipairs(cs) do
			c:Disconnect()
		end
	end
end

local function watch(m)
	local stopFast = fastWatch(m)
	ring = {}
	local wasLow = false
	local last
	task.spawn(function()
		while running and m.Parent do
			last = sample(m)
			ring[#ring + 1] = last
			if #ring > RING then
				table.remove(ring, 1)
			end
			local e = m:FindFirstChild('Entity')
			local hl = num(e and e:FindFirstChild('HitLives'))
			if hl then
				wasLow = hl <= 5
			end
			task.wait(0.25)
		end
	end)
	local c
	c = m.AncestryChanged:Connect(function(_, parent)
		if parent then
			return
		end
		c:Disconnect()
		stopFast()
		local fsnap = table.clone(frames)
		local diedNow = dead(m) or wasLow
		local snap = table.clone(ring)
		task.delay(3, function()
			if not running then
				return
			end
			local alive = tonumber(workspace:GetAttribute('MobsAlive')) or 0
			local back = false
			local mobs = workspace:FindFirstChild('Mobs')
			for _, x in ipairs(mobs and mobs:GetChildren() or {}) do
				if isTerror(x) then
					back = true
				end
			end
			if diedNow or back or alive == 0 then
				M.kills += 1
				return
			end
			M.vanishes += 1
			local lines = {
				('=== Terror VANISHED %s (server still counts %d alive, area %s, timer %s) ==='):format(
					os.date('%Y-%m-%d %H:%M:%S'), alive, tostring(workspace:GetAttribute('CurrentArea')),
					tostring(workspace:GetAttribute('DungeonTimeLimitFormatted'))),
				'players: ' .. (function()
					local t = {}
					for _, p in ipairs(game:GetService('Players'):GetPlayers()) do
						t[#t + 1] = p.Name
					end
					return table.concat(t, ', ')
				end)(),
				('scripts: float %s, mobhide removed %s, ping %s'):format(
					tostring(type(G.SB2SpookyFloat) == 'table' and G.SB2SpookyFloat.on),
					tostring(type(G.SB2SpookyMobHide) == 'table' and G.SB2SpookyMobHide.removed),
					tostring(math.floor((LP:GetNetworkPing() or 0) * 2000))),
				'last samples (4/s, oldest first):',
			}
			for _, l in ipairs(snap) do
				lines[#lines + 1] = '  ' .. l
			end
			lines[#lines + 1] = ('every frame (guard saves so far: %d):'):format(M.saves)
			for _, l in ipairs(fsnap) do
				lines[#lines + 1] = '  ' .. l
			end
			write(lines)
			warn(('[TerrorVanish] Terror vanished without dying - saved %d samples to %s'):format(#snap, FILE))
		end)
	end)
	table.insert(conns, c)
end

local mobs = workspace:WaitForChild('Mobs', 20)
if mobs then
	for _, m in ipairs(mobs:GetChildren()) do
		if isTerror(m) then
			watch(m)
		end
	end
	table.insert(conns, mobs.ChildAdded:Connect(function(m)
		task.defer(function()
			if isTerror(m) then
				watch(m)
			end
		end)
	end))
end

function M.stop()
	running = false
	for _, c in ipairs(conns) do
		pcall(function()
			c:Disconnect()
		end)
	end
end
print(('[TerrorVanish] loaded %s'):format(VERSION))
return M
