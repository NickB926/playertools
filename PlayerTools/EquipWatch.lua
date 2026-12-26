--[[
	EquipWatch.lua — shows when another player puts on a weapon, armor, accessory or pet.
	Reads ReplicatedStorage.Profiles.<name>.Equip (slot -> item id in their Inventory), so it works at any
	distance and also with far players stripped. EQ button on the dock opens the list.
]]
local VERSION = 'equip-watch-v1'
local SETTLE = 0.4 -- a swap can clear the slot first; wait for where it ends up
local KEEP, SHOWN = 200, 60
local SLOTS = {
	Right = 'Right hand', Left = 'Left hand', Clothing = 'Armor',
	Accessory1 = 'Accessory 1', Accessory2 = 'Accessory 2', Companion = 'Pet',
}
local COLORS = { Uncommon = '#78d278', Rare = '#6eaaff', Legendary = '#ffc846', Tribute = '#ff78c8', Burst = '#ff6e5a' }

local Players = game:GetService('Players')
local ReplicatedStorage = game:GetService('ReplicatedStorage')
local UserInputService = game:GetService('UserInputService')
local LP = Players.LocalPlayer
local G = getgenv()

if type(G.SB2EquipWatch) == 'table' and type(G.SB2EquipWatch.set) == 'function' then
	pcall(G.SB2EquipWatch.set, false)
end
local S = { on = false, version = VERSION, log = {}, popups = false, seen = 0 }
G.SB2EquipWatch = S

local conns = {} -- while on
local watched = {} -- [profile] = { connections }
local uiConns = {}
local gui, refresh
local filter = ''

local function pillText()
	if type(G.SB2SetPillText) == 'function' then
		G.SB2SetPillText('EQ', S.seen > 0 and ('EQ ' .. S.seen) or 'EQ')
	end
end

local function rarity(name)
	local db = ReplicatedStorage:FindFirstChild('Database')
	local d = db and db:FindFirstChild('Items') and db.Items:FindFirstChild(name)
	local r = d and d:FindFirstChild('Rarity')
	return r and r.Value or ''
end

local function label(item)
	local up, skin = item:FindFirstChild('Upgrade'), item:FindFirstChild('Skin')
	local s = item.Name
	if up and tonumber(up.Value) and up.Value > 0 then
		s ..= ' +' .. up.Value
	end
	if skin and tostring(skin.Value) ~= '' then
		s ..= ' (' .. tostring(skin.Value) .. ')'
	end
	return s
end

local function find(profile, a, b)
	local inv = profile:FindFirstChild('Inventory')
	local x, y
	for _, item in ipairs(inv and inv:GetChildren() or {}) do
		local id = item:IsA('ValueBase') and item.Value
		if id == a then
			x = item
		elseif id == b then
			y = item
		end
		if x and (y or b == 0) then
			break
		end
	end
	return x, y
end

local function escape(s)
	return (s:gsub('&', '&amp;'):gsub('<', '&lt;'):gsub('>', '&gt;'))
end

local function note(profile, slot, id, before)
	local item, old
	for _ = 1, 8 do -- a brand new item can arrive a moment after the slot
		item, old = find(profile, id, before)
		if item then
			break
		end
		task.wait(0.25)
	end
	if not S.on then
		return
	end
	local plr = Players:FindFirstChild(profile.Name)
	local who = plr and plr.DisplayName ~= plr.Name and ('%s (%s)'):format(plr.DisplayName, plr.Name) or profile.Name
	local row = {
		at = os.date('%H:%M:%S'), who = who, slot = SLOTS[slot] or slot,
		item = item and label(item) or 'unknown item', rarity = item and rarity(item.Name) or '',
		old = old and label(old) or nil,
	}
	table.insert(S.log, 1, row)
	S.log[KEEP + 1] = nil
	if not (gui and gui.Parent) then
		S.seen += 1
	end
	pillText()
	if refresh then
		refresh()
	end
	if S.popups then
		pcall(function()
			game:GetService('StarterGui'):SetCore('SendNotification', { Title = who, Text = row.slot .. ': ' .. row.item, Duration = 5 })
		end)
	end
end

local function unwatch(profile)
	for _, c in ipairs(watched[profile] or {}) do
		c:Disconnect()
	end
	watched[profile] = nil
end

local function watch(profile)
	if watched[profile] or profile.Name == LP.Name then
		return
	end
	local list = {}
	watched[profile] = list
	task.spawn(function()
		local equip = profile:WaitForChild('Equip', 60)
		-- LOADED shows up once their save is in; the slots filling up before that is not putting things on
		if not equip or not profile:WaitForChild('LOADED', 120) then
			return
		end
		task.wait(2)
		if watched[profile] ~= list then
			return
		end
		local function slot(v)
			if not v:IsA('ValueBase') then
				return
			end
			local now, waiting = v.Value, false
			list[#list + 1] = v.Changed:Connect(function()
				if waiting then
					return
				end
				waiting = true
				task.wait(SETTLE)
				waiting = false
				local before = now
				now = v.Value
				if now ~= before and now ~= 0 and watched[profile] == list then
					note(profile, v.Name, now, before)
				end
			end)
		end
		for _, v in ipairs(equip:GetChildren()) do
			slot(v)
		end
		list[#list + 1] = equip.ChildAdded:Connect(slot)
	end)
end

local function closeGui()
	for _, c in ipairs(uiConns) do
		c:Disconnect()
	end
	table.clear(uiConns)
	if gui then
		gui:Destroy()
	end
	gui, refresh = nil, nil
end

local function make(class, parent, props)
	local o = Instance.new(class)
	for k, v in pairs(props) do
		o[k] = v
	end
	o.Parent = parent
	return o
end

local function buildGui()
	closeGui()
	S.seen = 0
	local ok, hui = pcall(function()
		return gethui()
	end)
	gui = make('ScreenGui', ok and hui or game:GetService('CoreGui'), {
		Name = 'SB2EquipWatch', ResetOnSpawn = false, IgnoreGuiInset = true,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling, DisplayOrder = 1900,
	})
	local main = make('Frame', gui, {
		Name = 'Main', Size = UDim2.fromOffset(360, 380), Position = UDim2.fromOffset(104, 80),
		BackgroundColor3 = Color3.fromRGB(18, 20, 26), BorderSizePixel = 0,
	})
	make('UICorner', main, { CornerRadius = UDim.new(0, 10) })
	make('UIStroke', main, { Color = Color3.fromRGB(110, 90, 160) })
	local function text(props)
		props.BackgroundTransparency = 1
		props.TextXAlignment = Enum.TextXAlignment.Left
		props.Font = props.Font or Enum.Font.Gotham
		return make('TextLabel', props.In, (function()
			props.In = nil
			return props
		end)())
	end
	local title = text({
		In = main, Position = UDim2.fromOffset(12, 8), Size = UDim2.new(1, -190, 0, 22), Font = Enum.Font.GothamBold,
		TextSize = 16, TextColor3 = Color3.fromRGB(225, 215, 245), Text = 'Equip watch', Active = true,
	})
	text({
		In = main, Position = UDim2.fromOffset(12, 30), Size = UDim2.new(1, -24, 0, 18), TextSize = 12,
		TextColor3 = Color3.fromRGB(160, 164, 172), Text = 'What other players put on, newest first. Click one to copy it.',
	})
	local function button(x, w, label)
		local b = make('TextButton', main, {
			Size = UDim2.fromOffset(w, 24), Position = UDim2.new(1, x, 0, 6), BackgroundColor3 = Color3.fromRGB(40, 44, 52),
			TextColor3 = Color3.fromRGB(210, 214, 220), Font = Enum.Font.GothamBold, TextSize = 12, Text = label, BorderSizePixel = 0,
		})
		make('UICorner', b, { CornerRadius = UDim.new(0, 6) })
		return b
	end
	local pop = button(-174, 92, '')
	local function paint()
		pop.Text = S.popups and 'Popups on' or 'Popups off'
		pop.BackgroundColor3 = S.popups and Color3.fromRGB(80, 62, 125) or Color3.fromRGB(40, 44, 52)
	end
	paint()
	pop.MouseButton1Click:Connect(function()
		S.popups = not S.popups
		pcall(writefile, 'PlayerTools/equipwatch_popups', tostring(S.popups))
		paint()
	end)
	button(-74, 62, 'Clear').MouseButton1Click:Connect(function()
		table.clear(S.log)
		refresh()
	end)
	local box = make('TextBox', main, {
		Position = UDim2.fromOffset(12, 54), Size = UDim2.new(1, -24, 0, 26), BackgroundColor3 = Color3.fromRGB(28, 32, 40),
		BorderSizePixel = 0, Font = Enum.Font.Gotham, TextSize = 13, TextColor3 = Color3.fromRGB(230, 232, 236),
		PlaceholderText = 'Search a player or item', PlaceholderColor3 = Color3.fromRGB(120, 124, 132), Text = filter, ClearTextOnFocus = false,
	})
	make('UICorner', box, { CornerRadius = UDim.new(0, 6) })
	local list = make('ScrollingFrame', main, {
		Position = UDim2.fromOffset(10, 88), Size = UDim2.new(1, -20, 1, -98), BackgroundTransparency = 1, BorderSizePixel = 0,
		ScrollBarThickness = 4, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
	})
	make('UIListLayout', list, { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder })

	local function press(input)
		return input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch
	end
	local from, start
	title.InputBegan:Connect(function(input)
		if press(input) then
			from, start = input.Position, main.Position
		end
	end)
	uiConns[1] = UserInputService.InputEnded:Connect(function(input)
		if press(input) then
			from = nil
		end
	end)
	uiConns[2] = UserInputService.InputChanged:Connect(function(input)
		if from and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			local d = input.Position - from
			main.Position = UDim2.fromOffset(start.X.Offset + d.X, start.Y.Offset + d.Y)
		end
	end)

	refresh = function()
		for _, c in ipairs(list:GetChildren()) do
			if c:IsA('GuiObject') then
				c:Destroy()
			end
		end
		local n = 0
		for _, row in ipairs(S.log) do
			local plain = ('%s  %s\n%s: %s%s'):format(row.at, row.who, row.slot, row.item, row.old and ('\nwas ' .. row.old) or '')
			if filter == '' or string.find(string.lower(plain), string.lower(filter), 1, true) then
				n += 1
				local b = make('TextButton', list, {
					BackgroundColor3 = Color3.fromRGB(28, 32, 40), BorderSizePixel = 0, Size = UDim2.new(1, -4, 0, 0),
					AutomaticSize = Enum.AutomaticSize.Y, Font = Enum.Font.Gotham, TextSize = 13, TextWrapped = true, RichText = true,
					TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Color3.fromRGB(230, 232, 236), LayoutOrder = n,
					Text = ('<font color="#8c9098">%s</font>  <b>%s</b>\n%s: <font color="%s">%s</font>%s'):format(row.at, escape(row.who),
						row.slot, COLORS[row.rarity] or '#e6e8ec', escape(row.item),
						row.old and ('\n<font color="#8c9098">was ' .. escape(row.old) .. '</font>') or ''),
				})
				make('UICorner', b, { CornerRadius = UDim.new(0, 6) })
				make('UIPadding', b, {
					PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8), PaddingTop = UDim.new(0, 5), PaddingBottom = UDim.new(0, 5),
				})
				b.MouseButton1Click:Connect(function()
					pcall(setclipboard, plain)
				end)
				if n >= SHOWN then
					break
				end
			end
		end
		if n == 0 then
			text({
				In = list, Size = UDim2.new(1, 0, 0, 36), TextSize = 13, TextColor3 = Color3.fromRGB(140, 144, 152),
				Text = #S.log == 0 and 'Nobody has put anything on yet.' or 'Nothing matches.',
			})
		end
	end
	box:GetPropertyChangedSignal('Text'):Connect(function()
		filter = box.Text
		refresh()
	end)
	refresh()
	pillText()
end

function S.toggleGui()
	if gui and gui.Parent then
		closeGui()
		return
	end
	if type(G.SB2CloseAllPillPanels) == 'function' then
		pcall(G.SB2CloseAllPillPanels)
	end
	buildGui()
end

local function pill(show)
	if show and type(G.SB2RegisterPill) == 'function' then
		G.SB2RegisterPill({
			id = 'EQ', text = 'EQ', textColor = Color3.fromRGB(200, 180, 245), strokeColor = Color3.fromRGB(110, 90, 160),
			onClick = function()
				G.SB2EquipWatch.toggleGui()
			end,
		})
	end
	local dock = G.SB2PillDock
	local btn = dock and dock.pills and dock.pills.EQ
	if btn then
		btn.Visible = show
	end
	pillText()
end

function S.set(on)
	on = on == true
	if on == S.on then
		return
	end
	S.on = on
	if not on then
		for _, c in ipairs(conns) do
			c:Disconnect()
		end
		table.clear(conns)
		for profile in pairs(table.clone(watched)) do
			unwatch(profile)
		end
		closeGui()
		pill(false)
		return
	end
	pcall(function()
		S.popups = isfile('PlayerTools/equipwatch_popups') and readfile('PlayerTools/equipwatch_popups') == 'true'
	end)
	pill(true)
	local profiles = ReplicatedStorage:WaitForChild('Profiles', 60)
	if not profiles or not S.on or #conns > 0 then
		return
	end
	conns[1] = profiles.ChildAdded:Connect(watch)
	conns[2] = profiles.ChildRemoved:Connect(unwatch)
	for _, p in ipairs(profiles:GetChildren()) do
		watch(p)
	end
end

print('[EquipWatch] loaded ' .. VERSION)
