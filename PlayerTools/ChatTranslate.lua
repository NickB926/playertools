--[[
	PlayerTools/ChatTranslate.lua
	Other players' chat lines that are not English get an English line under them in the game's
	chat box. Only you see it. The message text (never the player's name) is sent to Google
	Translate, or to MyMemory (free, no key) while Google refuses; lines that already look English, and gamer slang, are not sent.
	  getgenv().SB2ChatTranslate.set(true/false)
]]
local VERSION = 'chat-translate-v36-alert'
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

local before = type(G.SB2ChatTranslate) == 'table' and G.SB2ChatTranslate.langOf
local S = { version = VERSION, on = false, shown = 0, sent = 0, failed = 0 }
S.langOf = type(before) == 'table' and before or {} -- speaker -> language, kept over reloads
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
hmmm aww oww awww likely busy responding folks base based damage oracle primordial title merchant value edition scythe duality selling buying item items inventory weapon weapons craft crafting reaper rob ms mr pump pumps yato agp something again remind huh uh uhh um umm ooh ohh haha hahaha hehe hah ha heh wee
merry christmas xmas happy holiday holidays eve santa gift gifts spare dang icic welp already here]]):gmatch('%S+') do
	WORDS[w] = true
end
-- words Spanish / Portuguese players use just as much say nothing about the language
local BOTH = {}
for w in ([[a no me he us son e as so mano pro ha k si yo ya bro bruh gg ggs ez lol lmao xd xdd ok okay wtf op noob
lag vel boss drop drops dungeon skill aura auras trade raid farm party dps lvl ping server]]):gmatch('%S+') do
	BOTH[w] = true
end

-- laughter in other languages: jaja, jejeje, jsjs, kkkk, rsrs
local function laugh(w)
	return #w >= 3 and (w:match('^[ja]+$') or w:match('^[je]+$') or w:match('^[ji]+$') or w:match('^[js]+$') or w:match('^k+$') or w:match('^[rs]+$')) ~= nil
end
-- whole messages Google takes too literally
local SLANG = {
	['ya mero'] = 'almost there',
	['no manches'] = 'no way',
	['no mames'] = 'no way, wtf',
	['que pedo'] = "what's up / wtf",
	['que onda'] = "what's up",
	['ang lakas mo'] = "you're so strong",
	['lakas mo'] = "you're so strong",
	['paldo'] = 'jackpot',
	['sana all'] = 'wish that was me',
	omsim = 'exactly', garapal = 'shameless / so greedy', ['di kaya'] = "can't / no way", ['hindi kaya'] = "can't / no way", ['diba'] = 'right?', kagabi = 'last night', kahapon = 'yesterday', kanina = 'earlier', mamaya = 'later', bukas = 'tomorrow', ngayon = 'now',
	salamat = 'thanks', magkano = 'how much', kano = 'how much', ['kano ba'] = 'how much', bakit = 'why', saan = 'where', kailan = 'when', kelan = 'when', sino = 'who', paano = 'how',
	hindi = 'no', wala = 'none', meron = 'there is / I have', talaga = 'really?', sige = 'ok', angas = 'sick, so cool', astig = 'cool', sayang = 'what a waste',
	['check ko'] = 'let me check', ['sge pug flex'] = 'go on, keep flexing', ['pug flex'] = 'keep flexing', ['pati sa alt mo'] = 'on your alt too', ['galing mo'] = "you're so good", ['ang galing mo'] = "you're so good", ['ang galing'] = 'so good', oy = 'hey', oyy = 'hey', akina = 'give it here',
	['oum sge'] = 'yeah ok', ['oum'] = 'yeah', ['sge'] = 'ok',
	-- Bisaya
	yawa = 'damn', ['bebe nemo'] = 'your babe', ['maligayang pasko'] = 'merry Christmas', ['merry christmas po'] = 'merry Christmas', ['pamasko po'] = 'any Christmas gift for me?', ['ano daw'] = 'what did they say?', ['ano raw'] = 'what did they say?', ano = 'what?', ['kunin mo'] = 'take it', ['kunin mo na'] = 'take it now', ['aguy ka'] = 'ouch', aguy = 'ouch', atay = 'damn', ['wako kaila ana pre'] = "I don't know that one, bro", ['say lain dia sword pre'] = 'what other swords are there, bro?', ['palantawa kobi nakay bob dira'] = 'let me see it, you have a BoB there', ['bebe nimo'] = 'your babe', ['wako kaila ana'] = "I don't know that one", ['unsay naa'] = 'what do you have?', ['unsa naa'] = 'what do you have?', nyahaha = 'hahaha',
	['title gani'] = 'the title, I said',
	['kani ba'] = 'this one?', ['kana ba'] = 'that one?', kani = 'this one', kana = 'that one',
	['gamay ra'] = 'just a little / low', ['ahh gamay ra'] = 'ahh just a little / low', ['gamay ra lage'] = "it's really low",
	['pila ngani'] = 'how much again?', ['pila'] = 'how much', ['oo e'] = 'yeah',
	['oki ra'] = "it's fine",
	['okay ra'] = "it's fine",
	['ok ra'] = "it's fine",
	['ig oki ra'] = "it's fine ig",
	['ig okay ra'] = "it's fine ig",
	['ig ok ra'] = "it's fine ig",
}
-- "kayaa" -> "kaya"
local function shorten(t)
	for _, v in ipairs({ 'a', 'e', 'i', 'o', 'u' }) do
		t = t:gsub(v .. v .. '+%f[%A]', v)
	end
	return t
end
local PANG = { flip = 'for flipping', trade = 'for trading', benta = 'for selling', title = 'for the title' }
local function slang(text)
	-- "kano ba pump" / "magkano yato" = how much is ... (short questions only, the item name stays as typed)
	local item = text:match('^%s*[Mm]agkano%s+(.-)[%s?]*$') or text:match('^%s*[Kk]ano%s+(.-)[%s?]*$')
	if item then
		item = item:gsub('^ba%s+', ''):gsub('^ang%s+', ''):gsub('^yung%s+', '')
		if item ~= '' and item ~= 'ba' and select(2, item:gsub('%S+', '')) <= 2 then
			return 'how much is ' .. item .. '?'
		end
	end
	-- "swap ko agp sa 2x yato" = I'll swap my agp for 2x yato
	local verb, give, get = text:match('^%s*([%a]+)%s+ko%s+(.-)%s+sa%s+(.-)%s*$')
	verb = verb and verb:lower()
	if verb == 'swap' or verb == 'trade' or verb == 'palit' then
		return "I'll " .. (verb == 'palit' and 'swap' or verb) .. ' my ' .. give .. ' for ' .. get
	end
	local only = text:match('^%s*[Tt]rade%s+ko%s+(%a+)%s*$') or text:match('^%s*[Ss]wap%s+ko%s+(%a+)%s*$')
	if only then
		return "I'll trade my " .. only
	end
	-- "hatag ssp" = give ssp; "hahaha yawa" = haha damn
	local gift = text:match('^%s*[Hh]atag%s+(%w+)%s*$')
	if gift then
		return 'give ' .. gift
	end
	if text:lower():match('^%s*[ha]+%s+yawa%s*$') then
		return 'hahaha damn'
	end
	-- "same sa yato" = same as yato; "pila man dmg nyan" = how much dmg does that do
	local same = text:match('^%s*[Ss]ame%s+sa%s+(.-)%s*$')
	if same and select(2, same:gsub('%S+', '')) <= 3 then
		return 'same as ' .. same
	end
	local head, dmg = text:lower():match('^%s*(a*h*)%s*pila%s+man%s+dmg%s+(%a+)[%s?]*$')
	if dmg then
		local that = { nyan = 'that', ana = 'that', na = 'that', ani = 'this', nito = 'this' }
		return (head ~= '' and 'ahh ' or '') .. 'how much dmg does ' .. (that[dmg] or dmg) .. ' do?'
	end
	local p = text:lower():match('^%s*pang[%s%-]+(%a+)%s*$')
	if p and PANG[p] then
		return PANG[p]
	end
	local t = text:lower():gsub('\195\169', 'e'):gsub('\194[\161\191]', ''):gsub('[%p%c]', ''):gsub('%s+', ' '):match('^%s*(.-)%s*$')
	t = t:gsub('%s+[hae]*ha[hae]*h?a*$', '') -- "garapal hahaha"
	if t:match('^paldo[gs]+$') then
		return 'jackpot'
	end
	local short = shorten(t) -- "di kayaa"
	return SLANG[t] or SLANG[short] or SLANG[(t:gsub(' wey$', ''):gsub(' we$', ''):gsub(' bro$', ''))]
end

-- slang Google reads as something else: swapped for plain Spanish before asking
local SWAP = {
	vaina = 'cosa', vainas = 'cosas', wey = 'hermano', ['g\195\188ey'] = 'hermano', guey = 'hermano',
	chido = 'genial', chida = 'genial', chamba = 'trabajo', parce = 'hermano', prote = 'prote\195\173na',
}
local PHRASES = {
	-- "how much does it do?" = damage here ("cuanto hace que..." = how long ago, left alone)
	{ '[Cc]u[a\195][\161n]?n?to%s+hace%s*%?', 'cu\195\161nto da\195\177o hace?' },
	{ '[Cc]u[a\195][\161n]?n?to%s+hace%s*$', 'cu\195\161nto da\195\177o hace' },
	{ '[Pp]uras?%s+[Vv]ainas?', 'puras tonter\195\173as' },
	{ '[Tt]e%s+ha%s+salido%s+algo', 'conseguiste algo' },
	{ '[Tt]e%s+sali\195\179%s+algo', 'conseguiste algo' },
}
-- Tagalog: Google calls short Taglish lines English, so spot it by its own words.
-- one of TL_SURE, or two of TL_MAYBE (those also exist in other languages)
local TL_SURE, TL_MAYBE = {}, {}
for w in ([[naka paldo ako ikaw mga yung kasi hindi wala meron bakit saan sino paano kuya salamat talaga pala naman
nakuha nakakuha pahingi penge pwede magkano kayo tayo niya natin dito dyan lods tangina putangina gago ayaw ulit muna
sige sobrang sobra nun diba sge oum mahal itsura yun iyon ilan akina gaga paldogs edi tas tapos makukuha makuha kukunin garapal kano omsim kotong tong pang pangbenta kagabi kahapon mamaya bukas ngayon kanina angas napanalunan nanalo panalo binigay bigay kanino sakin sayo galing akin iyo
tol utol pare tropa bilis hirap astig ganda malas swerte kelan kailan ganun ganyan nyo ninyo ninang ninong pamasko namamasko maligayang pasko]]):gmatch('%S+') do
	TL_SURE[w] = true
end
for w in ([[ng ang lang ko mo ka ba na sa po din rin daw sana tara ano oo kay si lakas grabe galing nasa may]]):gmatch('%S+') do
	TL_MAYBE[w] = true
end
local function tagalog(text)
	local maybe, words, ko = 0, 0, false
	for w in text:lower():gmatch('[%a\128-\255]+') do
		words += 1
		if TL_SURE[w] then
			return true
		end
		maybe += TL_MAYBE[w] and 1 or 0
		ko = ko or w == 'ko'
	end
	return maybe >= 3 or maybe >= 2 and (ko or maybe * 2 >= words) -- mostly English lines stay out
end
S.tagalog = tagalog
-- Bisaya (Cebuano), checked before Tagalog
local CEB_SURE = {}
for w in ([[kani gani unsay hatag yawa pila offeri akoa gamay ngani nakoi nakoy kanang rapud raman rasad kaayo unsa unsay unsaon dili naay nindot tagpila baligya palit paliton ganahan gyud jud pud
bitaw ngano nganong kinsa imong akong nimo diay karon ugma kusog kakuha kini kana lage mao oy]]):gmatch('%S+') do
	CEB_SURE[w] = true
end
local function bisaya(text)
	for w in text:lower():gmatch('[%a\128-\255]+') do
		if CEB_SURE[w] then
			return true
		end
	end
	return text:lower():find('%f[%a]pwede%s+ra%f[%A]') ~= nil or text:lower():find('%f[%a]ra%s+man%f[%A]') ~= nil or text:lower():find('%f[%a]ra%s+pud%f[%A]') ~= nil
end
S.bisaya = bisaya
local CEB_SWAP = { duba = 'duha', nemo = 'nimo', paldo = 'swerte',  nakoi = 'naa koy', nakoy = 'naa koy', rapud = 'ra pud', raman = 'ra man', rasad = 'ra sad', oki = 'okay', goods = 'maayo', jud = 'gyud' }
local function debisaya(text)
	text = text:gsub('%f[%a][Oo]fferi%s+akoa%s+(.-)%s+bi%s*$', 'palihug offeri ko og %1') -- "offer me X please"
	text = text:gsub('%f[%a][Oo]fferi%s+ko%f[%A]', ', tagai ko og offer')
	text = text:gsub('%f[%a][Pp]ila%s+man%s+dmg%s+', 'pila ang damage sa ')
	return (text:gsub('%a+', function(w)
		return CEB_SWAP[w:lower()]
	end))
end
local function philippine(text)
	return bisaya(text) and 'ceb' or tagalog(text) and 'tl' or nil
end
local TL_SWAP = { paldo = 'jackpot', lods = 'kaibigan', sge = 'sige', oum = 'oo', tol = 'pare', utol = 'pare', omsim = 'totoo,', edi = 'e di', tas = 'tapos', garapal = 'sakim', di = 'hindi', nako = 'na ako', diba = 'di ba', yato = 'Yato', agp = 'AGP' }
-- "naka <item>" = got <item>; "naka afk" / "naka auto" = is afk / on auto, left alone
local NAKA_KEEP = { afk = true, auto = true, on = true, off = true, online = true, offline = true, mute = true, lock = true, upo = true, tulog = true }
local function detagalog(text)
	text = text:gsub('%f[%a]([Nn]aka)%s+(%a+)', function(n, nextWord)
		if NAKA_KEEP[nextWord:lower()] then
			return nil
		end
		return 'nakakuha ng ' .. nextWord
	end)
	text = shorten(text)
	text = text:gsub('%f[%a]gusto%s+nu?o?n%s+(%a+)', 'gusto nila ang %1') -- "gusto nun agp" = that guy wants the AGP
	text = text:gsub('^%s*[Gg]ag[ao]%s+', 'Naku, ')
	text = text:gsub('^%s*[Gg]aling%s+(%a+)%s*$', 'galing sa %1') -- "from blossom"
	text = text:gsub('^%s*[Nn]ako%s+', 'Naku, ') -- "oh man"
	text = text:gsub('%f[%a][Aa]kina%s+', 'ibigay mo sa akin ') -- "give me"
	text = text:gsub('(%d+)[xX]%s+', '%1 ') -- "2x yato"
	-- "keep kotong yato" = I'm keeping this yato; "agp pang trade" = AGP is for trading
	text = text:gsub('%f[%a][Kk]eep%s+ko%s*tong%s+', 'itatago ko itong '):gsub('%f[%a][Kk]otong%f[%A]', 'ko itong')
	text = text:gsub('%s+first%s+(%a+)%s+e%f[%A]', ', unang %1 ko kasi')
	text = text:gsub('^(%a+)%s+pang%s+trade%f[%A]', 'ang %1 ay para sa pag-trade')
	text = text:gsub('%f[%a][Kk]a%s?price%s+lang%s+', 'kapareho lang ng presyo ng ') -- "ka price lang agp" = same price as AGP
	-- "may X na may Y pa" = already has X, and Y on top
	text = text:gsub('%f[%a][Mm]ay%s+(.-)%s+na%s+may%s+(.-)%s+pa%f[%A]', 'may %1 na, at may %2 pa')
	-- "penge vel" = give me vel
	text = text:gsub('%f[%a][Pp]enge%s+naman%s+', 'pakibigyan ako ng '):gsub('%f[%a][Pp]enge%s+', 'pakibigyan ako ng ')
	text = text:gsub('%f[%a][Pp]ahingi%s+naman%s+', 'pakibigyan ako ng '):gsub('%f[%a][Pp]ahingi%s+', 'pakibigyan ako ng ')
	return (text:gsub('%a+', function(w)
		return TL_SWAP[w:lower()]
	end))
end

local function deslang(text)
	for _, p in ipairs(PHRASES) do
		text = text:gsub(p[1], p[2])
	end
	return (text:gsub('[%a\128-\255]+', function(w)
		return SWAP[w:lower()]
	end))
end

local function plain(s)
	s = s:gsub('<[^<>]->', '')
	return (s:gsub('&lt;', '<'):gsub('&gt;', '>'):gsub('&quot;', '"'):gsub('&apos;', "'"):gsub('&amp;', '&'))
end

-- part of the name of someone in the server ("mitt" = Mittskies)
local function nickname(w)
	if #w < 3 then
		return false
	end
	for _, p in ipairs(game:GetService('Players'):GetPlayers()) do
		if p.Name:lower():sub(1, #w) == w or p.DisplayName:lower():sub(1, #w) == w then
			return true
		end
	end
	return false
end
-- worth sending? (not English, not slang, not only emoji / numbers)
local function foreign(text, speaker)
	if slang(text) or philippine(text) then -- checked first, so mostly English lines still count
		return true
	end
	local low = text:lower():gsub("['’]", '')
	low = low:gsub('%f[%a]x[%s%-]*mas?%f[%A]', 'xmas') -- "merry x ma": English, not Tagalog "ma" = mom
	local total, known, both = 0, 0, 0
	for w in low:gmatch('[%a\128-\255]+') do
		local ascii = w:match('^%a+$')
		if ascii and laugh(w) then
			continue -- says nothing about the language
		end
		if ascii then
			-- "loool", "broooo", "yesss"
			local squeezed, n = w, 1
			while n > 0 do
				squeezed, n = squeezed:gsub('(%a)%1%1', '%1%1')
			end
			local single = squeezed:gsub('(%a)%1', '%1')
			total += 1
			if BOTH[w] then
				both += 1
			elseif WORDS[w] or WORDS[squeezed] or (squeezed ~= w and WORDS[single]) or w:match('^[ha]+$') or w:match('^[xd]+$') or w:match('^bo+$') or nickname(w) then
				known += 1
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
	-- someone who writes in another language: half-English lines from them count too ("title gani")
	return known / (total - both) < (speaker and S.langOf[speaker] and 0.8 or 0.5)
end
S.foreign = foreign

local cache, order = {}, {}
local lastAt = 0
local langOf, lastLang = S.langOf, 'es' -- speaker -> the language they last wrote in
local fetch
function fetch(text, speaker, from)
	local http = request or http_request or (syn and syn.request)
	if type(http) ~= 'function' then
		return nil
	end
	local now = os.clock()
	if now < (S.pauseUntil or 0) then
		return nil
	end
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
			Body = 'q=' .. HttpService:UrlEncode(from == 'tl' and detagalog(text) or from == 'ceb' and debisaya(text) or deslang(text)),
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
		-- told to slow down, or offline: wait 5s, then 10, 20 ... up to 5 minutes, instead of keeping on asking
		S.failRow = (S.failRow or 0) + 1
		S.pauseUntil = os.clock() + math.min(300, 5 * 2 ^ (S.failRow - 1))
		return nil
	end
	S.failRow = 0
	local function norm(s)
		return (s:lower():gsub('[%s%p]', ''))
	end
	-- Short or mixed lines get a wild guess ("Ya parece face marketplace" = English, "Ese Nick ya ni
	-- simula" = Swahili). Not sure, or not the language this player writes in: ask again as theirs.
	-- Real English comes back unchanged, so nothing is shown.
	if not from then
		local own = langOf[speaker or '']
		if lang ~= own and ((lang == 'en' and conf < 0.6) or conf < 0.4 or (own and lang ~= 'en' and conf < 0.9)) then
			return fetch(text, speaker, own or lastLang)
		end
	end
	local words = select(2, text:gsub('%S+', ''))
	local result = out
	if out == '' or lang == 'en' or norm(out) == norm(text) or (not from and conf < 0.3 and words < 3 and not text:find('[\194-\237]')) then
		result = false
	end
	if result and not from and conf >= 0.8 and type(lang) == 'string' then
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
-- Backup while Google refuses: MyMemory. About 5000 characters a day per connection, so only used then.
local MM = 'https://api.mymemory.translated.net/get?q='
local mmAt = 0
-- Optional higher daily limit: an email in workspace/MyMemoryEmail.txt (outside PlayerTools, so it is never
-- published). Sent to MyMemory only, and only by the PC that has the file.
local function mmEmail()
	local ok, e = pcall(function()
		return isfile('MyMemoryEmail.txt') and readfile('MyMemoryEmail.txt') or nil
	end)
	e = ok and type(e) == 'string' and e:match('[%w%._%+%-]+@[%w%.%-]+%.%a+') or nil
	S.hasEmail = e ~= nil
	return e
end
S.mmSent, S.mmShown, S.mmFailed = 0, 0, 0
local function backup(text, speaker, from)
	local http = request or http_request or (syn and syn.request)
	if type(http) ~= 'function' or #text > 300 or os.clock() < (S.mmPauseUntil or 0) then
		return nil
	end
	local now = os.clock()
	local at = math.max(now, mmAt + 1)
	mmAt = at
	if at > now then
		task.wait(at - now)
	end
	S.mmSent += 1
	local email = mmEmail()
	local sendText = from == 'tl' and detagalog(text) or from == 'ceb' and debisaya(text) or deslang(text)
	local src = from or langOf[speaker or ''] or 'autodetect'
	src = src == 'tl' and 'tl-PH' or src -- plain 'tl' comes back empty
	local ok, out = pcall(function()
		local res = http({ Url = MM .. HttpService:UrlEncode(sendText) .. '&langpair=' .. HttpService:UrlEncode(src .. '|en-US') .. (email and '&de=' .. HttpService:UrlEncode(email) or ''), Method = 'GET' })
		if res.StatusCode == 403 then
			return '' -- it was English already
		end
		if res.StatusCode ~= 200 then
			error('status ' .. tostring(res.StatusCode), 0)
		end
		local d = HttpService:JSONDecode(res.Body)
		local t = d.responseData and d.responseData.translatedText
		local found = d.responseData and d.responseData.detectedLanguage
		if src == 'autodetect' and speaker and type(found) == 'string' and #text >= 15 then
			found = found:lower():match('^%a+')
			if found and found ~= 'en' then
				langOf[speaker] = found
			end
		end
		if d.quotaFinished == true or tonumber(d.responseStatus) == 429 or (type(t) == 'string' and t:find('MYMEMORY WARNING', 1, true)) then
			error('daily limit', 0)
		end
		if tonumber(d.responseStatus) ~= 200 or type(t) ~= 'string' then
			return ''
		end
		-- only its own machine translation: lines other people saved there can be junk
		-- ("kagabi" = "the house is far from his job")
		t = ''
		for _, m in ipairs(type(d.matches) == 'table' and d.matches or {}) do
			if type(m) == 'table' and type(m.translation) == 'string' and m.translation ~= '' and tostring(m.reference):find('Machine Translation', 1, true) then
				t = m.translation
				break
			end
		end
		return plain(t):gsub('&#(%d+);', function(n)
			local okc, ch = pcall(utf8.char, tonumber(n))
			return okc and ch or ''
		end):match('^%s*(.-)%s*$')
	end)
	if not ok then
		S.mmFailed += 1
		S.mmError = out
		S.mmPauseUntil = os.clock() + (out == 'daily limit' and 3600 or 60)
		return nil
	end
	local function norm(x)
		return (x:lower():gsub('[%s%p]', ''))
	end
	if out == '' or norm(out) == norm(text) or norm(out) == norm(sendText) then
		return nil
	end
	S.mmShown += 1
	return out
end
S.backup = backup
-- the same line said twice at once: send it once
local pending = {}
local function translate(text, speaker)
	local known = slang(text)
	if known then
		return known
	end
	-- one tiny word from someone whose language isn't known ("mit") is a typo or a nickname, not German
	local only = text:match('^%s*(%a+)[%s%p]*$')
	if only and #only <= 3 and not langOf[speaker or ''] and not philippine(text) then
		return nil
	end
	-- Spanish "mismo" = same, Tagalog "mismo" = exactly
	if langOf[speaker or ''] == 'tl' and text:lower():match('^%s*mismo[%s%p]*$') then
		return 'exactly'
	end
	local w0 = os.clock()
	while pending[text] and os.clock() - w0 < 10 do
		task.wait(0.05)
	end
	if cache[text] ~= nil then
		return cache[text] or nil
	end
	pending[text] = true
	local tl = philippine(text)
	if tl and speaker then
		langOf[speaker] = tl
	end
	local ok, out = pcall(fetch, text, speaker, tl)
	if not (ok and out) and cache[text] == nil then -- Google gave no answer at all
		local okB, outB = pcall(backup, text, speaker, tl)
		ok, out = okB, outB
		if okB and outB then
			cache[text] = outB
			order[#order + 1] = text
		end
	end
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
		if l:IsA('TextLabel') and l.Name:sub(1, 3) ~= 'SB2' then -- not our own lines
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

-- Dev PC only (WikiDev folder + _no_github_update): foreign lines and what they became, to check translations.
-- Written outside the PlayerTools folder; nobody else's copy writes anything.
local LOG = 'ChatTranslateLog.txt'
local logOn = false
pcall(function()
	logOn = isfile('PlayerTools/_no_github_update') and isfolder('WikiDev')
end)
local function logLine(speaker, text, out)
	if not logOn then
		return
	end
	pcall(function()
		local line = os.date('%m-%d %H:%M') .. ' | ' .. LP.Name .. ' | ' .. speaker .. ' | ' .. text .. ' => ' .. (out or '(nothing)') .. '\n'
		if isfile(LOG) then
			appendfile(LOG, line)
		else
			writefile(LOG, line)
		end
	end)
end
-- the message was English already ("can u offer this" => "Can you offer this?")
local TYPED = { u = 'you', ur = 'your', r = 'are', dat = 'that', da = 'the', dis = 'this', pls = 'please', plz = 'please', its = 'it' }
local function sameThing(text, out)
	local has, words, hit = {}, 0, 0
	for w in out:lower():gmatch('%a+') do
		has[w] = true
	end
	for w in text:lower():gmatch('%a+') do
		words += 1
		if has[w] or has[TYPED[w] or ''] then
			hit += 1
		end
	end
	return words >= 3 and hit / words >= 0.75
end
S.wouldSkip = function(text, out)
	return not slang(text) and not philippine(text) and sameThing(text, out)
end
local done = setmetatable({}, { __mode = 'k' })
local function handle(sc, row, token)
	if done[row] or not row:IsA('GuiObject') or row:FindFirstChild('SB2Translation') then
		return
	end
	done[row] = true
	local text, speaker = readRow(row)
	if #text < 2 or isMe(speaker) or not foreign(text, speaker) then
		return
	end
	local out = translate(text, speaker)
	if out and not slang(text) and not philippine(text) and sameThing(text, out) then
		out = nil
	end
	logLine(speaker, text, out)
	if out and S.on and S.token == token then
		addLine(sc, row, out)
		local alert = G.SB2ChatAlert -- your alert words count in the English too
		if type(alert) == 'table' and type(alert.check) == 'function' then
			pcall(alert.check, tostring(speaker), text, out)
		end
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
