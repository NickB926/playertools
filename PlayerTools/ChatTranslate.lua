--[[
	PlayerTools/ChatTranslate.lua
	Other players' chat lines that are not English get an English line under them in the game's
	chat box. Only you see it. The message text (never the player's name) is sent to Google
	Translate; lines that already look English, and gamer slang, are not sent.
	  getgenv().SB2ChatTranslate.set(true/false)
]]
local VERSION = 'chat-translate-v4-mixed'
local G = getgenv()
if type(G.SB2ChatTranslate) == 'table' and type(G.SB2ChatTranslate.set) == 'function' then
	pcall(G.SB2ChatTranslate.set, false)
end
local HttpService = game:GetService('HttpService')
local TextService = game:GetService('TextService')
local RS = game:GetService('ReplicatedStorage')
local LP = game:GetService('Players').LocalPlayer
local PG = LP:WaitForChild('PlayerGui')
local URL = 'https://translate.googleapis.com/translate_a/single?client=gtx&tl=en&dt=t&sl='
local FONT, SIZE, LINE = Enum.Font.SciFi, 16, 20
local GAP = 0.35 -- seconds between requests

local S = { version = VERSION, on = false, shown = 0, sent = 0, failed = 0 }
G.SB2ChatTranslate = S

local WORDS = {}
for w in ([[a about after again ago all almost already also always am an and any anyone anything are around as ask at
away back bad be because been before being best better big both bring but buy by call came can cant cause come coming
could couldnt day days dead did didnt die died do does doesnt doing done dont down drop drops each easy else end enough
even ever every everyone everything fast few find fine first for free friend from full fun gave get gets getting give
go god goes going gone gonna good got gotta great guess guy guys had happened hard has have havent he hell hello help
her here hey hi him his hit hold home hope how i id if ill im in into is isnt it its ive join joined just keep kill
killed know last later leave left let lets level like little live lol long look looking lot love low made make man many
maybe me mean men mine money more most much must my name need never new next nice no nobody not nothing now of off oh ok
okay old on once one only open or other our out over party people place play player playing please point pretty put
ready real really red right run said same save say see sell send server she should show some someone something soon
sorry spawn start stay still stop stuff such sure take tell than thank thanks that thats the their them then there
these they theyre thing things think this those though time to today together told too took top trade trading tried try
trying two up us use used using very wait want wanted was wasnt watch way we well went were what whats when where which
while who whos why will wish with without wont work working world worth would wow wrong yeah year yes yet you your
youre yours ur u r ya yo yea yep yup nah nope na bro bruh dude mate pal sis fr frfr ngl tbh imo idk idc ik ikr rn atm
btw omg omfg wtf wth wsg wsp sup lmao lmfao lmaoo lool xd xdd gg ggs ggwp ez wp gl glhf hf gn gm afk brb gtg tp tpd pls
plz plss ty tysm thx tyy np nvm nty wdym wyd hbu hmu lf lfg lft wts wtb wtt wb ew af asf tf stfu smh ong bet cap nocap
sus op pog poggers noob nub pro rip ded skull aura auras vel oml omls crit dmg dps hp xp exp lvl lv mob mobs boss
bosses floor wave waves dungeon raid sword swords armor shield skill skills crystal crystals legendary tribute rare
common uncommon burst arcadia between spooky terror kraken atheon rubricatus fuck fucking fuckin fucked shit shitty
damn ass bitch crazy insane broken lag laggy lagging hacker hacker hacking cheater cheating exploit exploiter ban
banned goat goated legit cool wanna gimme cuz cus coz bc w l k kk e f mb my yall aint oop oops ah ahh aw eh er hm hmm
hmmm huh uh uhh um umm ooh ohh haha hahaha hehe hah ha heh wee]]):gmatch('%S+') do
	WORDS[w] = true
end
-- short words that are just as common in Spanish / Portuguese do not prove a line is English
local BOTH = { a = true, no = true, me = true, he = true, us = true, son = true, e = true, as = true, so = true, mano = true, pro = true, ha = true, k = true, si = true }

local function plain(s)
	s = s:gsub('<[^<>]->', '')
	return (s:gsub('&lt;', '<'):gsub('&gt;', '>'):gsub('&quot;', '"'):gsub('&apos;', "'"):gsub('&amp;', '&'))
end

-- worth sending? (not English, not slang, not only emoji / numbers)
local function foreign(text)
	local low = text:lower():gsub("['’]", '')
	local total, known, both = 0, 0, 0
	for w in low:gmatch('[%a\128-\255]+') do
		local ascii = w:match('^%a+$')
		if ascii then
			-- "loool", "broooo", "yesss"
			local squeezed, n = w, 1
			while n > 0 do
				squeezed, n = squeezed:gsub('(%a)%1%1', '%1%1')
			end
			local single = squeezed:gsub('(%a)%1', '%1')
			total += 1
			if WORDS[w] or WORDS[squeezed] or (squeezed ~= w and WORDS[single]) or w:match('^[ha]+$') or w:match('^[xd]+$') then
				if BOTH[w] then
					both += 1
				else
					known += 1
				end
			end
		else
			-- letters outside English; emoji are 4 bytes starting at 240 (or symbols, 226)
			local letters = w:gsub('[\240-\247][\128-\191]*', ''):gsub('[\226\239][\128-\191][\128-\191]', '')
			if letters:find('[\194-\237]') then
				return true
			end
			if letters:find('%a') then
				total += 1
				known += WORDS[letters] and 1 or 0
			end
		end
	end
	if total == 0 or total == both then
		return false
	end
	return known / total < 0.5
end
S.foreign = foreign

local cache, order = {}, {}
local lastAt = 0
local langOf, lastLang = {}, 'es' -- speaker -> the language they last wrote in
local fetch
function fetch(text, speaker, from)
	local http = request or http_request or (syn and syn.request)
	if type(http) ~= 'function' then
		return nil
	end
	local now = os.clock()
	local at = math.max(now, lastAt + GAP)
	lastAt = at
	if at > now then
		task.wait(at - now)
	end
	S.sent += 1
	local ok, out, lang, conf = pcall(function()
		local r = http({
			Url = URL .. (from or 'auto'),
			Method = 'POST',
			Headers = { ['Content-Type'] = 'application/x-www-form-urlencoded' },
			Body = 'q=' .. HttpService:UrlEncode(text),
		})
		if r.StatusCode ~= 200 then
			error('status ' .. tostring(r.StatusCode), 0)
		end
		local d = HttpService:JSONDecode(r.Body)
		local s = ''
		for _, part in ipairs(d[1] or {}) do
			if type(part) == 'table' and type(part[1]) == 'string' then
				s ..= part[1]
			end
		end
		return s, d[3], tonumber(d[7]) or 0
	end)
	if not ok then
		S.failed += 1
		S.lastError = out
		lastAt = os.clock() + 5 -- told to slow down, or offline
		return nil
	end
	local function norm(s)
		return (s:lower():gsub('[%s%p]', ''))
	end
	-- mixed lines ("Ya parece face marketplace") get called English, with low confidence: ask again as
	-- the language this player was using. Real English comes back unchanged, so nothing is shown.
	if not from and lang == 'en' and conf < 0.6 then
		return fetch(text, speaker, langOf[speaker or ''] or lastLang)
	end
	local words = select(2, text:gsub('%S+', ''))
	local result = out
	if out == '' or lang == 'en' or norm(out) == norm(text) or (not from and conf < 0.3 and words < 3 and not text:find('[\194-\237]')) then
		result = false
	end
	if result and not from and conf >= 0.6 and type(lang) == 'string' then
		lastLang = lang
		if speaker then
			langOf[speaker] = lang
		end
	end
	cache[text] = result
	order[#order + 1] = text
	if #order > 300 then
		cache[table.remove(order, 1)] = nil
	end
	return result or nil
end
-- the same line said twice at once: send it once
local pending = {}
local function translate(text, speaker)
	local w0 = os.clock()
	while pending[text] and os.clock() - w0 < 10 do
		task.wait(0.05)
	end
	if cache[text] ~= nil then
		return cache[text] or nil
	end
	pending[text] = true
	local ok, out = pcall(fetch, text, speaker)
	pending[text] = nil
	return ok and out or nil
end
S.translate = translate

local function findChat()
	local ui = PG:FindFirstChild('CardinalUI')
	local pui = ui and ui:FindFirstChild('PlayerUI')
	local chat = pui and pui:FindFirstChild('Chat')
	local sc = chat and chat:FindFirstChild('ScrollContent')
	return sc and sc:IsA('ScrollingFrame') and sc or nil
end

-- the game's row: [tag] label, "name: " label, then 1-3 rich text labels with the message
local function readRow(row)
	local parts, speaker = {}, nil
	for _, l in ipairs(row:GetChildren()) do
		if l:IsA('TextLabel') and l.Name ~= 'SB2Translation' then
			if l.RichText then
				parts[#parts + 1] = l
			else
				speaker = l.Text -- the name comes after the tag
			end
		end
	end
	table.sort(parts, function(a, b)
		return a.Position.Y.Offset < b.Position.Y.Offset
	end)
	local text = ''
	for _, l in ipairs(parts) do
		text ..= l.Text
	end
	return plain(text):match('^%s*(.-)%s*$'), (speaker or ''):gsub(':%s*$', '')
end

local function isMe(speaker)
	if speaker == LP.Name then
		return true
	end
	local prof = RS:FindFirstChild('Profiles') and RS.Profiles:FindFirstChild(LP.Name)
	local alias = prof and prof:FindFirstChild('Alias')
	return alias ~= nil and alias.Value ~= '' and alias.Value == speaker
end

local function addLine(sc, row, text)
	if not row.Parent or row:FindFirstChild('SB2Translation') then
		return
	end
	local width = math.max(100, sc.AbsoluteSize.X - 45)
	local shown = '> ' .. text
	local need = TextService:GetTextSize(shown, SIZE, FONT, Vector2.new(width, 1000)).Y
	local h = math.clamp(math.ceil(need / SIZE), 1, 4) * LINE
	local l = Instance.new('TextLabel')
	l.Name = 'SB2Translation'
	l.BackgroundTransparency = 1
	l.Font = FONT
	l.TextSize = SIZE
	l.TextColor3 = Color3.fromRGB(130, 215, 255)
	l.TextStrokeTransparency = 0.8
	l.TextXAlignment = Enum.TextXAlignment.Left
	l.TextYAlignment = Enum.TextYAlignment.Top
	l.TextWrapped = true
	l.RichText = false
	l.AutoLocalize = false
	l.Text = shown
	l.Position = UDim2.fromOffset(16, row.Size.Y.Offset - 2)
	l.Size = UDim2.fromOffset(width, h)
	-- rows hang from the bottom of the chat: this one and everything above it move up to make room
	local top = row.Position.Y.Offset
	for _, r in ipairs(sc:GetChildren()) do
		if r:IsA('GuiObject') and r.Visible and r.Position.Y.Offset <= top then
			r.Position -= UDim2.fromOffset(0, h)
		end
	end
	row.Size += UDim2.fromOffset(0, h)
	l.Parent = row
	sc.CanvasSize += UDim2.fromOffset(0, h)
	S.shown += 1
end

local done = setmetatable({}, { __mode = 'k' })
local function handle(sc, row, token)
	if done[row] or not row:IsA('GuiObject') or row:FindFirstChild('SB2Translation') then
		return
	end
	done[row] = true
	local text, speaker = readRow(row)
	if #text < 2 or isMe(speaker) or not foreign(text) then
		return
	end
	local out = translate(text, speaker)
	if out and S.on and S.token == token then
		addLine(sc, row, out)
	end
end

local conns = {}
function S.set(on)
	on = on == true
	if on == S.on then
		return
	end
	S.on = on
	S.token = (S.token or 0) + 1
	local my = S.token
	for _, c in ipairs(conns) do
		c:Disconnect()
	end
	table.clear(conns)
	if not on then
		return
	end
	task.spawn(function()
		local hooked
		while S.on and S.token == my do
			local sc = findChat()
			if sc and sc ~= hooked then
				hooked = sc
				conns[#conns + 1] = sc.ChildAdded:Connect(function(row)
					task.defer(handle, sc, row, my) -- after the game has filled and placed the row
				end)
				-- the last few lines already on screen
				local rows = {}
				for _, r in ipairs(sc:GetChildren()) do
					if r:IsA('GuiObject') and r.Visible then
						rows[#rows + 1] = r
					end
				end
				table.sort(rows, function(a, b)
					return a.Position.Y.Offset > b.Position.Y.Offset
				end)
				for i = 1, math.min(12, #rows) do
					handle(sc, rows[i], my)
				end
			end
			task.wait(2)
		end
	end)
end

print('[ChatTranslate] loaded ' .. VERSION)
