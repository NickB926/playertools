-- ChatAlert.lua: a notification with a sound when someone says your name or a word from your list in the chat.
-- Works on the English translation too (ChatTranslate.lua passes it on). Nothing is saved.
local VERSION = 'chat-alert-v2'
local G = getgenv()
if type(G.SB2ChatAlert) == 'table' and type(G.SB2ChatAlert.set) == 'function' then
	pcall(G.SB2ChatAlert.set, false)
end
local Players = game:GetService('Players')
local TextChat = game:GetService('TextChatService')
local LP = Players.LocalPlayer
local S = { version = VERSION, on = false, words = {}, myName = G.SB2ChatAlertMyName ~= false, count = 0 }
G.SB2ChatAlert = S

-- Roblox sends messages with < > & written out
local function plain(t)
	return (t:gsub('<[^>]->', ''):gsub('&lt;', '<'):gsub('&gt;', '>'):gsub('&quot;', '"'):gsub('&apos;', "'"):gsub('&amp;', '&'))
end
local function spaced(text) -- whole words only: "trade" is not in "traded"
	return ' ' .. text:lower():gsub('[%p%s]+', ' ') .. ' '
end
local function hit(text)
	local hay, names = spaced(text), {}
	if S.myName then
		names = { LP.Name, LP.DisplayName }
		local base = LP.Name:gsub('[%d_]+$', '') -- NickB926 is also "nickb"
		if #base >= 4 then
			names[3] = base
		end
	end
	for _, set in ipairs({ names, S.words }) do
		for _, w in ipairs(set) do
			local key = spaced(w)
			if #key > 3 and hay:find(key, 1, true) then
				return w
			end
		end
	end
end
S.hit = hit

local lastAt = {}
local function check(name, text, english)
	if not S.on or name == LP.Name or not hit(english or text) or english and hit(text) then
		return
	end
	if os.clock() - (lastAt[name] or -99) < 5 then -- one person cannot flood you
		return
	end
	lastAt[name] = os.clock()
	S.count += 1
	local lib = G.SB2PlayerToolsLibrary
	if lib and type(lib.Notify) == 'function' then
		pcall(lib.Notify, lib, name .. ': ' .. (english and english .. '  (' .. text .. ')' or text), 8, true)
	end
	pcall(function()
		local s = Instance.new('Sound')
		s.SoundId, s.Volume = 'rbxasset://sounds/electronicpingshort.wav', 0.6
		s.Parent = game:GetService('SoundService')
		s:Play()
		game:GetService('Debris'):AddItem(s, 3)
	end)
end
S.check = check -- ChatTranslate.lua calls it with the English

function S.setWords(text)
	table.clear(S.words)
	for w in tostring(text or ''):gmatch('[^,\n]+') do
		w = w:match('^%s*(.-)%s*$')
		if #w >= 2 then
			S.words[#S.words + 1] = w
		end
	end
end
S.setWords(G.SB2ChatAlertWords)

local conn
function S.set(on)
	S.on = on == true
	if S.on and not conn then
		conn = TextChat.MessageReceived:Connect(function(msg)
			local src = msg.TextSource
			local p = src and Players:GetPlayerByUserId(src.UserId)
			if p and msg.Text ~= '' then
				pcall(check, p.Name, plain(msg.Text))
			end
		end)
	elseif conn and not S.on then
		conn:Disconnect()
		conn = nil
	end
end

print('[ChatAlert] loaded ' .. VERSION)
