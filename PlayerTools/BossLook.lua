-- BossLook.lua: the game's own boss bars, with the real HP written on them, in the top middle and a bit bigger.
-- In the corner they sit where the party list goes; from the middle both fit (PartyLook.lua).
-- Right of each bar: Water Blast and Everfrost Strike with that boss's freeze cooldown (timers: FreezeTimers.lua).
-- Crossed out: this boss can never be frozen. While one is frozen the bar is deep blue (Water Blast) or
-- turquoise (Everfrost Strike), shrinking as the freeze runs out. Both at once: one on each half.
-- Helpers of a boss (Terror's tentacles) are small, stacked on the right of the boss's own bar.
-- Only that is added and the box is moved: the game still makes, fills and removes the bars. Off puts it all back.
local VERSION = 'boss-look-v14-stack'
local G = getgenv()
if type(G.SB2BossLook) == 'table' and type(G.SB2BossLook.set) == 'function' then
	pcall(G.SB2BossLook.set, false)
end
local Tags = game:GetService('CollectionService')
local LP = game:GetService('Players').LocalPlayer
local PG = LP:WaitForChild('PlayerGui')
local S = { version = VERSION, on = false, token = 0 }
G.SB2BossLook = S
local RS = game:GetService('ReplicatedStorage')
S.mobs = {} -- bosses whose timers are on a bar: the mob panel stays away from those
local ICON, ROOM = 30, 72 -- icon size, and the room between two bars for them
local BIGGER, TOP = 1.3, -54 -- TOP is above zero: the strip next to Roblox's own buttons is free

local changed, labels = {}, {} -- labels[the game's bar] = our number on it
local function set(o, props)
	local c = changed[o] or {}
	changed[o] = c
	for k, v in pairs(props) do
		if c[k] == nil then
			c[k] = { o[k] }
		end
		o[k] = v
	end
end
local function short(n)
	if n >= 1e9 then
		return ('%.2fB'):format(n / 1e9)
	elseif n >= 1e6 then
		return ('%.2fM'):format(n / 1e6)
	elseif n >= 1e4 then
		return ('%.0fK'):format(n / 1e3)
	end
	return tostring(math.floor(n))
end

local ICE = { WB = Color3.fromRGB(35, 110, 255), EF = Color3.fromRGB(0, 190, 185) }
local ICETEXT = { WB = Color3.fromRGB(120, 180, 255), EF = Color3.fromRGB(90, 240, 230) }
local READY, WAIT = Color3.fromRGB(110, 235, 120), Color3.fromRGB(255, 185, 80)
local NEVER = Color3.fromRGB(235, 60, 60)
local marks = {} -- marks[the game's bar] = icons and ice
local function new(class, parent, props)
	local o = Instance.new(class)
	for k, v in pairs(props) do
		o[k] = v
	end
	o.Parent = parent
	return o
end
local function icon(f, z, n, short, skill)
	local entry = RS.Database.Skills:FindFirstChild(skill)
	local tex = entry and entry:FindFirstChild('Texture')
	local box = new('Frame', f, {
		Name = 'SB2' .. short, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(1, 7 + (n - 1) * (ICON + 5), 0.525, 0), Size = UDim2.fromOffset(ICON, ICON),
		BackgroundColor3 = Color3.fromRGB(18, 20, 26), BorderSizePixel = 0, ZIndex = z,
	})
	new('UICorner', box, { CornerRadius = UDim.new(0, 5) })
	local rim = new('UIStroke', box, { Thickness = 1.5, Color = READY })
	local pic = new('ImageLabel', box, { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Image = tex and tex.Texture or '', ZIndex = z + 1 })
	new('UICorner', pic, { CornerRadius = UDim.new(0, 5) })
	local dark = new('Frame', box, { -- goes down as the cooldown runs out
		AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.fromScale(1, 0), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.4, BorderSizePixel = 0, ZIndex = z + 2,
	})
	local left = new('TextLabel', box, { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = '', TextSize = 16, TextColor3 = Color3.new(1, 1, 1), ZIndex = z + 3 })
	new('UIStroke', left, { Thickness = 1.5, Color = Color3.new(0, 0, 0) })
	local tag = new('TextLabel', box, { Position = UDim2.new(0, 0, 1, 2), Size = UDim2.new(1, 0, 0, 12), BackgroundTransparency = 1, Text = short, TextSize = 11, TextColor3 = READY, ZIndex = z + 1 })
	new('UIStroke', tag, { Thickness = 1, Color = Color3.new(0, 0, 0) })
	local cross = {}
	for n, turn in ipairs({ 45, -45 }) do
		cross[n] = new('Frame', box, {
			Name = 'Cross', AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(ICON * 1.15, 4), Rotation = turn,
			BackgroundColor3 = NEVER, BorderSizePixel = 0, ZIndex = z + 3, Visible = false,
		})
		new('UICorner', cross[n], { CornerRadius = UDim.new(1, 0) })
		new('UIStroke', cross[n], { Thickness = 1, Color = Color3.fromRGB(40, 0, 0) })
	end
	return { cross = cross, box = box, rim = rim, pic = pic, dark = dark, left = left, tag = tag }
end
local small = {} -- small[the game's bar] = it is a helper, drawn small
local function drawFreeze(b, f, bar, z, mob)
	local ask = G.SB2FreezeState
	local ok, st = pcall(ask, mob) -- not loaded yet: no icons
	local m = marks[b]
	if not ok then
		if m then
			for _, o in ipairs(m.all) do
				o:Destroy()
			end
			marks[b] = nil
		end
		return false
	end
	if not m then
		m = { WB = icon(f, z, 1, 'WB', 'Water Blast'), EF = icon(f, z, 2, 'EF', 'Everfrost Strike') }
		m.ice = {}
		for short, color in pairs(ICE) do
			m.ice[short] = new('Frame', bar, { Name = 'SB2Ice' .. short, BackgroundColor3 = color, BackgroundTransparency = 0.3, BorderSizePixel = 0, ZIndex = z - 1, Visible = false })
		end
		m.text = new('TextLabel', bar, { Name = 'SB2Frozen', Position = UDim2.fromOffset(6, 0), Size = UDim2.new(1, -6, 1, 0), BackgroundTransparency = 1, TextXAlignment = Enum.TextXAlignment.Left, TextSize = 13, Text = '', RichText = true, ZIndex = z + 1 })
		new('UIStroke', m.text, { Thickness = 1.5, Color = Color3.fromRGB(8, 20, 40) })
		m.all = { m.WB.box, m.EF.box, m.ice.WB, m.ice.EF, m.text }
		marks[b] = m
	end
	for _, short in ipairs({ 'WB', 'EF' }) do
		local o, left = m[short], st[short]
		local wait = left > 0.05
		o.left.Text = wait and tostring(math.ceil(left)) or ''
		o.dark.Size = UDim2.fromScale(1, wait and math.clamp(left / st.cooldown, 0, 1) or 0)
		o.pic.ImageColor3 = wait and Color3.fromRGB(120, 120, 125) or Color3.new(1, 1, 1)
		o.rim.Color = st.missed == short and Color3.fromRGB(255, 80, 80) or st.ice[short] and ICETEXT[short] or wait and WAIT or READY
		o.rim.Thickness = st.ice[short] and 3 or 1.5 -- the one holding it stands out
		o.tag.TextColor3 = st.ice[short] and ICETEXT[short] or wait and WAIT or READY
		local never = st.never[short]
		for _, line in ipairs(o.cross) do
			line.Visible = never
		end
		if never then
			o.left.Text, o.dark.Size = '', UDim2.fromScale(1, 0)
			o.pic.ImageColor3, o.rim.Color, o.tag.TextColor3 = Color3.fromRGB(85, 85, 90), Color3.fromRGB(110, 110, 118), Color3.fromRGB(150, 150, 158)
		end
		o.left.FontFace = G.SB2NumberFont or o.left.FontFace
		o.tag.FontFace = o.left.FontFace
		o.tag.Visible = not small[b] -- no room between the rows
	end
	m.text.FontFace = m.WB.left.FontFace
	m.text.TextSize = small[b] and 17 or 13
	local wb, ef = st.ice.WB, st.ice.EF
	for short, o in pairs(m.ice) do
		local left = st.ice[short]
		o.Visible = left ~= nil and not st.immune
		if left then
			local both = wb and ef
			o.Position = UDim2.fromScale(0, both and short == 'EF' and 0.5 or 0)
			o.Size = UDim2.fromScale(math.clamp(left / st.hold, 0, 1), both and 0.5 or 1)
		end
	end
	if st.immune then
		m.text.Text, m.text.TextColor3 = 'IMMUNE', Color3.fromRGB(200, 200, 210)
	elseif wb and ef then
		m.text.Text = ('<font color="#%s">WB %.1f</font>  <font color="#%s">EF %.1f</font>'):format(ICETEXT.WB:ToHex(), wb, ICETEXT.EF:ToHex(), ef)
	elseif wb or ef then
		local short = wb and 'WB' or 'EF'
		m.text.Text, m.text.TextColor3 = (small[b] and '%s %.1fs' or '%s FROZEN %.1fs'):format(short, wb or ef), Color3.new(1, 1, 1)
	elseif st.missed then
		m.text.Text, m.text.TextColor3 = st.missed .. ' missed', Color3.fromRGB(255, 120, 110)
	else
		m.text.Text = ''
	end
	return true
end

-- one boss with helpers: the boss in the middle, the helpers small in a column right of it
local SMALL, ROW = 0.65, 70 -- size, and the height of one helper before it is made small
local scales, claimed = {}, {} -- scales[bar's frame] = our UIScale; claimed[bar] = the health it showed last
local REST = UDim2.fromScale(1, 0.5) -- where the game leaves a bar in its box after sliding it in
local function arrange(bars)
	local list, count = {}, {}
	for _, b in ipairs(bars:GetChildren()) do
		local f = b:IsA('GuiObject') and b:FindFirstChild('Frame')
		local name = f and f:FindFirstChild('NameLabel')
		if name then
			list[#list + 1] = { b = b, f = f, name = name.Text }
			count[name.Text] = (count[name.Text] or 0) + 1
		end
	end
	local main, helpers = {}, {}
	for _, e in ipairs(list) do
		local to = (e.name:find('Tentacle') or count[e.name] > 1) and helpers or main
		to[#to + 1] = e
	end
	local stack = #main == 1 and #helpers > 0
	table.clear(small)
	local function put(e, scale, x, y) -- top left corner on the screen; the game's grid keeps moving the box around it
		local b, f = e.b, e.f
		local s = scales[f]
		if not s then
			s = new('UIScale', f, { Name = 'SB2Scale' })
			scales[f] = s
		end
		s.Scale = scale
		local w, h = f.Size.X.Scale * b.AbsoluteSize.X + f.Size.X.Offset, f.Size.Y.Scale * b.AbsoluteSize.Y + f.Size.Y.Offset
		changed[f] = changed[f] or {}
		changed[f].Position = { REST } -- not where it is now: it may still be sliding in
		set(f, { Position = UDim2.fromOffset(x - b.AbsolutePosition.X + f.AnchorPoint.X * w * scale, y - b.AbsolutePosition.Y + f.AnchorPoint.Y * h * scale) })
		return w, h
	end
	if stack then
		local one = main[1]
		local w = one.f.Size.X.Scale * one.b.AbsoluteSize.X + one.f.Size.X.Offset
		local left, top = bars.AbsolutePosition.X + (bars.AbsoluteSize.X - w) / 2, bars.AbsolutePosition.Y + 10
		put(one, 1, left, top)
		for n, e in ipairs(helpers) do
			small[e.b] = true
			put(e, SMALL, left + w + ROOM + 16, top + 3 + (n - 1) * ROW * SMALL)
		end
	end
	for _, e in ipairs(list) do
		local note = e.f:FindFirstChild('Note')
		if note and (small[e.b] or changed[note]) then
			set(note, { TextTransparency = small[e.b] and 1 or changed[note] and changed[note].TextTransparency[1] or 0 })
			local edge = note:FindFirstChildOfClass('UIStroke')
			if edge then
				set(edge, { Enabled = not small[e.b] })
			end
		end
		if not stack and scales[e.f] then -- back to the game's own places
			scales[e.f]:Destroy()
			scales[e.f] = nil
			e.f.Position = REST
		end
	end
	for f in pairs(scales) do
		if not f:IsDescendantOf(bars) then
			scales[f] = nil
		end
	end
end

local function draw(bars)
	arrange(bars)
	local shown = {}
	-- the bars don't say which boss they belong to: same name, and with two of those the same percentage
	local byName = {}
	for _, e in ipairs(Tags:GetTagged('BossBar')) do
		local h = e:FindFirstChild('HitLives') or e:FindFirstChild('Health')
		if h and e.Parent then
			local list = byName[e.Parent.Name] or {}
			byName[e.Parent.Name] = list
			list[#list + 1] = h
		end
	end
	-- a bar keeps the boss it had while the percentage fits, so equal ones do not swap
	local mine = {}
	local function percent(h)
		return math.floor(math.clamp(h.Value / h.MaxValue, 0, 1) * 100) .. '%'
	end
	for _, b in ipairs(bars:GetChildren()) do
		local f = b:IsA('GuiObject') and b:FindFirstChild('Frame')
		local name, theirs = f and f:FindFirstChild('NameLabel'), f and f:FindFirstChild('Bar') and f.Bar:FindFirstChild('Health')
		local list = name and byName[name.Text]
		local at = list and theirs and claimed[b] and table.find(list, claimed[b])
		if at and percent(claimed[b]) == theirs.Text then
			mine[b] = table.remove(list, at)
		end
	end
	for _, b in ipairs(bars:GetChildren()) do
		local f = b:IsA('GuiObject') and b:FindFirstChild('Frame')
		local bar, name = f and f:FindFirstChild('Bar'), f and f:FindFirstChild('NameLabel')
		local theirs = bar and bar:FindFirstChild('Health')
		if theirs and name then
			local list, pick = byName[name.Text] or {}, nil
			for i, h in ipairs(list) do
				if percent(h) == theirs.Text then
					pick = i
					break
				end
			end
			local h = mine[b] or #list > 0 and table.remove(list, pick or 1)
			claimed[b] = h or nil
			local t = labels[b]
			if h and not t then
				t = Instance.new('TextLabel')
				t.Name, t.BackgroundTransparency = 'SB2Boss', 1
				t.Size, t.ZIndex = UDim2.fromScale(1, 1), theirs.ZIndex
				t.FontFace, t.TextSize, t.TextColor3 = theirs.FontFace, 14, Color3.new(1, 1, 1)
				t.TextStrokeTransparency = 0.4
				t.Parent = bar
				labels[b] = t
			end
			if h then
				t.FontFace = G.SB2NumberFont or t.FontFace
				if theirs.FontFace ~= t.FontFace then -- the game's percentage next to it
					set(theirs, { FontFace = t.FontFace })
				end
				local mob = h.Parent.Parent
				if drawFreeze(b, f, bar, theirs.ZIndex, mob) then
					shown[mob] = true
				end
				t.Text = short(h.Value) .. ' / ' .. short(h.MaxValue) .. (h.Name == 'HitLives' and not small[b] and ' hits' or '')
				t.TextSize = small[b] and 18 or 14
			end
		end
	end
	S.mobs = shown
	for b in pairs(labels) do
		if not b.Parent then
			labels[b], marks[b], claimed[b] = nil, nil, nil
		end
	end
	for o in pairs(changed) do -- bars of dead bosses
		if not o.Parent or not o:IsDescendantOf(PG) then
			changed[o] = nil
		end
	end
end

local added
local function undo()
	for _, t in pairs(labels) do
		t:Destroy()
	end
	for o, props in pairs(changed) do
		for k, v in pairs(props) do
			pcall(function()
				o[k] = v[1]
			end)
		end
	end
	for _, m in pairs(marks) do
		for _, o in ipairs(m.all) do
			o:Destroy()
		end
	end
	table.clear(marks)
	for _, s in pairs(scales) do
		s:Destroy()
	end
	table.clear(scales)
	table.clear(small)
	table.clear(claimed)
	S.mobs = {}
	table.clear(labels)
	table.clear(changed)
	if added then
		added:Disconnect()
		added = nil
	end
	S.ready = false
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
		local bars = ui:WaitForChild('PlayerUI'):WaitForChild('BossHealthBars')
		if not S.on or S.token ~= my then
			return
		end
		local size = bars.Size
		set(bars, {
			AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, TOP),
			Size = UDim2.new(size.X.Scale * BIGGER, size.X.Offset * BIGGER + ROOM, size.Y.Scale * BIGGER, size.Y.Offset * BIGGER),
		})
		local grid = bars:FindFirstChildOfClass('UIGridLayout')
		if grid then
			local cell, pad = grid.CellSize, grid.CellPadding -- same bars, just further apart
			set(grid, {
				HorizontalAlignment = Enum.HorizontalAlignment.Center, CellPadding = UDim2.new(pad.X.Scale, pad.X.Offset + ROOM, pad.Y.Scale, pad.Y.Offset),
				CellSize = UDim2.new(cell.X.Scale, cell.X.Offset - ROOM * cell.X.Scale, cell.Y.Scale, cell.Y.Offset),
			})
		end
		S.ready = true
		-- the grid moved the bars (one came or went): put them right in the same frame
		added = bars.ChildAdded:Connect(function(b)
			task.defer(pcall, arrange, bars)
		end)
		while S.on and S.token == my and bars.Parent do
			local ok, err = pcall(draw, bars)
			if not ok then
				S.lastError = tostring(err)
			end
			task.wait(0.1)
		end
	end)
end

print('[BossLook] loaded ' .. VERSION)
