-- StatueHoldE.lua  -  standalone "hold E on the dungeon statues"
-- Taken from ForgeTools (holdNearestPrompt). Nothing else from ForgeTools is in here.
--
-- What it does: inside a dungeon run, on the statue steps (PillarCharge / PillarCore / Activate),
-- it holds E on the statue closest to YOU that is in reach (not the marked one). Lion-puzzle
-- prompts are left alone. By default it does not move you; walk near a statue and it does the hold.
-- It also skips the dungeon cutscenes (presses the game's own Skip as soon as it shows up).
--
-- F7 = on/off.  Run the script again = the old copy stops and a fresh one starts.

local WALK_TO_STATUE = false -- true = also walk to the closest statue (normal walking, no teleport)
local AUTO_SKIP_CUTSCENES = true -- false = leave the cutscenes alone
local TOGGLE_KEY = Enum.KeyCode.F7

local Players = game:GetService('Players')
local UIS = game:GetService('UserInputService')
local RS = game:GetService('ReplicatedStorage')
local LocalPlayer = Players.LocalPlayer

-- stop an older copy
if _G.StatueHoldE and _G.StatueHoldE.stop then
	pcall(_G.StatueHoldE.stop)
end
local me = { on = true, alive = true }
_G.StatueHoldE = me

local STEP_KINDS = { PillarCharge = true, PillarCore = true, Activate = true }

local DUN
pcall(function()
	DUN = require(RS.Shared.Data.Dungeon)
end)

local function stepKind()
	local name = workspace:GetAttribute('DungeonRun')
	if not name then
		return nil
	end
	local n = tonumber(workspace:GetAttribute('DungeonStep')) or 0
	local cfg = DUN and DUN.Dungeons and DUN.Dungeons[name]
	local st = cfg and cfg.Steps and cfg.Steps[n]
	return st and st.Type or '?'
end

local function posOf(x)
	if not x then
		return nil
	end
	if x:IsA('BasePart') then
		return x.Position
	elseif x:IsA('Attachment') then
		return x.WorldPosition
	elseif x:IsA('Model') then
		local ok, cf = pcall(x.GetPivot, x)
		return ok and cf.Position or nil
	end
	return nil
end

local function root()
	local c = LocalPlayer.Character
	local hrp = c and c:FindFirstChild('HumanoidRootPart')
	local hum = c and c:FindFirstChildOfClass('Humanoid')
	if hrp and hum and hum.Health > 0 then
		return hrp, hum
	end
end

local tries = setmetatable({}, { __mode = 'k' }) -- prompts already pressed: try others first

local function nearestStatue(hrp)
	local lv = workspace:FindFirstChild('RaidLevels')
	if not lv then
		return nil
	end
	local from = hrp.Position -- closest to you, not the marked one
	local best, bestD
	for _, d in ipairs(lv:GetDescendants()) do
		if d:IsA('ProximityPrompt') and d.Enabled and d.Name ~= 'DungeonLion' then
			local pp = posOf(d.Parent)
			if pp then
				local dd = (pp - from).Magnitude + (tries[d] or 0) * 15
				if not bestD or dd < bestD then
					best, bestD = d, dd
				end
			end
		end
	end
	return best
end

local function holdE(p)
	tries[p] = (tries[p] or 0) + 1
	local ok = false
	if fireproximityprompt then
		ok = pcall(fireproximityprompt, p)
	end
	if not ok then
		pcall(function()
			p:InputHoldBegin()
			task.wait((tonumber(p.HoldDuration) or 0) + 0.2)
			p:InputHoldEnd()
		end)
	end
end

local conn = UIS.InputBegan:Connect(function(input, gp)
	if gp or input.KeyCode ~= TOGGLE_KEY then
		return
	end
	me.on = not me.on
	print('[StatueHoldE] ' .. (me.on and 'ON' or 'OFF'))
end)

-- Auto skip cutscenes: the game's Skip button (PlayerGui.DungeonCutsceneSkip) sends
-- RaidService:SkipCutscene(); send the same thing the moment that button appears.
local skipConn
local function skipCutscene()
	task.spawn(function()
		task.wait(0.3)
		local ok, Knit = pcall(require, RS.Shared.Packages.Knit)
		local svc = ok and Knit.GetService('RaidService')
		if svc and svc.SkipCutscene then
			pcall(function()
				local r = svc:SkipCutscene()
				if type(r) == 'table' and r.catch then
					r:catch(function() end)
				end
			end)
			print('[StatueHoldE] skipped a cutscene')
		end
	end)
end
if AUTO_SKIP_CUTSCENES then
	local pg = LocalPlayer:WaitForChild('PlayerGui')
	skipConn = pg.ChildAdded:Connect(function(c)
		if me.on and c.Name == 'DungeonCutsceneSkip' then
			skipCutscene()
		end
	end)
	if pg:FindFirstChild('DungeonCutsceneSkip') then
		skipCutscene()
	end
end

function me.stop()
	me.alive = false
	pcall(function()
		conn:Disconnect()
	end)
	pcall(function()
		skipConn:Disconnect()
	end)
end

task.spawn(function()
	print('[StatueHoldE] running - F7 toggles')
	while me.alive do
		task.wait(0.3)
		if me.on and STEP_KINDS[stepKind() or ''] then
			local hrp, hum = root()
			local p = hrp and nearestStatue(hrp)
			if p then
				local pp = posOf(p.Parent)
				local reach = math.max(4, (tonumber(p.MaxActivationDistance) or 10) - 2)
				local dist = (pp - hrp.Position).Magnitude
				if dist <= reach then
					local label = (p.ObjectText ~= '' and p.ObjectText) or p.Parent.Name
					print(('[StatueHoldE] holding E at %s'):format(label))
					holdE(p)
					task.wait(0.3)
				elseif WALK_TO_STATUE then
					hum:MoveTo(pp)
				end
			end
		end
	end
end)
