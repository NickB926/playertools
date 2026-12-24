-- HudLook.lua: a slimmer top left corner. Health and stamina as two clean bars with the real numbers, level and XP,
-- and a boost timer you can read ("1h 23m", green while it runs, amber while it is paused).
-- The game's own Menu button stays (moved and restyled). The rest of its corner is only hidden, never removed.
-- Turning it off puts the game's own corner back. S.setStyle('Panel' | 'Slim' | 'Bars') picks the look.
local VERSION = 'hud-look-v5-styles'
local G = getgenv()
if type(G.SB2HudLook) == 'table' and type(G.SB2HudLook.set) == 'function' then
	pcall(G.SB2HudLook.set, false)
end
local RS = game:GetService('ReplicatedStorage')
local TS = game:GetService('TweenService')
local LP = game:GetService('Players').LocalPlayer
local PG = LP:WaitForChild('PlayerGui')
local S = { version = VERSION, on = false, token = 0 }
G.SB2HudLook = S

local rgb = Color3.fromRGB
local BACK, LINE, BUTTON = rgb(20, 20, 24), rgb(58, 58, 68), rgb(44, 44, 52)
local TEXT, MUTED, GOLD, TITLE = rgb(255, 255, 255), rgb(185, 186, 196), rgb(180, 135, 45), rgb(243, 207, 122)
local GREEN, AMBER, RED, BLUE = rgb(76, 175, 98), rgb(226, 160, 60), rgb(214, 66, 66), rgb(64, 132, 226)
local FONT, BOLD = Font.fromEnum(Enum.Font.Gotham), Font.fromEnum(Enum.Font.GothamMedium)
-- the looks; sizes are parts of the game's own 500 x 120. hp / st / xp = { y, height } of the bars
local STYLES = {
	Panel = { wide = 300, tall = 116, hp = { 48, 8 }, st = { 76, 5 }, xp = { 101, 4 } }, -- one dark card, like the party list
	Slim = { wide = 300, tall = 88, hp = { 21, 8 }, st = { 33, 4 }, row = 44, xpText = 72 }, -- numbers above thin bars, no card
	Bars = { wide = 340, tall = 92, hp = { 0, 25 }, st = { 29, 14 }, row = 49, xpText = 76 }, -- thick bars with the numbers on them
}
S.style = 'Panel'

local conns, made, changed = {}, {}, {}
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
local function add(class, parent, props)
	local o = Instance.new(class)
	o.Name = 'SB2Hud'
	for k, v in pairs(props) do
		o[k] = v
	end
	o.Parent = parent
	made[#made + 1] = o
	return o
end
local function commas(n)
	return (('%d'):format(n):reverse():gsub('(%d%d%d)', '%1,'):reverse():gsub('^,', ''))
end
S.commas = commas

local function boostText(v)
	v = math.max(0, math.floor(v))
	local h, m = math.floor(v / 3600), math.floor(v / 60) % 60
	if h > 0 then
		return ('%dh %02dm'):format(h, m)
	elseif m > 0 then
		return ('%dm %02ds'):format(m, v % 60)
	end
	return v .. 's'
end

local HIDE = { 'Healthbar', 'StaminaBar', 'Redbar', 'LevelBar', 'EXPBar', 'BoostFrame' }
local function build(hud)
	local look = STYLES[S.style] or STYLES.Panel
	local panel, thick = look == STYLES.Panel, look == STYLES.Bars
	local WIDE = look.wide
	local PAD = panel and 12 or 0
	for _, n in ipairs(HIDE) do
		set(hud:FindFirstChild(n), { Visible = false })
	end
	local frame = hud:FindFirstChild('HealthBarFrame') -- stays: poison / burn icons live in it
	if frame then
		set(frame, { ImageTransparency = 1 })
		for _, n in ipairs({ 'HealthRim', 'StaminaRim', 'Percent' }) do
			set(frame:FindFirstChild(n), { Visible = false })
		end
		set(frame:FindFirstChild('StatusEffect'), {
			Position = UDim2.fromScale((WIDE + 6) / 500, 0), Size = UDim2.fromScale(34 / 500, 21 / 60),
		})
	end
	local request = hud:FindFirstChild('TradeRequest') -- comes in right under the corner
	if request and look.tall > 92 then
		set(request, { Position = request.Position + UDim2.fromScale(0, (look.tall - 92) / 120) })
	end
	local card = add('Frame', hud, {
		Size = UDim2.fromOffset(WIDE, look.tall), BackgroundColor3 = BACK, BackgroundTransparency = panel and 0.15 or 1, BorderSizePixel = 0, ZIndex = 1,
	})
	if panel then
		add('UICorner', card, { CornerRadius = UDim.new(0, 8) })
		add('UIStroke', card, { Color = LINE, Thickness = 1 })
	end
	local scale = add('UIScale', card, {})
	local function fit()
		scale.Scale = math.max(0.3, hud.AbsoluteSize.X / 500)
	end
	conns[#conns + 1] = hud:GetPropertyChangedSignal('AbsoluteSize'):Connect(fit)
	fit()

	local function bar(at, color)
		local y, h = at[1], at[2]
		local b = add('Frame', card, {
			Position = UDim2.fromOffset(PAD, y), Size = UDim2.fromOffset(WIDE - PAD * 2, h), BackgroundColor3 = panel and BUTTON or rgb(12, 12, 15),
			BackgroundTransparency = panel and 0 or 0.25, BorderSizePixel = 0, ZIndex = 1,
		})
		local r = thick and UDim.new(0, 6) or UDim.new(1, 0)
		add('UICorner', b, { CornerRadius = r })
		if not panel then
			add('UIStroke', b, { Color = rgb(0, 0, 0), Transparency = 0.35, Thickness = 1.5 })
		end
		local fill = add('Frame', b, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = color, BorderSizePixel = 0, ZIndex = 3 })
		add('UICorner', fill, { CornerRadius = r })
		if thick then
			add('UIGradient', fill, { Rotation = 90, Color = ColorSequence.new(rgb(255, 255, 255), rgb(165, 165, 170)) })
		end
		return b, fill, r
	end
	local hpBar, hp, round = bar(look.hp, GREEN)
	local lost = add('Frame', hpBar, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = RED, BorderSizePixel = 0, ZIndex = 2 })
	add('UICorner', lost, { CornerRadius = round })
	local stBar, st = bar(look.st, BLUE)
	local function label(parent, props)
		local t = {
			BackgroundTransparency = 1, TextColor3 = TEXT, FontFace = BOLD, TextSize = 13, ZIndex = 4, TextXAlignment = Enum.TextXAlignment.Left,
			Text = '',
		}
		for k, v in pairs(props) do
			t[k] = v
		end
		return add('TextLabel', parent, t)
	end
	local Left, Middle, Right = Enum.TextXAlignment.Left, Enum.TextXAlignment.Center, Enum.TextXAlignment.Right
	-- a line of text over a bar: a word on the left, the number on the right
	local function line(y, word, size)
		if word then
			label(card, { Position = UDim2.fromOffset(PAD, y), Size = UDim2.fromOffset(100, 16), Text = word, TextColor3 = MUTED, FontFace = FONT, TextSize = 12 })
		end
		return label(card, {
			Position = UDim2.fromOffset(PAD, y), Size = UDim2.fromOffset(WIDE - PAD * 2, 16), TextSize = size or 12, TextXAlignment = word and Right or Left,
			TextStrokeTransparency = panel and 1 or 0.5,
		})
	end
	local amount, energy, percent
	if thick then -- on the bars
		amount = label(hpBar, { Size = UDim2.fromScale(1, 1), TextXAlignment = Middle, TextSize = 14, TextStrokeTransparency = 0.5 })
		energy = label(stBar, { Size = UDim2.fromScale(1, 1), TextXAlignment = Middle, TextSize = 11, TextStrokeTransparency = 0.5 })
		percent = label(hpBar, {
			Position = UDim2.new(1, -58, 0, 0), Size = UDim2.new(0, 50, 1, 0), TextXAlignment = Right, TextSize = 12, TextStrokeTransparency = 0.6,
		})
	elseif panel then
		amount, energy = line(30, 'Health', 13), line(59, 'Stamina')
	else
		amount = line(2, nil, 15)
		percent = label(card, { Position = UDim2.fromOffset(WIDE - 60, 2), Size = UDim2.fromOffset(60, 16), TextXAlignment = Right, TextStrokeTransparency = 0.5 })
	end

	-- second line: Menu, level, boost
	local menu = hud:FindFirstChild('Menu')
	if menu then
		set(menu, {
			Position = panel and UDim2.fromScale((WIDE - PAD - 52) / 500, 7 / 120) or UDim2.fromScale(0, look.row / 120),
			Size = panel and UDim2.fromScale(52 / 500, 20 / 120) or UDim2.fromScale(62 / 500, 24 / 120), Image = '', BackgroundColor3 = GOLD,
			BackgroundTransparency = 0, BorderSizePixel = 0, ZIndex = 3, AutoButtonColor = true,
		})
		set(menu:FindFirstChildOfClass('UICorner'), { CornerRadius = UDim.new(0, 6) })
		set(menu:FindFirstChild('Status'), {
			Position = UDim2.new(), Size = UDim2.fromScale(1, 1), FontFace = BOLD, TextColor3 = TEXT, ZIndex = 4,
			TextXAlignment = Enum.TextXAlignment.Center, TextScaled = false, TextSize = panel and 12 or 13,
		})
	end
	local tall = panel and 20 or 24
	local row = add('Frame', card, {
		Position = panel and UDim2.fromOffset(PAD, 7) or UDim2.fromOffset(68, look.row),
		Size = UDim2.fromOffset(panel and WIDE - PAD * 2 - 58 or 420, tall), BackgroundTransparency = 1, ZIndex = 2,
	})
	add('UIListLayout', row, {
		FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder,
		HorizontalAlignment = panel and Enum.HorizontalAlignment.Right or Enum.HorizontalAlignment.Left,
	})
	local function chip(class, order)
		local c = add(class, row, {
			Size = UDim2.fromOffset(0, tall), AutomaticSize = Enum.AutomaticSize.X, BackgroundColor3 = panel and BUTTON or BACK,
			BackgroundTransparency = panel and 0 or 0.2, BorderSizePixel = 0, TextColor3 = TEXT, FontFace = BOLD, TextSize = panel and 12 or 13, ZIndex = 3, LayoutOrder = order, Text = '', RichText = true,
		})
		add('UICorner', c, { CornerRadius = UDim.new(0, 6) })
		add('UIPadding', c, { PaddingLeft = UDim.new(0, 9), PaddingRight = UDim.new(0, 9) })
		add('UIStroke', c, { Color = LINE, Thickness = 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
		return c
	end
	local level = panel and label(card, { Position = UDim2.fromOffset(PAD, 7), Size = UDim2.fromOffset(90, 20), TextColor3 = TITLE, TextSize = 14 })
		or chip('TextLabel', 1)
	local boost = chip('TextButton', 2)
	boost.AutoButtonColor = true
	conns[#conns + 1] = boost.Activated:Connect(function() -- the game's own boost shop
		pcall(function()
			if type(setthreadidentity) == 'function' then
				setthreadidentity(2)
			end
			require(RS.CardinalClient.MainModule.Services.UI.BoostHandler).ToggleShop()
		end)
	end)
	local _, xpFill
	if look.xp then
		_, xpFill = bar(look.xp, GOLD)
	end
	local xp = panel and line(84, 'XP') or label(card, {
		Position = UDim2.fromOffset(2, look.xpText), Size = UDim2.fromOffset(WIDE, 14), FontFace = FONT, TextSize = 12, TextColor3 = rgb(215, 216, 222),
		TextStrokeTransparency = 0.7,
	})

	local prof = RS.Profiles:WaitForChild(LP.Name)
	local function drawBoost()
		local v = prof.Boost.Value
		local paused = RS:FindFirstChild('Town') or RS:FindFirstChild('BoostDisabled')
		if v <= 0 then
			boost.Text, boost.TextColor3 = 'No boost  <font color="#' .. TITLE:ToHex() .. '">+</font>', MUTED
		else
			boost.Text = 'Boost ' .. boostText(v) .. (paused and ' (paused)' or '')
			boost.TextColor3 = paused and AMBER or rgb(120, 220, 140)
		end
	end
	local function drawLevel()
		local total = prof.Stats.Exp.Value
		local lv = math.floor(total ^ (1 / 3))
		local from, need = lv ^ 3, (lv + 1) ^ 3 - lv ^ 3
		level.Text = 'Level ' .. lv
		local part = (total - from) / need
		xp.Text = (panel and '%s / %s  (%d%%)' or 'XP %s / %s  (%d%%)'):format(commas(math.floor(total - from)), commas(math.floor(need)), part * 100)
		if xpFill then
			xpFill.Size = UDim2.fromScale(math.clamp(part, 0, 1), 1)
		end
	end
	conns[#conns + 1] = prof.Boost.Changed:Connect(drawBoost)
	conns[#conns + 1] = prof.Stats.Exp.Changed:Connect(drawLevel)
	drawBoost()
	drawLevel()

	local following, own = nil, {}
	S.own = own
	local function follow(char)
		local e = char and char:FindFirstChild('Entity')
		local health, stamina = e and e:FindFirstChild('Health'), e and e:FindFirstChild('Stamina')
		if not (health and stamina) or following == health then
			return
		end
		following = health
		for _, c in ipairs(own) do
			c:Disconnect()
		end
		table.clear(own)
		local function drawHealth()
			local part = math.clamp(health.Value / math.max(1, health.MaxValue), 0, 1)
			amount.Text = commas(health.Value) .. ' / ' .. commas(health.MaxValue)
			if percent then
				percent.Text = math.floor(part * 100) .. '%'
			end
			TS:Create(hp, TweenInfo.new(0.15), {
				Size = UDim2.fromScale(part, 1), BackgroundColor3 = part > 0.5 and GREEN or part > 0.25 and AMBER or RED,
			}):Play()
			TS:Create(lost, TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0, false, 0.2), { Size = UDim2.fromScale(part, 1) }):Play()
		end
		local function drawStamina()
			local part = math.clamp(stamina.Value / math.max(1, stamina.MaxValue), 0, 1)
			-- it comes in small steps: spend the whole time between two of them on the way, so the bar never stands still
			local now = os.clock()
			local step = math.clamp(now - (S.stepAt or 0), 0.1, 1.2)
			S.stepAt = now
			if math.abs(part - (S.part or part)) > 0.12 then -- a skill or a dash takes a piece at once
				step = 0.25
			end
			S.part = part
			TS:Create(st, TweenInfo.new(step, Enum.EasingStyle.Linear), { Size = UDim2.fromScale(part, 1) }):Play()
			if energy then
				energy.Text = commas(stamina.Value) .. ' / ' .. commas(stamina.MaxValue)
			end
		end
		own[1] = health.Changed:Connect(drawHealth)
		own[2] = health:GetPropertyChangedSignal('MaxValue'):Connect(drawHealth)
		own[3] = stamina.Changed:Connect(drawStamina)
		drawHealth()
		drawStamina()
	end
	local my = S.token
	task.spawn(function()
		while S.on and S.token == my and card.Parent do
			follow(LP.Character)
			drawBoost() -- the town mark comes and goes without a signal
			for _, n in ipairs(HIDE) do
				local o = hud:FindFirstChild(n)
				if o and o.Visible then
					o.Visible = false
				end
			end
			task.wait(0.5)
		end
	end)
end

local function undo()
	for _, list in ipairs({ conns, S.own or {} }) do
		for _, c in ipairs(list) do
			c:Disconnect()
		end
		table.clear(list)
	end
	for _, o in ipairs(made) do
		o:Destroy()
	end
	for o, props in pairs(changed) do
		for k, v in pairs(props) do
			pcall(function()
				o[k] = v[1]
			end)
		end
	end
	table.clear(made)
	table.clear(changed)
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
	task.spawn(function()
		local ui
		repeat
			ui = PG:FindFirstChild('CardinalUI')
			if not (ui and ui.Enabled) then
				task.wait(1)
			end
			if not S.on or S.token ~= my then
				return
			end
		until ui and ui.Enabled
		local ok, err = pcall(build, ui:WaitForChild('PlayerUI'):WaitForChild('HUD'))
		if ok then
			S.ready = true
		else
			S.lastError = tostring(err)
			warn('[HudLook] using the game\'s own corner: ' .. S.lastError)
			S.on = false
			undo()
		end
	end)
end

function S.setStyle(name)
	if not STYLES[name] or name == S.style then
		return
	end
	S.style = name
	if S.on then
		S.set(false)
		S.set(true)
	end
end

print('[HudLook] loaded ' .. VERSION)
