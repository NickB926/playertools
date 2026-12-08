--[[
	PlayerTools/TrickOrTreat.lua  (trick-or-treat-v3)

	Arcadia Trick or Treat event. Only one door at a time has the "Knock" prompt
	(workspace.Doors.DoorArea.Door.ProximityPrompt). This teleports you in front of that
	door, knocks (fires the prompt), waits for the next door, and repeats.

	Mimic: anything named "Mimic" straight under workspace. A door is skipped (waited on)
	while a Mimic is within MIMIC_AVOID of it, and if a Mimic gets that close to you, you're
	teleported away from it.

	Whitelist: won't turn on, and pauses, while a non-whitelisted player is in the server.

	  getgenv().SB2TrickOrTreat.set(true/false)
]]
local VERSION = 'trick-or-treat-v3'
local MIMIC_AVOID = 45 -- studs: keep this far from any Mimic
local KNOCK_WAIT = 6 -- seconds to wait for the next door after a knock
local STAND_OFF = 5 -- studs in front of the door
local RETRY_AFTER = 1 -- seconds: re-knock if the prompt is still enabled (knock ignored)

local G = getgenv()
if type(G.SB2TrickOrTreat) == 'table' and type(G.SB2TrickOrTreat.unload) == 'function' then
	pcall(G.SB2TrickOrTreat.unload)
end

local LP = game:GetService('Players').LocalPlayer
local S = { on = false, version = VERSION, knocks = 0, status = 'off' }
G.SB2TrickOrTreat = S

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

local function activePrompt()
	local doors = workspace:FindFirstChild('Doors')
	if not doors then
		return nil
	end
	for _, x in ipairs(doors:GetDescendants()) do
		if x:IsA('ProximityPrompt') and x.Enabled then
			return x
		end
	end
	return nil
end

-- Where to stand: just outside the door, facing it (opposite side from the alcove floor).
local function standFor(prompt)
	local door = prompt.Parent
	local area = door and door.Parent
	local dp = door and (door:FindFirstChild('Part') or door:FindFirstChildWhichIsA('BasePart', true))
	if not dp then
		return nil
	end
	local floor
	local a = area and area:FindFirstChild('Area')
	for _, x in ipairs(a and a:GetChildren() or {}) do
		if x.Name == 'Floor' and x:IsA('BasePart') and x.Transparency < 1 then
			floor = x
		end
	end
	local n
	local groundY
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
	local stand = Vector3.new(dp.Position.X, groundY + 3.2, dp.Position.Z) - n * STAND_OFF
	return stand, n
end

local function tp(pos, face)
	local hrp = rootPart()
	if not hrp then
		return
	end
	hrp.CFrame = face and CFrame.lookAt(pos, pos + face) or CFrame.new(pos)
	hrp.AssemblyLinearVelocity = Vector3.zero
end

-- If a Mimic is close, jump away from it. Returns true if we had to move.
local function dodgeMimic()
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

local function knock(prompt)
	if type(fireproximityprompt) == 'function' then
		fireproximityprompt(prompt)
	else
		prompt:InputHoldBegin()
		task.wait(prompt.HoldDuration + 0.05)
		prompt:InputHoldEnd()
	end
end

local runToken = 0
local function loop(token)
	while S.on and token == runToken do
		if strangersPresent() then
			S.status = 'paused: non-whitelist player in server'
			task.wait(1)
		else
			dodgeMimic()
			local prompt = activePrompt()
			if not prompt then
				S.status = 'waiting for a door'
				task.wait(0.1)
			else
				local stand, n = standFor(prompt)
				local _, md = nearestMimic(stand or Vector3.zero, mimics())
				if not stand then
					task.wait(0.5)
				elseif md < MIMIC_AVOID then
					S.status = 'Mimic near the door, waiting'
					task.wait(0.5)
				else
					S.status = 'knocking'
					tp(stand, n)
					task.wait(0.25) -- let the server see you at the door, or the knock is ignored
					if S.on and token == runToken and prompt.Parent and prompt.Enabled and not strangersPresent() then
						knock(prompt)
						S.knocks += 1
						S.lastKnockAt = os.clock()
						if S.leaveAfterKnock then
							task.wait(0.7)
							tp(stand - n * 30)
						end
						-- wait for this door to finish, dodging the Mimic meanwhile
						-- v2: the same prompt may just move to the next door, so watch the door,
						-- not the prompt object, and poll fast.
						-- v3: the game disables the prompt once the knock is accepted. If it's still
						-- enabled after RETRY_AFTER, the knock was ignored: step back in and knock again.
						local door = prompt.Parent
						local t0 = os.clock()
						local lastTry = os.clock()
						while S.on and token == runToken and os.clock() - t0 < KNOCK_WAIT do
							task.wait(0.05)
							-- someone off the whitelist joined: stop right here, no more teleports
							if strangersPresent() then
								break
							end
							if dodgeMimic() then
								break
							end
							local p2 = activePrompt()
							if not p2 or p2.Parent ~= door then
								break
							end
							if os.clock() - lastTry >= RETRY_AFTER and not strangersPresent() then
								tp(stand, n)
								task.wait(0.15)
								knock(p2)
								S.retries = (S.retries or 0) + 1
								lastTry = os.clock()
							end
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
end

print('[TrickOrTreat] loaded ' .. VERSION)
return S
