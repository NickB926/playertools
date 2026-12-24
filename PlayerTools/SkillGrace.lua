--[[
	PlayerTools/SkillGrace.lua  (skill-grace-v3)

	Fixes "skill went on cooldown but nothing happened" when you press a skill the
	moment it comes off cooldown.

	Why it happens: your hotbar starts the cooldown the moment you press, but the
	server's cooldown for the same skill runs about 1-1.5s longer (it seems to start
	when the skill finishes). Press right as the hotbar says ready and the server
	drops the cast, while your client has already restarted the cooldown.

	What this does (only for skills you press yourself; PlayerTools' own auto casts
	are left alone):
	  1. Pressed up to 0.25s too early -> the press is queued and fires the moment the
	     hotbar cooldown ends, instead of being ignored.
	  2. Every accepted cast comes back from the server as ("Skills", SetCooldown, name).
	     If that reply doesn't arrive for the skill you cast, the server dropped it:
	     the key is reset and the skill is recast every 0.35s until the server takes
	     it, for up to 3s after your press.
	     (Skills that never get that reply fall back to "did stamina drop, with no
	     other skill cast meanwhile".)

	Off switch: getgenv().SB2SkillGraceOn = false   (back on: = true / nil)
	Unhook:     getgenv().SB2SkillGraceUnhook()
	Stats:      getgenv().SB2SkillGraceStats -> { queued, dropped, recast, gaveUp }
]]

local G = getgenv()
local VERSION = 'skill-grace-v3'
local EARLY = 0.25 -- queue presses this many seconds before ready
local CONFIRM_WAIT = 0.7 -- after the cast is sent, wait this long for the server reply
local RETRY_GAP = 0.35
local RETRY_WINDOW = 3.0 -- keep recasting for this long after the press
-- Dashes / movement are never queued or recast (a recast = a second teleport),
-- and neither is any skill with a cooldown under MIN_CD (nothing to fix there).
local SKIP = {
	Roll = true,
	Block = true,
	Sprint = true,
	['Shadow Step'] = true,
	['Spirit Dash'] = true,
}
local MIN_CD = 2

if type(G.SB2SkillGraceUnhook) == 'function' then
	pcall(G.SB2SkillGraceUnhook)
end

local LP = game:GetService('Players').LocalPlayer
local RS = game:GetService('ReplicatedStorage')
local SkillDB = RS:WaitForChild('Database'):WaitForChild('Skills')
local Event = RS:WaitForChild('Event')

local svc
for _ = 1, 120 do
	svc = G.SB2RequiredServices
	if type(svc) == 'table' and type(svc.Skills) == 'table' and type(svc.Skills.UseSkill) == 'function' then
		break
	end
	svc = nil
	task.wait(0.5)
end
if not svc then
	warn('[SkillGrace] game Skills service not found, not hooked')
	return
end
local Skills = svc.Skills

-- Never wrap our own wrapper (reloads): keep the game's original.
local orig = rawget(Skills, 'UseSkill')
if G.SB2SkillGraceWrapper and orig == G.SB2SkillGraceWrapper and type(G.SB2SkillGraceOrig) == 'function' then
	orig = G.SB2SkillGraceOrig
end
G.SB2SkillGraceOrig = orig

local stats = { queued = 0, dropped = 0, recast = 0, gaveUp = 0 }
G.SB2SkillGraceStats = stats
local queued = {}
local busy = {} -- name -> true while a press is being handled (incl. retries)
local lastConfirm = {} -- name -> os.clock() of the server's SetCooldown reply
local everConfirmed = {} -- skills the server has confirmed at least once
local lastCastStart = 0 -- any skill, for the stamina fallback

local function enabled()
	return G.SB2SkillGraceOn ~= false
end

local confirmConn = Event.OnClientEvent:Connect(function(svcName, args)
	if svcName == 'Skills' and type(args) == 'table' and args[1] == 'SetCooldown' and type(args[2]) == 'string' then
		lastConfirm[args[2]] = os.clock()
		everConfirmed[args[2]] = true
	end
end)

local function cdOf(name)
	local ok, v = pcall(Skills.GetCooldown, name)
	if ok and type(v) == 'number' then
		return v
	end
	return nil
end

local function shortCooldown(name)
	local d = SkillDB:FindFirstChild(name)
	local c = d and d:FindFirstChild('Cooldown')
	local v = c and tonumber(c.Value)
	return v ~= nil and v < MIN_CD
end

local function costOf(name)
	local d = SkillDB:FindFirstChild(name)
	local c = d and d:FindFirstChild('Cost')
	return (c and tonumber(c.Value)) or 0
end

local function staminaValue()
	local ch = LP.Character
	local e = ch and ch:FindFirstChild('Entity')
	return e and e:FindFirstChild('Stamina')
end

local function resetKey(name)
	pcall(Skills.SetCooldown, name, 0)
	pcall(function()
		svc.UI.SkillUsed(name, 0.2)
	end)
end

-- Start one cast (runs the game's own UseSkill in the calling thread).
-- Returns a context table if the client started a cast, else nil.
local function startCast(name, ...)
	local t = os.clock()
	local before = cdOf(name)
	local st = staminaValue()
	local need = costOf(name)
	local ctx = { name = name, t = t, need = need, stDrop = false }
	if st and need > 0 then
		local last = st.Value
		local drop = math.max(1, need * 0.5)
		ctx.conn = st.Changed:Connect(function(v)
			if type(v) == 'number' then
				if v <= last - drop then
					ctx.stDrop = true
				end
				last = v
			end
		end)
	end
	local ok, err = pcall(orig, name, ...)
	if not ok then
		warn('[SkillGrace] ' .. tostring(err))
	end
	local after = cdOf(name)
	if not (before ~= nil and before >= 0 and after ~= nil and after < 0) then
		if ctx.conn then
			ctx.conn:Disconnect()
		end
		return nil
	end
	lastCastStart = math.max(lastCastStart, t)
	return ctx
end

-- Wait for the server to take the cast. Returns 'ok', 'unverifiable' or 'dropped'.
local function awaitConfirm(ctx)
	local name, t = ctx.name, ctx.t
	local function replied()
		return (lastConfirm[name] or 0) >= t
	end
	local r0 = os.clock()
	while not replied() and os.clock() - r0 < CONFIRM_WAIT do
		task.wait()
	end
	if ctx.conn then
		ctx.conn:Disconnect()
	end
	if replied() then
		return 'ok'
	end
	if ctx.stDrop then
		-- Stamina went down. If no other skill was cast since, that was this one.
		-- If another was, only call it dropped when this skill normally gets a reply.
		if lastCastStart == t or not everConfirmed[name] then
			return 'ok'
		end
		return 'dropped'
	end
	if ctx.need <= 0 and not everConfirmed[name] then
		return 'unverifiable'
	end
	return 'dropped'
end

-- Recast loop after a drop: reset the key and try again until the server takes it.
local function recastLoop(name, deadline, tries)
	while true do
		tries += 1
		stats.dropped += 1
		resetKey(name)
		if not enabled() or os.clock() + RETRY_GAP > deadline then
			stats.gaveUp += 1
			print(('[SkillGrace] server kept dropping %s, key reset (press it again)'):format(name))
			return
		end
		print(('[SkillGrace] server dropped %s, recasting (try %d)'):format(name, tries + 1))
		task.wait(RETRY_GAP)
		-- Another skill still playing blocks the game's UseSkill; wait it out briefly.
		local w0 = os.clock()
		while Skills.usingSkill ~= 'none' and os.clock() - w0 < 1.5 do
			task.wait()
		end
		stats.recast += 1
		local ctx = startCast(name)
		if not ctx then
			return -- client wouldn't start it (stunned, no stamina...): leave the key ready
		end
		if awaitConfirm(ctx) ~= 'dropped' then
			return
		end
	end
end

-- A press: cast now in the caller's thread, confirm + recast in a separate thread.
local function handlePress(name, ...)
	if busy[name] then
		return
	end
	local deadline = os.clock() + RETRY_WINDOW
	local ctx = startCast(name, ...)
	if not ctx then
		return
	end
	busy[name] = true
	task.spawn(function()
		local ok, err = pcall(function()
			if awaitConfirm(ctx) == 'dropped' then
				recastLoop(name, deadline, 0)
			end
		end)
		if not ok then
			warn('[SkillGrace] ' .. tostring(err))
		end
		busy[name] = nil
	end)
end

local function fromGameInput()
	local src = debug.info(3, 's')
	return type(src) == 'string' and src:find('CardinalClient', 1, true) ~= nil
end

local function wrapper(name, ...)
	if not enabled() or type(name) ~= 'string' or SKIP[name] or shortCooldown(name) or not fromGameInput() then
		return orig(name, ...)
	end
	if busy[name] then
		return -- already being cast / recast for you
	end
	local cd = cdOf(name)
	if cd and cd < 0 and cd > -EARLY then
		if not queued[name] then
			queued[name] = true
			stats.queued += 1
			task.delay(-cd + 0.03, function()
				queued[name] = nil
				handlePress(name)
			end)
		end
		return
	end
	if cd and cd >= 0 then
		return handlePress(name, ...)
	end
	return orig(name, ...)
end

G.SB2SkillGraceWrapper = wrapper
Skills.UseSkill = wrapper
G.SB2SkillGraceUnhook = function()
	if Skills.UseSkill == wrapper then
		Skills.UseSkill = orig
	end
	pcall(function()
		confirmConn:Disconnect()
	end)
end
G.SB2SkillGraceVersion = VERSION
print('[SkillGrace] loaded ' .. VERSION)
