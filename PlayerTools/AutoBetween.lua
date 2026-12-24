--[[
	AutoBetween.lua — standalone Between auto-runner.
	  • Creates the Between party and starts a run as soon as possible (any floor / lobby),
	    chains the next run when one ends, restarts after a wipe.
	  • PlayerTools' auto dodge (AutoFloorDodge.lua).
	  • Whitelist: ignored since v58 (only used for tracer colors and to block banning people on it).
	  • Pyrixl only: sends the mod command ResetMobs;@all by itself on the thunder (Tempest)
	    wave, the Rift wave, the Bob wave, the Wisp wave and on Rubricatus (see "Auto ResetMobs" below).
	    v26: also on every new group of mobs that spawns in a run, and only while everyone in the
	    server is whitelisted.
	  • Players tab: spectate, view inventory, join user, load profile, ban time, ban (BetweenModTools.lua).
	Needs in workspace/PlayerTools: AtaraxiaLibrary.lua, BetweenParty.lua, AutoFloorDodge.lua,
	BetweenModTools.lua (without it only the Players tab is missing).
	Autoload: autoexec/02_autobetween.lua (Pyrixl only; any other account refuses to load it).
]]

local BUILD = 'auto-between-v60-savetentacles'
local G = getgenv()
local compile = loadstring or load

if not game:IsLoaded() then
	game.Loaded:Wait()
end
local Players = game:GetService('Players')
local RunService = game:GetService('RunService')
local ReplicatedStorage = game:GetService('ReplicatedStorage')
local HttpService = game:GetService('HttpService')
local LocalPlayer = Players.LocalPlayer
while not LocalPlayer do
	task.wait()
	LocalPlayer = Players.LocalPlayer
end

-- Pyrixl only (user request): any other account refuses to load it, however it is started.
if LocalPlayer.UserId ~= 475975042 then
	warn('[AutoBetween] Pyrixl only — not loading on ' .. LocalPlayer.Name)
	return
end

-- Never beside PlayerTools (it has its own copies of all of this).
do
	local ptGui = G.SB2PlayerToolsGui
	if (typeof(ptGui) == 'Instance' and ptGui.Parent ~= nil) or G.SB2PlayerToolsLoading == true then
		warn('[AutoBetween] PlayerTools is running on this account — not loading')
		return
	end
end

-- Reload: tear the previous copy down first.
if type(G.SB2AutoBetweenUnload) == 'function' then
	pcall(G.SB2AutoBetweenUnload)
end
G.SB2AutoBetweenLoaded = true

-- Same join log as PlayerTools (JL chip, top right). First thing loaded so it misses as little as
-- possible; it queues itself for the next floor. Does nothing if it is already up.
pcall(function()
	if G.SB2JoinLogsGui and G.SB2JoinLogsGui.Parent then
		return
	end
	local fn = (loadstring or load)(readfile('PlayerTools/JoinLogsEarly.lua'), '=JoinLogsEarly.lua')
	if fn then
		fn()
	end
end)
G.SB2AutoBetweenBuild = BUILD

-- Per-account files (several accounts share this PC's workspace).
local ACCT = string.lower(tostring(LocalPlayer.Name)):gsub('[^%w_]', '')
G.SB2AcctFileTag = ACCT
local SETTINGS_PATH = 'PlayerTools/autobetween_' .. ACCT .. '.json'

local function readJson(path)
	local ok, data = pcall(function()
		return HttpService:JSONDecode(readfile(path))
	end)
	return ok and type(data) == 'table' and data or nil
end
local settings = readJson(SETTINGS_PATH) or {}
if settings.autoStart == nil then
	settings.autoStart = true
end
if type(settings.difficulty) ~= 'string' then
	settings.difficulty = 'Auto'
end
if settings.autoload == nil then
	settings.autoload = true
end
local function saveSettings()
	pcall(writefile, SETTINGS_PATH, HttpService:JSONEncode(settings))
end
saveSettings()

local conns = {}
local function track(c)
	conns[#conns + 1] = c
	return c
end
local alive = true

---------------------------------------------------------------------------
-- Whitelist (same rules as PlayerTools: built-in UserIds + PlayerTools/whitelist.txt)
---------------------------------------------------------------------------
-- v58: AutoBetween ignores the whitelist: nobody pauses anything and nobody gets kicked from the party.
-- The list is still loaded for tracer colors and for the ban button (it refuses to ban people on it).
-- The helper files read this flag; PlayerTools clears it when it loads on the same client.
G.SB2ABIgnoreWhitelist = true
local isOwnAlt, listStrangers
do
	local BUILTIN_WHITELIST = {
		[105008790] = true, -- NickB926
		[58534583] = true, -- NickB925
		[5629930206] = true, -- NickB910
		[2948744565] = true, -- NickB929
		[2567665744] = true, -- NickB928
		[1781632332] = true, -- dyildolover (often roblox_user_1781632332)
		[475975042] = true, -- Pyrixl
		[5512085079] = true, -- 4maug (was Formauglejuregiant)
		[3851863758] = true, -- iSweatBadges
		[4212822041] = true, -- marriel_lee
		[7519173184] = true, -- TworzTheAncientTree
		[5667361490] = true, -- TworzLeAncientTree
		[8026129747] = true, -- SimplyPeek
		[9461039114] = true, -- SimpIyLeek
		[9665540384] = true, -- SFlTST
		[9687273225] = true, -- xKilluaXx124
		[571865792] = true, -- XxBluepok
		[11416094898] = true, -- Da_TheDemeanor
		[11416160497] = true, -- Ra_TheEnlightener
		[11416154884] = true, -- Ka_TheMischief
		[11416179129] = true, -- Z4_TheEldest
		[11416183253] = true, -- Wa_TheCurious
		[11025682106] = true, -- SB2ButOnlyTrading
		[285463210] = true, -- 62qx
		[1099119770] = true, -- aormai
		[9551801] = true, -- GreyGhosta
	}

	-- Shared with PlayerTools (same getgenv tables), so whitelists carry over both ways:
	-- anyone PlayerTools whitelisted this session (Add to whitelist box, names that resolved
	-- when they joined) stays whitelisted here, also across AutoBetween reloads.
	local extra = type(G.SB2OwnAltUserIds) == 'table' and G.SB2OwnAltUserIds or {}
	G.SB2OwnAltUserIds = extra
	for id in pairs(BUILTIN_WHITELIST) do
		extra[id] = true
	end
	local pending = type(G.SB2WhitelistPendingNames) == 'table' and G.SB2WhitelistPendingNames or {}
	G.SB2WhitelistPendingNames = pending
	local function isOwnAltId(uid)
		uid = tonumber(uid)
		if uid == nil then
			return false
		end
		if BUILTIN_WHITELIST[uid] == true or extra[uid] == true then
			return true
		end
		local shared = rawget(G, 'SB2OwnAltUserIds') -- in case PlayerTools swapped the table
		return type(shared) == 'table' and shared[uid] == true
	end
	G.SB2IsOwnAltId = isOwnAltId
	if type(G.SB2AddOwnAltUserId) ~= 'function' then
		G.SB2AddOwnAltUserId = function(uid)
			uid = tonumber(uid)
			if not uid then
				return false
			end
			extra[uid] = true
			return true
		end
	end
	function isOwnAlt(plr)
		if not plr then
			return false
		end
		if plr == LocalPlayer then
			return true
		end
		if isOwnAltId(plr.UserId) then
			return true
		end
		local stub = string.lower(tostring(plr.Name)):match('^roblox_user_(%d+)$')
		return stub ~= nil and isOwnAltId(tonumber(stub))
	end
	G.SB2IsOwnAlt = isOwnAlt
	local function addToken(token)
		token = tostring(token or ''):gsub('^%s+', ''):gsub('%s+$', ''):gsub('^@', '')
		if token == '' then
			return
		end
		local id = tonumber(token)
		if id then
			extra[id] = true
			return
		end
		for _, plr in ipairs(Players:GetPlayers()) do
			if string.lower(plr.Name) == string.lower(token) or string.lower(plr.DisplayName) == string.lower(token) then
				extra[plr.UserId] = true
				return
			end
		end
		local ok, uid = pcall(function()
			return Players:GetUserIdFromNameAsync(token)
		end)
		if ok and tonumber(uid) then
			extra[tonumber(uid)] = true
		else
			pending[string.lower(token)] = true
		end
	end
	-- Lite build (PlayerTools/_no_whitelist): no whitelist, no pausing, no kicking.
	-- Only ever turn it ON here: PlayerTools_Obsidian also sets it from the per-account list
	-- (_no_whitelist_accounts.txt), and overwriting it with false re-enabled every stranger check.
	local okNoWl, isNoWl = pcall(isfile, 'PlayerTools/_no_whitelist')
	if ('NickB926/playertools/main'):find('-lite/', 1, true) then -- address rewritten by the lite publish
		okNoWl, isNoWl = true, true
	end
	if okNoWl and isNoWl == true then
		G.SB2NoWhitelist = true
	end
	-- whitelist.txt is re-read whenever it changes (v35r), so names added from PlayerTools on
	-- another account (Add to whitelist box) reach this AutoBetween without a reload.
	local lastWlBody = nil
	local doneNames = {}
	local function applyPendingToServer()
		for _, plr in ipairs(Players:GetPlayers()) do
			if pending[string.lower(plr.Name)] or pending[string.lower(plr.DisplayName)] then
				extra[plr.UserId] = true
			end
		end
	end
	local function loadWhitelistFile()
		if G.SB2NoWhitelist then
			return false
		end
		local ok, body = pcall(readfile, 'PlayerTools/whitelist.txt')
		if not ok or type(body) ~= 'string' or body == lastWlBody then
			return false
		end
		lastWlBody = body
		body = body:gsub('\0', '')
		if body:byte(1) == 239 then
			body = body:sub(4)
		end
		local names = {}
		for raw in body:gmatch('[^\r\n]+') do
			local line = raw:gsub('#.*', ''):gsub('^%s+', ''):gsub('%s+$', '')
			if line ~= '' then
				for token in line:gmatch('[^,;%s]+') do
					if tonumber((token:gsub('^@', ''))) then
						addToken(token) -- UserIds: whitelisted right away
					elseif not doneNames[string.lower(token)] then
						doneNames[string.lower(token)] = true
						names[#names + 1] = token
					end
				end
			end
		end
		-- Usernames need a web lookup: do those in the background.
		task.spawn(function()
			for _, token in ipairs(names) do
				addToken(token)
			end
			applyPendingToServer()
		end)
		return true
	end
	pcall(loadWhitelistFile)
	G.SB2AutoBetweenReloadWhitelist = loadWhitelistFile
	task.spawn(function()
		while alive do
			task.wait(3)
			if alive then
				pcall(loadWhitelistFile)
			end
		end
	end)
	-- Pending names (from PlayerTools or the file) for players already in this server.
	for _, plr in ipairs(Players:GetPlayers()) do
		if pending[string.lower(plr.Name)] or pending[string.lower(plr.DisplayName)] then
			extra[plr.UserId] = true
		end
	end
	track(Players.PlayerAdded:Connect(function(plr)
		if pending[string.lower(plr.Name)] or pending[string.lower(plr.DisplayName)] then
			extra[plr.UserId] = true
		end
	end))
	function listStrangers()
		local out = {}
		if G.SB2ABIgnoreWhitelist or G.SB2NoWhitelist then
			return out
		end
		for _, plr in ipairs(Players:GetPlayers()) do
			if not isOwnAlt(plr) then
				out[#out + 1] = plr
			end
		end
		return out
	end
	G.SB2ListStrangerPlayers = listStrangers
	G.SB2OtherPlayersPresent = function()
		return #listStrangers() > 0
	end
end

---------------------------------------------------------------------------
-- Character helpers the dodge expects from PlayerTools (trimmed versions)
---------------------------------------------------------------------------
local function getMyCharacterModel()
	return LocalPlayer.Character
end
local function getMyBringPart()
	local c = LocalPlayer.Character
	return c and (c:FindFirstChild('HumanoidRootPart') or c:FindFirstChild('UpperTorso'))
end
local function isLocalAlive()
	local c = LocalPlayer.Character
	local h = c and c:FindFirstChildOfClass('Humanoid')
	return h ~= nil and h.Health > 0
end
local Library -- set below
local function isToggleOn(name)
	local t = Library and Library.Toggles and Library.Toggles[name]
	return type(t) == 'table' and t.Value == true
end

G.SB2WaveDefensePlace = tostring(game.PlaceId) == '121252145396212'
G.SB2SetAnchorLockCF = function() end
G.SB2BeginAnchorReplicate = function() end

do
	-- Hover hold: a zero LinearVelocity on the root cancels gravity while the dodge has you in the air.
	pcall(function()
		if type(G.SB2NoCollideStop) == 'function' then
			G.SB2NoCollideStop()
		end
	end)
	pcall(function()
		if G.SB2DiveLinVel then
			G.SB2DiveLinVel:Destroy()
		end
	end)
	local lv = Instance.new('LinearVelocity')
	lv.Name = 'SB2DiveLinVel'
	lv.MaxForce = 1e5
	lv.VectorVelocity = Vector3.zero
	lv.RelativeTo = Enum.ActuatorRelativeTo.World
	G.SB2DiveLinVel = lv
	G.SB2DiveEnsureFlyAttachment = function(hrp)
		if not hrp then
			return nil
		end
		local att = hrp:FindFirstChild('SB2FlyAtt')
		if not att then
			att = Instance.new('Attachment')
			att.Name = 'SB2FlyAtt'
			att.Parent = hrp
		end
		return att
	end
	G.SB2DiveBlinkTeleport = function(hrp, dest, lookAt)
		if not hrp or not hrp.Parent or typeof(dest) ~= 'Vector3' then
			return false
		end
		pcall(function()
			hrp.Anchored = false
			hrp.AssemblyLinearVelocity = Vector3.zero
			hrp.AssemblyAngularVelocity = Vector3.zero
			local cf = CFrame.new(dest)
			if typeof(lookAt) == 'Vector3' then
				local flat = Vector3.new(lookAt.X - dest.X, 0, lookAt.Z - dest.Z)
				if flat.Magnitude >= 0.08 then
					cf = CFrame.lookAt(dest, dest + flat.Unit)
				end
			end
			hrp.CFrame = cf
			lv.VectorVelocity = Vector3.zero
			lv.Attachment0 = G.SB2DiveEnsureFlyAttachment(hrp)
			lv.Parent = hrp
			G.SB2DivePinPos = dest
		end)
		return true
	end
	-- The hover hold must only be on while the dodge actually has you in the air. Left on
	-- (dodge switched off mid-hover, or a lift that ended), it fights your walking.
	track(RunService.Heartbeat:Connect(function()
		if lv.Parent == nil then
			return
		end
		local dodgeOn = G.SB2AutoFloorDodgeOn == true
		local airAt = tonumber(G.SB2DodgeAirAt) or -math.huge
		if not dodgeOn or os.clock() - airAt > 1 then
			lv.Parent = nil
			lv.Attachment0 = nil
		end
	end))
	G.SB2DiveResetHold = function(pos)
		if typeof(pos) == 'Vector3' then
			G.SB2DivePinPos = pos
		end
	end
	local function upright(cf)
		local p = cf.Position
		local lk = cf.LookVector
		local flat = Vector3.new(lk.X, 0, lk.Z)
		return flat.Magnitude > 0.05 and CFrame.lookAt(p, p + flat.Unit) or CFrame.new(p)
	end
	local pinGen = 0
	local function pinTeleportCFrame(cf, seconds)
		if typeof(cf) ~= 'CFrame' then
			return
		end
		cf = upright(cf)
		local model = LocalPlayer.Character
		local hrp = getMyBringPart()
		if not model or not hrp then
			return
		end
		if G.SB2TpPinActive == true and typeof(G.SB2TpPinCFrame) == 'CFrame'
			and (G.SB2TpPinCFrame.Position - cf.Position).Magnitude < 5
		then
			G.SB2TpPinCFrame = cf
			return
		end
		pinGen += 1
		local gen = pinGen
		G.SB2TpPinActive = true
		G.SB2TpPinCFrame = cf
		local untilT = os.clock() + math.max(0.25, tonumber(seconds) or 0.9)
		pcall(function()
			hrp.Anchored = false
			hrp.AssemblyLinearVelocity = Vector3.zero
			hrp.AssemblyAngularVelocity = Vector3.zero
			model:PivotTo(cf)
		end)
		task.spawn(function()
			while pinGen == gen and os.clock() < untilT and alive do
				RunService.Heartbeat:Wait()
				local root = getMyBringPart()
				local hum = model:FindFirstChildOfClass('Humanoid')
				if not root then
					continue
				end
				local st = hum and hum:GetState()
				if st == Enum.HumanoidStateType.Jumping then
					break
				end
				pcall(function()
					local target = G.SB2TpPinCFrame or cf
					root.AssemblyLinearVelocity = Vector3.zero
					root.AssemblyAngularVelocity = Vector3.zero
					if (root.Position - target.Position).Magnitude > 0.6 then
						model:PivotTo(target)
					end
				end)
			end
			if pinGen == gen then
				G.SB2TpPinActive = false
				G.SB2TpPinCFrame = nil
			end
		end)
	end
	G.SB2PinTeleportCFrame = pinTeleportCFrame
	G.SB2MoveCharacter = function(cf, seconds)
		if typeof(cf) ~= 'CFrame' then
			return
		end
		local hrp = getMyBringPart()
		if not hrp then
			return
		end
		if (hrp.Position - cf.Position).Magnitude < 6 then
			return
		end
		pinTeleportCFrame(cf, tonumber(seconds) or 0.55)
	end
end

---------------------------------------------------------------------------
-- Floor circle / telegraph finders (lifted from PlayerTools' event-dive code)
---------------------------------------------------------------------------
do
	local DIVE_CIRCLE_DODGE = true
	local DIVE_TELE_NEAR = 160
	local DIVE_TELE_CACHE_SEC = 0.9
	local DIVE_DODGE_RING = 38
	local DIVE_IGNORE_WS = {
		Camera = true, Terrain = true, Characters = true, Mobs = true, Baseplate = true,
		['AntiFall-Maze'] = true, SweepingStrike = true, Bat = true, ActiveBats = true,
		Trail = true, SoulLightning = true, Meteor = true, Soul = true, Whirlpool = true,
		Lava = true, Indicator = true, Lines = true, Circle = true, EffectHitbox = true,
		Skill = true, SummonPortal = true, TreeEffect = true, CharacterItems = true,
	}
	local diveDashed = setmetatable({}, { __mode = 'k' })
	local diveSeenAt = setmetatable({}, { __mode = 'k' })
	local divePartSample = setmetatable({}, { __mode = 'k' })
	local diveTeleCache = { at = 0, hits = {}, origin = nil, nearR = 0 }
	local diveAoeGoal = nil
	local diveCircleScanAt = 0
	local diveLastCluster = nil
	local diveYaw = (((tonumber(LocalPlayer.UserId) or 1) % 12) / 12) * math.pi * 2
	local function clampNearCluster(pos)
		return pos
	end
		local function nameLooksTelegraph(name)
			local n = string.lower(tostring(name or ''))
			if n == '' or n == 'humanoidrootpart' or n == 'torso' or n == 'head' then
				return false
			end
			return string.find(n, 'hitbox', 1, true)
				or string.find(n, 'warn', 1, true)
				or string.find(n, 'indicat', 1, true)
				or string.find(n, 'aoe', 1, true)
				or string.find(n, 'circle', 1, true)
				or string.find(n, 'ring', 1, true)
				or string.find(n, 'nuke', 1, true)
				or string.find(n, 'gyzer', 1, true)
				or string.find(n, 'geyser', 1, true)
				or string.find(n, 'smash', 1, true)
				or string.find(n, 'stomp', 1, true)
				or string.find(n, 'slam', 1, true)
				or string.find(n, 'blast', 1, true)
				or string.find(n, 'nova', 1, true)
				or string.find(n, 'storm', 1, true)
				or string.find(n, 'laser', 1, true)
				or string.find(n, 'lazer', 1, true)
				or string.find(n, 'beam', 1, true)
				or string.find(n, 'ray', 1, true)
				or string.find(n, 'wave', 1, true)
				or string.find(n, 'charge', 1, true)
				or string.find(n, 'windup', 1, true)
				or string.find(n, 'cast', 1, true)
				or string.find(n, 'fillin', 1, true)
				or string.find(n, 'fadein', 1, true)
				or string.find(n, 'telegraph', 1, true)
				or string.find(n, 'omega', 1, true)
				or string.find(n, 'zone', 1, true)
				or string.find(n, 'pool', 1, true)
				or string.find(n, 'fireball', 1, true)
				or string.find(n, 'projectile', 1, true)
				or string.find(n, 'meteor', 1, true)
				or string.find(n, 'orb', 1, true)
				or string.find(n, 'bolt', 1, true)
				or string.find(n, 'shard', 1, true)
				or string.find(n, 'darkness', 1, true)
				or string.find(n, 'poison', 1, true)
				or string.find(n, 'toxic', 1, true)
				or string.find(n, 'venom', 1, true)
				or string.find(n, 'flame', 1, true)
				or string.find(n, 'inferno', 1, true)
				or string.find(n, 'crimson', 1, true)
				or string.find(n, 'smite', 1, true)
				or string.find(n, 'sinister', 1, true)
				or string.find(n, 'frostflare', 1, true)
				or string.find(n, 'panstorm', 1, true)
				or string.find(n, 'guardian', 1, true)
				or string.find(n, 'enemyskill', 1, true)
		end

		-- Windup / FillIn markers for arena one-shots (strict — avoids idle VFX spam).
		local function nameLooksChargeNuke(name)
			local n = string.lower(tostring(name or ''))
			if n == '' or n == 'humanoidrootpart' or n == 'torso' or n == 'head' then
				return false
			end
			return string.find(n, 'charge', 1, true)
				or string.find(n, 'windup', 1, true)
				or string.find(n, 'fillin', 1, true)
				or string.find(n, 'fadein', 1, true)
				or string.find(n, 'telegraph', 1, true)
				or string.find(n, 'warn', 1, true)
				or string.find(n, 'indicat', 1, true)
				or string.find(n, 'nuke', 1, true)
				or string.find(n, 'omega', 1, true)
				or string.find(n, 'gyzer', 1, true)
				or string.find(n, 'geyser', 1, true)
				or string.find(n, 'lavagyzer', 1, true)
				or string.find(n, 'lavasmash', 1, true)
				or string.find(n, 'enemyskillhitbox', 1, true)
				or string.find(n, 'giantsword', 1, true)
				or string.find(n, 'giantblade', 1, true)
				or (string.find(n, 'sword', 1, true) and string.find(n, 'skill', 1, true))
				or (string.find(n, 'sword', 1, true) and string.find(n, 'hitbox', 1, true))
		end

		local function partLooksProjectile(part, name)
			local n = string.lower(tostring(name or part.Name))
			if string.find(n, 'fireball', 1, true)
				or string.find(n, 'projectile', 1, true)
				or string.find(n, 'meteor', 1, true)
				or string.find(n, 'orb', 1, true)
				or string.find(n, 'bolt', 1, true)
			then
				return true
			end
			local s = part.Size
			local maxS = math.max(s.X, s.Y, s.Z)
			local minS = math.min(s.X, s.Y, s.Z)
			if maxS <= 10 and minS >= 0.8 then
				local vel = part.AssemblyLinearVelocity.Magnitude
				if vel > 18 then
					return true
				end
			end
			return false
		end

		local function partIsBeamish(part, name)
			local n = string.lower(tostring(name or part.Name))
			if string.find(n, 'laser', 1, true)
				or string.find(n, 'lazer', 1, true)
				or string.find(n, 'beam', 1, true)
				or string.find(n, 'ray', 1, true)
				or string.find(n, 'wave', 1, true)
				or string.find(n, 'omega', 1, true)
				or string.find(n, 'dash', 1, true)
			then
				return true
			end
			local s = part.Size
			local axes = { s.X, s.Y, s.Z }
			table.sort(axes)
			return axes[3] >= 18 and axes[3] >= axes[2] * 3.2
		end

		local function partIsGrowingCharge(part)
			if not part or not part:IsA('BasePart') then
				return false
			end
			local s = part.Size
			local mx = math.max(s.X, s.Y, s.Z)
			local vol = s.X * s.Y * s.Z
			local now = os.clock()
			local prev = divePartSample[part]
			divePartSample[part] = { t = now, mx = mx, vol = vol }
			if not prev then
				return false
			end
			local dt = now - (prev.t or now)
			if dt <= 0 or dt > 1.6 then
				return false
			end
			-- FillIn hitboxes swell during the charge window.
			if vol >= (prev.vol or 0) * 1.18 and vol > 40 and mx >= 4 then
				return true
			end
			if mx >= (prev.mx or 0) + 2.5 and mx >= 8 then
				return true
			end
			return false
		end

		local function considerTelegraph(part, into, myChar, origin, opts)
			opts = opts or {}
			if not part or not part:IsA('BasePart') or not part.Parent then
				return
			end
			if myChar and part:IsDescendantOf(myChar) then
				return
			end
			local chargeNamed = nameLooksChargeNuke(part.Name)
				or nameLooksChargeNuke(part.Parent and part.Parent.Name)
			local named = chargeNamed
				or nameLooksTelegraph(part.Name)
				or nameLooksTelegraph(part.Parent and part.Parent.Name)
			-- Nearly invisible FillIn discs still matter while charging.
			if part.Transparency >= (chargeNamed and 0.995 or 0.98) then
				return
			end
			local s = part.Size
			local minSize = chargeNamed and 3 or 6
			if math.max(s.X, s.Y, s.Z) < minSize then
				return
			end
			local nearR = opts.nearR or DIVE_TELE_NEAR
			if origin then
				local dx = part.Position.X - origin.X
				local dz = part.Position.Z - origin.Z
				if (dx * dx + dz * dz) > (nearR * nearR) then
					return
				end
			end
			local growing = partIsGrowingCharge(part)
			-- Solid fixed parts are the arena itself. The Between arena's stone pillars and walls are long
			-- and thin, so they counted as laser beams and pulled you out of every rift (2026-12-23).
			if not named and not growing and part.Anchored and part.CanCollide then
				return
			end
			if not named and not growing and not partIsBeamish(part, part.Name) and not partLooksProjectile(part, part.Name) then
				return
			end
			local skillFx = getgenv().SB2IsSkillFx
			if skillFx and skillFx(part) then
				return
			end
			if not diveSeenAt[part] then
				diveSeenAt[part] = os.clock()
			end
			local beam = partIsBeamish(part, part.Name) or partIsBeamish(part, part.Parent and part.Parent.Name)
			local projectile = partLooksProjectile(part, part.Name) or partLooksProjectile(part, part.Parent and part.Parent.Name)
			if projectile then
				beam = true
			end
			into[#into + 1] = {
				part = part,
				beam = beam,
				charge = chargeNamed or growing,
				growing = growing,
				seenAt = diveSeenAt[part],
			}
		end

		local function collectTelegraphs(opts)
			opts = opts or {}
			local myChar = getMyCharacterModel()
			local origin = opts.origin
			if not origin then
				local hrp = getMyBringPart()
				if hrp then
					origin = hrp.Position
				elseif diveLastCluster then
					origin = diveLastCluster
				end
			end
			local nearR = opts.nearR or DIVE_TELE_NEAR
			local now = os.clock()
			if not opts.fresh
				and diveTeleCache.hits
				and (now - (diveTeleCache.at or 0)) < DIVE_TELE_CACHE_SEC
				and diveTeleCache.nearR == nearR
				and diveTeleCache.origin
				and origin
				and (diveTeleCache.origin - origin).Magnitude < 25
			then
				return diveTeleCache.hits
			end
			local hits = {}
			local nearOpts = { nearR = nearR }
			for _, child in ipairs(workspace:GetChildren()) do
				if DIVE_IGNORE_WS[child.Name] then
					continue
				end
				if child:IsA('BasePart') then
					considerTelegraph(child, hits, myChar, origin, nearOpts)
				elseif child:IsA('Model') or child:IsA('Folder') or child:IsA('Accoutrement') then
					-- Skip CharacterItems spam — biggest lag source; only scan Effects / tagged.
					if child.Name == 'CharacterItems' then
						continue
					end
					local n = 0
					local cap = 60
					for _, d in ipairs(child:GetDescendants()) do
						n += 1
						if n > cap then
							break
						end
						if d:IsA('BasePart') then
							considerTelegraph(d, hits, myChar, origin, nearOpts)
						end
					end
				end
			end
			local mobs = workspace:FindFirstChild('Mobs')
			if mobs then
				for _, mob in ipairs(mobs:GetChildren()) do
					local n = 0
					for _, d in ipairs(mob:GetDescendants()) do
						n += 1
						if n > 100 then
							break
						end
						if d:IsA('BasePart')
							and (
								nameLooksTelegraph(d.Name)
								or nameLooksTelegraph(d.Parent and d.Parent.Name)
								or nameLooksChargeNuke(d.Name)
								or nameLooksChargeNuke(d.Parent and d.Parent.Name)
							)
						then
							considerTelegraph(d, hits, myChar, origin, nearOpts)
						end
					end
				end
			end
			-- Tagged EnemySkillHitbox / FillIn instances (SB2 Cardinal).
			pcall(function()
				local CS = game:GetService('CollectionService')
				local tags = { 'EnemySkillHitbox', 'FillIn' }
				for ti = 1, #tags do
					local tagged = CS:GetTagged(tags[ti])
					for i = 1, math.min(#tagged, 40) do
						local inst = tagged[i]
						if inst:IsA('BasePart') then
							considerTelegraph(inst, hits, myChar, origin, nearOpts)
						end
					end
				end
			end)
			diveTeleCache = { at = now, hits = hits, origin = origin, nearR = nearR }
			return hits
		end

		-- True only on real FillIn growth (anim/fresh names caused constant under↔up Y flicker).
		-- Floor circle / telegraph discs (DungeonLootr-style gap find), throttled for Event dive.
		local function diveAvoidFloorCircles(hrpPos, fightY, cluster)
			if not DIVE_CIRCLE_DODGE or typeof(hrpPos) ~= 'Vector3' then
				return nil
			end
			local lavaPinY = typeof(getgenv().SB2LavaFightY) == 'number' and getgenv().SB2LavaFightY
				or typeof(getgenv().SB2LavaHoverY) == 'number' and getgenv().SB2LavaHoverY
			if lavaPinY then
				fightY = lavaPinY
			end
			local now = os.clock()
			local diveFarmActive = getgenv().SB2DiveFarmOn == true
				and type(isToggleOn) == 'function'
				and isToggleOn('DiveFarm')
			local scanAt = diveFarmActive and diveCircleScanAt
				or (tonumber(getgenv().SB2FloorDodgeScanAt) or 0)
			local cachedGoal = diveFarmActive and diveAoeGoal or getgenv().SB2FloorDodgeGoal
			if (now - scanAt) < 0.12 then
				if typeof(cachedGoal) == 'Vector3' and not getgenv().SB2DiveUnderMap then
					return Vector3.new(cachedGoal.X, fightY or cachedGoal.Y, cachedGoal.Z)
				end
				return nil
			end
			if diveFarmActive then
				diveCircleScanAt = now
			else
				getgenv().SB2FloorDodgeScanAt = now
			end
			local char = getMyCharacterModel() or LocalPlayer.Character
			if not char then
				return nil
			end
			local me = hrpPos
			local circles = {}
			local function namedDanger(n)
				n = string.lower(tostring(n or ''))
				-- Meatball / BallsBarrage markers: AutoFloorDodge lifts Y. A 6-stud XZ sidestep stays in the ball.
				if n == 'indicatororb' or string.find(n, 'meatball', 1, true) then
					return false
				end
				return string.find(n, 'circle', 1, true)
					or string.find(n, 'ring', 1, true)
					or string.find(n, 'aoe', 1, true)
					or string.find(n, 'telegraph', 1, true)
					or string.find(n, 'indicator', 1, true)
					or string.find(n, 'strike', 1, true)
					or string.find(n, 'smash', 1, true)
					or string.find(n, 'slam', 1, true)
					or string.find(n, 'meteor', 1, true)
					or string.find(n, 'nova', 1, true)
					or string.find(n, 'hitbox', 1, true)
					or string.find(n, 'lightning', 1, true)
			end
			local function underTelegraphFolder(part)
				local p = part
				for _ = 1, 8 do
					if not p then
						return false
					end
					local n = string.lower(tostring(p.Name or ''))
					if n == 'spelltelegraphs' or n == 'telegraphs' or n == 'telegraph_root' then
						return true
					end
					p = p.Parent
				end
				return false
			end
			local function addPart(part)
				if not part or not part:IsA('BasePart') or part == workspace.Terrain then
					return
				end
				if part.Transparency >= 0.995 then
					return
				end
				if part:IsDescendantOf(char) then
					return
				end
				local pos, size = part.Position, part.Size
				local dx, dz = pos.X - me.X, pos.Z - me.Z
				if (dx * dx + dz * dz) > 14400 then
					return
				end
				local col = part.Color
				local hot = col
					and (
						(col.R > 0.5 and col.G < 0.5 and col.B < 0.48)
						or (col.R > 0.65 and col.G > 0.35 and col.B < 0.4)
						or (col.R > 0.45 and col.B > 0.45 and col.G < 0.4)
						or (col.R > 0.7 and col.B > 0.55)
					)
				local sx, sy, sz = size.X, size.Y, size.Z
				local thick = math.min(sx, sy, sz)
				local span = math.max(sx, sy, sz)
				-- The arena floor is a huge disc. Attack markers are not.
				if span > 80 then
					return
				end
				local flat = thick < 8 and span >= 5
				local neon = part.Material == Enum.Material.Neon or part.Material == Enum.Material.ForceField
				local short = #tostring(part.Name) <= 2
				local fillIn = string.find(string.lower(tostring(part.Name)), 'fillin', 1, true) ~= nil
				local disc = flat and (hot or neon or (not part.CanCollide and span >= 8) or fillIn)
				if not (
					namedDanger(part.Name)
					or underTelegraphFolder(part)
					or (hot and flat)
					or (short and disc)
					or fillIn
				) then
					return
				end
				local skillFx = getgenv().SB2IsSkillFx -- AutoFloorDodge.lua: player skill effects
				if skillFx and skillFx(part) then
					return
				end
				circles[#circles + 1] = { x = pos.X, z = pos.Z, r = math.max(6, span * 0.5) }
			end
			local function scan(root, cap)
				if not root then
					return
				end
				local n = 0
				for _, d in ipairs(root:GetDescendants()) do
					n += 1
					if n > (cap or 120) then
						break
					end
					addPart(d)
				end
			end
			local st = workspace:FindFirstChild('SpellTelegraphs')
			if st then
				for _, ch in ipairs(st:GetChildren()) do
					addPart(ch)
				end
				scan(st, 180)
			end
			scan(workspace:FindFirstChild('Effects'), 140)
			scan(workspace:FindFirstChild('Indicator'), 80)
			scan(workspace:FindFirstChild('Lines'), 60)
			scan(workspace:FindFirstChild('Circle'), 40)
			scan(workspace:FindFirstChild('Telegraphs'), 120)
			for _, ch in ipairs(workspace:GetChildren()) do
				if ch:IsA('BasePart') then
					addPart(ch)
				end
			end
			pcall(function()
				local CS = game:GetService('CollectionService')
				local tags = { 'FillIn', 'EnemySkillHitbox' }
				for ti = 1, #tags do
					local tagged = CS:GetTagged(tags[ti])
					for i = 1, math.min(#tagged, 48) do
						local inst = tagged[i]
						if inst:IsA('BasePart') then
							addPart(inst)
						end
					end
				end
			end)
			if #circles == 0 then
				if diveFarmActive then
					diveAoeGoal = nil
				else
					getgenv().SB2FloorDodgeGoal = nil
				end
				return nil
			end
			getgenv().SB2FloorCirclesNow, getgenv().SB2FloorCirclesAt = circles, os.clock()
			local function covered(x, z, pad)
				pad = pad or 3
				for i = 1, #circles do
					local c = circles[i]
					local fx, fz = x - c.x, z - c.z
					local need = c.r + pad
					if fx * fx + fz * fz < need * need then
						return true
					end
				end
				return false
			end
			local FLOOR_DODGE_INSIDE_PAD = 2.5
			local FLOOR_DODGE_LEAD_PAD = 16
			local function circleThreatPad(pad)
				for i = 1, #circles do
					local c = circles[i]
					local fx, fz = me.X - c.x, me.Z - c.z
					local need = c.r + pad
					if fx * fx + fz * fz < need * need then
						return true
					end
				end
				return false
			end
			if not circleThreatPad(FLOOR_DODGE_LEAD_PAD) then
				if diveFarmActive then
					diveAoeGoal = nil
				else
					getgenv().SB2FloorDodgeGoal = nil
				end
				return nil
			end
			local best, bestD = nil, nil
			local function tryAt(x, z)
				if covered(x, z, 3) then
					return
				end
				local dx, dz = x - me.X, z - me.Z
				local d = dx * dx + dz * dz
				if not bestD or d < bestD then
					bestD = d
					best = Vector3.new(x, fightY or me.Y, z)
				end
			end
			for i = 1, #circles do
				local c = circles[i]
				local fx, fz = me.X - c.x, me.Z - c.z
				local mag = math.sqrt(fx * fx + fz * fz)
				local ux, uz = 1, 0
				if mag > 0.4 then
					ux, uz = fx / mag, fz / mag
				end
				tryAt(c.x + ux * (c.r + 8), c.z + uz * (c.r + 8))
			end
			for i = 0, 15 do
				local a = i / 16 * math.pi * 2
				tryAt(me.X + math.cos(a) * 14, me.Z + math.sin(a) * 14)
				tryAt(me.X + math.cos(a) * 24, me.Z + math.sin(a) * 24)
			end
			if not best then
				return nil
			end
			if cluster then
				best = clampNearCluster(best, cluster, DIVE_DODGE_RING)
			end
			local stickyGoal = diveFarmActive and diveAoeGoal or getgenv().SB2FloorDodgeGoal
			if typeof(stickyGoal) == 'Vector3' and not covered(stickyGoal.X, stickyGoal.Z, FLOOR_DODGE_INSIDE_PAD) then
				local dx = stickyGoal.X - best.X
				local dz = stickyGoal.Z - best.Z
				if (dx * dx + dz * dz) < 36 then
					best = Vector3.new(stickyGoal.X, fightY or stickyGoal.Y, stickyGoal.Z)
				end
			end
			if diveFarmActive then
				diveAoeGoal = best
			else
				getgenv().SB2FloorDodgeGoal = best
			end
			return best
		end

		getgenv().SB2FindFloorCircleDodgeGoal = function(hrpPos, fightY, cluster)
			return diveAvoidFloorCircles(hrpPos, fightY, cluster)
		end

		local function telegraphEscape(hrpPos, cluster)
			local hits = collectTelegraphs({ origin = hrpPos })
			if #hits == 0 then
				return nil, false, nil, false
			end
			local pos = Vector3.new(hrpPos.X, hrpPos.Y, hrpPos.Z)
			local needDash = false
			local dashDir = nil
			local moved = false
			local chargeThreat = false
			local now = os.clock()
			for _, hit in ipairs(hits) do
				local part = hit.part
				local p = part.Position
				local age = now - (hit.seenAt or now)
				-- Only treat as nuke-charge if filling or brand-new strict telegraph.
				if hit.growing or (hit.charge and age <= 0.7 and nameLooksChargeNuke(part.Name)) then
					-- chargeThreat only from real FillIn growth (stops under-map Y thrash).
					if hit.growing then
						chargeThreat = true
					end
				end
				if hit.beam then
					local look = part.CFrame.LookVector
					local s = part.Size
					local long = math.max(s.X, s.Y, s.Z)
					if s.X >= s.Y and s.X >= s.Z then
						look = part.CFrame.RightVector
					elseif s.Y >= s.X and s.Y >= s.Z then
						look = part.CFrame.UpVector
					end
					look = Vector3.new(look.X, 0, look.Z)
					if look.Magnitude < 0.05 then
						look = Vector3.new(0, 0, -1)
					else
						look = look.Unit
					end
					local halfW = math.max(4, math.min(s.X, s.Y, s.Z) * 0.5 + 6)
					local rel = Vector3.new(pos.X - p.X, 0, pos.Z - p.Z)
					local along = rel:Dot(look)
					if math.abs(along) > long * 0.65 + 20 then
						continue
					end
					local perp = rel - look * along
					local dist = perp.Magnitude
					local side = perp.Magnitude > 0.2 and perp.Unit or Vector3.new(-look.Z, 0, look.X)
					dashDir = side
					if dist < halfW + 6 then
						pos = Vector3.new(pos.X + side.X * (halfW + 12 - dist), pos.Y, pos.Z + side.Z * (halfW + 12 - dist))
						moved = true
					end
					local firing = part.Transparency < 0.25 or (age >= 0.55 and age <= 1.6)
					if firing and not diveDashed[part] and dist < halfW + 10 then
						needDash = true
						moved = true
						if dist >= halfW + 6 then
							pos = Vector3.new(pos.X + side.X * 16, pos.Y, pos.Z + side.Z * 16)
						end
					end
				else
					-- Ignore stale AoE leftovers that cause perpetual side-hops.
					if age > 2.2 and not hit.growing then
						continue
					end
					local radius = math.max(part.Size.X, part.Size.Z) * 0.5 + (hit.charge and 12 or 6)
					local flat = Vector3.new(pos.X - p.X, 0, pos.Z - p.Z)
					if flat.Magnitude < radius then
						if flat.Magnitude < 0.2 then
							flat = Vector3.new(math.cos(diveYaw), 0, math.sin(diveYaw))
						end
						local u = flat.Unit
						pos = Vector3.new(p.X + u.X * (radius + 8), pos.Y, p.Z + u.Z * (radius + 8))
						moved = true
					end
				end
			end
			if not moved and not chargeThreat then
				return nil, false, nil, false
			end
			if not moved then
				return nil, false, nil, chargeThreat
			end
			if cluster then
				pos = clampNearCluster(pos, cluster, DIVE_DODGE_RING)
			end
			return pos, needDash, dashDir, chargeThreat
		end
		getgenv().SB2TelegraphEscape = telegraphEscape

end

---------------------------------------------------------------------------
-- GUI
---------------------------------------------------------------------------
do
	local src = readfile('PlayerTools/AtaraxiaLibrary.lua')
	G.Library = nil
	Library = assert(compile(src, 'AtaraxiaLibrary.lua'), 'AtaraxiaLibrary.lua failed to compile')()
	assert(Library and Library.CreateWindow, 'Ataraxia library failed to initialize')
	G.SB2AutoBetweenLibrary = Library
	Library.Animations = type(Library.Animations) == 'table' and Library.Animations or {}
	Library.Animations.TabSwitch = false
	Library.Animations.Dropdown = false
end

local Window = Library:CreateWindow({
	Title = 'Auto Between',
	Footer = BUILD .. '  ·  ' .. LocalPlayer.Name,
	Folder = 'AutoBetween',
	Size = UDim2.fromOffset(620, 420),
	MinSize = Vector2.new(560, 360),
	Resizable = true,
	OnUnload = function()
		if type(G.SB2AutoBetweenUnload) == 'function' then
			pcall(G.SB2AutoBetweenUnload, true)
		end
	end,
})
local MainTab = Window:AddTab('Main', 'swords')
local RunBox = MainTab:AddLeftGroupbox('Between')
local DodgeBox = MainTab:AddRightGroupbox('Dodge')

local DIFFS = { 'Auto', 'Normal', 'Hard', 'Elite' }
RunBox:AddToggle('ABAutoStart', {
	Text = 'Auto start Between runs',
	Default = settings.autoStart == true,
	Tooltip = 'Makes the Between party right away everywhere. Outside a run it starts 60s later; in a run the next one starts after Rubricatus dies and the reward chest is collected.',
}):OnChanged(function(v)
	settings.autoStart = v == true
	saveSettings()
end)
RunBox:AddDropdown('ABDifficulty', {
	Text = 'Difficulty',
	Values = DIFFS,
	Default = table.find(DIFFS, settings.difficulty) and settings.difficulty or 'Auto',
	AllowNull = false,
	Tooltip = 'Auto = Elite while you have Elite keys, otherwise Hard.',
}):OnChanged(function(v)
	if type(v) == 'table' then
		v = next(v)
	end
	if table.find(DIFFS, v) then
		settings.difficulty = v
		saveSettings()
	end
end)
local statusLabel = RunBox:AddLabel('Status: starting…')
local whoLabel -- v58: no whitelist line, it is ignored
RunBox:AddToggle('ABAutoload', {
	Text = 'Autoload on this account',
	Default = settings.autoload == true,
	Tooltip = 'Off: this account stops loading Auto Between on join (the others keep it).',
}):OnChanged(function(v)
	settings.autoload = v == true
	saveSettings()
end)

---------------------------------------------------------------------------
-- Spooky Dungeon: auto party + auto start / restart (reuses SpookyParty.lua and
-- DungeonEndGround.lua). Saved per account in this script's settings, so it does not
-- flip the shared PlayerTools Spooky toggles on other accounts.
---------------------------------------------------------------------------
do
	local SpookyBox = MainTab:AddLeftGroupbox('Spooky Dungeon')
	local function loadModule(global, file)
		local m = G[global]
		if type(m) ~= 'table' and isfile('PlayerTools/' .. file) then
			pcall(function()
				local fn = (loadstring or load)(readfile('PlayerTools/' .. file), '=' .. file)
				if fn then
					fn()
				end
			end)
			m = G[global]
		end
		return type(m) == 'table' and m or nil
	end
	local function applySpooky()
		local sp = loadModule('SB2SpookyParty', 'SpookyParty.lua')
		if sp then
			local wantParty = settings.spookyParty == true or settings.spookyStart == true
			if (sp.on == true) ~= wantParty then
				sp.set(wantParty, true)
			end
			if type(sp.setIgnitusStart) == 'function' then
				sp.setIgnitusStart(false, true) -- its party Start teleports the party
			end
		end
		local d = loadModule('SB2DungeonEndGround', 'DungeonEndGround.lua')
		if d then
			-- Same as PlayerTools' Auto retry (DungeonEndGround defaults): presses Start Dungeon when
			-- that screen is up, and Retry + Start after the rewards screen. Not setAutoRetry: that
			-- writes the shared file and would flip PlayerTools' toggle on every account.
			d.autoRetry = settings.spookyStart == true
			d.noIdleStart = nil
			d.retryDelay = nil
			d.startIdleDelay = 1
			d.partyWaitMax = nil
		end
	end
	SpookyBox:AddToggle('ABSpookyStart', {
		Text = 'Auto start / restart dungeon',
		Default = settings.spookyStart == true,
		Tooltip = 'Spooky Dungeon: same as PlayerTools Auto retry. Presses Start Dungeon when that screen is up, and Retry + Start after the rewards screen.',
	}):OnChanged(function(v)
		settings.spookyStart = v == true
		saveSettings()
		pcall(applySpooky)
	end)
	SpookyBox:AddToggle('ABSpookyParty', {
		Text = 'Auto party (Public)',
		Default = settings.spookyParty == true,
		Tooltip = 'Makes a Spooky Dungeon party when you have none and keeps it Public. Always on while Auto start is on.',
	}):OnChanged(function(v)
		settings.spookyParty = v == true
		saveSettings()
		pcall(applySpooky)
	end)
	-- v42: stay with the other players during a run (SpookyFollow.lua)
	if settings.spookyFollow == nil then
		settings.spookyFollow = true
	end
	if type(settings.spookyFollowDist) ~= 'number' then
		settings.spookyFollowDist = 60
	end
	local function applyFollow()
		local f = loadModule('SB2SpookyFollow', 'SpookyFollow.lua')
		if f then
			f.terrorDist = settings.spookyFollowDist
			f.set(settings.spookyFollow == true)
		end
	end
	SpookyBox:AddToggle('ABSpookyFollow', {
		Text = 'Follow the others',
		Default = settings.spookyFollow == true,
		Tooltip = 'During a Spooky Dungeon run, teleports this account next to the other players and keeps up with them.',
	}):OnChanged(function(v)
		settings.spookyFollow = v == true
		saveSettings()
		pcall(applyFollow)
	end)
	SpookyBox:AddSlider('ABSpookyFollowDist', {
		Text = 'Studs back at Terror',
		Default = settings.spookyFollowDist,
		Min = 5,
		Max = 150,
		Rounding = 0,
	}):OnChanged(function(v)
		if type(v) == 'number' then
			settings.spookyFollowDist = v
			saveSettings()
			if type(G.SB2SpookyFollow) == 'table' then
				G.SB2SpookyFollow.terrorDist = v
			end
		end
	end)
	task.spawn(function()
		pcall(applyFollow)
	end)
	if settings.spookyStart == true or settings.spookyParty == true then
		task.spawn(function()
			pcall(applySpooky)
		end)
	end
end

local function setStatus(t)
	if statusLabel and statusLabel.SetText then
		pcall(statusLabel.SetText, statusLabel, 'Status: ' .. tostring(t))
	end
end

---------------------------------------------------------------------------
-- BetweenParty (party + start + chain + wipe restart), driven by fake controls
---------------------------------------------------------------------------
local strangersHere = false
local function chosenDifficulty()
	local o = Library.Options.ABDifficulty
	local v = o and o.Value
	if type(v) == 'table' then
		v = next(v)
	end
	return table.find(DIFFS, v) and v or 'Auto'
end
local fakeToggles = {
	BetweenAutoChain = { Value = false },
	BetweenFollowFriend = { Value = false },
	BetweenAutoDifficulty = { Value = true },
	BetweenEliteFirst = { Value = true },
	BetweenPrivate = { Value = false },
}
local fakeOptions = {
	BetweenDifficulty = { Value = 'Hard' },
}
G.SB2BetweenChestWaitCap = math.huge
local function syncFakeControls()
	local d = chosenDifficulty()
	fakeToggles.BetweenAutoDifficulty.Value = d == 'Auto'
	fakeOptions.BetweenDifficulty.Value = d == 'Auto' and 'Hard' or d
	-- In a run, BetweenParty chains the next one (after wave 100 / on a wipe). Outside a run,
	-- this script's own loop starts it, so the two never fire at the same time.
	-- In a run, BetweenParty starts the next one after Rubricatus dies and the reward chest
	-- is gone (no time cap here), or right away on a wipe. Outside a run this script's own
	-- loop owns starting (60s on the floor first).
	fakeToggles.BetweenAutoChain.Value = settings.autoStart == true
		and workspace:FindFirstChild('WaveDefenseStuff') ~= nil
end
syncFakeControls()

do
	local dummyBox = setmetatable({}, {
		__index = function()
			return function()
				return setmetatable({}, { __index = function() return function(self) return self end end })
			end
		end,
	})
	local fn = assert(compile(readfile('PlayerTools/BetweenParty.lua'), 'BetweenParty.lua'))
	local factory = fn()
	factory({
		WdBox = dummyBox,
		Library = Library,
		LocalPlayer = LocalPlayer,
		Players = Players,
		ReplicatedStorage = ReplicatedStorage,
		Options = fakeOptions,
		Toggles = fakeToggles,
		reloadLogicOnly = true,
	})
end

---------------------------------------------------------------------------
-- Auto dodge
---------------------------------------------------------------------------
do
	local fn = assert(compile(readfile('PlayerTools/AutoFloorDodge.lua'), 'AutoFloorDodge.lua'))
	local factory = fn()
	local ok, err = pcall(factory, {
		CombatBox = DodgeBox,
		RunService = RunService,
		LocalPlayer = LocalPlayer,
		Toggles = Library.Toggles,
		isToggleOn = isToggleOn,
		isLocalAlive = isLocalAlive,
		getMyCharacterModel = getMyCharacterModel,
	})
	if not ok then
		warn('[AutoBetween] dodge failed to load: ' .. tostring(err))
		DodgeBox:AddLabel('Dodge failed to load: ' .. tostring(err))
	end
end
-- v37: one switch for both no-collision parts (the local one here and the SetCollision loop below).
do
	-- v57: Spooky Dungeon only, on by default there. New setting name, so the old "off" does not carry over.
	if settings.noCollideSpooky == nil then
		settings.noCollideSpooky = true
		saveSettings()
	end
	RunBox:AddToggle('ABNoCollide', {
		Text = 'No collision in Spooky Dungeon',
		Default = settings.noCollideSpooky == true,
		Tooltip = 'Only in the Spooky Dungeon, never anywhere else. On: everyone in the server walks through each other (sends the SetCollision admin command, once per respawn). Off: gives everyone their collision back once and stops sending it. Saved.',
	}):OnChanged(function(v)
		settings.noCollideSpooky = v == true
		saveSettings()
	end)
	local okNc, errNc = pcall(function()
		local fn = assert(compile(readfile('PlayerTools/NoPlayerCollide.lua'), 'NoPlayerCollide.lua'))
		fn()({
			Box = DodgeBox,
			Toggles = Library.Toggles,
			Enabled = function()
				return settings.noCollideSpooky == true and tonumber(game.PlaceId) == 90146846345660
			end,
		})
	end)
	if not okNc then
		warn('[AutoBetween] no-collide failed: ' .. tostring(errNc))
	end
end

---------------------------------------------------------------------------
-- Main loop: whitelist pause + start runs ASAP
---------------------------------------------------------------------------
local BETWEEN_RUN_PLACE_IDS = { [540240728] = true, [78945654064532] = true, [580239979] = true }
local function inRun()
	return workspace:FindFirstChild('WaveDefenseStuff') ~= nil and BETWEEN_RUN_PLACE_IDS[tonumber(game.PlaceId)] == true
end
local START_COOLDOWN = 20
local FLOOR_WAIT = 60
local floorSince = nil
local kickedAt = {}
local publicAt = 0
local lastStartAt = -math.huge
local starting = false
local dodgeWasOn = false
local lastErr = nil

local function strangerNames(list)
	local n = {}
	for i = 1, math.min(#list, 3) do
		n[i] = list[i].Name
	end
	return table.concat(n, ', ') .. (#list > 3 and (' +' .. (#list - 3)) or '')
end

local function tick()
	local list = listStrangers()
	local was = strangersHere
	strangersHere = #list > 0
	syncFakeControls()
	if whoLabel and whoLabel.SetText then
		pcall(whoLabel.SetText, whoLabel, strangersHere and ('Whitelist: dodge paused — ' .. strangerNames(list))
			or 'Whitelist: only whitelisted players here')
	end
	local dodge = Library.Toggles.AutoFloorDodge
	if not strangersHere and G.SB2StrangerCombatLock == true and not was then
		G.SB2StrangerCombatLock = false -- stale lock from an earlier load (e.g. before lite was on)
	end
	if strangersHere and not was then
		G.SB2StrangerCombatLock = true
		if type(dodge) == 'table' and dodge.Value == true then
			dodgeWasOn = true
			pcall(dodge.SetValue, dodge, false)
		end
		Library:Notify('Dodge paused (not on whitelist): ' .. strangerNames(list), 4)
	elseif strangersHere and type(dodge) == 'table' and dodge.Value == true then
		-- Someone turned it on (or it came back on) while a stranger is here: off again.
		dodgeWasOn = true
		pcall(dodge.SetValue, dodge, false)
	elseif was and not strangersHere then
		G.SB2StrangerCombatLock = false
		if dodgeWasOn and type(dodge) == 'table' and dodge.Value ~= true then
			G.SB2DodgeAutoSetting = true
			pcall(dodge.SetValue, dodge, true)
			G.SB2DodgeAutoSetting = false
		end
		dodgeWasOn = false
		Library:Notify('Dodge resumed', 3)
	end

	if settings.autoStart ~= true then
		floorSince = nil
		setStatus('auto start off')
		return
	end
	local now = os.clock()
	local mode = type(G.SB2BetweenChainMode) == 'function' and G.SB2BetweenChainMode() or fakeOptions.BetweenDifficulty.Value
	local state = type(G.SB2BetweenPartyState) == 'function' and G.SB2BetweenPartyState() or nil
	local running = inRun()

	-- Host: kick anyone in the party who is not on the whitelist.
	if state and state.leader and not G.SB2ABIgnoreWhitelist and not G.SB2NoWhitelist then -- lite build: never kicks
		pcall(function()
			local party = ReplicatedStorage.LobbyParties:FindFirstChild(tostring(LocalPlayer:GetAttribute('PartyID')))
			if not party then
				return
			end
			for key in pairs(party:GetAttributes()) do
				local uid = tonumber(key)
				if uid and uid ~= LocalPlayer.UserId then
					local plr = Players:GetPlayerByUserId(uid)
					if plr and not isOwnAlt(plr) and now - (kickedAt[uid] or 0) > 2 then
						kickedAt[uid] = now
						ReplicatedStorage.Event:FireServer('UniqueFloorTypes', { 'Parties', 'KickMember', plr })
						Library:Notify('Kicked ' .. plr.Name .. ' from the party (not on whitelist)', 3)
					end
				end
			end
		end)
	end

	-- Host: keep the party Public (ToggleStatus flips Public <-> Private).
	if state and state.leader and state.status ~= nil and tostring(state.status) ~= 'Public'
		and now - publicAt > 1.5
	then
		publicAt = now
		pcall(function()
			ReplicatedStorage.Event:FireServer('UniqueFloorTypes', { 'Parties', 'ToggleStatus' })
		end)
	end

	if starting then
		return
	end

	-- 1. Party first, everywhere (floors, the Between lobby, and during a run so the next one is ready).
	if not state then
		floorSince = nil
		if LocalPlayer:GetAttribute('PartyID') ~= nil then
			setStatus('in another party — leave it and the Between party gets made')
			return
		end
		local left = START_COOLDOWN - (now - lastStartAt)
		if left > 0 then
			setStatus(lastErr and ('making party failed (%s) — retry in %ds'):format(lastErr, math.ceil(left))
				or ('making party… (%ds)'):format(math.ceil(left)))
			return
		end
		starting = true
		lastStartAt = now
		setStatus('making ' .. tostring(mode) .. ' party…')
		task.spawn(function()
			local pok, ok, err = pcall(G.SB2BetweenStartRun, { keepLobbySettings = false, mode = mode, start = false })
			starting = false
			lastErr = (not pok and ('error: ' .. tostring(ok))) or (not ok and tostring(err or 'failed')) or nil
			if lastErr then
				warn('[AutoBetween] party ' .. lastErr)
			else
				lastStartAt = -math.huge
			end
		end)
		return
	end
	if not state.leader then
		floorSince = nil
		setStatus("in someone else's Between party")
		return
	end

	-- 2. In a run: BetweenParty starts the next one after Rubricatus dies and the chest is collected.
	if running then
		floorSince = nil
		local chest = G.SB2BetweenChainSawRub == true and ' — Rubricatus dead, waiting for the chest' or ''
		setStatus(('in run — %s wave %s · party ready%s'):format(tostring(workspace:GetAttribute('WaveDefenseMode') or '?'),
			tostring(workspace:GetAttribute('Wave') or '?'), chest))
		return
	end

	-- 3. Not in a run (another floor / the Between lobby): party is up, start 60s later.
	floorSince = floorSince or now
	local wait = FLOOR_WAIT - (now - floorSince)
	if wait > 0 then
		setStatus(('party ready (%s) — starting in %ds'):format(tostring(state.mode or mode), math.ceil(wait)))
		return
	end
	local left = START_COOLDOWN - (now - lastStartAt)
	if left > 0 then
		setStatus(lastErr and ('last start failed (%s) — retry in %ds'):format(lastErr, math.ceil(left))
			or ('started — checking again in %ds'):format(math.ceil(left)))
		return
	end
	starting = true
	lastStartAt = now
	setStatus('starting ' .. tostring(mode) .. ' run…')
	task.spawn(function()
		local pok, ok, err = pcall(G.SB2BetweenStartRun, { keepLobbySettings = false, mode = mode })
		starting = false
		lastErr = (not pok and ('error: ' .. tostring(ok))) or (not ok and tostring(err or 'failed')) or nil
		if lastErr then
			warn('[AutoBetween] start ' .. lastErr)
		end
	end)
end

do
	local token = {}
	G.SB2AutoBetweenToken = token
	task.spawn(function()
		task.wait(2)
		while alive and G.SB2AutoBetweenToken == token do
			local ok, err = pcall(tick)
			if not ok then
				warn('[AutoBetween] ' .. tostring(err))
			end
			task.wait(1)
		end
	end)
end

---------------------------------------------------------------------------
-- Auto ResetMobs (Pyrixl only — needs the mod command bar rank)
--   Thunder (Tempest) wave: once the dialogue at the bottom is gone and lightning is striking.
--   Rift wave: as soon as the Rifts of Chaos have spawned.
--   Bob wave: as soon as its first mob has spawned.
--   Wisp wave ("Seek those with a binding light"): mobs spawned and 2s after the dialogue has closed.
--   Saurus (Elite, wave 23): as soon as he has spawned.
--   Elite boss waves (ELITE_BOSS_WAVES below): as soon as the wave's boss(es) have spawned.
--   Vaelith, the Riftborn (any wave, also after the Rift wave's own reset): as soon as he has spawned.
--   Rubricatus: once he has finished spawning (stopped descending), plus a delay (2s).
--   v26 every mob group: each time a new batch of mobs spawns (any wave), once the batch has
--     settled (GROUP_SETTLE), at most once per "Seconds between clears" (v45: at once, never on the
--     special waves or in the last seconds of a Horde wave); Rubricatus, Saurus, Vaelith and Elite bosses keep their own timing.
--   Nothing is sent while a player who is not on the whitelist is in the server.
-- Sent on the command bar's own remote, so the bar is never opened.
-- To add more waves later: add another branch in step() that calls fire() when its moment comes.
---------------------------------------------------------------------------
local RESET_MOBS_USER_ID = 475975042 -- Pyrixl
if LocalPlayer.UserId == RESET_MOBS_USER_ID then
	local okReset, errReset = pcall(function()
		local RESET_COMMAND = 'ResetMobs;@all'
		local LOG_PATH = 'PlayerTools/_resetmobs_log_' .. ACCT .. '.txt'
		-- keep the log from growing forever: past 300 KB, keep only the newest 100 KB
		pcall(function()
			if isfile(LOG_PATH) then
				local text = readfile(LOG_PATH)
				if #text > 300000 then
					local tail = string.sub(text, #text - 100000)
					writefile(LOG_PATH, string.sub(tail, (string.find(tail, '\n', 1, true) or 0) + 1))
				end
			end
		end)
		if settings.resetMobs == nil then
			-- one switch now; stays off only if every old per-wave switch had been turned off
			local anyOld, anyOn = false, false
			for _, key in ipairs({ 'resetThunder', 'resetRub', 'resetRift', 'resetBob', 'resetWisp', 'resetSaurus', 'resetEliteBosses' }) do
				if settings[key] ~= nil then
					anyOld = true
					anyOn = anyOn or settings[key] == true
				end
			end
			settings.resetMobs = (not anyOld) or anyOn
		end
		if type(settings.resetRubDelay) ~= 'number' then
			settings.resetRubDelay = 2
		end
		if settings.resetGroups == nil then
			settings.resetGroups = true
		end
		if settings.pacedClear ~= 1 then -- v44: normal enemies are cleared too, slowly (once, then your switch counts)
			settings.pacedClear = 1
			settings.resetGroups = true
		end
		if type(settings.resetGroupGap) ~= 'number' or settings.instantClear ~= 1 then
			settings.instantClear = 1 -- v45: clear as soon as a mob spawns
			settings.resetGroupGap = 0.5
		end
		if settings.resetUntilTerror == nil then
			settings.resetUntilTerror = true
		end
		saveSettings()

		-- Same call the command bar makes when you press Enter.
		local function runCommand(text)
			if G.SB2AutoResetDryRun == true then
				return true
			end
			G.SB2AutoCmdAt = os.clock()
			return pcall(function()
				ReplicatedStorage.Event:FireServer('NewAdministrator', { 'RunCommand', text })
			end)
		end

		local ModBox = MainTab:AddLeftGroupbox('Auto ResetMobs')
		ModBox:AddToggle('ABResetMobs', {
			Text = 'Auto ResetMobs',
			Default = settings.resetMobs == true,
			Tooltip = 'Sends ' .. RESET_COMMAND .. ' by itself on: the thunder, Rift, Bob and Wisp waves, Saurus (Elite 23), the Elite boss waves (38-98), Vaelith and Rubricatus.',
		}):OnChanged(function(v)
			settings.resetMobs = v == true
			saveSettings()
		end)
		ModBox:AddToggle('ABResetGroups', {
			Text = 'Clear normal enemies',
			Default = settings.resetGroups ~= false,
			Tooltip = 'Also sends ' .. RESET_COMMAND .. ' as soon as a normal enemy spawns (needs Auto ResetMobs on). To avoid softlocks it leaves special waves and the last 5 seconds of a Horde wave to you.',
		}):OnChanged(function(v)
			settings.resetGroups = v == true
			saveSettings()
		end)
		ModBox:AddSlider('ABResetGroupGap', {
			Text = 'Seconds between clears',
			Default = settings.resetGroupGap,
			Min = 0.3,
			Max = 15,
			Rounding = 1,
		}):OnChanged(function(v)
			if type(v) == 'number' then
				settings.resetGroupGap = v
				saveSettings()
			end
		end)
		ModBox:AddToggle('ABResetUntilTerror', {
			Text = 'Dungeon: clear all but Terror + tentacles',
			Default = settings.resetUntilTerror ~= false,
			Tooltip = 'Spooky Dungeon: clears every mob by its name and never sends Terror or his tentacles, so they are left for you. Off = clears everything nonstop, Terror too. Needs Auto ResetMobs on.',
		}):OnChanged(function(v)
			settings.resetUntilTerror = v == true
			saveSettings()
			if type(G.SB2ABApplyMobHide) == 'function' then
				pcall(G.SB2ABApplyMobHide)
			end
		end)
		ModBox:AddSlider('ABResetRubDelay', {
			Text = 'Rubricatus: seconds after spawn',
			Default = settings.resetRubDelay,
			Min = 0,
			Max = 10,
			Rounding = 1,
		}):OnChanged(function(v)
			if type(v) == 'number' then
				settings.resetRubDelay = v
				saveSettings()
			end
		end)
		local resetLabel = ModBox:AddLabel('ResetMobs: starting…')
		ModBox:AddButton('Send ' .. RESET_COMMAND .. ' now', function()
			local ok = runCommand(RESET_COMMAND)
			Library:Notify(ok and ('Sent ' .. RESET_COMMAND) or 'ResetMobs failed to send', 3)
		end)

		local lastStatus = nil
		local function setResetStatus(t)
			if t ~= lastStatus and resetLabel and resetLabel.SetText then
				lastStatus = t
				pcall(resetLabel.SetText, resetLabel, 'ResetMobs: ' .. tostring(t))
			end
		end
		local function resetLog(line)
			pcall(function()
				local stamp = os.date('%Y-%m-%d %H:%M:%S')
				local text = ('%s wave=%s %s\n'):format(stamp, tostring(workspace:GetAttribute('Wave')), line)
				if type(appendfile) == 'function' and isfile(LOG_PATH) then
					appendfile(LOG_PATH, text)
				else
					writefile(LOG_PATH, text)
				end
			end)
		end

		local wave = workspace:GetAttribute('Wave')
		local waveAt = os.clock()
		-- Wave this was already sent on (kept in getgenv so a reload mid-wave does not send twice).
		local firedWave = G.SB2AutoResetFiredWave
		if firedWave ~= wave then
			firedWave = nil
			G.SB2AutoResetFiredWave = nil
		end
		local strikeAt = nil -- first lightning strike seen this wave
		local dialogueGoneAt = nil -- since when the bottom dialogue has been hidden
		local dialogueSeenWave = nil -- wave on which the bottom dialogue was last showing
		local WISP_DELAY = 2 -- seconds after the dialogue closes
		local rubMob, rubSeenAt, rubLastPos, rubStillAt, rubReadyAt = nil, nil, nil, nil, nil
		local riftSeenAt = nil -- first Rift of Chaos seen this wave
		local bossSeenAt = nil -- first boss seen on an Elite boss wave
		-- Vaelith has his own once-per-wave guard: he shows up after the Rift wave's reset was already sent.
		local vaelithFiredWave = G.SB2AutoResetFiredVaelith
		if vaelithFiredWave ~= wave then
			vaelithFiredWave = nil
			G.SB2AutoResetFiredVaelith = nil
		end
		-- Elite boss waves: wave -> the bosses to reset (name part, lower case; "^" = name starts with;
		-- and how many of them). Other mobs on the wave are ignored. Every time one of them newly
		-- appears the command is sent (again), so bosses that spawn late get their own reset; bosses that
		-- appear within BOSS_BATCH seconds of each other share one. "delay" = extra seconds before sending.
		local ELITE_BOSS_WAVES = {
			[38] = { { 'atheon', 1 } },
			[42] = { { 'tworz', 1 } },
			[44] = { { 'eternal blossom knight', 1 } },
			[48] = { { 'azeis', 1 } },
			[50] = { { 'aegor', 1 } },
			[54] = { { 'the waiter', 1 } }, -- the boss here is The Waiter (Rapapouillie is an ordinary mob, also on 60/62)
			[57] = { { 'meatball', 1 } },
			[61] = { { 'ramseis', 1 } },
			[66] = { { 'kraken', 1 } },
			[69] = { { 'leviathan', 1 } },
			[73] = { { 'aeganatos', 1 } },
			[75] = { { 'nythrane', 1 }, delay = 2 },
			[79] = { { 'magnor', 1 } },
			[82] = { { 'bulswick', 1 } },
			[83] = { { 'egnor', 1 } },
			[84] = { { 'cucurbita', 1 } },
			[85] = { { 'headless horseman', 1 } },
			[86] = { { 'wendigo', 1 } },
			[87] = { { 'dracula', 1 } },
			[89] = { { 'baal', 1 }, { 'magnor', 1 } },
			[90] = { { 'cucurbita', 1 }, { 'grim, the overseer', 1 } },
			[91] = { { 'egnor', 1 }, { '^ka, the', 1 }, { '^da, the', 1 }, { '^ra, the', 1 }, { '^za, the', 1 }, { '^wa, the', 1 } }, -- Egnor + the F11 minis
			[92] = { { 'saurus, the', 1 }, { 'headless horseman', 1 } },
			[93] = { { 'wendigo', 1 }, { 'radioactive', 1 }, { 'warlord', 1 } },
			[94] = { { 'uriotol', 1 }, { 'duality reaper', 1 } },
			-- v25: the add is "Suspended Unborn" (later "Rekindled Unborn"); 'rekindled' never matched the
			-- Suspended form, so it was never reset and held the wave 8-13s after Dracula died.
			[95] = { { 'dracula', 1 }, { 'unborn', 4 } },
			[96] = { { 'atheon', 3 } },
			[97] = { { 'corrupted atheon', 1 } },
			[98] = { { 'dracula', 1 }, { 'headless horseman', 1 } },
		}
		local BOSS_BATCH = 1
		local bossNewAt = nil -- when a not-yet-reset boss was first seen
		-- v23: a boss that blinks out for a moment (intro / phase swap / model replaced) used to restart
		-- the send timer every time; with Nythrane's 2s delay it never got to send. Gaps under
		-- BOSS_GAP seconds now keep the timer running.
		local BOSS_GAP = 1.5
		local bossGoneAt = nil
		local bossSeenLogged = false
		local bossMissNoted = false
		-- v24: check that a boss reset actually took. A reset that works kills the boss right away
		-- (the wave always ends ~3.5s after it); misses (Nythrane, Aegor, Warlord, Eternal Blossom
		-- Knight, Dracula on 95) left the boss alive for 7-13s more. If any boss from the last send
		-- is still alive VERIFY_AFTER seconds later, send again, up to VERIFY_TRIES sends in total.
		local VERIFY_AFTER = 1.0
		local VERIFY_TRIES = 4
		local bossPending = nil -- { at = os.clock of last send, tries = sends so far, mobs = {inst}, names = string }
		-- how many of each boss on this wave already had a reset sent (kept across a reload)
		local bossCovered = {}
		-- The boss mobs themselves that already had a reset sent. Counting by instance, not by how
		-- many are alive at once: on wave 96 the 3rd Atheon showed up after one of the first two had
		-- died, the alive count never got past 2, and it was never reset.
		local bossInst = setmetatable({}, { __mode = 'k' })
		if type(G.SB2AutoResetBossCovered) == 'table' and G.SB2AutoResetBossCovered.wave == wave then
			bossCovered = G.SB2AutoResetBossCovered.counts or {}
			bossInst = G.SB2AutoResetBossCovered.inst or bossInst
		else
			G.SB2AutoResetBossCovered = nil
		end
		local bobNotes = 0

		-- v26 every mob group: mobs that were alive when a reset went out (any send) count as covered;
		-- a new uncovered batch gets its own send once it stops growing.
		-- v45: sends the moment a mob spawns. The limits below are what guards against softlocks: the 2026-12-20 run cleared a wave
		-- whose enemies come one at a time (wave 8) 21 times in a minute and never got past it.
		local GROUP_SETTLE = 0 -- seconds with no new mob joining the batch
		local GROUP_MAX = 0 -- send anyway this long after the batch's first mob
		-- the gap between two sends is the "Seconds between clears" slider (settings.resetGroupGap)
		local grp = {
			WAVE_MIN = 0, -- nothing in a wave's first seconds
			LEFTOVER = 1.5, -- a mob still alive this long after a clear was missed: clear again
			MAX_SENDS = 200, -- per wave, after that the wave is yours (Horde waves: 1000)
			HORDE_END = 5, -- Horde: nothing in the timer's last seconds
			STALL = 25, -- no enemies and no new wave for this long after a clear = softlock
			sends = 0, retries = 0, stopped = nil, runOff = false, wave = nil, emptyAt = nil,
		}
		local groupInst = (type(G.SB2AutoResetGroupInst) == 'table' and G.SB2AutoResetGroupInst)
			or setmetatable({}, { __mode = 'k' })
		G.SB2AutoResetGroupInst = groupInst
		local groupFirstAt, groupLastNewAt, groupLastCount = nil, nil, 0
		local lastGroupSendAt = -math.huge

		-- Every wave's mobs go to the log when the wave ends, so "what was wave N?" has an answer.
		local seenNames, seenOrder, seenEnv = {}, {}, nil
		local function onWaveChanged()
			local now = workspace:GetAttribute('Wave')
			if now == wave then
				return
			end
			if wave ~= nil and ELITE_BOSS_WAVES[wave] and bossSeenAt and next(bossCovered) == nil then
				resetLog(('MISSED Elite boss wave %s: boss first seen %.1fs in, wave ended %.1fs in, no reset sent (resetMobs=%s)'):format(
					tostring(wave),
					bossSeenAt - waveAt,
					os.clock() - waveAt,
					tostring(settings.resetMobs)
				))
			end
			if wave ~= nil and bossPending then
				resetLog(('boss reset: wave ended %.2fs after send %d, before the boss was seen dying: %s'):format(
					os.clock() - bossPending.at,
					bossPending.tries,
					bossPending.names
				))
			end
			bossPending = nil
			if wave ~= nil and #seenOrder > 0 then
				resetLog(('summary: wave %s (%s%s, lasted %.0fs) had: %s'):format(
					tostring(wave),
					tostring(workspace:GetAttribute('WaveDefenseMode') or '?'),
					seenEnv and (', ' .. seenEnv .. ' wave') or '',
					os.clock() - waveAt,
					table.concat(seenOrder, ' + ')
				))
			end
			seenNames, seenOrder, seenEnv = {}, {}, nil
			wave = now
			waveAt = os.clock()
			strikeAt = nil
			vaelithFiredWave = nil
			G.SB2AutoResetFiredVaelith = nil
			bossSeenAt = nil
			bossNewAt = nil
			bossGoneAt = nil
			bossSeenLogged = false
			bossCovered = {}
			bossInst = setmetatable({}, { __mode = 'k' })
			G.SB2AutoResetBossCovered = nil
			bossMissNoted = false
			riftSeenAt = nil
			bobNotes = 0
			firedWave = nil
			G.SB2AutoResetFiredWave = nil
			rubMob, rubSeenAt, rubLastPos, rubStillAt, rubReadyAt = nil, nil, nil, nil, nil
		end
		track(workspace:GetAttributeChangedSignal('Wave'):Connect(onWaveChanged))

		-- Bob / Wisp wave notes: what appears during them goes to the log (first 40 things per wave).
		local NOTE_ENVS = { Bob = true, Wisp = true }
		local function bobNote(kind, inst)
			local env = workspace:GetAttribute('WaveDefenseEnvironment')
			if bobNotes < 40 and inst.Name ~= 'DamageText' and NOTE_ENVS[env] then
				bobNotes += 1
				resetLog(('%s-wave %s %s "%s" %.1fs into the wave'):format(tostring(env), kind, inst.ClassName, inst.Name, os.clock() - waveAt))
			end
		end
		do
			local mobsFolder = workspace:FindFirstChild('Mobs')
			if mobsFolder then
				track(mobsFolder.ChildAdded:Connect(function(inst)
					bobNote('mob', inst)
				end))
			end
		end

		-- A Tempest lightning strike is the TempestStrike skill's "VFX" part dropped into workspace.
		track(workspace.ChildAdded:Connect(function(inst)
			bobNote('workspace', inst)
			if strikeAt == nil and inst.Name == 'VFX' and inst:FindFirstChild('StrikeSFX') ~= nil then
				strikeAt = os.clock()
			end
		end))

		local function dialogueShowing()
			local ok, vis = pcall(function()
				return LocalPlayer.PlayerGui.CardinalUI.PlayerUI.Popups.EnemyDialogue.Visible
			end)
			return ok and vis == true
		end

		-- The Rifts of Chaos are mobs named "Rift", one per spawn point in WaveDefenseRifts.
		local function countMobsNamed(name)
			local mobs = workspace:FindFirstChild('Mobs')
			local n = 0
			if mobs then
				for _, mob in ipairs(mobs:GetChildren()) do
					if mob.Name == name and mob:GetAttribute('Died') ~= true then
						n += 1
					end
				end
			end
			return n
		end
		local function countRifts()
			return countMobsNamed('Rift')
		end
		local function countWaveMobs()
			local mobs = workspace:FindFirstChild('Mobs')
			local n = 0
			if mobs then
				for _, mob in ipairs(mobs:GetChildren()) do
					if mob.Name ~= 'Reward Chest' and mob:GetAttribute('Died') ~= true then
						n += 1
					end
				end
			end
			return n
		end
		local function waveMobNames()
			local mobs = workspace:FindFirstChild('Mobs')
			local names = {}
			if mobs then
				for _, mob in ipairs(mobs:GetChildren()) do
					if mob.Name ~= 'Reward Chest' and mob:GetAttribute('Died') ~= true then
						names[#names + 1] = mob.Name
					end
				end
			end
			return names
		end
		local function countBobs()
			local mobs = workspace:FindFirstChild('Mobs')
			local n = 0
			if mobs then
				for _, mob in ipairs(mobs:GetChildren()) do
					if string.find(string.lower(mob.Name), 'bob', 1, true) and mob:GetAttribute('Died') ~= true then
						n += 1
					end
				end
			end
			return n
		end
		local function riftsExpected()
			local ok, n = pcall(function()
				return #workspace.WaveDefenseStuff.WaveDefenseRifts:GetChildren()
			end)
			return ok and n > 0 and n or 4
		end

		-- "Saurus, the All-Seeing" (not Reptasaurus), alive.
		local function findSaurus()
			local mobs = workspace:FindFirstChild('Mobs')
			if not mobs then
				return nil
			end
			for _, mob in ipairs(mobs:GetChildren()) do
				if string.sub(string.lower(tostring(mob.Name)), 1, 6) == 'saurus' and mob:GetAttribute('Died') ~= true then
					local entity = mob:FindFirstChild('Entity')
					local health = entity and entity:FindFirstChild('Health')
					local ok, hp = pcall(function()
						return health.Value
					end)
					if health and ok and type(hp) == 'number' and hp > 0 then
						return mob
					end
				end
			end
			return nil
		end

		local function findVaelith()
			local mobs = workspace:FindFirstChild('Mobs')
			if not mobs then
				return nil
			end
			for _, mob in ipairs(mobs:GetChildren()) do
				if string.sub(string.lower(tostring(mob.Name)), 1, 7) == 'vaelith' and mob:GetAttribute('Died') ~= true then
					local entity = mob:FindFirstChild('Entity')
					local health = entity and entity:FindFirstChild('Health')
					local ok, hp = pcall(function()
						return health.Value
					end)
					if health and ok and type(hp) == 'number' and hp > 0 then
						return mob
					end
				end
			end
			return nil
		end

		local function findRubricatus()
			local mobs = workspace:FindFirstChild('Mobs')
			if not mobs then
				return nil
			end
			for _, mob in ipairs(mobs:GetChildren()) do
				if string.find(string.lower(tostring(mob.Name)), 'rubricatus', 1, true)
					and mob:GetAttribute('Died') ~= true
				then
					local entity = mob:FindFirstChild('Entity')
					local health = entity and entity:FindFirstChild('Health')
					local ok, hp = pcall(function()
						return health.Value
					end)
					if health and ok and type(hp) == 'number' and hp > 0 then
						return mob
					end
				end
			end
			return nil
		end

		local function fire(why, detail, keepWaveOpen)
			-- keepWaveOpen: group sends don't count as "this wave's send" (special waves still get theirs)
			if not keepWaveOpen then
				firedWave = wave
				G.SB2AutoResetFiredWave = wave
			end
			-- everything alive right now is covered by this send
			local mobsF = workspace:FindFirstChild('Mobs')
			for _, mob in ipairs(mobsF and mobsF:GetChildren() or {}) do
				groupInst[mob] = os.clock() -- when it was covered; still alive much later = missed
			end
			groupFirstAt, groupLastNewAt, groupLastCount = nil, nil, 0
			local ok, err = runCommand(RESET_COMMAND)
			local dry = G.SB2AutoResetDryRun == true and ' (dry run, not sent)' or ''
			resetLog(('%s %s%s%s'):format(ok and 'SENT' or ('FAILED ' .. tostring(err)), why, detail and (' ' .. detail) or '', dry))
			Library:Notify(ok and ('ResetMobs sent — ' .. why .. dry) or ('ResetMobs failed — ' .. tostring(err)), 4)
		end

		-- Dead, despawned, or at 0 HP. (A boss whose model gets swapped shows up as a new instance,
		-- which the boss check treats as a fresh boss and sends for anyway.)
		local function mobGone(mob)
			if mob.Parent == nil or mob:GetAttribute('Died') == true then
				return true
			end
			local entity = mob:FindFirstChild('Entity')
			local health = entity and entity:FindFirstChild('Health')
			local ok, hp = pcall(function()
				return health.Value
			end)
			return health ~= nil and ok and type(hp) == 'number' and hp <= 0
		end

		local function bossMobNames(list)
			local t = {}
			for _, mob in ipairs(list) do
				t[#t + 1] = tostring(mob.Name)
			end
			return table.concat(t, ' + ')
		end

		-- Returns true when it sent a retry this tick.
		local function checkBossPending(now)
			if not bossPending then
				return false
			end
			local alive = {}
			for _, mob in ipairs(bossPending.mobs) do
				if not mobGone(mob) then
					alive[#alive + 1] = mob
				end
			end
			if #alive == 0 then
				resetLog(('boss reset confirmed: dead %.2fs after send %d (%s)'):format(now - bossPending.at, bossPending.tries, bossPending.names))
				bossPending = nil
				return false
			end
			if now - bossPending.at < VERIFY_AFTER then
				return false
			end
			if bossPending.tries >= VERIFY_TRIES then
				resetLog(('boss reset NOT taking: %s still alive %.1fs after send %d, giving up'):format(bossMobNames(alive), now - bossPending.at, bossPending.tries))
				bossPending = nil
				return false
			end
			if settings.resetMobs ~= true then
				bossPending = nil
				return false
			end
			bossPending.tries += 1
			bossPending.at = now
			bossPending.mobs = alive
			bossPending.names = bossMobNames(alive)
			fire(('Elite boss wave RETRY (send %d)'):format(bossPending.tries), ('%.1fs into the wave, still alive %.1fs after the last send: %s'):format(now - waveAt, VERIFY_AFTER, bossPending.names))
			return true
		end

		-- True if this mob keeps its own reset timing (so the group send leaves it alone).
		local function ownTiming(mob, bossSpec)
			local low = string.lower(tostring(mob.Name))
			if string.find(low, 'rubricatus', 1, true) or string.sub(low, 1, 7) == 'vaelith' then
				return true
			end
			if wave == 23 and string.sub(low, 1, 6) == 'saurus' and workspace:GetAttribute('WaveDefenseMode') == 'Elite' then
				return true
			end
			if bossSpec then
				for _, need in ipairs(bossSpec) do
					local pat = need[1]
					if string.sub(pat, 1, 1) == '^' then
						if string.sub(low, 1, #pat - 1) == string.sub(pat, 2) then
							return true
						end
					elseif string.find(low, pat, 1, true) then
						return true
					end
				end
			end
			return false
		end

		-- Every mob group. Returns true when it sent this tick.
		local function groupStep(now)
			if settings.resetMobs ~= true or settings.resetGroups == false then
				grp.runOff = false -- switching it off and on again restarts it
				groupFirstAt, groupLastNewAt, groupLastCount = nil, nil, 0
				return false
			end
			if grp.wave ~= wave then
				if grp.wave == nil or wave < grp.wave then
					grp.runOff = false -- new run
				end
				grp.wave, grp.sends, grp.retries, grp.stopped, grp.emptyAt = wave, 0, 0, nil, nil
			end
			if grp.runOff then
				return false
			end
			local envNow = workspace:GetAttribute('WaveDefenseEnvironment')
			if envNow == 'Tempest' or envNow == 'Rift' or envNow == 'Bob' or envNow == 'Wisp' or envNow == 'Lava' then
				return false -- special waves only get their own timed send (Lava: a timer, clearing its Volcano does not end it)
			end
			-- v47: Horde is a ~75s "Survive for" timer that feeds enemies one at a time. Clear all of it
			-- except the last seconds: the 2026-12-20 run went quiet right after a clear at the timer's end.
			local horde = string.find(tostring(envNow), 'Horde', 1, true) ~= nil -- also Elite 99's "Awakened Horde" (173s)
			if horde then
				local left = tonumber(workspace:GetAttribute('WaveCountdown'))
				local note = tostring(workspace:GetAttribute('CountdownNote'))
				local timed = string.find(note, 'Survive', 1, true) ~= nil
				-- v50: after the timer comes "Clear the remaining mobs." and the wave only ends once they are dead
				local cleanup = string.find(note, 'remaining', 1, true) ~= nil
				if timed and left and left <= grp.HORDE_END then
					grp.holdUntil = now + 2 -- through the moment the timer runs out
				end
				if not cleanup and now < (grp.holdUntil or 0) then
					groupFirstAt, groupLastNewAt, groupLastCount = nil, nil, 0
					return false
				end
			end
			local bossSpec = workspace:GetAttribute('WaveDefenseMode') == 'Elite' and ELITE_BOSS_WAVES[wave] or nil
			local fresh, missed, anyAlive, chest = {}, 0, false, false
			local mobsF = workspace:FindFirstChild('Mobs')
			for _, mob in ipairs(mobsF and mobsF:GetChildren() or {}) do
				if mob.Name == 'Reward Chest' then
					chest = true
				elseif mob:IsA('Model') and mob.Name ~= 'DamageText' and not mobGone(mob) then
					anyAlive = true
					local covered = groupInst[mob]
					local leftover = type(covered) == 'number' and now - covered >= grp.LEFTOVER
					if not covered or leftover then
						if ownTiming(mob, bossSpec) then
							groupInst[mob] = true -- handled by its own branch
						else
							fresh[#fresh + 1] = mob.Name
							missed += leftover and 1 or 0
						end
					end
				end
			end
			-- Softlock watch: cleared, nothing left, and the next wave never comes.
			local surviving = string.find(tostring(workspace:GetAttribute('CountdownNote')), 'Survive', 1, true) ~= nil
			if anyAlive or chest or surviving or horde or grp.sends == 0 then
				grp.emptyAt = nil
			else
				grp.emptyAt = grp.emptyAt or now
				if now - grp.emptyAt >= grp.STALL then
					grp.runOff = true
					resetLog(('SOFTLOCK? no enemies and no new wave for %ds after a clear (env %s) - normal clears off for this run'):format(grp.STALL, tostring(envNow)))
					Library:Notify('This run looks softlocked. Clearing normal enemies is off until the next run.', 10)
				end
			end
			if #fresh == 0 or grp.stopped then
				groupFirstAt, groupLastNewAt, groupLastCount = nil, nil, 0
				return false
			end
			if not groupFirstAt then
				groupFirstAt, groupLastNewAt, groupLastCount = now, now, #fresh
			elseif #fresh > groupLastCount then
				groupLastNewAt, groupLastCount = now, #fresh
			end
			local ready = now - waveAt >= grp.WAVE_MIN and (now - groupLastNewAt >= GROUP_SETTLE or now - groupFirstAt >= GROUP_MAX)
			if ready and now - lastGroupSendAt >= math.max(0.3, tonumber(settings.resetGroupGap) or 0.5) then
				local retry = missed == #fresh
				if retry then
					grp.retries += 1
				else
					grp.sends += 1
				end
				if grp.sends > (horde and 1000 or grp.MAX_SENDS) or grp.retries > 3 then
					grp.stopped = grp.retries > 3 and 'clears are not taking' or 'many groups'
					resetLog(('normal clears stopped for this wave: %s (env %s)'):format(grp.stopped, tostring(envNow)))
					return false
				end
				lastGroupSendAt = now
				local shown = {}
				for i = 1, math.min(#fresh, 6) do
					shown[i] = fresh[i]
				end
				fire(retry and 'mob group again (missed)' or 'mob group', ('%d %s, %.1fs into the wave, env %s: %s%s'):format(#fresh, retry and 'left over' or 'new', now - waveAt, tostring(envNow), table.concat(shown, ' + '), #fresh > 6 and ' …' or ''), true)
				return true
			end
			return false
		end

		-- v28 Spooky Dungeon: once any mob has been hit in a run (NickB926 is the one fighting), send
		-- ResetMobs nonstop (every frame, own loop) until the run is over, then wait for a hit again.
		local SPOOKY_PLACE = 90146846345660
		local dgArmed, dgSends, dgStartAt = false, 0, nil
		-- v33: arms once EVERY other player in the server (whoever is here, no fixed names) has hit
		-- a mob (their name shows up under mob.Entity.Health). v31 used a fixed list of 3 names.
		local dgHitBy = {}
		-- v48: clears by mob name (ResetMobs;<name>) and never sends a Terror name, so a late or laggy
		-- command can't hit him ("Terror Incarnate" and "Terror Incarnātus, The Eldritch Unbound").
		local DG_NAME_GAP = 0.5 -- seconds before the same name is sent again
		local dgNameAt = {}
		local function dgNamesDue(now)
			local due, seen = {}, {}
			local mobsF = workspace:FindFirstChild('Mobs')
			for _, mob in ipairs(mobsF and mobsF:GetChildren() or {}) do
				local name = mob.Name
				if not seen[name] and mob:IsA('Model') and mob:FindFirstChild('Entity') and name ~= 'Reward Chest' and name ~= 'DamageText'
					and not string.find(string.lower(name), 'terror', 1, true)
					and not string.find(string.lower(name), 'tentacle', 1, true) -- v60: Terror's tentacles are saved too
					-- v59: nor a name that is itself a piece of a Terror name, in case the command matches part of a name
					and not string.find('terror incarnate', string.lower(name), 1, true)
					and not string.find('terror incarnātus, the eldritch unbound', string.lower(name), 1, true)
					and not string.find(name, '[;@]')
					and not mobGone(mob)
				then
					seen[name] = true
					if now - (dgNameAt[name] or -math.huge) >= DG_NAME_GAP then
						dgNameAt[name] = now
						due[#due + 1] = name
					end
				end
			end
			return due
		end
		local function othersHere()
			local n = 0
			for _, plr in ipairs(Players:GetPlayers()) do
				if plr ~= LocalPlayer then
					n += 1
				end
			end
			return n
		end
		local function dungeonRunActive()
			if workspace:GetAttribute('DungeonTimeLimitFormatted') == nil then
				return false
			end
			-- rewards screen up = run over (even if the timer attribute hasn't cleared yet)
			local ok, shown = pcall(function()
				return LocalPlayer.PlayerGui.CardinalUI.PlayerUI.Popups.Dungeon.Rewards.Visible
			end)
			return not (ok and shown == true)
		end
		local function mobHit(mob)
			-- dungeon mobs lose HitLives per hit (Health can stay full); either one dropping = hit
			local entity = mob:FindFirstChild('Entity')
			for _, key in ipairs({ 'HitLives', 'Health' }) do
				local v = entity and entity:FindFirstChild(key)
				if v then
					local ok, hit = pcall(function()
						return v.MaxValue ~= nil and v.Value < v.MaxValue
					end)
					if ok and hit == true then
						return true
					end
				end
			end
			return false
		end
		local function dgAllowed()
			return settings.resetMobs == true and #listStrangers() == 0 and othersHere() > 0
		end
		local function disarm(why)
			if dgArmed then
				resetLog(('dungeon: stopped after %d sends, %.1fs (%s)'):format(dgSends, os.clock() - (dgStartAt or os.clock()), why))
			end
			dgArmed, dgSends, dgStartAt = false, 0, nil
			G.SB2SpookyResetArmed = false
			dgHitBy = {}
		end
		local function dungeonStep(now)
			if settings.resetMobs ~= true then
				disarm('turned off')
				setResetStatus('dungeon — off')
				return
			end
			if #listStrangers() > 0 then
				disarm('non-whitelisted player')
				setResetStatus('paused — non-whitelisted player here')
				return
			end
			if othersHere() == 0 then
				disarm('nobody else here')
				setResetStatus('dungeon — waiting for someone to join')
				return
			end
			if not dungeonRunActive() then
				disarm('run over')
				setResetStatus('dungeon — waiting for a run')
				return
			end
			if dgArmed then
				setResetStatus(('dungeon — %s (%d sent)'):format(settings.resetUntilTerror == false and 'spamming' or 'clearing by name, not Terror', dgSends))
				return
			end
			local mobsF = workspace:FindFirstChild('Mobs')
			for _, mob in ipairs(mobsF and mobsF:GetChildren() or {}) do
				local hp = mob:FindFirstChild('Entity') and mob.Entity:FindFirstChild('Health')
				if hp and mobHit(mob) then -- credit: their tag on a mob that really took damage
					for _, plr in ipairs(Players:GetPlayers()) do
						if hp:FindFirstChild(plr.Name) then
							dgHitBy[plr.Name] = true
						end
					end
				end
			end
			local waiting, hitters = {}, {}
			for _, plr in ipairs(Players:GetPlayers()) do
				if plr ~= LocalPlayer then -- v41: doesn't wait for this account to hit anything
					if dgHitBy[plr.Name] then
						hitters[#hitters + 1] = plr.Name
					else
						waiting[#waiting + 1] = plr.Name
					end
				end
			end
			if #waiting > 0 then
				setResetStatus('dungeon — waiting for ' .. table.concat(waiting, ', ') .. ' to hit a mob')
				return
			end
			local firstHitter = table.concat(hitters, ', ')
			do
				do
					dgArmed, dgSends, dgStartAt = true, 0, now
					G.SB2SpookyResetArmed = true
					resetLog(('dungeon: everyone here (%s) hit a mob — sending %s'):format(firstHitter, settings.resetUntilTerror == false and RESET_COMMAND .. ' nonstop until the run ends' or 'ResetMobs by name, never Terror'))
					local myToken = G.SB2AutoResetToken
					task.spawn(function()
						local lastSend = 0
						local dgSent = {}
						while dgArmed and alive and G.SB2AutoResetToken == myToken do
							-- getgenv().SB2ResetInterval: min seconds between sends (0 = every frame)
							local gap = tonumber(G.SB2ResetInterval) or 0
							if not (dungeonRunActive() and dgAllowed()) then
								-- nothing to send
							elseif settings.resetUntilTerror ~= false then
								for _, name in ipairs(dgNamesDue(os.clock())) do
									dgSends += 1
									if not dgSent[name] then
										dgSent[name] = true
										resetLog(('dungeon: clearing "%s" (area %s)'):format(name, tostring(workspace:GetAttribute('CurrentArea'))))
									end
									runCommand('ResetMobs;' .. name)
								end
							elseif os.clock() - lastSend >= gap then
								lastSend = os.clock()
								-- per frame: getgenv().SB2ResetPerFrame (default 1: measured as fast as 10, a tenth of the traffic)
								for _ = 1, math.clamp(tonumber(G.SB2ResetPerFrame) or 1, 1, 20) do
									dgSends += 1
									runCommand(RESET_COMMAND)
								end
							end
							RunService.Heartbeat:Wait() -- every frame
						end
					end)
					return
				end
			end
		end

		local function step()
			local now = os.clock()
			if game.PlaceId == SPOOKY_PLACE then
				dungeonStep(now)
				return
			end
			onWaveChanged()
			if wave ~= nil then
				for _, name in ipairs(waveMobNames()) do
					if not seenNames[name] and #seenOrder < 30 then
						seenNames[name] = true
						seenOrder[#seenOrder + 1] = name
					end
				end
				local env = workspace:GetAttribute('WaveDefenseEnvironment')
				if env == 'Tempest' or env == 'Rift' or env == 'Bob' or env == 'Wisp' then
					seenEnv = env
				end
			end
			if dialogueShowing() then
				dialogueGoneAt = nil
				dialogueSeenWave = wave
			elseif not dialogueGoneAt then
				dialogueGoneAt = now
			end
			if wave == nil or not inRun() then
				setResetStatus('not in a run')
				return
			end
			-- Whitelist: nothing is sent while someone not on it is in the server.
			if #listStrangers() > 0 then
				bossPending = nil
				groupFirstAt, groupLastNewAt, groupLastCount = nil, nil, 0
				setResetStatus('paused — non-whitelisted player here')
				return
			end
			if groupStep(now) then
				setResetStatus(('sent for a new mob group on wave %s'):format(tostring(wave)))
				return
			end
			-- Elite boss waves. (Above the "already sent this wave" stop: late bosses get their own send.)
			local bossSpec = ELITE_BOSS_WAVES[wave]
			local envNow = workspace:GetAttribute('WaveDefenseEnvironment')
			local specialEnv = envNow == 'Tempest' or envNow == 'Rift' or envNow == 'Bob' or envNow == 'Wisp'
			if bossSpec and not specialEnv and workspace:GetAttribute('WaveDefenseMode') == 'Elite' then
				local names = waveMobNames()
				local aliveMobs = {}
				do
					local mobsF = workspace:FindFirstChild('Mobs')
					for _, mob in ipairs(mobsF and mobsF:GetChildren() or {}) do
						if mob.Name ~= 'Reward Chest' and mob:GetAttribute('Died') ~= true then
							aliveMobs[#aliveMobs + 1] = mob
						end
					end
				end
				local counts, fresh, freshInst, anyIn = {}, {}, {}, false
				for i, need in ipairs(bossSpec) do
					local pat, prefix = need[1], false
					if string.sub(pat, 1, 1) == '^' then
						pat, prefix = string.sub(pat, 2), true
					end
					local covered = bossCovered[i] or 0
					local n = covered
					for _, mob in ipairs(aliveMobs) do
						local low = string.lower(mob.Name)
						local hit
						if prefix then
							hit = string.sub(low, 1, #pat) == pat
						else
							hit = string.find(low, pat, 1, true) ~= nil
						end
						if hit then
							anyIn = true
							if not bossInst[mob] and n < need[2] then
								n += 1
								fresh[#fresh + 1] = mob.Name
								freshInst[#freshInst + 1] = mob
							end
						end
					end
					counts[i] = n
				end
				if checkBossPending(now) then
					setResetStatus('boss wave — boss still alive, re-sent')
					return
				end
				if settings.resetMobs ~= true then
					setResetStatus('boss wave — off')
				elseif #fresh == 0 then
					if bossNewAt then
						bossGoneAt = bossGoneAt or now
						if now - bossGoneAt > BOSS_GAP then
							resetLog(('boss wave: boss gone for %.1fs before the send timer finished (timer reset)'):format(now - bossGoneAt))
							bossNewAt = nil
							bossGoneAt = nil
						end
					end
					if next(bossCovered) ~= nil then
						setResetStatus(('sent on wave %s — watching for more bosses'):format(tostring(wave)))
					else
						setResetStatus('boss wave — waiting for the boss')
						if not anyIn and not bossMissNoted and #names > 0 and now - waveAt >= 25 then
							bossMissNoted = true
							resetLog('boss wave: expected boss not seen after 25s; alive: ' .. table.concat(names, ' + '))
						end
					end
				else
					bossSeenAt = bossSeenAt or now
					bossNewAt = bossNewAt or now
					bossGoneAt = nil
					if not bossSeenLogged then
						bossSeenLogged = true
						resetLog(('boss wave: saw %s %.1fs in'):format(table.concat(fresh, ' + '), now - waveAt))
					end
					-- single-boss waves send at once; with several bosses wait a moment so close spawns share a send
					local wait = (tonumber(bossSpec.delay) or 0) + ((#bossSpec > 1 or bossSpec[1][2] > 1) and BOSS_BATCH or 0)
					if now - bossNewAt < wait then
						setResetStatus(('boss wave — sending in %.1fs'):format(wait - (now - bossNewAt)))
					else
						for i, n in ipairs(counts) do
							bossCovered[i] = math.max(bossCovered[i] or 0, n)
						end
						for _, mob in ipairs(freshInst) do
							bossInst[mob] = true
						end
						G.SB2AutoResetBossCovered = { wave = wave, counts = bossCovered, inst = bossInst }
						bossNewAt = nil
						fire('Elite boss wave', ('%.1fs into the wave, for: %s'):format(now - waveAt, table.concat(fresh, ' + ')))
						-- watch these (plus any still-unconfirmed ones from an earlier send) die
						local watch = {}
						if bossPending then
							for _, mob in ipairs(bossPending.mobs) do
								if not mobGone(mob) then
									watch[#watch + 1] = mob
								end
							end
						end
						for _, mob in ipairs(freshInst) do
							watch[#watch + 1] = mob
						end
						bossPending = { at = now, tries = 1, mobs = watch, names = bossMobNames(watch) }
					end
				end
				return
			end

			-- Vaelith: checked before the "already sent this wave" stop, on purpose.
			if settings.resetMobs == true and vaelithFiredWave ~= wave and findVaelith() then
				vaelithFiredWave = wave
				G.SB2AutoResetFiredVaelith = wave
				fire('Vaelith', ('%.1fs into the wave'):format(now - waveAt))
				return
			end
			if firedWave == wave then
				setResetStatus(('sent on wave %s'):format(tostring(wave)))
				return
			end

			-- Saurus: Elite, wave 23.
			if wave == 23 and workspace:GetAttribute('WaveDefenseMode') == 'Elite' then
				if settings.resetMobs ~= true then
					setResetStatus('Saurus wave — off')
				elseif not findSaurus() then
					setResetStatus('Saurus wave — waiting for Saurus')
				else
					fire('Saurus', ('%.1fs into the wave'):format(now - waveAt))
				end
				return
			end


			-- Thunder wave.
			if workspace:GetAttribute('WaveDefenseEnvironment') == 'Tempest' then
				if settings.resetMobs ~= true then
					setResetStatus('thunder wave — off')
				elseif not strikeAt or now - waveAt < 1 then
					setResetStatus('thunder wave — waiting for lightning')
				elseif not dialogueGoneAt or now - dialogueGoneAt < 0.5 then
					-- 0.5s: the dialogue blinks off for a moment between two lines.
					setResetStatus('thunder wave — waiting for the dialogue to close')
				else
					fire('thunder wave', ('%.1fs into the wave, %.1fs after first strike'):format(now - waveAt, now - strikeAt))
				end
				return
			end

			-- Rift wave.
			if workspace:GetAttribute('WaveDefenseEnvironment') == 'Rift' then
				local n = countRifts()
				if settings.resetMobs ~= true then
					setResetStatus('Rift wave — off')
				elseif n == 0 then
					setResetStatus('Rift wave — waiting for the rifts')
				else
					riftSeenAt = riftSeenAt or now
					-- All of them in, or 1.5s after the first one if some never show up.
					if n >= riftsExpected() or now - riftSeenAt >= 1.5 then
						fire('Rift wave', ('%d rifts, %.1fs into the wave'):format(n, now - waveAt))
					else
						setResetStatus(('Rift wave — %d rifts spawned'):format(n))
					end
				end
				return
			end

			-- Bob wave.
			if workspace:GetAttribute('WaveDefenseEnvironment') == 'Bob' then
				if settings.resetMobs ~= true then
					setResetStatus('Bob wave — off')
				elseif countBobs() == 0 and countWaveMobs() == 0 then
					setResetStatus('Bob wave — waiting for the mobs')
				else
					fire('Bob wave', ('%.1fs into the wave'):format(now - waveAt))
				end
				return
			end

			-- Wisp wave.
			if workspace:GetAttribute('WaveDefenseEnvironment') == 'Wisp' then
				if settings.resetMobs ~= true then
					setResetStatus('Wisp wave — off')
				elseif countWaveMobs() == 0 then
					setResetStatus('Wisp wave — waiting for the mobs')
				elseif dialogueSeenWave ~= wave and now - waveAt < 20 then
					setResetStatus('Wisp wave — waiting for the dialogue')
				elseif not dialogueGoneAt then
					setResetStatus('Wisp wave — waiting for the dialogue to close')
				elseif now - dialogueGoneAt < WISP_DELAY then
					setResetStatus(('Wisp wave — sending in %.1fs'):format(WISP_DELAY - (now - dialogueGoneAt)))
				else
					fire('Wisp wave', ('%.1fs into the wave, %.1fs after the dialogue closed'):format(now - waveAt, now - dialogueGoneAt))
				end
				return
			end

			-- Rubricatus.
			local rub = findRubricatus()
			if rub then
				if settings.resetMobs ~= true then
					setResetStatus('Rubricatus — off')
					return
				end
				if rub ~= rubMob then
					rubMob, rubSeenAt, rubLastPos, rubStillAt, rubReadyAt = rub, now, nil, nil, nil
				end
				if not rubReadyAt then
					-- He drops in from above: spawned = he has stopped moving for half a second.
					local root = rub:FindFirstChild('HumanoidRootPart') or rub.PrimaryPart
					local pos = root and root.Position
					if pos then
						if rubLastPos and (pos - rubLastPos).Magnitude < 0.2 then
							rubStillAt = rubStillAt or now
						else
							rubStillAt = nil
						end
						rubLastPos = pos
					end
					if rubStillAt and now - rubStillAt >= 0.5 then
						rubReadyAt = rubStillAt
					elseif now - rubSeenAt >= 6 then
						rubReadyAt = now -- never settled: stop waiting
					else
						setResetStatus('Rubricatus — spawning')
						return
					end
				end
				local delay = tonumber(settings.resetRubDelay) or 2
				local left = delay - (now - rubReadyAt)
				if left > 0 then
					setResetStatus(('Rubricatus spawned — sending in %.1fs'):format(left))
				else
					fire('Rubricatus', ('%.1fs after he appeared, %.1fs after he settled'):format(now - rubSeenAt, now - rubReadyAt))
				end
				return
			end

			setResetStatus(('wave %s — waiting for a special wave / Rubricatus'):format(tostring(wave)))
		end

		local token = {}
		G.SB2AutoResetToken = token
		task.spawn(function()
			while alive and G.SB2AutoResetToken == token do
				local ok, err = pcall(step)
				if not ok then
					warn('[AutoBetween] ResetMobs: ' .. tostring(err))
				end
				task.wait(0.1)
			end
		end)
	end)
	if not okReset then
		warn('[AutoBetween] auto ResetMobs failed to load: ' .. tostring(errReset))
	end
end

---------------------------------------------------------------------------
-- v35s: players AutoBetween never teleports and never takes collision off (they stay whitelisted).
-- UserIds; lonewolfclasher = 360470140.
G.SB2AutoBetweenExcludeIds = type(G.SB2AutoBetweenExcludeIds) == 'table' and G.SB2AutoBetweenExcludeIds or { [360470140] = true }
local function abExcluded(p)
	local t = G.SB2AutoBetweenExcludeIds
	return p ~= nil and type(t) == 'table' and t[tonumber(p.UserId)] == true
end
-- v35 Teleport others onto mobs (Pyrixl only — needs the mod command rank)
--   As soon as a new mob spawns (Mobs.ChildAdded), sends
--     TeleportPlayer;@others;Pyrixl;X;Y;Z
--   The game reads X;Y;Z as an offset from the target player (Pyrixl) in Pyrixl's own facing
--   (tested: Pyrixl;0;40;0 = 40 straight up; NickB926;30;0;0 = 30 to NickB926's right), so the
--   mob's world position is turned into that offset with PointToObjectSpace.
--   One send per batch of mobs (the first mob of the batch); the rest of the batch within
--   TP_GAP seconds is skipped. Between runs only (in the Spooky Dungeon ResetMobs kills mobs before they settle).
--   Never sent while a player who is not on the whitelist is in the server (@others would move them).
---------------------------------------------------------------------------
if LocalPlayer.UserId == 475975042 then
	local okTp, errTp = pcall(function()
		local TP_GAP = 1.0
		local SPOOKY = 90146846345660
		if settings.tpOthersToMobs == nil then
			settings.tpOthersToMobs = false
		end
		if type(settings.tpOthersHeight) ~= 'number' then
			settings.tpOthersHeight = 3
		end
		saveSettings()

		-- FPS boost: 3D rendering off, graphics quality 1, fps cap 240. Measured on Pyrixl:
		-- 54 -> 85 fps between runs. Saved in settings.fpsBoost (on by default).
		if settings.fpsBoost == nil then
			settings.fpsBoost = true
			saveSettings()
		end
		local function applyFpsBoost(on)
			pcall(function()
				RunService:Set3dRenderingEnabled(not on)
			end)
			pcall(function()
				local rs = (getrenv and getrenv().settings or settings)()
				rs.Rendering.QualityLevel = on and Enum.QualityLevel.Level01 or Enum.QualityLevel.Automatic
			end)
			pcall(setfpscap, on and 240 or 60)
		end
		applyFpsBoost(settings.fpsBoost == true)
		local LagBox = MainTab:AddLeftGroupbox('FPS / lag')
		LagBox:AddToggle('ABFpsBoost', {
			Text = 'FPS boost (3D off + low graphics)',
			Default = settings.fpsBoost == true,
			Tooltip = 'Turns off 3D rendering (the game world stops drawing; UI still shows), sets graphics to the lowest level and lifts the fps cap to 240. Pyrixl went from ~54 to ~85 fps. Saved, so it comes back after a rejoin. Windows High priority is separate (not settable from here).',
		}):OnChanged(function(v)
			settings.fpsBoost = v == true
			saveSettings()
			applyFpsBoost(settings.fpsBoost)
		end)

		local TpBox = MainTab:AddLeftGroupbox('Teleport others onto mobs')
		TpBox:AddToggle('ABTpOthersToMobs', {
			Text = 'Teleport others onto new mobs',
			Default = settings.tpOthersToMobs == true,
			Tooltip = 'As soon as a mob spawns, teleports every other player (@others) onto it. Between runs: onto each new mob. Spooky Dungeon: between runs, onto the spot where the first bats spawn. Waits for the mob to stop moving and never sends anyone where there is no ground below.',
		}):OnChanged(function(v)
			settings.tpOthersToMobs = v == true
			saveSettings()
		end)
		TpBox:AddSlider('ABTpOthersHeight', {
			Text = 'Studs above the mob',
			Default = settings.tpOthersHeight,
			Min = 0,
			Max = 20,
			Rounding = 0,
		}):OnChanged(function(v)
			if type(v) == 'number' then
				settings.tpOthersHeight = v
				saveSettings()
			end
		end)
		local tpLabel = TpBox:AddLabel('Teleports sent: 0')
		local sent, lastAt = 0, -math.huge

		local function inPlace()
			if tonumber(game.PlaceId) == SPOOKY then
				return false -- Spooky uses the pre-wave spawn spot instead (below)
			end
			return inRun()
		end
		local function othersAllWhitelisted()
			if strangersHere then
				return false
			end
			local ok, list = pcall(listStrangers)
			if not ok or type(list) ~= 'table' or #list > 0 then
				return false
			end
			return #Players:GetPlayers() > 1
		end
		-- A mob is created at a temporary spot and moved to its real one a moment later (v35 first
		-- test sent NickB926 to a Vampiric Bat's temporary spot over the void). So: wait until the
		-- position holds still, then only send if there is ground under it.
		local function rawPos(mob)
			local root = mob:FindFirstChild('HumanoidRootPart') or mob.PrimaryPart
			if root and root:IsA('BasePart') then
				return root.Position
			end
			if mob:IsA('Model') and mob:FindFirstChildWhichIsA('BasePart', true) then
				return mob:GetPivot().Position
			end
			return nil
		end
		local function mobPos(mob)
			local t0 = os.clock()
			local prev
			while mob.Parent and os.clock() - t0 < 2 do
				local p = rawPos(mob)
				if p and prev and (p - prev).Magnitude < 4 and os.clock() - t0 >= 0.15 then
					return p
				end
				prev = p
				task.wait(0.05)
			end
			return nil
		end
		local function groundUnder(p)
			local params = RaycastParams.new()
			params.FilterType = Enum.RaycastFilterType.Exclude
			local skip = {}
			for _, pl in ipairs(Players:GetPlayers()) do
				if pl.Character then
					skip[#skip + 1] = pl.Character
				end
			end
			local mobsF = workspace:FindFirstChild('Mobs')
			if mobsF then
				skip[#skip + 1] = mobsF
			end
			params.FilterDescendantsInstances = skip
			local hit = workspace:Raycast(p + Vector3.new(0, 5, 0), Vector3.new(0, -150, 0), params)
			return hit and hit.Position or nil
		end
		local function tpLog(line)
			pcall(function()
				local f = 'PlayerTools/_tpothers_log_' .. ACCT .. '.txt'
				local text = os.date('%H:%M:%S') .. ' ' .. line .. '\n'
				if isfile(f) then appendfile(f, text) else writefile(f, text) end
			end)
		end

		-- who gets teleported: everyone except Pyrixl and the names in TP_SKIP
		local TP_SKIP = {} -- empty: everyone (sent as one @others command)
		local function tpTarget(pl)
			return pl ~= LocalPlayer and not TP_SKIP[pl.Name] and not abExcluded(pl)
		end
		local sendTo
		local tpBusy = false
		local missStreak = 0
		local function onMob(mob)
			if not alive or settings.tpOthersToMobs ~= true or not inPlace() then
				return
			end
			if mob.Name == 'Reward Chest' or mob.Name == 'DamageText' then
				return
			end
			if os.clock() - lastAt < TP_GAP then
				return -- same batch
			end
			lastAt = os.clock()
			if not othersAllWhitelisted() then
				return
			end
			local p = mobPos(mob)
			local hrp = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild('HumanoidRootPart')
			if not p or not hrp then
				tpLog(('skip %s: position never settled'):format(mob.Name))
				lastAt = -math.huge -- let the next mob of the batch try
				return
			end
			local ground = groundUnder(p)
			if not ground then
				tpLog(('skip %s at %d,%d,%d: no ground below'):format(mob.Name, p.X, p.Y, p.Z))
				lastAt = -math.huge
				return
			end
			-- flying mobs: land on the ground under them, not in the air next to them
			local base = (p.Y - ground.Y > 12) and ground or p
			local dest = base + Vector3.new(0, settings.tpOthersHeight or 3, 0)
			sendTo(dest, mob.Name)
		end

		sendTo = function(dest, label)
			local hrp = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild('HumanoidRootPart')
			if not hrp or tpBusy then
				return false
			end
			tpBusy = true
			-- v35d held a facing and sent a turned offset: the server still read a different facing
			-- and NickB926 fell into the void (3 deaths total). v35f uses no facing at all:
			-- Pyrixl steps onto the spot itself, waits for the server to see it there, then sends
			-- 0;H;0 (straight up from Pyrixl). If the server still has Pyrixl's old position, the
			-- others just land where Pyrixl was standing, which is ground too.
			local STAND = 0.6
			local back = hrp.CFrame
			local standing = true
			local standConn = RunService.Heartbeat:Connect(function()
				if standing and hrp.Parent then
					hrp.CFrame = CFrame.new(dest) * (back - back.Position)
					hrp.AssemblyLinearVelocity = Vector3.zero
				end
			end)
			local function release()
				standing = false
				tpBusy = false
				standConn:Disconnect()
				-- Spooky: stay on the spawn spot with everyone (no bounce back to the lobby)
				if hrp.Parent and tonumber(game.PlaceId) ~= SPOOKY then
					hrp.CFrame = back
					hrp.AssemblyLinearVelocity = Vector3.zero
				end
			end
			task.wait(STAND)
			if (hrp.Position - dest).Magnitude > 4 then
				release()
				tpLog(('skip %s: Pyrixl could not stand on the spot (%.1f studs off)'):format(label, (hrp.Position - dest).Magnitude))
				return false
			end
			local h = 1 -- Pyrixl already stands at the landing height; 1 up so nobody overlaps
			local names = {}
			for _, pl in ipairs(Players:GetPlayers()) do
				if tpTarget(pl) then
					table.insert(names, pl.Name)
				end
			end
			if #names == 0 then
				release()
				return false
			end
			local cmd = ('TeleportPlayer;@others;%s;0;%d;0 (%s)'):format(LocalPlayer.Name, h, table.concat(names, ','))
			tpLog(('%s %s -> %d,%d,%d | %s'):format(G.SB2TpOthersDryRun and 'DRY' or 'send', label, dest.X, dest.Y, dest.Z, cmd))
			if G.SB2TpOthersDryRun == true then
				release()
				return false
			end
			local ok = pcall(function()
				local anyExcluded = false
				for _, pl in ipairs(Players:GetPlayers()) do
					if pl ~= LocalPlayer and abExcluded(pl) then
						anyExcluded = true
					end
				end
				if anyExcluded then
					-- someone excluded is here: name each player instead of @others
					for _, nm in ipairs(names) do
						G.SB2AutoCmdAt = os.clock()
						G.SB2ModTeleportAt = os.clock()
						ReplicatedStorage.Event:FireServer('NewAdministrator', { 'RunCommand', ('TeleportPlayer;%s;%s;0;%d;0'):format(nm, LocalPlayer.Name, h) })
					end
				else
					G.SB2AutoCmdAt = os.clock()
					G.SB2ModTeleportAt = os.clock()
					ReplicatedStorage.Event:FireServer('NewAdministrator', { 'RunCommand', ('TeleportPlayer;@others;%s;0;%d;0'):format(LocalPlayer.Name, h) })
				end
			end)
			task.wait(0.5) -- stay until the server has run it
			release()
			if ok then
				sent += 1
				pcall(tpLabel.SetText, tpLabel, ('Teleports sent: %d (last: %s)'):format(sent, label))
				-- Safety: check where the others landed. Switches off only when EVERYONE missed
				-- (= the teleport itself is broken). One player off the spot (lagging, loading,
				-- walked away) is just logged; 12:57 Paul6791 at 276 studs turned it off for all.
				task.delay(1, function()
					local checked, missed, worst = 0, 0, 0
					for _, pl in ipairs(Players:GetPlayers()) do
						local r = tpTarget(pl) and pl.Character and pl.Character:FindFirstChild('HumanoidRootPart')
						if r then
							local miss = (Vector3.new(r.Position.X, 0, r.Position.Z) - Vector3.new(dest.X, 0, dest.Z)).Magnitude
							tpLog(('  %s landed %.0f studs from the spot'):format(pl.Name, miss))
							checked += 1
							if miss > 40 and miss < 1000 then
								missed += 1
								worst = math.max(worst, miss)
							end
						end
					end
					-- v35p: one all-miss send is usually the game moving players for the next run
					-- (15:30 / 15:33: a send 3s after a good one, 62qx 120-150 studs away). Only switch
					-- off when 3 sends in a row all missed.
					if checked > 0 and missed == checked then
						missStreak += 1
					elseif checked > 0 then
						missStreak = 0
					end
					if checked > 0 and missed == checked and missStreak < 3 then
						tpLog(('  everyone missed (up to %.0f studs), %d in a row - kept on'):format(worst, missStreak))
					elseif checked > 0 and missed == checked then
						missStreak = 0
						settings.tpOthersToMobs = false
						saveSettings()
						tpLog('  EVERYONE missed 3 sends in a row -> teleport-others switched OFF')
						pcall(function()
							Library:Notify('Teleport others: everyone missed (up to ' .. math.floor(worst) .. ' studs), switched off', 6)
						end)
					elseif missed > 0 then
						tpLog(('  %d of %d off the spot (kept on)'):format(missed, checked))
					end
				end)
			end
			return ok
		end

		-- Spooky Dungeon: the first bats always spawn at the same 4 spots the moment the run timer
		-- starts (~6s after Start is pressed). So between runs (timer attribute gone), once the
		-- rewards-screen drop is over (PRE_AFTER), anyone more than PRE_NEAR studs from the first
		-- spawn spot gets teleported there, so they are standing on the bats when the wave starts.
		local SPOOKY_SPOT = Vector3.new(606, 69, 18) -- first Vampiric Bat spawn (ground y 65.8)
		local PRE_AFTER, PRE_NEAR, PRE_GAP = 1.0, 25, 2.5
		task.spawn(function()
			local nilSince, lastPre = nil, -math.huge
			while alive do
				local now = os.clock()
				local between = workspace:GetAttribute('DungeonTimeLimitFormatted') == nil
				if between then
					nilSince = nilSince or now
				else
					nilSince = nil
				end
				if settings.tpOthersToMobs == true and tonumber(game.PlaceId) == SPOOKY and between and nilSince
					and now - nilSince >= PRE_AFTER and now - lastPre >= PRE_GAP and othersAllWhitelisted() then
					local far = false
					for _, pl in ipairs(Players:GetPlayers()) do
						local r = tpTarget(pl) and pl.Character and pl.Character:FindFirstChild('HumanoidRootPart')
						if r and (Vector3.new(r.Position.X, 0, r.Position.Z) - Vector3.new(SPOOKY_SPOT.X, 0, SPOOKY_SPOT.Z)).Magnitude > PRE_NEAR then
							far = true
						end
					end
					if far then
						lastPre = now
						task.spawn(sendTo, SPOOKY_SPOT, 'pre-wave spawn spot')
					end
				end
				task.wait(0.2)
			end
		end)

		local mobConn
		task.spawn(function()
			local watched
			while alive do
				local f = workspace:FindFirstChild('Mobs')
				if f ~= watched then
					if mobConn then
						mobConn:Disconnect()
						mobConn = nil
					end
					watched = f
					if f then
						mobConn = f.ChildAdded:Connect(function(m)
							task.spawn(onMob, m)
						end)
					end
				end
				task.wait(1)
			end
			if mobConn then
				mobConn:Disconnect()
			end
		end)
	end)
	if not okTp then
		warn('[AutoBetween] teleport-others failed to load: ' .. tostring(errTp))
	end
end

---------------------------------------------------------------------------
---------------------------------------------------------------------------
-- Clear-spam lag on this account:
--  * mute the "Reset mobs of group!" / "Successfully ran command!" chat replies (one per
--    reset that lands, ~6-30 a second while clearing). Other chat still shows. Only within 5s of
--    a command this script sent by itself, so replies to your own commands show.
--  * Spooky Dungeon: load SpookyMobHide, which (here) drops new mob models the moment
--    SB2SpookyResetArmed is true, so this client never builds the mobs it is clearing.
---------------------------------------------------------------------------
pcall(function()
	if G.SB2ResetChatMute then
		return -- already running (survives AutoBetween reloads)
	end
	-- v2: after a server change this used to install before the game hooked up its chat
	-- handler and wrapped nothing. Now it re-checks every 2s and wraps any new handler.
	local ev = ReplicatedStorage:WaitForChild('Event', 30)
	if not ev or not getconnections then
		return
	end
	local MUTE = { ['Reset mobs of group!'] = true, ['Successfully ran command!'] = true }
	local ours, wrapped = {}, {}
	local state = { count = 0, alive = true }
	G.SB2ResetChatMute = state
	local function wrapNew()
		for _, c in ipairs(getconnections(ev.OnClientEvent)) do
			local f = c.Function
			if f and not ours[f] and c.Enabled then
				local filter = function(a, b, ...)
					if a == 'UI' and type(b) == 'table' and b[1] == 'Chat' and MUTE[b[3]]
						and os.clock() - (tonumber(G.SB2AutoCmdAt) or -1e9) < 5 then
						return
					end
					return f(a, b, ...)
				end
				ours[filter] = true
				c:Disable()
				table.insert(wrapped, { c, ev.OnClientEvent:Connect(filter) })
				state.count += 1
			end
		end
	end
	state.undo = function()
		state.alive = false
		for _, p in ipairs(wrapped) do
			pcall(function()
				p[2]:Disconnect()
				p[1]:Enable()
			end)
		end
		G.SB2ResetChatMute = nil
	end
	task.spawn(function()
		while state.alive do
			pcall(wrapNew)
			task.wait(2)
		end
	end)
end)
-- hit sparks + damage numbers, mob death fade, map particles (HitFxLite.lua, same as PlayerTools Less lag)
if isfile('PlayerTools/HitFxLite.lua') then
	pcall(function()
		if type(G.SB2SetHitFxLite) ~= 'function' then
			(loadstring or load)(readfile('PlayerTools/HitFxLite.lua'), '=HitFxLite')()
		end
		pcall(G.SB2SetHitFxLite, true)
		pcall(G.SB2SetNoKillFade, true)
		pcall(G.SB2SetMapFxLite, true)
	end)
end
-- fog remover (FogKill.lua: "The Fog moves on..." banner + ash/smoke screens), on this account too
if isfile('PlayerTools/FogKill.lua') then
	pcall(function()
		local f = G.SB2FogKill
		if type(f) ~= 'table' then
			(loadstring or load)(readfile('PlayerTools/FogKill.lua'), '=FogKill')()
			f = G.SB2FogKill
		end
		if type(f) == 'table' and f.set then
			f.set(true)
		end
	end)
end
-- Server-side no-collide: keeps these accounts in the game's "NoCollision" group (set with the
-- SetCollision admin command, so EVERYONE walks through them and nobody gets pushed; map and
-- mobs still collide). Re-sent whenever a respawn / server change puts them back in "Players".
-- v35q: EVERY player in the server (party members, friends, strangers in your run), not just
-- Pyrixl + NickB926. Checked every second; a respawn is re-sent within ~1s.
do
	local myToken = {}
	G.SB2NoCollideToken = myToken
	task.spawn(function()
		local lastSent = {}
		local wasOn = false
		-- v38: PlayerTools loading on this account replaces this window; without it there is no
		-- toggle to turn this off, so stop.
		local function windowGone()
			local gui = Library and Library.ScreenGui
			return typeof(gui) == 'Instance' and gui.Parent == nil
		end
		while G.SB2NoCollideToken == myToken and alive and not windowGone() do
			local on = settings.noCollideSpooky == true and tonumber(game.PlaceId) == 90146846345660
			if wasOn and not on then
				-- just switched off: give everyone their collision back once
				for _, p in ipairs(Players:GetPlayers()) do
					pcall(function()
						G.SB2AutoCmdAt = os.clock()
						ReplicatedStorage.Event:FireServer('NewAdministrator', { 'RunCommand', 'SetCollision;' .. p.Name .. ';true' })
					end)
				end
				lastSent = {}
			end
			wasOn = on
			for _, p in ipairs(on and Players:GetPlayers() or {}) do
				local n = p.Name
				local c = p and p.Character
				local r = c and c:FindFirstChild('HumanoidRootPart')
				-- v38: one send per character. On your own character the group never shows as changed
				-- here, so checking the group alone re-sent it every 3 seconds forever.
				if r and lastSent[n] == c then
					continue
				end
				if abExcluded(p) then
					-- excluded (v35s): never no-collide; put collision back if it was taken off
					if r and r.CollisionGroup == 'NoCollision' then
						lastSent[n] = c
						pcall(function()
							G.SB2AutoCmdAt = os.clock()
							ReplicatedStorage.Event:FireServer('NewAdministrator', { 'RunCommand', 'SetCollision;' .. n .. ';true' })
						end)
					end
				elseif r and r.CollisionGroup ~= 'NoCollision' then
					lastSent[n] = c
					pcall(function()
						G.SB2AutoCmdAt = os.clock()
						ReplicatedStorage.Event:FireServer('NewAdministrator', { 'RunCommand', 'SetCollision;' .. n .. ';false' })
					end)
				end
			end
			task.wait(1)
		end
	end)
end
-- Spooky: auto-hide the "Dungeon Completed" rewards screen on this account (never presses
-- Return). Hidden 0.6s after it appears so the run-end check above still sees it.
if tonumber(game.PlaceId) == 90146846345660 then
	task.spawn(function()
		local ok, rewards = pcall(function()
			return LocalPlayer:WaitForChild('PlayerGui'):WaitForChild('CardinalUI', 30).PlayerUI.Popups:WaitForChild('Dungeon', 30):WaitForChild('Rewards', 30)
		end)
		if not ok or not rewards then
			return
		end
		if G.SB2RewardsAutoHideConn then
			pcall(function()
				G.SB2RewardsAutoHideConn:Disconnect()
			end)
		end
		G.SB2RewardsAutoHideConn = rewards:GetPropertyChangedSignal('Visible'):Connect(function()
			-- Auto start / restart presses Retry on this screen: hiding it broke the chain.
			if rewards.Visible and settings.spookyStart ~= true then
				task.delay(0.6, function()
					if rewards.Visible then
						rewards.Visible = false
					end
				end)
			end
		end)
	end)
end
if tonumber(game.PlaceId) == 90146846345660 and isfile('PlayerTools/SpookyMobHide.lua') then
	pcall(function()
		local m = (loadstring or load)(readfile('PlayerTools/SpookyMobHide.lua'), '=SpookyMobHide')()
		-- v59: clearing by name has to see the mobs to know their names; hiding them left it with
		-- nothing to send. So they are hidden only for the @all clear.
		G.SB2ABApplyMobHide = function()
			local hide = settings.resetUntilTerror == false
			if not hide and type(m.unstall) == 'function' then
				pcall(m.unstall) -- put back anything already hidden
			end
			m.set(hide)
		end
		G.SB2ABApplyMobHide()
	end)
	pcall(function()
		(loadstring or load)(readfile('PlayerTools/TerrorVanishLog.lua'), '=TerrorVanishLog')()
	end)
end

-- Players tab (v36): spectate, inventory, join user, ban
---------------------------------------------------------------------------
do
	local PlayersTab = Window:AddTab('Players', 'users')
	local okMod, errMod = pcall(function()
		-- Damage numbers around whoever you are spectating (follows the camera, idle otherwise).
		local okDmg, errDmg = pcall(function()
			assert(compile(readfile('PlayerTools/SpectateDamage.lua'), '=SpectateDamage'))()
		end)
		if not okDmg then
			warn('[AutoBetween] SpectateDamage failed: ' .. tostring(errDmg))
		end
		local fn = assert(compile(readfile('PlayerTools/BetweenModTools.lua'), '=BetweenModTools'))
		G.SB2BetweenModTools = fn()({
			G = G,
			Library = Library,
			Tab = PlayersTab,
			Players = Players,
			LocalPlayer = LocalPlayer,
			ReplicatedStorage = ReplicatedStorage,
			track = track,
			isWhitelistedId = G.SB2IsOwnAltId,
			-- Same call the game's command bar makes when you press Enter.
			runCommand = function(text)
				return pcall(function()
					ReplicatedStorage.Event:FireServer('NewAdministrator', { 'RunCommand', text })
				end)
			end,
			setRendering = function(viewing)
				RunService:Set3dRenderingEnabled(viewing or settings.fpsBoost ~= true)
			end,
			getInventoryUI = function()
				return require(ReplicatedStorage.CardinalClient.MainModule.Services.UI.Inventory)
			end,
		})
	end)
	if not okMod then
		warn('[AutoBetween] Players tab failed: ' .. tostring(errMod))
	end

	-- Same tracers as PlayerTools (PlayerTools/Tracers.iy): same colors, tags and ALTS list.
	local okTr, errTr = pcall(function()
		if settings.tracers == nil then
			settings.tracers = true
			saveSettings()
		end
		G.SB2TracersNoPill = nil -- TR pill, same as PlayerTools
		assert(compile(readfile('PlayerTools/Tracers.iy'), '=Tracers.iy'))()
		local trPill = G.SB2PillDock and G.SB2PillDock.pills and G.SB2PillDock.pills.TR
		if trPill then
			trPill.Visible = true
		end
		if G.SB2Tracers.enabled ~= settings.tracers then
			G.SB2TracersSetEnabled(settings.tracers)
		end
		-- the TR pill is the only switch; it saves your choice
		G.SB2TracersToggle = function()
			settings.tracers = not settings.tracers
			saveSettings()
			G.SB2TracersSetEnabled(settings.tracers)
		end
	end)
	if not okTr then
		warn('[AutoBetween] tracers failed: ' .. tostring(errTr))
	end

	-- Same cheater detector as PlayerTools (PlayerTools/CheaterWatch.iy): CD pill + list.
	local okCw, errCw = pcall(function()
		assert(loadstring(readfile('PlayerTools/CheaterWatch.iy'), '=CheaterWatch.iy'))()
		local pill = G.SB2PillDock and G.SB2PillDock.pills and G.SB2PillDock.pills.CD
		if pill then
			pill.Visible = true
		end
	end)
	if not okCw then
		warn('[AutoBetween] cheater detector failed: ' .. tostring(errCw))
	end
end

-- Keep across teleports + unload
---------------------------------------------------------------------------
pcall(function()
	local q = queue_on_teleport or (syn and syn.queue_on_teleport)
	if type(q) == 'function' then
		q([[
			if not game:IsLoaded() then game.Loaded:Wait() end
			task.wait(3)
			if getgenv().SB2AutoBetweenLoaded then return end
			if isfile('PlayerTools/AutoBetween.lua') then
				local fn = (loadstring or load)(readfile('PlayerTools/AutoBetween.lua'), 'AutoBetween.lua')
				if fn then task.spawn(fn) end
			end
		]])
	end
end)

G.SB2AutoBetweenUnload = function(fromWindow)
	alive = false
	pcall(function()
		if G.SB2BetweenModTools then
			G.SB2BetweenModTools.stop()
			G.SB2BetweenModTools = nil
		end
	end)
	pcall(function()
		if type(G.SB2TracersStop) == 'function' then
			G.SB2TracersStop()
		end
		if type(G.SB2CheaterWatchStop) == 'function' then
			G.SB2CheaterWatchStop()
		end
		for _, id in ipairs({ 'TR', 'CD' }) do
			local pill = G.SB2PillDock and G.SB2PillDock.pills and G.SB2PillDock.pills[id]
			if pill then
				pill.Visible = false
			end
		end
	end)
	G.SB2AutoBetweenToken = nil
	G.SB2AutoResetToken = nil
	G.SB2AutoBetweenLoaded = nil
	G.SB2AutoBetweenUnload = nil
	pcall(function()
		fakeToggles.BetweenAutoChain.Value = false
	end)
	pcall(function()
		if G.SB2BetweenAutoChainConn then
			G.SB2BetweenAutoChainConn:Disconnect()
			G.SB2BetweenAutoChainConn = nil
		end
	end)
	pcall(function()
		if type(G.SB2StopAutoFloorDodgeLoop) == 'function' then
			G.SB2StopAutoFloorDodgeLoop()
		end
		G.SB2DodgeAutoToken = nil
	end)
	pcall(function()
		if G.SB2DiveLinVel then
			G.SB2DiveLinVel:Destroy()
			G.SB2DiveLinVel = nil
		end
	end)
	for _, c in ipairs(conns) do
		pcall(function()
			c:Disconnect()
		end)
	end
	if not fromWindow then
		pcall(function()
			Library:Unload()
		end)
	end
end

-- Party menu refresh: the game only redraws the party panel when you click its buttons, so
-- after we change Public / difficulty / make the party by remote it kept showing "Private / Normal".
-- Redraw it from the real party every couple of seconds (only while you're in a party).
task.spawn(function()
	local Parties
	pcall(function()
		Parties = require(ReplicatedStorage.CardinalClient.MainModule.Services.UI.Locations.Parties)
	end)
	if type(Parties) ~= 'table' then
		return
	end
	local lastSig
	while alive do
		pcall(function()
			local party = Parties.GetLocalParty and Parties.GetLocalParty()
			if party then
				local sig = tostring(party:GetAttribute('Status')) .. '|' .. tostring(party:GetAttribute('Mode')) .. '|' .. party.Name
				-- redraw when the party changed, or every few seconds anyway (cheap)
				if sig ~= lastSig or math.random() < 0.34 then
					lastSig = sig
					Parties.UpdateLocalParty(party)
				end
			else
				lastSig = nil
			end
		end)
		task.wait(1.5)
	end
end)

-- open on the Players tab, with its boxes unfolded
pcall(function()
	Library.Tabs.Players:Show()
	for _, box in ipairs(Library.Tabs.Players.Boxes) do
		box:SetCollapsed(false)
	end
end)
Library:Notify('Auto Between loaded (' .. LocalPlayer.Name .. ')', 4)
warn('[AutoBetween] loaded ' .. BUILD)
