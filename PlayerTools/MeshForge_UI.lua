-- MeshForge picker: a small "Swords" button that opens a panel to swap custom swords and control swings.
--   loadstring(readfile('PlayerTools/MeshForge_UI.lua'))()
local G = getgenv()
local UIS = game:GetService('UserInputService')
local TweenService = game:GetService('TweenService')

if not G.MeshForge then loadstring(readfile('PlayerTools/MeshForge.lua'))() end
if not G.MeshForge.customs or not G.MeshForge.customOrder then loadstring(readfile('PlayerTools/MeshForge_Customs.lua'))() end
-- always resolve the live library (it gets replaced when MeshForge.lua is reloaded)
local M = setmetatable({}, { __index = function(_, k) return G.MeshForge[k] end })
if not G.MFSwing or not G.MFSwing.play then loadstring(readfile('PlayerTools/MeshForge_Swings.lua'))() end
local S = G.MFSwing

if G.MFPickerGui then pcall(function() G.MFPickerGui:Destroy() end) end
-- connections outside the gui (drag handlers): kept so a reload / unload can drop them
for _, c in ipairs(G.MFPickerConns or {}) do pcall(function() c:Disconnect() end) end
G.MFPickerConns = {}

local function C(r, g, b) return Color3.fromRGB(r, g, b) end
local BG, PANEL, BTN, BTN_ON, TXT, SUB = C(16, 16, 22), C(24, 24, 32), C(38, 38, 50), C(95, 60, 200), C(235, 235, 245), C(150, 150, 170)

local gui = Instance.new('ScreenGui')
gui.Name = 'MeshForgePicker'; gui.ResetOnSpawn = false; gui.DisplayOrder = 60; gui.IgnoreGuiInset = true
G.MFPickerGui = gui

local function corner(o, r) local c = Instance.new('UICorner'); c.CornerRadius = UDim.new(0, r or 8); c.Parent = o end
local function stroke(o, col) local s = Instance.new('UIStroke'); s.Color = col or C(70, 70, 95); s.Thickness = 1; s.Parent = o end
local function label(parent, text, size, color, bold)
	local l = Instance.new('TextLabel')
	l.BackgroundTransparency = 1; l.Text = text; l.TextSize = size or 14; l.TextColor3 = color or TXT
	l.Font = bold and Enum.Font.GothamBold or Enum.Font.Gotham; l.TextXAlignment = Enum.TextXAlignment.Left
	l.Size = UDim2.new(1, 0, 0, (size or 14) + 6); l.Parent = parent
	return l
end
local function button(parent, text, w, h)
	local b = Instance.new('TextButton')
	b.AutoButtonColor = false; b.BackgroundColor3 = BTN; b.Text = text; b.TextColor3 = TXT; b.TextSize = 13
	b.Font = Enum.Font.GothamMedium; b.Size = UDim2.new(w or 1, 0, 0, h or 28); b.Parent = parent
	corner(b, 6)
	b.MouseEnter:Connect(function() if b:GetAttribute('on') ~= true then b.BackgroundColor3 = C(52, 52, 68) end end)
	b.MouseLeave:Connect(function() if b:GetAttribute('on') ~= true then b.BackgroundColor3 = BTN end end)
	return b
end
local function setOn(b, on)
	b:SetAttribute('on', on)
	b.BackgroundColor3 = on and BTN_ON or BTN
end

-- toggle button (bottom right, clear of the left side of the screen)
local toggle = Instance.new('TextButton')
toggle.Name = 'Toggle'; toggle.Text = '⚔  Swords'; toggle.Font = Enum.Font.GothamBold; toggle.TextSize = 14
toggle.TextColor3 = TXT; toggle.BackgroundColor3 = BTN_ON; toggle.AutoButtonColor = true
toggle.Size = UDim2.fromOffset(118, 34); toggle.AnchorPoint = Vector2.new(1, 1); toggle.Position = UDim2.new(1, -16, 1, -190)
corner(toggle, 10); stroke(toggle, C(150, 110, 255)) -- not shown: the menu opens itself when MeshForge loads (PlayerTools Load/Unload button)

-- panel
local panel = Instance.new('Frame')
panel.Name = 'Panel'; panel.BackgroundColor3 = BG; panel.Size = UDim2.fromOffset(300, 560)
panel.AnchorPoint = Vector2.new(1, 1); panel.Position = UDim2.new(1, -16, 1, -232); panel.Visible = false
panel.Parent = gui; corner(panel, 12); stroke(panel)

local header = Instance.new('Frame')
header.BackgroundColor3 = PANEL; header.Size = UDim2.new(1, 0, 0, 36); header.Parent = panel; corner(header, 12)
local title = label(header, '  MeshForge — custom swords', 14, TXT, true); title.Size = UDim2.new(1, -40, 1, 0)
local close = button(header, '✕', 0, 26); close.Size = UDim2.fromOffset(26, 26); close.Position = UDim2.new(1, -32, 0, 5)

-- drag by header
do
	local dragging, startPos, startMouse
	header.InputBegan:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
			dragging = true; startPos = panel.Position; startMouse = i.Position
		end
	end)
	G.MFPickerConns[#G.MFPickerConns + 1] = UIS.InputChanged:Connect(function(i)
		if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
			local d = i.Position - startMouse
			panel.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
		end
	end)
	G.MFPickerConns[#G.MFPickerConns + 1] = UIS.InputEnded:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then dragging = false end
	end)
end

-- live preview of the selected sword
local vf = Instance.new('ViewportFrame')
vf.BackgroundColor3 = C(10, 10, 14); vf.Size = UDim2.new(1, -20, 0, 110); vf.Position = UDim2.fromOffset(10, 44)
vf.Ambient = C(130, 130, 140); vf.LightColor = C(255, 250, 240); vf.LightDirection = Vector3.new(-0.3, -0.5, -1)
vf.Parent = panel; corner(vf, 8)
local vcam = Instance.new('Camera'); vcam.FieldOfView = 30; vcam.Parent = vf; vf.CurrentCamera = vcam
vcam.CFrame = CFrame.lookAt(Vector3.new(0, 4.3, 12), Vector3.new(0, 4.3, 0)) * CFrame.Angles(0, 0, math.rad(90))
local vname = label(vf, '', 13, TXT, true); vname.Position = UDim2.fromOffset(8, 4)
local vmodel
local function showPreview(name)
	if vmodel then vmodel:Destroy(); vmodel = nil end
	vname.Text = name or 'Normal sword'
	if not name then return end
	vmodel = Instance.new('Model'); vmodel.Parent = vf
	local ok, parts
	for _ = 1, 3 do
		ok, parts = pcall(M.buildParts, name)
		if ok then break end
		warn('[MeshForge] preview retry: ' .. tostring(parts))
		task.wait(0.4)
	end
	if not ok then vname.Text = name .. ' (preview failed)'; return end
	for _, e in ipairs(parts) do
		e.part.Anchored = true; e.part.CFrame = CFrame.new(e.center); e.part.Parent = vmodel
	end
end

local body = Instance.new('ScrollingFrame')
body.BackgroundTransparency = 1; body.BorderSizePixel = 0; body.Size = UDim2.new(1, -20, 1, -166); body.Position = UDim2.fromOffset(10, 162)
body.ScrollBarThickness = 4; body.AutomaticCanvasSize = Enum.AutomaticSize.Y; body.CanvasSize = UDim2.new()
body.Parent = panel
local list = Instance.new('UIListLayout'); list.Padding = UDim.new(0, 6); list.SortOrder = Enum.SortOrder.LayoutOrder; list.Parent = body

local order = 0
local function nextOrder() order += 1 return order end
local function section(text) local l = label(body, text, 12, SUB, true); l.LayoutOrder = nextOrder() return l end
local function grid(cols, cellH)
	local f = Instance.new('Frame'); f.BackgroundTransparency = 1; f.Size = UDim2.new(1, 0, 0, 0); f.AutomaticSize = Enum.AutomaticSize.Y
	f.LayoutOrder = nextOrder(); f.Parent = body
	local g = Instance.new('UIGridLayout'); g.CellPadding = UDim2.fromOffset(6, 6)
	g.CellSize = UDim2.new(1 / cols, -6 * (cols - 1) / cols, 0, cellH or 30); g.SortOrder = Enum.SortOrder.LayoutOrder; g.Parent = f
	return f
end

-- swords
section('SWORD')
local swordGrid = grid(2, 32)
local swordButtons = {}
local function themeSwatch(b, name)
	local th = M.themes and M.themes[name]
	if not th then return end
	local sw = Instance.new('Frame'); sw.Size = UDim2.new(0, 4, 1, -10); sw.Position = UDim2.fromOffset(5, 5); sw.BorderSizePixel = 0; sw.Parent = b
	sw.BackgroundColor3 = Color3.new(1, 1, 1); corner(sw, 2)
	local gr = Instance.new('UIGradient'); gr.Color = th; gr.Rotation = 90; gr.Parent = sw
end
local function refreshSwords()
	for name, b in pairs(swordButtons) do setOn(b, (G.MeshForgeDesign == name and G.MeshForgeConn ~= nil) or (name == '__off' and G.MeshForgeConn == nil)) end
end
local swordNames = { '__off' }
for _, n in ipairs(M.customOrder) do swordNames[#swordNames + 1] = n end
if M.importDesigns then for n in pairs(M.importDesigns) do swordNames[#swordNames + 1] = n end end
for i, name in ipairs(swordNames) do
	local b = button(swordGrid, name == '__off' and 'Normal sword' or name, 1, 32)
	b.LayoutOrder = i; b.TextSize = 12; b.TextTruncate = Enum.TextTruncate.AtEnd
	themeSwatch(b, name)
	swordButtons[name] = b
	b.MouseButton1Click:Connect(function()
		if name == '__off' then
			M.unequip(); G.MeshForgeDesign = nil; showPreview(nil)
		else
			b.Text = '…'
			local ok, err = pcall(M.equip, name)
			b.Text = name
			if not ok then warn('[MeshForge] ' .. tostring(err)) end
			task.wait(0.1)
			showPreview(name)
		end
		refreshSwords()
	end)
end

-- glow level (lights + particle bloom); re-equips the current sword to apply
section('GLOW')
local glowGrid = grid(4, 26)
local glowButtons = {}
G.MFGlow = G.MFGlow or 0.3
for i, gv in ipairs({ { 0, 'Off' }, { 0.3, 'Low' }, { 0.6, 'Medium' }, { 1, 'Full' } }) do
	local b = button(glowGrid, gv[2]); b.LayoutOrder = i; b.TextSize = 12
	glowButtons[gv[1]] = b
	setOn(b, G.MFGlow == gv[1])
	b.MouseButton1Click:Connect(function()
		G.MFGlow = gv[1]
		for k, bb in pairs(glowButtons) do setOn(bb, k == gv[1]) end
		local MM = G.MeshForge
		if MM and MM.applyGlow then MM.applyGlow(gv[1]) end
	end)
end

-- swing mode
section('SWINGS')
local modeGrid = grid(3, 28)
local modeButtons = {}
local function setMode(m)
	G.MFSwingMode = m
	if m == 'off' then S.auto(false)
	elseif m == 'fight' then S.auto(false); task.wait(); S.auto(true)
	else S.auto(false); task.wait(); S.auto(true, { always = true }) end
	for k, b in pairs(modeButtons) do setOn(b, k == m) end
end
for i, m in ipairs({ { 'off', 'Off' }, { 'fight', 'While fighting' }, { 'always', 'Always' } }) do
	local b = button(modeGrid, m[2]); b.LayoutOrder = i; b.TextSize = 12
	modeButtons[m[1]] = b
	b.MouseButton1Click:Connect(function() setMode(m[1]) end)
end

-- M1 replacement movesets
if not S.m1Sets then loadstring(readfile('PlayerTools/MeshForge_M1.lua'))() end
section('M1 MOVESET (replaces your clicks)')
local m1Grid = grid(2, 28)
local m1Buttons = {}
local function refreshM1() for k, b in pairs(m1Buttons) do setOn(b, (S.m1Set or '__off') == k) end end
for i, n in ipairs({ '__off', table.unpack(S.m1Order) }) do
	local b = button(m1Grid, n == '__off' and 'Game default' or n); b.LayoutOrder = i; b.TextSize = 12
	m1Buttons[n] = b
	b.MouseButton1Click:Connect(function()
		S.m1Set = (n ~= '__off') and n or nil
		if S.m1Set and S.autoOn then S.auto(false); G.MFSwingMode = 'off'; for k, bb in pairs(modeButtons) do setOn(bb, k == 'off') end end
		refreshM1()
	end)
end
local demo = button(m1Grid, '▶ Test combo'); demo.LayoutOrder = 99; demo.TextSize = 12
demo.MouseButton1Click:Connect(function() S.m1Demo(S.m1Set or 'Crimson Dance') end)

section('SWING SPEED')
local speedGrid = grid(4, 26)
local speedButtons = {}
for i, sp in ipairs({ 0.7, 0.85, 1, 1.2 }) do
	local b = button(speedGrid, sp .. 'x'); b.LayoutOrder = i; b.TextSize = 12
	speedButtons[sp] = b
	b.MouseButton1Click:Connect(function()
		S.speed = sp
		for k, bb in pairs(speedButtons) do setOn(bb, k == sp) end
	end)
end

section('PLAY ONE SWING')
local playGrid = grid(2, 28)
for i, n in ipairs(S.order) do
	local b = button(playGrid, n); b.LayoutOrder = i; b.TextSize = 12
	b.MouseButton1Click:Connect(function() S.play(n) end)
end

if G.MFPet and G.MFPet.emotes then
	section('TACHYON PET EMOTES')
	local petGrid = grid(3, 26)
	for i, n in ipairs(G.MFPet.emotes) do
		local b = button(petGrid, n); b.LayoutOrder = i; b.TextSize = 12
		b.MouseButton1Click:Connect(function() if G.MFPet.emote then G.MFPet.emote(n) end end)
	end
end

local hint = label(body, 'Only you can see these. Damage is unchanged.', 11, SUB)
hint.LayoutOrder = nextOrder(); hint.TextWrapped = true; hint.Size = UDim2.new(1, 0, 0, 30)

-- open / close with a little slide
local function setOpen(open)
	if open then
		panel.Visible = true
		panel.Position = UDim2.new(1, -16, 1, -212)
		TweenService:Create(panel, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Position = UDim2.new(1, -16, 1, -232) }):Play()
		refreshSwords(); refreshM1()
		local m = S.autoOn and (S.always and 'always' or 'fight') or 'off'
		for k, b in pairs(modeButtons) do setOn(b, k == m) end
		for k, b in pairs(speedButtons) do setOn(b, k == (S.speed or 1)) end
		if not vmodel then task.spawn(showPreview, G.MeshForgeConn and G.MeshForgeDesign or nil) end
	else
		panel.Visible = false
	end
end
toggle.MouseButton1Click:Connect(function() setOpen(not panel.Visible) end)
close.MouseButton1Click:Connect(function() setOpen(false) end)

-- initial state
S.speed = S.speed or 1
for k, b in pairs(speedButtons) do setOn(b, k == S.speed) end
local m0 = G.MFSwingMode or (S.autoOn and (S.always and 'always' or 'fight')) or 'off'
G.MFSwingMode = m0
for k, b in pairs(modeButtons) do setOn(b, k == m0) end

gui.Parent = (gethui and gethui()) or game:GetService('CoreGui')
setOpen(true)
G.MFOpenPicker = function() setOpen(true) end
print('[MeshForge] picker ready')
return gui
