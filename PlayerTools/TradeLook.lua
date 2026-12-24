-- TradeLook.lua: the game's own trade window, faster to use.
-- It keeps SB2's look (gold lines, its font and its item rows). The same items share one row with how many. The newest is on top.
-- It also says whether each side has confirmed or accepted, and warns when the other player takes something out.
-- It sits above your skill bar, and Confirm / Accept say what they are waiting for after you click them.
-- Every button is still the game's own. An offer row is only redrawn when it changes: the game threw away and
-- rebuilt both lists on every click.
local VERSION = 'trade-look-v15-sb2window'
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
local TEXT, GOLD, RED = rgb(255, 255, 255), Color3.fromHex('d3a039'), Color3.fromHex('e25c5c')
-- the game's button colours and font
local SB2_CONFIRM, SB2_ACCEPT, SB2_TEXT = Color3.fromHex('d3cd6e'), GOLD, Color3.fromHex('dfdfdf')
local SB2_FONT = Font.new('rbxasset://fonts/families/Zekton.json')
local ROW, SPACE = 64, 5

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
local Trade, Inv, Slot, env, original, frame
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
	local f = side.template:Clone() -- the game's own row
	f.Name, f.Visible = 'SB2Row', true
	f.SizeConstraint = Enum.SizeConstraint.RelativeXY
	f.Size = UDim2.new(1, 0, 0, ROW)
	Slot.Set(f.ItemSlot, d)
	for _, n in ipairs({ 'Level', 'Count', 'IconBackground' }) do
		local o = f.ItemSlot:FindFirstChild(n)
		if o then
			o.Visible = false
		end
	end
	for _, n in ipairs({ 'Damage', 'CritChance' }) do
		if f:FindFirstChild(n) then
			f[n].Visible = false
		end
	end
	f.ItemName.Text = d.name
	f.Rarity.Text = d.skin and 'Aura: ' .. d.skin.Name or ('%s%s'):format(d.rarity or '', (d.level or 0) > 0 and '  Lv. ' .. d.level or '')
	local stroke = new('UIStroke', f, { Color = GOLD, Thickness = 2, Transparency = 1 })
	local many = new('TextLabel', f, {
		Name = 'Many', AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -8, 1, -8), Size = UDim2.fromOffset(44, 18),
		BackgroundTransparency = 1, Text = '', TextColor3 = GOLD, FontFace = SB2_FONT, TextSize = 18, ZIndex = 5,
		TextXAlignment = Enum.TextXAlignment.Right,
	})
	local row = { frame = f, stroke = stroke, many = many, name = d.name, n = 0, items = {} }
	local b = f.Cancel
	b.Visible = side.mine
	if side.mine then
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
	row.stroke.Color, row.stroke.Transparency = color, 0
	TS:Create(row.stroke, TweenInfo.new(1.6, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Transparency = 1 }):Play()
end

-- The game ignores Accept for 5 seconds after a click (Confirm: 2), even when the trade changed in between and the
-- button is back. This clears that, so a click on a button you can see always counts. It never clicks for you.
local function unlock(name)
	for _, c in ipairs(type(getconnections) == 'function' and getconnections(frame[name].MouseButton1Down) or {}) do
		local ok, f = pcall(function()
			return c.Function
		end)
		if ok and type(f) == 'function' and debug.info(f, 's'):find('Services.UI.Trade', 1, true) then
			pcall(debug.setupvalue, f, 2, false)
		end
	end
end
local clicked -- { 'Confirm' or 'Accept', when }: you clicked it, the server has not answered yet
local function mine(t)
	return t.Requester == LP and 'Requester' or 'Partner', t.Requester == LP and 'Partner' or 'Requester'
end

local stopSeen
local function footer()
	if not notice then
		return
	end
	local t, status = current(), nil
	if t then
		local me, them = mine(t)
		if clicked and t[me .. clicked[1] .. 'ed'] then
			clicked = nil
		end
		if clicked then
			status = clicked[1] == 'Accept' and 'Accepting...' or 'Confirming...'
		elseif t[me .. 'Accepted'] or t[me .. 'Confirmed'] and not t[them .. 'Confirmed'] then
			status = 'Waiting for them'
		elseif not frame.Confirm.Visible and not frame.Accept.Visible then
			status = 'Nothing offered yet'
		end
	end
	local q = queue()
	local waiting = q and q.waiting or 0
	if S.warning and os.clock() - noticeAt < 8 then
		notice.Text, notice.TextColor3 = S.warning, RED
	elseif q and q.stopped and os.clock() - q.stopped < 6 then
		notice.Text, notice.TextColor3 = 'The game is not answering, try again', RED
		if stopSeen ~= q.stopped then -- take the words away again
			stopSeen = q.stopped
			task.delay(6.1, footer)
		end
	else
		notice.Text = ''
	end
	frame.Title.TextTransparency = notice.Text ~= '' and 1 or 0 -- warnings show in its place
	-- no confirming a half finished offer
	local toGo = waiting > 0 and (frame.Confirm.Visible or frame.Accept.Visible)
	cover.Visible = toGo or status ~= nil
	cover.Text = toGo and waiting .. ' to go...' or status or ''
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
				flash(row, n > row.n and GOLD or RED)
			end
			row.n = n
		end
		local coming = gr.coming or 0
		if row.coming ~= coming then
			row.coming = coming
			row.many.TextColor3 = coming > 0 and SB2_TEXT or GOLD -- white until all of them have arrived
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
	side.chip.TextColor3 = (accepted or confirmed) and rgb(0, 0, 0) or SB2_TEXT
	side.chip.BackgroundColor3 = accepted and SB2_ACCEPT or confirmed and SB2_CONFIRM or rgb(0, 0, 0)
end

local shownTrade
local function onClick(name)
	return function()
		local q, t = queue(), current()
		if not t or (q and q.waiting or 0) > 0 then
			return
		end
		local my = { name, os.clock() }
		clicked = my
		footer()
		task.delay(3, function() -- no answer: give the button back instead of leaving nothing to click
			if clicked ~= my or not frame then
				return
			end
			clicked = nil
			local now = current()
			if now and now.TradeUID == t.TradeUID and frame.Parent.Visible then
				local me, them = mine(now)
				unlock(name)
				if name == 'Accept' and now[me .. 'Confirmed'] and now[them .. 'Confirmed'] and not now[me .. 'Accepted'] then
					frame.Accept.Visible = true
				end
				S.warning, noticeAt = 'No answer, click ' .. name .. ' again', os.clock()
				task.delay(8.1, footer)
			end
			footer()
		end)
	end
end

-- keep the window above the skill bar
local base
local function lift()
	if not base or not frame then
		return
	end
	local ui = frame.Parent
	local pui = ui.Parent
	local bar = pui:FindFirstChild('HotkeyBar')
	local skills = bar and bar:FindFirstChild('Skills')
	local up = 0
	local rows = G.SB2SkillBarRows
	local aside = type(rows) == 'table' and rows.on and rows.vertical -- the bar is a column on the right
	if skills and skills.AbsoluteSize.Y > 0 and not aside then
		local top = pui.AbsolutePosition.Y + base.Y.Scale * pui.AbsoluteSize.Y + base.Y.Offset - ui.AnchorPoint.Y * ui.AbsoluteSize.Y
		local bottom = top + ui.AbsoluteSize.Y
		up = math.clamp(bottom - (skills.AbsolutePosition.Y - 36), 0, math.max(0, top - 8))
	end
	local pos = base - UDim2.fromOffset(0, math.ceil(up))
	if ui:GetAttribute('Position') ~= pos then
		ui:SetAttribute('Position', pos) -- the game slides the window to here when it opens
		ui.Position = pos
	end
end
local function draw()
	local t = current()
	if not t then
		return
	end
	local fresh = shownTrade ~= t.TradeUID
	shownTrade = t.TradeUID
	if fresh then
		S.warning, clicked = nil, nil
	end
	for _, name in ipairs({ 'Confirm', 'Accept' }) do
		if frame[name].Visible and not (clicked and clicked[1] == name) then
			unlock(name)
		end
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
		Position = theirs.Position, Size = theirs.Size, BackgroundTransparency = 1, Text = theirs.Text, TextColor3 = TEXT, FontFace = SB2_FONT,
		TextSize = 14, ClearTextOnFocus = true, ZIndex = 12, TextXAlignment = theirs.TextXAlignment,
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

local function style(ui)
	local inv = ui.TradeInventory
	frame = ui.TradeFrame
	local search = inv.ItemSorting.SearchFrame
	set(search.SearchBox, { Size = search.SearchBox.Size - UDim2.fromOffset(98, 0) })
	amount = add('TextBox', search, {
		AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -40, 0.5, 0), Size = UDim2.fromOffset(92, 25), BackgroundColor3 = rgb(0, 0, 0),
		BackgroundTransparency = 0.4, BorderSizePixel = 0, Text = '', PlaceholderText = 'How many', PlaceholderColor3 = SB2_TEXT,
		TextColor3 = GOLD, FontFace = SB2_FONT, TextSize = 14, ClearTextOnFocus = true, ZIndex = 3,
	})
	add('UICorner', amount, { CornerRadius = UDim.new(0.15, 0) })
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
	local template = PG.CardinalUI.PlayerUI.Templates.TradeTemplate
	for i, side in ipairs({ frame.YourFrame, frame.PartnerFrame }) do
		local s = { mine = i == 1, list = side.List, rows = {}, template = template }
		sides[i] = s
		local name = side[i == 1 and 'YourName' or 'PartnerName']
		set(name, { Size = UDim2.new(1, -84, 0, 20) }) -- room for the tag
		if s.mine then
			set(name, { TextTransparency = 1 })
			s.title = add('TextLabel', side, {
				Position = name.Position, Size = name.Size, BackgroundTransparency = 1, Text = 'Your Offer', TextColor3 = TEXT, FontFace = SB2_FONT,
				TextSize = 18, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 5,
			})
		end
		s.chip = add('TextLabel', side, { -- on the side of the middle line
			AnchorPoint = Vector2.new(s.mine and 1 or 0, 0), Position = UDim2.new(s.mine and 1 or 0, s.mine and -7 or 8, 0, -24), Size = UDim2.fromOffset(70, 18),
			BorderSizePixel = 0, Text = 'Choosing', TextColor3 = SB2_TEXT, BackgroundColor3 = rgb(0, 0, 0), FontFace = SB2_FONT, TextSize = 13, ZIndex = 5,
		})
		add('UICorner', s.chip, { CornerRadius = UDim.new(0.2, 0) })
		set(side.List.UIListLayout, { SortOrder = Enum.SortOrder.LayoutOrder })
		local vel = side.Currency
		if i == 1 then
			velBox(vel)
		end
	end
	notice = add('TextLabel', frame, {
		Position = UDim2.new(0, 10, 0, 2), Size = UDim2.new(1, -20, 0, 20), BackgroundTransparency = 1, Text = '', TextColor3 = RED,
		FontFace = SB2_FONT, TextSize = 18, ZIndex = 7, TextTruncate = Enum.TextTruncate.AtEnd,
	})
	cover = add('TextButton', frame, { -- lies over Confirm / Accept while items are on their way
		Position = frame.Confirm.Position, Size = frame.Confirm.Size, BackgroundColor3 = rgb(0, 0, 0), BorderSizePixel = 0, AutoButtonColor = false,
		Text = '', TextColor3 = SB2_TEXT, FontFace = SB2_FONT, TextSize = 14, ZIndex = 20, Visible = false, Active = true,
	})
	add('UICorner', cover, { CornerRadius = UDim.new(0.2, 0) })

	for _, name in ipairs({ 'Confirm', 'Accept' }) do
		conns[#conns + 1] = frame[name].MouseButton1Down:Connect(onClick(name))
	end
	base = ui:GetAttribute('Position') or ui.Position
	local bar = ui.Parent:FindFirstChild('HotkeyBar')
	local skills = bar and bar:FindFirstChild('Skills')
	if skills then
		conns[#conns + 1] = skills:GetPropertyChangedSignal('AbsolutePosition'):Connect(lift)
	end
	conns[#conns + 1] = ui:GetPropertyChangedSignal('AbsoluteSize'):Connect(lift)
	lift()
end

local function undo()
	if env and original and env.buildTradeList ~= original then
		env.buildTradeList = original
	end
	for _, c in ipairs(conns) do
		c:Disconnect()
	end
	if base and frame then
		frame.Parent:SetAttribute('Position', base)
		frame.Parent.Position = base
	end
	base, clicked = nil, nil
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
		Trade, Inv, Slot = require(home.Trade), require(home.Inventory), require(home.ItemSlot)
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
