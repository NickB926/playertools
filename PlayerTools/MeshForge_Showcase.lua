-- MeshForge showcase hall: a round gallery far, far away from the map with every weapon floating over its own
-- pedestal. Only the camera goes there; your character stays where it is (movement keys are held while
-- you browse so you don't walk off). Weapons near the one you're looking at are built on the fly.
--   S.showcase(true / false)   open / close        Left / Right arrows or the buttons: browse
local G = getgenv()
local M = G.MeshForge
local S = G.MFSwing
assert(M and S, 'load MeshForge first')
local RunService = game:GetService('RunService')
local TweenService = game:GetService('TweenService')
local UIS = game:GetService('UserInputService')
local CAS = game:GetService('ContextActionService')
local lp = game:GetService('Players').LocalPlayer
local K = S.orreryKit

local ORIGIN = Vector3.new(24000, 3000, -24000) -- far, far away
local KEEP = 7 -- built weapons kept around at once
local function C(r, g, b) return Color3.fromRGB(r, g, b) end
local STONE, STONE2, TRIM = C(26, 27, 36), C(38, 40, 52), C(70, 74, 92)

local SC = { open = false }
-- only the weapons in the menu (same list as MeshForge_UI.lua), plus a few kept just for the hall
local MENU_DEFAULT = { 'Celestial Orrery', 'Celestial Orrery (scythe)', 'Tempest Heart', 'Crimson Oath', 'Glacial Requiem', 'Gearbreaker', 'Voidrend Gauntlets', 'Celestial Orrery (classic)', 'Solar Scepter', 'Kitsune Ninetails' }
local HALL_EXTRA = { 'Clockwork Regalia' }
local function list()
	local out = {}
	for _, src in ipairs({ G.MFMenuWeapons or MENU_DEFAULT, HALL_EXTRA }) do
		for _, n in ipairs(src) do if M.customs[n] and not table.find(out, n) then out[#out + 1] = n end end
	end
	return out
end
local function themeCols(name)
	local t = M.themes and M.themes[name]
	if typeof(t) ~= 'ColorSequence' then return C(200, 210, 255), C(255, 255, 255) end
	local k = t.Keypoints
	return k[#k].Value, k[1].Value
end
local function part(props, parent)
	local p = Instance.new('Part'); p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false
	p.TopSurface = Enum.SurfaceType.Smooth; p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in pairs(props) do p[k] = v end
	p.Parent = parent
	return p
end
local function cyl(cf, h, d, props, parent) -- upright cylinder
	props.Shape = Enum.PartType.Cylinder; props.Size = Vector3.new(h, d, d); props.CFrame = cf * CFrame.Angles(0, 0, math.rad(90))
	return part(props, parent)
end
local function ring(cf, R, thick, col, parent)
	local r = K.ringPart(); local bs = r.Size
	r.Size = Vector3.new(bs.X * R, bs.Y * (thick or 1), bs.Z * R); r.CFrame = cf; r.Color = col; r.Transparency = 0; r.Anchored = true; r.Parent = parent
	return r
end

-- ---------- the hall ----------
local function buildHall(names)
	local f = Instance.new('Folder'); f.Name = 'MFShowcase'; f.Parent = workspace
	local n = #names
	local R = math.max(38, n * 3.4)
	local WALL = R + 16
	local H = 34
	SC.R, SC.n = R, n
	-- floor, inlays, ceiling
	cyl(CFrame.new(ORIGIN - Vector3.new(0, 1, 0)), 2, WALL * 2 + 4, { Material = Enum.Material.Slate, Color = STONE }, f)
	cyl(CFrame.new(ORIGIN + Vector3.new(0, 0.02, 0)), 0.1, R * 0.8, { Material = Enum.Material.Marble, Color = STONE2 }, f)
	ring(CFrame.new(ORIGIN + Vector3.new(0, 0.08, 0)), R, 0.6, C(120, 140, 255), f).Material = Enum.Material.Neon
	ring(CFrame.new(ORIGIN + Vector3.new(0, 0.08, 0)), R * 0.4, 0.6, C(190, 150, 255), f).Material = Enum.Material.Neon
	ring(CFrame.new(ORIGIN + Vector3.new(0, 0.08, 0)), R + 7, 0.4, C(80, 90, 140), f).Material = Enum.Material.Neon
	cyl(CFrame.new(ORIGIN + Vector3.new(0, H + 1, 0)), 2, WALL * 2 + 4, { Material = Enum.Material.Slate, Color = C(16, 16, 24) }, f)
	ring(CFrame.new(ORIGIN + Vector3.new(0, H - 0.2, 0)), WALL - 3, 0.8, C(110, 120, 255), f).Material = Enum.Material.Neon
	-- the wall, in panels, with a glowing strip along the bottom and top
	local panels = math.max(32, n * 2)
	local w = 2 * math.pi * WALL / panels + 0.6
	for i = 1, panels do
		local a = i / panels * math.pi * 2
		local p = ORIGIN + Vector3.new(math.cos(a) * WALL, H / 2, math.sin(a) * WALL)
		local cf = CFrame.lookAt(p, Vector3.new(ORIGIN.X, p.Y, ORIGIN.Z))
		part({ Size = Vector3.new(w, H, 2), CFrame = cf, Material = Enum.Material.Slate, Color = STONE2 }, f)
		part({ Size = Vector3.new(w, 0.3, 0.3), CFrame = cf * CFrame.new(0, -H / 2 + 1.2, -1.1), Material = Enum.Material.Neon, Color = C(90, 100, 200) }, f)
	end
	-- pillars between the pedestals
	for i = 1, n do
		local a = (i - 0.5) / n * math.pi * 2
		local p = ORIGIN + Vector3.new(math.cos(a) * (R + 7), 0, math.sin(a) * (R + 7))
		cyl(CFrame.new(p + Vector3.new(0, H / 2, 0)), H, 2.6, { Material = Enum.Material.Marble, Color = STONE2 }, f)
		cyl(CFrame.new(p + Vector3.new(0, 0.8, 0)), 1.6, 3.6, { Material = Enum.Material.Slate, Color = TRIM }, f)
		cyl(CFrame.new(p + Vector3.new(0, H - 0.8, 0)), 1.6, 3.6, { Material = Enum.Material.Slate, Color = TRIM }, f)
		local face = CFrame.lookAt(p, Vector3.new(ORIGIN.X, p.Y, ORIGIN.Z))
		part({ Size = Vector3.new(0.25, H - 4, 0.25), CFrame = face * CFrame.new(0, H / 2, -1.35), Material = Enum.Material.Neon, Color = C(130, 140, 255) }, f)
	end
	-- the heart of the hall: a floating crystal
	local heart = part({ Size = Vector3.new(3, 3, 3), CFrame = CFrame.new(ORIGIN + Vector3.new(0, 9, 0)), Material = Enum.Material.Neon, Color = C(170, 160, 255), Transparency = 0.15 }, f)
	local heart2 = part({ Size = Vector3.new(2.2, 2.2, 2.2), CFrame = heart.CFrame, Material = Enum.Material.Glass, Color = C(230, 230, 255), Transparency = 0.3 }, f)
	local hl = Instance.new('PointLight'); hl.Color = C(160, 150, 255); hl.Range = 40; hl.Brightness = 1.6; hl.Shadows = false; hl.Parent = heart
	SC.heart, SC.heart2 = heart, heart2
	local motes = Instance.new('ParticleEmitter'); motes.Texture = 'rbxasset://textures/particles/sparkles_main.dds'
	motes.Color = ColorSequence.new(C(200, 190, 255), C(120, 160, 255)); motes.LightEmission = 1; motes.LightInfluence = 0
	motes.Size = NumberSequence.new(0.2, 0); motes.Lifetime = NumberRange.new(3, 5); motes.Rate = 20; motes.Speed = NumberRange.new(0.5, 1.5)
	motes.SpreadAngle = Vector2.new(180, 180); motes.Parent = heart
	-- pedestals
	SC.peds = {}
	for i, name in ipairs(names) do
		local a = (i - 1) / n * math.pi * 2
		local dir = Vector3.new(math.cos(a), 0, math.sin(a))
		local p = ORIGIN + dir * R
		local col, col2 = themeCols(name)
		local face = CFrame.lookAt(p, Vector3.new(ORIGIN.X, p.Y, ORIGIN.Z)) -- -Z faces the middle
		cyl(CFrame.new(p + Vector3.new(0, 0.4, 0)), 0.8, 7, { Material = Enum.Material.Slate, Color = TRIM }, f)
		cyl(CFrame.new(p + Vector3.new(0, 2, 0)), 2.6, 5, { Material = Enum.Material.Marble, Color = STONE2 }, f)
		cyl(CFrame.new(p + Vector3.new(0, 3.45, 0)), 0.3, 6, { Material = Enum.Material.Slate, Color = TRIM }, f)
		ring(CFrame.new(p + Vector3.new(0, 3.62, 0)), 2.7, 0.7, col, f).Material = Enum.Material.Neon
		ring(CFrame.new(p + Vector3.new(0, 0.85, 0)), 3.4, 0.5, col, f).Material = Enum.Material.Neon
		local glowDisc = cyl(CFrame.new(p + Vector3.new(0, 3.65, 0)), 0.05, 4.6, { Material = Enum.Material.Neon, Color = col, Transparency = 0.5 }, f)
		local spot = part({ Size = Vector3.one * 0.4, Transparency = 1, CFrame = CFrame.new(p + Vector3.new(0, H - 2, 0)) * CFrame.Angles(math.rad(-90), 0, 0) }, f)
		local sl = Instance.new('SpotLight'); sl.Face = Enum.NormalId.Front; sl.Angle = 22; sl.Range = H + 4; sl.Brightness = 3; sl.Color = col:Lerp(Color3.new(1, 1, 1), 0.5); sl.Parent = spot
		local pl = Instance.new('PointLight'); pl.Color = col; pl.Range = 12; pl.Brightness = 1.2; pl.Shadows = false; pl.Parent = glowDisc
		local em = Instance.new('ParticleEmitter'); em.Texture = 'rbxasset://textures/particles/sparkles_main.dds'
		em.Color = ColorSequence.new(col2, col); em.LightEmission = 1; em.LightInfluence = 0; em.Size = NumberSequence.new(0.15, 0)
		em.Lifetime = NumberRange.new(1.5, 2.5); em.Rate = 8; em.Speed = NumberRange.new(0.6, 1.4); em.EmissionDirection = Enum.NormalId.Top
		em.SpreadAngle = Vector2.new(12, 12); em.Parent = glowDisc
		-- name plate on the front, tilted up toward you
		local plate = part({ Size = Vector3.new(5.2, 1.5, 0.3), CFrame = face * CFrame.new(0, 1.7, -3.1) * CFrame.Angles(math.rad(-20), 0, 0), Material = Enum.Material.Slate, Color = C(14, 14, 20) }, f)
		local sg = Instance.new('SurfaceGui'); sg.Face = Enum.NormalId.Front; sg.CanvasSize = Vector2.new(520, 150); sg.LightInfluence = 0; sg.Parent = plate
		local tl = Instance.new('TextLabel'); tl.BackgroundTransparency = 1; tl.Size = UDim2.new(1, -20, 0.62, 0); tl.Position = UDim2.fromOffset(10, 8)
		tl.Font = Enum.Font.GothamBlack; tl.TextScaled = true; tl.TextColor3 = Color3.new(1, 1, 1); tl.Text = name; tl.Parent = sg
		local typ = M.weaponType and M.weaponType(name)
		local tt = Instance.new('TextLabel'); tt.BackgroundTransparency = 1; tt.Size = UDim2.new(1, -20, 0.28, 0); tt.Position = UDim2.new(0, 10, 0.66, 0)
		tt.Font = Enum.Font.GothamMedium; tt.TextScaled = true; tt.TextColor3 = col; tt.Text = typ and string.upper(typ) or 'SWORD'; tt.Parent = sg
		-- the turntable the weapon is welded to
		local holder = part({ Size = Vector3.one * 0.2, Transparency = 1, CFrame = CFrame.new(p + Vector3.new(0, 9, 0)) }, f)
		SC.peds[i] = { name = name, pos = p, dir = dir, angle = a, holder = holder, col = col }
	end
	SC.folder = f
end

-- ---------- building the weapons near the view ----------
local built, order, building = {}, {}, {}
local gen = 0
local function dropWeapon(i)
	local b = built[i]; built[i] = nil
	if b then for _, e in ipairs(b.parts) do pcall(function() e.part:Destroy() end) end end
	local k = table.find(order, i); if k then table.remove(order, k) end
end
local function buildWeapon(i)
	if built[i] or building[i] or not SC.peds[i] then return end
	building[i] = true
	local myGen = gen
	local ped = SC.peds[i]
	local ok, parts = pcall(M.buildParts, (M.showcaseAs and M.showcaseAs[ped.name]) or ped.name)
	building[i] = nil
	if not ok or type(parts) ~= 'table' then warn('[MeshForge] showcase: ' .. ped.name .. ': ' .. tostring(parts)) return end
	if myGen ~= gen or not SC.open or not ped.holder.Parent then for _, e in ipairs(parts) do e.part:Destroy() end return end
	local lo, hi = math.huge, -math.huge
	for _, e in ipairs(parts) do lo = math.min(lo, e.center.Y - e.part.Size.Y / 2); hi = math.max(hi, e.center.Y + e.part.Size.Y / 2) end
	if lo == math.huge then lo, hi = 0, 1 end
	local mid = (lo + hi) / 2
	for _, e in ipairs(parts) do
		local p = e.part
		p.Anchored = false; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.Massless = true
		local w = Instance.new('Weld'); w.Part0 = ped.holder; w.Part1 = p; w.C0 = CFrame.new(e.center); w.Parent = p
		p.CFrame = ped.holder.CFrame * w.C0
		p.Parent = SC.folder
	end
	-- the holder sits so the weapon's middle floats a little above the pedestal
	local h = hi - lo
	built[i] = { parts = parts, mid = mid, h = h, lift = 4.2 + h / 2 }
	order[#order + 1] = i
	while #order > KEEP do
		local far, farD = nil, -1
		for _, j in ipairs(order) do
			local d = math.min((j - SC.idx) % SC.n, (SC.idx - j) % SC.n)
			if d > farD then far, farD = j, d end
		end
		dropWeapon(far)
	end
end
local function prefetch()
	local i = SC.idx
	local want = { i, i % SC.n + 1, (i - 2) % SC.n + 1, (i + 1) % SC.n + 1, (i - 3) % SC.n + 1 }
	task.spawn(function()
		for _, j in ipairs(want) do
			if not SC.open then return end
			if not built[j] then buildWeapon(j) end
		end
	end)
end

-- ---------- browsing ----------
local gui, nameL, typeL, countL, hintL
local function select(i)
	SC.idx = (i - 1) % SC.n + 1
	local ped = SC.peds[SC.idx]
	if nameL then
		nameL.Text = ped.name
		local typ = M.weaponType and M.weaponType(ped.name)
		typeL.Text = (typ and string.upper(typ) or 'SWORD') .. ((G.MeshForgeDesign == ped.name) and '   \u{2022}  EQUIPPED' or '')
		typeL.TextColor3 = ped.col
		countL.Text = SC.idx .. ' / ' .. SC.n
	end
	pcall(K.sfx, 'swoosh', 0.25, 1.5, 0.05)
	prefetch()
end
local function makeGui()
	gui = Instance.new('ScreenGui'); gui.Name = 'MFShowcaseGui'; gui.ResetOnSpawn = false; gui.IgnoreGuiInset = true; gui.DisplayOrder = 60
	local fade = Instance.new('Frame'); fade.Name = 'Fade'; fade.Size = UDim2.fromScale(1, 1); fade.BackgroundColor3 = Color3.new(0, 0, 0); fade.BorderSizePixel = 0; fade.ZIndex = 10; fade.Parent = gui
	local bar = Instance.new('Frame'); bar.AnchorPoint = Vector2.new(0.5, 1); bar.Position = UDim2.new(0.5, 0, 1, -28); bar.Size = UDim2.fromOffset(520, 108)
	bar.BackgroundColor3 = C(12, 12, 20); bar.BackgroundTransparency = 0.25; bar.BorderSizePixel = 0; bar.Parent = gui
	Instance.new('UICorner', bar).CornerRadius = UDim.new(0, 14)
	local st = Instance.new('UIStroke'); st.Color = C(120, 120, 200); st.Transparency = 0.5; st.Parent = bar
	nameL = Instance.new('TextLabel'); nameL.BackgroundTransparency = 1; nameL.Position = UDim2.fromOffset(0, 10); nameL.Size = UDim2.new(1, 0, 0, 30)
	nameL.Font = Enum.Font.GothamBlack; nameL.TextSize = 26; nameL.TextColor3 = Color3.new(1, 1, 1); nameL.Parent = bar
	typeL = Instance.new('TextLabel'); typeL.BackgroundTransparency = 1; typeL.Position = UDim2.fromOffset(0, 40); typeL.Size = UDim2.new(1, 0, 0, 16)
	typeL.Font = Enum.Font.GothamBold; typeL.TextSize = 12; typeL.Parent = bar
	countL = Instance.new('TextLabel'); countL.BackgroundTransparency = 1; countL.Position = UDim2.fromOffset(14, 10); countL.Size = UDim2.fromOffset(80, 16)
	countL.Font = Enum.Font.GothamMedium; countL.TextSize = 12; countL.TextColor3 = C(150, 150, 190); countL.TextXAlignment = Enum.TextXAlignment.Left; countL.Parent = bar
	local function btn(text, x, w, cb)
		local b = Instance.new('TextButton'); b.AutoButtonColor = true; b.Text = text; b.Font = Enum.Font.GothamBold; b.TextSize = 13
		b.TextColor3 = Color3.new(1, 1, 1); b.BackgroundColor3 = C(40, 40, 64); b.BorderSizePixel = 0
		b.Position = UDim2.fromOffset(x, 66); b.Size = UDim2.fromOffset(w, 30); b.Parent = bar
		Instance.new('UICorner', b).CornerRadius = UDim.new(0, 8)
		b.MouseButton1Click:Connect(cb)
		return b
	end
	btn('\u{25C0}  Prev', 14, 110, function() select(SC.idx - 1) end)
	btn('Equip', 134, 120, function()
		local nm = SC.peds[SC.idx].name
		task.spawn(function() pcall(M.equip, nm); task.wait(0.1); select(SC.idx) end)
	end)
	btn('Leave', 264, 120, function() S.showcase(false) end)
	btn('Next  \u{25B6}', 394, 112, function() select(SC.idx + 1) end)
	hintL = Instance.new('TextLabel'); hintL.BackgroundTransparency = 1; hintL.AnchorPoint = Vector2.new(0.5, 1); hintL.Position = UDim2.new(0.5, 0, 1, -140)
	hintL.Size = UDim2.fromOffset(520, 16); hintL.Font = Enum.Font.Gotham; hintL.TextSize = 12; hintL.TextColor3 = C(170, 170, 210)
	hintL.Text = '\u{2190} \u{2192} browse   \u{2022}   scroll to zoom   \u{2022}   your character waits where you left it'; hintL.Parent = gui
	gui.Parent = (gethui and gethui()) or game:GetService('CoreGui')
	return fade
end

local SINK = { Enum.KeyCode.W, Enum.KeyCode.A, Enum.KeyCode.S, Enum.KeyCode.D, Enum.KeyCode.Space, Enum.KeyCode.Up, Enum.KeyCode.Down }
local saved = {}
function S.showcase(open)
	if open == nil then open = not SC.open end
	if open == SC.open then return end
	local cam = workspace.CurrentCamera
	if open then
		if G.MFTempestUltimate or G.MFScytheUltimate or G.MFOrreryUltimate or G.MFCrimsonUltimate or G.MFFrostUltimate or G.MFGearUltimate or G.MFVoidUltimate then return end
		SC.open = true
		gen += 1
		local fade = makeGui()
		saved.type, saved.subject, saved.fov = cam.CameraType, cam.CameraSubject, cam.FieldOfView
		local names = list()
		buildHall(names)
		SC.idx = math.max(1, table.find(names, G.MeshForgeDesign or '') or 1)
		SC.curA = SC.peds[SC.idx].angle
		SC.zoom = 1
		select(SC.idx)
		CAS:BindActionAtPriority('MFShowcaseSink', function() return Enum.ContextActionResult.Sink end, false, 3000, table.unpack(SINK))
		CAS:BindActionAtPriority('MFShowcaseNav', function(_, state, input)
			if state ~= Enum.UserInputState.Begin then return Enum.ContextActionResult.Sink end
			if input.KeyCode == Enum.KeyCode.Left or input.KeyCode == Enum.KeyCode.Q then select(SC.idx - 1) else select(SC.idx + 1) end
			return Enum.ContextActionResult.Sink
		end, false, 3001, Enum.KeyCode.Left, Enum.KeyCode.Right)
		G.MFShowcaseWheel = UIS.InputChanged:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseWheel then SC.zoom = math.clamp(SC.zoom - input.Position.Z * 0.1, 0.55, 1.8) end
		end)
		cam.CameraType = Enum.CameraType.Scriptable
		cam.FieldOfView = 60
		local t0 = os.clock()
		RunService:BindToRenderStep('MFShowcase', Enum.RenderPriority.Camera.Value + 5, function(dt)
			local t = os.clock()
			cam.CameraType = Enum.CameraType.Scriptable
			-- glide around the circle toward the selected pedestal (the short way round)
			local ped = SC.peds[SC.idx]
			local d = (ped.angle - SC.curA + math.pi) % (2 * math.pi) - math.pi
			SC.curA = SC.curA + d * (1 - math.exp(-dt * 4))
			local dir = Vector3.new(math.cos(SC.curA), 0, math.sin(SC.curA))
			local b = built[SC.idx]
			local h = b and b.h or 8
			local focus = ORIGIN + dir * SC.R + Vector3.new(0, 4.2 + h / 2, 0)
			local dist = (h * 1.15 + 7) * SC.zoom
			local sway = math.sin((t - t0) * 0.35) * 0.32
			local back = (CFrame.Angles(0, sway, 0) * -dir)
			local pos = focus + back * dist + Vector3.new(0, h * 0.18 + 1, 0)
			cam.CFrame = CFrame.lookAt(pos, focus)
			-- turntables and the heart
			for i, pd in ipairs(SC.peds) do
				local bw = built[i]
				if bw then
					pd.holder.CFrame = CFrame.new(pd.pos + Vector3.new(0, bw.lift + math.sin(t * 1.4 + i) * 0.25, 0)) * CFrame.Angles(0, t * 0.45 + i, 0) * CFrame.new(0, -bw.mid, 0)
				end
			end
			if SC.heart then
				SC.heart.CFrame = CFrame.new(ORIGIN + Vector3.new(0, 9 + math.sin(t) * 0.5, 0)) * CFrame.Angles(t * 0.4, t * 0.6, t * 0.3)
				SC.heart2.CFrame = SC.heart.CFrame * CFrame.Angles(math.rad(45), math.rad(45), 0)
			end
		end)
		pcall(K.sfx, 'chargeUp', 0.4, 0.8, 0.1)
		TweenService:Create(fade, TweenInfo.new(0.8), { BackgroundTransparency = 1 }):Play()
	else
		SC.open = false
		gen += 1
		pcall(function() RunService:UnbindFromRenderStep('MFShowcase') end)
		pcall(function() CAS:UnbindAction('MFShowcaseSink') end)
		pcall(function() CAS:UnbindAction('MFShowcaseNav') end)
		if G.MFShowcaseWheel then G.MFShowcaseWheel:Disconnect(); G.MFShowcaseWheel = nil end
		for i in pairs(built) do dropWeapon(i) end
		table.clear(order)
		if SC.folder then SC.folder:Destroy(); SC.folder = nil end
		SC.peds = nil; SC.heart = nil
		if gui then gui:Destroy(); gui = nil end
		cam.CameraType = saved.type or Enum.CameraType.Custom
		local hum = lp.Character and lp.Character:FindFirstChildOfClass('Humanoid')
		cam.CameraSubject = hum or saved.subject
		if saved.fov then cam.FieldOfView = saved.fov end
		if cam.CameraType == Enum.CameraType.Scriptable then cam.CameraType = Enum.CameraType.Custom end
	end
end
S.showcaseOpen = function() return SC.open end
-- reloading while it's open: close the old one cleanly
pcall(function() RunService:UnbindFromRenderStep('MFShowcase') end)
pcall(function() local f = workspace:FindFirstChild('MFShowcase'); if f then f:Destroy() end end)
pcall(function() local g = ((gethui and gethui()) or game:GetService('CoreGui')):FindFirstChild('MFShowcaseGui'); if g then g:Destroy() end end)
print('[MeshForge] showcase hall ready')
return true
