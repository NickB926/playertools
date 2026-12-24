-- TradeLook.lua: a cleaner trade window, in the style of the new game menu (MenuLook.lua).
-- Your items sit five to a row. Each offer is a tidy list: picture, name, rarity, how many. The newest is on top.
-- It also says whether each side has confirmed or accepted, and warns when the other player takes something out.
-- Every button is still the game's own. An offer row is only redrawn when it changes: the game threw away and
-- rebuilt both lists on every click.
local VERSION = 'trade-look-v7-count'
local G = getgenv()
if type(G.SB2TradeLook) == 'table' and type(G.SB2TradeLook.set) == 'function' then
	pcall(G.SB2TradeLook.set, false)
end
local RS = game:GetService('ReplicatedStorage')
local TS = game:GetService('TweenService')
local LP = game:GetService('Players').LocalPlayer
local PG = LP:WaitForChild('PlayerGui')
local S = { version = VERSION, on = false }
G.SB2TradeLook = S

local rgb = Color3.fromRGB
local BACK, CARD, LINE = rgb(20, 20, 24), rgb(0, 0, 0), rgb(58, 58, 68)
local TEXT, MUTED, GOLD, GREEN, RED = rgb(255, 255, 255), rgb(185, 186, 196), rgb(217, 166, 55), rgb(93, 202, 165), rgb(226, 92, 92)
local TITLE = rgb(243, 207, 122)
local FONT, BOLD = Font.fromEnum(Enum.Font.Gotham), Font.fromEnum(Enum.Font.GothamMedium)
local ROW, SPACE = 60, 6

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
local function new(class, parent, props)
	local o = Instance.new(class)
	o.Name = 'SB2Look'
	for k, v in pairs(props) do
		o[k] = v
	end
	o.Parent = parent
	return o
end
local function add(class, parent, props)
	local o = new(class, parent, props)
	made[#made + 1] = o
	return o
end
local function hide(parent, names)
	for _, o in ipairs(parent:GetChildren()) do
		if names[o.Name] and o:IsA('GuiObject') then
			set(o, { Visible = false })
		end
	end
end

local Trade, Inv, Slot, Theme, env, original, frame
local sides = {}
local notice, noticeAt, cover, amount = nil, 0, nil, nil

local function current()
	local t = debug.getupvalue(Trade.OnTradeChanged, 1)
	return type(t) == 'table' and type(t.RequesterItems) == 'table' and t or nil
end

-- copies that are exactly alike share a row
local function keyOf(item)
	local up, skin, n = item:FindFirstChild('Upgrade'), item:FindFirstChild('Skin'), item:FindFirstChild('Count')
	return table.concat({
		item.Name, tostring(up and up.Value), tostring(skin and skin.Value), tostring(item:GetAttribute('Dye')),
		tostring(item:GetAttribute('BlessingID')), tostring(item:GetAttribute('BlessingPotential')),
		tostring(item:GetAttribute('Special')), n and 'stack' or '',
	}, '|')
end

-- what is on its way in and out of your offer (TradeQueue.lua)
local function queue()
	local q = G.SB2TradeQueue
	return type(q) == 'table' and q.on and q.ready and type(q.pending) == 'table' and q or nil
end

-- the "How many" box: used for one click, then empty again, so the next click is never 400 by accident
function S.takeAmount()
	local n = amount and tonumber((amount.Text:gsub('%D', '')))
	if amount then
		amount.Text = ''
	end
	return n and n >= 1 and math.min(n, 400) or 1
end

local function makeRow(side, item)
	local d = Inv.GetItemData(item)
	local color = Theme.rarityColors[d.rarity] or TEXT
	if d.rarity == 'Burst' then
		color = Theme.rarityBorderColors.Burst -- its own colour is almost black
	end
	local f = new('Frame', nil, {
		Name = 'SB2Row', Size = UDim2.new(1, -6, 0, ROW), BackgroundColor3 = CARD, BackgroundTransparency = 0.15, BorderSizePixel = 0,
		ZIndex = 4,
	})
	new('UICorner', f, { CornerRadius = UDim.new(0, 6) })
	local stroke = new('UIStroke', f, { Color = LINE, Thickness = 1 })
	local slot = side.template.ItemSlot:Clone()
	slot.SizeConstraint = Enum.SizeConstraint.RelativeXY
	slot.AnchorPoint = Vector2.new(0, 0.5)
	slot.Position = UDim2.new(0, 6, 0.5, 0)
	slot.Size = UDim2.fromOffset(ROW - 12, ROW - 12)
	Slot.Set(slot, d)
	for _, n in ipairs({ 'Level', 'Count', 'BoxShadow', 'IconBackground' }) do
		local o = slot:FindFirstChild(n)
		if o then
			o.Visible = false
		end
	end
	slot.ZIndex += 5
	for _, o in ipairs(slot:GetDescendants()) do
		if o:IsA('GuiObject') then
			o.ZIndex += 5
		end
	end
	slot.Parent = f
	local x = ROW + 2
	new('TextLabel', f, {
		Name = 'ItemName', Position = UDim2.fromOffset(x, 5), Size = UDim2.new(1, -x - 28, 0, 32), BackgroundTransparency = 1,
		Text = d.name, TextColor3 = TEXT, FontFace = BOLD, TextSize = 13, TextWrapped = true, ZIndex = 5,
		TextTruncate = Enum.TextTruncate.AtEnd, TextXAlignment = Enum.TextXAlignment.Left,
	})
	new('TextLabel', f, {
		Name = 'Rarity', Position = UDim2.new(0, x, 1, -21), Size = UDim2.new(1, -x - 44, 0, 14), BackgroundTransparency = 1,
		Text = d.skin and 'Aura: ' .. d.skin.Name or ('%s%s'):format(d.rarity or '', (d.level or 0) > 0 and '  Lv. ' .. d.level or ''),
		TextColor3 = d.skin and TITLE or color, FontFace = FONT, TextSize = 12, ZIndex = 5,
		TextTruncate = Enum.TextTruncate.AtEnd, TextXAlignment = Enum.TextXAlignment.Left,
	})
	local many = new('TextLabel', f, {
		Name = 'Many', AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -8, 1, -6), Size = UDim2.fromOffset(40, 16),
		BackgroundTransparency = 1, Text = '', TextColor3 = GOLD, FontFace = BOLD, TextSize = 14, ZIndex = 5,
		TextXAlignment = Enum.TextXAlignment.Right,
	})
	local row = { frame = f, stroke = stroke, many = many, name = d.name, n = 0, items = {} }
	if side.mine then
		local b = new('TextButton', f, {
			Name = 'Cancel', AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -5, 0, 5), Size = UDim2.fromOffset(20, 20),
			BackgroundColor3 = LINE, BackgroundTransparency = 0.4, BorderSizePixel = 0, Text = 'X', TextColor3 = MUTED, FontFace = BOLD,
			TextSize = 11, AutoButtonColor = false, ZIndex = 10,
		})
		new('UICorner', b, { CornerRadius = UDim.new(0, 5) })
		b.MouseEnter:Connect(function()
			b.BackgroundColor3, b.TextColor3 = RED, TEXT
		end)
		b.MouseLeave:Connect(function()
			b.BackgroundColor3, b.TextColor3 = LINE, MUTED
		end)
		b.MouseButton1Click:Connect(function()
			local q = G.SB2TradeQueue
			if queue() then
				q.remove(row.items, S.takeAmount())
			else
				Trade.RemoveItem(row.items[#row.items])
			end
		end)
		b.MouseButton2Click:Connect(function() -- right click: all of them
			local q = queue()
			if q then
				q.remove(row.items, #row.items)
			end
		end)
	end
	return row
end

local function flash(row, color)
	row.stroke.Color, row.stroke.Thickness = color, 2
	TS:Create(row.stroke, TweenInfo.new(1.6, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Color = LINE, Thickness = 1 }):Play()
end

local function footer()
	if not notice then
		return
	end
	local q = queue()
	local waiting = q and q.waiting or 0
	if S.warning and os.clock() - noticeAt < 8 then
		notice.Text, notice.TextColor3 = S.warning, RED
	elseif q and q.stopped and os.clock() - q.stopped < 6 then
		notice.Text, notice.TextColor3 = 'The game is not answering, try again', RED
	else
		notice.Text = ''
	end
	-- no confirming a half finished offer
	cover.Visible = waiting > 0 and (frame.Confirm.Visible or frame.Accept.Visible)
	cover.Text = waiting .. ' to go...'
end

local function drawSide(side, items, coins, fresh)
	local groups, order, total = {}, {}, #items
	local q = side.mine and not fresh and queue()
	if q then
		q.sync()
	end
	if q and next(q.pending) ~= nil then -- your clicks show at once: what the offer will be when all of it has arrived
		local out, less, coming = {}, {}, {}
		for item, n in pairs(q.pending) do
			if n < 0 then
				less[item] = -n
			else
				coming[#coming + 1] = item
			end
		end
		for _, e in ipairs(items) do
			if (less[e.item] or 0) > 0 then
				less[e.item] -= 1
			else
				out[#out + 1] = e
			end
		end
		table.sort(coming, function(a, b)
			return (q.clickedAt[a] or 0) < (q.clickedAt[b] or 0)
		end)
		for _, item in ipairs(coming) do
			for _ = 1, q.pending[item] do
				out[#out + 1] = { item = item, new = true }
			end
		end
		items = out
	end
	local keys = {} -- 400 crystals are one item
	for i, e in ipairs(items) do
		local k = keys[e.item] or keyOf(e.item)
		keys[e.item] = k
		local gr = groups[k]
		if not gr then
			gr = { items = {} }
			groups[k] = gr
			order[#order + 1] = gr
		end
		gr.items[#gr.items + 1] = e.item
		gr.last = i
		gr.coming = (gr.coming or 0) + (e.new and 1 or 0)
	end
	local gone
	for k, row in pairs(side.rows) do
		local gr = groups[k]
		if row.n > (gr and #gr.items or 0) then
			gone = gone or { row.name, row.n - (gr and #gr.items or 0), 0 }
			gone[3] += 1
		end
		if not gr then
			row.frame:Destroy()
			side.rows[k] = nil
		end
	end
	for _, o in ipairs(side.list:GetChildren()) do -- rows the game drew before we took over
		if o:IsA('Frame') and o.Name ~= 'SB2Row' then
			o:Destroy()
		end
	end
	local rows = 0
	for k, gr in pairs(groups) do
		rows += 1
		local row, n = side.rows[k], #gr.items
		if not row then
			row = makeRow(side, gr.items[1])
			side.rows[k] = row
		end
		row.items = gr.items
		if row.n ~= n then
			row.many.Text = n > 1 and 'x' .. n or ''
			if not fresh then
				flash(row, n > row.n and GREEN or RED)
			end
			row.n = n
		end
		local coming = gr.coming or 0
		if row.coming ~= coming then
			row.coming = coming
			row.many.TextColor3 = coming > 0 and MUTED or GOLD -- grey until all of them have arrived
		end
		row.frame.LayoutOrder = -gr.last
		if row.frame.Parent ~= side.list then
			row.frame.Parent = side.list
		end
	end
	local canvas = UDim2.fromOffset(0, rows * (ROW + SPACE) + 4)
	if side.list.CanvasSize ~= canvas then
		side.list.CanvasSize = canvas
	end
	if not side.mine and not fresh then
		local less = coins < (side.coins or 0)
		if gone or less then
			local what = gone and (gone[3] > 1 and 'several items' or gone[1] .. (gone[2] > 1 and ' x' .. gone[2] or '')) or 'Vel'
			S.warning, noticeAt = 'Taken out: ' .. what, os.clock()
			task.delay(8.1, footer)
		end
	end
	side.coins = coins
	if side.mine then -- counts your clicks at once; the game's own label under it keeps the arrived number
		side.title.Text = #items > 0 and 'Your Offer [' .. #items .. ']' or 'Your Offer'
	end
	return total
end

local function chip(side, confirmed, accepted)
	local text = accepted and 'Accepted' or confirmed and 'Confirmed' or 'Choosing'
	side.chip.Text = text
	side.chip.TextColor3 = accepted and rgb(8, 45, 34) or confirmed and rgb(43, 31, 5) or MUTED
	side.chip.BackgroundColor3 = accepted and GREEN or confirmed and GOLD or LINE
end

local shownTrade
local function draw()
	local t = current()
	if not t then
		return
	end
	local fresh = shownTrade ~= t.TradeUID
	shownTrade = t.TradeUID
	if fresh then
		S.warning = nil
	end
	local iAsked = t.Requester == LP
	local me, them = iAsked and 'Requester' or 'Partner', iAsked and 'Partner' or 'Requester'
	local a = drawSide(sides[1], t[me .. 'Items'], t[me .. 'Currency'], fresh)
	local b = drawSide(sides[2], t[them .. 'Items'], t[them .. 'Currency'], fresh)
	-- same words as the game: other scripts read the number from here
	frame.YourFrame.YourName.Text = a > 0 and 'Your Offer [' .. a .. ']' or 'Your Offer'
	frame.PartnerFrame.PartnerName.Text = t[them].Name .. "'s Offer" .. (b > 0 and ' [' .. b .. ']' or '')
	chip(sides[1], t[me .. 'Confirmed'], t[me .. 'Accepted'])
	chip(sides[2], t[them .. 'Confirmed'], t[them .. 'Accepted'])
	footer()
end

local function refresh() -- called on every click and arrival
	local t = current()
	if t and notice and shownTrade == t.TradeUID then
		local me = t.Requester == LP and 'Requester' or 'Partner'
		drawSide(sides[1], t[me .. 'Items'], t[me .. 'Currency'], false)
		footer()
	end
end

-- Vel: the game writes its own number back into the box every time an item arrives, over what you are typing.
-- So you type in a box of ours on top of it, and the game only gets the number when you are done.
local function velNumber(text)
	local digits, unit = text:lower():gsub('[%s,]', ''):match('^(%d*%.?%d*)([kmb]?)$')
	local n = tonumber(digits)
	return n and math.floor(n * (({ k = 1e3, m = 1e6, b = 1e9 })[unit] or 1) + 0.5)
end
local function velBox(vel)
	local theirs = vel.TextBox
	local box = add('TextBox', vel, {
		Position = theirs.Position, Size = theirs.Size, BackgroundTransparency = 1, Text = theirs.Text, TextColor3 = TEXT, FontFace = BOLD,
		TextSize = 13, ClearTextOnFocus = true, ZIndex = 12, TextXAlignment = theirs.TextXAlignment,
	})
	set(theirs, { TextTransparency = 1, TextEditable = false })
	local function show()
		if not box:IsFocused() then
			box.Text = theirs.Text
		end
	end
	conns[#conns + 1] = theirs:GetPropertyChangedSignal('Text'):Connect(show)
	conns[#conns + 1] = box.FocusLost:Connect(function()
		local n = velNumber(box.Text)
		if n and current() then
			local have = RS.Profiles[LP.Name].Stats.Vel.Value
			n = math.min(n, 1e9, math.floor(have / 1.1)) -- there is a 10% fee on top
			theirs.Text = tostring(math.max(0, n))
			Trade.ChangeCurrency()
		end
		show()
	end)
end

local LINES = {
	Bottom = true, Top = true, FadeLeft = true, FadeRight = true, UnderLine = true, NameLine = true, TitleFade = true, NameFade = true,
	BottomFade = true,
}
local function button(b, color, text)
	set(b, {
		BackgroundColor3 = color, TextColor3 = text, FontFace = BOLD, TextScaled = false, TextSize = 13, BorderSizePixel = 0,
		Size = UDim2.new(b.Size.X.Scale, b.Size.X.Offset, 0, 24), Position = b.Position + UDim2.fromOffset(b.Position.X.Offset == 0 and 7 or 6, -4),
	})
	hide(b, { Shadow = true, Bar = true })
	add('UICorner', b, { CornerRadius = UDim.new(0, 5) })
end

local function style(ui)
	local inv = ui.TradeInventory
	frame = ui.TradeFrame
	hide(inv, LINES)
	hide(frame, LINES)
	for _, panel in ipairs({ inv.TabFrames, frame }) do
		set(panel, { BackgroundColor3 = BACK, BackgroundTransparency = 0.06 })
		add('UICorner', panel, { CornerRadius = UDim.new(0, 8) })
		add('UIStroke', panel, { Color = LINE, Thickness = 1 })
	end
	-- your items: five to a row
	local gl = inv.TabFrames.InventoryFrame.Inventory.List.UIGridLayout
	set(gl, { CellPadding = UDim2.fromScale(0.014, 0.0126), CellSize = UDim2.fromScale(0.187, 0.1683) })
	local short = { ['1HSword'] = '1H', ['2HSword'] = '2H' }
	for _, b in ipairs(inv.ItemSorting.Buttons:GetChildren()) do
		if b:IsA('TextButton') then
			set(b, { FontFace = BOLD, TextScaled = false, TextSize = 12, TextColor3 = TEXT, BackgroundTransparency = 0.15, Text = short[b.Name] or b.Text })
			add('UICorner', b, { CornerRadius = UDim.new(0, 5) })
		end
	end
	local search = inv.ItemSorting.SearchFrame
	set(search, { BackgroundColor3 = CARD, BackgroundTransparency = 0.15 })
	set(search.SearchBox, { FontFace = FONT, TextSize = 14 })
	set(search.Clear, { FontFace = BOLD, TextColor3 = MUTED })
	hide(search.ImageLabel, { ImageLabel = true })
	set(search.SearchBox, { Size = search.SearchBox.Size - UDim2.fromOffset(98, 0) })
	amount = add('TextBox', search, {
		AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -40, 0.5, 0), Size = UDim2.fromOffset(92, 25), BackgroundColor3 = LINE,
		BackgroundTransparency = 0.3, BorderSizePixel = 0, Text = '', PlaceholderText = 'How many', PlaceholderColor3 = MUTED,
		TextColor3 = TITLE, FontFace = BOLD, TextSize = 12, ClearTextOnFocus = true, ZIndex = 3,
	})
	add('UICorner', amount, { CornerRadius = UDim.new(0, 5) })
	local box = amount
	conns[#conns + 1] = box:GetPropertyChangedSignal('Text'):Connect(function()
		local digits = box.Text:gsub('%D', ''):sub(1, 3)
		if tonumber(digits) and tonumber(digits) > 400 then
			digits = '400'
		end
		if box.Text ~= digits then
			box.Text = digits
		end
	end)

	-- the two offers
	set(frame.Title, { FontFace = BOLD, TextColor3 = TITLE, TextSize = 15, Position = UDim2.new(0.25, 0, 0, 5) })
	set(frame.Middle, { BackgroundColor3 = LINE, Size = UDim2.new(0, 1, 1, -36), Position = UDim2.new(0.5, 0, 0, 30) })
	local template = PG.CardinalUI.PlayerUI.Templates.TradeTemplate
	for i, side in ipairs({ frame.YourFrame, frame.PartnerFrame }) do
		local s = { mine = i == 1, list = side.List, rows = {}, template = template }
		sides[i] = s
		local name = side[i == 1 and 'YourName' or 'PartnerName']
		set(name, {
			AnchorPoint = Vector2.zero, Position = UDim2.new(0, 10, 0, -25), Size = UDim2.new(1, -90, 0, 20), FontFace = BOLD, TextColor3 = TEXT,
			TextScaled = false, TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd,
		})
		if s.mine then
			set(name, { TextTransparency = 1 })
			s.title = add('TextLabel', side, {
				Position = name.Position, Size = name.Size, BackgroundTransparency = 1, Text = 'Your Offer', TextColor3 = TEXT, FontFace = BOLD,
				TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 5,
			})
		end
		s.chip = add('TextLabel', side, {
			AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -8, 0, -24), Size = UDim2.fromOffset(68, 18), BackgroundColor3 = LINE,
			BorderSizePixel = 0, Text = 'Choosing', TextColor3 = MUTED, FontFace = BOLD, TextSize = 11, ZIndex = 5,
		})
		add('UICorner', s.chip, { CornerRadius = UDim.new(0, 5) })
		set(side.List, { ScrollBarImageColor3 = LINE })
		set(side.List.UIListLayout, { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, SPACE), HorizontalAlignment = Enum.HorizontalAlignment.Center })
		add('UIPadding', side.List, { PaddingTop = UDim.new(0, 2) })
		local vel = side.Currency
		set(vel, { FontFace = BOLD, TextSize = 13, TextColor3 = GOLD, Position = vel.Position + UDim2.fromOffset(i == 1 and 14 or 9, 0) })
		set(vel.TextBox, { FontFace = BOLD, TextSize = 13, BackgroundColor3 = CARD, BackgroundTransparency = 0.15 })
		add('UICorner', vel.TextBox, { CornerRadius = UDim.new(0, 4) })
		if i == 1 then
			velBox(vel)
		end
		local tax = vel.TextBox:FindFirstChild('Tax')
		if tax then
			set(tax, { FontFace = FONT, TextColor3 = MUTED, TextSize = 11, BackgroundTransparency = 1 })
			hide(tax, { Edge = true })
		end
	end
	button(frame.Confirm, GOLD, rgb(43, 31, 5))
	button(frame.Accept, GREEN, rgb(8, 45, 34))
	button(frame.Cancel, rgb(150, 48, 48), TEXT)
	notice = add('TextLabel', frame, {
		Position = UDim2.new(0.5, 8, 1, -28), Size = UDim2.new(0.5, -16, 0, 24), BackgroundTransparency = 1, Text = '', TextColor3 = MUTED,
		FontFace = BOLD, TextSize = 12, ZIndex = 7, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd,
	})
	cover = add('TextButton', frame, { -- lies over Confirm / Accept while items are on their way
		Position = frame.Confirm.Position, Size = frame.Confirm.Size, BackgroundColor3 = LINE, BorderSizePixel = 0, AutoButtonColor = false,
		Text = '', TextColor3 = MUTED, FontFace = BOLD, TextSize = 12, ZIndex = 20, Visible = false, Active = true,
	})
	add('UICorner', cover, { CornerRadius = UDim.new(0, 5) })

	-- "... wants to trade with you"
	local ask = ui.Parent.HUD:FindFirstChild('TradeRequest')
	if ask then
		hide(ask, LINES)
		set(ask, { BackgroundColor3 = BACK, BackgroundTransparency = 0.06 })
		add('UICorner', ask, { CornerRadius = UDim.new(0, 6) })
		add('UIStroke', ask, { Color = LINE, Thickness = 1 })
		set(ask.PlayerText, { FontFace = BOLD, TextSize = 13 })
		for name, c in pairs({ Accept = { GREEN, rgb(8, 45, 34) }, Decline = { rgb(150, 48, 48), TEXT } }) do
			set(ask[name], { BackgroundColor3 = c[1], TextColor3 = c[2], FontFace = BOLD, TextSize = 12 })
			add('UICorner', ask[name], { CornerRadius = UDim.new(0, 5) })
		end
	end
end

local function undo()
	if env and original and env.buildTradeList ~= original then
		env.buildTradeList = original
	end
	for _, c in ipairs(conns) do
		c:Disconnect()
	end
	for _, side in ipairs(sides) do
		for _, row in pairs(side.rows) do
			row.frame:Destroy()
		end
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
	table.clear(conns)
	table.clear(sides)
	table.clear(made)
	table.clear(changed)
	notice, shownTrade, cover, amount = nil, nil, nil, nil
end

local function giveUp(err) -- anything wrong while drawing an offer: straight back to the game's own window
	S.lastError = err
	warn('[TradeLook] turned off, using the game\'s own window: ' .. tostring(err))
	S.on = false
	S.token += 1
	undo()
	original()
end

function S.set(want)
	want = want == true
	if want == S.on then
		return
	end
	S.on = want
	S.token = (S.token or 0) + 1
	local my = S.token
	if not want then
		undo()
		if original and current() then
			pcall(original)
		end
		return
	end
	task.spawn(function()
		local ui
		repeat -- never load the game's own code before the game has
			ui = PG:FindFirstChild('CardinalUI')
			if not (ui and ui.Enabled) then
				task.wait(1)
			end
			if not S.on or S.token ~= my then
				return
			end
		until ui and ui.Enabled
		local home = RS.CardinalClient.MainModule.Services.UI
		Trade, Inv, Slot, Theme = require(home.Trade), require(home.Inventory), require(home.ItemSlot), require(home.Theme)
		env = getfenv(Trade.OnTradeChanged)
		G.SB2TradeListOrig = G.SB2TradeListOrig or env.buildTradeList
		original = G.SB2TradeListOrig
		if not S.on or S.token ~= my then
			return
		end
		local ok, err = pcall(function()
			style(ui:WaitForChild('PlayerUI'):WaitForChild('Trade'))
			env.buildTradeList = function()
				local fine, why = pcall(draw)
				if not fine then
					giveUp(why)
				end
			end
			draw()
		end)
		if not ok then
			giveUp(err)
		else
			S.ready = true
		end
	end)
end

S.refresh = refresh
print('[TradeLook] loaded ' .. VERSION)
