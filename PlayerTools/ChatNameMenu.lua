-- ChatNameMenu.lua: click a name in the chat for View inventory / View stats / Spectate / Spectate (stream) / Trade.
-- Uses PlayerTools' own Players tab switches and the game's own trade request.
local VERSION = 'chat-name-menu-v7-stats'
local G = getgenv()
if type(G.SB2ChatNameMenu) == 'table' and type(G.SB2ChatNameMenu.set) == 'function' then
	pcall(G.SB2ChatNameMenu.set, false)
end
local Players = game:GetService('Players')
local RS = game:GetService('ReplicatedStorage')
local UIS = game:GetService('UserInputService')
local LP = Players.LocalPlayer
local PG = LP:WaitForChild('PlayerGui')
local BTN = 'SB2NameButton'
local S = { version = VERSION, on = false }
G.SB2ChatNameMenu = S

local function playerUI()
	local ui = PG:FindFirstChild('CardinalUI')
	return ui and ui:FindFirstChild('PlayerUI')
end
local function findChat()
	local pui = playerUI()
	local chat = pui and pui:FindFirstChild('Chat')
	local sc = chat and chat:FindFirstChild('ScrollContent')
	return sc and sc:IsA('ScrollingFrame') and sc or nil
end
-- MenuLook puts the whole chat under the game menu: then nothing here has to hide for it
local function menuCovers()
	local m, parts = G.SB2MenuLook, G.SB2MenuLookParts
	return type(m) == 'table' and m.on == true and not (type(parts) == 'table' and parts.chat == false)
end
local function trading()
	local ui = PG:FindFirstChild('CardinalUI')
	local pui = ui and ui:FindFirstChild('PlayerUI')
	local w = pui and pui:FindFirstChild('Trade')
	local menu = pui and pui:FindFirstChild('MainFrame') -- the game menu lies over the chat too
	return w ~= nil and w.Visible and G.SB2HideInTrade ~= false or menu ~= nil and menu.Visible and not menuCovers(), w, menu
end
local function lib()
	local L = G.SB2PlayerToolsLibrary
	return type(L) == 'table' and type(L.Toggles) == 'table' and type(L.Options) == 'table' and L or nil
end
local function notify(text)
	local L = lib()
	if L then
		pcall(L.Notify, L, text, 5)
	end
end

-- the chat shows an alias for players who have one
local function realName(shown)
	if Players:FindFirstChild(shown) then
		return shown
	end
	local folder = RS:FindFirstChild('Profiles')
	for _, p in ipairs(folder and folder:GetChildren() or {}) do
		local a = p:FindFirstChild('Alias')
		if a and a.Value ~= '' and a.Value == shown then
			return p.Name
		end
	end
	return nil
end

local function pick(name)
	local L = lib()
	local list = L and L.Options.PlayerList
	if not list then
		return nil
	end
	list:SetValue(name)
	return L
end
local function turn(L, id, on)
	local t = L.Toggles[id]
	if t and t.Value ~= on then
		t:SetValue(on)
	end
	return t ~= nil and t.Value == on
end

local actions = {}
function actions.inventory(name)
	local L = lib()
	if not L then
		return
	end
	turn(L, 'ViewPlayersInventory', false)
	if not pick(name) or not turn(L, 'ViewPlayersInventory', true) then
		return
	end
	local pui = playerUI()
	local main = pui and pui:FindFirstChild('MainFrame')
	pcall(function()
		local UI = require(RS.CardinalClient.MainModule.Services.UI)
		if main and main.Visible then
			UI.ToggleMenu(nil, false) -- reopen, so it is drawn with their items
			task.wait(0.2)
		end
		UI.ToggleMenu('Inventory', true)
	end)
	-- back to your own items when you close the menu
	S.viewing = (S.viewing or 0) + 1
	local my = S.viewing
	task.spawn(function()
		task.wait(1)
		while S.viewing == my and main and main.Parent and main.Visible do
			task.wait(0.3)
		end
		if S.viewing == my and main and L.Toggles.ViewPlayersInventory.Value then
			turn(L, 'ViewPlayersInventory', false)
		end
	end)
end
function actions.stats(name)
	G.SB2ShowPlayerStats(name) -- the same list as the View stats button on the Players tab
end
local function spectate(id, other)
	return function(name)
		local L = lib()
		if not L then
			return
		end
		turn(L, other, false)
		turn(L, id, false)
		if G.SB2ChatSpectating == id .. name then
			G.SB2ChatSpectating = nil
			return
		end
		if pick(name) and turn(L, id, true) then
			G.SB2ChatSpectating = id .. name
		end
	end
end
actions.spectate = spectate('ViewPlayer', 'ViewPlayerStream')
actions.stream = spectate('ViewPlayerStream', 'ViewPlayer')
function actions.trade(name)
	local ok, sent, why = pcall(function()
		return require(RS.CardinalClient.MainModule.Services.UI.Trade).Request(name)
	end)
	if ok and sent then
		notify('Trade request sent to ' .. name)
	else
		notify(type(why) == 'string' and why or ('Could not send a trade request to ' .. name))
	end
end

local popup
local function close()
	if popup then
		popup:Destroy()
		popup = nil
	end
end
S.close = close

local function open(shown, x, y)
	close()
	local name = realName(shown)
	local here = name and Players:FindFirstChild(name) ~= nil
	local L = lib()
	local rows = {}
	if name == LP.Name then
		return
	end
	local function has(id)
		return L and L.Toggles[id] ~= nil
	end
	if L and L.Options.PlayerList and has('ViewPlayersInventory') then
		rows[#rows + 1] = { 'View inventory', 'inventory' }
	end
	if name and type(G.SB2ShowPlayerStats) == 'function' then
		rows[#rows + 1] = { 'View stats', 'stats' }
	end
	if here then
		for _, r in ipairs({ { 'Spectate', 'spectate', 'ViewPlayer' }, { 'Spectate (stream)', 'stream', 'ViewPlayerStream' } }) do
			if has(r[3]) then
				local now = L.Toggles[r[3]].Value and G.SB2ChatSpectating == r[3] .. name
				rows[#rows + 1] = { now and 'Stop spectating' or r[1], r[2] }
			end
		end
		rows[#rows + 1] = { 'Send trade request', 'trade' }
	end
	name = name or shown

	local W, H = 170, 26
	local h = 30 + #rows * (H + 2) + 6
	if not here then
		h += 18
	end
	local gui = Instance.new('ScreenGui')
	gui.Name = 'SB2ChatNameMenu'
	gui.DisplayOrder = 998
	gui.ResetOnSpawn = false
	local f = Instance.new('Frame')
	f.Name = 'Box'
	f.BackgroundColor3 = Color3.fromRGB(20, 20, 24)
	f.BackgroundTransparency = 0.05
	f.BorderSizePixel = 0
	f.Active = true
	f.Size = UDim2.fromOffset(W, h)
	local screen = workspace.CurrentCamera.ViewportSize
	f.Position = UDim2.fromOffset(math.clamp(x, 4, screen.X - W - 4), math.max(4, y - h - 4))
	f.Parent = gui
	local c = Instance.new('UICorner')
	c.CornerRadius = UDim.new(0, 6)
	c.Parent = f
	local st = Instance.new('UIStroke')
	st.Color = Color3.fromRGB(70, 70, 80)
	st.Parent = f
	local function label(text, yy, size, color)
		local t = Instance.new('TextLabel')
		t.BackgroundTransparency = 1
		t.Font = Enum.Font.SourceSansBold
		t.TextSize = size
		t.TextColor3 = color
		t.TextXAlignment = Enum.TextXAlignment.Left
		t.TextTruncate = Enum.TextTruncate.AtEnd
		t.AutoLocalize = false
		t.Text = text
		t.Position = UDim2.fromOffset(10, yy)
		t.Size = UDim2.new(1, -20, 0, 18)
		t.Parent = f
	end
	label(shown ~= name and (shown .. ' (' .. name .. ')') or name, 7, 16, Color3.fromRGB(240, 240, 245))
	local yy = 30
	if not here then
		label('Left this server', 24, 13, Color3.fromRGB(150, 150, 160))
		yy += 18
	end
	for _, r in ipairs(rows) do
		local b = Instance.new('TextButton')
		b.Name = r[2]
		b.AutoButtonColor = false
		b.BorderSizePixel = 0
		b.BackgroundColor3 = Color3.fromRGB(52, 54, 66)
		b.BackgroundTransparency = 1
		b.Font = Enum.Font.SourceSans
		b.TextSize = 16
		b.TextColor3 = Color3.fromRGB(215, 215, 225)
		b.TextXAlignment = Enum.TextXAlignment.Left
		b.AutoLocalize = false
		b.Text = '  ' .. r[1]
		b.Position = UDim2.fromOffset(4, yy)
		b.Size = UDim2.new(1, -8, 0, H)
		b.Parent = f
		local bc = Instance.new('UICorner')
		bc.CornerRadius = UDim.new(0, 4)
		bc.Parent = b
		b.MouseEnter:Connect(function()
			b.BackgroundTransparency = 0
		end)
		b.MouseLeave:Connect(function()
			b.BackgroundTransparency = 1
		end)
		b.Activated:Connect(function()
			close()
			local ok, err = pcall(actions[r[2]], name)
			if not ok then
				S.lastError = err
				notify('That did not work: ' .. tostring(err))
			end
		end)
		yy += H + 2
	end
	local ok, top = pcall(gethui) -- not reachable from a thread with the game's own rights
	gui.Parent = ok and top or PG
	popup = gui
end
S.open = open

local function addButton(row)
	if not row:IsA('GuiObject') or not row.Parent or row:FindFirstChild(BTN) then
		return
	end
	local label
	for _, l in ipairs(row:GetChildren()) do
		if l:IsA('TextLabel') and not l.RichText and l.Name:sub(1, 3) ~= 'SB2' and l.Text:match(':%s*$') then
			label = l -- the name comes after the tag
		end
	end
	if not label then
		return
	end
	local shown = label.Text:gsub(':%s*$', '')
	local b = Instance.new('TextButton')
	b.Name = BTN
	b.Text = ''
	b.AutoButtonColor = false
	b.BackgroundTransparency = 1
	b.Position = label.Position
	b.Size = label.Size
	b.ZIndex = label.ZIndex + 5
	local line = Instance.new('Frame')
	line.BorderSizePixel = 0
	line.BackgroundColor3 = Color3.fromRGB(130, 215, 255)
	line.Position = UDim2.new(0, 0, 1, -3)
	line.Size = UDim2.new(1, -8, 0, 1)
	line.Visible = false
	line.ZIndex = b.ZIndex
	line.Parent = b
	b.MouseEnter:Connect(function()
		line.Visible = true
	end)
	b.MouseLeave:Connect(function()
		line.Visible = false
	end)
	b.Activated:Connect(function()
		local p = b.AbsolutePosition
		local _, _, menu = trading()
		if menu and menu.Visible then -- a click on the menu lying over this name is not for us
			local at, a, z = UIS:GetMouseLocation() - game:GetService('GuiService'):GetGuiInset(), menu.AbsolutePosition, menu.AbsoluteSize
			if at.X >= a.X and at.X <= a.X + z.X and at.Y >= a.Y and at.Y <= a.Y + z.Y then
				return
			end
		end
		open(shown, p.X, p.Y)
	end)
	b.Visible = not trading()
	b.Parent = row
end

local conns = {}
function S.set(on)
	on = on == true
	if on == S.on then
		return
	end
	S.on = on
	S.token = (S.token or 0) + 1
	local my = S.token
	for _, c in ipairs(conns) do
		c:Disconnect()
	end
	table.clear(conns)
	close()
	if not on then
		local sc = findChat()
		for _, r in ipairs(sc and sc:GetChildren() or {}) do
			local b = r:FindFirstChild(BTN)
			if b then
				b:Destroy()
			end
		end
		return
	end
	conns[#conns + 1] = UIS.InputBegan:Connect(function(input)
		if not popup then
			return
		end
		if input.KeyCode == Enum.KeyCode.Escape then
			close()
		elseif input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			local box = popup:FindFirstChild('Box')
			local p, z = box.AbsolutePosition, box.AbsoluteSize
			local x, y = input.Position.X, input.Position.Y
			if x < p.X or y < p.Y or x > p.X + z.X or y > p.Y + z.Y then
				close()
			end
		end
	end)
	task.spawn(function()
		local hooked
		while S.on and S.token == my do
			local sc = findChat()
			if sc and sc ~= hooked then
				hooked = sc
				conns[#conns + 1] = sc.ChildAdded:Connect(function(row)
					task.defer(function()
						local ok, err = pcall(addButton, row)
						if not ok then
							S.lastError = err
						end
					end)
				end)
				for _, r in ipairs(sc:GetChildren()) do
					pcall(addButton, r)
				end
				local _, trade, menu = trading()
				if trade then -- the trade window lies over the chat: keep out of its way
					local function refresh()
						for _, r in ipairs(sc:GetChildren()) do
							local x = r:FindFirstChild(BTN)
							if x then
								x.Visible = not trading()
							end
						end
					end
					conns[#conns + 1] = trade:GetPropertyChangedSignal('Visible'):Connect(refresh)
					if menu then
						conns[#conns + 1] = menu:GetPropertyChangedSignal('Visible'):Connect(function()
							if not menuCovers() then
								refresh()
							end
						end)
					end
					refresh()
				end
			end
			task.wait(2)
		end
	end)
end

print('[ChatNameMenu] loaded ' .. VERSION)
