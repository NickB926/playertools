-- SaoHud.lua: the health corner, the boss bars and the party list, drawn like Sword Art Online's.
-- Only looks, only on your screen: the game's own pieces are hidden, never removed, and off puts every one of them back.
-- It draws its own bars from the same values HudLook / BossLook / PartyLook read, so those may be on or off next to it.
-- MenuTheme.lua turns it on with the SAO theme; by hand: getgenv().SB2SaoHud.set(true / false)
local VERSION = 'sao-hud-v3-boss'
local G = getgenv()
if type(G.SB2SaoHud) == 'table' and type(G.SB2SaoHud.set) == 'function' then
	pcall(G.SB2SaoHud.set, false)
end
local RS = game:GetService('ReplicatedStorage')
local TS = game:GetService('TweenService')
local Tags = game:GetService('CollectionService')
local LP = game:GetService('Players').LocalPlayer
local PG = LP:WaitForChild('PlayerGui')
local S = { version = VERSION, on = false, ready = false, token = 0 }
G.SB2SaoHud = S

local rgb = Color3.fromRGB
local WHITE, PLATE, TRACK, TAB = rgb(255, 255, 255), rgb(225, 232, 238), rgb(18, 24, 30), rgb(32, 38, 46)
local RIM, STRIP, BOLT = rgb(226, 222, 172), rgb(150, 146, 142), rgb(240, 218, 36) -- cream rim, grey strip, the yellow tag
local GREEN, YELLOW, RED = rgb(130, 198, 34), rgb(243, 208, 52), rgb(228, 52, 46)
local BLUE, XP, HURT, ORANGE = rgb(74, 172, 238), rgb(196, 228, 252), rgb(196, 40, 40), rgb(243, 166, 40)
local FONT = Font.fromEnum(Enum.Font.SciFi)
FONT.Weight = Enum.FontWeight.Bold
-- Sizes below are in the game's own HUD units (500 x 120). Offsets are whole numbers in Roblox, so everything is
-- drawn K times too big and a UIScale shrinks it: that keeps half pixels, and one number fits it to any screen.
local K = 4

local conns, own = {}, {} -- own: on the current character
local made, changed, numbers = {}, {}, {} -- numbers: labels in the font picked for HudLook
local bosses, styled = {}, {} -- bosses[the game's bar] = our record; styled: party rows done

------------------------------------------------------------------ helpers
local function set(o, props)
	if not o then
		return
	end
	local c = changed[o] or {}
	changed[o] = c
	for k, v in pairs(props) do
		if c[k] == nil then
			c[k] = { o[k] }
		end
		o[k] = v
	end
end
local function new(class, parent, props)
	local o = Instance.new(class)
	o.Name = 'SB2Sao'
	o:SetAttribute('SB2NoTheme', true)
	for k, v in pairs(props) do
		o[k] = v
	end
	o.Parent = parent
	return o
end
local function failed(err)
	S.lastError = tostring(err)
	warn('[SaoHud] using the game\'s own look: ' .. S.lastError)
	S.set(false)
end
-- every handler goes through here: nothing runs after off, and an error puts the game's look back
local function guard(fn)
	local my = S.token
	return function(...)
		if not S.on or S.token ~= my then
			return
		end
		local ok, err = pcall(fn, ...)
		if not ok and S.on and S.token == my then
			failed(err)
		end
	end
end
local function on(list, signal, fn)
	list[#list + 1] = signal:Connect(guard(fn))
end
local function drop(list)
	for _, c in ipairs(list) do
		c:Disconnect()
	end
	table.clear(list)
end
-- forget what is gone (dead bosses, a reloaded party list)
local function prune()
	for o in pairs(changed) do
		if not o:IsDescendantOf(PG) then
			changed[o] = nil
		end
	end
	for _, list in ipairs({ made, numbers, styled }) do
		for o in pairs(list) do
			if not o:IsDescendantOf(PG) then
				list[o] = nil
			end
		end
	end
end
local function commas(n)
	return (('%d'):format(math.floor(n)):reverse():gsub('(%d%d%d)', '%1,'):reverse():gsub('^,', ''))
end
local function short(n)
	if n >= 1e9 then
		return ('%.2fB'):format(n / 1e9)
	elseif n >= 1e6 then
		return ('%.2fM'):format(n / 1e6)
	elseif n >= 1e4 then
		return ('%.0fK'):format(n / 1e3)
	end
	return tostring(math.floor(n))
end
local function partOf(v)
	return v.MaxValue > 0 and math.clamp(v.Value / v.MaxValue, 0, 1) or 0
end
local function colourOf(part)
	return part <= 0.2 and RED or part <= 0.5 and YELLOW or GREEN
end

------------------------------------------------------------------ drawing
local function px(n)
	return math.floor(n * K + 0.5)
end
local function at(x, y)
	return UDim2.fromOffset(px(x), px(y))
end
-- the sheet everything is drawn on; scale.Scale = screen pixels per unit / K
local function canvas(parent, w, h, props)
	local f = new('Frame', parent, { Size = at(w, h), BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 2 })
	for k, v in pairs(props or {}) do
		f[k] = v
	end
	made[f] = true
	return f, new('UIScale', f, { Scale = 1 / K })
end
local function rect(parent, x, y, w, h, colour, clear, z)
	return new('Frame', parent, {
		Position = at(x, y), Size = at(w, h), BackgroundColor3 = colour, BackgroundTransparency = clear, BorderSizePixel = 0, ZIndex = z,
	})
end
local function line(parent, x1, y1, x2, y2, z, colour, width)
	local wide, high, thick = x2 - x1, y2 - y1, width or 1.25
	local props = {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = at((x1 + x2) / 2, (y1 + y2) / 2),
		BackgroundColor3 = colour or RIM, BackgroundTransparency = 0.05, BorderSizePixel = 0, ZIndex = z,
	}
	if wide == 0 then
		props.Size = at(thick, math.abs(high) + thick)
	else
		props.Size = at(math.sqrt(wide * wide + high * high) + thick, thick)
		props.Rotation = math.deg(math.atan2(high, wide))
	end
	return new('Frame', parent, props)
end
-- the slanted ends: a square of which only the top left half shows
local HALF = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.47, 0), NumberSequenceKeypoint.new(0.53, 1), NumberSequenceKeypoint.new(1, 1),
})
local SHINE = ColorSequence.new({ -- nearly flat
	ColorSequenceKeypoint.new(0, rgb(255, 255, 255)), ColorSequenceKeypoint.new(0.6, rgb(244, 244, 244)), ColorSequenceKeypoint.new(1, rgb(224, 224, 224)),
})
local SHADE = ColorSequence.new(rgb(244, 244, 244))
local function corner(parent, x, y, size, colour, clear, z, shiny)
	local f = rect(parent, x, y, size, size, colour, clear, z)
	new('UIGradient', f, { Rotation = 45, Transparency = HALF, Color = shiny and SHADE or ColorSequence.new(WHITE) })
	return f
end
-- the shape of a bar: `tall` high up to `split`, then `slim` high up to `stop`, both ending in a slant. No split: one height
local function shape(parent, x, y, tall, slim, split, stop, colour, clear, z, shiny)
	local out = {}
	if split then
		out[1] = rect(parent, x, y, split - x, tall, colour, clear, z)
		out[2] = corner(parent, split, y + slim, tall - slim, colour, clear, z, shiny)
		out[3] = rect(parent, split, y, stop - split, slim, colour, clear, z)
	else
		out[1] = rect(parent, x, y, stop - x, slim, colour, clear, z)
	end
	if shiny then
		for i = 1, #out, 2 do
			new('UIGradient', out[i], { Rotation = 90, Color = SHINE })
		end
	end
	out[#out + 1] = corner(parent, stop, y, slim, colour, clear, z, shiny)
	return out
end
-- a see-through grey plate, no rim
local function box(parent, x, y, w, h, colour, clear)
	return rect(parent, x, y, w, h, colour or rgb(74, 70, 68), clear or 0.3, 2)
end
-- the slanted yellow tag with the lightning, like the end of the bar: bottom left at x, y
local function bolt(parent, x, y, high, wide)
	local f = rect(parent, x, y, high, high, BOLT, 0, 4)
	new('UIGradient', f, { Rotation = 225, Transparency = HALF })
	rect(parent, x + high, y, wide, high, BOLT, 0, 4)
	corner(parent, x + high + wide, y, high, BOLT, 0, 4)
	local mx, my, ink = x + high + wide / 2, y + high / 2, rgb(40, 36, 20)
	line(parent, mx + 4, my - 8, mx - 4, my + 1, 6, ink, 3)
	line(parent, mx - 4, my, mx + 4, my, 6, ink, 3)
	line(parent, mx + 4, my - 1, mx - 4, my + 8, 6, ink, 3)
end
local function text(parent, x, y, w, h, words, size, props)
	local t = new(props and props.class or 'TextLabel', parent, {
		Position = at(x, y), Size = at(w, h), BackgroundTransparency = 1, BorderSizePixel = 0, Text = words, TextColor3 = WHITE, FontFace = FONT,
		TextScaled = true, TextStrokeColor3 = rgb(10, 14, 18), TextStrokeTransparency = 0.55, ZIndex = 6,
	})
	for k, v in pairs(props or {}) do
		if k ~= 'class' then
			t[k] = v
		end
	end
	new('UITextSizeConstraint', t, { MaxTextSize = math.min(100, size * K), MinTextSize = 1 })
	return t
end
local function number(t)
	numbers[t] = true
	t.FontFace = G.SB2NumberFont or FONT
	return t
end

-- a whole bar at x, y. o: tall, slim, split, stop (from its own left end), inset (rim to fill), colour (fixed), trail
-- returns put(part, atOnce): how full it is
local function makeBar(parent, x, y, o)
	local inset, slim, tall = o.inset, o.slim, o.tall or o.slim
	local f = rect(parent, x, y, o.stop + slim, tall, WHITE, 1, 2)
	shape(f, 0, 0, tall, slim, o.split, o.stop, PLATE, 0.6, 2)
	-- the rim
	line(f, 0, 0, o.stop + slim, 0, 5)
	line(f, 0, 0, 0, tall, 5)
	if o.split then
		line(f, 0, tall, o.split, tall, 5)
		line(f, o.split, tall, o.split + tall - slim, slim, 5)
		line(f, o.split + tall - slim, slim, o.stop, slim, 5)
	else
		line(f, 0, slim, o.stop, slim, 5)
	end
	line(f, o.stop, slim, o.stop + slim, 0, 5)
	-- the same shape, `inset` smaller all round (a 45 degree side moves 0.414 of it to the left)
	local split, stop = o.split and o.split - 0.414 * inset, o.stop - 0.414 * inset
	local slimIn, tallIn = slim - 2 * inset, tall - 2 * inset
	shape(f, inset, inset, tallIn, slimIn, split, stop, TRACK, 0.4, 3)
	local long = stop + slimIn - inset
	local function filler(colour, z)
		-- the full shape in a window as wide as the health: one size to tween, and the slants stay right
		local window = rect(f, inset, inset, 0, tallIn, WHITE, 1, z)
		window.ClipsDescendants = true
		return window, shape(window, 0, 0, tallIn, slimIn, split and split - inset, stop - inset, colour, 0, z, true)
	end
	local late
	if o.trail then
		late = filler(HURT, 3)
	end
	local now = o.colour or GREEN
	local window, pieces = filler(now, 4)
	if o.glint then -- the pale tip, only seen when it is full
		corner(window, stop - inset, 0, slimIn, WHITE, 0.45, 5)
	end
	local last
	return function(part, atOnce)
		part = math.clamp(part, 0, 1)
		if part ~= last then
			local size = at(long * part, tallIn)
			if atOnce or not last then
				window.Size = size
			else
				TS:Create(window, TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = size }):Play()
			end
			if late then -- what you just lost stays red for a moment
				local pause = last and part < last and 0.25 or 0
				TS:Create(late, TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0, false, pause), { Size = size }):Play()
			end
			last = part
		end
		-- also when it is just as full: the bars of one boss change colour together
		local want = o.colour or colourOf(o.overall and o.overall() or part)
		if want ~= now then
			now = want
			for _, p in ipairs(pieces) do
				TS:Create(p, TweenInfo.new(0.3), { BackgroundColor3 = want }):Play()
			end
		end
	end
end

------------------------------------------------------------------ your own corner
local function buildPlayer(hud, prof)
	local get = function(o, name)
		return assert(o:FindFirstChild(name), 'no ' .. name .. ' in the HUD')
	end
	local menu, boostFrame = get(hud, 'Menu'), get(hud, 'BoostFrame')
	local start = get(boostFrame, 'FadeBarStart')
	local add = get(start, 'Add')

	local c, scale = canvas(hud, 500, 120)
	local function fit()
		scale.Scale = math.max(0.05, math.min(hud.AbsoluteSize.X / 500, hud.AbsoluteSize.Y / 120)) / K
	end
	on(conns, hud:GetPropertyChangedSignal('AbsoluteSize'), fit)
	fit()

	-- name, health, and under its thin half the numbers and the level
	box(c, 14, 0, 26, 48, STRIP, 0.5) -- the strip behind it all, fading out to the right
	box(c, 42, 0, 236, 48, STRIP, 0.55)
	local thin = box(c, 278, 0, 210, 36, STRIP, 0.55)
	new('UIGradient', thin, { Transparency = NumberSequence.new(0, 1) })
	text(c, 47, 14, 63, 20, LP.Name, 17)
	local putHealth = makeBar(c, 114, 10, { tall = 28, slim = 17, split = 172, stop = 318, inset = 3, trail = true, glint = true })
	bolt(c, 435, 6, 25, 5)
	box(c, 280, 38, 130, 24)
	local amount = number(text(c, 284, 42, 122, 16, '', 13))
	box(c, 412, 38, 62, 24)
	local level = number(text(c, 415, 42, 56, 16, '', 13))
	local putStamina = makeBar(c, 114, 52, { slim = 10, stop = 146, inset = 2, colour = BLUE })

	-- XP: a hair line with its numbers, then the boost
	local left = { TextXAlignment = Enum.TextXAlignment.Left }
	rect(c, 114, 66, 150, 2, TRACK, 0.4, 3)
	local xpFill = rect(c, 114, 66, 0, 2, XP, 0, 4)
	local xp = number(text(c, 114, 70, 190, 14, '', 12, left))
	local boost = text(c, 114, 86, 190, 14, '', 12, left)

	-- the game's menu button works as before, see-through on top of our tab. It turns itself gold while you point at it or it is open
	box(c, 14, 52, 26, 22, STRIP, 0.5)
	local tab = box(c, 42, 52, 68, 22, TAB, 0.35)
	text(c, 46, 55, 60, 16, 'Menu', 14)
	set(menu, { Position = UDim2.fromScale(14 / 500, 52 / 120), Size = UDim2.fromScale(96 / 500, 22 / 120), ImageTransparency = 1 })
	set(menu:FindFirstChild('Status'), { Visible = false })
	local function drawMenu()
		local lit = menu.ImageColor3.R > 0.5
		TS:Create(tab, TweenInfo.new(0.15), { BackgroundColor3 = lit and ORANGE or TAB, BackgroundTransparency = lit and 0.1 or 0.35 }):Play()
	end
	on(conns, menu:GetPropertyChangedSignal('ImageColor3'), drawMenu)
	drawMenu()

	-- The game's pieces. Visible instead of see-through where HudLook makes copies: it remembers and restores transparency itself.
	for _, name in ipairs({ 'HealthBarFrame', 'Healthbar', 'StaminaBar', 'Redbar', 'LevelBar', 'EXPBar' }) do
		set(hud:FindFirstChild(name), { Visible = false })
	end
	-- the boost: its + button stays, next to our text. Pointing at it makes the game show the picture again, so that is taken out
	set(start, { Image = '' })
	set(start:FindFirstChild('FadeBar'), { Visible = false })
	set(start:FindFirstChild('Timer'), { Visible = false })
	set(boostFrame, { Position = UDim2.fromScale(-25 / 500, 9 / 120) }) -- its + is the white square at the left end now
	set(add, { Size = UDim2.fromScale(28 / 25, 28 / 30), BackgroundColor3 = WHITE })
	set(add:FindFirstChildOfClass('UICorner'), { CornerRadius = UDim.new(0.18, 0) })
	set(add:FindFirstChild('Text'), { Visible = false })
	line(c, 7, 24, 21, 24, 6, rgb(70, 70, 70), 2.5)
	line(c, 14, 17, 14, 31, 6, rgb(70, 70, 70), 2.5)
	local function hideCopy(o)
		if o.Name == 'SB2Hud' and o:IsA('GuiObject') then
			-- copied from the game's hidden label it is born hidden, but it has to show once we are off
			changed[o] = changed[o] or { Visible = { true } }
			o.Visible = false
		end
	end
	for _, o in ipairs(start:GetChildren()) do
		hideCopy(o)
	end
	on(conns, start.ChildAdded, hideCopy)

	local function drawBoost()
		local v = math.max(0, math.floor(prof.Boost.Value))
		local paused = v > 0 and (RS:FindFirstChild('Town') or RS:FindFirstChild('BoostDisabled'))
		local h, m = math.floor(v / 3600), math.floor(v / 60) % 60
		boost.Text = v <= 0 and 'No boost' or 'Boost ' .. (h > 0 and ('%dh %02dm'):format(h, m) or m > 0 and ('%dm %02ds'):format(m, v % 60) or v .. 's')
			.. (paused and ' (paused)' or '')
		boost.TextColor3 = v <= 0 and rgb(215, 220, 226) or paused and rgb(243, 186, 92) or rgb(160, 236, 120)
	end
	local function drawXp()
		local total = prof.Stats.Exp.Value
		local lv = math.floor(total ^ (1 / 3))
		local from, need = lv ^ 3, (lv + 1) ^ 3 - lv ^ 3
		local part = math.clamp((total - from) / need, 0, 1)
		level.Text = 'LV: ' .. lv
		xp.Text = ('XP %s / %s (%d%%)'):format(commas(math.floor(total - from)), commas(math.floor(need)), part * 100)
		TS:Create(xpFill, TweenInfo.new(0.3), { Size = at(150 * part, 2) }):Play()
	end
	on(conns, prof.Boost.Changed, drawBoost)
	on(conns, prof.Stats.Exp.Changed, drawXp)
	drawXp()

	local health, stamina, font
	-- called twice a second for what has no signal: a new character, the town mark, the font picked for HudLook
	return function()
		drawBoost()
		if font ~= G.SB2NumberFont then
			font = G.SB2NumberFont
			for t in pairs(numbers) do
				t.FontFace = font or FONT
			end
		end
		local e = LP.Character and LP.Character:FindFirstChild('Entity')
		local h, st = e and e:FindFirstChild('Health'), e and e:FindFirstChild('Stamina')
		if h and st and (h ~= health or st ~= stamina) then
			health, stamina = h, st
			drop(own)
			local function drawHealth()
				amount.Text = commas(h.Value) .. ' / ' .. commas(h.MaxValue)
				putHealth(partOf(h))
			end
			local function drawStamina()
				putStamina(partOf(st))
			end
			on(own, h.Changed, drawHealth)
			on(own, h:GetPropertyChangedSignal('MaxValue'), drawHealth)
			on(own, st.Changed, drawStamina)
			on(own, st:GetPropertyChangedSignal('MaxValue'), drawStamina)
			drawHealth()
			drawStamina()
		end
	end
end

------------------------------------------------------------------ bosses
-- The game keeps one row per boss under BossHealthBars: Frame (slides in) > Bar > Health ("63%"), NameLabel, Note, MobVariant.
-- Ours goes in that Frame, so it slides, moves and dies along with it, wherever BossLook puts the box.
local function agrees(rec, h)
	return math.floor(partOf(h) * 100) .. '%' == rec.theirs.Text
end
local pairUp -- below: which boss each row is for

local function drawRow(rec, bars)
	local h = rec.h
	local count = 1
	if h and h.Name ~= 'HitLives' then -- bosses with several bars over their head get as many here
		local v = h.Parent and h.Parent:FindFirstChild('HealthbarCount')
		count = math.clamp(math.floor(v and tonumber(v.Value) or 1), 1, 8)
	end
	if rec.count == count and rec.sheet.Parent then
		return
	end
	rec.count = count
	if rec.sheet then
		made[rec.sheet] = nil
		rec.sheet:Destroy()
	end
	local f = rec.frame
	local note, variant = f:FindFirstChild('Note'), f:FindFirstChild('MobVariant')
	local tag = variant and rec.variant and variant:FindFirstChild('Variant')
	local pitch = math.min(18, 36 / count)
	local high = count == 1 and 16 or pitch - 1
	local under = 25 + (count == 1 and 16 or pitch * count) + 2
	local hasNote = note and note.Text ~= ''
	local tall = under + ((hasNote or tag) and 14 or 0)
	local c, scale = canvas(f, 500, tall, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0) })
	rec.sheet = c
	rec.fit = function()
		local n = 0
		for _ in pairs(bosses) do
			n += 1
		end
		-- one boss alone may be bigger than its row; with more they would run into each other
		scale.Scale = math.max(0.05, math.min(f.AbsoluteSize.X / 500, f.AbsoluteSize.Y / tall * (n < 2 and 1.45 or 1))) / K
	end
	rec.fit()

	box(c, 1, 1, 295, 20)
	text(c, 6, 3, 285, 16, rec.name.Text, 14, { TextXAlignment = Enum.TextXAlignment.Left })
	box(c, 300, 1, 199, 20)
	rec.amount = number(text(c, 304, 3, 191, 16, '', 12))
	rec.puts = {}
	for i = 1, count do
		rec.puts[i] = makeBar(c, 1, 25 + (i - 1) * pitch, {
			slim = high, stop = 498 - high, inset = high >= 12 and 3 or high >= 7 and 2 or 1,
			overall = function() -- all bars of one boss share a colour
				return rec.part
			end,
		})
	end
	local function borrow(from, to) -- the game's colours for this note / variant
		local g = from:FindFirstChildOfClass('UIGradient')
		if g then
			new('UIGradient', to, { Color = g.Color, Rotation = g.Rotation })
		end
	end
	if hasNote then
		borrow(note, text(c, 4, under, 320, 13, note.Text, 11, { TextXAlignment = Enum.TextXAlignment.Left }))
	end
	if tag then
		-- not a TextLabel on purpose: AutoFloorDodge reads those under BossHealthBars, and variants are named after other bosses
		borrow(tag, text(c, 330, under, 166, 13, '[' .. tag.Text .. ']', 11, {
			class = 'TextButton', Active = false, AutoButtonColor = false, Selectable = false, Interactable = false,
			TextXAlignment = Enum.TextXAlignment.Right,
		}))
	end
end

local function drawBoss(rec, bars, settled)
	if not rec.bar.Parent then
		return
	end
	local h = rec.h
	if h and not settled and not agrees(rec, h) then
		pairUp(bars) -- two of the same name and we had the other one
		return
	end
	local part = h and partOf(h) or (tonumber(rec.theirs.Text:match('%d+')) or 100) / 100
	rec.part = part
	drawRow(rec, bars)
	if h then
		rec.amount.Text = short(h.Value) .. ' / ' .. short(h.MaxValue) .. (h.Name == 'HitLives' and ' hits' or '') .. '   ' .. math.ceil(part * 100) .. '%'
	else
		rec.amount.Text = rec.theirs.Text
	end
	for i, put in ipairs(rec.puts) do -- the top one empties first, like the bars over a boss
		put(part * rec.count - (rec.count - i))
	end
end
-- hits come in fast: at most ten redraws a second
local function soon(rec, bars)
	if rec.due then
		return
	end
	rec.due = true
	task.delay(0.1, guard(function()
		rec.due = nil
		drawBoss(rec, bars)
	end))
end

function pairUp(bars)
	for _, rec in pairs(bosses) do
		if rec.fit then
			rec.fit()
		end
	end
	-- the rows don't say which boss they are for: same name, and with two of those the same percentage
	local byName, used = {}, {}
	for _, e in ipairs(Tags:GetTagged('BossBar')) do
		local h = e:FindFirstChild('HitLives') or e:FindFirstChild('Health')
		if h and e.Parent then
			local list = byName[e.Parent.Name] or {}
			byName[e.Parent.Name] = list
			list[#list + 1] = h
		end
	end
	local open = {}
	for _, b in ipairs(bars:GetChildren()) do
		local rec = bosses[b]
		if rec then
			local list = byName[rec.name.Text]
			if rec.h and list and table.find(list, rec.h) and agrees(rec, rec.h) then
				used[rec.h] = true
			else
				open[#open + 1] = rec
			end
		end
	end
	local function take(rec, h)
		used[h] = true
		if rec.h ~= h then
			rec.h = h
			drop(rec.hits)
			on(rec.hits, h.Changed, function()
				soon(rec, bars)
			end)
			on(rec.hits, h:GetPropertyChangedSignal('MaxValue'), function()
				soon(rec, bars)
			end)
		end
	end
	for _, exact in ipairs({ true, false }) do
		for i = 1, #open do
			local rec = open[i]
			if rec then
				for _, h in ipairs(byName[rec.name.Text] or {}) do
					if not used[h] and (not exact or agrees(rec, h)) then
						take(rec, h)
						open[i] = false
						break
					end
				end
			end
		end
	end
	for _, rec in ipairs(open) do
		if rec then -- no boss to be found: the game's percentage is all there is
			rec.h = nil
			drop(rec.hits)
		end
	end
	for _, rec in pairs(bosses) do
		drawBoss(rec, bars, true)
	end
end

local function buildBosses(bars)
	local due
	local function pairSoon()
		if not due then
			due = true
			task.delay(0.1, guard(function()
				due = nil
				pairUp(bars)
			end))
		end
	end
	local function add(b)
		local f = b:IsA('GuiObject') and b:FindFirstChild('Frame')
		local bar, name = f and f:FindFirstChild('Bar'), f and f:FindFirstChild('NameLabel')
		local theirs = bar and bar:FindFirstChild('Health')
		if bosses[b] or not (theirs and name) or b.Parent ~= bars then
			return
		end
		local rec = { bar = b, frame = f, name = name, theirs = theirs, conns = {}, hits = {}, part = 1 }
		local variant = f:FindFirstChild('MobVariant')
		rec.variant = variant ~= nil and variant.Visible
		bosses[b] = rec
		set(f, { BackgroundTransparency = 1 })
		set(bar, { Visible = false })
		set(variant, { Visible = false })
		for _, t in ipairs({ name, f:FindFirstChild('Note') }) do -- see-through, not hidden: other scripts look for a visible name
			set(t, { TextTransparency = 1, TextStrokeTransparency = 1, BackgroundTransparency = 1 })
			set(t:FindFirstChildOfClass('UIStroke'), { Enabled = false })
		end
		on(rec.conns, theirs:GetPropertyChangedSignal('Text'), function()
			soon(rec, bars)
		end)
		on(rec.conns, f:GetPropertyChangedSignal('AbsoluteSize'), function()
			if rec.fit then
				rec.fit()
			end
		end)
		pairSoon()
	end
	on(conns, bars.ChildAdded, function(b)
		task.defer(guard(add), b) -- the game is still filling it in
	end)
	on(conns, bars.ChildRemoved, function(b)
		local rec = bosses[b]
		if rec then
			bosses[b] = nil
			drop(rec.conns)
			drop(rec.hits)
			pairSoon()
			task.delay(1, guard(prune))
		end
	end)
	on(conns, Tags:GetInstanceAddedSignal('BossBar'), pairSoon)
	on(conns, Tags:GetInstanceRemovedSignal('BossBar'), pairSoon)
	for _, b in ipairs(bars:GetChildren()) do
		add(b)
	end
end

------------------------------------------------------------------ party (PartyLook.lua's list: its buttons and texts stay its own)
local function mineOut(o, class) -- the first child of that class that isn't ours
	for _, v in ipairs(o:GetChildren()) do
		if v.ClassName == class and v.Name ~= 'SB2Sao' then
			return v
		end
	end
end
local function styleParty(panel)
	if styled[panel] or not panel:IsDescendantOf(PG) then
		return
	end
	styled[panel] = true
	set(panel, { BackgroundColor3 = TAB, BackgroundTransparency = 0.4 })
	set(mineOut(panel, 'UICorner'), { CornerRadius = UDim.new(0, 2) })
	set(mineOut(panel, 'UIStroke'), { Color = WHITE, Transparency = 0.1, Thickness = 1.2 })
	local function row(f)
		if styled[f] or not f:IsA('Frame') or f.Parent ~= panel then
			return
		end
		styled[f] = true
		for _, t in ipairs(f:GetChildren()) do
			if t:IsA('TextLabel') then
				set(t, { FontFace = FONT })
			elseif t:IsA('TextButton') then
				set(t, { FontFace = FONT, BackgroundColor3 = PLATE, BackgroundTransparency = 0.7, TextColor3 = WHITE })
				set(mineOut(t, 'UICorner'), { CornerRadius = UDim.new(0, 2) })
			end
		end
		local back = mineOut(f, 'Frame')
		local fill = back and mineOut(back, 'Frame')
		if fill then
			-- PartyLook keeps working its own bar, now see-through; ours copies how full that is
			set(back, { BackgroundTransparency = 1 })
			set(fill, { BackgroundTransparency = 1 })
			local c = canvas(f, 210, 11, { Position = UDim2.fromOffset(8, 20), ZIndex = 4 })
			local put = makeBar(c, 0, 0, { slim = 11, stop = 199, inset = 2.5 })
			local function draw()
				put(fill.Size.X.Scale, true)
			end
			on(conns, fill:GetPropertyChangedSignal('Size'), draw)
			draw()
		end
	end
	on(conns, panel.ChildAdded, function(f)
		task.defer(guard(row), f)
	end)
	for _, f in ipairs(panel:GetChildren()) do
		row(f)
	end
end
local function buildParty(pui)
	local function look(o)
		if o.Name == 'SB2Party' and o:IsA('Frame') then
			styleParty(o)
		end
	end
	on(conns, pui.ChildAdded, function(o)
		task.defer(guard(look), o)
	end)
	on(conns, pui.ChildRemoved, function(o)
		if o.Name == 'SB2Party' then
			task.defer(guard(prune))
		end
	end)
	for _, o in ipairs(pui:GetChildren()) do
		look(o)
	end
end

------------------------------------------------------------------ on / off
local function undo()
	drop(conns)
	drop(own)
	for _, rec in pairs(bosses) do
		drop(rec.conns)
		drop(rec.hits)
	end
	for o in pairs(made) do
		pcall(o.Destroy, o)
	end
	for o, props in pairs(changed) do
		for k, v in pairs(props) do
			pcall(function()
				o[k] = v[1]
			end)
		end
	end
	for _, t in ipairs({ bosses, made, changed, numbers, styled }) do
		table.clear(t)
	end
	S.ready = false
end

function S.set(want)
	want = want == true
	if want == S.on then
		return
	end
	S.on = want
	S.token += 1
	local my = S.token
	if not want then
		undo()
		return
	end
	S.lastError = nil
	task.spawn(function()
		local function mine()
			return S.on and S.token == my
		end
		local ui
		repeat
			ui = PG:FindFirstChild('CardinalUI')
			if not (ui and ui.Enabled) then
				task.wait(1)
			end
			if not mine() then
				return
			end
		until ui and ui.Enabled
		-- all the waiting first: from here to the end of the build nothing can come in between
		local hud, bars, prof, pui
		local ok, err = pcall(function()
			local function need(o, name)
				return assert(o:WaitForChild(name, 60), name .. ' did not load')
			end
			pui = need(ui, 'PlayerUI')
			hud, bars = need(pui, 'HUD'), need(pui, 'BossHealthBars')
			for _, name in ipairs({ 'HealthBarFrame', 'Menu', 'EXPBar', 'BoostFrame' }) do
				need(hud, name)
			end
			need(need(hud.BoostFrame, 'FadeBarStart'), 'Add')
			prof = need(need(RS, 'Profiles'), LP.Name)
			need(prof, 'Boost')
			need(need(prof, 'Stats'), 'Exp')
		end)
		if not mine() then
			return
		end
		local tick
		if ok then
			ok, err = pcall(function()
				tick = buildPlayer(hud, prof)
				buildBosses(bars)
				buildParty(pui)
				tick()
			end)
		end
		if not ok then
			failed(err)
			return
		end
		S.ready = true
		tick = guard(tick)
		while mine() do
			task.wait(0.5)
			if mine() and not hud:IsDescendantOf(PG) then -- the game made its screen anew
				S.set(false)
				S.set(true)
				return
			end
			tick()
		end
	end)
end

print('[SaoHud] loaded ' .. VERSION)
