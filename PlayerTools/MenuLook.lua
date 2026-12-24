-- MenuLook.lua: a cleaner look for the game's menu (the window with Inventory / Skills / Travel ...).
-- Tabs get an icon and a gold line under the open one. Travel gets a floor search, readable names and a
-- "You are here" mark. Every button is still the game's own: only looks change, and only on your screen.
-- Kept light on purpose: nothing is added to inventory slots, that once stopped the inventory from loading.
local VERSION = 'menu-look-v9-chatunder'
local G = getgenv()
if type(G.SB2MenuLook) == 'table' and type(G.SB2MenuLook.set) == 'function' then
	pcall(G.SB2MenuLook.set, false)
end
local PG = game:GetService('Players').LocalPlayer:WaitForChild('PlayerGui')
local S = { version = VERSION, on = false }
G.SB2MenuLook = S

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
	if FLOOR[name.Text] then
		local num = add('TextLabel', img, {
			AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(0.96, 0.06), Size = UDim2.fromScale(0.19, 0.19),
			BackgroundColor3 = CARD, BackgroundTransparency = 0.2, BorderSizePixel = 0, Text = 'F' .. FLOOR[name.Text],
			TextColor3 = TEXT, TextSize = 11, FontFace = BOLD, ZIndex = 5,
		})
		add('UICorner', num, { CornerRadius = UDim.new(0, 5) })
	end
	if mine then
		local tag = add('TextLabel', img, {
			Position = UDim2.fromScale(0.04, 0.06), Size = UDim2.fromScale(0.56, 0.19), BackgroundColor3 = HERE,
			BorderSizePixel = 0, Text = 'You are here', TextColor3 = rgb(8, 45, 34), TextSize = 11, FontFace = BOLD, ZIndex = 5,
		})
		add('UICorner', tag, { CornerRadius = UDim.new(0, 5) })
	end
end

local function searchBox(page, hint, pos, size)
	local box = add('TextBox', page, {
		Position = pos, Size = size, BackgroundColor3 = CARD, BorderSizePixel = 0, Text = '', PlaceholderText = hint,
		PlaceholderColor3 = MUTED, TextColor3 = TEXT, TextSize = 14, FontFace = FONT, ZIndex = 2,
		TextXAlignment = Enum.TextXAlignment.Left, ClearTextOnFocus = false,
	})
	add('UICorner', box, { CornerRadius = UDim.new(0, 6) })
	add('UIStroke', box, { Color = LINE, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
	add('UIPadding', box, { PaddingLeft = UDim.new(0, 34), PaddingRight = UDim.new(0, 10) })
	add('ImageLabel', box, {
		AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, -24, 0.5, 0), Size = UDim2.fromOffset(15, 15),
		BackgroundTransparency = 1, Image = 'rbxassetid://10734943674', ImageColor3 = MUTED, ZIndex = 3,
	})
	return box
end

-- Players and Skills: type to show only matching rows
local boxes, unhide = {}, {}
local function filterList(box, list, words)
	local hidden = {} -- only the rows we hid ourselves
	local function run()
		local q = box.Text:lower():match('^%s*(.-)%s*$')
		for _, row in ipairs(list:GetChildren()) do
			if row:IsA('GuiObject') and (row.Visible or hidden[row]) then
				local hit = q == '' or words(row):lower():find(q, 1, true) ~= nil
				hidden[row] = not hit or nil
				row.Visible = hit
			end
		end
	end
	boxes[#boxes + 1] = box
	unhide[#unhide + 1] = function()
		for row in pairs(hidden) do
			row.Visible = true
		end
	end
	on(box:GetPropertyChangedSignal('Text'), function()
		run()
		list.CanvasPosition = Vector2.zero
	end)
	on(list.ChildAdded, function()
		if box.Text ~= '' then
			task.delay(0.1, function()
				if box.Parent then
					run()
				end
			end)
		end
	end)
	on(list.ChildRemoved, function(row)
		hidden[row] = nil
	end)
end
local function textOf(row, name)
	local l = row:FindFirstChild(name, true)
	return l and l.Text or ''
end
local function addSearches(pages)
	local names = pages.PlayerList.NameList
	set(names, { Position = UDim2.fromScale(0, 0.115), Size = UDim2.fromScale(1, 0.885) })
	filterList(searchBox(pages.PlayerList, 'Search players', UDim2.fromScale(0.021, 0.028), UDim2.fromScale(0.45, 0.07)), names, function(row)
		return row.Name .. ' ' .. textOf(row, 'PlayerName') -- real name and nickname
	end)
	local skills = pages.Skills
	filterList(searchBox(skills, 'Search skills', UDim2.fromScale(0.063, 0.02), UDim2.fromScale(0.36, 0.065)), skills.Container.List, function(row)
		return row.Name .. ' ' .. textOf(row, 'SkillName')
	end)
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

local clearSearch
local function styleTravel(page)
	local list, here = page.MapList, floorHere()
	-- room for the search box above the floors
	set(list, { Position = UDim2.fromScale(0, 0.12), Size = UDim2.fromScale(0.68, 0.855) })
	local box = searchBox(page, 'Search by name or number', UDim2.fromScale(0.012, 0.028), UDim2.fromScale(0.655, 0.075))
	box.Visible = list.Visible
	boxes[#boxes + 1] = box
	on(list:GetPropertyChangedSignal('Visible'), function() -- the server list takes this spot
		box.Visible = list.Visible
	end)

	local groups = {}
	for _, head in ipairs(list:GetChildren()) do
		local group = head.Name:match('^(.+) Header$')
		group = group and list:FindFirstChild(group)
		local label = group and head:FindFirstChild('Holder') and head.Holder:FindFirstChild('HeaderLabel')
		if label then
			groups[#groups + 1] = { head = head, group = group }
			set(head.Holder, { BackgroundTransparency = 1 })
			set(label, {
				TextScaled = false, TextSize = 14, FontFace = BOLD, TextColor3 = TITLE, TextXAlignment = Enum.TextXAlignment.Left,
				Position = UDim2.new(0.5, 9, 0.5, 0),
			})
			set(label:FindFirstChildOfClass('UIStroke'), { Enabled = false })
			for _, card in ipairs(group:GetChildren()) do
				if card.Name == 'FloorTemplate' then
					styleCard(card, here)
				end
			end
		end
	end

	-- search: hide what does not match, and put everything back when the box is empty
	local before
	function clearSearch()
		for o, v in pairs(before or {}) do
			o.Visible = v
		end
		before = nil
	end
	on(box:GetPropertyChangedSignal('Text'), function()
		local q = box.Text:lower():match('^%s*(.-)%s*$')
		if q == '' then
			clearSearch()
			return
		end
		if not before then
			before = {}
			for _, g in ipairs(groups) do
				before[g.head], before[g.group] = g.head.Visible, g.group.Visible
				for _, card in ipairs(g.group:GetChildren()) do
					if card.Name == 'FloorTemplate' then
						before[card] = card.Visible
					end
				end
			end
		end
		-- a number means that floor: 1 is only floor 1, not 10 or 11 (also f11, floor 11)
		local number = tonumber(q:match('^f?l?o?o?r?%s*(%d+)$'))
		local function matches(card)
			local name = card.Holder.FloorImage.FloorName.Text
			if number and FLOOR[name] == number then
				return true
			end
			return name:lower():find(q, 1, true) ~= nil
		end
		for _, g in ipairs(groups) do
			local any = false
			for _, card in ipairs(g.group:GetChildren()) do
				if card.Name == 'FloorTemplate' then
					local hit = before[card] ~= false and matches(card)
					card.Visible = hit
					any = any or hit
				end
			end
			g.head.Visible, g.group.Visible = any, any
		end
		list.CanvasPosition = Vector2.zero
	end)

	-- friends
	local side = page.FriendTeleport
	set(side, { BackgroundColor3 = CARD, BackgroundTransparency = 0.65 })
	set(side:FindFirstChild('Title'), { Text = 'Friends in game', FontFace = BOLD, TextColor3 = TITLE })
	local friends = side.FriendList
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
		local page = pages:FindFirstChild(name)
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

-- opening: the game throws the window and every page in from far away and blurs in rough steps, which looks
-- choppy at low FPS. A short glide looks smooth at any FPS.
local TS = game:GetService('TweenService')
local GLIDE = TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local UI, gameOpen, home
local function glide(o, to)
	o.Position = to + UDim2.fromScale(0, 0.025)
	TS:Create(o, GLIDE, { Position = to }):Play()
end
local function smooth(mf)
	UI = UI or require(game:GetService('ReplicatedStorage').CardinalClient.MainModule.Services.UI)
	if type(UI.AnimateOpen) == 'function' and not gameOpen then
		gameOpen = UI.AnimateOpen
		UI.AnimateOpen = function(page)
			local to = page:GetAttribute('Position') or page.Position
			page:SetAttribute('Position', to)
			page.Visible = true
			glide(page, to)
		end
	end
	home = UI.MainFramePosition or mf.Position
	S.menu = mf
	on(mf:GetPropertyChangedSignal('Visible'), function()
		if not mf.Visible then -- next time it opens with everything showing
			for _, box in ipairs(boxes) do
				if box.Text ~= '' then
					box.Text = ''
				end
			end
		else
			task.defer(function() -- after the game has started its own
				if S.on and home then
					glide(mf, UI.MainFramePosition or home)
				end
			end)
		end
	end)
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
		gameOpen = nil
	end
	if home then
		if S.menu and S.menu.Parent then
			S.menu.Position = home
		end
		home = nil
	end
	for _, f in ipairs(unhide) do
		pcall(f)
	end
	table.clear(unhide)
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
	table.clear(boxes)
	if clearSearch then
		pcall(clearSearch)
		clearSearch = nil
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
				task.wait(1)
				if not (S.on and S.token == my) then
					return
				end
				undo()
				done = mf
				for _, step in ipairs({
					{ styleTabs, mf }, { styleTravel, page }, { smooth, mf },
					{ addSearches, mf.TabFrames }, { styleSorting, mf }, { chatUnder, mf },
					{ stylePages, mf.TabFrames, function()
						return S.on and S.token == my
					end },
				}) do
					local ok, err = pcall(step[1], step[2], step[3])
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

print('[MenuLook] loaded ' .. VERSION)
