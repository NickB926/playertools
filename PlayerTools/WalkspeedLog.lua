--[[
	PlayerTools/WalkspeedLog.lua  (walkspeed-log-v1)

	Tracks the "Walkspeed:" number on the game's Stats tab and remembers the highest value seen.
	Every new high is appended to PlayerTools/walkspeed_log.txt with the time, place and your
	character's actual Humanoid.WalkSpeed. The best value persists across sessions in
	PlayerTools/walkspeed_max.txt. Read-only: it only reads the label, never changes speed.

	  getgenv().SB2WalkspeedLog.max / .current / .unload()
]]
if game:GetService('Players').LocalPlayer.Name ~= 'NickB926' then
	return
end

local VERSION = 'walkspeed-log-v1'
local LOG = 'PlayerTools/walkspeed_log.txt'
local MAXF = 'PlayerTools/walkspeed_max.txt'

local G = getgenv()
if type(G.SB2WalkspeedLog) == 'table' and type(G.SB2WalkspeedLog.unload) == 'function' then
	pcall(G.SB2WalkspeedLog.unload)
end

local LP = game:GetService('Players').LocalPlayer
local S = { version = VERSION, max = 0, current = nil, alive = true }
G.SB2WalkspeedLog = S

-- Load saved best (seeded with 384, the highest the user had seen before logging started).
local saved = 384
pcall(function()
	if isfile(MAXF) then
		saved = tonumber(readfile(MAXF)) or saved
	end
end)
S.max = saved

local function label()
	local gui = LP:FindFirstChild('PlayerGui')
	local ok, l = pcall(function()
		return gui.CardinalUI.PlayerUI.MainFrame.TabFrames.Stats.List.PlayerStatsContent.Walkspeed.Holder.HeaderLabel
	end)
	return ok and l or nil
end

local function readStat()
	local l = label()
	if not l then
		return nil
	end
	local txt = l.Text:gsub('<[^>]->', '')
	return tonumber(txt:match('Walkspeed:%s*([%d%.]+)'))
end

local function check()
	local v = readStat()
	if not v then
		return
	end
	S.current = v
	if v > S.max then
		S.max = v
		S.maxAt = os.date('%Y-%m-%d %H:%M:%S')
		local hum = LP.Character and LP.Character:FindFirstChildOfClass('Humanoid')
		local line = string.format('%s  NEW HIGH walkspeed=%s  humanoid=%s  place=%d\n',
			S.maxAt, tostring(v), hum and tostring(hum.WalkSpeed) or '?', game.PlaceId)
		pcall(function()
			if isfile(LOG) and appendfile then
				appendfile(LOG, line)
			else
				writefile(LOG, line)
			end
			writefile(MAXF, tostring(v))
		end)
		print('[WalkspeedLog] new high: ' .. tostring(v))
	end
end

local conn
local function hook()
	if conn then
		conn:Disconnect()
		conn = nil
	end
	local l = label()
	if l then
		conn = l:GetPropertyChangedSignal('Text'):Connect(check)
	end
end

task.spawn(function()
	while S.alive do
		if not (conn and conn.Connected) then
			hook()
		end
		pcall(check)
		task.wait(1)
	end
end)

function S.unload()
	S.alive = false
	if conn then
		conn:Disconnect()
	end
end

print('[WalkspeedLog] loaded ' .. VERSION .. ' (best so far ' .. tostring(S.max) .. ')')
return S
