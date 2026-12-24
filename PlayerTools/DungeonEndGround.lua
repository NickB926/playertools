--[[
	PlayerTools/DungeonEndGround.lua  (dungeon-end-ground-v2-retry)

	When the "Dungeon Completed" rewards screen pops up, puts your character back down on the
	ground under you (you're usually floating over where the mobs were). Re-checks for ~3s in
	case something lifts you back up. Skipped while non-whitelisted players are in the server.

	v2: optional auto retry in the Spooky Dungeon (Retry + Start, 3s after the rewards screen).
	  getgenv().SB2DungeonEndGround.dropNow() / .setAutoRetry(true/false) / .unload()
]]
local VERSION = 'dungeon-end-ground-v9-runs'
local G = getgenv()
if type(G.SB2DungeonEndGround) == 'table' and type(G.SB2DungeonEndGround.unload) == 'function' then
	pcall(G.SB2DungeonEndGround.unload)
end

local Players = game:GetService('Players')
local LP = Players.LocalPlayer
local S = { version = VERSION, alive = true, drops = 0 }
G.SB2DungeonEndGround = S

local function rewardsShown()
	local ok, shown = pcall(function()
		local r = LP.PlayerGui.CardinalUI.PlayerUI.Popups.Dungeon.Rewards
		local o = r
		while o and o:IsA('GuiObject') do
			if not o.Visible then
				return false
			end
			o = o.Parent
		end
		local sg = r:FindFirstAncestorWhichIsA('ScreenGui')
		return sg == nil or sg.Enabled
	end)
	return ok and shown == true
end

local function strangersHere()
	local f = G.SB2ListStrangerPlayers
	if type(f) ~= 'function' then
		return false
	end
	local ok, list = pcall(f)
	return ok and type(list) == 'table' and #list > 0
end

-- Highest solid, visible surface straight below the character.
local function groundBelow(hrp, char)
	local ignore = { char }
	local mobs = workspace:FindFirstChild('Mobs')
	if mobs then
		ignore[#ignore + 1] = mobs
	end
	local start = hrp.Position
	if G.SB2DiveUnderMap == true then
		start = start + Vector3.new(0, 300, 0)
	end
	for _ = 1, 25 do
		local rp = RaycastParams.new()
		rp.FilterType = Enum.RaycastFilterType.Exclude
		rp.FilterDescendantsInstances = ignore
		local hit = workspace:Raycast(start, Vector3.new(0, -3000, 0), rp)
		if not hit then
			return nil
		end
		local inst = hit.Instance
		local solid = inst:IsA('Terrain')
			or (inst:IsA('BasePart') and inst.CanCollide and inst.Transparency < 0.95)
		if solid then
			return hit.Position
		end
		ignore[#ignore + 1] = inst
	end
	return nil
end

local function dropToGround(reason)
	local char = LP.Character
	local hrp = char and char:FindFirstChild('HumanoidRootPart')
	local hum = char and char:FindFirstChildOfClass('Humanoid')
	if not (hrp and hum) then
		return false
	end
	local ground = groundBelow(hrp, char)
	if not ground then
		return false
	end
	local standY = ground.Y + hum.HipHeight + hrp.Size.Y / 2 + 0.2
	if hrp.Position.Y - standY < 2 then
		return true -- already on the ground
	end
	local lk = hrp.CFrame.LookVector
	local flat = Vector3.new(lk.X, 0, lk.Z)
	flat = flat.Magnitude > 0.05 and flat.Unit or Vector3.new(0, 0, -1)
	local pos = Vector3.new(hrp.Position.X, standY, hrp.Position.Z)
	pcall(function()
		hrp.Anchored = false
		hrp.AssemblyLinearVelocity = Vector3.zero
		hrp.AssemblyAngularVelocity = Vector3.zero
		char:PivotTo(CFrame.lookAt(pos, pos + flat))
	end)
	S.drops += 1
	S.lastDrop = os.date('%H:%M:%S') .. ' ' .. tostring(reason)
	print(('[DungeonEndGround] dropped to ground (%s), y=%.0f'):format(tostring(reason), standY))
	return true
end
S.dropNow = function()
	return dropToGround('manual')
end

-- ------------------------------------------------------------- Auto retry (Spooky Dungeon)
-- Retry in the game just shows the Start screen again; Start sends
-- Event:FireServer('UniqueFloorTypes', {'Dungeons', 'Start'}). We do both, the game's way.
local SPOOKY_PLACE = 90146846345660
local RETRY_FILE = 'PlayerTools/spooky_autoretry.txt'
S.retryDelay = 0.3 -- seconds after the rewards screen
S.autoRetry = false
pcall(function()
	if isfile(RETRY_FILE) then
		S.autoRetry = tostring(readfile(RETRY_FILE)):gsub('%s+', '') == 'true'
	end
end)
S.setAutoRetry = function(on)
	S.autoRetry = on == true
	pcall(writefile, RETRY_FILE, S.autoRetry and 'true' or 'false')
end

-- v3: the old "started?" check also looked at DungeonTimeLimitFormatted, which can still be set from
-- the run that just ended, so it stopped after one (too early) Start. Now: press Retry, then press the
-- "Start Dungeon" button (Popups.Dungeon.Start) like a click until the start countdown shows up.
local function dungeonUI()
	local ok, ui = pcall(function()
		return LP.PlayerGui.CardinalUI.PlayerUI.Popups.Dungeon
	end)
	return ok and ui or nil
end

local function countdownOn()
	return workspace:GetAttribute('DungeonCountdown') ~= nil
end

local function clickButton(btn)
	local fired = 0
	pcall(function()
		for _, c in ipairs(getconnections(btn.MouseButton1Click)) do
			c:Fire()
			fired += 1
		end
	end)
	return fired
end

-- Auto retry is on, and the number of runs picked in SpookyRuns.lua is not done yet
local function wanted()
	local r = G.SB2SpookyRuns
	return S.autoRetry and not (type(r) == 'table' and type(r.blocked) == 'function' and r.blocked())
end

local retrying = false
local function autoRetry()
	if retrying or not wanted() or game.PlaceId ~= SPOOKY_PLACE then
		return
	end
	retrying = true
	task.spawn(function()
		task.wait(tonumber(S.retryDelay) or 0.3)
		local t0 = os.clock()
		local presses = 0
		while S.alive and wanted() and os.clock() - t0 < 45 do
			if strangersHere() then
				print('[DungeonEndGround] auto retry paused: non-whitelisted player in server')
				break
			end
			if countdownOn() then
				print(('[DungeonEndGround] auto retry: dungeon countdown started (%d Start presses)'):format(presses))
				break
			end
			local ui = dungeonUI()
			local rewards = ui and ui:FindFirstChild('Rewards')
			local start = ui and ui:FindFirstChild('Start')
			if rewards and rewards.Visible and rewardsShown() then
				-- Retry: the game's own handler puts the Start Dungeon screen back
				local retry = rewards:FindFirstChild('Retry')
				if retry then
					local n = clickButton(retry)
					print(('[DungeonEndGround] auto retry: pressed Retry (%d handlers)'):format(n))
				end
				task.wait(0.1)
			elseif start and start.Visible and ui.Visible then
				-- v6: with Auto party on, wait for the Public party first so others can join this run
				local sp = getgenv().SB2SpookyParty
				if presses == 0 and type(sp) == 'table' and type(sp.ready) == 'function' and not sp.ready() then
					local w0 = os.clock()
					print('[DungeonEndGround] waiting for the Public Spooky party before Start')
					while os.clock() - w0 < (tonumber(S.partyWaitMax) or 12) and not sp.ready() and wanted() do
						task.wait(0.2)
					end
					if not wanted() then
						break
					end
				end
				presses += 1
				if clickButton(start) == 0 then
					pcall(function()
						game:GetService('ReplicatedStorage').Event:FireServer('UniqueFloorTypes', { 'Dungeons', 'Start' })
					end)
				end
				S.lastRetry = os.date('%H:%M:%S')
				print(('[DungeonEndGround] auto retry: pressed Start Dungeon (%d)'):format(presses))
				-- give the server a moment before pressing again
				local w = os.clock()
				while os.clock() - w < 1.5 and not countdownOn() do
					task.wait(0.1)
				end
			else
				task.wait(0.1)
			end
		end
		retrying = false
	end)
end
S.retryNow = function()
	local was = S.autoRetry
	S.autoRetry = true
	autoRetry()
	S.autoRetry = was
end

-- v5: also when the Start Dungeon screen is just sitting there (fresh join, failed run, etc.).
local function startScreenIdle()
	if countdownOn() or workspace:GetAttribute('DungeonTimeLimitFormatted') ~= nil then
		return false
	end
	local ui = dungeonUI()
	local start = ui and ui:FindFirstChild('Start')
	local rewards = ui and ui:FindFirstChild('Rewards')
	return ui ~= nil and ui.Visible and start ~= nil and start.Visible and not (rewards and rewards.Visible)
end
S.startIdleDelay = 1 -- seconds the Start screen has to sit there before it's pressed
local idleSince = nil

-- v7: run ended but the game showed neither the rewards screen nor Start (lag / a missed
-- end message): nothing to press. After 5s of that, run the game's own Retry handler, which
-- puts the Start screen back in this server (no teleport); the idle check then presses Start.
local function stuckNoScreen()
	if countdownOn() or workspace:GetAttribute('DungeonTimeLimitFormatted') ~= nil then
		return false
	end
	local ui = dungeonUI()
	if not ui then
		return false
	end
	for _, n in ipairs({ 'Start', 'Rewards', 'Countdown', 'Info' }) do
		local c = ui:FindFirstChild(n)
		if c and c.Visible then
			return false
		end
	end
	return true
end
local stuckSince = nil
local rewardsIdleSince = nil
local wasShown = rewardsShown()
task.spawn(function()
	while S.alive do
		if wanted() and not S.noIdleStart and game.PlaceId == SPOOKY_PLACE and not retrying and startScreenIdle() then
			idleSince = idleSince or os.clock()
			if os.clock() - idleSince >= (tonumber(S.startIdleDelay) or 1) then
				idleSince = nil
				print('[DungeonEndGround] Start Dungeon screen is up — pressing it')
				autoRetry()
			end
		else
			idleSince = nil
		end
		if wanted() and game.PlaceId == SPOOKY_PLACE and not retrying and stuckNoScreen() then
			stuckSince = stuckSince or os.clock()
			if os.clock() - stuckSince >= 5 then
				stuckSince = nil
				local ui = dungeonUI()
				local btn = ui and ui:FindFirstChild('Rewards') and ui.Rewards:FindFirstChild('Retry')
				local n = btn and clickButton(btn) or 0
				print(('[DungeonEndGround] run ended with no rewards/Start screen — ran Retry (%d handlers)'):format(n))
			end
		else
			stuckSince = nil
		end
		local shown = rewardsShown()
		-- v8: the game flashes the rewards screen at the START of a run too, so "it just appeared"
		-- could already be used up when the real one shows at the end, and Retry never got pressed.
		-- Now also: rewards up, no countdown, no run timer (run over) for 1.5s -> Retry + Start.
		if shown and wanted() and game.PlaceId == SPOOKY_PLACE and not retrying and not countdownOn()
			and workspace:GetAttribute('DungeonTimeLimitFormatted') == nil
		then
			rewardsIdleSince = rewardsIdleSince or os.clock()
			if os.clock() - rewardsIdleSince >= 1.5 then
				rewardsIdleSince = nil
				print('[DungeonEndGround] rewards screen is up and the run is over — Retry + Start')
				autoRetry()
			end
		else
			rewardsIdleSince = nil
		end
		if shown and not wasShown then
			autoRetry()
			if strangersHere() then
				print('[DungeonEndGround] rewards screen up, but non-whitelisted players are here; staying put')
			else
				task.spawn(function()
					dropToGround('rewards screen')
					-- Re-snap a few times in case a farm/hover loop lifts you back up.
					for _ = 1, 6 do
						task.wait(0.5)
						if not S.alive or not rewardsShown() then
							break
						end
						dropToGround('re-check')
					end
				end)
			end
		end
		wasShown = shown
		task.wait(0.1)
	end
end)

function S.unload()
	S.alive = false
end

print('[DungeonEndGround] loaded ' .. VERSION)
return S
