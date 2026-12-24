-- SkillBarRows.lua: every skill you have on the skill bar, in two rows (the ones without a key come last).
-- The game shows 12 at most, in one line. Extra slots work like the game's own: click, key label, cooldown.
-- Hold a skill for a moment and drag it to move it. The order is saved in workspace/SkillBarOrder.json.
-- On the right (S.setVertical): a column at the right edge of the screen, with the line the menu has beside its page.
-- With more skills than fit it becomes two columns with smaller icons, and only then more columns.
-- With the two rows off, the game's own one-line bar stays and can still be dragged.
local VERSION = 'skillbar-rows-v10-right'
local G = getgenv()
if type(G.SB2SkillBarRows) == 'table' and type(G.SB2SkillBarRows.set) == 'function' then
	pcall(G.SB2SkillBarRows.stop or G.SB2SkillBarRows.set, false)
end
local PG = game:GetService('Players').LocalPlayer:WaitForChild('PlayerGui')
local MM = game:GetService('ReplicatedStorage').CardinalClient.MainModule
local GAME_SLOTS, SLOT, PAD, ONE_ROW, HOLD = 12, 50, 5, 7, 0.2
local S = { version = VERSION, on = false, rows = false, count = 0, vertical = G.SB2SkillBarVertical ~= false }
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

local drag -- { slot, name, ghost }
local function endDrag(save)
	local d = drag
	drag = nil
	if not d then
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
		if not slot or slot.Text == '' then
			return
		end
		local d = { slot = slot, name = slot.Text, input = input, x = input.Position.X, y = input.Position.Y }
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
		drag.x, drag.y = input.Position.X, input.Position.Y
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
local spacer
local EDGE, SPACE, TALL, MIDDLE, SMALLEST = 12, 10, 0.7, 0.55, 34 -- from the edge of the screen, from the line, how much of the height it may take, where its middle is (the party list is above it)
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
end
local function dropSpacer()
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
	local room = pui.AbsoluteSize.Y / zoom * TALL + PAD
	local size, cols = SLOT, math.max(1, math.ceil(n / math.max(1, math.floor(room / (SLOT + PAD)))))
	if cols > 2 then
		size = math.clamp(math.floor(room / math.ceil(n / 2)) - PAD, SMALLEST, SLOT)
		cols = math.ceil(n / math.max(1, math.floor(room / (size + PAD))))
	end
	local each = math.max(1, math.ceil(n / cols))
	local w, h = cols * (size + PAD) - PAD, each * (size + PAD) - PAD
	for _, s in ipairs(skills:GetChildren()) do
		if s:IsA('TextButton') then
			s.Size = UDim2.fromOffset(size, size)
		end
	end
	list.FillDirection = Enum.FillDirection.Vertical
	list.HorizontalAlignment, list.VerticalAlignment = Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Top
	local right = (pui.AbsolutePosition.X + pui.AbsoluteSize.X - bar.AbsolutePosition.X) / zoom - EDGE
	local middle = (pui.AbsolutePosition.Y + pui.AbsoluteSize.Y * MIDDLE - bar.AbsolutePosition.Y) / zoom
	skills.AnchorPoint = Vector2.new(1, 0.5)
	skills.Position = UDim2.fromOffset(right, middle)
	skills.Size = UDim2.fromOffset(w + 1, h + 1) -- 1 to spare, or rounding starts another column
	if not spacer or spacer.Parent ~= bar then
		dropSpacer()
		spacer = Instance.new('Frame') -- in the bar, not in Skills: the list there would give it a place
		spacer.Name = 'SB2SkillSpacer'
		spacer:SetAttribute('SB2NoTheme', true)
		spacer.AnchorPoint = Vector2.new(1, 0.5)
		spacer.BorderSizePixel = 0
		spacer.ZIndex = 6
		local fade = Instance.new('UIGradient')
		fade.Name, fade.Rotation, fade.Transparency = 'Fade', 90, FADE
		fade.Parent = spacer
		spacer.Parent = bar
	end
	spacer.Position = UDim2.fromOffset(right - w - 1 - SPACE, middle)
	spacer.Size = UDim2.fromOffset(2, h + 24)
	spacer.Visible = skills.Visible and n > 0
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
			ha = list.HorizontalAlignment, fill = list.FillDirection, conns = {},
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
		end
	end
	if S.vertical then
		column(bar, skills, list, n)
		return
	end
	dropSpacer()
	list.FillDirection, list.HorizontalAlignment = saved.fill, saved.ha
	list.VerticalAlignment = Enum.VerticalAlignment.Bottom
	skills.AnchorPoint = Vector2.new(0.5, 1)
	skills.Position = UDim2.new(0.5, 0, 1, -5)
	skills.Size = UDim2.fromOffset(perRow * (SLOT + PAD) + 2, rows * (SLOT + PAD))
end

local function restore()
	if not saved then
		return
	end
	local k = saved
	saved = nil
	dropSpacer()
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
			end
		end
		k.skills.AnchorPoint, k.skills.Position, k.skills.Size = k.anchor, k.pos, k.size
		k.list.Padding, k.list.SortOrder, k.list.Wraps, k.list.VerticalAlignment = k.padding, k.sort, k.wraps, k.va
		k.list.HorizontalAlignment, k.list.FillDirection = k.ha, k.fill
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
function S.setVertical(on) -- a column on the right side of the screen
	G.SB2SkillBarVertical = on == true
	S.vertical = on == true
	apply()
end
function S.stop()
	S.rows = false
	run(false)
end

print('[SkillBarRows] loaded ' .. VERSION)
