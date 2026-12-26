-- MeshForge picker: a panel with three tabs (Weapons / Moves / Orrery) to swap weapons and control swings.
--   loadstring(readfile('PlayerTools/MeshForge_UI.lua'))()
local G = getgenv()
local UIS = game:GetService('UserInputService')
local TweenService = game:GetService('TweenService')
local RunService = game:GetService('RunService')

if not G.MeshForge then loadstring(readfile('PlayerTools/MeshForge.lua'))() end
if not G.MeshForge.customs or not G.MeshForge.customOrder then loadstring(readfile('PlayerTools/MeshForge_Customs.lua'))() end
-- always resolve the live library (it gets replaced when MeshForge.lua is reloaded)
local M = setmetatable({}, { __index = function(_, k) return G.MeshForge[k] end })
if not G.MFSwing or not G.MFSwing.play then loadstring(readfile('PlayerTools/MeshForge_Swings.lua'))() end
local S = G.MFSwing

if G.MFPickerGui then pcall(function() G.MFPickerGui:Destroy() end) end
for _, c in ipairs(G.MFPickerConns or {}) do pcall(function() c:Disconnect() end) end
G.MFPickerConns = {}

-- the last weapon, hilt and handle picked on this account come back the next time MeshForge loads
local PICK_FILE = 'PlayerTools/meshforge_pick_' .. string.lower(game:GetService('Players').LocalPlayer.Name) .. '.json'
local HttpService = game:GetService('HttpService')
local picked = {}
pcall(function()
	if isfile(PICK_FILE) then picked = HttpService:JSONDecode(readfile(PICK_FILE)) end
end)
if type(picked) ~= 'table' then picked = {} end
G.MFOrreryHilt = G.MFOrreryHilt or picked.hilt
G.MFOrreryHandle = G.MFOrreryHandle or picked.handle

-- the weapons shown in the menu (the other designs still exist in MeshForge_Customs.lua, just not listed)
local MENU_WEAPONS = G.MFMenuWeapons or { 'Celestial Orrery', 'Celestial Orrery (scythe)', 'Tempest Heart', 'Crimson Oath', 'Glacial Requiem', 'Gearbreaker', 'Voidrend Gauntlets', 'Rift Orb', 'Celestial Orrery (classic)', 'Solar Scepter', 'Kitsune Ninetails' }

local function C(r, g, b) return Color3.fromRGB(r, g, b) end
local BG0, BG1 = C(13, 12, 22), C(20, 16, 34)
local CARD, CARD_HI = C(28, 26, 42), C(40, 36, 60)
local LINE = C(62, 56, 92)
local ACC1, ACC2 = C(140, 90, 255), C(255, 140, 60) -- violet to solar orange
local TXT, SUB, DIM = C(240, 238, 250), C(165, 160, 190), C(110, 105, 135)
local FAST = TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

local gui = Instance.new('ScreenGui')
gui.Name = 'MeshForgePicker'; gui.ResetOnSpawn = false; gui.DisplayOrder = 60; gui.IgnoreGuiInset = true
G.MFPickerGui = gui

local function corner(o, r) local c = Instance.new('UICorner'); c.CornerRadius = UDim.new(0, r or 8); c.Parent = o; return c end
local function stroke(o, col, th, tr)
	local s = Instance.new('UIStroke'); s.Color = col or LINE; s.Thickness = th or 1; s.Transparency = tr or 0
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border; s.Parent = o; return s
end
local function gradient(o, a, b, rot)
	local g = Instance.new('UIGradient'); g.Color = typeof(a) == 'ColorSequence' and a or ColorSequence.new(a, b); g.Rotation = rot or 0; g.Parent = o; return g
end
local function pad(o, l, t, r, b)
	local p = Instance.new('UIPadding'); p.PaddingLeft = UDim.new(0, l); p.PaddingTop = UDim.new(0, t or l); p.PaddingRight = UDim.new(0, r or l); p.PaddingBottom = UDim.new(0, b or t or l); p.Parent = o
end
local function label(parent, text, size, color, font)
	local l = Instance.new('TextLabel')
	l.BackgroundTransparency = 1; l.Text = text; l.TextSize = size or 14; l.TextColor3 = color or TXT
	l.Font = font or Enum.Font.Gotham; l.TextXAlignment = Enum.TextXAlignment.Left
	l.Size = UDim2.new(1, 0, 0, (size or 14) + 6); l.Parent = parent
	return l
end

-- buttons: dark card, soft stroke, hover lift; "on" = violet-to-orange gradient
local function setOn(b, on)
	b:SetAttribute('on', on)
	b.BackgroundColor3 = on and ACC1 or CARD
	local s = b:FindFirstChildOfClass('UIStroke'); if s then s.Color = on and C(190, 160, 255) or LINE; s.Transparency = on and 0.2 or 0.35 end
	b.TextColor3 = on and C(255, 255, 255) or TXT
end
local function button(parent, text, h)
	local b = Instance.new('TextButton')
	b.AutoButtonColor = false; b.BackgroundColor3 = CARD; b.Text = text; b.TextColor3 = TXT; b.TextSize = 12
	b.Font = Enum.Font.GothamMedium; b.Size = UDim2.new(1, 0, 0, h or 28); b.Parent = parent
	corner(b, 8); stroke(b, LINE, 1, 0.35)
	b.MouseEnter:Connect(function() if b:GetAttribute('on') ~= true then TweenService:Create(b, FAST, { BackgroundColor3 = CARD_HI }):Play() end end)
	b.MouseLeave:Connect(function() if b:GetAttribute('on') ~= true then TweenService:Create(b, FAST, { BackgroundColor3 = CARD }):Play() end end)
	return b
end

-- toggle button (kept for G.MFOpenPicker; the menu opens itself when MeshForge loads)
local toggle = Instance.new('TextButton')
toggle.Name = 'Toggle'; toggle.Text = '⚔  Weapons'; toggle.Font = Enum.Font.GothamBold; toggle.TextSize = 14
toggle.TextColor3 = TXT; toggle.BackgroundColor3 = ACC1; toggle.AutoButtonColor = true
toggle.Size = UDim2.fromOffset(128, 34); toggle.AnchorPoint = Vector2.new(1, 1); toggle.Position = UDim2.new(1, -16, 1, -190)
corner(toggle, 10)

-- panel
local W, H = 340, 600
local panel = Instance.new('Frame')
panel.Name = 'Panel'; panel.BackgroundColor3 = BG0; panel.Size = UDim2.fromOffset(W, H)
panel.AnchorPoint = Vector2.new(1, 1); panel.Position = UDim2.new(1, -16, 1, -232); panel.Visible = false
panel.Parent = gui; corner(panel, 14)
stroke(panel, ACC1, 1.5, 0.3)

-- header: title, subtitle, close
local header = Instance.new('Frame')
header.BackgroundTransparency = 1; header.Size = UDim2.new(1, 0, 0, 52); header.Parent = panel
local title = label(header, 'MESHFORGE', 18, TXT, Enum.Font.GothamBlack); title.Position = UDim2.fromOffset(16, 9); title.Size = UDim2.new(1, -60, 0, 22)
local subtitle = label(header, 'custom weapons · only you see these', 11, DIM); subtitle.Position = UDim2.fromOffset(16, 30)
local close = Instance.new('TextButton')
close.Text = '✕'; close.Font = Enum.Font.GothamBold; close.TextSize = 14; close.TextColor3 = SUB; close.AutoButtonColor = false
close.BackgroundColor3 = CARD; close.Size = UDim2.fromOffset(28, 28); close.Position = UDim2.new(1, -40, 0, 12); close.Parent = header
corner(close, 14)
close.MouseEnter:Connect(function() TweenService:Create(close, FAST, { BackgroundColor3 = C(200, 60, 80), TextColor3 = TXT }):Play() end)
close.MouseLeave:Connect(function() TweenService:Create(close, FAST, { BackgroundColor3 = CARD, TextColor3 = SUB }):Play() end)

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

-- live preview, slowly turning
local vf = Instance.new('ViewportFrame')
vf.BackgroundColor3 = C(8, 7, 14); vf.Size = UDim2.new(1, -24, 0, 132); vf.Position = UDim2.fromOffset(12, 54)
vf.Ambient = C(130, 125, 150); vf.LightColor = C(255, 245, 230); vf.LightDirection = Vector3.new(-0.3, -0.5, -1)
vf.Parent = panel; corner(vf, 10); stroke(vf, LINE, 1, 0.3)
local vcam = Instance.new('Camera'); vcam.FieldOfView = 30; vcam.Parent = vf; vf.CurrentCamera = vcam
local vname = label(vf, '', 14, TXT, Enum.Font.GothamBold); vname.Position = UDim2.fromOffset(10, 6)
local vtype = label(vf, '', 11, SUB); vtype.Position = UDim2.fromOffset(10, 24)
local vmodel, vcenter, vdist = nil, Vector3.new(0, 4.3, 0), 12
local function showPreview(name)
	if vmodel then vmodel:Destroy(); vmodel = nil end
	vname.Text = name or 'Normal sword'
	local wt = name and M.weaponType and M.weaponType(name)
	vtype.Text = wt and wt:upper() or (name and '' or 'game default')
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
	local lo, hi = math.huge, -math.huge
	for _, e in ipairs(parts) do
		e.part.Anchored = true; e.part.CFrame = CFrame.new(e.center); e.part.Parent = vmodel
		lo = math.min(lo, e.center.Y - e.part.Size.Y / 2); hi = math.max(hi, e.center.Y + e.part.Size.Y / 2)
	end
	if lo < hi then vcenter = Vector3.new(0, (lo + hi) / 2, 0); vdist = math.clamp((hi - lo) * 1.05, 8, 18) end
end
G.MFPickerConns[#G.MFPickerConns + 1] = RunService.RenderStepped:Connect(function()
	if not panel.Visible then return end
	local a = os.clock() * 0.6
	vcam.CFrame = CFrame.lookAt(vcenter + Vector3.new(math.sin(a) * vdist, 0, math.cos(a) * vdist), vcenter) * CFrame.Angles(0, 0, math.rad(90))
end)

-- tabs
local tabBar = Instance.new('Frame')
tabBar.BackgroundColor3 = C(10, 9, 18); tabBar.Size = UDim2.new(1, -24, 0, 32); tabBar.Position = UDim2.fromOffset(12, 194); tabBar.Parent = panel
corner(tabBar, 10); stroke(tabBar, LINE, 1, 0.5); pad(tabBar, 3)
local tabLayout = Instance.new('UIListLayout'); tabLayout.FillDirection = Enum.FillDirection.Horizontal; tabLayout.Padding = UDim.new(0, 3); tabLayout.Parent = tabBar
local pages, tabBtns = {}, {}
local function showTab(name)
	for n, pg in pairs(pages) do pg.Visible = (n == name) end
	for n, b in pairs(tabBtns) do
		local on = n == name
		TweenService:Create(b, FAST, { BackgroundTransparency = on and 0 or 1, TextColor3 = on and TXT or SUB }):Play()
	end
	G.MFPickerTab = name
end
local TABS = { 'Weapons', 'Moves', 'Orrery', 'Scythe', 'Tempest', 'Crimson', 'Frost', 'Gear', 'Void', 'Orb', 'Swap' }
for i, n in ipairs(TABS) do
	local b = Instance.new('TextButton')
	b.AutoButtonColor = false; b.Text = n; b.Font = Enum.Font.GothamBold; b.TextSize = #TABS > 9 and 7 or #TABS > 8 and 8 or #TABS > 7 and 9 or #TABS > 6 and 10 or #TABS > 5 and 11 or 12; b.TextColor3 = SUB
	b.BackgroundColor3 = ACC1; b.BackgroundTransparency = 1; b.Size = UDim2.new(1 / #TABS, -2, 1, 0); b.LayoutOrder = i; b.Parent = tabBar
	corner(b, 8)
	tabBtns[n] = b
	local pg = Instance.new('ScrollingFrame')
	pg.BackgroundTransparency = 1; pg.BorderSizePixel = 0; pg.Size = UDim2.new(1, -16, 1, -244); pg.Position = UDim2.fromOffset(12, 236)
	pg.ScrollBarThickness = 3; pg.ScrollBarImageColor3 = ACC1; pg.AutomaticCanvasSize = Enum.AutomaticSize.Y; pg.CanvasSize = UDim2.new()
	pg.Visible = false; pg.Parent = panel
	pad(pg, 0, 2, 6, 10)
	local l = Instance.new('UIListLayout'); l.Padding = UDim.new(0, 6); l.SortOrder = Enum.SortOrder.LayoutOrder; l.Parent = pg
	pages[n] = pg
	b.MouseButton1Click:Connect(function() showTab(n) end)
end

local body -- the page sections and grids are added to
local order = 0
local function nextOrder() order += 1 return order end
local function section(text)
	local f = Instance.new('Frame'); f.BackgroundTransparency = 1; f.Size = UDim2.new(1, 0, 0, 24); f.LayoutOrder = nextOrder(); f.Parent = body
	local bar = Instance.new('Frame'); bar.BorderSizePixel = 0; bar.BackgroundColor3 = ACC1; bar.Size = UDim2.fromOffset(3, 12); bar.Position = UDim2.fromOffset(0, 8); bar.Parent = f
	corner(bar, 2)
	local l = label(f, text, 11, SUB, Enum.Font.GothamBold); l.Position = UDim2.fromOffset(10, 4); l.Size = UDim2.new(1, -10, 0, 18)
	local line = Instance.new('Frame'); line.BorderSizePixel = 0; line.BackgroundColor3 = LINE; line.BackgroundTransparency = 0.6
	line.Size = UDim2.new(1, -10, 0, 1); line.Position = UDim2.new(0, 10, 1, -1); line.Parent = f
	return l
end
local function grid(cols, cellH)
	local f = Instance.new('Frame'); f.BackgroundTransparency = 1; f.Size = UDim2.new(1, 0, 0, 0); f.AutomaticSize = Enum.AutomaticSize.Y
	f.LayoutOrder = nextOrder(); f.Parent = body
	local g = Instance.new('UIGridLayout'); g.CellPadding = UDim2.fromOffset(6, 6)
	g.CellSize = UDim2.new(1 / cols, -math.ceil(6 * (cols - 1) / cols) - 1, 0, cellH or 30); g.SortOrder = Enum.SortOrder.LayoutOrder; g.Parent = f
	return f
end
local function hintText(text)
	local l = label(body, text, 11, DIM); l.LayoutOrder = nextOrder(); l.TextWrapped = true; l.Size = UDim2.new(1, 0, 0, 0); l.AutomaticSize = Enum.AutomaticSize.Y
	return l
end

-- ================= WEAPONS =================
body = pages.Weapons
section('WEAPON')
local swordGrid = grid(2, 52)
local swordButtons = {}
local function refreshSwords()
	for name, b in pairs(swordButtons) do setOn(b, (G.MeshForgeDesign == name and G.MeshForgeConn ~= nil) or (name == '__off' and G.MeshForgeConn == nil)) end
end
local swordNames = { '__off' }
for _, n in ipairs(MENU_WEAPONS) do if M.customs[n] then swordNames[#swordNames + 1] = n end end
for i, name in ipairs(swordNames) do
	local b = button(swordGrid, '', 52); b.LayoutOrder = i; b.ClipsDescendants = true
	-- theme strip down the left, name and weapon type
	local th = M.themes and M.themes[name]
	local strip = Instance.new('Frame'); strip.BorderSizePixel = 0; strip.Size = UDim2.new(0, 5, 1, -14); strip.Position = UDim2.fromOffset(7, 7)
	local kp = th and th.Keypoints
	strip.BackgroundColor3 = kp and kp[math.ceil(#kp / 2)].Value or C(120, 120, 140); strip.Parent = b; corner(strip, 3)
	local nl = label(b, name == '__off' and 'Normal sword' or name, 12, TXT, Enum.Font.GothamBold)
	nl.Position = UDim2.fromOffset(19, 9); nl.Size = UDim2.new(1, -24, 0, 16); nl.TextTruncate = Enum.TextTruncate.AtEnd
	local wt = name ~= '__off' and M.weaponType and M.weaponType(name)
	local tl = label(b, name == '__off' and 'game default' or (wt and wt:upper() or 'CUSTOM'), 10, SUB, Enum.Font.GothamMedium)
	tl.Position = UDim2.fromOffset(19, 27); tl.Size = UDim2.new(1, -24, 0, 14)
	swordButtons[name] = b
	b.MouseButton1Click:Connect(function()
		if name == '__off' then
			M.unequip(); G.MeshForgeDesign = nil; showPreview(nil)
		else
			tl.Text = 'equipping…'
			local ok, err = pcall(M.equip, name)
			tl.Text = wt and wt:upper() or 'CUSTOM'
			if not ok then warn('[MeshForge] ' .. tostring(err)) end
			task.wait(0.1)
			showPreview(name)
		end
		refreshSwords()
	end)
end

section('GLOW')
local glowGrid = grid(4, 28)
local glowButtons = {}
G.MFGlow = G.MFGlow or 0.3
for i, gv in ipairs({ { 0, 'Off' }, { 0.3, 'Low' }, { 0.6, 'Medium' }, { 1, 'Full' } }) do
	local b = button(glowGrid, gv[2]); b.LayoutOrder = i
	glowButtons[gv[1]] = b
	setOn(b, G.MFGlow == gv[1])
	b.MouseButton1Click:Connect(function()
		G.MFGlow = gv[1]
		for k, bb in pairs(glowButtons) do setOn(bb, k == gv[1]) end
		local MM = G.MeshForge
		if MM and MM.applyGlow then MM.applyGlow(gv[1]) end
	end)
end

section('SOLAR SCEPTER')
local solGrid = grid(2, 28)
local solLaser = button(solGrid, 'Laser on left click'); solLaser.LayoutOrder = 1
local solFace = button(solGrid, 'Turn to face cursor'); solFace.LayoutOrder = 2
local function refreshSolar() setOn(solLaser, G.MFSolarLaser ~= false); setOn(solFace, G.MFSolarFace ~= false) end
solLaser.MouseButton1Click:Connect(function() G.MFSolarLaser = (G.MFSolarLaser == false); refreshSolar() end)
solFace.MouseButton1Click:Connect(function() G.MFSolarFace = (G.MFSolarFace == false); refreshSolar() end)
refreshSolar()
hintText('Hold left click with the Solar Scepter: the sun fires a laser that follows your mouse.')

section('SHOWCASE')
local showB = button(body, 'Visit the showcase hall', 34); showB.LayoutOrder = nextOrder(); showB.TextSize = 13
showB.MouseButton1Click:Connect(function()
	if not S.showcase then return end
	-- the menu hides while you're in the hall and comes back when you leave
	gui.Enabled = false
	task.spawn(function()
		pcall(S.showcase, true)
		task.wait(0.2)
		while S.showcaseOpen and S.showcaseOpen() do task.wait(0.2) end
		if gui.Parent then gui.Enabled = true; refreshSwords() end
	end)
end)
hintText("Every weapon on its own pedestal in a hall far, far away. Only the camera goes there; your character waits where you left it.")

section('AROUND YOU')
local clrGrid = grid(2, 30)
local clrB = button(clrGrid, 'Clear trees + rocks', 30); clrB.LayoutOrder = 1
local resB = button(clrGrid, 'Bring them back', 30); resB.LayoutOrder = 2
clrB.MouseButton1Click:Connect(function()
	if not S.clearAround then return end
	local ok, n = pcall(S.clearAll or S.clearAround, math.huge)
	clrB.Text = ok and ('Cleared ' .. tostring(n)) or 'Failed'
	task.delay(1.5, function() clrB.Text = 'Clear trees + rocks' end)
end)
resB.MouseButton1Click:Connect(function()
	if not S.clearRestore then return end
	local ok, n = pcall(S.clearRestore)
	resB.Text = ok and ('Restored ' .. tostring(n)) or 'Failed'
	task.delay(1.5, function() resB.Text = 'Bring them back' end)
end)
hintText("Hides the trees and rocks within 220 studs so they stop blocking your ultimates. Only on your screen; nothing is deleted.")

-- ================= MOVES =================
body = pages.Moves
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
	local b = button(modeGrid, m[2]); b.LayoutOrder = i
	modeButtons[m[1]] = b
	b.MouseButton1Click:Connect(function() setMode(m[1]) end)
end

if not S.m1Sets then loadstring(readfile('PlayerTools/MeshForge_M1.lua'))() end
section('M1 MOVESET (replaces your clicks)')
local m1Grid = grid(2, 28)
local m1Buttons = {}
local function refreshM1() for k, b in pairs(m1Buttons) do setOn(b, (S.m1Set or '__off') == k) end end
for i, n in ipairs({ '__off', table.unpack(S.m1Order) }) do
	local b = button(m1Grid, n == '__off' and 'Game default' or n); b.LayoutOrder = i
	m1Buttons[n] = b
	b.MouseButton1Click:Connect(function()
		S.m1Set = (n ~= '__off') and n or nil
		if S.m1Set and S.autoOn then S.auto(false); G.MFSwingMode = 'off'; for k, bb in pairs(modeButtons) do setOn(bb, k == 'off') end end
		refreshM1()
	end)
end
local demo = button(m1Grid, '▶ Test combo'); demo.LayoutOrder = 99
demo.MouseButton1Click:Connect(function() S.m1Demo(S.m1Set or 'Crimson Dance') end)

section('SWING SPEED')
local speedGrid = grid(4, 28)
local speedButtons = {}
for i, sp in ipairs({ 0.7, 0.85, 1, 1.2 }) do
	local b = button(speedGrid, sp .. 'x'); b.LayoutOrder = i
	speedButtons[sp] = b
	b.MouseButton1Click:Connect(function()
		S.speed = sp
		for k, bb in pairs(speedButtons) do setOn(bb, k == sp) end
	end)
end

section('PLAY ONE SWING')
local playGrid = grid(2, 28)
for i, n in ipairs(S.order) do
	local b = button(playGrid, n); b.LayoutOrder = i
	b.MouseButton1Click:Connect(function() S.play(n) end)
end

if G.MFPet and G.MFPet.emotes then
	section('TACHYON PET EMOTES')
	local petGrid = grid(3, 28)
	for i, n in ipairs(G.MFPet.emotes) do
		local b = button(petGrid, n); b.LayoutOrder = i
		b.MouseButton1Click:Connect(function() if G.MFPet.emote then G.MFPet.emote(n) end end)
	end
end

-- ================= ORRERY =================
body = pages.Orrery
section('ULTIMATES')
local orrGrid = grid(2, 30)
local function orreryReady()
	if G.MeshForgeDesign ~= 'Celestial Orrery' then
		local ok, err = pcall(M.equip, 'Celestial Orrery')
		if not ok then warn('[MeshForge] ' .. tostring(err)) return false end
		refreshSwords()
	end
	local t = os.clock()
	while not G.MFOrreryAura and os.clock() - t < 8 do task.wait(0.1) end
	return G.MFOrreryAura ~= nil and S.orreryUltimate ~= nil
end
for i, u in ipairs({ { nil, '▶ Random ultimate' }, { 1, 'Conjunction' }, { 2, 'Big Bang' }, { 3, 'Dying Sun' }, { 4, 'Colossus' }, { 5, 'Blade Storm' }, { 6, 'Blade Storm II' }, { 'WS', '☄ World Sever' }, { 'RB', '✦ Rift Breach' } }) do
	local b = button(orrGrid, u[2], 30); b.LayoutOrder = i
	b.MouseButton1Click:Connect(function()
		if G.MFOrreryUltimate then return end
		task.spawn(function()
			local old = b.Text; b.Text = '…'
			if u[1] == 'RB' then pcall(S.riftBreach, 'orrery') elseif u[1] == 'WS' then pcall(S.worldSever, 'orrery') elseif orreryReady() then pcall(S.orreryUltimate, u[1]) end
			task.wait(0.3); b.Text = old
		end)
	end)
end
do -- every ultimate at the same time
	local b = button(orrGrid, '☄ ALL OF THEM', 30); b.LayoutOrder = 99; b.Font = Enum.Font.GothamBlack
	setOn(b, true)
	b.MouseButton1Click:Connect(function()
		if G.MFOrreryUltimate or not S.orreryUltimateAllAtOnce then return end
		task.spawn(function()
			local old = b.Text; b.Text = '…'
			if orreryReady() then pcall(S.orreryUltimateAllAtOnce) end
			task.wait(0.3); b.Text = old
		end)
	end)
end

section('HILT')
local hiltGrid = grid(3, 28)
local hiltButtons = {}
local function refreshHilts() for k, b in pairs(hiltButtons) do setOn(b, (G.MFOrreryHilt or 'Classic') == k) end end
for i, h in ipairs(M.orreryHilts or { 'Classic' }) do
	local b = button(hiltGrid, h); b.LayoutOrder = i; b.TextSize = 11
	hiltButtons[h] = b
	b.MouseButton1Click:Connect(function()
		G.MFOrreryHilt = h
		refreshHilts()
		local d = G.MeshForgeDesign
		if d == 'Celestial Orrery' or d == 'Celestial Orrery (classic)' or d == 'Celestial Orrery (scythe)' then pcall(M.equip, d); task.wait(0.1); showPreview(d) end
	end)
end
refreshHilts()

section('HANDLE')
local handleGrid = grid(2, 28)
local handleButtons = {}
local function refreshHandles() for k, b in pairs(handleButtons) do setOn(b, (G.MFOrreryHandle or 'Starbound II') == k) end end
for i, h in ipairs(M.orreryHandles or {}) do
	local b = button(handleGrid, h); b.LayoutOrder = i; b.TextSize = 11
	handleButtons[h] = b
	b.MouseButton1Click:Connect(function()
		G.MFOrreryHandle = h
		refreshHandles()
		local d = G.MeshForgeDesign
		if d == 'Celestial Orrery (classic)' or d == 'Celestial Orrery' or d == 'Celestial Orrery (scythe)' then pcall(M.equip, d); task.wait(0.1); showPreview(d) end
	end)
end
refreshHandles()
hintText('Only you can see these. Damage is unchanged.')

-- ================= SCYTHE =================
body = pages.Scythe
section('ULTIMATES')
local scyGrid = grid(2, 30)
for i, u in ipairs({ { nil, '▶ Random ultimate' }, { 1, 'Total Eclipse' }, { 2, 'Thousand Stars' }, { 3, "Reaper's Orbit" }, { 4, 'Lunar Guillotine' }, { 5, 'Event Horizon' }, { 6, 'Constellation' }, { 7, '☾ Moonfall' }, { 'WS', '☄ World Sever' }, { 'RB', '✦ Rift Breach' } }) do
	local b = button(scyGrid, u[2], 30); b.LayoutOrder = i
	b.MouseButton1Click:Connect(function()
		if G.MFScytheUltimate or not S.scytheUltimate then return end
		task.spawn(function()
			local old = b.Text; b.Text = '…'
			if u[1] == 'RB' then pcall(S.riftBreach, 'scythe') elseif u[1] == 'WS' then pcall(S.worldSever, 'scythe') else pcall(S.scytheUltimate, u[1]) end
			refreshSwords()
			task.wait(0.3); b.Text = old
		end)
	end)
end
section('STANCE')
local holdGrid = grid(2, 28)
local holdButtons = {}
local function refreshScytheHolds() for k, b in pairs(holdButtons) do setOn(b, (G.MFScytheHold or 'scytheGrim') == k) end end
for i, h in ipairs(S.scytheHolds or {}) do
	local b = button(holdGrid, h[1], 28); b.LayoutOrder = i; b.TextSize = 11
	holdButtons[h[2]] = b
	b.MouseButton1Click:Connect(function() if S.setScytheHold then S.setScytheHold(h[2]) end; refreshScytheHolds() end)
end
refreshScytheHolds()
section('HARVEST MOON')
local moonGrid = grid(2, 28)
local autoB = button(moonGrid, 'Full moon fires ultimate', 28); autoB.LayoutOrder = 1; autoB.TextSize = 11
local showB = button(moonGrid, 'Show the moon', 28); showB.LayoutOrder = 2; showB.TextSize = 11
local function refreshMoon() setOn(autoB, G.MFScytheAutoUlt ~= false); setOn(showB, G.MFScytheMoonOn ~= false) end
autoB.MouseButton1Click:Connect(function() G.MFScytheAutoUlt = G.MFScytheAutoUlt == false; refreshMoon() end)
showB.MouseButton1Click:Connect(function() G.MFScytheMoonOn = G.MFScytheMoonOn == false; refreshMoon() end)
refreshMoon()
hintText("Every reap waxes the moon behind you. At full moon your next swing unleashes an ultimate (Moonfall is rare). The grip uses the Orrery tab's handle.")

-- ================= TEMPEST =================
body = pages.Tempest
section('ULTIMATES')
local tmpGrid = grid(2, 30)
for i, u in ipairs({ { nil, '▶ Random ultimate' }, { 1, 'Thunderdome' }, { 2, 'Eye of the Storm' }, { 3, 'Skyfall' }, { 4, 'Chain Storm' }, { 5, 'Thunder Spear' }, { 6, 'Supercell' }, { 7, '⚡ Ragnarök' }, { 'WS', '☄ World Sever' }, { 'RB', '✦ Rift Breach' } }) do
	local b = button(tmpGrid, u[2], 30); b.LayoutOrder = i
	b.MouseButton1Click:Connect(function()
		if G.MFTempestUltimate or not S.tempestUltimate then return end
		task.spawn(function()
			local old = b.Text; b.Text = '…'
			if u[1] == 'RB' then pcall(S.riftBreach, 'tempest') elseif u[1] == 'WS' then pcall(S.worldSever, 'tempest') else pcall(S.tempestUltimate, u[1]) end
			refreshSwords()
			task.wait(0.3); b.Text = old
		end)
	end)
end
section('STANCE')
local stanceGrid = grid(2, 30)
local stanceBtns = {}
for i, nm in ipairs({ 'Storm', 'Gale', 'Thunder', 'Conduit' }) do
	local b = button(stanceGrid, nm, 30); b.LayoutOrder = i
	stanceBtns[nm] = b
	b.MouseButton1Click:Connect(function()
		if not S.tempestStance then return end
		pcall(S.tempestStance, nm)
		for n2, b2 in pairs(stanceBtns) do setOn(b2, n2 == nm) end
	end)
end
for n2, b2 in pairs(stanceBtns) do setOn(b2, n2 == (G.MFTempestStance or 'Storm')) end
hintText("Storm: balanced (Titan combo). Gale: flips and flying wind blades (Phantom). Thunder: heavy cuts, golden lightning on every hit, charges faster (Vanguard). Conduit: hits chain lightning through nearby enemies (Twin Tempest).")
section('STORM CLOUD')
local stGrid = grid(2, 28)
local tAutoB = button(stGrid, 'Full storm fires ultimate', 28); tAutoB.LayoutOrder = 1; tAutoB.TextSize = 11
local tShowB = button(stGrid, 'Show the cloud', 28); tShowB.LayoutOrder = 2; tShowB.TextSize = 11
local tFillB = button(stGrid, 'Fill storm charge', 28); tFillB.LayoutOrder = 3; tFillB.TextSize = 11
local tCamB = button(stGrid, 'Cinematic ult camera', 28); tCamB.LayoutOrder = 4; tCamB.TextSize = 11
local function refreshStorm() setOn(tAutoB, G.MFTempestAutoUlt ~= false); setOn(tShowB, G.MFTempestCloudOn ~= false); setOn(tCamB, G.MFUltCamOn ~= false) end
tCamB.MouseButton1Click:Connect(function() G.MFUltCamOn = G.MFUltCamOn == false; refreshStorm() end)
tAutoB.MouseButton1Click:Connect(function() G.MFTempestAutoUlt = G.MFTempestAutoUlt == false; refreshStorm() end)
tShowB.MouseButton1Click:Connect(function() G.MFTempestCloudOn = G.MFTempestCloudOn == false; refreshStorm() end)
tFillB.MouseButton1Click:Connect(function() G.MFTempestCharge = 10 end)
refreshStorm()
hintText("Every hit feeds the thundercloud over your head. When it's full and crackling, your next swing calls down an ultimate (Ragnarök is rare).")
section('AWAKENED FORM')
local awGrid = grid(2, 30)
local awNowB = button(awGrid, '⚡ Awaken now', 30); awNowB.LayoutOrder = 1
local awAutoB = button(awGrid, 'Awaken after 3 ultimates', 30); awAutoB.LayoutOrder = 2; awAutoB.TextSize = 11
local awStatus = label(body, '', 12); awStatus.LayoutOrder = nextOrder()
local function refreshAw() setOn(awAutoB, G.MFTempestAwakenAuto ~= false) end
awAutoB.MouseButton1Click:Connect(function() G.MFTempestAwakenAuto = G.MFTempestAwakenAuto == false; refreshAw() end)
awNowB.MouseButton1Click:Connect(function()
	if not S.tempestAwaken then return end
	if G.MFTempestAwakened then if S.tempestAwakenStop then S.tempestAwakenStop() end return end
	task.spawn(function() pcall(S.tempestAwaken); refreshSwords() end)
end)
refreshAw()
task.spawn(function()
	while awStatus.Parent and gui.Parent do
		if S.tempestAwakenInfo then
			local on, n, need, left = S.tempestAwakenInfo()
			awStatus.Text = on and string.format('  AWAKENED — %ds left', math.ceil(left)) or string.format('  Ultimates toward awakening: %d / %d', n, need)
			awNowB.Text = on and 'End awakening' or '⚡ Awaken now'
		end
		task.wait(0.25)
	end
end)
hintText("Land 3 ultimates and Tempest Heart awakens for 30 seconds: white-hot blade, a giant cloud, and every swing calls lightning down on what it hits.")

-- ================= CRIMSON =================
body = pages.Crimson
section('ULTIMATES')
local crGrid = grid(2, 30)
for i, u in ipairs({ { nil, '▶ Random ultimate' }, { 1, 'Thousand Cuts' }, { 2, 'Crimson Tide' }, { 3, 'Thorn Garden' }, { 4, 'Severance' }, { 'WS', '☄ World Sever' }, { 'RB', '✦ Rift Breach' } }) do
	local b = button(crGrid, u[2], 30); b.LayoutOrder = i
	b.MouseButton1Click:Connect(function()
		if G.MFCrimsonUltimate or not S.crimsonUltimate then return end
		task.spawn(function()
			local old = b.Text; b.Text = '…'
			if u[1] == 'RB' then pcall(S.riftBreach, 'crimson') elseif u[1] == 'WS' then pcall(S.worldSever, 'crimson') else pcall(S.crimsonUltimate, u[1]) end
			refreshSwords()
			task.wait(0.3); b.Text = old
		end)
	end)
end
section('BLOODLUST')
local blGrid = grid(2, 28)
local crAutoB = button(blGrid, 'Full bloodlust fires ultimate', 28); crAutoB.LayoutOrder = 1; crAutoB.TextSize = 11
local crHaloB = button(blGrid, 'Show the blood shards', 28); crHaloB.LayoutOrder = 2; crHaloB.TextSize = 11
local crFillB = button(blGrid, 'Fill bloodlust', 28); crFillB.LayoutOrder = 3; crFillB.TextSize = 11
local function refreshCrimson() setOn(crAutoB, G.MFCrimsonAutoUlt ~= false); setOn(crHaloB, G.MFCrimsonHaloOn ~= false) end
crAutoB.MouseButton1Click:Connect(function() G.MFCrimsonAutoUlt = G.MFCrimsonAutoUlt == false; refreshCrimson() end)
crHaloB.MouseButton1Click:Connect(function() G.MFCrimsonHaloOn = G.MFCrimsonHaloOn == false; refreshCrimson() end)
crFillB.MouseButton1Click:Connect(function() G.MFCrimsonLust = 10 end)
refreshCrimson()
hintText("Every hit adds a blood shard to the ring around you. At ten, your next swing unleashes an ultimate.")

-- ================= FROST =================
body = pages.Frost
section('ULTIMATES')
local frGrid = grid(2, 30)
for i, u in ipairs({ { nil, '▶ Random ultimate' }, { 1, 'Glacial Volley' }, { 2, 'Absolute Zero' }, { 3, 'Avalanche Lance' }, { 4, 'Glacier Breaker' }, { 'WS', '☄ World Sever' }, { 'RB', '✦ Rift Breach' } }) do
	local b = button(frGrid, u[2], 30); b.LayoutOrder = i
	b.MouseButton1Click:Connect(function()
		if G.MFFrostUltimate or not S.frostUltimate then return end
		task.spawn(function()
			local old = b.Text; b.Text = '…'
			if u[1] == 'RB' then pcall(S.riftBreach, 'frost') elseif u[1] == 'WS' then pcall(S.worldSever, 'frost') else pcall(S.frostUltimate, u[1]) end
			refreshSwords()
			task.wait(0.3); b.Text = old
		end)
	end)
end
section('WINTER')
local wnGrid = grid(2, 28)
local frAutoB = button(wnGrid, 'Full winter fires ultimate', 28); frAutoB.LayoutOrder = 1; frAutoB.TextSize = 11
local frHaloB = button(wnGrid, 'Show the ice crystals', 28); frHaloB.LayoutOrder = 2; frHaloB.TextSize = 11
local frFillB = button(wnGrid, 'Fill winter', 28); frFillB.LayoutOrder = 3; frFillB.TextSize = 11
local function refreshFrost() setOn(frAutoB, G.MFFrostAutoUlt ~= false); setOn(frHaloB, G.MFFrostHaloOn ~= false) end
frAutoB.MouseButton1Click:Connect(function() G.MFFrostAutoUlt = G.MFFrostAutoUlt == false; refreshFrost() end)
frHaloB.MouseButton1Click:Connect(function() G.MFFrostHaloOn = G.MFFrostHaloOn == false; refreshFrost() end)
frFillB.MouseButton1Click:Connect(function() G.MFFrostChill = 8 end)
refreshFrost()
hintText("Every hit adds an ice crystal to the ring around you. At eight, your next swing unleashes an ultimate. The crossguard is a bow: Glacial Volley draws a giant one.")

-- ================= GEAR =================
body = pages.Gear
section('ULTIMATES')
local geGrid = grid(2, 30)
for i, u in ipairs({ { nil, '▶ Random ultimate' }, { 1, 'Twelve Bells' }, { 2, 'Overclock' }, { 3, 'Gear Storm' }, { 4, 'Grand Pendulum' }, { 'WS', '☄ World Sever' }, { 'RB', '✦ Rift Breach' } }) do
	local b = button(geGrid, u[2], 30); b.LayoutOrder = i
	b.MouseButton1Click:Connect(function()
		if G.MFGearUltimate or not S.gearUltimate then return end
		task.spawn(function()
			local old = b.Text; b.Text = '…'
			if u[1] == 'RB' then pcall(S.riftBreach, 'gear') elseif u[1] == 'WS' then pcall(S.worldSever, 'gear') else pcall(S.gearUltimate, u[1]) end
			refreshSwords()
			task.wait(0.3); b.Text = old
		end)
	end)
end
section('PRESSURE')
local prGrid = grid(2, 28)
local geAutoB = button(prGrid, 'Full pressure fires ultimate', 28); geAutoB.LayoutOrder = 1; geAutoB.TextSize = 11
local geHaloB = button(prGrid, 'Show the clock', 28); geHaloB.LayoutOrder = 2; geHaloB.TextSize = 11
local geFillB = button(prGrid, 'Fill pressure', 28); geFillB.LayoutOrder = 3; geFillB.TextSize = 11
local function refreshGear() setOn(geAutoB, G.MFGearAutoUlt ~= false); setOn(geHaloB, G.MFGearHaloOn ~= false) end
geAutoB.MouseButton1Click:Connect(function() G.MFGearAutoUlt = G.MFGearAutoUlt == false; refreshGear() end)
geHaloB.MouseButton1Click:Connect(function() G.MFGearHaloOn = G.MFGearHaloOn == false; refreshGear() end)
geFillB.MouseButton1Click:Connect(function() G.MFGearPressure = 12 end)
refreshGear()
hintText("Every hit ticks the clock behind your back forward (big slams count triple). At twelve, your next swing unleashes an ultimate.")

-- ================= VOID =================
body = pages.Void
section('ULTIMATES')
local voGrid = grid(2, 30)
for i, u in ipairs({ { nil, '▶ Random ultimate' }, { 1, 'Event Horizon' }, { 2, 'Void Rush' }, { 3, 'Gravity Collapse' }, { 4, 'Reality Fracture' }, { 5, 'Singularity' }, { 6, 'Meteor Call' }, { 7, 'Orbital Crush' }, { 8, 'Planet Drop' }, { 'WS', '☄ World Sever' }, { 'RB', '✦ Rift Breach' } }) do
	local b = button(voGrid, u[2], 30); b.LayoutOrder = i
	b.MouseButton1Click:Connect(function()
		if G.MFVoidUltimate or not S.voidUltimate then return end
		task.spawn(function()
			local old = b.Text; b.Text = '…'
			if u[1] == 'RB' then pcall(S.riftBreach, 'void') elseif u[1] == 'WS' then pcall(S.worldSever, 'void') else pcall(S.voidUltimate, u[1]) end
			refreshSwords()
			task.wait(0.3); b.Text = old
		end)
	end)
end
section('MASS')
local maGrid = grid(2, 28)
local voAutoB = button(maGrid, 'Full mass fires ultimate', 28); voAutoB.LayoutOrder = 1; voAutoB.TextSize = 11
local voHaloB = button(maGrid, 'Show the black hole', 28); voHaloB.LayoutOrder = 2; voHaloB.TextSize = 11
local voFillB = button(maGrid, 'Fill mass', 28); voFillB.LayoutOrder = 3; voFillB.TextSize = 11
local function refreshVoid() setOn(voAutoB, G.MFVoidAutoUlt ~= false); setOn(voHaloB, G.MFVoidHaloOn ~= false) end
voAutoB.MouseButton1Click:Connect(function() G.MFVoidAutoUlt = G.MFVoidAutoUlt == false; refreshVoid() end)
voHaloB.MouseButton1Click:Connect(function() G.MFVoidHaloOn = G.MFVoidHaloOn == false; refreshVoid() end)
voFillB.MouseButton1Click:Connect(function() G.MFVoidMass = 10 end)
refreshVoid()
hintText("The gauntlets go on both hands and fight with their own punching moveset. Every hit feeds the black hole over your shoulder (the slam counts double). At ten, your next punch unleashes an ultimate.")

-- ================= ORB =================
body = pages.Orb
section('ULTIMATE')
local obGrid = grid(2, 30)
for i, u in ipairs({ { 'RB', '✦ Rift Breach' }, { 'WS', '☄ World Sever' } }) do
	local b = button(obGrid, u[2], 30); b.LayoutOrder = i
	b.MouseButton1Click:Connect(function()
		if G.MFRiftOrbUltimate then return end
		task.spawn(function()
			local old = b.Text; b.Text = '…'
			if u[1] == 'RB' then pcall(S.riftBreach, 'orb') else pcall(S.worldSever, 'orb') end
			refreshSwords()
			task.wait(0.3); b.Text = old
		end)
	end)
end
hintText("The Rift Orb floats over your right hand and fights with the Void Fist punches. Its ultimate is Rift Breach in the orb's blues.")

-- ================= SWAP =================
body = pages.Swap
section('SWAP')
local swGrid = grid(2, 30)
local swNowB = button(swGrid, '⇄ Swap now', 30); swNowB.LayoutOrder = 1
local swKeyB = button(swGrid, '', 30); swKeyB.LayoutOrder = 2; swKeyB.TextSize = 11
local swCacheB = button(swGrid, 'Keep both built (instant)', 30); swCacheB.LayoutOrder = 3; swCacheB.TextSize = 11
local swComboB = button(swGrid, 'Test swap strike', 30); swComboB.LayoutOrder = 4; swComboB.TextSize = 11
local function refreshSwap()
	swKeyB.Text = G.MFSwapBinding and 'Press a key…' or ('Swap key: ' .. (G.MFSwapKey or 'none'))
	setOn(swCacheB, G.MFSwapCacheOn ~= false)
end
swNowB.MouseButton1Click:Connect(function() if S.swapNow then task.spawn(function() S.swapNow(); task.wait(0.2); refreshSwords() end) end end)
swComboB.MouseButton1Click:Connect(function() if S.swapNow then task.spawn(function() S.swapNow(true); task.wait(0.2); refreshSwords() end) end end)
swCacheB.MouseButton1Click:Connect(function()
	G.MFSwapCacheOn = G.MFSwapCacheOn == false
	if G.MFSwapCacheOn == false and S.swapClearCache then S.swapClearCache() end
	refreshSwap()
end)
swKeyB.MouseButton1Click:Connect(function()
	if G.MFSwapBinding then return end
	G.MFSwapBinding = true; refreshSwap()
	local conn
	conn = game:GetService('UserInputService').InputBegan:Connect(function(input)
		if input.UserInputType ~= Enum.UserInputType.Keyboard then return end
		conn:Disconnect()
		-- Escape or Backspace clears the key
		if input.KeyCode == Enum.KeyCode.Escape or input.KeyCode == Enum.KeyCode.Backspace then G.MFSwapKey = nil else G.MFSwapKey = input.KeyCode.Name end
		task.wait(0.1); G.MFSwapBinding = nil; refreshSwap()
	end)
end)
refreshSwap()
local slotBtns = { A = {}, B = {} }
local function refreshSlots()
	for slot, list in pairs(slotBtns) do for n, b in pairs(list) do setOn(b, G['MFSwap' .. slot] == n) end end
end
for _, slot in ipairs({ 'A', 'B' }) do
	section('SLOT ' .. slot)
	local g = grid(2, 28)
	local i = 0
	for _, n in ipairs(MENU_WEAPONS) do
		if M.customs[n] then
			i += 1
			local b = button(g, n, 28); b.LayoutOrder = i; b.TextSize = 11
			slotBtns[slot][n] = b
			b.MouseButton1Click:Connect(function()
				local other = slot == 'A' and 'B' or 'A'
				if G['MFSwap' .. other] == n then G['MFSwap' .. other] = G['MFSwap' .. slot] end
				G['MFSwap' .. slot] = n
				refreshSlots()
			end)
		end
	end
end
refreshSlots()
hintText("Swap within 2.5s of a hit for a swap strike: the old weapon leaves an afterimage, you dash through in a crossing slash, and the new weapon comes in on its finisher. Chain swaps within 3s for x2 and x3. Click the key button, then press a key (Esc clears it).")

-- open / close with a little slide and fade
local function setOpen(open)
	if open then
		panel.Visible = true
		panel.Position = UDim2.new(1, -16, 1, -212)
		TweenService:Create(panel, TweenInfo.new(0.2, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Position = UDim2.new(1, -16, 1, -232) }):Play()
		refreshSwords(); refreshM1(); refreshSolar()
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
showTab(pages[G.MFPickerTab or ''] and G.MFPickerTab or 'Weapons')

gui.Parent = (gethui and gethui()) or game:GetService('CoreGui')
if not G.MeshForgeConn and type(picked.weapon) == 'string' and M.customs[picked.weapon] then
	local ok, err = pcall(M.equip, picked.weapon)
	if not ok then warn('[MeshForge] ' .. tostring(err)) end
end
setOpen(true)
task.spawn(function() -- save a new pick; stops when the menu is unloaded or replaced
	local last = HttpService:JSONEncode({ picked.weapon or '', picked.hilt or '', picked.handle or '' })
	while true do
		task.wait(1)
		if G.MFPickerGui ~= gui or not gui.Parent or not G.MeshForge then return end
		local now = HttpService:JSONEncode({ G.MeshForgeDesign or '', G.MFOrreryHilt or '', G.MFOrreryHandle or '' })
		if now ~= last then
			last = now
			pcall(writefile, PICK_FILE, HttpService:JSONEncode({ weapon = G.MeshForgeDesign, hilt = G.MFOrreryHilt, handle = G.MFOrreryHandle }))
		end
	end
end)
G.MFOpenPicker = function() setOpen(true) end
print('[MeshForge] picker ready')
return gui
