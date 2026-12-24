-- PartyAutoKick: when you host a party (any party: Spooky Dungeon, Between, ...), kick every
-- member who is not on your whitelist (your alts + PlayerTools/whitelist.txt, the same
-- SB2IsOwnAlt check AutoBetween / BetweenParty use). Uses the game's own Parties KickMember.
-- Saved on/off in PlayerTools/partyautokick.txt (shared by every account on this PC).
-- Lite build (PlayerTools/_no_whitelist) never kicks.
-- v2 (faster): kicks in the same frame a member is added to your party (no defer, no wait
-- for the next check), hooks your party the instant you create/join it, re-sends the kick
-- every 0.3s while they are still in, and a 0.2s safety sweep.
local G = getgenv()
local BUILD = 'party-auto-kick-v2-fast'
local SETTING = 'PlayerTools/partyautokick.txt'
local RESEND = 0.3

if G.SB2PartyAutoKick and G.SB2PartyAutoKick.stop then
	pcall(G.SB2PartyAutoKick.stop)
end

local Players = game:GetService('Players')
local ReplicatedStorage = game:GetService('ReplicatedStorage')
local LP = Players.LocalPlayer

local S = { build = BUILD, on = false, kicks = 0, log = {} }
G.SB2PartyAutoKick = S

local function savedOn()
	-- default ON until it has been switched off once
	local ok, body = pcall(function()
		if not isfile(SETTING) then
			return nil
		end
		return (tostring(readfile(SETTING)):gsub('%s+', ''))
	end)
	return not (ok and body == 'false')
end

local function notify(msg)
	local lib = G.SB2PlayerToolsLibrary or G.Library
	if type(lib) == 'table' and type(lib.Notify) == 'function' then
		task.spawn(pcall, lib.Notify, lib, msg, 3)
	end
	print('[PartyAutoKick] ' .. msg)
end

local function myParty()
	local pid = LP:GetAttribute('PartyID')
	local root = ReplicatedStorage:FindFirstChild('LobbyParties')
	if pid == nil or not root then
		return nil
	end
	return root:FindFirstChild(tostring(pid))
end

local kickedAt, announced = {}, {}
local function canKick(party)
	return S.on
		and G.SB2NoWhitelist ~= true
		and type(G.SB2IsOwnAlt) == 'function' -- whitelist not loaded yet: never kick blind
		and party ~= nil
		and party:GetAttribute('Host') == LP.UserId -- only the host can kick
end

-- One member: kick now if they are not whitelisted (re-sent at most every RESEND seconds).
local function tryKick(party, uid)
	uid = tonumber(uid)
	if not uid or uid == LP.UserId or not canKick(party) then
		return
	end
	local now = os.clock()
	if now - (kickedAt[uid] or -1) < RESEND then
		return
	end
	local plr = Players:GetPlayerByUserId(uid)
	if not plr or G.SB2IsOwnAlt(plr) then
		return
	end
	local ev = ReplicatedStorage:FindFirstChild('Event')
	if not ev then
		return
	end
	kickedAt[uid] = now
	pcall(function()
		ev:FireServer('UniqueFloorTypes', { 'Parties', 'KickMember', plr })
	end)
	if now - (announced[uid] or -100) > 10 then -- one popup per person, not one per re-send
		announced[uid] = now
		S.kicks += 1
		S.log[#S.log + 1] = os.date('%H:%M:%S') .. ' ' .. plr.Name
		if #S.log > 20 then
			table.remove(S.log, 1)
		end
		notify('Kicked ' .. plr.Name .. ' from your party (not on whitelist)')
	end
end

local function sweep()
	local party = myParty()
	if not canKick(party) then
		return
	end
	for key in pairs(party:GetAttributes()) do
		tryKick(party, key)
	end
end
S.sweep = sweep

local running = true
local conns = {}
local partyConn, watched
local function watchParty()
	local party = myParty()
	if party == watched then
		return
	end
	if partyConn then
		partyConn:Disconnect()
		partyConn = nil
	end
	watched = party
	if party then
		-- members are attributes named by UserId: kick in the same frame one is added
		partyConn = party.AttributeChanged:Connect(function(key)
			if party:GetAttribute(key) ~= nil then
				tryKick(party, key)
			end
		end)
		sweep()
	end
end

function S.stop()
	running = false
	for _, c in ipairs(conns) do
		pcall(c.Disconnect, c)
	end
	if partyConn then
		pcall(partyConn.Disconnect, partyConn)
	end
end

function S.set(on, quiet)
	S.on = on == true
	pcall(writefile, SETTING, S.on and 'true' or 'false')
	if S.on then
		pcall(watchParty)
		pcall(sweep)
	end
	if not quiet then
		notify(S.on and 'Auto-kick non-whitelisted: ON (only when you host)' or 'Auto-kick non-whitelisted: OFF')
	end
end

S.on = savedOn()

-- hook your party the moment you create or join it
conns[#conns + 1] = LP:GetAttributeChangedSignal('PartyID'):Connect(function()
	pcall(watchParty)
end)
task.spawn(function()
	local root = ReplicatedStorage:WaitForChild('LobbyParties', 30)
	if root and running then
		conns[#conns + 1] = root.ChildAdded:Connect(function()
			pcall(watchParty)
		end)
	end
end)

-- safety net: also catches a host change (you becoming host of a party you were in)
task.spawn(function()
	while running and G.SB2PartyAutoKick == S do
		pcall(watchParty)
		pcall(sweep)
		task.wait(0.2)
	end
end)

pcall(watchParty)
return S
