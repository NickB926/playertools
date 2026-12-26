--[[
	PlayerTools/Keybinds.lua  (keybinds-v2-rightclick)

	Put any on/off feature of the menu on a keyboard key:
	  right-click its switch anywhere in the menu, then press the key. The key shows on the switch.
	  While it waits: Esc cancels, Backspace removes the key. One key may switch several features.
	Home > Keybinds lists the keys that are set, with an X to remove each.

	Keys are kept in <config folder>/keybinds.json (this PC only) as [toggle id] = key name.
	A key does the same as clicking the toggle, so every rule of that feature still applies.

	API: getgenv().SB2Keybinds  .bind(id, keyName)  .unbind(id)  .press(keyName)  .listen(id)  .key(keyName)  .stop()
]]

local UIS = game:GetService('UserInputService')
local HttpService = game:GetService('HttpService')

local M = {}

-- never usable: moving, chat, and the cancel key
local BLOCKED = { W = true, A = true, S = true, D = true, Space = true, Slash = true, Escape = true, Backspace = true, Return = true, Unknown = true }
-- allowed, but something else reacts to them as well
local ALSO_USED = {
	E = true, Q = true, G = true, LeftControl = true, LeftShift = true, Tab = true, F7 = true, F8 = true, RightBracket = true,
	One = true, Two = true, Three = true, Four = true, Five = true,
	Six = true, Seven = true, Eight = true, Nine = true, Zero = true,
}

function M.build(tab, Library, folder)
	local G = getgenv()
	if type(G.SB2Keybinds) == 'table' and type(G.SB2Keybinds.stop) == 'function' then
		pcall(G.SB2Keybinds.stop)
	end
	local S = { binds = {}, stopped = false }
	G.SB2Keybinds = S
	local PATH = folder .. '/keybinds.json'
	local Toggles, Options = Library.Toggles, Library.Options

	local function load()
		local ok, data = pcall(function()
			return isfile(PATH) and HttpService:JSONDecode(readfile(PATH)) or {}
		end)
		if not ok then
			warn('[Keybinds] could not read ' .. PATH)
			return
		end
		for id, key in pairs(type(data) == 'table' and data or {}) do
			if type(id) == 'string' and type(key) == 'string' and not BLOCKED[key] then
				S.binds[id] = key
			end
		end
	end
	local function save()
		local ok, err = pcall(function()
			writefile(PATH, next(S.binds) and HttpService:JSONEncode(S.binds) or '{}')
		end)
		if not ok then
			Library:Notify('Keybinds could not be saved: ' .. tostring(err), 5)
		end
	end

	-- every toggle row of the menu: [id] = shown name
	local nameOf, names = {}, 0
	local function scan()
		local rows, seen = {}, {}
		for _, t in ipairs(Library.TabOrder or {}) do
			for _, box in ipairs(t.Boxes or {}) do
				for _, it in ipairs(box.Items or {}) do
					local id = it.kind == 'Toggle' and it.obj and it.obj.Idx
					if id and Toggles[id] == it.obj then
						local text = tostring(it.text or id)
						rows[#rows + 1] = { id = id, text = text, box = tostring(box.Title or '') }
						seen[text] = (seen[text] or 0) + 1
					end
				end
			end
		end
		if #rows == names then
			return false
		end
		nameOf, names = {}, #rows
		for _, r in ipairs(rows) do
			nameOf[r.id] = seen[r.text] > 1 and ('%s (%s)'):format(r.text, r.box) or r.text
		end
		return true
	end
	scan()

	local box = tab:AddLeftGroupbox('Keybinds')
	box:AddLabel('Right-click any switch in the menu, then press a key. That key turns it on and off.')
	box:AddLabel('While it waits for a key: Esc cancels, Backspace removes the key.')
	box:AddLabel('Your keys', { Header = true })
	local emptyLabel = box:AddLabel('No keys set yet.')

	local listening = nil -- { id = }
	local chips = {} -- [toggle] = the key shown on its switch
	local rows = {} -- the rows under 'Your keys'
	local conns = {}

	local function round(inst, px)
		local c = Instance.new('UICorner')
		c.CornerRadius = UDim.new(0, px)
		c.Parent = inst
	end

	local function paintChip(id)
		local t = Toggles[id]
		local row = type(t) == 'table' and t.Row
		if typeof(row) ~= 'Instance' then
			return
		end
		local waiting = listening ~= nil and listening.id == id
		local text = waiting and 'Press a key' or S.binds[id]
		local chip = chips[t]
		if not text then
			if chip then
				chip.Visible = false
			end
			return
		end
		if not chip then
			chip = Instance.new('TextLabel')
			chip.Name = 'KeyChip'
			chip.AnchorPoint = Vector2.new(1, 0.5)
			chip.Position = UDim2.new(1, -52, 0.5, 0)
			chip.AutomaticSize = Enum.AutomaticSize.X
			chip.Size = UDim2.fromOffset(20, 18)
			chip.BackgroundColor3 = Color3.fromRGB(45, 45, 45)
			chip.BorderSizePixel = 0
			chip.Font = Enum.Font.GothamBold
			chip.TextSize = 11
			chip.ZIndex = 5
			round(chip, 4)
			local pad = Instance.new('UIPadding')
			pad.PaddingLeft = UDim.new(0, 6)
			pad.PaddingRight = UDim.new(0, 6)
			pad.Parent = chip
			chip.Parent = row
			chips[t] = chip
		end
		chip.Text = text
		chip.TextColor3 = waiting and Color3.fromRGB(255, 205, 90) or Color3.fromRGB(235, 235, 235)
		chip.Visible = true
	end

	local refresh
	local function listRow(i)
		local r = rows[i]
		if r then
			return r
		end
		local f = Instance.new('Frame')
		f.Name = 'KeyRow'
		f.BackgroundTransparency = 1
		f.Size = UDim2.new(1, -16, 0, 24)
		f.Parent = box.Container
		local lab = Instance.new('TextLabel')
		lab.BackgroundTransparency = 1
		lab.Size = UDim2.new(1, -32, 1, 0)
		lab.Font = Enum.Font.GothamMedium
		lab.TextSize = 12
		lab.TextColor3 = Color3.fromRGB(225, 225, 225)
		lab.TextXAlignment = Enum.TextXAlignment.Left
		lab.TextTruncate = Enum.TextTruncate.AtEnd
		lab.Parent = f
		local x = Instance.new('TextButton')
		x.Size = UDim2.fromOffset(24, 20)
		x.Position = UDim2.new(1, -24, 0.5, -10)
		x.BackgroundColor3 = Color3.fromRGB(45, 45, 45)
		x.BorderSizePixel = 0
		x.Font = Enum.Font.GothamBold
		x.TextSize = 11
		x.TextColor3 = Color3.fromRGB(235, 235, 235)
		x.Text = 'X'
		x.Parent = f
		round(x, 4)
		r = { frame = f, lab = lab }
		x.MouseButton1Click:Connect(function()
			if r.id then
				S.unbind(r.id)
			end
		end)
		rows[i] = r
		return r
	end

	refresh = function()
		local list = {}
		for id, key in pairs(S.binds) do
			list[#list + 1] = { id = id, text = ('%s  -  %s'):format(key, nameOf[id] or id) }
			paintChip(id)
		end
		table.sort(list, function(a, b)
			return a.text < b.text
		end)
		for i, e in ipairs(list) do
			local r = listRow(i)
			r.id = e.id
			r.lab.Text = e.text
			r.frame.Visible = true
		end
		for i = #list + 1, #rows do
			rows[i].id = nil
			rows[i].frame.Visible = false
		end
		emptyLabel:SetText(#list > 0 and 'Press X to remove one.' or 'No keys set yet.')
		if type(box._relayout) == 'function' then
			box:_relayout()
		end
	end

	local function menuKey()
		local k = Options.MenuKeybind
		return k and tostring(k.Value) or ''
	end

	function S.bind(id, key)
		if not Toggles[id] then
			return false, 'That feature is not in the menu.'
		end
		if BLOCKED[key] or key == menuKey() then
			return false, key .. ' cannot be used, pick another key.'
		end
		S.binds[id] = key
		save()
		refresh()
		return true
	end
	function S.unbind(id)
		if S.binds[id] == nil then
			return false
		end
		S.binds[id] = nil
		save()
		paintChip(id)
		refresh()
		return true
	end
	function S.press(key)
		if key == menuKey() then
			return
		end
		for id, k in pairs(S.binds) do
			local t = k == key and Toggles[id]
			if t then
				task.spawn(function()
					local want = not t.Value
					local ok, err = pcall(t.SetValue, t, want)
					if not ok then
						warn('[Keybinds] ' .. id .. ': ' .. tostring(err))
					end
					task.wait(0.1) -- a feature may refuse and switch itself back
					local name = nameOf[id] or id
					if t.Value == want then
						Library:Notify(('%s: %s'):format(name, want and 'ON' or 'OFF'), 2)
					else
						Library:Notify(name .. ' did not switch.', 3)
					end
				end)
			end
		end
	end

	local function stopListening()
		local was = listening
		listening = nil
		if was then
			paintChip(was.id)
		end
	end
	function S.listen(id)
		if listening and listening.id == id then
			stopListening() -- right-clicked again: never mind
			return
		end
		stopListening()
		local mine = { id = id }
		listening = mine
		paintChip(id)
		task.delay(10, function()
			if listening == mine then
				stopListening()
			end
		end)
	end
	-- a key while a switch waits for one; false = nothing was waiting
	function S.key(key)
		if not listening then
			return false
		end
		local id = listening.id
		stopListening()
		if key == 'Escape' then
			return true
		end
		local name = nameOf[id] or id
		if key == 'Backspace' then
			Library:Notify(S.unbind(id) and ('Key removed from ' .. name .. '.') or (name .. ' has no key.'), 3)
			return true
		end
		local ok, why = S.bind(id, key)
		if not ok then
			Library:Notify(why, 4)
		else
			Library:Notify(('%s is now on %s.%s'):format(name, key,
				ALSO_USED[key] and ' The game or another feature uses that key too, so both will happen.' or ''), 5)
		end
		return true
	end

	-- right-click on every switch; rows made later are picked up by the loop below
	local hooked = {}
	local function hookRows()
		for id in pairs(nameOf) do
			local t = Toggles[id]
			if t and not hooked[t] and typeof(t.Row) == 'Instance' then
				hooked[t] = true
				local last = 0
				local function clicked(input)
					-- the switch sits on the row, so one click can arrive twice
					if input.UserInputType == Enum.UserInputType.MouseButton2 and not S.stopped and os.clock() - last > 0.1 then
						last = os.clock()
						S.listen(id)
					end
				end
				conns[#conns + 1] = t.Row.InputBegan:Connect(clicked)
				if typeof(t.Pill) == 'Instance' then
					conns[#conns + 1] = t.Pill.InputBegan:Connect(clicked)
				end
				paintChip(id)
			end
		end
	end

	local conn = UIS.InputBegan:Connect(function(input)
		if Library.Unloaded then
			S.stop()
			return
		end
		if input.UserInputType ~= Enum.UserInputType.Keyboard then
			return
		end
		local key = input.KeyCode.Name
		if S.key(key) then
			return
		end
		if UIS:GetFocusedTextBox() then
			return -- typing
		end
		S.press(key)
	end)
	function S.stop()
		S.stopped = true
		stopListening()
		conn:Disconnect()
		for _, c in ipairs(conns) do
			c:Disconnect()
		end
	end

	-- boxes made after this one
	task.spawn(function()
		while not S.stopped and not Library.Unloaded do
			if scan() then
				hookRows()
				refresh()
			end
			task.wait(3)
		end
		S.stop()
	end)

	load()
	hookRows()
	refresh()
	return S
end

return M
