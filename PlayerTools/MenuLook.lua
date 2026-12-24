-- MenuLook.lua: a cleaner look for the game's menu (the window with Inventory / Skills / Travel ...).
-- Tabs get an icon and a gold line under the open one. Travel gets a floor search, readable names and a
-- "You are here" mark. Every button is still the game's own: only looks change, and only on your screen.
-- Kept light on purpose: nothing is added to inventory slots, that once stopped the inventory from loading.
local VERSION = 'menu-look-v21-default'
local G = getgenv()
if type(G.SB2MenuLook) == 'table' and type(G.SB2MenuLook.set) == 'function' then
	pcall(G.SB2MenuLook.set, false)
end
local PG = game:GetService('Players').LocalPlayer:WaitForChild('PlayerGui')
local S = { version = VERSION, on = false }
G.SB2MenuLook = S
-- each part has its own toggle: look, skills, travel, tags, smooth, chat, players. Missing = on, but look is off: SB2's own style.
local PARTS = type(G.SB2MenuLookParts) == 'table' and G.SB2MenuLookParts or {}
G.SB2MenuLookParts = PARTS
local function has(part)
	if part == 'look' then
		return PARTS.look == true
	end
	return PARTS[part] ~= false
end

local rgb = Color3.fromRGB
local BACK, CARD, LINE = rgb(20, 20, 24), rgb(0, 0, 0), rgb(58, 58, 68) -- black rows: the game's own hover fades back to black
local TEXT, MUTED, GOLD, HERE = rgb(255, 255, 255), rgb(185, 186, 196), rgb(217, 166, 55), rgb(93, 202, 165)
local TITLE = rgb(243, 207, 122) -- section titles
local FONT, BOLD = Font.fromEnum(Enum.Font.Gotham), Font.fromEnum(Enum.Font.GothamMedium)

local TABS = { -- tab -> { its page, icon }
	Inventory = { 'InventoryFrame', 10709769841 },
	Skills = { 'Skills', 10734975692 },
	Locations = { 'Locations', 10734886202 },
	Players = { 'PlayerList', 10747373426 },
	CashShop = { 'CashShop', 10734952273 },
	Stats = { 'Stats', 10709770317 },
	Quests = { 'Quests', 10734943448 },
	Settings = { 'Settings' },
}

-- everything we touch, so turning it off puts the game's look back
local conns, made, changed = {}, {}, {}
local function on(signal, fn)
	conns[#conns + 1] = signal:Connect(fn)
end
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
		if c[k] == nil then
			c[k] = { o[k] }
		end
		o[k] = v
	end
end
local function add(class, parent, props)
	local o = Instance.new(class)
	o.Name = 'SB2Look'
	for k, v in pairs(props) do
		o[k] = v
	end
	o.Parent = parent
	made[#made + 1] = o
	return o
end

-- the numbers players use
local FLOOR = {
	['Virhst Woodlands'] = 1, ['Redveil Grove'] = 2, ['Avalanche Expanse'] = 3, ['Hidden Wilds'] = 4,
	['Desolate Dunes'] = 5, ['Helmfirth'] = 6, ['Entoloma Gloomlands'] = 7, ['Blooming Plateau'] = 8, ["Va' Rok"] = 9,
	['Transylvania'] = 10, ['Hypersiddia'] = 11, ['Sector - 235'] = 12,
}
local function floorHere()
	local ok, name = pcall(function()
		for _, f in ipairs(require(game:GetService('ReplicatedStorage').Database.Locations).floors) do
			if f.PlaceId == game.PlaceId then
				return f.Name
			end
		end
	end)
	return ok and name or nil
end

local function styleTabs(mf)
	local tabs, pages = mf.Tabs, mf.TabFrames
	set(mf.TabsBkg, { BackgroundColor3 = BACK, BackgroundTransparency = 0.05 })
	set(pages, { BackgroundColor3 = BACK, BackgroundTransparency = 0.06 })
	add('Frame', mf.TabsBkg, { -- hairline under the tabs
		Size = UDim2.new(1, 0, 0, 1), Position = UDim2.new(0, 0, 1, -1), BackgroundColor3 = LINE, BorderSizePixel = 0,
	})
	for _, c in ipairs(mf.Close:GetDescendants()) do
		if c:IsA('ImageLabel') then
			set(c, { ImageColor3 = MUTED })
		elseif c:IsA('TextButton') then
			set(c, { TextColor3 = MUTED, TextScaled = false, TextSize = 20 })
		end
	end
	for name, info in pairs(TABS) do
		local tab, page = tabs:FindFirstChild(name), pages:FindFirstChild(info[1])
		if tab and page then
			local label, gear = tab:FindFirstChild('Label'), tab:FindFirstChild('ImageLabel')
			local icon = gear
			if gear then
				set(gear, {
					Image = 'rbxassetid://10734950309', AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(17, 17),
				})
			end
			set(tab:FindFirstChild('Fill'), { Visible = false })
			if label then
				set(label, { TextScaled = false, FontFace = BOLD })
				icon = add('ImageLabel', tab, {
					AnchorPoint = Vector2.new(0, 0.5), BackgroundTransparency = 1, ZIndex = 2,
					Image = 'rbxassetid://' .. info[2],
				})
			end
			local line = add('Frame', tab, {
				AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 1), Size = UDim2.new(0.86, 0, 0, 2),
				BackgroundColor3 = GOLD, BorderSizePixel = 0, ZIndex = 3,
			})
			local over = false
			local function paint()
				local c = page.Visible and GOLD or over and TEXT or MUTED
				line.Visible = page.Visible
				if label then
					set(label, { TextColor3 = c })
				end
				set(icon, { ImageColor3 = c })
			end
			local function place() -- icon + word, centered together
				if not label then
					return
				end
				local h = tab.AbsoluteSize.Y
				local px, gap = math.floor(h * 0.4), 6
				set(label, { TextSize = math.clamp(math.floor(h * 0.34), 8, 20) })
				local w = label.TextBounds.X
				icon.Size = UDim2.fromOffset(px, px)
				icon.Position = UDim2.new(0.5, -math.floor((w + px + gap) / 2), 0.5, 0)
				set(label, { Position = UDim2.new(0.5, math.floor((px + gap) / 2), 0.5, 0) })
			end
			on(page:GetPropertyChangedSignal('Visible'), paint)
			on(tab.MouseEnter, function()
				over = true
				paint()
			end)
			on(tab.MouseLeave, function()
				over = false
				paint()
			end)
			on(tab:GetPropertyChangedSignal('AbsoluteSize'), place)
			if label then
				on(label:GetPropertyChangedSignal('TextBounds'), place)
			end
			paint()
			place()
		end
	end
end

local function styleCard(card, here)
	local img = card:FindFirstChild('Holder') and card.Holder:FindFirstChild('FloorImage')
	local name = img and img:FindFirstChild('FloorName')
	if not name then
		return
	end
	local mine = here ~= nil and name.Text == here
	local corner = img:FindFirstChildOfClass('UICorner')
	set(img:FindFirstChild('Shadow'), { Visible = false })
	-- a dark strip along the bottom of the picture, for the name
	local strip = add('Frame', img, {
		Size = UDim2.fromScale(1, 1), BackgroundColor3 = CARD, BorderSizePixel = 0, ZIndex = 3, Active = false,
	})
	add('UICorner', strip, { CornerRadius = corner and corner.CornerRadius or UDim.new(0, 6) })
	add('UIGradient', strip, {
		Rotation = 90,
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.69, 1),
			NumberSequenceKeypoint.new(0.7, 0.04), NumberSequenceKeypoint.new(1, 0.04),
		}),
	})
	add('UIStroke', strip, { Color = mine and HERE or LINE, Thickness = mine and 2 or 1 })
	set(name, {
		AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0.05, 0.85), Size = UDim2.fromScale(0.73, 0.17),
		TextXAlignment = Enum.TextXAlignment.Left, FontFace = BOLD, TextColor3 = TEXT, ZIndex = 5,
	})
	set(img:FindFirstChild('Servers'), {
		AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.fromScale(0.97, 0.85), Size = UDim2.fromScale(0.24, 0.24),
	})
	if mine then
		local tag = add('TextLabel', img, {
			Position = UDim2.fromScale(0.04, 0.06), Size = UDim2.fromScale(0.56, 0.19), BackgroundColor3 = HERE,
			BorderSizePixel = 0, Text = 'You are here', TextColor3 = rgb(8, 45, 34), TextSize = 11, FontFace = BOLD, ZIndex = 5,
		})
		add('UICorner', tag, { CornerRadius = UDim.new(0, 5) })
	end
end

-- the bar under the inventory: same font, and one-line names. The game colours the open category itself.
local function styleSorting(mf)
	for _, o in ipairs(mf.ItemSorting:GetDescendants()) do
		if o:IsA('TextLabel') or o:IsA('TextButton') or o:IsA('TextBox') then
			set(o, { FontFace = BOLD, TextColor3 = TEXT })
			if o.Parent.Parent.Name == 'Buttons' or o.Name == 'SearchBox' or o.Name == 'Clear' then
				set(o, { TextScaled = false, TextSize = o:IsA('TextLabel') and 11 or 13 })
				set(o, { TextWrapped = false })
			end
			if o.Parent.Name == 'Buttons' then
				set(o, { BackgroundTransparency = 0.15 })
			end
		end
	end
end

local function styleTravel(page)
	local list, here = page.MapList, floorHere()
	local groups = {}
	for _, head in ipairs(list:GetChildren()) do
		local group = head.Name:match('^(.+) Header$')
		group = group and list:FindFirstChild(group)
		local label = group and head:FindFirstChild('Holder') and head.Holder:FindFirstChild('HeaderLabel')
		if label then
			groups[#groups + 1] = { head = head, group = group }
		end
		if label and has('travel') then
			for _, card in ipairs(group:GetChildren()) do
				if card.Name == 'FloorTemplate' then
					styleCard(card, here)
				end
			end
		end
	end

	-- friends
	local side = page.FriendTeleport
	local friends = side.FriendList
	if has('tags') then
	local tags = {} -- floor name -> its tag
	for _, g in ipairs(groups) do
		for _, card in ipairs(g.group:GetChildren()) do
			local img = card.Name == 'FloorTemplate' and card.Holder.FloorImage
			if img then
				local tag = add('TextLabel', img, {
					Position = UDim2.fromScale(0.04, 0.46), Size = UDim2.fromScale(0, 0.19), AutomaticSize = Enum.AutomaticSize.X,
					BackgroundColor3 = GOLD, BorderSizePixel = 0, TextColor3 = rgb(43, 31, 5), TextSize = 11, FontFace = BOLD,
					ZIndex = 5, Visible = false, Text = '',
				})
				add('UICorner', tag, { CornerRadius = UDim.new(0, 5) })
				add('UIPadding', tag, { PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6) })
				tags[img.FloorName.Text] = tag
				local floor = FLOOR[img.FloorName.Text]
				if floor then -- top corner, or the bottom one while the game's name is at the top
					local new = has('travel')
					local num = add('TextLabel', img, {
						AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(0.96, new and 0.06 or 0.75),
						Size = UDim2.fromScale(0.19, 0.19), BackgroundColor3 = CARD, BackgroundTransparency = 0.2, BorderSizePixel = 0,
						Text = 'F' .. floor, TextColor3 = TEXT, TextSize = 11, FontFace = BOLD, ZIndex = 5,
					})
					add('UICorner', num, { CornerRadius = UDim.new(0, 5) })
				end
			end
		end
	end
	local waiting = false
	local function countFriends()
		if waiting then
			return
		end
		waiting = true
		task.delay(0.2, function() -- the game fills the rows right after adding them
			waiting = false
			local n, who = {}, {}
			for _, e in ipairs(friends:GetChildren()) do
				local loc = e.Name == 'FriendTeleportEntry' and e:FindFirstChild('LocName')
				if loc then
					n[loc.Text] = (n[loc.Text] or 0) + 1
					who[loc.Text] = e.PlayerName.Text
				end
			end
			for floor, tag in pairs(tags) do
				if tag.Parent then
					local c = n[floor] or 0
					tag.Visible = c > 0
					tag.Text = c == 1 and who[floor] or c .. ' friends'
				end
			end
		end)
	end
	countFriends()
	on(friends.ChildAdded, countFriends)
	on(friends.ChildRemoved, countFriends)
	end
	if not (has('travel') and has('look')) then -- without the new colours the friends list stays the game's own too
		return
	end
	set(side, { BackgroundColor3 = CARD, BackgroundTransparency = 0.65 })
	set(side:FindFirstChild('Title'), { Text = 'Friends in game', FontFace = BOLD, TextColor3 = TITLE })
	set(friends, { BackgroundTransparency = 1 })
	local function entry(e)
		if e.Name ~= 'FriendTeleportEntry' then
			return
		end
		set(e, { BackgroundColor3 = CARD, BackgroundTransparency = 0.15 })
		set(e:FindFirstChild('PlayerName'), { FontFace = BOLD, TextColor3 = TEXT })
		set(e:FindFirstChild('LocName'), { FontFace = FONT, TextColor3 = MUTED })
		set(e:FindFirstChild('Follow'), { BackgroundColor3 = GOLD, TextColor3 = rgb(43, 31, 5), FontFace = BOLD })
		set(e:FindFirstChild('Follow') and e.Follow:FindFirstChild('Arrow'), { Visible = false })
	end
	for _, e in ipairs(friends:GetChildren()) do
		entry(e)
	end
	on(friends.ChildAdded, function(e)
		task.defer(entry, e)
	end)
	local by = side:FindFirstChild('ByName')
	if by then
		set(by:FindFirstChild('PlayerSearch'), { BackgroundColor3 = CARD, BackgroundTransparency = 0.15 })
		local go = by:FindFirstChild('Teleport')
		if go then
			set(go, { BackgroundColor3 = GOLD, Size = UDim2.fromScale(0.8, 0.27) })
			set(go:FindFirstChild('BoxShadow'), { Visible = false })
			set(go:FindFirstChild('Label'), { TextColor3 = rgb(43, 31, 5), FontFace = BOLD })
		end
	end
end

-- the other pages: same colours and font on what is already there. Colours that mean something (rarity,
-- titles, on/off switches, store items) are left alone.
local function under(o, names, page)
	while o and o ~= page do
		if names[o.Name] then
			return true
		end
		o = o.Parent
	end
	return false
end
local LEAVE = { ToggleSlider = true, Slider = true, CosmeticTags = true, ItemEntry = true, ScriptVersion = true, FloorVersion = true }
local SIZES = { Title = 15, Goal = 13, Claim = 12, Progress = 12 } -- quest cards
local function restyle(o, page)
	if not o:IsDescendantOf(page) or o.Name == 'SB2Look' then
		return
	end
	local store = page.Name == 'CashShop'
	if o:IsA('ImageLabel') and o.Name == 'Shadow' and (page.Name == 'Settings' or page.Name == 'Quests') then
		set(o, { Visible = false })
		return
	end
	if not o:IsA('GuiObject') or under(o, LEAVE, page) then
		return
	end
	local parent = o.Parent
	if o:IsA('TextLabel') or o:IsA('TextButton') or o:IsA('TextBox') then
		if o.Text ~= '' or o:IsA('TextLabel') then
			set(o, { FontFace = BOLD })
		end
		if store then
			return
		end
		local _, sat, val = o.TextColor3:ToHSV()
		if sat < 0.1 and val > 0.6 then
			local title = o.Name == 'HeaderLabel' and parent:IsA('ImageButton') or o.Name == 'Title'
			set(o, { TextColor3 = o.Name == 'Goal' and MUTED or title and TITLE or TEXT })
		elseif o.Name == 'PlayerName' and val < 0.35 then -- a black nickname on a black row
			set(o, { TextColor3 = TEXT })
		end
		local h = o.AbsoluteSize.Y
		if o.Name == 'HeaderLabel' then
			local center = o.TextXAlignment == Enum.TextXAlignment.Center
			set(o, { TextScaled = false, TextSize = h > 0 and math.clamp(math.floor(h * 0.55), 12, 15) or 13 })
			if center then
				set(o, { TextXAlignment = Enum.TextXAlignment.Left, Position = o.Position + UDim2.fromOffset(12, 0) })
			end
			for _, x in ipairs(o:GetChildren()) do
				if x:IsA('UIStroke') or x:IsA('UIGradient') then
					set(x, { Enabled = false })
				end
			end
		elseif page.Name == 'Quests' and SIZES[o.Name] then
			set(o, { TextScaled = false, TextSize = SIZES[o.Name] })
		elseif page.Name == 'Settings' and o.Name == 'Label' and parent.Parent and parent.Parent.Name == 'SettingList' then
			set(o, { TextScaled = false, TextSize = 14 })
		elseif o.Name == 'SkillName' and parent.Name == 'Frame' then
			set(o, { TextScaled = false, TextSize = 12, TextTruncate = Enum.TextTruncate.AtEnd })
		end
		if parent.Name == 'Party' or parent.Name == 'Trade' then -- the game colours the button itself
			set(o, { TextScaled = false, TextSize = 13 })
			set(o:FindFirstChild('BoxShadow'), { Visible = false })
			return
		end
	end
	if store or o.BackgroundTransparency >= 1 or o.Name == 'Border' or o.Name == 'Fill' then
		return
	end
	local _, sat, val = o.BackgroundColor3:ToHSV()
	if sat < 0.2 and val < 0.35 then
		if o.Name == 'Bar' then
			set(o, { BackgroundColor3 = LINE })
		elseif o.BackgroundTransparency < 0.05 then
			set(o, { BackgroundColor3 = BACK })
		else
			set(o, { BackgroundColor3 = CARD, BackgroundTransparency = math.min(o.BackgroundTransparency, 0.15) })
		end
	end
end

local function stylePages(pages, alive)
	local function one(o, page)
		if not changed[o] then
			local ok, err = pcall(restyle, o, page)
			if not ok then
				S.lastError = err
			end
		end
	end
	local all = {}
	-- the game rebuilds some pages each time you open them: restyle new rows before they are first drawn
	local fresh, waiting = {}, false
	local function flush()
		local start = os.clock()
		local i = 1
		while i <= #fresh and alive() do
			one(fresh[i][1], fresh[i][2])
			i += 1
			if i % 40 == 0 and os.clock() - start > 0.015 then -- a very long list: spread over frames
				task.wait()
				start = os.clock()
			end
		end
		table.clear(fresh)
		waiting = false
	end
	for _, name in ipairs({ 'PlayerList', 'Skills', 'Quests', 'Stats', 'Settings', 'CashShop' }) do
		local page = has(name == 'Skills' and 'skills' or 'look') and pages:FindFirstChild(name) -- Skills has its own toggle
		if page then
			for _, o in ipairs(page:GetDescendants()) do
				all[#all + 1] = { o, page }
			end
			on(page.DescendantAdded, function(o)
				if o:IsA('GuiObject') then
					fresh[#fresh + 1] = { o, page }
					if not waiting then
						waiting = true
						task.defer(flush)
					end
				end
			end)
		end
	end
	task.spawn(function() -- what is there already: a little at a time, so it never causes a hitch
		for i, e in ipairs(all) do
			if not alive() then
				return
			end
			one(e[1], e[2])
			if i % 120 == 0 then
				task.wait()
			end
		end
	end)
end

-- Players: a card for everyone: picture, name, level, who is a friend or in your party, and the buttons.
-- The name, Party and Trade are the game's own; the three dots open the same little menu as a name in the chat.
local friendOf = {}
local function levelOf(profile)
	local xp = profile and profile:FindFirstChild('Stats') and profile.Stats:FindFirstChild('Exp')
	return xp and math.floor(math.max(xp.Value, 0) ^ (1 / 3) + 1e-6) or nil -- level 500 = 500 x 500 x 500 xp
end
local function partyOf(profile)
	local party = profile and profile:FindFirstChild('Party')
	local id = party and party:FindFirstChild('Id') and party.Id.Value or 0
	return id ~= 0 and id or nil, party and party:FindFirstChild('Members') and #party.Members:GetChildren() or 0
end
local function stylePlayers(pages, alive)
	local Players, profiles = game:GetService('Players'), game:GetService('ReplicatedStorage').Profiles
	local LP = Players.LocalPlayer
	local page = pages.PlayerList
	local list = page.NameList
	local cards = {}
	-- without 'Gray tabs + colors' the rows are SB2's own (one player each, its bar, font and buttons) with the picture, info and menu added
	local sb2 = not has('look')
	local SMALL = Font.new('rbxasset://fonts/families/SourceSansPro.json', Enum.FontWeight.SemiBold) -- SB2's font for small text
	local PARTY, FRIEND = sb2 and '#d3cd6e' or '#5dcaa5', sb2 and '#d3a039' or '#f3cf7a'
	local grid = list:FindFirstChildOfClass('UIGridLayout')
	local function fit()
		local two = page.AbsoluteSize.X >= 620
		set(grid, { CellPadding = UDim2.fromOffset(8, 6), CellSize = two and UDim2.new(0.5, -8, 0, 54) or UDim2.new(1, -8, 0, 54) })
	end
	if not sb2 then
		fit()
		on(page:GetPropertyChangedSignal('AbsoluteSize'), fit)
		set(list, { ScrollBarThickness = 4, ScrollBarImageColor3 = LINE })
		set(list:FindFirstChildOfClass('UIPadding'), { PaddingTop = UDim.new(0, 8), PaddingBottom = UDim.new(0, 8), PaddingLeft = UDim.new(0, 4) })
	end

	local function refresh(row, card)
		local profile = profiles:FindFirstChild(row.Name)
		local mine = row.Name == LP.Name
		local level = levelOf(profile)
		local party, size = partyOf(profile)
		local ours = party ~= nil and party == partyOf(profiles:FindFirstChild(LP.Name)) and not mine
		local friend = card.id and friendOf[card.id] == true
		local bits = { level and 'Level ' .. level or 'Loading' }
		if ours then
			bits[#bits + 1] = '<font color="' .. PARTY .. '">In your party</font>'
		elseif friend then
			bits[#bits + 1] = '<font color="' .. FRIEND .. '">Friend</font>'
		end
		if party and not ours then
			bits[#bits + 1] = size > 1 and 'Party of ' .. size or 'In a party'
		end
		local words = table.concat(bits, '  \u{00B7}  ')
		if card.info.Text ~= words then
			card.info.Text = words
		end
		if card.edge then
			card.edge.Color = ours and HERE or (friend or mine) and GOLD or LINE
		end
		local order = mine and -1 or ours and 0 or friend and 1 or 2 -- you, your party, friends, everyone else
		if row.LayoutOrder ~= order then
			set(row, { LayoutOrder = order })
		end
	end
	local function style(row)
		local holder = row:IsA('Frame') and row:FindFirstChild('Holder')
		if not holder or cards[row] or holder:FindFirstChild('SB2Look') then
			return
		end
		local who = Players:FindFirstChild(row.Name)
		local id = who and who.UserId
		local edge
		if not sb2 then
			set(holder, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = CARD, BackgroundTransparency = 0.3 })
			edge = add('UIStroke', holder, { Color = LINE, Thickness = 1, Transparency = 0.35, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
		end
		local face = add('ImageLabel', holder, {
			AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 8, 0.5, 0), Size = UDim2.fromOffset(40, 40), BackgroundColor3 = sb2 and CARD or LINE,
			BackgroundTransparency = 0.4, BorderSizePixel = 0, ZIndex = 2,
			Image = id and ('rbxthumb://type=AvatarHeadShot&id=%d&w=150&h=150'):format(id) or '',
		})
		add('UICorner', face, { CornerRadius = UDim.new(1, 0) })
		if sb2 then
			face.SizeConstraint, face.Size = Enum.SizeConstraint.RelativeYY, UDim2.fromScale(0.84, 0.84)
		end
		local mine = row.Name == LP.Name
		local room = mine and 66 or 218 -- what the picture and the buttons need
		local name = holder.PlayerName
		if sb2 then
			set(name, { Position = UDim2.new(0, 52, 0.06, 0), Size = UDim2.new(0.62, -60, 0.5, 0), TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 2 })
		else
			set(name, {
				Position = UDim2.fromOffset(58, 8), Size = UDim2.new(1, -room, 0, 20), TextScaled = false, TextSize = 15, FontFace = BOLD,
				TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 2,
			})
		end
		local _, sat, val = name.TextColor3:ToHSV()
		if sat < 0.1 or val < 0.35 then
			set(name, { TextColor3 = TEXT })
		end
		local badge = name:FindFirstChild('VerifiedBadge')
		if badge then
			set(badge, { Position = UDim2.new(0, name.TextBounds.X + 5, 0.5, -7), Size = UDim2.fromOffset(14, 14) })
		end
		local info = add('TextLabel', holder, {
			Position = UDim2.fromOffset(58, 28), Size = UDim2.new(1, -room, 0, 16), BackgroundTransparency = 1, RichText = true, Text = '',
			TextSize = 12, FontFace = sb2 and SMALL or FONT, TextColor3 = sb2 and Color3.fromHex('dfdfdf') or MUTED, TextXAlignment = Enum.TextXAlignment.Left,
			TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 2,
		})
		if sb2 then -- under the name, and smaller when the window is
			info.Position, info.Size = UDim2.new(0, 52, 0.54, 0), UDim2.new(0.62, -60, 0.4, 0)
			info.TextScaled = true
			add('UITextSizeConstraint', info, { MaxTextSize = 16, MinTextSize = 7 })
		end
		local buttons = holder:FindFirstChild('Buttons')
		if buttons and not mine then
			if sb2 then
				set(buttons:FindFirstChildOfClass('UIListLayout'), { HorizontalAlignment = Enum.HorizontalAlignment.Right })
			else
				set(buttons, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0), Size = UDim2.fromOffset(146, 28) })
				set(buttons:FindFirstChildOfClass('UIListLayout'), { Padding = UDim.new(0, 5) })
			end
			for i, k in ipairs({ 'Party', 'Trade' }) do
				local b = buttons:FindFirstChild(k)
				if b then
					set(b, { LayoutOrder = i })
				end
				if b and sb2 then
					set(b, { Size = UDim2.fromScale(0.3, 1) })
				elseif b then
					set(b, { Size = UDim2.new(0, 55, 1, 0) })
					set(b:FindFirstChild('BoxShadow'), { Visible = false })
					local l = b:FindFirstChild('Label')
					if l then
						set(l, { Size = UDim2.new(1, -6, 0, 14), TextScaled = true, FontFace = BOLD, TextWrapped = true })
						add('UITextSizeConstraint', l, { MaxTextSize = 13, MinTextSize = 7 })
					end
				end
			end
			local more = add('TextButton', buttons, {
				Size = sb2 and UDim2.fromScale(0.09, 1) or UDim2.new(0, 26, 1, 0), LayoutOrder = 3, BackgroundColor3 = sb2 and Color3.fromHex('8f6b24') or LINE, BackgroundTransparency = sb2 and 0 or 0.2, BorderSizePixel = 0,
				Text = '\u{2022}\u{2022}\u{2022}', TextSize = 11, FontFace = BOLD, TextColor3 = TEXT, AutoButtonColor = true, ZIndex = 3,
			})
			add('UICorner', more, { CornerRadius = UDim.new(0, sb2 and 3 or 6) })
			local shadow = sb2 and buttons:FindFirstChild('Trade') and buttons.Trade:FindFirstChild('BoxShadow')
			if shadow then
				shadow:Clone().Parent = more
			end
			more.Activated:Connect(function()
				local menu = G.SB2ChatNameMenu
				if type(menu) == 'table' and type(menu.open) == 'function' then
					local at = more.AbsolutePosition
					-- opened after this click is over, or the click itself closes it again
					task.defer(function()
						if type(setthreadidentity) == 'function' then
							pcall(setthreadidentity, 8)
						end
						menu.open(row.Name, at.X - 144, at.Y)
					end)
				end
			end)
			more.Visible = type(G.SB2ChatNameMenu) == 'table'
		end
		local card = { info = info, edge = edge, id = id }
		cards[row] = card
		refresh(row, card)
		if id and not mine and friendOf[id] == nil then
			task.spawn(function()
				local ok, yes = pcall(LP.IsFriendsWith, LP, id)
				if ok then
					friendOf[id] = yes
				end
				if alive() and row.Parent then
					refresh(row, card)
				end
			end)
		end
	end
	local function safely(row)
		local ok, err = pcall(style, row)
		if not ok then
			S.lastError = err
		end
	end
	for _, row in ipairs(list:GetChildren()) do
		safely(row)
	end
	on(list.ChildAdded, function(row)
		task.defer(safely, row)
	end)
	on(list.ChildRemoved, function(row)
		cards[row] = nil
	end)
	local function all()
		for row, card in pairs(cards) do
			pcall(refresh, row, card)
		end
	end
	on(page:GetPropertyChangedSignal('Visible'), all)
	task.spawn(function() -- levels and parties, only while you are looking at the page
		while alive() and list.Parent do
			if page.Visible and pages.Parent.Visible then
				all()
			end
			task.wait(2)
		end
	end)
end

-- opening: the game slides the window in for half a second. The menu holds ~10,000 pieces and every frame it
-- moves they are all laid out again (20-100 ms a frame), so it opens in place instead. A tween with no length
-- also cancels the game's own one.
local TS = game:GetService('TweenService')
local AT_ONCE = TweenInfo.new(0)
local UI, gameOpen, home
local gameToggle
local RISE = UDim2.fromScale(0, 0.15) -- the game starts the window this much higher
local function smooth(mf)
	UI = UI or require(game:GetService('ReplicatedStorage').CardinalClient.MainModule.Services.UI)
	home = UI.MainFramePosition or mf.Position
	S.menu = mf
	if not gameOpen then
		gameOpen = UI.AnimateOpen
		UI.AnimateOpen = function(page)
			local to = page:GetAttribute('Position') or page.Position
			page:SetAttribute('Position', to)
			if page.Position ~= to then
				page.Position = to
			end
			page.Visible = true
		end
		gameToggle = UI.ToggleMenu
		UI.ToggleMenu = function(...)
			local m, at = S.menu, home
			if not (at and m and m.Parent) or m.Visible then
				return gameToggle(...)
			end
			-- told that its place is lower, the game "moves" the window to where it already is: nothing to lay out
			UI.MainFramePosition = at + RISE
			local r = table.pack(pcall(gameToggle, ...))
			UI.MainFramePosition = at
			TS:Create(m, AT_ONCE, { Position = at }):Play()
			if not r[1] then
				error(r[2], 0)
			end
			return table.unpack(r, 2, r.n)
		end
	end
	if not mf.Visible and mf.Position ~= home then
		mf.Position = home
	end
	set(game:GetService('Lighting'):FindFirstChild('MenuBlur'), { Enabled = false })
end

-- the game draws the chat on top of the menu: move the whole chat a layer down, so the menu covers it
local DOWN = 100
local chatBox
local function lower(o)
	if o:IsA('GuiObject') and o.ZIndex > -DOWN / 2 then -- not twice (some lines copy a lowered one)
		o.ZIndex -= DOWN
	end
end
local function chatUnder(mf)
	chatBox = mf.Parent:FindFirstChild('Chat')
	if not chatBox then
		return
	end
	lower(chatBox)
	for _, o in ipairs(chatBox:GetDescendants()) do
		lower(o)
	end
	on(chatBox.DescendantAdded, function(o)
		lower(o)
		task.defer(lower, o) -- again, if its layer was set after it was added
	end)
end

local function undo()
	if gameOpen then
		UI.AnimateOpen = gameOpen
		UI.ToggleMenu = gameToggle
		gameOpen, gameToggle = nil, nil
	end
	if home then
		if S.menu and S.menu.Parent then
			S.menu.Position = home
		end
		home = nil
	end
	if chatBox then
		local t = chatBox:GetDescendants()
		t[#t + 1] = chatBox
		for _, o in ipairs(t) do
			if o:IsA('GuiObject') and o.ZIndex <= -DOWN / 2 then
				o.ZIndex += DOWN
			end
		end
		chatBox = nil
	end
	for _, c in ipairs(conns) do
		c:Disconnect()
	end
	for _, o in ipairs(made) do
		changed[o] = nil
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
	table.clear(made)
	table.clear(changed)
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
		return
	end
	task.spawn(function()
		local done
		while S.on and S.token == my do
			local ui = PG:FindFirstChild('CardinalUI')
			local mf = ui and ui:FindFirstChild('PlayerUI') and ui.PlayerUI:FindFirstChild('MainFrame')
			local page = mf and mf:FindFirstChild('TabFrames') and mf.TabFrames:FindFirstChild('Locations')
			-- the game builds the floor cards a little after the menu itself
			if mf ~= done and page and page.MapList:FindFirstChild('Main') and page.MapList.Main:FindFirstChild('FloorTemplate') then
				if S.ready ~= mf then
					task.wait(1)
				end
				if not (S.on and S.token == my) then
					return
				end
				undo()
				done = mf
				S.ready = mf
				for _, step in ipairs({
					{ 'look', styleTabs, mf }, { 'any', styleTravel, page }, { 'smooth', smooth, mf },
					{ 'look', styleSorting, mf },
					{ 'chat', chatUnder, mf },
					{ 'any', stylePages, mf.TabFrames, function()
						return S.on and S.token == my
					end },
					{ 'players', stylePlayers, mf.TabFrames, function()
						return S.on and S.token == my and done == mf
					end },
				}) do
					local ok, err = true, nil
					if has(step[1]) then
						ok, err = pcall(step[2], step[3], step[4])
					end
					if not ok then
						S.lastError = err
						warn('[MenuLook] ' .. tostring(err))
					end
				end
			end
			for o in pairs(changed) do -- forget rows the game has thrown away
				if o.Parent == nil then
					changed[o] = nil
				end
			end
			task.wait(2)
		end
	end)
end

function S.setPart(part, want)
	want = want ~= false
	if has(part) == want then
		return
	end
	PARTS[part] = want
	S.redo = (S.redo or 0) + 1
	local my = S.redo
	task.delay(0.05, function() -- several at once (settings loading) = one rebuild
		if S.redo == my and S.on then
			S.set(false)
			S.set(true)
		end
	end)
end

print('[MenuLook] loaded ' .. VERSION)
