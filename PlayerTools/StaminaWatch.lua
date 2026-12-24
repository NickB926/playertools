--[[
	PlayerTools/StaminaWatch.lua  (stamina-watch-v4)

	Shows a stamina bar + number over every player's head, and flags other players who roll
	or sprint without spending stamina.

	Stamina is server-tracked and replicates as Character.Entity.Stamina (0-100). A roll costs
	about 10 and sprinting drains about 5 a tick, so a normal player's value visibly drops.
	For each other player this watches:
	  - rolls: a horizontal speed burst well above their walk speed (RollPower itself doesn't
	    replicate, the burst does)
	  - sprints: the SprintTrail on their feet turning on (replicates)
	An action is "free" if their stamina doesn't drop within a short window after it, or if
	they do it with stamina already at ~0. After enough free actions (and most of their recent
	actions free) the player is flagged: red tag over their head, a notification and a print.

	  getgenv().SB2StaminaWatch.set(false)      -- off
	  getgenv().SB2StaminaWatch.report()        -- print every tracked player's counts
	  getgenv().SB2StaminaWatch.flagged         -- { [name] = reason }
]]
local VERSION = 'stamina-watch-v4'
local G = getgenv()
local Players = game:GetService('Players')
local RunService = game:GetService('RunService')
local LP = Players.LocalPlayer

local S = G.SB2StaminaWatch
if type(S) == 'table' and type(S.set) == 'function' then
	pcall(S.set, false)
end
S = { version = VERSION, on = false, flagged = {}, stats = {} }
G.SB2StaminaWatch = S

-- Tuning
local ROLL_SPEED = 44 -- horizontal studs/s that counts as a roll burst
local ROLL_OVER_WALK = 1.7 -- and at least this many times their WalkSpeed
local ROLL_GAP = 0.7 -- seconds before another burst counts as a new roll
local CHECK_WINDOW = 0.9 -- seconds to wait for the stamina drop after a roll
local LOOKBACK = 0.7 -- seconds before a roll's speed burst to start counting the stamina drop
local SPRINT_CHECK = 1.5 -- seconds of continuous sprint before judging it
local DROP_NEEDED = 3 -- stamina points that count as "it was spent"
local EMPTY_AT = 3 -- stamina at or below this counts as empty
local FLAG_FREE = 4 -- free actions needed before flagging
local FLAG_RATIO = 0.7 -- of the last RECENT actions, this share must be free
local RECENT = 10

local token = 0
local conns = {}

local function notify(msg)
	print('[StaminaWatch] ' .. msg)
	pcall(function()
		local lib = G.SB2PlayerToolsLibrary
		if lib and type(lib.Notify) == 'function' then
			lib:Notify(msg, 6)
		end
	end)
end

local function staminaOf(char)
	local e = char and char:FindFirstChild('Entity')
	local s = e and e:FindFirstChild('Stamina')
	if s and (s:IsA('IntConstrainedValue') or s:IsA('NumberValue') or s:IsA('IntValue')) then
		return s
	end
	return nil
end

-- SB2 keeps real health in Entity.Health; the Humanoid's health stays up when a player dies,
-- and the dead body gets flung around (which looked like rolls that cost no stamina).
local function aliveOf(char, hum)
	local e = char and char:FindFirstChild('Entity')
	local h = e and e:FindFirstChild('Health')
	if h then
		local ok, v = pcall(function()
			return h.Value
		end)
		if ok and type(v) == 'number' then
			return v > 0
		end
	end
	return hum ~= nil and hum.Health > 0
end

local SETTLE = 3 -- seconds to ignore a player after they spawn, respawn or get revived

local function sprintOn(char)
	for _, footName in ipairs({ 'RightFoot', 'LeftFoot' }) do
		local f = char:FindFirstChild(footName)
		local tr = f and f:FindFirstChild('SprintTrail')
		if tr and tr:IsA('Trail') and tr.Enabled then
			return true
		end
	end
	return false
end

-- Over every player's head: a stamina bar with the number, and a red NO STAMINA USE line
-- under it once that player is flagged.
local function displayFor(p, stam)
	local char = p.Character
	local head = char and char:FindFirstChild('Head')
	if not head then
		return
	end
	local bb = head:FindFirstChild('SB2StaminaWatchTag')
	if not bb then
		bb = Instance.new('BillboardGui')
		bb.Name = 'SB2StaminaWatchTag'
		bb.Size = UDim2.fromOffset(110, 34)
		bb.StudsOffset = Vector3.new(0, 3.4, 0)
		bb.AlwaysOnTop = true
		bb.LightInfluence = 0
		bb.MaxDistance = 250
		local back = Instance.new('Frame')
		back.Name = 'Back'
		back.Size = UDim2.new(0, 70, 0, 8)
		back.Position = UDim2.fromOffset(0, 4)
		back.BackgroundColor3 = Color3.fromRGB(25, 25, 30)
		back.BorderSizePixel = 0
		back.Parent = bb
		local fill = Instance.new('Frame')
		fill.Name = 'Fill'
		fill.Size = UDim2.fromScale(1, 1)
		fill.BorderSizePixel = 0
		fill.Parent = back
		local num = Instance.new('TextLabel')
		num.Name = 'Num'
		num.Size = UDim2.fromOffset(38, 16)
		num.Position = UDim2.fromOffset(72, 0)
		num.BackgroundTransparency = 1
		num.Font = Enum.Font.GothamBold
		num.TextSize = 13
		num.TextXAlignment = Enum.TextXAlignment.Left
		num.TextColor3 = Color3.new(1, 1, 1)
		num.TextStrokeTransparency = 0.3
		num.Parent = bb
		local flag = Instance.new('TextLabel')
		flag.Name = 'Flag'
		flag.Size = UDim2.fromOffset(110, 16)
		flag.Position = UDim2.fromOffset(0, 17)
		flag.BackgroundTransparency = 1
		flag.Font = Enum.Font.GothamBold
		flag.TextSize = 12
		flag.TextColor3 = Color3.fromRGB(255, 70, 70)
		flag.TextStrokeTransparency = 0.3
		flag.Text = 'NO STAMINA USE'
		flag.Parent = bb
		bb.Parent = head
	end
	local val = stam and stam.Value or 0
	local max = stam and math.max(stam.MaxValue or 100, 1) or 100
	local frac = math.clamp(val / max, 0, 1)
	bb.Back.Fill.Size = UDim2.fromScale(frac, 1)
	bb.Back.Fill.BackgroundColor3 = Color3.fromRGB(255, 70, 70):Lerp(Color3.fromRGB(90, 220, 110), frac)
	bb.Num.Text = stam and tostring(math.floor(val)) or '?'
	bb.Flag.Visible = S.flagged[p.Name] ~= nil
	bb.Enabled = S.on
end

local function clearTags()
	for _, p in ipairs(Players:GetPlayers()) do
		local head = p.Character and p.Character:FindFirstChild('Head')
		local bb = head and head:FindFirstChild('SB2StaminaWatchTag')
		if bb then
			bb:Destroy()
		end
	end
end

-- Biggest fall in stamina (an earlier value minus a later one) among samples since t0,
-- and the highest value seen in that span.
local function biggestDrop(hist, t0)
	local best, peak, run = 0, nil, nil
	for _, h in ipairs(hist) do
		if h[1] >= t0 then
			if peak == nil or h[2] > peak then
				peak = h[2]
			end
			if run == nil or h[2] > run then
				run = h[2]
			elseif run - h[2] > best then
				best = run - h[2]
			end
		end
	end
	return best, peak
end

local function statsFor(p)
	local st = S.stats[p.Name]
	if not st then
		st = { rolls = 0, sprints = 0, free = 0, recent = {}, lastRoll = 0, pending = {}, hist = {}, inBurst = false }
		S.stats[p.Name] = st
	end
	return st
end

local function record(p, st, kind, free, why)
	if kind == 'roll' then
		st.rolls += 1
	else
		st.sprints += 1
	end
	if free then
		st.free += 1
	end
	table.insert(st.recent, free and 1 or 0)
	if #st.recent > RECENT then
		table.remove(st.recent, 1)
	end
	if S.flagged[p.Name] then
		return
	end
	local sum = 0
	for _, v in ipairs(st.recent) do
		sum += v
	end
	if st.free >= FLAG_FREE and #st.recent >= FLAG_FREE and sum / #st.recent >= FLAG_RATIO then
		local reason = ('%d of %d recent %s free (%s)'):format(sum, #st.recent, 'actions', why)
		S.flagged[p.Name] = reason
		notify(('%s rolls/sprints without using stamina: %s'):format(p.Name, reason))
	end
end

local function step()
	local now = os.clock()
	for _, p in ipairs(Players:GetPlayers()) do
		local char = p.Character
		local stam = staminaOf(char)
		pcall(displayFor, p, stam)
		if p ~= LP then
			local hrp = char and char:FindFirstChild('HumanoidRootPart')
			local hum = char and char:FindFirstChildOfClass('Humanoid')
			local st = statsFor(p)
			local alive = hrp and hum and stam and aliveOf(char, hum)
			-- New body or back from dead: start over, and wait SETTLE seconds before judging.
			if not alive or st.char ~= char then
				st.char = char
				st.hist, st.pending = {}, {}
				st.inBurst, st.sprintStart = true, nil -- a roll must start from slow after this
				st.settleUntil = now + SETTLE
			end
			if alive and now < st.settleUntil then
				table.insert(st.hist, { now, stam.Value })
			elseif alive then
				local val = stam.Value
				table.insert(st.hist, { now, val })
				while st.hist[1] and now - st.hist[1][1] > 4 do
					table.remove(st.hist, 1)
				end

				-- Resolve rolls waiting for their stamina drop. The drop often replicates a
				-- moment before the speed burst, so count from LOOKBACK seconds before it.
				for i = #st.pending, 1, -1 do
					local pend = st.pending[i]
					local drop, peak = biggestDrop(st.hist, pend.t - LOOKBACK)
					if drop >= DROP_NEEDED then
						table.remove(st.pending, i)
						record(p, st, 'roll', false, 'spent')
					elseif now - pend.t >= CHECK_WINDOW then
						table.remove(st.pending, i)
						record(p, st, 'roll', true, (peak or val) <= EMPTY_AT and 'rolled at 0 stamina' or 'stamina never dropped')
					end
				end

				-- New roll burst? (one per burst: speed has to fall back below the line first)
				local v = hrp.AssemblyLinearVelocity
				local spd = Vector3.new(v.X, 0, v.Z).Magnitude
				local walk = math.max(hum.WalkSpeed, 8)
				local fast = spd >= ROLL_SPEED and spd >= walk * ROLL_OVER_WALK
				if fast and not st.inBurst and now - st.lastRoll >= ROLL_GAP and not char:FindFirstChildOfClass('Seat') then
					st.lastRoll = now
					table.insert(st.pending, { t = now })
				end
				st.inBurst = fast

				-- Sprint: judge each continuous sprint once it has lasted SPRINT_CHECK seconds.
				if sprintOn(char) then
					if not st.sprintStart then
						st.sprintStart, st.sprintJudged = now, false
					end
					if not st.sprintJudged and now - st.sprintStart >= SPRINT_CHECK then
						st.sprintJudged = true
						local drop, peak = biggestDrop(st.hist, st.sprintStart - LOOKBACK)
						record(p, st, 'sprint', drop < DROP_NEEDED, (peak or val) <= EMPTY_AT and 'sprinted at 0 stamina' or 'stamina never dropped')
					end
				else
					st.sprintStart = nil
				end
			end
		end
	end
end

function S.report()
	for name, st in pairs(S.stats) do
		print(('[StaminaWatch] %s  rolls=%d sprints=%d free=%d%s'):format(name, st.rolls, st.sprints, st.free, S.flagged[name] and ('  FLAGGED: ' .. S.flagged[name]) or ''))
	end
end

function S.set(on)
	on = on == true
	token += 1
	local my = token
	for _, c in ipairs(conns) do
		pcall(function()
			c:Disconnect()
		end)
	end
	table.clear(conns)
	S.on = on
	if not on then
		clearTags()
		return
	end
	local acc = 0
	table.insert(conns, RunService.Heartbeat:Connect(function(dt)
		if my ~= token then
			return
		end
		acc += dt
		if acc < 0.05 then
			return
		end
		acc = 0
		pcall(step)
	end))
	table.insert(conns, Players.PlayerRemoving:Connect(function(p)
		S.stats[p.Name] = nil
	end))
end

return S
