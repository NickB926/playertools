--[[
	PlayerTools/TrickOrTreat.lua  (trick-or-treat-v4)

	Arcadia Trick or Treat event. The server picks the next door and tells the client with
	ReplicatedStorage.TrickOrTreat:FireClient("CreateDoor", doorArea). Knocking is
	TrickOrTreat:FireServer("Knock") while standing at that door; the server then sets the
	door attribute "<YourName>_Open" and sends the Treats/Tricks outcome.

	v4 (speed):
	  - reacts to the CreateDoor event instantly instead of scanning all doors every 0.05s
	  - knocks with the remote directly after a short settle (SETTLE) instead of a fixed 0.25s
	  - confirms the knock by the door's _Open attribute and re-knocks fast (RETRY_AFTER)
	  - skips Mimic dodging while your character is MimicImmune
	  - records a per-door timeline (CreateDoor -> knock -> open -> outcome) to measure the
	    server's own cooldown: getgenv().SB2TrickOrTreat.timing()

	Whitelist: won't turn on, and pauses, while a non-whitelisted player is in the server.

	  getgenv().SB2TrickOrTreat.set(true/false)
]]
local VERSION = 'trick-or-treat-v4'
local MIMIC_AVOID = 45 -- studs: keep this far from any Mimic (only when not MimicImmune)
local STAND_OFF = 5 -- studs in front of the door
local SETTLE = 0.2 -- seconds after teleporting before knocking (0.12 got ignored at ~30ms ping)
local RETRY_AFTER = 0.25 -- seconds: re-knock if the door hasn't opened
local GIVE_UP = 6 -- seconds on one door before rescanning
local TIMELINE_FILE = 'PlayerTools/trickortreat_timing.txt'

local G = getgenv()
if type(G.SB2TrickOrTreat) == 'table' and type(G.SB2TrickOrTreat.unload) == 'function' then
	pcall(G.SB2TrickOrTreat.unload)
end

local RS = game:GetService('ReplicatedStorage')
local LP = game:GetService('Players').LocalPlayer
local Remote = RS:WaitForChild('TrickOrTreat')
local S = { on = false, version = VERSION, knocks = 0, retries = 0, status = 'off', conns = {}, timeline = {} }
G.SB2TrickOrTreat = S
S.settle = SETTLE
S.retryAfter = RETRY_AFTER

local function strangersPresent()
	local ok, v = pcall(function()
		if G.SB2StrangerCombatLock == true then
			return true
		end
		local f = G.SB2OtherPlayersPresent
		return type(f) == 'function' and f() == true
	end)
	return ok and v == true
end

local function rootPart()
	local ch = LP.Character
	return ch and ch:FindFirstChild('HumanoidRootPart')
end

local function immune()
	local ch = LP.Character
	return ch and ch:GetAttribute('MimicImmune') == true
end

local function mimics()
	local out = {}
	for _, c in ipairs(workspace:GetChildren()) do
		if c.Name == 'Mimic' and c:IsA('Model') then
			local r = c:FindFirstChild('HumanoidRootPart')
			out[#out + 1] = r and r.Position or c:GetPivot().Position
		end
	end
	return out
end

local function nearestMimic(p, list)
	local best, bd = nil, math.huge
	for _, m in ipairs(list) do
		local d = (m - p).Magnitude
		if d < bd then
			best, bd = m, d
		end
	end
	return best, bd
end

-- ---------- timeline ----------
local cur -- timeline entry for the current door
local function now()
	return os.clock()
end
local function tlWrite(e)
	local function r(t)
		return t and ('%.2f'):format(t - e.created) or '-'
	end
	local line = ('%s\tknock+%s\topen+%s\toutcome+%s\tnext+%s\tretries=%d\t%s'):format(
		os.date('%X'), r(e.knock), r(e.open), r(e.outcome), r(e.nextDoor), e.retries or 0, tostring(e.result or '')
	)
	pcall(function()
		if isfile(TIMELINE_FILE) then appendfile(TIMELINE_FILE, line .. '\n') else writefile(TIMELINE_FILE, '# time\t(all seconds after CreateDoor)\n' .. line .. '\n') end
	end)
end

-- ---------- door tracking ----------
S.door = nil -- DoorArea model the server most recently assigned
local function setDoor(area)
	local t = now()
	if cur then
		cur.nextDoor = t
		tlWrite(cur)
		table.insert(S.timeline, cur)
		if #S.timeline > 200 then table.remove(S.timeline, 1) end
	end
	cur = { created = t, retries = 0 }
	S.door = area
	S.doorSignal = (S.doorSignal or 0) + 1
end

table.insert(S.conns, Remote.OnClientEvent:Connect(function(kind, a)
	if kind == 'CreateDoor' and typeof(a) == 'Instance' then
		setDoor(a)
	elseif (a == 'Treats' or a == 'Tricks') and cur and not cur.outcome then
		cur.outcome = now()
		cur.result = a .. ' ' .. tostring(kind)
	end
end))

-- fallback when we missed CreateDoor (script loaded mid-cycle): find the enabled prompt
local function scanDoor()
	local doors = workspace:FindFirstChild('Doors')
	for _, x in ipairs(doors and doors:GetDescendants() or {}) do
		if x:IsA('ProximityPrompt') and x.Enabled then
			return x.Parent and x.Parent.Parent
		end
	end
	return nil
end

local function isOpen(area)
	return area and area:GetAttribute(LP.Name .. '_Open') == true
end

-- Where to stand: just outside the door, facing it (opposite side from the alcove floor).
local function standFor(area)
	local door = area and area:FindFirstChild('Door')
	local dp = door and (door:FindFirstChild('Part') or door.PrimaryPart or door:FindFirstChildWhichIsA('BasePart', true))
	if not dp then
		return nil
	end
	local floor
	local a = area:FindFirstChild('Area')
	for _, x in ipairs(a and a:GetChildren() or {}) do
		if x.Name == 'Floor' and x:IsA('BasePart') and x.Transparency < 1 then
			floor = x
		end
	end
	local n, groundY
	if floor then
		local d = Vector3.new(floor.Position.X - dp.Position.X, 0, floor.Position.Z - dp.Position.Z)
		n = d.Magnitude > 0.1 and d.Unit or nil
		groundY = floor.Position.Y + floor.Size.Y / 2
	end
	if not n then
		local lv = door:GetPivot().LookVector
		n = -Vector3.new(lv.X, 0, lv.Z).Unit
	end
	groundY = groundY or (dp.Position.Y - dp.Size.Y / 2)
	return Vector3.new(dp.Position.X, groundY + 3.2, dp.Position.Z) - n * STAND_OFF, n
end

local function tp(pos, face)
	local hrp = rootPart()
	if not hrp then
		return
	end
	hrp.CFrame = face and CFrame.lookAt(pos, pos + face) or CFrame.new(pos)
	hrp.AssemblyLinearVelocity = Vector3.zero
end

local function dodgeMimic()
	if immune() then
		return false
	end
	local hrp = rootPart()
	if not hrp then
		return false
	end
	local m, d = nearestMimic(hrp.Position, mimics())
	if not m or d >= MIMIC_AVOID then
		return false
	end
	local away = Vector3.new(hrp.Position.X - m.X, 0, hrp.Position.Z - m.Z)
	away = away.Magnitude > 0.5 and away.Unit or Vector3.new(1, 0, 0)
	tp(hrp.Position + away * (MIMIC_AVOID * 1.6))
	S.status = 'dodging Mimic'
	return true
end

local function knock()
	Remote:FireServer('Knock')
end

-- ---------- main loop ----------
local runToken = 0
local function loop(token)
	local doneSignal = -1 -- door signal we already finished
	while S.on and token == runToken do
		if strangersPresent() then
			S.status = 'paused: non-whitelist player in server'
			task.wait(1)
		else
			dodgeMimic()
			if not S.door or not S.door.Parent then
				local a = scanDoor()
				if a then
					setDoor(a)
				end
			end
			local area = S.door
			local sig = S.doorSignal
			if not area or sig == doneSignal or isOpen(area) then
				S.status = 'waiting for the next door'
				task.wait(0.03)
				-- fallback: no CreateDoor for a long time, rescan
				if area and cur and now() - cur.created > 20 then
					S.door = nil
				end
			else
				local stand, n = standFor(area)
				local _, md = nearestMimic(stand or Vector3.zero, immune() and {} or mimics())
				if not stand then
					task.wait(0.2)
				elseif md < MIMIC_AVOID then
					S.status = 'Mimic near the door, waiting'
					task.wait(0.2)
				else
					S.status = 'knocking'
					tp(stand, n)
					task.wait(S.settle)
					local t0 = now()
					local lastTry = 0
					while S.on and token == runToken and S.doorSignal == sig and now() - t0 < GIVE_UP do
						if strangersPresent() or dodgeMimic() then
							break
						end
						if isOpen(area) then
							if cur and not cur.open then
								cur.open = now()
							end
							break
						end
						if now() - lastTry >= S.retryAfter then
							if lastTry > 0 then
								tp(stand, n)
								S.retries += 1
								if cur then cur.retries += 1 end
							end
							knock()
							if cur and not cur.knock then
								cur.knock = now()
							end
							lastTry = now()
						end
						task.wait()
					end
					if isOpen(area) then
						S.knocks += 1
						S.lastKnockAt = now()
						doneSignal = sig
						if S.leaveAfterKnock then
							task.wait(0.7)
							tp(stand - n * 30)
						end
					end
				end
			end
		end
	end
	if token == runToken then
		S.status = 'off'
	end
end

function S.timing()
	local n, sk, so, sn = 0, 0, 0, 0
	for _, e in ipairs(S.timeline) do
		if e.knock and e.outcome and e.nextDoor then
			n += 1
			sk += e.knock - e.created
			so += e.outcome - e.created
			sn += e.nextDoor - e.created
		end
	end
	if n == 0 then
		print('[TrickOrTreat] no full cycles timed yet')
		return
	end
	print(('[TrickOrTreat] %d doors | knock after CreateDoor %.2fs | outcome %.2fs | next door %.2fs (cycle)'):format(n, sk / n, so / n, sn / n))
end

function S.set(on)
	if on == true and strangersPresent() then
		warn('[TrickOrTreat] not turning on: non-whitelist player in server')
		on = false
	end
	S.on = on == true
	runToken += 1
	if S.on then
		task.spawn(loop, runToken)
	else
		S.status = 'off'
	end
	return S.on
end

function S.unload()
	S.on = false
	runToken += 1
	for _, c in ipairs(S.conns) do
		pcall(function() c:Disconnect() end)
	end
end

print('[TrickOrTreat] loaded ' .. VERSION)
return S
