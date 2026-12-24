-- SkillBarRows.lua: every skill you have on the skill bar, in two rows (the ones without a key come last).
-- The game shows 12 at most, in one line. Extra slots work like the game's own: click, key label, cooldown.
-- Drag a skill (or hold it for a moment) to move it. The order is saved in workspace/SkillBarOrder.json.
-- On the right, drag the line to move the whole bar; double-click the line to put it back. Saved in workspace/SkillBarPlace.json.
-- On the right (S.setVertical): two rows, or two columns (S.setDown), in the bottom right corner, with the line the menu has
-- beside its page between them. The icons get smaller when they do not fit, and only then there are more rows or columns.
-- The small tab on the right edge of the screen slides it away and back (S.hide); the skill keys keep working.
-- The button with the dots under that tab goes to the next layout: rows, columns, block of three columns.
-- With the two rows off, the game's own one-line bar stays and can still be dragged.
local VERSION = 'skillbar-rows-v18-lookbutton'
local G = getgenv()
if type(G.SB2SkillBarRows) == 'table' and type(G.SB2SkillBarRows.set) == 'function' then
	pcall(G.SB2SkillBarRows.stop or G.SB2SkillBarRows.set, false)
end
local PG = game:GetService('Players').LocalPlayer:WaitForChild('PlayerGui')
local MM = game:GetService('ReplicatedStorage').CardinalClient.MainModule
local GAME_SLOTS, SLOT, PAD, ONE_ROW, HOLD = 12, 50, 5, 7, 0.2
local S = { version = VERSION, on = false, rows = false, count = 0, vertical = G.SB2SkillBarVertical ~= false, down = G.SB2SkillBarDown == true, block = G.SB2SkillBarBlock == true }
G.SB2SkillBarRows = S

local function getBar()
	local ui = PG:FindFirstChild('CardinalUI')
	local pui = ui and ui:FindFirstChild('PlayerUI')
	local bar = pui and pui:FindFirstChild('HotkeyBar')
	return bar, bar and bar:FindFirstChild('Skills')
end

local function newSlot(skills, i)
	local s = skills.Skill1:Clone()
	s.Name = 'Skill' .. i
	s.Text = ''
	s.Visible = false
	s:SetAttribute('SB2Extra', true)
	local sel = s:FindFirstChild('Selector')
	if sel then
		sel:Destroy()
	end
	pcall(function()
		s.Frame.Timer.Visible = false
		s.Frame.Cooldown.ImageTransparency = 1
	end)
	s.Parent = skills
	pcall(function()
		require(MM.Library.SquishingButton).new(s, s.Frame) -- the game's press animation
	end)
	s.Activated:Connect(function()
		if s.Text ~= '' then
			require(MM.Services.Skills).UseSkill(s.Text)
		end
	end)
	return s
end

-- your own order: skill name -> place
local ORDER_FILE = 'SkillBarOrder.json'
local Http = game:GetService('HttpService')
local place = {}
pcall(function()
	if isfile(ORDER_FILE) then
		for i, n in ipairs(Http:JSONDecode(readfile(ORDER_FILE))) do
			place[n] = i
		end
	end
end)
local function slotsInOrder(skills)
	local t = {}
	for _, s in ipairs(skills:GetChildren()) do
		if s:IsA('TextButton') and s.Visible then
			t[#t + 1] = s
		end
	end
	table.sort(t, function(a, b)
		return a.LayoutOrder < b.LayoutOrder
	end)
	return t
end

-- where you dragged the whole bar: how far from its corner, as a part of the screen
local PLACE_FILE = 'SkillBarPlace.json'
local places = { across = { x = 0, y = 0 }, down = { x = 0, y = 0 } } -- rows and columns each have their own
pcall(function()
	if isfile(PLACE_FILE) then
		local t = Http:JSONDecode(readfile(PLACE_FILE))
		for k, v in pairs({ across = t.rows and t or t.across, down = t.down }) do
			places[k].x, places[k].y = tonumber(v.x) or 0, tonumber(v.y) or 0
		end
		places.hidden = t.hidden == true
	end
end)
local shift = S.down and places.down or places.across
S.hidden = places.hidden == true

local drag -- { slot, name, ghost }, or { move } for the whole bar
local function endDrag(save)
	local d = drag
	drag = nil
	if not d then
		return
	end
	if d.move then
		pcall(writefile, PLACE_FILE, Http:JSONEncode(places))
		return
	end
	if d.ghost then
		d.ghost:Destroy()
	end
	pcall(function()
		d.slot.Frame.Visible = true
	end)
	if not d.ghost then
		return
	end
	task.delay(0.15, function() -- after the click event, so letting go does not cast it
		if d.slot.Parent and d.slot.Text == '' and d.token == S.fill then
			d.slot.Text = d.name
		end
	end)
	if save then
		local names, seen = {}, {}
		for _, s in ipairs(slotsInOrder(d.slot.Parent)) do
			local n = s == d.slot and d.name or s.Text
			names[#names + 1] = n
			seen[n] = true
		end
		local rest = {} -- skills not on the bar right now keep their place after these
		for n in pairs(place) do
			if not seen[n] then
				rest[#rest + 1] = n
			end
		end
		table.sort(rest, function(a, b)
			return place[a] < place[b]
		end)
		table.move(rest, 1, #rest, #names + 1, names)
		table.clear(place)
		for i, n in ipairs(names) do
			place[n] = i
		end
		pcall(writefile, ORDER_FILE, Http:JSONEncode(names))
	end
end

local function slotAt(skills, x, y)
	for _, s in ipairs(slotsInOrder(skills)) do
		local p, z = s.AbsolutePosition, s.AbsoluteSize
		if x >= p.X and x <= p.X + z.X and y >= p.Y and y <= p.Y + z.Y then
			return s
		end
	end
	return nil
end

local function startDrag(slot, x, y)
	local gui = Instance.new('ScreenGui')
	gui.Name = 'SB2SkillDrag'
	gui.DisplayOrder = 999
	gui.ResetOnSpawn = false
	local icon = Instance.new('ImageLabel')
	icon.Name = 'Icon'
	icon.AnchorPoint = Vector2.new(0.5, 0.5)
	icon.Size = UDim2.fromOffset(SLOT + 6, SLOT + 6)
	icon.Position = UDim2.fromOffset(x, y)
	icon.BackgroundColor3 = Color3.fromRGB(20, 20, 24)
	icon.BorderSizePixel = 0
	icon.Image = slot.Frame.Icon.Image
	icon.Parent = gui
	local c = Instance.new('UICorner')
	c.CornerRadius = UDim.new(0, 5)
	c.Parent = icon
	gui.Parent = type(gethui) == 'function' and gethui() or PG
	drag.ghost = gui
	drag.token = S.fill
	slot.Text = '' -- the game ignores clicks on a slot without a name
	slot.Frame.Visible = false
end

local function moveDrag(x, y)
	local d = drag
	d.ghost.Icon.Position = UDim2.fromOffset(x, y)
	local skills = d.slot.Parent
	if not skills then
		return
	end
	local over = slotAt(skills, x, y)
	if not over or over == d.slot then
		return
	end
	local t = slotsInOrder(skills)
	local to = table.find(t, over)
	table.remove(t, table.find(t, d.slot))
	table.insert(t, to, d.slot)
	for i, s in ipairs(t) do
		s.LayoutOrder = i
	end
end

local UIS = game:GetService('UserInputService')
local conns = {}
local lastGrab = 0
local function grab(bar, input) -- the line: moves the whole bar
	local line = bar:FindFirstChild('SB2SkillSpacer')
	local grip = line and line.Visible and line:FindFirstChild('Grip')
	if not grip then
		return
	end
	local p, z, at = grip.AbsolutePosition, grip.AbsoluteSize, input.Position
	if at.X < p.X or at.X > p.X + z.X or at.Y < p.Y or at.Y > p.Y + z.Y then
		return
	end
	if os.clock() - lastGrab < 0.35 then
		shift.x, shift.y = 0, 0
		S.layout()
	end
	lastGrab = os.clock()
	drag = { move = true, input = input, x = at.X, y = at.Y, fromX = shift.x, fromY = shift.y }
end
local function hookInput()
	conns[1] = UIS.InputBegan:Connect(function(input)
		if input.UserInputType ~= Enum.UserInputType.MouseButton1 and input.UserInputType ~= Enum.UserInputType.Touch then
			return
		end
		local bar, skills = getBar()
		if G.SB2SkillBarDrag == false or drag or not (skills and bar.Visible and skills.Visible) then
			return
		end
		local slot = slotAt(skills, input.Position.X, input.Position.Y)
		if not slot then
			grab(bar, input)
			return
		elseif slot.Text == '' then
			return
		end
		local d = { slot = slot, name = slot.Text, input = input, x = input.Position.X, y = input.Position.Y }
		d.startX, d.startY = d.x, d.y
		drag = d
		task.delay(HOLD, function()
			if drag == d and not d.ghost and slot.Text == d.name then
				startDrag(slot, d.x, d.y)
			end
		end)
	end)
	conns[2] = UIS.InputChanged:Connect(function(input)
		if not drag or input.UserInputType ~= Enum.UserInputType.MouseMovement and input ~= drag.input then
			return
		end
		if drag.move then
			local _, skills = getBar()
			local screen = skills and skills.Parent.Parent.AbsoluteSize
			if screen and screen.X > 0 and screen.Y > 0 then
				shift.x = drag.fromX + (input.Position.X - drag.x) / screen.X
				shift.y = drag.fromY + (input.Position.Y - drag.y) / screen.Y
				S.layout()
			end
			return
		end
		drag.x, drag.y = input.Position.X, input.Position.Y
		if not drag.ghost and drag.slot.Text == drag.name and math.abs(drag.x - drag.startX) + math.abs(drag.y - drag.startY) > 8 then
			startDrag(drag.slot, drag.x, drag.y) -- no need to hold first
		end
		if drag.ghost then
			moveDrag(drag.x, drag.y)
		end
	end)
	conns[3] = UIS.InputEnded:Connect(function(input)
		if drag and input.UserInputType == drag.input.UserInputType then
			endDrag(true)
		end
	end)
end

-- layout: remember the game's values once, put them back when turned off
local saved
local spacer, tab, look
local Tween = game:GetService('TweenService')
local slides = {} -- running slides
local function stopSlides()
	for _, t in ipairs(slides) do
		t:Cancel()
	end
	table.clear(slides)
end
local SIDE, TAB = 26, 16 -- from the right edge of the screen (the tab is there), how wide the tab is
local EDGE, SPACE, SMALLEST, WIDE = 12, 10, 30, 1.25 -- from the other edges of the screen, from the line, smallest icon, how much wider than tall
local BROAD, TALL = 0.6, 0.8 -- how much of the width rows may take (the chat is on the left), and of the height columns may (the party list is above)
local notice -- { o, pos }: the game's double XP and combat notices, in the same corner
local function dropNotice()
	if notice then
		pcall(function()
			notice.o.Position = notice.pos
		end)
		notice = nil
	end
end
local FADE = NumberSequence.new({ -- see-through at both ends, like the game's lines
	NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.25, 0), NumberSequenceKeypoint.new(0.75, 0), NumberSequenceKeypoint.new(1, 1),
})
local function paintSpacer() -- SAO: the plain white line beside the menu's page. Others: SB2's fading line in the theme's colour
	if not spacer then
		return
	end
	local theme = G.SB2MenuTheme
	local colors = type(theme) == 'table' and theme.on and type(theme.colors) == 'table' and theme.colors
	local sao = colors and colors.light == true
	spacer.BackgroundColor3 = sao and Color3.new(1, 1, 1) or colors and colors.accent or Color3.fromHex('d3a039')
	spacer.Fade.Enabled = not sao
	if tab then
		tab.Line.Color = spacer.BackgroundColor3
		look.Line.Color = spacer.BackgroundColor3
	end
end
local function dropSpacer()
	stopSlides()
	if tab then
		tab:Destroy()
		look:Destroy()
		tab, look = nil, nil
	end
	if spacer then
		spacer:Destroy()
		spacer = nil
	end
end
local function column(bar, skills, list, n)
	local pui = bar.Parent
	local first = skills:FindFirstChild('Skill1')
	local zoom = first and first.AbsoluteSize.Y / SLOT or 1 -- in case the game scales its screen
	if zoom <= 0 then
		zoom = 1
	end
	local sw, sh = pui.AbsoluteSize.X / zoom, pui.AbsoluteSize.Y / zoom
	local slide = S.sliding and spacer and spacer.Parent == bar
	S.sliding = false
	stopSlides()
	local function put(o, pos)
		if slide then
			local t = Tween:Create(o, TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Position = pos })
			slides[#slides + 1] = t
			t:Play()
		else
			o.Position = pos
		end
	end
	local down = S.down
	local lines = n > ONE_ROW and (down and S.block and 3 or 2) or 1 -- rows, or columns when it goes down
	local each = math.max(1, math.ceil(n / lines))
	local room = (down and sh * TALL or sw * BROAD) + PAD
	local size = math.clamp(math.floor((room / each - PAD) / (down and 1 or WIDE)), SMALLEST, SLOT)
	local wide = math.floor(size * WIDE + 0.5)
	lines = math.max(lines, math.ceil(n / math.max(1, math.floor(room / ((down and size or wide) + PAD)))))
	each = math.max(1, math.ceil(n / lines))
	local gap = lines == 2 and SPACE * 2 + 2 or PAD -- two: room for the line between them
	local w, h
	if down then
		w, h = lines * (wide + gap) - gap, each * (size + PAD) - PAD
	else
		w, h = each * (wide + PAD) - PAD, lines * (size + gap) - gap
	end
	for _, s in ipairs(skills:GetChildren()) do
		if s:IsA('TextButton') then
			s.Size = UDim2.fromOffset(wide, size)
			pcall(function()
				s.Frame.Icon.ScaleType = Enum.ScaleType.Crop -- fills the wider box without stretching
			end)
		end
	end
	list.FillDirection = down and Enum.FillDirection.Vertical or Enum.FillDirection.Horizontal
	list.HorizontalAlignment, list.VerticalAlignment = Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Top
	local apart, none = Enum.UIFlexAlignment.SpaceBetween, Enum.UIFlexAlignment.None -- pushes the two rows or columns apart
	list.HorizontalFlex = down and lines == 2 and apart or none
	list.VerticalFlex = not down and lines == 2 and apart or none
	local right = (pui.AbsolutePosition.X + pui.AbsoluteSize.X - bar.AbsolutePosition.X) / zoom - SIDE
	local middle = (pui.AbsolutePosition.Y + pui.AbsoluteSize.Y - bar.AbsolutePosition.Y) / zoom - EDGE - (h + 1) / 2 -- so its bottom is in the corner
	local dx = math.clamp(shift.x * sw, math.min(0, w + SIDE + EDGE + SPACE - sw), 0) -- never off the screen
	local dy = math.clamp(shift.y * sh, math.min(0, h + EDGE * 2 + SPACE - sh), 0)
	shift.x, shift.y = dx / math.max(sw, 1), dy / math.max(sh, 1)
	local edge = right + SIDE
	right, middle = right + dx, middle + dy
	if S.hidden then
		right = edge + w + SPACE * 2 -- past the right edge
	end
	skills.AnchorPoint = Vector2.new(1, 0.5)
	put(skills, UDim2.fromOffset(right, middle))
	skills.Size = UDim2.fromOffset(w + 1, h + 1) -- 1 to spare, or rounding starts another row
	if not spacer or spacer.Parent ~= bar then
		dropSpacer()
		spacer = Instance.new('Frame') -- in the bar, not in Skills: the list there would give it a place
		spacer.Name = 'SB2SkillSpacer'
		spacer:SetAttribute('SB2NoTheme', true)
		spacer.AnchorPoint = Vector2.new(1, 0.5)
		spacer.BorderSizePixel = 0
		spacer.ZIndex = 6
		local fade = Instance.new('UIGradient')
		fade.Name, fade.Transparency = 'Fade', FADE
		fade.Parent = spacer
		local grip = Instance.new('TextButton') -- what you drag; also keeps the click from the game
		grip.Name, grip.Text, grip.AutoButtonColor = 'Grip', '', false
		grip.BackgroundTransparency, grip.BorderSizePixel = 1, 0
		grip.AnchorPoint, grip.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5)
		grip.ZIndex = 7
		grip.Parent = spacer
		spacer.Parent = bar
		tab = Instance.new('TextButton')
		tab.Name = 'SB2SkillTab'
		tab:SetAttribute('SB2NoTheme', true)
		tab.AnchorPoint, tab.Size = Vector2.new(1, 0.5), UDim2.fromOffset(TAB, 52)
		tab.BackgroundColor3, tab.BackgroundTransparency, tab.BorderSizePixel = Color3.new(0, 0, 0), 0.4, 0
		tab.AutoButtonColor, tab.ZIndex = false, 8
		tab.Font, tab.TextSize, tab.TextColor3 = Enum.Font.SourceSansBold, 22, Color3.new(1, 1, 1)
		local round = Instance.new('UICorner')
		round.CornerRadius = UDim.new(0, 5)
		round.Parent = tab
		local line = Instance.new('UIStroke')
		line.Name, line.Thickness, line.Transparency = 'Line', 1, 0.4
		line.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		line.Parent = tab
		tab.MouseEnter:Connect(function()
			tab.BackgroundTransparency = 0.1
		end)
		tab.MouseLeave:Connect(function()
			tab.BackgroundTransparency = 0.4
		end)
		tab.Activated:Connect(function()
			S.hide(not S.hidden)
		end)
		tab.Parent = bar
		look = tab:Clone() -- before anything is written on the tab
		look.Name, look.Size, look.Text = 'SB2SkillLook', UDim2.fromOffset(TAB, 24), ''
		look.MouseEnter:Connect(function()
			look.BackgroundTransparency = 0.1
		end)
		look.MouseLeave:Connect(function()
			look.BackgroundTransparency = 0.4
		end)
		look.Activated:Connect(function()
			S.nextLook()
		end)
		look.Parent = bar
	end
	if down then
		put(spacer, UDim2.fromOffset(lines == 2 and right - (w + 1) / 2 + 1 or right - w - SPACE, middle))
		spacer.Size = UDim2.fromOffset(2, h)
		spacer.Grip.Size = UDim2.new(0, SPACE * 2, 1, 0)
	else
		put(spacer, UDim2.fromOffset(right, lines == 2 and middle or middle - h / 2 - SPACE))
		spacer.Size = UDim2.fromOffset(w, 2)
		spacer.Grip.Size = UDim2.new(1, 0, 0, SPACE * 2)
	end
	spacer.Fade.Rotation = down and 90 or 0
	spacer.Visible = skills.Visible and n > 0
	tab.Position = UDim2.fromOffset(edge - 1, middle)
	tab.Text = S.hidden and '‹' or '›'
	tab.Visible = spacer.Visible
	look.Position = UDim2.fromOffset(edge - 1, middle + 26 + 4 + 12)
	look.Visible = spacer.Visible and not S.hidden
	for _, d in ipairs(look:GetChildren()) do
		if d.Name == 'Dot' then
			d:Destroy()
		end
	end
	local across, high = down and (S.block and 3 or 2) or 3, down and 3 or 2 -- a small picture of the layout
	for x = 1, across do
		for y = 1, high do
			local d = Instance.new('Frame')
			d.Name, d.BorderSizePixel, d.BackgroundColor3 = 'Dot', 0, Color3.new(1, 1, 1)
			d.AnchorPoint, d.Size = Vector2.new(0.5, 0.5), UDim2.fromOffset(3, 3)
			d.Position = UDim2.new(0.5, (x - (across + 1) / 2) * 4, 0.5, (y - (high + 1) / 2) * 4)
			d.ZIndex = 9
			d.Parent = look
		end
	end
	local o = pui:FindFirstChild('RightNotice')
	if o and (not notice or notice.o ~= o) then
		notice = { o = o, pos = o.Position }
	end
	if o then
		local inWay = n > 0 and dx > -0.4 * sw and dy > -0.35 * sh -- the bar is still in the notices' corner
		local left = S.hidden and TAB + 4 or down and inWay and w + SIDE + SPACE * 2 - dx or 0
		local up = not S.hidden and not down and inWay and h + EDGE + SPACE * 2 - dy or 0
		o.Position = notice.pos - UDim2.fromOffset(left, up)
	end
	paintSpacer()
end
local arrange
function arrange(n)
	local bar, skills = getBar()
	local list = skills and skills:FindFirstChildOfClass('UIListLayout')
	if not list then
		return
	end
	if not saved or saved.skills ~= skills then
		for _, c in ipairs(saved and saved.conns or {}) do
			c:Disconnect()
		end
		saved = {
			skills = skills, list = list, size = skills.Size, pos = skills.Position, anchor = skills.AnchorPoint,
			padding = list.Padding, sort = list.SortOrder, wraps = list.Wraps, va = list.VerticalAlignment,
			ha = list.HorizontalAlignment, fill = list.FillDirection, flexV = list.VerticalFlex, flexH = list.HorizontalFlex, conns = {},
		}
		local function again()
			if S.on and S.vertical and saved and saved.skills == skills then
				pcall(arrange, S.count)
			end
		end
		local c = saved.conns
		c[1] = bar:GetPropertyChangedSignal('AbsolutePosition'):Connect(again)
		c[2] = bar.Parent:GetPropertyChangedSignal('AbsoluteSize'):Connect(again)
		c[3] = skills:GetPropertyChangedSignal('Visible'):Connect(function() -- hidden while you trade
			if spacer then
				spacer.Visible = skills.Visible and S.count > 0
				tab.Visible = spacer.Visible
				look.Visible = spacer.Visible and not S.hidden
			end
		end)
	end
	local two = S.rows and n > ONE_ROW
	local perRow = two and math.ceil(n / 2) or math.max(n, 1)
	local rows = two and 2 or 1
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Padding = UDim.new(0, PAD)
	list.Wraps = true
	for _, s in ipairs(skills:GetChildren()) do
		local i = tonumber(s.Name:match('^Skill(%d+)$'))
		if i and s:IsA('GuiObject') then
			s.LayoutOrder = place[s.Text] or 1000 + i
			s.Size = UDim2.fromOffset(SLOT, SLOT)
			pcall(function()
				s.Frame.Icon.ScaleType = Enum.ScaleType.Fit
			end)
		end
	end
	if S.vertical then
		column(bar, skills, list, n)
		return
	end
	dropSpacer()
	dropNotice()
	list.FillDirection, list.HorizontalAlignment = saved.fill, saved.ha
	list.VerticalFlex, list.HorizontalFlex = saved.flexV, saved.flexH
	list.VerticalAlignment = Enum.VerticalAlignment.Bottom
	skills.AnchorPoint = Vector2.new(0.5, 1)
	skills.Position = UDim2.new(0.5, 0, 1, -5)
	skills.Size = UDim2.fromOffset(perRow * (SLOT + PAD) + 2, rows * (SLOT + PAD))
end

function S.layout()
	pcall(arrange, S.count)
end

local function restore()
	if not saved then
		return
	end
	local k = saved
	saved = nil
	dropSpacer()
	dropNotice()
	for _, c in ipairs(k.conns) do
		c:Disconnect()
	end
	pcall(function()
		for _, s in ipairs(k.skills:GetChildren()) do
			if s:GetAttribute('SB2Extra') then
				s:Destroy()
			elseif s:IsA('GuiObject') then
				s.LayoutOrder = 0
				s.Size = UDim2.fromOffset(50, 50)
				pcall(function()
					s.Frame.Icon.ScaleType = Enum.ScaleType.Fit
				end)
			end
		end
		k.skills.AnchorPoint, k.skills.Position, k.skills.Size = k.anchor, k.pos, k.size
		k.list.Padding, k.list.SortOrder, k.list.Wraps, k.list.VerticalAlignment = k.padding, k.sort, k.wraps, k.va
		k.list.HorizontalAlignment, k.list.FillDirection = k.ha, k.fill
		k.list.VerticalFlex, k.list.HorizontalFlex = k.flexV, k.flexH
	end)
end

local Hotbar, UI, orig, inner, wrap
local function rebuild()
	task.spawn(pcall, UI.updateHotbar)
end

local SHORT = {
	RightBracket = ']', LeftBracket = '[', Semicolon = ';', Quote = "'", Comma = ',', Period = '.', Slash = '/',
	BackSlash = '\\', Minus = '-', Equals = '=', Backquote = '`', LeftAlt = 'Alt', RightAlt = 'Alt',
	LeftControl = 'Ctrl', RightControl = 'Ctrl', LeftShift = 'Shft', RightShift = 'Shft', CapsLock = 'Caps',
}
-- the game's list has only skills with a key; add the rest you have, without a label (click to use)
local function full(list)
	local out, have = {}, {}
	local okH, hidden = pcall(function()
		return G.SB2GetHiddenSkills() -- the "Hide skills from skill bar" list
	end)
	for n in pairs(okH and hidden or {}) do
		have[n] = true
	end
	for _, e in ipairs(list) do
		if have[e.Name] then
			continue
		end
		have[e.Name] = true
		out[#out + 1] = SHORT[e.Hotkey] and { SkillData = e.SkillData, Name = e.Name, Hotkey = SHORT[e.Hotkey] } or e
	end
	if not S.rows then -- one line: the game's own 12
		for i = #out, GAME_SLOTS + 1, -1 do
			out[i] = nil
		end
	elseif game:GetService('UserInputService').KeyboardEnabled then
		pcall(function()
			local extra = {}
			for _, sd in ipairs(require(MM.Services.UI.Skills).getSkills(true)) do
				if not have[sd.Name] and not sd:FindFirstChild('NoHotbar') then
					extra[#extra + 1] = { SkillData = sd, Name = sd.Name, Hotkey = '' }
				end
			end
			table.sort(extra, function(a, b)
				return a.Name < b.Name
			end)
			table.move(extra, 1, #extra, #out + 1, out)
		end)
	end
	return out
end

-- the key label has a dark box behind it, also when there is no key
local function keyBoxes(skills, always)
	for _, s in ipairs(skills and skills:GetChildren() or {}) do
		local f = s:FindFirstChild('Frame')
		local key = f and f:FindFirstChild('Keybind')
		if key then
			key.Visible = always or key.Text ~= ''
		end
	end
end

local function setSkills(list, ...)
	list = full(list or {})
	S.fill = (S.fill or 0) + 1
	endDrag(false)
	local out = table.pack(orig(list, ...)) -- the game fills slots 1-12
	local ok, err = pcall(function()
		local _, skills = getBar()
		for i = GAME_SLOTS + 1, math.max(#list, S.count) do
			local e = list[i]
			local s = skills:FindFirstChild('Skill' .. i) or e and newSlot(skills, i)
			if s then
				local tex = e and e.SkillData:FindFirstChild('Texture')
				s.Text = e and e.Name or ''
				s.Frame.Icon.Image = tex and tex.Texture or ''
				s.Frame.Keybind.Text = e and e.Hotkey or ''
				s.Visible = e ~= nil
			end
		end
		S.count = #list
		keyBoxes(skills)
		arrange(#list)
	end)
	if not ok then
		S.lastError = err
	end
	return table.unpack(out, 1, out.n)
end

local function run(on)
	if on == S.on then
		if on then
			rebuild()
		end
		return
	end
	if not Hotbar then
		local ok = pcall(function()
			Hotbar, UI = require(MM.Services.UI.Hotbar), require(MM.Services.UI)
		end)
		if not ok or type(Hotbar.SetSkills) ~= 'function' then
			Hotbar = nil
			return
		end
	end
	S.on = on
	S.token = (S.token or 0) + 1
	local my = S.token
	for _, c in ipairs(conns) do
		c:Disconnect()
	end
	table.clear(conns)
	endDrag(false)
	if not on then
		if wrap and Hotbar.SetSkills == wrap then
			Hotbar.SetSkills = inner
		end
		restore()
		keyBoxes(select(2, getBar()), true)
		S.count = 0
		rebuild()
		return
	end
	hookInput()
	-- HideSkills.lua uses the same slot for the game's real function
	orig = G.SB2HotbarOrigSetSkills or Hotbar.SetSkills
	G.SB2HotbarOrigSetSkills = orig
	wrap = function(...)
		return setSkills(...)
	end
	task.spawn(function()
		while S.on and S.token == my do
			local _, skills = getBar()
			if skills and (Hotbar.SetSkills ~= wrap or not saved or saved.skills ~= skills) then
				if Hotbar.SetSkills ~= wrap then -- HideSkills loaded after us
					inner = Hotbar.SetSkills
					Hotbar.SetSkills = wrap
				end
				rebuild()
			end
			pcall(paintSpacer) -- you can pick another theme
			task.wait(1)
		end
	end)
end

local function apply()
	run(S.rows or S.vertical or G.SB2SkillBarDrag ~= false)
end
function S.set(on) -- two rows with every skill
	S.rows = on == true
	apply()
end
function S.setDrag(on)
	G.SB2SkillBarDrag = on == true
	apply()
end
function S.hide(on) -- slide it off the right edge, or back
	endDrag(false)
	S.hidden = on == true
	places.hidden = S.hidden
	pcall(writefile, PLACE_FILE, Http:JSONEncode(places))
	if S.on and S.vertical then
		S.sliding = true
		S.layout()
	end
end
function S.setDown(on, block) -- on the right: two columns (true; three with block, shorter and wider) or two rows
	endDrag(false)
	G.SB2SkillBarDown = on == true
	S.down = on == true
	S.block = S.down and block == true
	G.SB2SkillBarBlock = S.block
	shift = S.down and places.down or places.across
	if S.on and S.vertical then
		S.layout()
	end
end
function S.nextLook() -- rows, columns, block
	local v = not S.down and 'Vertical' or not S.block and 'Block' or 'Horizontal'
	if type(G.SB2SkillBarPick) == 'function' and pcall(G.SB2SkillBarPick, v) then -- through the menu, so it is saved
		return
	end
	S.setDown(v ~= 'Horizontal', v == 'Block')
end
function S.setVertical(on) -- on the right side of the screen
	G.SB2SkillBarVertical = on == true
	S.vertical = on == true
	apply()
end
function S.stop()
	S.rows = false
	run(false)
end

print('[SkillBarRows] loaded ' .. VERSION)
