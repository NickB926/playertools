-- ItemCard.lua: the window that opens when you click an item, as a tidy card in SB2's own colours, lines and font.
-- Picture, name, rarity, how many you own, aura, stats. Delete sits alone at the bottom, away from Equip.
-- Every button is still the game's own (and OriginInfo's): they are only moved and restyled, never replaced.
-- With more than one copy there is a Copies tab: who each came from, and +upgrade, aura, lock. Pick one and the card
-- shows that copy, so Equip, Lock and Delete use it (Delete starts with it, then the rest from the same person).
-- Select on the Copies tab picks several of them, to lock, unlock or delete together (delete asks again first, and
-- never takes locked or equipped ones).
-- The card is only as tall as what is in it, and it follows changes (an aura put on, a copy traded away) while open.
-- On someone else's item only the info and Origin / Aura lines show: the rest cannot work there.
-- An aura, a dye and a blessing / curse are small circles under the X: point at one (or tap it) to see its details, and
-- to take the aura or dye off. Lock and Favorite are the small lock and star. Only the main button is filled gold.
-- Equip, Lock, Favorite, Remove Aura and the like leave it open; X or closing the inventory closes it.
-- If anything goes wrong it puts the game's own window back.
local VERSION = 'item-card-v12-stays-open'
local G = getgenv()
if type(G.SB2ItemCard) == 'table' and type(G.SB2ItemCard.set) == 'function' then
	pcall(G.SB2ItemCard.set, false)
end
local RS = game:GetService('ReplicatedStorage')
local TS = game:GetService('TweenService')
local LP = game:GetService('Players').LocalPlayer
local PG = LP:WaitForChild('PlayerGui')
local S = { version = VERSION, on = false, token = 0, total = 0, rowsHeight = 0, tab = 'stats' }
G.SB2ItemCard = S

local rgb = Color3.fromRGB
-- SB2's own colours: gold lines and buttons, black see-through panels
local BACK, LINE, BUTTON = rgb(12, 12, 12), Color3.fromHex('d3a039'), Color3.fromHex('8f6b24')
local TEXT, MUTED, GOLD, GREEN, RED = rgb(255, 255, 255), rgb(205, 205, 205), Color3.fromHex('d3a039'), rgb(150, 230, 150), rgb(255, 130, 130)
local DELETE, TITLE = Color3.fromHex('b83d3d'), Color3.fromHex('ffd062')
local BLACK, DARK, PICKED = rgb(0, 0, 0), 0.5, rgb(110, 82, 26) -- DARK: how see-through a black box is
-- everything in the game's own font
local FONT = Font.new('rbxasset://fonts/families/Zekton.json')
local BOLD = FONT
local FADE = NumberSequence.new({ -- see-through at both ends, like the game's lines
	NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.25, 0), NumberSequenceKeypoint.new(0.75, 0), NumberSequenceKeypoint.new(1, 1),
})
local W, H, PAD, TOP = 540, 398, 16, 128
local RIGHT = 302 -- where the buttons start

-- which button goes where; anything not listed is an info line (Origin, Aura, whose inventory)
local MAIN = {
	['Use'] = true, ['Equip Right'] = true, ['Equip Left'] = true, ['Equip'] = true, ['Wear'] = true, ['Mount'] = true,
	['Unequip'] = true, ['Apply Aura'] = true, ['Apply Dye'] = true,
}
local SMALL = {
	['Wear as vanity'] = true,
}
local CORNER = { -- the small star and lock next to the X: the game's own pictures, and whether it is on now
	['Lock'] = { 691319439, false }, ['Unlock'] = { 691319439, true }, ['Favorite'] = { 5078542968, false }, ['Unfavorite'] = { 5078542968, true },
}
local REMOVE = { ['Remove Aura'] = 'skin', ['Remove Vanity'] = 'skin', ['Remove Dye'] = 'dye' } -- these go in the circles' popups

-- the game closes its window after these too; the card opens again on the same item (Use, Apply and Delete lead somewhere else)
local STAY = { ['Equip Right'] = true, ['Equip Left'] = true, ['Equip'] = true, ['Wear'] = true, ['Mount'] = true, ['Unequip'] = true }
for _, list in ipairs({ SMALL, CORNER, REMOVE }) do
	for text in pairs(list) do
		STAY[text] = true
	end
end

local conns, made, changed = {}, {}, {}
local fitHeight, tagsOf, drawCopies, dress, stayOpen
local Bless
local env, original, Theme, Inv, UI, holder, card, head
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
	o.Name = 'SB2Card'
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
local function commas(v)
	local n = tonumber(v)
	if not n or n % 1 ~= 0 then
		return tostring(v)
	end
	local s = ('%d'):format(n):reverse():gsub('(%d%d%d)', '%1,'):reverse():gsub('^(%-?),', '%1')
	return s
end

-- what makes two copies the same
local function keyOf(it)
	local up, skin = it:FindFirstChild('Upgrade'), it:FindFirstChild('Skin')
	return table.concat({
		tostring(up and up.Value), tostring(skin and skin:IsA('ValueBase') and skin.Value), tostring(it:GetAttribute('Dye')),
		tostring(it:GetAttribute('BlessingID')), tostring(it:GetAttribute('BlessingPotential')), tostring(it:GetAttribute('Locked')),
		tostring(it:GetAttribute('Favorited')), tostring(it:GetAttribute('Origin')),
	}, '|')
end
-- every copy of this item in the inventory it is in, exactly alike ones together: you first, then whoever gave the most
local function groupsOf(d)
	local out, by, total, own = {}, {}, 0, 0
	local home = d.item.Parent
	for _, it in ipairs(home and home:GetChildren() or {}) do
		if it.Name == d.item.Name then
			local n = it:FindFirstChild('Count')
			own += n and n.Value or 1
			total += 1
			local key = keyOf(it)
			local g = by[key]
			if not g then
				g = { id = tonumber(it:GetAttribute('Origin')) or 0, items = {}, key = key }
				by[key] = g
				out[#out + 1] = g
			end
			g.items[#g.items + 1] = it
		end
	end
	table.sort(out, function(a, b)
		if (a.id == LP.UserId) ~= (b.id == LP.UserId) then
			return a.id == LP.UserId
		end
		if #a.items ~= #b.items then
			return #a.items > #b.items
		end
		return a.key < b.key
	end)
	return out, total, own
end
-- what makes this copy different from a plain one
function tagsOf(it)
	local t = {}
	local up, skin = it:FindFirstChild('Upgrade'), it:FindFirstChild('Skin')
	if up and up.Value > 0 then
		t[#t + 1] = '+' .. up.Value
	end
	local bless = it:GetAttribute('BlessingID')
	if bless then
		local b = Bless and Bless.Listed and Bless.Listed[bless]
		t[#t + 1] = b and b.Name and (b.Name:gsub('^Curse of ', ''):gsub('^Blessing of ', '')) or 'Blessed'
	end
	if skin and skin:IsA('ValueBase') then
		t[#t + 1] = tostring(skin.Value)
	end
	if it:GetAttribute('Dye') then
		t[#t + 1] = 'Dyed'
	end
	if it:GetAttribute('Locked') then
		t[#t + 1] = 'Locked'
	end
	if it:GetAttribute('Favorited') then
		t[#t + 1] = 'Favorite'
	end
	return table.concat(t, ', ')
end
local function safe(text)
	return (text:gsub('&', '&amp;'):gsub('<', '&lt;'):gsub('>', '&gt;'))
end
local function whoIs(id)
	if id == 0 then
		return 'Unknown'
	elseif id == LP.UserId then
		return 'You'
	end
	local o = G.SB2OriginInfoState -- OriginInfo.lua already looks these names up
	local name = type(o) == 'table' and type(o.names) == 'table' and o.names[id]
	return name or (type(o) == 'table' and o.missing and o.missing[id] and 'Deleted account') or 'ID ' .. id
end

-- the game's own list this copy is in
local function stackOf(it)
	for id, list in pairs(type(UI.PureStack) == 'table' and UI.PureStack or {}) do
		if type(list) == 'table' and list[1] and list[1].Name == it.Name and table.find(list, it) then
			return id
		end
	end
end

-- The game deletes from the front of its own list. Put this copy first, then the rest from the same person.
local function toFront(d)
	local list = type(UI.PureStack) == 'table' and d.StackID and UI.PureStack[d.StackID]
	if type(list) ~= 'table' or not table.find(list, d.item) then
		-- the list is out of date, or your search hides this copy: hand the game exactly the ones like it
		local key = keyOf(d.item)
		list = {}
		for _, g in ipairs((groupsOf(d))) do
			if g.key == key then
				list = table.clone(g.items)
			end
		end
		d.StackID = 'SB2Card'
		UI.PureStack[d.StackID] = list
	end
	if #list < 2 then
		return
	end
	local from, same, rest = d.item:GetAttribute('Origin'), {}, {}
	for _, it in ipairs(list) do
		if it ~= d.item then
			local to = it:GetAttribute('Origin') == from and same or rest
			to[#to + 1] = it
		end
	end
	list[1] = d.item
	for i, it in ipairs(same) do
		list[1 + i] = it
	end
	for i, it in ipairs(rest) do
		list[1 + #same + i] = it
	end
end
S.toFront = toFront

-- the parts that stay between items
local function style()
	set(card, {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(W, H),
		BackgroundColor3 = BLACK, BackgroundTransparency = 0.3,
	})
	for _, n in ipairs({ 'ItemType', 'ItemName', 'ItemRarity', 'Shadow' }) do
		set(card:FindFirstChild(n), { Visible = false })
	end
	set(card:FindFirstChildOfClass('UIStroke'), { Enabled = false })
	set(card:FindFirstChildOfClass('UICorner'), { CornerRadius = UDim.new(0, 0) })
	set(card.Image, { SizeConstraint = Enum.SizeConstraint.RelativeXY, Position = UDim2.fromOffset(PAD, PAD), Size = UDim2.fromOffset(96, 96) })
	set(card.Stats, {
		Position = UDim2.fromOffset(PAD, TOP), Size = UDim2.fromOffset(RIGHT - PAD * 2, H - TOP - PAD), ScrollBarThickness = 4,
	})
	set(card.Buttons, { Position = UDim2.new(), Size = UDim2.fromScale(1, 1) })
	local list = card.Buttons:FindFirstChildOfClass('UIListLayout')
	if list then
		S.list = list
		list.Parent = nil -- the buttons get their own places
	end
	if head then
		return
	end
	head = {}
	head.name = add('TextLabel', card, {
		Position = UDim2.fromOffset(126, 22), Size = UDim2.new(1, -126 - 124, 0, 42), BackgroundTransparency = 1, TextColor3 = TEXT,
		FontFace = BOLD, TextSize = 22, TextWrapped = true, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 7,
		TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Center, Text = '',
	})
	head.kind = add('TextLabel', card, {
		Position = UDim2.fromOffset(126, 70), Size = UDim2.new(1, -126 - PAD, 0, 18), BackgroundTransparency = 1, TextColor3 = MUTED,
		FontFace = FONT, TextSize = 17, RichText = true, ZIndex = 7, TextXAlignment = Enum.TextXAlignment.Left, Text = '',
		TextTruncate = Enum.TextTruncate.AtEnd,
	})
	head.icons = add('Frame', card, { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 8 })
	head.tip = add('TextLabel', card, { -- what the star or lock does, while you point at it
		AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -PAD - 34, 0, 44), Size = UDim2.fromOffset(0, 22), AutomaticSize = Enum.AutomaticSize.X,
		BackgroundColor3 = BACK, BorderSizePixel = 0, FontFace = FONT, TextSize = 14, TextColor3 = TEXT, Text = '', ZIndex = 45, Visible = false,
	})
	new('UIPadding', head.tip, { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8) })
	new('UIStroke', head.tip, { Color = LINE, Thickness = 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
	head.dots = add('Frame', card, {
		AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -PAD, 0, 66), Size = UDim2.fromOffset(94, 26), BackgroundTransparency = 1, ZIndex = 8,
	})
	new('UIListLayout', head.dots, {
		FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Right, Padding = UDim.new(0, 8),
		SortOrder = Enum.SortOrder.LayoutOrder,
	})
	head.none = add('TextLabel', card, {
		Position = UDim2.fromOffset(PAD, TOP), Size = UDim2.fromOffset(RIGHT - PAD * 2, 24), BackgroundTransparency = 1, TextColor3 = MUTED,
		FontFace = FONT, TextSize = 16, ZIndex = 7, TextXAlignment = Enum.TextXAlignment.Left, Text = 'No stats on this item', Visible = false,
	})
	for _, at in ipairs({ { UDim2.new(), 2 }, { UDim2.new(0, 0, 1, -2), 2 }, { UDim2.fromOffset(0, TOP - 9), 1 } }) do -- top, bottom, under the name
		local line = add('Frame', card, { Position = at[1], Size = UDim2.new(1, 0, 0, at[2]), BackgroundColor3 = LINE, BorderSizePixel = 0, ZIndex = 7 })
		new('UIGradient', line, { Transparency = FADE })
	end
	local half = (RIGHT - PAD * 2 - 6) / 2
	for i, n in ipairs({ 'stats', 'copies' }) do
		local t = add('TextButton', card, {
			Position = UDim2.fromOffset(PAD + (i - 1) * (half + 6), TOP), Size = UDim2.fromOffset(half, 26), BackgroundColor3 = BLACK,
			BorderSizePixel = 0, AutoButtonColor = false, Text = 'Stats', TextColor3 = TEXT, FontFace = BOLD, TextSize = 15, ZIndex = 8,
			Visible = false,
		})
		t.BackgroundTransparency = 1
		head[n .. 'Line'] = new('Frame', t, { -- under the open one
			AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 1), Size = UDim2.new(1, 0, 0, 2), BackgroundColor3 = LINE,
			BorderSizePixel = 0, ZIndex = 8,
		})
		new('UIGradient', head[n .. 'Line'], { Transparency = FADE })
		head[n .. 'Tab'] = t
		conns[#conns + 1] = t.Activated:Connect(function()
			S.tab = n
			S.showTab()
		end)
	end
	-- under the list while picking several
	head.bar = add('Frame', card, { Size = UDim2.fromOffset(RIGHT - PAD * 2, 56), BackgroundTransparency = 1, ZIndex = 7, Visible = false })
	head.barText = new('TextLabel', head.bar, {
		Size = UDim2.new(1, 0, 0, 20), BackgroundTransparency = 1, FontFace = FONT, TextSize = 16, TextColor3 = MUTED, ZIndex = 8, Text = '',
		TextXAlignment = Enum.TextXAlignment.Left,
	})
	head.barButtons = {}
	for i, what in ipairs({ 'Lock', 'Unlock', 'Delete' }) do
		local b = new('TextButton', head.bar, {
			Position = UDim2.fromOffset((i - 1) * 91, 24), Size = UDim2.fromOffset(88, 30), BackgroundColor3 = BUTTON, BorderSizePixel = 0,
			FontFace = BOLD, TextSize = 15, TextColor3 = what == 'Delete' and BLACK or TEXT, Text = what, ZIndex = 8,
		})
		new('UICorner', b, { CornerRadius = UDim.new(0, 3) })
		b.Activated:Connect(function()
			S.doAll(what)
		end)
		head.barButtons[what] = b
	end
	head.copies = add('ScrollingFrame', card, {
		Position = UDim2.fromOffset(PAD, TOP + 34), Size = UDim2.fromOffset(RIGHT - PAD * 2, H - TOP - PAD - 34), BackgroundTransparency = 1,
		BorderSizePixel = 0, ScrollBarThickness = 4, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ZIndex = 7,
		Visible = false,
	})
	new('UIListLayout', head.copies, { Padding = UDim.new(0, 5), SortOrder = Enum.SortOrder.LayoutOrder })
	new('UIPadding', head.copies, { PaddingTop = UDim.new(0, 1), PaddingLeft = UDim.new(0, 1), PaddingRight = UDim.new(0, 8), PaddingBottom = UDim.new(0, 1) })
	local list = card.Stats:FindFirstChildOfClass('UIListLayout')
	if list then
		conns[#conns + 1] = list:GetPropertyChangedSignal('AbsoluteContentSize'):Connect(function()
			fitHeight()
		end)
	end
	head.scale = add('UIScale', card, {})
	local function fit()
		local s = holder.AbsoluteSize
		if s.X > 0 and s.Y > 0 then
			head.scale.Scale = math.clamp(math.min((s.X - 16) / W, (s.Y - 16) / H), 0.4, 1.25)
		end
	end
	conns[#conns + 1] = holder:GetPropertyChangedSignal('AbsoluteSize'):Connect(fit)
	fit()
	stayOpen()
end

-- The game's own dye and blessing boxes, moved out of the stats list into popups on two small circles.
local POPUP_Z = 40
local function dots(d, remove)
	head.tip.Visible = false
	for _, o in ipairs(S.popups or {}) do
		o:Destroy()
	end
	S.popups = {}
	for _, o in ipairs(head.dots:GetChildren()) do
		if o:IsA('GuiObject') then
			o:Destroy()
		end
	end
	local boxes = {}
	for _, o in ipairs(card.Stats:GetChildren()) do
		local title = o.Name == 'StatMethodEntry' and o:IsA('Frame') and o:FindFirstChild('Title')
		local icon = title and (title:FindFirstChild('Dyed') or (o:FindFirstChild('Potential') or o:FindFirstChild('BlessingStatTemplate')) and title:FindFirstChild('Icon'))
		if icon then
			boxes[#boxes + 1] = { box = o, icon = icon, dye = icon.Name == 'Dyed' }
		end
	end
	if d.skin then
		local ref, art = d.skin, nil
		for _, n in ipairs({ 'Icon', 'Image', 'Texture', 'Decal' }) do
			local v = ref:FindFirstChild(n)
			art = art or v and v:IsA('ValueBase') and tostring(v.Value) or v and v:IsA('Decal') and v.Texture or nil
		end
		table.insert(boxes, 1, { skin = ref.Name, art = art })
	end
	for i, e in ipairs(boxes) do
		local box, gap = e.box, nil
		for _, o in ipairs(box and card.Stats:GetChildren() or {}) do -- the empty space above it goes too
			if o.Name == 'StatSpacing' and o.Visible and o.LayoutOrder <= box.LayoutOrder and (not gap or o.LayoutOrder > gap.LayoutOrder) then
				gap = o
			end
		end
		if gap then
			gap.Visible = false
		end
		local dot = new('TextButton', head.dots, {
			Name = 'Dot', Size = UDim2.fromOffset(26, 26), BackgroundColor3 = BLACK, BorderSizePixel = 0, AutoButtonColor = false, Text = '',
			ZIndex = 8, LayoutOrder = e.skin and 1 or e.dye and 3 or 2,
		})
		new('UICorner', dot, { CornerRadius = UDim.new(1, 0) })
		local ring = new('UIStroke', dot, { Color = LINE, Thickness = 1.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
		local pic
		if e.icon then
			pic = e.icon:Clone()
		elseif e.art and e.art ~= '' then
			pic = Instance.new('ImageLabel')
			pic.BackgroundTransparency, pic.ScaleType = 1, Enum.ScaleType.Fit
			pic.Image = tonumber(e.art) and 'rbxassetid://' .. e.art or e.art
		else
			pic = Instance.new('TextLabel')
			pic.BackgroundTransparency, pic.Text, pic.TextColor3, pic.FontFace, pic.TextSize = 1, 'A', TITLE, BOLD, 14
		end
		for _, o in ipairs(pic:GetChildren()) do
			if o:IsA('UIAspectRatioConstraint') then
				o:Destroy()
			end
		end
		pic.AnchorPoint, pic.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5)
		pic.Size, pic.ZIndex = UDim2.fromOffset(e.dye and 20 or 18, e.dye and 20 or 18), 9
		pic.Parent = dot

		local pop = new('Frame', card, {
			Name = 'SB2CardPopup', AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -PAD, 0, 96), Size = UDim2.fromOffset(278, 0),
			AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = BACK, BorderSizePixel = 0, ZIndex = POPUP_Z, Visible = false,
		})
		new('UICorner', pop, { CornerRadius = UDim.new(0, 8) })
		new('UIStroke', pop, { Color = LINE, Thickness = 1 })
		new('UIPadding', pop, {
			PaddingTop = UDim.new(0, 6), PaddingBottom = UDim.new(0, 6), PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6),
		})
		new('UIListLayout', pop, { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder })
		if not box then
			box = new('TextLabel', pop, {
				Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, FontFace = FONT, TextSize = 16,
				TextColor3 = TITLE, TextWrapped = true, Text = e.skin, ZIndex = 1,
			})
		end
		box.Parent = pop
		box.Position, box.LayoutOrder = UDim2.new(), 1
		for _, o in ipairs(box:GetDescendants()) do
			if o:IsA('GuiObject') then
				o.ZIndex += POPUP_Z
			end
		end
		box.ZIndex += POPUP_Z
		S.popups[i] = pop
		local off = remove[e.skin and 'skin' or e.dye and 'dye' or '']
		if off then -- the game's own button; it asks nothing, so it is in here and not on the circle
			dress(off, 0, 0, 100, 28, BLACK, TEXT, 'line')
			off.Size, off.LayoutOrder, off.TextSize, off.Parent = UDim2.new(1, 0, 0, 28), 2, 15, pop
			for _, o in ipairs(off:GetDescendants()) do
				if o:IsA('GuiObject') then
					o.ZIndex += POPUP_Z
				end
			end
			off.ZIndex += POPUP_Z
		end
		local over = 0
		local function show(on)
			for _, o in ipairs(S.popups) do
				o.Visible = on and o == pop
			end
			ring.Color = on and TITLE or LINE
		end
		local function enter()
			over += 1
			show(true)
		end
		local function leave() -- time to get from the circle into the popup
			over += 1
			local my = over
			task.delay(0.25, function()
				if over == my and pop.Parent and pop.Visible then
					show(false)
				end
			end)
		end
		dot.MouseEnter:Connect(enter)
		dot.MouseLeave:Connect(leave)
		pop.MouseEnter:Connect(enter)
		pop.MouseLeave:Connect(leave)
		dot.Activated:Connect(function(input) -- phones have no hover
			if input and input.UserInputType == Enum.UserInputType.Touch then
				over += 1
				show(not S.tapped)
				S.tapped = not S.tapped
			end
		end)
	end
	S.tapped = false
	head.kind.Size = UDim2.new(1, -126 - PAD - #boxes * 34, 0, 18)
end

-- only as tall as it needs to be; the same for both tabs, so it does not jump around
function fitHeight()
	if not head or not S.rightEnd then
		return
	end
	local list = card.Stats:FindFirstChildOfClass('UIListLayout')
	local left = S.anyStats and list and list.AbsoluteContentSize.Y / head.scale.Scale + 6 or 24
	if S.total > 1 then
		left = 34 + math.max(left, math.min(S.rowsHeight, 165) + (S.selecting and 62 or 0))
	end
	local h = math.clamp(math.ceil(math.max(TOP + left, S.rightEnd)) + PAD, 200, H)
	local top = S.total > 1 and TOP + 34 or TOP
	card.Size = UDim2.fromOffset(W, h)
	card.Stats.Size = UDim2.fromOffset(RIGHT - PAD * 2, h - top - PAD)
	head.copies.Size = UDim2.fromOffset(RIGHT - PAD * 2, h - top - PAD - (S.selecting and 62 or 0))
	head.bar.Position = UDim2.fromOffset(PAD, h - PAD - 56)
	if S.delete and S.delete.Parent then
		S.delete.Position = UDim2.fromOffset(RIGHT, h - PAD - 32)
	end
end

-- Stats or Copies; without copies there are no tabs
function S.showTab()
	if not head then
		return
	end
	local many = S.total > 1
	local copies = many and S.tab == 'copies'
	head.statsTab.Visible, head.copiesTab.Visible = many, many
	for tab, open in pairs({ [head.statsTab] = not copies, [head.copiesTab] = copies }) do
		tab.TextColor3 = open and TITLE or MUTED
	end
	head.statsLine.Visible, head.copiesLine.Visible = not copies, copies
	head.copiesTab.Text = 'Copies (' .. commas(S.total) .. ')'
	local top = many and TOP + 34 or TOP
	card.Stats.Position = UDim2.fromOffset(PAD, top)
	card.Stats.Visible = not copies
	head.none.Position = UDim2.fromOffset(PAD, top)
	head.none.Visible = not copies and not S.anyStats
	head.copies.Visible = copies
	S.drawBar()
end

function S.show(item)
	local nd = Inv.GetItemData(item)
	if nd then
		nd.StackID = stackOf(item)
		S.picking = true
		pcall(env.inspectInventoryItem, nd)
		S.picking = false
	end
end

-- names OriginInfo has not looked up (it only knows your own items)
local asked = {}
local function lookUp(groups)
	local o, ids = G.SB2OriginInfoState, {}
	if type(o) ~= 'table' or type(o.names) ~= 'table' then
		return
	end
	for _, g in ipairs(groups) do
		if g.id > 0 and not o.names[g.id] and not asked[g.id] and #ids < 100 then
			asked[g.id] = true
			ids[#ids + 1] = g.id
		end
	end
	if #ids > 0 then
		task.spawn(function()
			local ok, got = pcall(function()
				return game:GetService('UserService'):GetUserInfosByUserIdsAsync(ids)
			end)
			for _, u in ipairs(ok and got or {}) do
				o.names[u.Id] = u.Username
			end
			S.mark = nil -- redraw with the names
		end)
	end
end

-- the item on the card, or another copy when that one is gone
local function current()
	local item = S.data and S.data.item
	if not item or item.Parent then
		return item
	end
	for _, it in ipairs(S.home and S.home:GetChildren() or {}) do
		if it.Name == item.Name then
			return it
		end
	end
end

-- S.keep: when a button in STAY was pressed. The next close is then the game's, not yours.
function stayOpen()
	local page = holder.Parent
	local main = page:FindFirstAncestor('MainFrame')
	local function pageOpen()
		return page.Visible and (not main or main.Visible)
	end
	conns[#conns + 1] = holder:GetPropertyChangedSignal('Visible'):Connect(function()
		if holder.Visible then
			return
		end
		task.defer(function() -- after every other handler of the same click, still before the next frame
			local at = S.keep
			if not S.on or not at or holder.Visible then
				return
			end
			S.keep = nil
			local item = os.clock() - at < 10 and pageOpen() and current()
			if item then
				if type(setthreadidentity) == 'function' then
					pcall(setthreadidentity, 2)
				end
				S.show(item)
			end
		end)
	end)
	for _, o in ipairs({ page, main }) do
		conns[#conns + 1] = o:GetPropertyChangedSignal('Visible'):Connect(function()
			if not pageOpen() then
				S.keep = nil
				if holder.Visible then
					pcall(env.cancelInspect)
				end
			end
		end)
	end
end
local function onPress(b, stay)
	local function press()
		S.keep = stay and os.clock() or nil
	end
	b.MouseButton1Click:Connect(press) -- both: whichever the game uses, this one is there in time
	b.Activated:Connect(press)
end

-- a short summary of everything the card shows; when it changes, the card is drawn again
local function markOf()
	local d = S.data
	local t = { tostring(d.item.Parent) }
	for i, it in ipairs(S.watch) do
		t[i + 1] = it.Parent and keyOf(it) or 'gone'
	end
	local prof = d.item.Parent and d.item.Parent.Parent
	for _, e in ipairs(prof and prof:FindFirstChild('Equip') and prof.Equip:GetChildren() or {}) do
		t[#t + 1] = e.Name .. '=' .. (e:IsA('ValueBase') and tostring(e.Value) or '') -- Equip turns into Unequip
	end
	return table.concat(t, ';') .. (S.added or 0)
end
local function follow(d, groups)
	S.data, S.watch = d, { d.item }
	for _, g in ipairs(groups) do
		for _, it in ipairs(g.items) do
			if it ~= d.item and #S.watch < 300 then
				S.watch[#S.watch + 1] = it
			end
		end
	end
	if S.addConn then
		S.addConn:Disconnect()
	end
	S.addConn = d.item.Parent and d.item.Parent.ChildAdded:Connect(function(it)
		if it.Name == d.item.Name then
			S.added = (S.added or 0) + 1
		end
	end)
	S.home, S.mark = d.item.Parent, markOf()
	if S.following then
		return
	end
	S.following = true
	local my = S.token
	task.spawn(function()
		if type(setthreadidentity) == 'function' then
			pcall(setthreadidentity, 2)
		end
		while S.on and S.token == my and holder.Visible do
			task.wait(0.4)
			if S.on and S.token == my and holder.Visible and not S.busy and S.mark ~= markOf() then
				local item = current() -- this copy left: go to another one, or close
				if item then
					S.show(item)
				else
					pcall(env.cancelInspect)
				end
			end
		end
		S.following = false
		if S.addConn then
			S.addConn:Disconnect()
			S.addConn = nil
		end
	end)
end

-- several copies at once ----------------------------------------------------------------------------------------
S.sel = {} -- item -> true
local function notify(text)
	local lib = G.SB2PlayerToolsLibrary
	if lib and type(lib.Notify) == 'function' then
		pcall(lib.Notify, lib, text, 4)
	end
end
-- the picked ones that this can be done to
local function able(what)
	local d, out, worn = S.data, {}, {}
	local prof = d and d.item.Parent and d.item.Parent.Parent
	for _, e in ipairs(prof and prof:FindFirstChild('Equip') and prof.Equip:GetChildren() or {}) do
		worn[e.Value] = true
	end
	for it in pairs(S.sel) do
		local locked = it:GetAttribute('Locked') ~= nil
		local ok = it.Parent and (what == 'Lock' and not locked or what == 'Unlock' and locked
			or what == 'Delete' and not locked and not worn[it.Value] and not d.itemref:FindFirstChild('Undeletable'))
		if ok then
			out[#out + 1] = it
		end
	end
	return out
end
S.able = able
local function drawBar()
	if not head or not head.bar then
		return
	end
	local n = 0
	for it in pairs(S.sel) do
		if it.Parent then
			n += 1
		else
			S.sel[it] = nil
		end
	end
	head.bar.Visible = S.selecting == true and S.tab == 'copies' and S.total > 1
	head.barText.Text = S.busy or n == 0 and 'Click copies to pick them' or commas(n) .. ' picked'
	for what, b in pairs(head.barButtons) do
		local can = S.busy and 0 or #able(what)
		local sure = what == 'Delete' and S.sure and S.sure.n == can
		b.Text = sure and 'Sure? ' .. commas(can) or can > 0 and what .. ' ' .. commas(can) or what
		b.TextTransparency = can > 0 and 0 or 0.6
		b.BackgroundColor3 = sure and rgb(230, 60, 60) or what == 'Delete' and DELETE or BUTTON
	end
end
local function asGame()
	if type(setthreadidentity) == 'function' then
		pcall(setthreadidentity, 2)
	end
end
S.drawBar = drawBar
local function doAll(what)
	if S.busy then
		return
	end
	local list = able(what)
	if #list == 0 then
		return
	end
	if what == 'Delete' then
		local now = os.clock()
		if not S.sure or S.sure.n ~= #list or now - S.sure.at > 5 then
			local ask = { n = #list, at = now }
			S.sure = ask
			drawBar()
			task.delay(5, function()
				if S.sure == ask then
					S.sure = nil
					drawBar()
				end
			end)
			return
		elseif now - S.sure.at < 0.5 then -- a double click is not an answer
			return
		end
		S.sure = nil
	end
	local remote = RS:FindFirstChild('Function')
	local name = S.data.name
	S.busy = what == 'Delete' and 'Deleting...' or what .. 'ing...'
	drawBar()
	task.spawn(function()
		asGame()
		local done, failed = 0, 0
		if what == 'Delete' then
			Inv.DeletingItems = true -- the game's own mark, so its Delete waits
			local ok, err = pcall(function()
				remote:InvokeServer('Equipment', { 'Delete', list, #list })
			end)
			Inv.DeletingItems = nil
			if not ok then
				S.lastError = tostring(err)
			end
			task.wait(0.3)
			for _, it in ipairs(list) do
				if it.Parent then
					failed += 1
				else
					done += 1
				end
			end
		else
			local at, left = 0, 3
			for _ = 1, 3 do -- three at a time
				task.spawn(function()
					while at < #list do
						at += 1
						local ok = pcall(function()
							remote:InvokeServer('Equipment', { what, list[at] })
						end)
						if ok then
							done += 1
						else
							failed += 1
						end
						S.busy = what .. 'ing ' .. commas(done) .. ' / ' .. commas(#list)
						pcall(drawBar)
						task.wait(0.05)
					end
					left -= 1
				end)
			end
			repeat
				task.wait(0.05)
			until left == 0
		end
		S.busy, S.sel, S.mark = nil, {}, nil
		notify(('%s %s %s%s'):format(what == 'Delete' and 'Deleted' or what .. 'ed', commas(done), name, failed > 0 and ' (' .. commas(failed) .. ' did not work)' or ''))
		pcall(UI.BuildInventoryList)
		pcall(drawBar)
	end)
end

S.doAll = doAll
function S.again() -- the same card once more, without leaving the Copies tab
	S.picking = true
	local ok, err = pcall(drawCopies, S.data)
	if not ok then
		S.lastError = tostring(err)
	end
	S.picking = false
	S.showTab()
	fitHeight()
end

function drawCopies(d)
	if not S.picking then
		S.selecting, S.sel, S.sure = false, {}, nil
		S.tab = 'stats'
		head.copies.CanvasPosition = Vector2.zero
	end
	for _, o in ipairs(head.copies:GetChildren()) do
		if o:IsA('TextButton') then
			o:Destroy()
		end
	end
	local groups
	groups, S.total = S.groups, S.count
	S.rowsHeight = 2
	drawBar()
	if S.total < 2 then
		return
	end
	local home = d.item.Parent and d.item.Parent.Parent
	if home and home.Name == LP.Name then
		S.rowsHeight += 31
		local top = new('TextButton', head.copies, {
			Name = 'Copy', Size = UDim2.new(1, 0, 0, 26), BackgroundColor3 = BUTTON, BorderSizePixel = 0, FontFace = BOLD, TextSize = 15,
			TextColor3 = TEXT, Text = S.selecting and 'Done' or 'Select several', ZIndex = 8, LayoutOrder = 0,
		})
		new('UICorner', top, { CornerRadius = UDim.new(0, 3) })
		top.Activated:Connect(function()
			if S.busy then
				return
			end
			S.selecting, S.sel, S.sure = not S.selecting, {}, nil
			S.again()
		end)
	else
		S.selecting = false
	end
	local mine = keyOf(d.item)
	for i, g in ipairs(groups) do
		local picked = 0
		for _, it in ipairs(S.selecting and g.items or {}) do
			picked += S.sel[it] and 1 or 0
		end
		local on
		if S.selecting then
			on = picked > 0
		else
			on = g.key == mine
		end
		local tags = tagsOf(g.items[1])
		local high = tags == '' and 28 or 42 -- a second line for what is special about it
		S.rowsHeight += high + 5
		local b = new('TextButton', head.copies, {
			Name = 'Copy', Size = UDim2.new(1, 0, 0, high), BackgroundColor3 = on and PICKED or BLACK, BackgroundTransparency = 0.4, BorderSizePixel = 0,
			AutoButtonColor = true, RichText = true,
			Text = safe(whoIs(g.id)) .. (tags ~= '' and '<br/><font color="#' .. MUTED:ToHex() .. '" size="14">' .. safe(tags) .. '</font>' or ''), TextColor3 = on and TITLE or TEXT, FontFace = on and BOLD or FONT, TextSize = 15, ZIndex = 8,
			TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, LayoutOrder = i,
		})
		new('UICorner', b, { CornerRadius = UDim.new(0, 3) })
		local pad = new('UIPadding', b, { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 60) })
		local count = new('TextLabel', b, {
			AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 50, 0, 0), Size = UDim2.new(0, 60, 1, 0), BackgroundTransparency = 1,
			Text = S.selecting and 'of ' .. commas(#g.items) or 'x' .. commas(#g.items), TextColor3 = MUTED, FontFace = FONT, TextSize = 16, ZIndex = 8,
			TextXAlignment = Enum.TextXAlignment.Right,
		})
		local box
		local function take(n) -- pick the first n of this row
			n = math.clamp(math.floor(n), 0, #g.items)
			for k, it in ipairs(g.items) do
				S.sel[it] = k <= n and it.Parent and true or nil
			end
			S.sure = nil
			b.BackgroundColor3 = n > 0 and PICKED or BLACK
			b.TextColor3 = n > 0 and TITLE or TEXT
			box.Text = tostring(n)
			drawBar()
		end
		if S.selecting then
			pad.PaddingRight = UDim.new(0, 104)
			count.Position, count.Size = UDim2.new(1, 94, 0, 0), UDim2.new(0, 46, 1, 0)
			box = new('TextBox', b, { -- how many of them
				AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 46, 0.5, 0), Size = UDim2.fromOffset(40, 20), BackgroundColor3 = BACK,
				BorderSizePixel = 0, FontFace = BOLD, TextSize = 15, TextColor3 = TEXT, Text = tostring(picked), ZIndex = 9, ClearTextOnFocus = true,
			})
			new('UICorner', box, { CornerRadius = UDim.new(0, 4) })
			box.FocusLost:Connect(function()
				take(tonumber(box.Text) or 0)
			end)
		end
		b.Activated:Connect(function()
			if S.selecting then
				if not S.busy then
					local all = true
					for _, it in ipairs(g.items) do
						all = all and S.sel[it] == true
					end
					take(all and 0 or #g.items)
				end
				return
			end
			if type(setthreadidentity) == 'function' then
				pcall(setthreadidentity, 2)
			end
			local pick
			for _, it in ipairs(g.items) do
				if it.Parent then
					pick = it
					break
				end
			end
			if pick then
				S.show(pick)
			end
		end)
	end
end

-- The game tints its buttons gold again on every hover, so the colour you see is a plate behind the (see-through) button.
-- look: 'line' = black with a thin outline, 'text' = only words, otherwise filled
function dress(b, x, y, w, h, color, text, look, edge)
	local left = look == 'text'
	for _, o in ipairs(b:GetChildren()) do
		if o:IsA('UITextSizeConstraint') or o:IsA('UIStroke') then
			o:Destroy()
		end
	end
	b:RemoveTag('ScaledText')
	b.AnchorPoint = Vector2.zero
	b.SizeConstraint = Enum.SizeConstraint.RelativeXY
	b.Position, b.Size = UDim2.fromOffset(x, y), UDim2.fromOffset(w, h)
	b.BackgroundTransparency, b.ZIndex, b.BorderSizePixel = 1, 8, 0
	b.TextScaled, b.TextSize, b.FontFace, b.TextColor3 = false, left and 15 or 17, left and FONT or BOLD, text
	b.TextTruncate = Enum.TextTruncate.AtEnd
	b.TextXAlignment = left and Enum.TextXAlignment.Left or Enum.TextXAlignment.Center
	if left then
		new('UIPadding', b, { PaddingLeft = UDim.new(0, 2), PaddingRight = UDim.new(0, 2) })
		b.MouseEnter:Connect(function()
			b.TextColor3 = TITLE
		end)
		b.MouseLeave:Connect(function()
			b.TextColor3 = text
		end)
		return
	end
	local plate = new('Frame', b, {
		Name = 'Plate', Size = UDim2.fromScale(1, 1), BackgroundColor3 = color, BackgroundTransparency = look == 'line' and DARK or 0, BorderSizePixel = 0, ZIndex = 7,
	})
	if look == 'line' then
		new('UIStroke', plate, { Color = edge or LINE, Thickness = 1, Transparency = 0.35 })
	else -- the darker edge under SB2's buttons
		new('Frame', plate, {
			AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, 2), BackgroundColor3 = BLACK,
			BackgroundTransparency = 0.7, BorderSizePixel = 0, ZIndex = 7,
		})
	end
	new('UICorner', plate, { CornerRadius = UDim.new(0, 3) })
	local function tint(c)
		TS:Create(plate, TweenInfo.new(0.12), { BackgroundColor3 = c }):Play()
	end
	b.MouseEnter:Connect(function()
		tint(color:Lerp(TEXT, 0.14))
	end)
	b.MouseLeave:Connect(function()
		tint(color)
	end)
end

-- the star and lock next to the X: bright when on. The button on top is the game's own; without one it only shows.
local function corner(x, id, on, b)
	local pic = new('ImageLabel', b or head.icons, {
		Size = UDim2.fromOffset(22, 22), Position = b and UDim2.fromOffset(2, 3) or UDim2.fromOffset(x + 2, PAD + 3), BackgroundTransparency = 1,
		Image = 'rbxassetid://' .. id, ImageTransparency = on and 0 or 0.65, ScaleType = Enum.ScaleType.Fit, ZIndex = 9,
	})
	if not b then
		return
	end
	local says = b.Text
	b:RemoveTag('ScaledText')
	b.AnchorPoint, b.SizeConstraint = Vector2.zero, Enum.SizeConstraint.RelativeXY
	b.Position, b.Size = UDim2.fromOffset(x, PAD), UDim2.fromOffset(26, 28)
	b.BackgroundTransparency, b.BorderSizePixel, b.ZIndex = 1, 0, 8
	b.TextTransparency, b.TextStrokeTransparency = 1, 1
	for _, o in ipairs(b:GetChildren()) do
		if o:IsA('UIStroke') then
			o:Destroy()
		end
	end
	b.MouseEnter:Connect(function()
		pic.ImageTransparency = on and 0 or 0.25
		head.tip.Text, head.tip.Visible = says, true
	end)
	b.MouseLeave:Connect(function()
		pic.ImageTransparency = on and 0 or 0.65
		if head and head.tip.Text == says then
			head.tip.Visible = false
		end
	end)
end

local function draw(d)
	style()
	local prof = d.item.Parent and d.item.Parent.Parent
	local viewing = prof ~= nil and prof.Name ~= LP.Name
	local own
	S.groups, S.count, own = groupsOf(d)
	local color = Theme.rarityColors[d.rarity] or TEXT
	if d.rarity == 'Burst' then
		color = Theme.rarityBorderColors.Burst or color -- its own colour is almost black
	end
	head.name.Text = d.name
	local kind = { ('<font color="#%s">%s</font>'):format(color:ToHex(), d.rarity or '') }
	if (tonumber(d.level) or 0) > 0 then
		kind[#kind + 1] = 'Lv. ' .. d.level
	end
	if viewing then
		kind[#kind + 1] = safe(prof.Name) .. ' has ' .. commas(own)
	else
		local more = G.SB2VisualAmounts -- made-up amounts (VisualAmounts.lua), only on your screen
		local shown = own + (type(more) == 'table' and type(more.extra) == 'function' and more.extra() or 0)
		if shown > 1 then
			kind[#kind + 1] = 'x' .. commas(shown)
		end
	end
	if d.equipped then
		kind[#kind + 1] = ('<font color="#%s">Equipped</font>'):format(GREEN:ToHex())
	end
	head.kind.Text = table.concat(kind, '  ·  ')
	head.icons:ClearAllChildren()
	local remove = {}
	for _, b in ipairs(card.Buttons:GetChildren()) do
		local what = b:IsA('TextButton') and not viewing and REMOVE[b.Text]
		if what then
			remove[what] = b
			onPress(b, true) -- it moves into a popup, so the loop below does not see it
		end
	end
	dots(d, remove)
	for _, b in pairs(remove) do -- nothing to put it in: an ordinary button
		if b.Parent == card.Buttons then
			b:SetAttribute('SB2Loose', true)
		end
	end
	-- stats: the game's own lines, one quiet size
	local any = false
	for _, o in ipairs(card.Stats:GetChildren()) do
		if o.Name == 'StatEntry' then
			any = true
			local v = o:FindFirstChild('Value')
			for _, t in ipairs({ o, v }) do
				t:RemoveTag('ScaledText')
				t:SetAttribute('ViewportScale', nil)
				t.TextScaled, t.TextSize, t.FontFace = false, t == v and 16 or 17, t == v and BOLD or FONT
			end
			o.Size, o.TextColor3 = UDim2.new(1, 0, 0, 26), MUTED
			if v then
				v.Text = commas(v.Text)
			end
		elseif o:IsA('GuiObject') and o.Name ~= 'StatSpacing' then
			any = true
		end
	end
	-- the empty gaps between the lines: small, and none after the last line
	local gaps, lastLine = {}, -math.huge
	for _, o in ipairs(card.Stats:GetChildren()) do
		if o.Name == 'StatSpacing' then
			gaps[#gaps + 1] = o
		elseif o:IsA('GuiObject') then
			lastLine = math.max(lastLine, o.LayoutOrder)
		end
	end
	for _, o in ipairs(gaps) do
		o.Size = UDim2.new(1, 0, 0, 8)
		if o.LayoutOrder > lastLine then
			o.Visible = false
		end
	end
	S.anyStats = any
	card.Stats.CanvasPosition = Vector2.zero
	drawCopies(d)
	S.showTab()

	local main, small, info, delete, close = {}, {}, {}, nil, nil
	for _, b in ipairs(card.Buttons:GetChildren()) do
		if b:IsA('TextButton') and b.Name ~= 'SB2Card' then
			onPress(b, STAY[b.Text])
			if b.Text == 'Cancel' then
				close = b
			elseif viewing and (b.Text == 'Delete' or MAIN[b.Text] or SMALL[b.Text] or CORNER[b.Text] or REMOVE[b.Text]) then
				b.Visible = false
			elseif b.Text == 'Delete' then
				delete = b
			elseif MAIN[b.Text] then
				main[#main + 1] = b
			elseif CORNER[b.Text] then
				local c = CORNER[b.Text]
				corner(W - PAD - 28 - (c[1] == 5078542968 and 36 or 66), c[1], c[2], b)
			elseif SMALL[b.Text] or b:GetAttribute('SB2Loose') then
				small[#small + 1] = b
			elseif d.skin and b.Text:find('^Aura:') then
				b.Visible = false -- the chip at the top says it already
			else
				info[#info + 1] = b
			end
		end
	end
	if viewing then
		for attr, at in pairs({ Favorited = { 36, 5078542968 }, Locked = { 66, 691319439 } }) do
			if d.item:GetAttribute(attr) then
				corner(W - PAD - 28 - at[1], at[2], true)
			end
		end
	end
	local w, y = W - RIGHT - PAD, TOP
	local half = (w - 6) / 2
	local function pairs2(list, h, first)
		for i, b in ipairs(list) do
			local last = i == #list and i % 2 == 1
			dress(b, RIGHT + (i % 2 == 0 and half + 6 or 0), y, last and w or half, h, first and i == 1 and GOLD or BLACK, first and i == 1 and BLACK or TEXT, not (first and i == 1) and 'line' or nil)
			if #b.Text > 13 and not last then
				b.TextSize = 14
			end
			if i % 2 == 0 or last then
				y += h + 6
			end
		end
	end
	pairs2(main, 38, true)
	pairs2(small, 32)
	for _, b in ipairs(info) do
		dress(b, RIGHT, y, w, 24, BLACK, MUTED, 'text')
		y += 28
	end
	if delete then
		dress(delete, RIGHT, y, w, 32, BLACK, RED, 'line', DELETE)
	end
	S.delete = delete
	S.rightEnd = delete and math.min(y + 42, H - PAD) or y - 6
	if S.close then
		S.close:Destroy()
		S.close = nil
	end
	if not close then -- someone else's inventory has no Cancel
		close = new('TextButton', card.Buttons, { Text = 'X', AutoButtonColor = false })
		S.close = close
		close.Activated:Connect(function()
			S.keep = nil
			env.cancelInspect()
		end)
	end
	dress(close, W - PAD - 28, PAD, 28, 28, Color3.fromHex('b80000'), TEXT)
	close.Text = 'X'
	fitHeight()
	lookUp(S.groups)
	follow(d, S.groups)
end
S.draw = draw

local function undo()
	if env and original and env.inspectInventoryItem ~= original then
		env.inspectInventoryItem = original
	end
	if Inv and G.SB2ItemCardDelete and Inv.AwaitDeleteAmount ~= G.SB2ItemCardDelete then
		Inv.AwaitDeleteAmount = G.SB2ItemCardDelete
	end
	if holder and holder.Visible then
		pcall(env.cancelInspect)
	end
	for _, c in ipairs(conns) do
		c:Disconnect()
	end
	if S.addConn then
		S.addConn:Disconnect()
		S.addConn = nil
	end
	S.following = false
	if S.close then
		S.close:Destroy()
		S.close = nil
	end
	for _, o in ipairs(S.popups or {}) do
		o:Destroy()
	end
	S.popups = nil
	for _, o in ipairs(made) do
		o:Destroy()
	end
	if S.list and card then
		S.list.Parent = card.Buttons
	end
	for o, props in pairs(changed) do
		for k, v in pairs(props) do
			pcall(function()
				o[k] = v[1]
			end)
		end
	end
	table.clear(conns)
	table.clear(made)
	table.clear(changed)
	head, S.list, S.delete, S.rightEnd, S.ready = nil, nil, nil, nil, false
end

local function giveUp(why)
	S.lastError = tostring(why)
	warn('[ItemCard] ' .. S.lastError)
	S.on = false
	S.token += 1
	undo()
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
		repeat -- never load the game's own code before the game has
			ui = PG:FindFirstChild('CardinalUI')
			if not (ui and ui.Enabled) then
				task.wait(1)
			end
			if not S.on or S.token ~= my then
				return
			end
		until ui and ui.Enabled
		local ok, err = pcall(function()
			local home = RS.CardinalClient.MainModule.Services.UI
			UI, Inv = require(home), require(home.Inventory)
			Theme = require(home.Theme)
			pcall(function()
				Bless = require(RS.Shared.Library.Blessings)
			end)
			for _, f in pairs(UI) do
				if type(f) == 'function' and type(rawget(getfenv(f), 'inspectInventoryItem')) == 'function' then
					env = getfenv(f)
					break
				end
			end
			assert(env, 'the item window was not found')
			G.SB2ItemCardOrig = G.SB2ItemCardOrig or env.inspectInventoryItem
			original = G.SB2ItemCardOrig
			holder = ui.PlayerUI.MainFrame.TabFrames.InventoryFrame.ItemOptionsFrame
			card = holder.Options
			if not S.on or S.token ~= my then
				return
			end
			env.inspectInventoryItem = function(d)
				if type(setthreadidentity) == 'function' then
					pcall(setthreadidentity, 2) -- the game's own level, or its code will not load
				end
				if not S.picking then
					S.keep = nil -- you opened another item
				end
				original(d)
				local fine, why = pcall(draw, d)
				if not fine then
					giveUp(why)
					original(d)
				end
			end
			G.SB2ItemCardDelete = G.SB2ItemCardDelete or Inv.AwaitDeleteAmount
			local delete = G.SB2ItemCardDelete
			Inv.AwaitDeleteAmount = function(d, ...)
				pcall(toFront, d)
				return delete(d, ...)
			end
			S.ready = true
		end)
		if not ok then
			giveUp(err)
		end
	end)
end

print('[ItemCard] loaded ' .. VERSION)
