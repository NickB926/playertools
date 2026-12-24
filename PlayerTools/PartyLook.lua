-- PartyLook.lua: a cleaner party list (top right) with working health bars, and a cleaner party invite.
-- The game looks for players in the wrong place, so its own list always shows them at no health.
-- Leave and Kick ask once more before they do it. Hide folds it to one small line; that is remembered. Turning it off puts the game's own list back.
local VERSION = 'party-look-v4-middle'
local G = getgenv()
if type(G.SB2PartyLook) == 'table' and type(G.SB2PartyLook.set) == 'function' then
	pcall(G.SB2PartyLook.set, false)
end
local RS = game:GetService('ReplicatedStorage')
local TS = game:GetService('TweenService')
local Players = game:GetService('Players')
local LP = Players.LocalPlayer
local PG = LP:WaitForChild('PlayerGui')
local S = { version = VERSION, on = false, token = 0 }
G.SB2PartyLook = S

local rgb = Color3.fromRGB
local BACK, LINE, BUTTON = rgb(20, 20, 24), rgb(58, 58, 68), rgb(44, 44, 52)
local TEXT, MUTED, TITLE = rgb(255, 255, 255), rgb(160, 161, 172), rgb(243, 207, 122)
local GREEN, AMBER, RED = rgb(76, 175, 98), rgb(226, 160, 60), rgb(214, 66, 66)
local FONT, BOLD = Font.fromEnum(Enum.Font.Gotham), Font.fromEnum(Enum.Font.GothamMedium)
local WIDE, ROW = 226, 34

local HIDDEN = 'PlayerTools/party_hidden_' .. LP.Name:lower() .. '.txt'
pcall(function()
	S.hidden = isfile(HIDDEN) and readfile(HIDDEN) == 'true'
end)

local conns, made, changed, rows = {}, {}, {}, {}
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
	o.Name = 'SB2Party'
	for k, v in pairs(props) do
		o[k] = v
	end
	o.Parent = parent
	return o
end
local function add(...)
	local o = new(...)
	made[#made + 1] = o
	return o
end
local function short(n)
	if n >= 1e6 then
		return ('%.2fM'):format(n / 1e6)
	elseif n >= 1e4 then
		return ('%.0fK'):format(n / 1e3)
	end
	return tostring(math.floor(n))
end

-- a small button that wants a second click within 3 seconds
local function sure(button, text, again, act)
	local armed = 0
	button.Text = text
	button.Activated:Connect(function()
		if os.clock() - armed < 3 then
			armed = 0
			button.Text = text
			act()
			return
		end
		local t = os.clock()
		armed = t
		button.Text = again
		task.delay(3, function()
			if armed == t and button.Parent then
				armed = 0
				button.Text = text
			end
		end)
	end)
end
local function smallButton(parent, props)
	local b = new('TextButton', parent, {
		BackgroundColor3 = BUTTON, BorderSizePixel = 0, TextColor3 = MUTED, FontFace = BOLD, TextSize = 11, ZIndex = 6, AutomaticSize = Enum.AutomaticSize.X,
	})
	for k, v in pairs(props) do
		b[k] = v
	end
	new('UICorner', b, { CornerRadius = UDim.new(0, 5) })
	new('UIPadding', b, { PaddingLeft = UDim.new(0, 7), PaddingRight = UDim.new(0, 7) })
	return b
end

local function healthOf(plr)
	local char = plr.Character
	local e = char and char:FindFirstChild('Entity')
	local h = e and e:FindFirstChild('Health')
	if h then
		return h.Value, math.max(1, h.MaxValue)
	end
end

local function makeRow(list, id, name)
	local f = new('Frame', list, { Size = UDim2.new(1, 0, 0, ROW), BackgroundTransparency = 1, ZIndex = 3 })
	local label = new('TextLabel', f, {
		Position = UDim2.fromOffset(10, 3), Size = UDim2.new(1, -96, 0, 17), BackgroundTransparency = 1, Text = name, TextColor3 = TEXT,
		FontFace = BOLD, TextSize = 13, ZIndex = 5, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd,
		RichText = true,
	})
	local amount = new('TextLabel', f, {
		AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 3), Size = UDim2.fromOffset(84, 17), BackgroundTransparency = 1, Text = '',
		TextColor3 = MUTED, FontFace = FONT, TextSize = 12, ZIndex = 5, TextXAlignment = Enum.TextXAlignment.Right,
	})
	local back = new('Frame', f, {
		Position = UDim2.new(0, 10, 0, 22), Size = UDim2.new(1, -20, 0, 6), BackgroundColor3 = BUTTON, BorderSizePixel = 0, ZIndex = 4,
	})
	new('UICorner', back, { CornerRadius = UDim.new(1, 0) })
	local fill = new('Frame', back, { Size = UDim2.fromScale(0, 1), BackgroundColor3 = GREEN, BorderSizePixel = 0, ZIndex = 5 })
	new('UICorner', fill, { CornerRadius = UDim.new(1, 0) })
	local kick = smallButton(f, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 2), Size = UDim2.fromOffset(18, 18), Visible = false })
	sure(kick, 'X', 'Kick?', function()
		RS.Event:FireServer('Party', 'Kick', id)
	end)
	return { frame = f, label = label, amount = amount, fill = fill, kick = kick, name = name }
end

local function build(party, invite)
	for _, o in ipairs(party:GetChildren()) do
		if o:IsA('GuiObject') then
			set(o, { Visible = false })
		end
	end
	local prof = RS.Profiles:WaitForChild(LP.Name).Party
	local pui = party.Parent
	local hud, bars = pui:FindFirstChild('HUD'), pui:FindFirstChild('BossHealthBars')
	-- not inside the game's own list: that one is hidden while a boss bar is up
	local panel = add('Frame', pui, {
		AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 15), Visible = false, Size = UDim2.fromOffset(WIDE, 0), AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = BACK, BackgroundTransparency = 0.15, BorderSizePixel = 0, ZIndex = 2,
	})
	new('UICorner', panel, { CornerRadius = UDim.new(0, 8) })
	new('UIStroke', panel, { Color = LINE, Thickness = 1 })
	new('UIPadding', panel, { PaddingBottom = UDim.new(0, 4) })
	new('UIListLayout', panel, { SortOrder = Enum.SortOrder.LayoutOrder })
	local head = new('Frame', panel, { Size = UDim2.new(1, 0, 0, 28), BackgroundTransparency = 1, ZIndex = 3, LayoutOrder = 0 })
	local title = new('TextLabel', head, {
		Position = UDim2.fromOffset(10, 0), Size = UDim2.new(1, -80, 1, 0), BackgroundTransparency = 1, Text = 'Party', TextColor3 = TITLE,
		FontFace = BOLD, TextSize = 13, ZIndex = 5, TextXAlignment = Enum.TextXAlignment.Left,
	})
	local leave = smallButton(head, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0), Size = UDim2.fromOffset(0, 18) })
	sure(leave, 'Leave', 'Sure?', function()
		RS.Event:FireServer('Party', 'Leave')
	end)

	local fold = smallButton(head, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -60, 0.5, 0), Size = UDim2.fromOffset(0, 18) })
	local function drawFold()
		fold.Text = S.hidden and 'Show' or 'Hide'
		leave.Visible = not S.hidden
		fold.Position = UDim2.new(1, S.hidden and -8 or -60, 0.5, 0)
		panel.Size = UDim2.fromOffset(S.hidden and 140 or WIDE, 0)
	end
	fold.Activated:Connect(function()
		S.hidden = not S.hidden
		pcall(writefile, HIDDEN, tostring(S.hidden))
		drawFold()
		pcall(S.draw)
	end)
	drawFold()

	local function draw()
		local lead, seen, n = prof.Id.Value, {}, 0
		for _, v in ipairs(prof.Members:GetChildren()) do
			local id = tonumber(v.Name)
			if id then
				n += 1
			end
			if id and id ~= LP.UserId then
				seen[id] = true
				local plr = Players:GetPlayerByUserId(id)
				local row = rows[id]
				if not row then
					row = makeRow(panel, id, plr and plr.Name or tostring(v.Value))
					rows[id] = row
				end
				row.frame.Visible = not S.hidden
				row.frame.LayoutOrder = id == lead and 1 or 2
				row.label.Text = row.name .. (id == lead and '  <font color="#' .. TITLE:ToHex() .. '" size="11">Leader</font>' or '')
				local kick = lead == LP.UserId
				row.kick.Visible = kick
				row.amount.Position = UDim2.new(1, kick and -34 or -10, 0, 3)
				local hp, max
				if plr then
					hp, max = healthOf(plr)
				end
				local part = hp and math.clamp(hp / max, 0, 1) or 0
				row.label.TextColor3 = plr and TEXT or MUTED
				row.amount.Text = not plr and 'Other server' or not hp and 'Loading' or hp <= 0 and 'Dead' or short(hp) .. '  ' .. math.ceil(part * 100) .. '%'
				row.amount.TextColor3 = hp and hp <= 0 and RED or MUTED
				if row.part ~= part then
					row.part = part
					TS:Create(row.fill, TweenInfo.new(0.2), {
						Size = UDim2.fromScale(part, 1), BackgroundColor3 = part > 0.5 and GREEN or part > 0.25 and AMBER or RED,
					}):Play()
				end
			end
		end
		for id, row in pairs(rows) do
			if not seen[id] then
				row.frame:Destroy()
				rows[id] = nil
			end
		end
		title.Text = 'Party (' .. n .. ')'
		-- under the game's boss bars, when they are in the corner (BossLook.lua moves them to the middle)
		local top
		if bars and bars.Visible then
			for _, b in ipairs(bars:GetChildren()) do
				if b:IsA('GuiObject') and b.Visible and b.AbsolutePosition.X + b.AbsoluteSize.X > pui.AbsolutePosition.X + pui.AbsoluteSize.X - WIDE - 10 then
					top = math.max(top or 0, b.AbsolutePosition.Y + b.AbsoluteSize.Y - pui.AbsolutePosition.Y)
				end
			end
		end
		panel.Position = UDim2.new(1, -10, 0, top and top + 6 or 15)
		panel.Visible = next(seen) ~= nil and (hud == nil or hud.Visible)
		G.SB2PartyBottom = panel.Visible and panel.Position.Y.Offset + panel.AbsoluteSize.Y or nil
	end
	S.draw = draw
	draw()
	local my = S.token
	task.spawn(function()
		while S.on and S.token == my and panel.Parent do
			local ok, err = pcall(draw)
			if not ok then
				S.lastError = tostring(err)
			end
			task.wait(0.2)
		end
	end)

	if invite then -- "... invited you to their party!"
		for _, n in ipairs({ 'Top', 'Bottom', 'FadeLeft', 'FadeRight' }) do
			set(invite:FindFirstChild(n), { Visible = false })
		end
		set(invite, { BackgroundColor3 = BACK, BackgroundTransparency = 0.1, BorderSizePixel = 0 })
		add('UICorner', invite, { CornerRadius = UDim.new(0, 6) })
		add('UIStroke', invite, { Color = LINE, Thickness = 1 })
		set(invite:FindFirstChild('PlayerText'), { FontFace = BOLD, TextColor3 = TEXT })
		for name, c in pairs({ Accept = { rgb(93, 202, 165), rgb(8, 45, 34) }, Decline = { rgb(150, 48, 48), TEXT } }) do
			local b = invite:FindFirstChild(name)
			set(b, { BackgroundColor3 = c[1], TextColor3 = c[2], FontFace = BOLD, BorderSizePixel = 0 })
			if b then
				add('UICorner', b, { CornerRadius = UDim.new(0, 5) })
			end
		end
	end
end

local function undo()
	for _, c in ipairs(conns) do
		c:Disconnect()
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
	table.clear(made)
	table.clear(changed)
	table.clear(rows)
	S.ready, S.draw = false, nil
	G.SB2PartyBottom = nil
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
		local pui = ui:WaitForChild('PlayerUI')
		local ok, err = pcall(build, pui:WaitForChild('Party'), pui:FindFirstChild('PartyInvite'))
		if ok then
			S.ready = true
		else
			S.lastError = tostring(err)
			warn('[PartyLook] using the game\'s own list: ' .. S.lastError)
			S.on = false
			undo()
		end
	end)
end

print('[PartyLook] loaded ' .. VERSION)
