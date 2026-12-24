-- SaoMenu.lua: the shapes of Sword Art Online's menu on SB2's own windows. The colours come from MenuTheme.lua,
-- which turns this on and off with its SAO theme.
-- Main menu: the tabs become a column of round icons left of the page, the open one orange with a pointer to the page.
-- Upgrade, Dismantle, Forge and Trade: white title and bottom bands, thin grey lines, blue and red buttons.
-- Every button is still the game's own, only moved and drawn over. Turning it off puts everything back.
-- Two things to keep in mind when changing this:
-- * never put anything in MainFrame.Tabs or MainFrame.TabFrames: the game loops over what is in there when a tab opens and
--   breaks on things it does not know. Inside one tab button is fine.
-- * where possible this changes properties the other looks leave alone (Visible of a label, not its colour), so they can be
--   turned on and off in any order. The inventory: see itemRows.
local VERSION = 'sao-menu-v19-fit'
local G = getgenv()
if type(G.SB2SaoMenu) == 'table' and type(G.SB2SaoMenu.set) == 'function' then
	pcall(G.SB2SaoMenu.set, false)
end
local TS = game:GetService('TweenService')
local PG = game:GetService('Players').LocalPlayer:WaitForChild('PlayerGui')
local S = { version = VERSION, on = false, ready = false, token = 0 }
G.SB2SaoMenu = S

local MARK = 'SB2NoTheme' -- the recolouring leaves everything with this alone
local WHITE, LINE, RIM = Color3.fromHex('ffffff'), Color3.fromHex('c9c9c9'), Color3.fromHex('bdbdbd')
local CIRCLE, CIRCLE_OVER = Color3.fromHex('ececec'), Color3.fromHex('ffffff')
local ICON = Color3.fromHex('5a5a5a')
local ROUND = UDim.new(1, 0)
local MIDDLE = Vector2.new(0.5, 0.5)

local TABS = { -- top to bottom: tab, its page, icon, name if the game's label is empty
	{ 'Inventory', 'InventoryFrame', 10709769841, 'Inventory' },
	{ 'Skills', 'Skills', 10734975692, 'Skills' },
	{ 'Locations', 'Locations', 10734886202, 'Travel' },
	{ 'Players', 'PlayerList', 10747373426, 'Players' },
	{ 'CashShop', 'CashShop', 10734952273, 'Store' },
	{ 'Stats', 'Stats', 10709770317, 'Stats' },
	{ 'Quests', 'Quests', 10734943448, 'Quests' },
	{ 'Settings', 'Settings', 10734950309, 'Settings' },
}
local OPEN_SOUND, CLOSE_SOUND = 136002508, 136005257 -- 'Sword Art Online Menu Sound' and 'Menu Sound 2'
local ITEM_SOUND, OPTION_SOUND = 135343880829951, 9066914910 -- 'sao click', 'SAO Click'
local DIALOGS = { -- window, the frame in it, its buttons are flat (no room for circles)
	{ 'Upgrade', 'UpgradeFrame' },
	{ 'Dismantle', 'DismantleFrame' },
	{ 'CrystalForge', 'Frame' },
	{ 'Trade', 'TradeFrame', true }, -- TradeLook lays a cover of the same size over Confirm / Accept
}

-- MenuTheme's colours, or the usual SAO ones
local function color(key, hex)
	local theme = G.SB2MenuTheme
	local c = type(theme) == 'table' and type(theme.colors) == 'table' and theme.colors[key]
	if typeof(c) == 'Color3' then
		return c
	end
	if type(c) == 'string' then
		local ok, made = pcall(Color3.fromHex, c)
		if ok then
			return made
		end
	end
	return Color3.fromHex(hex)
end
local function font()
	local theme = G.SB2MenuTheme
	local f = type(theme) == 'table' and type(theme.colors) == 'table' and theme.colors.font
	if typeof(f) == 'Font' then
		return f
	end
	if typeof(f) == 'EnumItem' then
		local ok, made = pcall(Font.fromEnum, f)
		if ok then
			return made
		end
	end
	return Font.new('rbxasset://fonts/families/SourceSansPro.json', Enum.FontWeight.SemiBold)
end

-- everything we touch, so turning it off puts the game's look back
local conns, made, changed, flagged = {}, {}, {}, {}
local function set(o, props)
	if not o then
		return
	end
	local c = changed[o]
	if not c then
		c = {}
		changed[o] = c
	end
	for k, v in pairs(props) do
		local now = o[k]
		if not c[k] then
			c[k] = { was = now }
		end
		c[k].want = v
		if now ~= v then
			o[k] = v
		end
	end
end
local function add(class, parent, props)
	local o = Instance.new(class)
	o.Name = 'SB2Sao'
	o:SetAttribute(MARK, true)
	for k, v in pairs(props) do
		o[k] = v
	end
	made[#made + 1] = o
	o.Parent = parent
	return o
end
local function flag(o) -- one of the game's own that we draw ourselves
	if o:GetAttribute(MARK) == nil then
		o:SetAttribute(MARK, true)
		flagged[#flagged + 1] = o
	end
end

local function undo()
	S.ready = false
	for click, was in pairs(S.swaps or {}) do
		click.SoundId, click.Volume = was[1], was[2]
	end
	S.swaps = nil
	if S.click then -- the game's own menu sound
		S.click[1].Volume = S.click[2]
		S.click = nil
	end
	if S.clear then
		pcall(S.clear, true)
		S.clear = nil
	end
	for _, c in ipairs(conns) do
		c:Disconnect()
	end
	S.panel = nil
	if S.undress then -- the item rows
		pcall(S.undress)
		S.undress = nil
	end
	for _, o in ipairs(made) do
		pcall(o.Destroy, o)
	end
	for o, props in pairs(changed) do
		for k, v in pairs(props) do
			pcall(function()
				o[k] = v.was
			end)
		end
	end
	for _, o in ipairs(flagged) do
		pcall(o.SetAttribute, o, MARK, nil)
	end
	table.clear(conns)
	table.clear(made)
	table.clear(changed)
	table.clear(flagged)
end
local function giveUp(err)
	if not S.on then
		return
	end
	S.lastError = err
	warn("[SaoMenu] turned off, using the game's own shapes: " .. tostring(err))
	S.on = false
	S.token += 1
	undo()
end
local function on(signal, fn)
	conns[#conns + 1] = signal:Connect(function(...)
		local ok, err = pcall(fn, ...)
		if not ok then
			giveUp(err)
		end
	end)
end
local function later(fn) -- many signals at once = one call
	local waiting = false
	return function()
		if waiting then
			return
		end
		waiting = true
		local my = S.token
		task.defer(function()
			waiting = false
			if S.on and S.token == my then
				local ok, err = pcall(fn)
				if not ok then
					giveUp(err)
				end
			end
		end)
	end
end
local function enforce() -- a window opened: put back what another look has changed since, forget what is gone
	local all = {}
	for o in pairs(changed) do
		all[#all + 1] = o
	end
	for _, o in ipairs(all) do
		if not o:IsDescendantOf(PG) then
			changed[o] = nil
		else
			for k, v in pairs(changed[o]) do
				if o[k] ~= v.want then
					o[k] = v.want
				end
			end
		end
	end
end

local function cross(parent, size, thick, paint, z) -- an X out of two bars
	local bars = {}
	for i, turn in ipairs({ 45, -45 }) do
		bars[i] = add('Frame', parent, {
			AnchorPoint = MIDDLE, Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(size, thick), Rotation = turn,
			BackgroundColor3 = paint, BorderSizePixel = 0, ZIndex = z,
		})
	end
	return bars
end
-- a window unfolds from its middle: two white sheets that shrink to the top and bottom edge. Only the sheets move,
-- so nothing in the window is laid out again.
local OPEN = TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local function sheets(parent, paint, inset)
	local top = add('Frame', parent, { BackgroundColor3 = paint, BorderSizePixel = 0, ZIndex = 70, Visible = false, Active = false })
	local low = add('Frame', parent, {
		BackgroundColor3 = paint, BorderSizePixel = 0, ZIndex = 70, Visible = false, Active = false, AnchorPoint = Vector2.new(0, 1),
	})
	local run = 0
	return function()
		run += 1
		local my, x = run, inset and inset() or 0
		top.Position, low.Position = UDim2.fromOffset(x, 0), UDim2.new(0, x, 1, 0)
		for _, sheet in ipairs({ top, low }) do
			sheet.Size = UDim2.new(1, -x, 0.5, 1)
			sheet.Visible = true
			TS:Create(sheet, OPEN, { Size = UDim2.new(1, -x, 0, 0) }):Play()
		end
		task.delay(0.15, function()
			if run == my then
				top.Visible, low.Visible = false, false
			end
		end)
	end
end

local GROUPS = { -- the round buttons, top to bottom: icon, the tabs behind it
	{ 10747373176, { 'Inventory', 'Skills', 'Stats' } },
	{ 10747373426, { 'Players' } },
	{ 10734886202, { 'Locations', 'Quests' } },
	{ 10734952273, { 'CashShop' } },
	{ 10734950309, { 'Settings' } },
}
local AMBER, GREY, BLUE = Color3.fromHex('fbaa0c'), Color3.fromHex('6f6f71'), Color3.fromHex('4f86b8')
local FADE = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromHex('ffffff')), ColorSequenceKeypoint.new(0.55, Color3.fromHex('f6f7f8')),
	ColorSequenceKeypoint.new(1, Color3.fromHex('dfe1e4')),
})
local SLIDE = TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

local function mainMenu(pui, mf)
	local tabs, pages, close = mf.Tabs, mf.TabFrames, mf.Close
	local panel, text, face = color('panel', 'f4f4f4'), color('text', '5a5a5a'), font()
	local rows, byTab, groups = {}, {}, {}
	local inset, edge, shown, opened = 0, 0, nil, nil
	local size, cpitch, ctop, rowH, rowW, gap, left0 = 40, 50, 0, 30, 120, 4, 0
	set(mf:FindFirstChild('TabsBkg'), { Visible = false }) -- the bar behind the old row of tabs
	set(tabs, { ClipsDescendants = false })

	local function round(parent, icon) -- a white disc with a ring
		local disc = add('Frame', parent, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = CIRCLE, BorderSizePixel = 0, ZIndex = 3 })
		add('UICorner', disc, { CornerRadius = ROUND })
		local rim = add('UIStroke', disc, { Color = WHITE, Transparency = 0.25, Thickness = 2.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
		local picture = icon and add('ImageLabel', disc, {
			AnchorPoint = MIDDLE, Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.52, 0.52), BackgroundTransparency = 1,
			Image = 'rbxassetid://' .. icon, ImageColor3 = GREY, ZIndex = 4,
		})
		return disc, rim, picture
	end
	local function lookPieces(tab) -- MenuLook's icon and gold line in a tab
		local function one(o)
			if o.Name ~= 'SB2Look' then
				return
			end
			if o:IsA('ImageLabel') then
				set(o, { Visible = false })
			elseif o:IsA('Frame') then
				set(o, { Size = UDim2.new() }) -- MenuLook keeps turning the line itself on
			end
		end
		for _, o in ipairs(tab:GetChildren()) do
			one(o)
		end
		on(tab.ChildAdded, one)
	end

	-- a tab becomes a white row: a grey disc with its icon, then its name
	for _, info in ipairs(TABS) do
		local tab, page = tabs:FindFirstChild(info[1]), pages:FindFirstChild(info[2])
		if tab and page then
			local label = tab:FindFirstChild('Label')
			local t = { button = tab, page = page, name = label and label.Text ~= '' and label.Text or info[4] }
			flag(tab)
			set(tab:FindFirstChild('Fill'), { Size = UDim2.new() }) -- the game fades this one, so it has to stay
			set(label, { Visible = false })
			set(tab:FindFirstChild('ImageLabel'), { Visible = false }) -- the gear on Settings
			lookPieces(tab)
			t.bar = add('Frame', tab, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = WHITE, BackgroundTransparency = 0.04, BorderSizePixel = 0, ZIndex = 3 })
			t.fade = add('UIGradient', t.bar, { Color = FADE })
			t.disc = add('Frame', t.bar, { AnchorPoint = MIDDLE, BackgroundColor3 = GREY, BorderSizePixel = 0, ZIndex = 4 })
			add('UICorner', t.disc, { CornerRadius = ROUND })
			t.icon = add('ImageLabel', t.disc, {
				AnchorPoint = MIDDLE, Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.64, 0.64), BackgroundTransparency = 1,
				Image = 'rbxassetid://' .. info[3], ImageColor3 = WHITE, ZIndex = 5,
			})
			t.label = add('TextLabel', t.bar, {
				BackgroundTransparency = 1, Text = t.name, TextColor3 = text, FontFace = face, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 4,
			})
			rows[#rows + 1] = t
			byTab[info[1]] = t
		end
	end
	if #rows == 0 then
		error('no tabs found')
	end

	for _, info in ipairs(GROUPS) do
		local g = { rows = {} }
		for i, name in ipairs(info[2]) do
			local t = byTab[name]
			if t then
				g.rows[#g.rows + 1] = t
				t.group = g
				set(t.button, { LayoutOrder = i })
			end
		end
		if #g.rows > 0 then
			g.button = add('TextButton', mf, { Text = '', BackgroundTransparency = 1, AutoButtonColor = false, ZIndex = 3 })
			g.disc, g.rim, g.icon = round(g.button, info[1])
			groups[#groups + 1] = g
		end
	end
	-- the last circle closes the menu
	flag(close)
	set(close:FindFirstChild('Fill'), { Size = UDim2.new() })
	set(close:FindFirstChild('Close'), { Visible = false }) -- the red X
	local shut = round(close)
	shut.BackgroundTransparency = 0.2
	cross(shut, 0.46, 0.08, GREY, 4)

	-- the white line along the page, with an arrow and a blue dot at the open row
	local spine = add('Frame', mf, { AnchorPoint = Vector2.new(1, 0), BackgroundColor3 = WHITE, BorderSizePixel = 0, ZIndex = 6 })
	local pointer = add('Frame', mf, { AnchorPoint = Vector2.new(1, 0.5), BackgroundTransparency = 1, ZIndex = 6, Visible = false })
	for i, turn in ipairs({ 45, -45 }) do
		local half = add('Frame', pointer, {
			Position = UDim2.fromScale(0, (i - 1) / 2), Size = UDim2.fromScale(1, 0.5), BackgroundColor3 = WHITE, BorderSizePixel = 0, ZIndex = 6,
		})
		add('UIGradient', half, {
			Rotation = turn,
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.49, 1), NumberSequenceKeypoint.new(0.51, 0),
				NumberSequenceKeypoint.new(1, 0),
			}),
		})
	end
	local dot = add('Frame', pointer, {
		AnchorPoint = MIDDLE, Position = UDim2.fromScale(0.66, 0.5), Size = UDim2.fromScale(0.34, 0.17), BackgroundColor3 = BLUE, BorderSizePixel = 0, ZIndex = 7,
	})
	add('UICorner', dot, { CornerRadius = ROUND })

	local function rowsTop() -- the first row sits beside its circle
		local n, at = #shown.rows, table.find(groups, shown)
		local tall = n * (rowH + gap) - gap
		local middle = ctop + (at - 1) * cpitch + size / 2
		return math.floor(math.clamp(middle - rowH / 2, 0, math.max(0, mf.AbsoluteSize.Y - tall)))
	end
	local function paint()
		local now
		for _, t in ipairs(rows) do
			if t.page.Visible then
				now = t
				break
			end
		end
		if now ~= opened or not shown then
			opened = now
			shown = now and now.group or shown or groups[1]
		end
		for _, g in ipairs(groups) do
			local lit = g == shown
			g.disc.BackgroundColor3 = lit and AMBER or CIRCLE
			g.disc.BackgroundTransparency = lit and 0 or g.over and 0 or 0.15
			g.icon.ImageColor3 = lit and WHITE or GREY
			g.icon.ImageTransparency = (lit or g.over) and 0 or 0.15
		end
		local top = rowsTop()
		set(tabs, { Position = UDim2.fromOffset(left0 + size + 14, top) })
		for _, t in ipairs(rows) do
			local mine, lit = t.group == shown, t == now
			set(t.button, { Visible = mine })
			t.bar.BackgroundColor3 = lit and AMBER or t.over and Color3.fromHex('dcdde0') or WHITE
			t.fade.Enabled = not lit
			t.disc.BackgroundColor3 = lit and WHITE or GREY
			t.icon.ImageColor3 = lit and AMBER or WHITE
			t.label.TextColor3 = lit and WHITE or text
		end
		local at = now and table.find(shown.rows, now)
		pointer.Visible = at ~= nil
		if at then
			pointer.Position = UDim2.fromOffset(edge, top + (at - 1) * (rowH + gap) + math.floor(rowH / 2))
		end
	end
	local function show(g)
		if g == shown then
			return
		end
		shown = g
		paint()
		for i, t in ipairs(g.rows) do -- they slide out of the circle
			t.bar.Position = UDim2.fromOffset(-14 - i * 6, 0)
			TS:Create(t.bar, SLIDE, { Position = UDim2.new() }):Play()
		end
	end

	-- the store has its own column of pictures left of the page: ours goes left of that one
	local shop = pages:FindFirstChild('CashShop')
	local function sideWidth()
		local wide = 0
		for _, o in ipairs(shop and shop.Visible and shop:GetChildren() or {}) do
			if o:IsA('GuiObject') and o.Visible and o.AbsoluteSize.X > 0 then
				wide = math.max(wide, pages.AbsolutePosition.X - o.AbsolutePosition.X)
			end
		end
		return wide > 8 and math.ceil(wide) or 0
	end
	local grid = tabs:FindFirstChildOfClass('UIGridLayout')
	local function place()
		local h = mf.AbsoluteSize.Y
		if h < 40 then -- not laid out yet
			return
		end
		local count = #groups + 1
		cpitch = math.floor(math.min(h / count, 68))
		size = math.clamp(math.floor(cpitch * 0.78), 14, 54)
		ctop = math.floor((h - (cpitch * (count - 1) + size)) / 2)
		rowH = math.clamp(math.floor(h * 0.09), 20, 42)
		gap = math.max(2, math.floor(rowH * 0.09))
		local left = mf.AbsolutePosition.X - pui.AbsolutePosition.X
		local side = sideWidth()
		local tip = math.floor(rowH * 0.45)
		local space = left - side - size - 14 - 12 - 6
		rowW = math.floor(math.clamp(space, rowH * 3, rowH * 4.1))
		inset = math.max(0, math.ceil(rowW - space)) -- a window that fills the screen: the page moves over a little
		edge = inset - side
		left0 = edge - 12 - rowW - 14 - size
		set(tabs, { Size = UDim2.fromOffset(rowW, h) })
		if grid then
			set(grid, {
				CellSize = UDim2.fromOffset(rowW, rowH), CellPadding = UDim2.fromOffset(0, gap), FillDirection = Enum.FillDirection.Horizontal,
				FillDirectionMaxCells = 1, HorizontalAlignment = Enum.HorizontalAlignment.Left, VerticalAlignment = Enum.VerticalAlignment.Top,
				StartCorner = Enum.StartCorner.TopLeft, SortOrder = Enum.SortOrder.LayoutOrder,
			})
		else -- no layout: place them ourselves
			for _, g in ipairs(groups) do
				for i, t in ipairs(g.rows) do
					set(t.button, { AnchorPoint = Vector2.zero, Position = UDim2.fromOffset(0, (i - 1) * (rowH + gap)), Size = UDim2.fromOffset(rowW, rowH) })
				end
			end
		end
		for i, g in ipairs(groups) do
			g.button.Position, g.button.Size = UDim2.fromOffset(left0, ctop + (i - 1) * cpitch), UDim2.fromOffset(size, size)
		end
		set(close, { AnchorPoint = Vector2.zero, Position = UDim2.fromOffset(left0, ctop + #groups * cpitch), Size = UDim2.fromOffset(size, size) })
		for _, t in ipairs(rows) do
			t.disc.Position = UDim2.new(0, math.floor(rowH * 0.62), 0.5, 0)
			t.disc.Size = UDim2.fromOffset(math.floor(rowH * 0.62), math.floor(rowH * 0.62))
			t.label.Position = UDim2.fromOffset(math.floor(rowH * 1.18), 0)
			t.label.Size = UDim2.new(1, -math.floor(rowH * 1.18), 1, 0)
			t.label.TextSize = math.floor(rowH * 0.46)
		end
		local wide = mf.AbsoluteSize.X - inset
		local small = S.panel and S.panel.page.Visible and wide > 0 -- the inventory: two panels of their own, no big sheet behind them
		if small then
			set(S.panel.page, { Size = UDim2.fromOffset(wide, h) })
			S.panel.place(wide, h)
		end
		if small or inset > 0 or changed[pages] then
			set(pages, { Position = UDim2.fromOffset(inset, 0), Size = small and UDim2.new() or UDim2.new(1, -inset, 1, 0) })
		end
		if small or changed[mf] then
			set(mf, { Active = not small }) -- the empty part of the window must not take clicks
		end
		set(mf:FindFirstChild('BoxShadow'), { Position = UDim2.fromOffset(inset, 0), Size = UDim2.new(1, -inset, 1, 0), Visible = not small })
		spine.Position, spine.Size = UDim2.fromOffset(edge, 0), small and UDim2.fromOffset(2, S.panel.high) or UDim2.new(0, 2, 1, 0)
		pointer.Size = UDim2.fromOffset(tip, tip * 2)
		paint()
	end

	local paintSoon, placeSoon = later(paint), later(place)
	local tick
	for _, t in ipairs(rows) do
		on(t.page:GetPropertyChangedSignal('Visible'), paintSoon)
		on(t.button.MouseEnter, function()
			t.over = true
			paint()
		end)
		on(t.button.MouseLeave, function()
			t.over = false
			paint()
		end)
	end
	for _, g in ipairs(groups) do -- pointing at a circle is enough; a tap does it on a phone
		on(g.button.MouseEnter, function()
			g.over = true
			show(g)
			paint()
		end)
		on(g.button.MouseLeave, function()
			g.over = false
			paint()
		end)
		on(g.button.Activated, function()
			if tick then
				tick:Play()
			end
			show(g)
		end)
	end
	if shop then
		on(shop:GetPropertyChangedSignal('Visible'), placeSoon)
	end
	on(mf:GetPropertyChangedSignal('AbsoluteSize'), placeSoon)
	on(pui:GetPropertyChangedSignal('AbsoluteSize'), placeSoon)

	-- the sounds: the game plays one click for open and close, so that one goes silent and ours play instead
	local ui = game:GetService('ReplicatedStorage'):FindFirstChild('CardinalClient')
	for _, name in ipairs({ 'MainModule', 'Services', 'Graphics', 'Sounds', 'UI', 'Menu Toggle' }) do
		ui = ui and ui:FindFirstChild(name)
	end
	local openSound, closeSound
	if ui and ui:IsA('Sound') then
		S.click = { ui, ui.Volume }
		ui.Volume = 0
		S.swaps = {} -- the game's own clicks get another sound, so they still play exactly when they did
		for name, id in pairs({ ['Item Select'] = { ITEM_SOUND, 0.5 }, Doubleclick = { OPTION_SOUND, 0.25 } }) do
			local click = ui.Parent:FindFirstChild(name)
			if click and click:IsA('Sound') then
				S.swaps[click] = { click.SoundId, click.Volume }
				click.SoundId, click.Volume = 'rbxassetid://' .. id[1], id[2] -- louder recordings than the game's
			end
		end
		local function sound(id, loud)
			return add('Sound', game:GetService('SoundService'), { SoundId = 'rbxassetid://' .. id, Volume = loud or 0.6, SoundGroup = ui.SoundGroup })
		end
		openSound, closeSound, tick = sound(OPEN_SOUND), sound(CLOSE_SOUND), sound(OPTION_SOUND, 0.25)
	end
	local unfold = sheets(mf, panel, function()
		return inset
	end)
	local function clear(back) -- the hit counter sits where the circles are: away while the menu is open
		local hits = type(G.SB2HitCounter) == 'table' and G.SB2HitCounter.gui
		if typeof(hits) == 'Instance' then
			hits.Enabled = back == true or not mf.Visible
		end
	end
	S.clear = clear
	-- the menu opens like in the show: the circles fall into place one after the other, then the rows of the lit one grow out of it
	local function dropIn()
		local all = {}
		for i, g in ipairs(groups) do
			all[i] = { g.button, UDim2.fromOffset(left0, ctop + (i - 1) * cpitch) }
		end
		all[#all + 1] = { close, UDim2.fromOffset(left0, ctop + #groups * cpitch) }
		for i, it in ipairs(all) do
			it[1].Position = it[2] - UDim2.fromOffset(0, (i - 0.4) * cpitch) -- from the top
			TS:Create(it[1], TweenInfo.new(0.22 + i * 0.05, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), { Position = it[2] }):Play()
		end
		for i, t in ipairs(shown and shown.rows or {}) do
			t.bar.ClipsDescendants = true
			t.bar.Size = UDim2.fromScale(0, 1)
			TS:Create(t.bar, TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0, false, 0.16 + i * 0.05), { Size = UDim2.fromScale(1, 1) }):Play()
		end
	end
	on(mf:GetPropertyChangedSignal('Visible'), function()
		for _, t in ipairs(rows) do
			t.over = false
		end
		for _, g in ipairs(groups) do
			g.over = false
		end
		local play = mf.Visible and openSound or not mf.Visible and closeSound
		if play then
			play:Play()
		end
		clear()
		if mf.Visible then
			opened, shown = nil, nil
			enforce()
			place()
			placeSoon()
			local small = S.panel and S.panel.page.Visible
			if not small then -- no big sheet there to unfold
				unfold()
			end
			task.defer(function() -- after everything has its place
				if S.on and mf.Visible and made[1] then
					dropIn()
					if small and S.panel then
						S.panel.open(0.3)
					end
				end
			end)
		end
	end)
	S.place = placeSoon
	place()
	paint()
	clear()
end

-- the items as SAO does it: a small panel with short rows, a plain round symbol for the kind of item and its name. The amount is the only extra. Only the few dozen slots the fast list has on screen
-- get one, the first time they come by, so this needs InventoryLagFix. The slot keeps its own button.
local HIDE = { 'Level', 'Count', 'Upgrades', 'Favorited', 'Lock' } -- shown in the row instead; moved, as the game changes their Visible
local AWAY = UDim2.fromOffset(-9999, 0)
local ROW, WIDE = 27, 250 -- a row, the panel (smaller on a small screen)
local KINDS = { Weapon = 10734975486, Clothing = 10734952036, Accessory = 10709818626 } -- sword, shirt, crown; anything else a bag
local BAG = 10709769841
local function itemRows(mf)
	local page = mf.TabFrames:FindFirstChild('InventoryFrame')
	local box = page and page:FindFirstChild('Inventory')
	local list = box and box:FindFirstChild('List')
	local grid = list and list:FindFirstChildOfClass('UIGridLayout')
	if not (grid and list:IsA('ScrollingFrame') and type(G.SB2InvFixVirtStats) == 'function') then
		return
	end
	local options = page:FindFirstChild('ItemOptionsFrame')
	local recs, face = {}, Font.new('rbxasset://fonts/families/Zekton.json', Enum.FontWeight.Bold, Enum.FontStyle.Italic)
	local INK, DISC = Color3.fromHex('1d2220'), Color3.fromHex('4b4a4a')
	local items = game:GetService('ReplicatedStorage'):FindFirstChild('Database')
	items = items and items:FindFirstChild('Items')
	local function piece(class, parent, props) -- not in `made`: there can be many and they go with their slot
		local o = Instance.new(class)
		o.Name = 'SB2Sao'
		for k, v in pairs(props) do
			o[k] = v
		end
		o.Parent = parent
		return o
	end
	local function paint(rec)
		local lit = rec.over
		rec.bar.BackgroundColor3 = lit and AMBER or WHITE
		rec.fade.Enabled = not lit
		rec.name.TextColor3 = lit and WHITE or INK
		rec.count.TextColor3 = lit and WHITE or INK
		rec.disc.BackgroundColor3 = lit and WHITE or rec.worn and AMBER or DISC
		rec.icon.ImageColor3 = lit and AMBER or WHITE
	end
	local function fill(rec)
		local b, f = rec.button, rec.frame
		local up, worn = f.Upgrades:FindFirstChild('Upgrade'), f:FindFirstChild('IconBackground')
		local stack, count = tostring(b:GetAttribute('Stack') or ''), f.Count.Text
		local plus = up and up.Visible and up.Text or ''
		local on2 = worn ~= nil and worn.Visible
		local key = table.concat({ stack, count, plus, tostring(on2) }, '|')
		if key == rec.key then
			return
		end
		rec.key = key
		local name = stack:match('^(.-)#') or stack
		local item = items and (items:FindFirstChild(name) or items:FindFirstChild((name:gsub(' %+%d+$', ''))))
		local kind = item and item:FindFirstChild('Type')
		rec.icon.Image = 'rbxassetid://' .. (kind and KINDS[kind.Value] or BAG)
		if plus ~= '' and name:sub(-#plus) ~= plus then
			name ..= ' ' .. plus
		end
		rec.name.Text = name
		rec.count.Text = count ~= '' and 'x' .. count or ''
		rec.name.Size = UDim2.new(1, -ROW - 12 - (count ~= '' and 40 or 6), 1, 0)
		rec.worn = on2 -- wearing it: the symbol is orange
		paint(rec)
	end
	local function dress(b)
		local f = b:IsA('GuiButton') and b:FindFirstChild('Frame')
		if not f or not (f:FindFirstChild('Level') and f:FindFirstChild('Count') and f:FindFirstChild('Upgrades') and f:FindFirstChild('Favorited') and f:FindFirstChild('Lock')) then
			return
		end
		local rec = recs[b]
		if not rec then
			rec = { button = b, frame = f, was = { [f] = f.Position }, over = false }
			recs[b] = rec
			f.Position = UDim2.new(0, 16, 0.5, 0) -- the game's tile stays, tiny, behind our symbol
			rec.cap = piece('UISizeConstraint', f, { MaxSize = Vector2.new(8, 8) })
			for _, name in ipairs(HIDE) do
				local o = f[name]
				rec.was[o] = o.Position
				o.Position = AWAY
			end
			local shade = f:FindFirstChild('BoxShadow')
			if shade then
				rec.was[shade] = shade.Position
				shade.Position = AWAY
			end
			rec.bar = piece('Frame', b, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = WHITE, BorderSizePixel = 0, ZIndex = 1 })
			rec.fade = piece('UIGradient', rec.bar, { Color = ColorSequence.new(Color3.fromHex('e6e5e1')) })
			rec.disc = piece('Frame', b, {
				AnchorPoint = MIDDLE, Position = UDim2.new(0, 16, 0.5, 0), Size = UDim2.fromOffset(ROW - 7, ROW - 7), BackgroundColor3 = DISC, BorderSizePixel = 0, ZIndex = 8,
			})
			piece('UICorner', rec.disc, { CornerRadius = ROUND })
			rec.icon = piece('ImageLabel', rec.disc, { AnchorPoint = MIDDLE, Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.62, 0.62), BackgroundTransparency = 1, ZIndex = 9 })
			rec.name = piece('TextLabel', rec.bar, {
				Position = UDim2.fromOffset(ROW + 8, 0), Size = UDim2.new(1, -ROW - 14, 1, 0), BackgroundTransparency = 1, FontFace = face, TextSize = 14,
				Text = '', ZIndex = 2, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd,
			})
			rec.count = piece('TextLabel', rec.bar, {
				AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -8, 0, 0), Size = UDim2.new(0, 34, 1, 0), BackgroundTransparency = 1, FontFace = face,
				TextSize = 12, Text = '', ZIndex = 2, TextXAlignment = Enum.TextXAlignment.Right,
			})
			rec.conns = {
				b.MouseEnter:Connect(function()
					rec.over = true
					paint(rec)
				end),
				b.MouseLeave:Connect(function()
					rec.over = false
					paint(rec)
				end),
				b.MouseButton1Up:Connect(function() -- comes just before the click: the game opens an item only while no other is open
					if options and options.Visible then
						options.Visible = false
					end
				end),
				b.Destroying:Connect(function()
					recs[b] = nil
				end),
			}
			paint(rec)
		elseif rec.over then -- scrolled away under the mouse
			rec.over = false
			paint(rec)
		end
		fill(rec)
	end
	local function nudge() -- any change of the canvas makes the fast list measure again
		list.CanvasSize = UDim2.fromOffset(0, list.CanvasSize.Y.Offset + 1)
	end
	local function measure()
		local scale = grid.CellSize.X.Offset > 0 and grid.AbsoluteCellSize.X > 0 and grid.AbsoluteCellSize.X / grid.CellSize.X.Offset or 1
		local wide = list.AbsoluteWindowSize.X / scale
		if wide < 60 then
			return
		end
		local cell = UDim2.fromOffset(math.floor(wide - 4), ROW)
		if grid.CellSize ~= cell then
			set(grid, { CellSize = cell, CellPadding = UDim2.fromOffset(5, 1), HorizontalAlignment = Enum.HorizontalAlignment.Left })
			nudge()
		end
	end
	flag(list)
	flag(box)
	set(box, { BackgroundTransparency = 1, Active = true, ZIndex = 4 }) -- in front, so the other panel can come out from behind it
	set(list, { BackgroundColor3 = Color3.fromHex('2e3133'), BackgroundTransparency = 0.1, Position = UDim2.new(), ClipsDescendants = true }) -- what shows between the rows
	local person = page:FindFirstChild('CharacterFrame')
	if person then -- it stands alone now, so not that see-through, and without the shadow it threw on the list
		add('Frame', person, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = color('panel', 'f4f4f4'), BackgroundTransparency = 0.12, BorderSizePixel = 0, ZIndex = 1, Active = true })
		set(person:FindFirstChild('Fade'), { Visible = false })
	end
	-- an item's card: no grey sheet behind it, close to the list, and in the character's place instead of on top of it
	local card, purse = page:FindFirstChild('ItemOptionsFrame'), page:FindFirstChild('CurrencyFrame')
	if card then
		add('UIGradient', card, { Transparency = NumberSequence.new(1) }) -- only the frame's own colour, nothing in it
		set(card, { Active = false })
		local sheet = card:FindFirstChild('Options')
		if sheet then -- nothing white behind it any more, so more solid itself
			add('Frame', sheet, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = color('panel', 'f4f4f4'), BackgroundTransparency = 0.12, BorderSizePixel = 0, ZIndex = 5 })
		end
		on(card:GetPropertyChangedSignal('Visible'), function()
			if person and not (purse and purse.Visible) then
				person.Visible = not card.Visible
			end
		end)
	end
	if card and card.Visible and person and not (purse and purse.Visible) then
		person.Visible = false
	end
	local bar = mf:FindFirstChild('ItemSorting') -- the kinds go, the search sits right under the list; the bar itself stays, 'Delete items' hangs on it
	local search = bar and bar:FindFirstChild('SearchFrame')
	set(bar and bar:FindFirstChild('Buttons'), { Visible = false })
	S.panel = {
		page = page, high = 0,
		place = function(wide, h)
			S.panel.high = h
			WIDE = math.clamp(math.floor(wide * 0.3), 150, 250)
			set(box, { Position = UDim2.new(), Size = UDim2.fromOffset(WIDE, h) })
			set(list, { Size = UDim2.fromOffset(WIDE, h) }) -- not a share of its panel: that one unfolds, and the rows must not be laid out again for it
			if search then
				local x, y, high = bar.Position.X, bar.Position.Y, math.clamp(math.floor(h * 0.065), 20, 30)
				local full = mf.AbsoluteSize.X
				set(search, {
					AnchorPoint = Vector2.zero, Size = UDim2.fromOffset(WIDE, high),
					Position = UDim2.fromOffset(full - wide - math.floor(x.Scale * full + x.Offset + 0.5), h + 4 - math.floor(y.Scale * h + y.Offset + 0.5)),
				})
			end
			if card then
				set(card, { Position = UDim2.fromOffset(WIDE - 18, 0) })
			end
			for _, name in ipairs({ 'CharacterFrame', 'CurrencyFrame' }) do
				set(page:FindFirstChild(name), { Position = UDim2.fromOffset(WIDE, 0) })
			end
		end,
		open = function(wait) -- the list unfolds downwards, then the character slides out from behind it
			box.Size = UDim2.fromOffset(WIDE, 0)
			TS:Create(box, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0, false, wait), { Size = UDim2.fromOffset(WIDE, S.panel.high) }):Play()
			if person and not (card and card.Visible) and not (purse and purse.Visible) then
				person.Position = UDim2.new()
				person.Visible = false
				task.delay(wait + 0.14, function()
					person.Visible = not (card and card.Visible)
				end)
				TS:Create(person, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0, false, wait + 0.14), { Position = UDim2.fromOffset(WIDE, 0) }):Play()
			end
		end,
	}
	on(page:GetPropertyChangedSignal('Visible'), function()
		S.place()
		if page.Visible and mf.Visible then
			S.panel.open(0)
		end
	end)
	S.place()
	S.undress = function()
		if person and not (purse and purse.Visible) then
			person.Visible = true
		end
		for _, rec in pairs(recs) do
			for _, c in ipairs(rec.conns or {}) do
				c:Disconnect()
			end
			pcall(function()
				for o, position in pairs(rec.was) do
					o.Position = position
				end
				rec.cap:Destroy()
				rec.bar:Destroy()
				rec.disc:Destroy()
			end)
		end
		table.clear(recs)
		task.defer(pcall, nudge) -- after the grid has its own size back
	end
	on(list.ChildAdded, dress)
	on(list:GetPropertyChangedSignal('AbsoluteWindowSize'), later(measure))
	measure()
	for _, b in ipairs(list:GetChildren()) do
		dress(b)
	end
	local my = S.token
	task.spawn(function() -- amounts, locks and favorites change without a signal of their own
		while S.on and S.token == my and S.undress and list.Parent do
			if mf.Visible and page.Visible then
				local ok, err = pcall(function()
					for _, b in ipairs(list:GetChildren()) do
						if recs[b] then
							fill(recs[b])
						elseif b:IsA('GuiButton') then
							dress(b)
						end
					end
				end)
				if not ok then
					giveUp(err)
					return
				end
			end
			task.wait(0.4)
		end
	end)
end

-- a button of the game: its own words and colour go see-through and ours are drawn on top. It still takes the clicks.
local function button(b, paint, isCross, flat, face)
	if not b then
		return
	end
	flag(b)
	set(b, { BackgroundTransparency = 1, TextTransparency = 1 })
	for _, name in ipairs({ 'Shadow', 'Bar' }) do
		set(b:FindFirstChild(name), { Visible = false })
	end
	local words
	if flat then
		local plate = add('Frame', b, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = paint, BorderSizePixel = 0, ZIndex = 8 })
		local corner = b:FindFirstChildOfClass('UICorner')
		if corner then
			add('UICorner', plate, { CornerRadius = corner.CornerRadius })
		end
		words = add('TextLabel', plate, {
			AnchorPoint = MIDDLE, Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, -8, 1, -2), BackgroundTransparency = 1,
			TextColor3 = WHITE, FontFace = face, TextScaled = true, ZIndex = 9,
		})
		add('UITextSizeConstraint', words, { MaxTextSize = 15, MinTextSize = 6 })
	else
		local row = add('Frame', b, { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 8 })
		add('UIListLayout', row, {
			FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center,
			VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder,
		})
		local disc = add('Frame', row, { -- a little higher than the button, about the whole band
			SizeConstraint = Enum.SizeConstraint.RelativeYY, Size = UDim2.fromScale(1.2, 1.2), BackgroundColor3 = paint, BorderSizePixel = 0, ZIndex = 8,
			LayoutOrder = 1,
		})
		add('UICorner', disc, { CornerRadius = ROUND })
		if isCross then
			cross(disc, 0.54, 0.11, WHITE, 9)
		else
			local ring = add('Frame', disc, {
				AnchorPoint = MIDDLE, Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.44, 0.44), BackgroundTransparency = 1, ZIndex = 9,
			})
			add('UICorner', ring, { CornerRadius = ROUND })
			add('UIStroke', ring, { Color = WHITE, Thickness = 2.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
		end
		words = add('TextLabel', row, {
			Size = UDim2.fromScale(0, 1), AutomaticSize = Enum.AutomaticSize.X, BackgroundTransparency = 1, TextColor3 = color('text', '5a5a5a'),
			FontFace = face, TextSize = 14, ZIndex = 9, LayoutOrder = 2,
		})
	end
	local function copy() -- the game changes the words: Confirm, Attempt Upgrade, Accept Trade...
		words.Text = b.Text
	end
	on(b:GetPropertyChangedSignal('Text'), copy)
	copy()
end

-- a soft shadow like the main menu's, 10 pixels wide
local function shadow(f, source)
	if not source then
		return
	end
	local w = 10
	local at = {
		TopLeft = { UDim2.fromOffset(-w, -w), UDim2.fromOffset(w, w) }, TopRight = { UDim2.new(1, 0, 0, -w), UDim2.fromOffset(w, w) },
		BottomLeft = { UDim2.new(0, -w, 1, 0), UDim2.fromOffset(w, w) }, BottomRight = { UDim2.fromScale(1, 1), UDim2.fromOffset(w, w) },
		Left = { UDim2.fromOffset(-w, 0), UDim2.new(0, w, 1, 0) }, Right = { UDim2.fromScale(1, 0), UDim2.new(0, w, 1, 0) },
		Top = { UDim2.fromOffset(0, -w), UDim2.new(1, 0, 0, w) }, Bottom = { UDim2.fromScale(0, 1), UDim2.new(1, 0, 0, w) },
	}
	local box = add('Frame', f, { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 1 })
	for name, place in pairs(at) do
		local from = source:FindFirstChild(name)
		if from and from:IsA('ImageLabel') then
			local p = add('ImageLabel', box, {
				Position = place[1], Size = place[2], BackgroundTransparency = 1, Image = from.Image, ImageRectOffset = from.ImageRectOffset,
				ImageRectSize = from.ImageRectSize, ImageColor3 = Color3.new(), ImageTransparency = 0.6, ZIndex = 1,
			})
			p.ScaleType, p.SliceCenter = from.ScaleType, from.SliceCenter
		end
	end
end

local LINES = {
	Top = true, Bottom = true, UnderLine = true, TitleFade = true, FadeLeft = true, FadeRight = true, NameFade = true, BottomFade = true, Middle = true,
}
local function dialog(win, f, flat, source)
	local face = font()
	local under, foot -- the game's line below the title and the one above the buttons: they say how high the bands are
	for _, o in ipairs(f:GetChildren()) do
		if LINES[o.Name] and o:IsA('GuiObject') then
			if o.Name == 'UnderLine' then
				under = o
			elseif o.Name == 'Bottom' then
				local y = o.Position.Y
				local height = y.Scale * 400 + y.Offset
				if height < 390 and (not foot or height < foot.Position.Y.Scale * 400 + foot.Position.Y.Offset) then
					foot = o
				end
			end
			set(o, { Visible = false })
		end
	end
	local options = f:FindFirstChild('Options')
	if options then
		for _, o in ipairs(options:GetChildren()) do -- CraftLook hides these itself, with Visible
			if LINES[o.Name] and o:IsA('GuiObject') then
				set(o, { Size = UDim2.new() })
			end
		end
	end
	local function band(line, top)
		if not line then
			return
		end
		local strip = add('Frame', f, { BackgroundColor3 = WHITE, BorderSizePixel = 0, ZIndex = 2 })
		local hair = add('Frame', f, { Size = UDim2.new(1, 0, 0, 1), BackgroundColor3 = LINE, BorderSizePixel = 0, ZIndex = 3 })
		local function fit() -- CraftLook moves the lines
			local y = line.Position.Y
			if top then
				strip.Size = UDim2.new(1, 0, y.Scale, y.Offset)
			else
				strip.Position, strip.Size = UDim2.new(0, 0, y.Scale, y.Offset), UDim2.new(1, 0, 1 - y.Scale, -y.Offset)
			end
			hair.Position = UDim2.new(0, 0, y.Scale, y.Offset)
		end
		on(line:GetPropertyChangedSignal('Position'), fit)
		fit()
	end
	band(under, true)
	band(foot, false)
	if flat then -- trade: a line under the two names and one between the offers
		add('Frame', f, { Position = UDim2.fromOffset(0, 54), Size = UDim2.new(1, 0, 0, 1), BackgroundColor3 = LINE, BorderSizePixel = 0, ZIndex = 3 })
		add('Frame', f, { Position = UDim2.new(0.5, 0, 0, 27), Size = UDim2.new(0, 1, 1, -55), BackgroundColor3 = LINE, BorderSizePixel = 0, ZIndex = 4 })
	end
	shadow(f, source)
	local blue, red, orange = color('confirm', '4a90e2'), color('cancel', 'd9435a'), color('accent', 'f3af12')
	button(f:FindFirstChild('Confirm'), blue, false, flat, face)
	button(f:FindFirstChild('Accept'), blue, false, flat, face)
	button(f:FindFirstChild('Cancel'), red, true, flat, face)
	button(f:FindFirstChild('Previous'), orange, false, true, face) -- the Forge's pages
	button(f:FindFirstChild('Next'), orange, false, true, face)
	local unfold = sheets(f, color('panel', 'f4f4f4'))
	on(win:GetPropertyChangedSignal('Visible'), function()
		if win.Visible then
			enforce()
			unfold()
		end
	end)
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
		local done
		while S.on and S.token == my do
			local ui = PG:FindFirstChild('CardinalUI') -- not before the game's own loading screen is over
			local pui = ui and ui.Enabled and ui:FindFirstChild('PlayerUI')
			local mf = pui and pui:FindFirstChild('MainFrame')
			local tabs, pages = mf and mf:FindFirstChild('Tabs'), mf and mf:FindFirstChild('TabFrames')
			if mf and mf ~= done and tabs and pages and mf:FindFirstChild('Close') and tabs:FindFirstChild('Settings') and pages:FindFirstChild('Settings') then
				undo() -- a new copy of the menu: start over
				done = mf
				local ok, err = pcall(function()
					mainMenu(pui, mf)
					if G.SB2SaoRows ~= false then
						itemRows(mf)
					end
					for _, d in ipairs(DIALOGS) do
						local win = pui:FindFirstChild(d[1])
						local f = win and win:FindFirstChild(d[2])
						if f then
							dialog(win, f, d[3] == true, mf:FindFirstChild('BoxShadow'))
						end
					end
				end)
				if not ok then
					giveUp(err)
					return
				end
				if not (S.on and S.token == my) then
					return
				end
				S.ready = true
			end
			task.wait(2)
		end
	end)
end

function S.refresh() -- after MenuTheme's colours changed
	if S.on then
		S.set(false)
		S.set(true)
	end
end

function S.setRows(want) -- items as rows (true) or as the game's tiles
	G.SB2SaoRows = want ~= false
	S.refresh()
end

print('[SaoMenu] loaded ' .. VERSION)
