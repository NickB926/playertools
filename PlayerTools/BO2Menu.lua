--[[
	PlayerTools/BO2Menu.lua (bo2-menu-v1)
	Old-school mod-menu style for PlayerTools: a list panel driven by the keyboard.
	Pick the 'BO2' theme (Settings > Theme) and the menu key (Home) opens this instead of the window.
	  Up / Down     move            Enter      select / open / toggle
	  Left / Right  change value    Backspace  back (closes at the top)
	  Shift + Left/Right            change sliders 10x faster
	It drives the same controls as the normal window (Library tabs > boxes > items).
	Returns function(Library).
]]
local VERSION = 'bo2-menu-v1'

return function(Library)
	local G = getgenv()
	if type(G.SB2BO2Menu) == 'table' and G.SB2BO2Menu.destroy then
		pcall(G.SB2BO2Menu.destroy)
	end

	local UIS = game:GetService('UserInputService')
	local CAS = game:GetService('ContextActionService')
	local RunService = game:GetService('RunService')
	local TweenService = game:GetService('TweenService')

	local SETTINGS_FILE = 'Ataraxia/bo2menu'
	local ACCENTS = {
		{ 'Cyan', Color3.fromRGB(0, 190, 255) },
		{ 'Red', Color3.fromRGB(235, 40, 40) },
		{ 'Green', Color3.fromRGB(40, 220, 90) },
		{ 'Purple', Color3.fromRGB(160, 70, 255) },
		{ 'Orange', Color3.fromRGB(255, 140, 0) },
		{ 'Pink', Color3.fromRGB(255, 70, 170) },
		{ 'White', Color3.fromRGB(235, 235, 235) },
		{ 'Rainbow', nil },
	}
	local cfg = { accent = 'Cyan', side = 'Right' }
	pcall(function()
		if isfile(SETTINGS_FILE) then
			local a, s = readfile(SETTINGS_FILE):match('^(%w+)%s+(%w+)')
			if a then
				cfg.accent = a
			end
			if s == 'Left' or s == 'Right' then
				cfg.side = s
			end
		end
	end)
	local function saveCfg()
		pcall(function()
			if not isfolder('Ataraxia') then
				makefolder('Ataraxia')
			end
			writefile(SETTINGS_FILE, cfg.accent .. ' ' .. cfg.side)
		end)
	end

	local M = { version = VERSION, open = false, lib = Library }
	G.SB2BO2Menu = M
	Library.BO2 = M
	local conns = {}

	---------------------------------------------------------------------------
	-- GUI
	---------------------------------------------------------------------------
	local WIDTH, ROW_H, VISIBLE = 330, 26, 13
	local gui = Instance.new('ScreenGui')
	gui.Name = 'PT_BO2Menu'
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 9999
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Enabled = false
	local okHui = pcall(function()
		gui.Parent = (gethui and gethui()) or game:GetService('CoreGui')
	end)
	if not okHui or not gui.Parent then
		gui.Parent = game:GetService('Players').LocalPlayer:WaitForChild('PlayerGui')
	end

	local panel = Instance.new('Frame')
	panel.Name = 'Panel'
	panel.Size = UDim2.fromOffset(WIDTH, 92 + ROW_H * VISIBLE + 46)
	panel.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
	panel.BackgroundTransparency = 0.25
	panel.BorderSizePixel = 0
	panel.AnchorPoint = Vector2.new(1, 0.5)
	panel.Parent = gui
	local stroke = Instance.new('UIStroke')
	stroke.Thickness = 2
	stroke.Parent = panel

	local header = Instance.new('Frame')
	header.Size = UDim2.new(1, 0, 0, 62)
	header.BorderSizePixel = 0
	header.Parent = panel
	local headGrad = Instance.new('UIGradient')
	headGrad.Rotation = 90
	headGrad.Transparency = NumberSequence.new(0, 0.15)
	headGrad.Parent = header
	local title = Instance.new('TextLabel')
	title.BackgroundTransparency = 1
	title.Size = UDim2.new(1, 0, 1, 0)
	title.Font = Enum.Font.GothamBlack
	title.TextSize = 30
	title.TextColor3 = Color3.new(1, 1, 1)
	title.TextStrokeTransparency = 0.4
	title.Text = 'PlayerTools'
	title.Parent = header

	local sub = Instance.new('TextLabel')
	sub.BackgroundTransparency = 1
	sub.Position = UDim2.fromOffset(0, 64)
	sub.Size = UDim2.new(1, 0, 0, 24)
	sub.Font = Enum.Font.GothamBold
	sub.TextSize = 15
	sub.TextColor3 = Color3.new(1, 1, 1)
	sub.Text = 'Main Menu'
	sub.Parent = panel
	local subLine = Instance.new('Frame')
	subLine.BorderSizePixel = 0
	subLine.Position = UDim2.new(0, 10, 0, 88)
	subLine.Size = UDim2.new(1, -20, 0, 2)
	subLine.Parent = panel

	local list = Instance.new('Frame')
	list.BackgroundTransparency = 1
	list.ClipsDescendants = true
	list.Position = UDim2.fromOffset(0, 92)
	list.Size = UDim2.new(1, 0, 0, ROW_H * VISIBLE)
	list.Parent = panel

	local scroller = Instance.new('Frame')
	scroller.Name = 'Scroller'
	scroller.BorderSizePixel = 0
	scroller.Size = UDim2.new(1, -12, 0, ROW_H - 2)
	scroller.Position = UDim2.fromOffset(6, 1)
	scroller.BackgroundTransparency = 0.15
	scroller.Parent = list
	local scGrad = Instance.new('UIGradient')
	scGrad.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.75, 0.25),
		NumberSequenceKeypoint.new(1, 0.85),
	})
	scGrad.Parent = scroller

	local rows = {}
	for i = 1, VISIBLE do
		local r = Instance.new('Frame')
		r.BackgroundTransparency = 1
		r.Size = UDim2.new(1, 0, 0, ROW_H)
		r.Position = UDim2.fromOffset(0, (i - 1) * ROW_H)
		r.ZIndex = 3
		r.Parent = list
		local l = Instance.new('TextLabel')
		l.BackgroundTransparency = 1
		l.Position = UDim2.fromOffset(16, 0)
		l.Size = UDim2.new(1, -120, 1, 0)
		l.Font = Enum.Font.GothamSemibold
		l.TextSize = 15
		l.TextXAlignment = Enum.TextXAlignment.Left
		l.TextTruncate = Enum.TextTruncate.AtEnd
		l.TextColor3 = Color3.new(1, 1, 1)
		l.TextStrokeTransparency = 0.6
		l.ZIndex = 4
		l.Parent = r
		local v = Instance.new('TextLabel')
		v.BackgroundTransparency = 1
		v.AnchorPoint = Vector2.new(1, 0)
		v.Position = UDim2.new(1, -14, 0, 0)
		v.Size = UDim2.fromOffset(150, ROW_H)
		v.Font = Enum.Font.GothamBold
		v.TextSize = 14
		v.TextXAlignment = Enum.TextXAlignment.Right
		v.TextTruncate = Enum.TextTruncate.AtEnd
		v.TextColor3 = Color3.new(1, 1, 1)
		v.TextStrokeTransparency = 0.6
		v.ZIndex = 4
		v.Parent = r
		rows[i] = { frame = r, label = l, value = v }
	end

	local bar = Instance.new('Frame') -- scrollbar
	bar.BorderSizePixel = 0
	bar.AnchorPoint = Vector2.new(1, 0)
	bar.Position = UDim2.new(1, -2, 0, 0)
	bar.Size = UDim2.new(0, 3, 0, 20)
	bar.ZIndex = 5
	bar.Parent = list

	local tip = Instance.new('TextLabel')
	tip.BackgroundTransparency = 1
	tip.Position = UDim2.new(0, 10, 1, -44)
	tip.Size = UDim2.new(1, -20, 0, 22)
	tip.Font = Enum.Font.Gotham
	tip.TextSize = 12
	tip.TextWrapped = true
	tip.TextXAlignment = Enum.TextXAlignment.Left
	tip.TextColor3 = Color3.fromRGB(190, 190, 190)
	tip.Text = ''
	tip.Parent = panel
	local foot = Instance.new('TextLabel')
	foot.BackgroundTransparency = 1
	foot.Position = UDim2.new(0, 0, 1, -20)
	foot.Size = UDim2.new(1, 0, 0, 18)
	foot.Font = Enum.Font.GothamBold
	foot.TextSize = 11
	foot.TextColor3 = Color3.fromRGB(160, 160, 160)
	foot.Text = '↑↓ Move   Enter Select   ←→ Change   Backspace Back'
	foot.Parent = panel

	local inputBox = Instance.new('TextBox') -- for Input items
	inputBox.Visible = false
	inputBox.ClearTextOnFocus = false
	inputBox.Position = UDim2.new(0, 10, 1, -46)
	inputBox.Size = UDim2.new(1, -20, 0, 24)
	inputBox.BackgroundColor3 = Color3.fromRGB(20, 20, 20)
	inputBox.BorderSizePixel = 0
	inputBox.Font = Enum.Font.GothamSemibold
	inputBox.TextSize = 14
	inputBox.TextColor3 = Color3.new(1, 1, 1)
	inputBox.PlaceholderText = 'type, then Enter'
	inputBox.ZIndex = 10
	inputBox.Parent = panel

	local function accentColor()
		for _, a in ipairs(ACCENTS) do
			if a[1] == cfg.accent then
				return a[2]
			end
		end
		return ACCENTS[1][2]
	end
	local function paintAccent(c)
		header.BackgroundColor3 = c
		subLine.BackgroundColor3 = c
		scroller.BackgroundColor3 = c
		stroke.Color = c
		bar.BackgroundColor3 = c
	end
	local function placePanel()
		if cfg.side == 'Left' then
			panel.AnchorPoint = Vector2.new(0, 0.5)
			panel.Position = UDim2.new(0, 24, 0.5, 0)
		else
			panel.AnchorPoint = Vector2.new(1, 0.5)
			panel.Position = UDim2.new(1, -24, 0.5, 0)
		end
	end
	placePanel()
	paintAccent(accentColor() or Color3.new(1, 0, 0))
	table.insert(conns, RunService.Heartbeat:Connect(function()
		if M.open and cfg.accent == 'Rainbow' then
			paintAccent(Color3.fromHSV((os.clock() * 0.15) % 1, 0.85, 1))
		end
	end))

	---------------------------------------------------------------------------
	-- Menu model
	---------------------------------------------------------------------------
	local stack = {}
	local function cur()
		return stack[#stack]
	end

	local function fmtNum(v, rounding)
		v = tonumber(v) or 0
		if (rounding or 0) <= 0 then
			return tostring(math.floor(v + 0.5))
		end
		return (('%.' .. rounding .. 'f'):format(v)):gsub('%.?0+$', '')
	end

	local function boxPage(box)
		return {
			title = box.Title or 'Box',
			build = function()
				local out = {}
				for _, it in ipairs(box.Items or {}) do
					if not (type(it.obj) == 'table' and it.obj.Destroyed) then
						out[#out + 1] = it
					end
				end
				return out
			end,
		}
	end

	local function tabPage(tab)
		return {
			title = tab.Name,
			build = function()
				local out = {}
				local boxes = tab.Boxes or {}
				-- left column first, then right (reading order of the window)
				for _, side in ipairs({ 'Left', 'Right' }) do
					for _, b in ipairs(boxes) do
						if (b.Side or 'Left') == side and #(b.Items or {}) > 0 then
							out[#out + 1] = { kind = 'Sub', text = b.Title or 'Box', page = function()
								return boxPage(b)
							end }
						end
					end
				end
				return out
			end,
		}
	end

	local settingsPage
	local function rootPage()
		return {
			title = 'Main Menu',
			build = function()
				local out = {}
				local tabs = {}
				local settingsTab
				for _, t in ipairs(Library.TabOrder or {}) do
					if t.Name == 'Settings' then
						settingsTab = t
					else
						tabs[#tabs + 1] = t
					end
				end
				tabs[#tabs + 1] = settingsTab -- Settings last, like the window
				for _, t in ipairs(tabs) do
					local n = 0
					for _, b in ipairs(t.Boxes or {}) do
						n += #(b.Items or {})
					end
					if n > 0 then
						out[#out + 1] = { kind = 'Sub', text = t.Name, page = function()
							local tp = tabPage(t)
							local items = tp.build()
							if #items == 1 then
								return items[1].page() -- one box: open it straight away
							end
							return tp
						end }
					end
				end
				out[#out + 1] = { kind = 'Sub', text = 'Menu Settings', page = function()
					return settingsPage()
				end }
				return out
			end,
		}
	end

	settingsPage = function()
		return {
			title = 'Menu Settings',
			build = function()
				local names = {}
				for i, a in ipairs(ACCENTS) do
					names[i] = a[1]
				end
				return {
					{ kind = 'Choice', text = 'Colour', values = names, get = function()
						return cfg.accent
					end, set = function(v)
						cfg.accent = v
						saveCfg()
						if accentColor() then
							paintAccent(accentColor())
						end
					end },
					{ kind = 'Choice', text = 'Side', values = { 'Right', 'Left' }, get = function()
						return cfg.side
					end, set = function(v)
						cfg.side = v
						saveCfg()
						placePanel()
					end },
					{ kind = 'Button', text = 'Switch to the normal window', cb = function()
						M.toggle(false)
						Library:ApplyTheme('Default', false)
						local opt = Library.Options and Library.Options.ATA_Theme
						if opt and opt.SetValue then
							pcall(function()
								opt:SetValue('Default')
							end)
						end
						Library:Toggle(true)
					end },
				}
			end,
		}
	end

	local function selectable(it)
		return it and it.kind ~= 'Label'
	end

	local function valueText(it)
		local o = it.obj
		if it.kind == 'Toggle' then
			return o.Value and 'ON' or 'OFF', o.Value and Color3.fromRGB(80, 255, 120) or Color3.fromRGB(255, 90, 90)
		elseif it.kind == 'Slider' then
			return '< ' .. fmtNum(o.Value, it.rounding) .. ' >'
		elseif it.kind == 'Dropdown' then
			if o.Multi then
				local n = 0
				for _, on in pairs(type(o.Value) == 'table' and o.Value or {}) do
					if on then
						n += 1
					end
				end
				return ('%d selected  >'):format(n)
			end
			return '< ' .. tostring(o.Value ~= nil and o.Value ~= '' and o.Value or 'None') .. ' >'
		elseif it.kind == 'Input' then
			local s = tostring(o.Value or '')
			return s == '' and '[edit]' or s
		elseif it.kind == 'Choice' then
			return '< ' .. tostring(it.get()) .. ' >'
		elseif it.kind == 'Sub' then
			return '>'
		elseif it.kind == 'MultiValue' then
			local on = it.get()
			return on and 'ON' or 'OFF', on and Color3.fromRGB(80, 255, 120) or Color3.fromRGB(255, 90, 90)
		end
		return ''
	end

	local function render()
		local pg = cur()
		if not pg then
			return
		end
		pg.items = pg.build()
		local items = pg.items
		if #items == 0 then
			items[1] = { kind = 'Label', text = '(empty)' }
		end
		pg.sel = math.clamp(pg.sel or 1, 1, #items)
		if not selectable(items[pg.sel]) then
			for i = 1, #items do
				if selectable(items[i]) then
					pg.sel = i
					break
				end
			end
		end
		pg.scroll = pg.scroll or 0
		if pg.sel <= pg.scroll then
			pg.scroll = pg.sel - 1
		elseif pg.sel > pg.scroll + VISIBLE then
			pg.scroll = pg.sel - VISIBLE
		end
		pg.scroll = math.clamp(pg.scroll, 0, math.max(0, #items - VISIBLE))
		sub.Text = pg.title
		for i = 1, VISIBLE do
			local it = items[pg.scroll + i]
			local r = rows[i]
			if it then
				r.frame.Visible = true
				local isLabel = it.kind == 'Label'
				r.label.Text = tostring(it.text or '')
				r.label.TextColor3 = isLabel and Color3.fromRGB(150, 150, 150) or Color3.new(1, 1, 1)
				r.label.Font = isLabel and Enum.Font.GothamBold or Enum.Font.GothamSemibold
				r.label.TextSize = isLabel and 12 or 15
				local vt, vc = valueText(it)
				r.value.Text = vt or ''
				r.value.TextColor3 = vc or Color3.new(1, 1, 1)
			else
				r.frame.Visible = false
			end
		end
		local y = (pg.sel - pg.scroll - 1) * ROW_H + 1
		TweenService:Create(scroller, TweenInfo.new(0.08, Enum.EasingStyle.Quad), { Position = UDim2.fromOffset(6, y) }):Play()
		if #items > VISIBLE then
			bar.Visible = true
			local h = math.max(16, ROW_H * VISIBLE * VISIBLE / #items)
			bar.Size = UDim2.new(0, 3, 0, h)
			bar.Position = UDim2.new(1, -2, 0, (ROW_H * VISIBLE - h) * pg.scroll / math.max(1, #items - VISIBLE))
		else
			bar.Visible = false
		end
		local it = items[pg.sel]
		tip.Text = (it and it.tip) and tostring(it.tip) or ''
	end
	M.render = render

	local function push(page)
		if page then
			page.sel = 1
			page.scroll = 0
			table.insert(stack, page)
			render()
		end
	end

	local function back()
		if #stack > 1 then
			table.remove(stack)
			render()
		else
			M.toggle(false)
		end
	end

	local function move(d)
		local pg = cur()
		local items = pg and pg.items
		if not items or #items == 0 then
			return
		end
		local i = pg.sel
		for _ = 1, #items do
			i += d
			if i < 1 then
				i = #items
			elseif i > #items then
				i = 1
			end
			if selectable(items[i]) then
				break
			end
		end
		pg.sel = i
		render()
	end

	local function multiPage(it)
		local o = it.obj
		return {
			title = it.text,
			build = function()
				local out = {}
				for _, name in ipairs(o.Values or {}) do
					out[#out + 1] = { kind = 'MultiValue', text = tostring(name), get = function()
						return type(o.Value) == 'table' and o.Value[name] == true
					end, flip = function()
						local nv = {}
						for k, v in pairs(type(o.Value) == 'table' and o.Value or {}) do
							nv[k] = v
						end
						nv[name] = not nv[name] or nil
						pcall(function()
							o:SetValue(nv)
						end)
					end }
				end
				return out
			end,
		}
	end

	local function change(it, d, fast)
		local o = it.obj
		if it.kind == 'Toggle' then
			pcall(function()
				o:SetValue(not o.Value)
			end)
		elseif it.kind == 'Slider' then
			local unit = 10 ^ -(it.rounding or 0)
			local range = (tonumber(o.Max) or 100) - (tonumber(o.Min) or 0)
			local step = unit
			if range / unit > 100 then
				step = math.max(unit, math.floor(range / 50 / unit + 0.5) * unit)
			end
			if fast then
				step *= 10
			end
			local nv = math.clamp((tonumber(o.Value) or 0) + d * step, tonumber(o.Min) or 0, tonumber(o.Max) or 100)
			nv = math.floor(nv / unit + 0.5) * unit
			pcall(function()
				o:SetValue(nv)
			end)
		elseif it.kind == 'Dropdown' and not o.Multi then
			local vals = o.Values or {}
			if #vals == 0 then
				return
			end
			local idx = 0
			for i, v in ipairs(vals) do
				if v == o.Value then
					idx = i
				end
			end
			idx = ((idx - 1 + d) % #vals) + 1
			pcall(function()
				o:SetValue(vals[idx])
			end)
		elseif it.kind == 'Choice' then
			local idx = 1
			for i, v in ipairs(it.values) do
				if v == it.get() then
					idx = i
				end
			end
			idx = ((idx - 1 + d) % #it.values) + 1
			it.set(it.values[idx])
		elseif it.kind == 'MultiValue' then
			it.flip()
		end
		render()
	end

	local function flash(i)
		local r = rows[i]
		if r then
			r.label.TextColor3 = accentColor() or Color3.new(1, 1, 0)
			task.delay(0.15, render)
		end
	end

	local editing
	local function activate()
		local pg = cur()
		local it = pg and pg.items and pg.items[pg.sel]
		if not it then
			return
		end
		if it.kind == 'Sub' then
			push(it.page())
		elseif it.kind == 'Button' then
			flash(pg.sel - pg.scroll)
			if type(it.cb) == 'function' then
				task.spawn(it.cb)
			end
		elseif it.kind == 'Dropdown' and it.obj.Multi then
			push(multiPage(it))
		elseif it.kind == 'Input' then
			editing = it
			tip.Visible = false
			inputBox.Visible = true
			inputBox.Text = tostring(it.obj.Value or '')
			inputBox:CaptureFocus()
		else
			change(it, 1, false)
		end
	end

	table.insert(conns, inputBox.FocusLost:Connect(function(enter)
		local it = editing
		editing = nil
		inputBox.Visible = false
		tip.Visible = true
		if enter and it then
			pcall(function()
				it.obj:SetValue(inputBox.Text)
			end)
		end
		render()
	end))

	---------------------------------------------------------------------------
	-- Keys (only while open; sinks them so arrows don't turn the camera)
	---------------------------------------------------------------------------
	local ACTION = 'PT_BO2Menu_Nav'
	local BLOCK = 'PT_BO2Menu_ArrowBlock'
	local ARROWS = { Enum.KeyCode.Up, Enum.KeyCode.Down, Enum.KeyCode.Left, Enum.KeyCode.Right }
	local repeatToken = 0
	local function doKey(key, shift)
		if key == Enum.KeyCode.Up then
			move(-1)
		elseif key == Enum.KeyCode.Down then
			move(1)
		elseif key == Enum.KeyCode.Left or key == Enum.KeyCode.Right then
			local pg = cur()
			local it = pg and pg.items and pg.items[pg.sel]
			if it and it.kind ~= 'Sub' and it.kind ~= 'Button' and it.kind ~= 'Input' and it.kind ~= 'Label' then
				change(it, key == Enum.KeyCode.Left and -1 or 1, shift)
			elseif it and it.kind == 'Sub' and key == Enum.KeyCode.Right then
				activate()
			elseif key == Enum.KeyCode.Left and #stack > 1 then
				back() -- on the first page Left does nothing (only Backspace closes)
			end
		elseif key == Enum.KeyCode.Return or key == Enum.KeyCode.KeypadEnter then
			activate()
		elseif key == Enum.KeyCode.Backspace then
			back()
		end
	end
	local function onAction(_, state, input)
		if not M.open then
			return Enum.ContextActionResult.Sink -- BO2 mode, menu closed: arrows still do nothing in game
		end
		if state ~= Enum.UserInputState.Begin then
			if state == Enum.UserInputState.End then
				repeatToken += 1
			end
			return Enum.ContextActionResult.Sink
		end
		local key = input.KeyCode
		local shift = UIS:IsKeyDown(Enum.KeyCode.LeftShift) or UIS:IsKeyDown(Enum.KeyCode.RightShift)
		doKey(key, shift)
		-- hold to repeat (arrows only)
		if key == Enum.KeyCode.Up or key == Enum.KeyCode.Down or key == Enum.KeyCode.Left or key == Enum.KeyCode.Right then
			repeatToken += 1
			local my = repeatToken
			task.delay(0.35, function()
				while repeatToken == my and M.open and UIS:IsKeyDown(key) do
					doKey(key, UIS:IsKeyDown(Enum.KeyCode.LeftShift) or UIS:IsKeyDown(Enum.KeyCode.RightShift))
					task.wait(0.06)
				end
			end)
		end
		return Enum.ContextActionResult.Sink
	end

	-- for testing from the console: M.key('Down'), M.key('Return'), M.dump()
	function M.key(name, shift)
		doKey(Enum.KeyCode[name], shift)
	end
	function M.dump()
		local pg = cur()
		local out = { (pg and pg.title or '?') .. ' sel ' .. tostring(pg and pg.sel) }
		for i = 1, VISIBLE do
			local r = rows[i]
			if r.frame.Visible then
				out[#out + 1] = ((pg.sel - pg.scroll) == i and '> ' or '  ') .. r.label.Text .. '  ' .. r.value.Text
			end
		end
		return table.concat(out, '\n')
	end

	function M.toggle(force)
		local want
		if force == true or force == false then
			want = force
		else
			want = not M.open
		end
		M.open = want
		gui.Enabled = want
		if want then
			if #stack == 0 then
				push(rootPage())
			else
				render()
			end
			CAS:BindActionAtPriority(ACTION, onAction, false, 100000,
				Enum.KeyCode.Return, Enum.KeyCode.KeypadEnter, Enum.KeyCode.Backspace)
		else
			repeatToken += 1
			pcall(function()
				CAS:UnbindAction(ACTION)
			end)
			if editing then
				inputBox:ReleaseFocus(false)
			end
		end
	end

	-- Switching theme while a menu is open: hand over between the window and this menu.
	local origApply = Library.ApplyTheme
	function Library:ApplyTheme(name, silent)
		local wasBO2 = type(self.GetTheme) == 'function' and self:GetTheme() == 'BO2'
		local r = origApply(self, name, silent)
		local nowBO2 = type(self.GetTheme) == 'function' and self:GetTheme() == 'BO2'
		if nowBO2 and not wasBO2 then
			local main = self.ScreenGui and self.ScreenGui:FindFirstChild('Main')
			if main then
				main.Visible = false
			end
			if self._showPill then
				self._showPill.Visible = false
			end
			self.Toggled = false
			stack = {}
			M.setArrowBlock(true)
			M.toggle(true)
		elseif wasBO2 and not nowBO2 then
			M.toggle(false)
			M.setArrowBlock(false)
		end
		return r
	end
	M._origApply = origApply

	-- Arrow keys: while BO2 is the theme they never walk or turn the camera; they drive this menu.
	local blocking = false
	function M.setArrowBlock(on)
		if on and not blocking then
			blocking = true
			CAS:BindActionAtPriority(BLOCK, onAction, false, 100000, table.unpack(ARROWS))
		elseif not on and blocking then
			blocking = false
			pcall(function()
				CAS:UnbindAction(BLOCK)
			end)
		end
	end

	function M.destroy()
		M.setArrowBlock(false)
		M.toggle(false)
		for _, c in ipairs(conns) do
			pcall(function()
				c:Disconnect()
			end)
		end
		if Library.ApplyTheme ~= origApply then
			Library.ApplyTheme = origApply
		end
		Library.BO2 = nil
		gui:Destroy()
	end

	-- While BO2 is the theme the normal window must never show: anything that makes it visible
	-- (load finishing, theme dropdown, show pill) gets the BO2 menu instead.
	local function isBO2()
		return type(Library.GetTheme) == 'function' and Library:GetTheme() == 'BO2'
	end
	local guarding = false
	local function guardMain()
		local main = Library.ScreenGui and Library.ScreenGui:FindFirstChild('Main')
		if not main or guarding then
			return
		end
		guarding = true
		table.insert(conns, main:GetPropertyChangedSignal('Visible'):Connect(function()
			if main.Visible and isBO2() then
				main.Visible = false
				Library.Toggled = false
				Library.Open = false
				if Library._showPill then
					Library._showPill.Visible = false
				end
				if not M.open then
					M.toggle(true)
				end
			end
		end))
		if Library._showPill then
			local pill = Library._showPill
			table.insert(conns, pill:GetPropertyChangedSignal('Visible'):Connect(function()
				if pill.Visible and isBO2() then
					pill.Visible = false
				end
			end))
		end
		if main.Visible and isBO2() then
			main.Visible = false
			Library.Toggled = false
			Library.Open = false
		end
	end
	guardMain()
	if isBO2() then
		M.setArrowBlock(true)
	end
	task.delay(1, guardMain)
	task.delay(5, guardMain)

	-- Loaded with BO2 already picked: keep the window shut, the menu key opens this.
	if type(Library.GetTheme) == 'function' and Library:GetTheme() == 'BO2' then
		task.defer(function()
			local main = Library.ScreenGui and Library.ScreenGui:FindFirstChild('Main')
			if main and main.Visible then
				main.Visible = false
				Library.Toggled = false
				Library.Open = false
			end
			if Library._showPill then
				Library._showPill.Visible = false
			end
		end)
	end

	print(('[BO2Menu] loaded %s'):format(VERSION))
	return M
end
