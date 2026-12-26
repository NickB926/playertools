-- GorillaTracer: line + name/HP/distance label + Highlight on every Gorilla Berserker in
-- workspace.Mobs. Visual only — it never attacks or moves you.
-- Pill: GB on the shared dock toggles it (GB· while off). getgenv().SB2GorillaTracerToggle()
-- Live-reload safe: running it again replaces the old copy and keeps the on/off state.
if game:GetService('Players').LocalPlayer.Name ~= 'NickB926' then
	return
end

local BUILD = 'gorilla-tracer-v2-nopill'
local TARGET = 'gorilla berserker'
local COLOR = Color3.fromRGB(255, 150, 30)
local PILL_ON = Color3.fromRGB(255, 170, 60)
local PILL_OFF = Color3.fromRGB(150, 150, 150)
local SHOW_PILL = false -- GB pill hidden for now (user request); set true to bring it back

local Players = game:GetService('Players')
local RunService = game:GetService('RunService')
local LocalPlayer = Players.LocalPlayer
local G = getgenv()

local prev = G.SB2GorillaTracer
local wasOn = true
if type(prev) == 'table' then
	wasOn = prev.enabled ~= false
	if type(prev.stop) == 'function' then
		pcall(prev.stop)
	end
end

local state = { enabled = wasOn, build = BUILD }
G.SB2GorillaTracer = state

local hasDrawing = typeof(Drawing) == 'table' and type(Drawing.new) == 'function'
local entries = {} -- model -> { line, text, hl }
local conns = {}

local function hui()
	local ok, h = pcall(function()
		return gethui and gethui()
	end)
	if ok and h then
		return h
	end
	return game:GetService('CoreGui')
end

local function isTarget(m)
	return m and m:IsA('Model') and string.find(string.lower(m.Name), TARGET, 1, true) ~= nil
end

local function myRoot()
	local char = LocalPlayer.Character
	if not char then
		local f = workspace:FindFirstChild('Characters')
		char = f and f:FindFirstChild(LocalPlayer.Name)
	end
	return char and (char:FindFirstChild('HumanoidRootPart') or char.PrimaryPart)
end

local function clear(m)
	local e = entries[m]
	if not e then
		return
	end
	entries[m] = nil
	for _, d in ipairs({ e.line, e.text }) do
		pcall(function()
			d.Visible = false
			d:Remove()
		end)
	end
	if e.hl then
		pcall(function()
			e.hl:Destroy()
		end)
	end
end

local function clearAll()
	for m in pairs(entries) do
		clear(m)
	end
end

local function ensure(m)
	local e = entries[m]
	if e then
		return e
	end
	e = {}
	if hasDrawing then
		e.line = Drawing.new('Line')
		e.line.Thickness = 2
		e.line.Color = COLOR
		e.line.Transparency = 1
		e.line.Visible = false
		e.text = Drawing.new('Text')
		e.text.Size = 16
		e.text.Center = true
		e.text.Outline = true
		e.text.Color = COLOR
		e.text.Visible = false
	end
	pcall(function()
		local hl = Instance.new('Highlight')
		hl.Name = 'GorillaTracerHL'
		hl.FillColor = COLOR
		hl.FillTransparency = 0.6
		hl.OutlineColor = COLOR
		hl.OutlineTransparency = 0
		hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
		hl.Adornee = m
		hl.Parent = hui()
		e.hl = hl
	end)
	entries[m] = e
	return e
end

local function hpOf(m)
	local ent = m:FindFirstChild('Entity')
	local hp = ent and ent:FindFirstChild('Health')
	local v = hp and hp.Value
	return type(v) == 'number' and v or nil
end

local function shortNum(n)
	if n >= 1e9 then
		return ('%.1fB'):format(n / 1e9)
	elseif n >= 1e6 then
		return ('%.1fM'):format(n / 1e6)
	elseif n >= 1e3 then
		return ('%.1fK'):format(n / 1e3)
	end
	return tostring(math.floor(n))
end

local function step()
	if not state.enabled then
		return
	end
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	local mine = myRoot()
	local vp = cam.ViewportSize
	local origin = Vector2.new(vp.X * 0.5, vp.Y - 4)
	for m, e in pairs(entries) do
		local root = m.Parent and (m:FindFirstChild('HumanoidRootPart') or m.PrimaryPart)
		local hp = root and hpOf(m)
		if not root or (hp and hp <= 0) then
			clear(m)
		elseif e.line then
			local anchor = m:FindFirstChild('HealthPos')
			local wpos = (anchor and anchor.Position) or (root.Position + Vector3.new(0, 4, 0))
			local v = cam:WorldToViewportPoint(wpos)
			local p = Vector2.new(v.X, v.Y)
			if v.Z <= 0 then
				-- behind the camera: mirror and push to the bottom edge so the line points the right way
				p = Vector2.new(vp.X - v.X, vp.Y - 4)
			end
			e.line.From = origin
			e.line.To = p
			e.line.Visible = true
			local dist = mine and math.floor((mine.Position - root.Position).Magnitude) or 0
			e.text.Text = ('Gorilla Berserker  %s  [%dst]'):format(hp and shortNum(hp) or '?', dist)
			e.text.Position = p - Vector2.new(0, 20)
			e.text.Visible = v.Z > 0
		end
	end
end

local function scan()
	local mobs = workspace:FindFirstChild('Mobs')
	if not mobs then
		return
	end
	for _, m in ipairs(mobs:GetChildren()) do
		if isTarget(m) then
			ensure(m)
		end
	end
end

local function hookMobs(mobs)
	table.insert(conns, mobs.ChildAdded:Connect(function(m)
		if state.enabled and isTarget(m) then
			task.wait(0.2) -- let the model's parts replicate
			ensure(m)
		end
	end))
	table.insert(conns, mobs.ChildRemoved:Connect(clear))
end

local function refreshPill()
	local on = state.enabled
	local dock = G.SB2PillDock
	local pill = dock and dock.pills and dock.pills.GB
	if pill then
		pill.Text = on and 'GB' or 'GB·'
		pill.TextColor3 = on and PILL_ON or PILL_OFF
	end
end

local function setEnabled(on)
	state.enabled = on == true
	if state.enabled then
		scan()
	else
		clearAll()
	end
	refreshPill()
end

state.stop = function()
	state.enabled = false
	for _, c in ipairs(conns) do
		pcall(function()
			c:Disconnect()
		end)
	end
	table.clear(conns)
	clearAll()
end

G.SB2GorillaTracerSetEnabled = setEnabled
G.SB2GorillaTracerToggle = function()
	setEnabled(not state.enabled)
end

table.insert(conns, RunService.RenderStepped:Connect(function()
	pcall(step)
end))

local mobs = workspace:FindFirstChild('Mobs')
if mobs then
	hookMobs(mobs)
else
	table.insert(conns, workspace.ChildAdded:Connect(function(c)
		if c.Name == 'Mobs' then
			hookMobs(c)
			if state.enabled then
				scan()
			end
		end
	end))
end
if state.enabled then
	scan()
end

-- Hidden: take any old GB pill off the dock.
if not SHOW_PILL then
	pcall(function()
		local dock = G.SB2PillDock
		if dock then
			if dock.specs then
				dock.specs.GB = nil
			end
			if dock.pills and dock.pills.GB then
				dock.pills.GB:Destroy()
				dock.pills.GB = nil
			end
		end
	end)
end

if SHOW_PILL then pcall(function()
	if type(G.SB2RegisterPill) ~= 'function' then
		local src = readfile('PlayerTools/PillDock.lua')
		assert(loadstring(src))()
	end
	if type(G.SB2RegisterPill) == 'function' then
		G.SB2RegisterPill({
			id = 'GB',
			text = state.enabled and 'GB' or 'GB·',
			textColor = state.enabled and PILL_ON or PILL_OFF,
			strokeColor = Color3.fromRGB(150, 100, 40),
			onClick = function()
				G.SB2GorillaTracerToggle()
			end,
		})
		refreshPill()
	end
end) end

print('[GorillaTracer] loaded ' .. BUILD .. (hasDrawing and '' or ' (no Drawing API: Highlight only)'))
