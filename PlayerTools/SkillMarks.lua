-- SkillMarks.lua: two things on the skill bar.
-- 1. SB2SkillReady: a skill on cooldown goes dark, and flashes once when it is ready again.
-- 2. SB2SkillUsed: a gold frame around the skill killaura is hitting with. When that skill is not on your bar
--    (killaura can use ones you do not have) its name shows above the bar instead.
--    While killaura is on with nothing to hit, a grey line above the bar says so.
local VERSION = 'skill-marks-v3-right'
local G = getgenv()
for _, k in ipairs({ 'SB2SkillReady', 'SB2SkillUsed' }) do
	if type(G[k]) == 'table' and type(G[k].set) == 'function' then
		pcall(G[k].set, false)
	end
end
local TS = game:GetService('TweenService')
local PG = game:GetService('Players').LocalPlayer:WaitForChild('PlayerGui')
local GOLD, DARK = Color3.fromRGB(243, 190, 70), Color3.fromRGB(75, 75, 82)
local Ready = { version = VERSION, on = false, token = 0, flashes = 0 }
local Used = { version = VERSION, on = false, token = 0 }
G.SB2SkillReady, G.SB2SkillUsed = Ready, Used

local function getBar()
	local ui = PG:FindFirstChild('CardinalUI')
	local pui = ui and ui.Enabled and ui:FindFirstChild('PlayerUI')
	local bar = pui and pui:FindFirstChild('HotkeyBar')
	return bar, bar and bar:FindFirstChild('Skills')
end

-- 1. cooldowns -------------------------------------------------------------------------------------------------
local hooked = {} -- slot -> { conn, icon, colour }
local function flash(frame)
	Ready.flashes += 1
	local f = Instance.new('Frame')
	f.Name = 'SB2Flash'
	f.Size = UDim2.fromScale(1, 1)
	f.BackgroundColor3 = Color3.new(1, 1, 1)
	f.BackgroundTransparency = 0.25
	f.BorderSizePixel = 0
	f.ZIndex = 6
	local c = Instance.new('UICorner')
	c.CornerRadius = UDim.new(0, 5)
	c.Parent = f
	f.Parent = frame
	local t = TS:Create(f, TweenInfo.new(0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { BackgroundTransparency = 1 })
	t.Completed:Connect(function()
		f:Destroy()
	end)
	t:Play()
end
local function hookSlot(slot)
	local frame = slot:FindFirstChild('Frame')
	local timer, icon = frame and frame:FindFirstChild('Timer'), frame and frame:FindFirstChild('Icon')
	if not (timer and icon) then
		return
	end
	local h = { icon = icon, was = icon.ImageColor3 }
	hooked[slot] = h
	local function apply()
		if timer.Visible then
			h.busy = true
			icon.ImageColor3 = DARK
		elseif h.busy then
			h.busy = false
			icon.ImageColor3 = h.was
			if slot.Visible and slot.Text ~= '' then
				flash(frame)
			end
		end
	end
	h.conn = timer:GetPropertyChangedSignal('Visible'):Connect(apply)
	apply()
end
function Ready.set(on)
	on = on == true
	if on == Ready.on then
		return
	end
	Ready.on = on
	Ready.token += 1
	local my = Ready.token
	if not on then
		for _, h in pairs(hooked) do
			h.conn:Disconnect()
			h.icon.ImageColor3 = h.was
		end
		table.clear(hooked)
		return
	end
	task.spawn(function()
		while Ready.on and Ready.token == my do
			local _, skills = getBar()
			for _, s in ipairs(skills and skills:GetChildren() or {}) do -- the bar gets more slots when you get skills
				if s:IsA('TextButton') and not hooked[s] then
					pcall(hookSlot, s)
				end
			end
			for s, h in pairs(hooked) do
				if not s.Parent then
					h.conn:Disconnect()
					hooked[s] = nil
				end
			end
			task.wait(1)
		end
	end)
end

-- 2. what killaura is using --------------------------------------------------------------------------------------
-- PlayerTools_Obsidian.lua writes SB2KillauraUsed[skill] = the time of every hit it sends ('' = a plain hit)
local NAME = 'SB2Killaura'
local label
local function clear(skills)
	for _, s in ipairs(skills and skills:GetChildren() or {}) do
		local m = s:IsA('TextButton') and s:FindFirstChild('Frame') and s.Frame:FindFirstChild(NAME)
		if m then
			m:Destroy()
		end
	end
	if label then
		label:Destroy()
		label = nil
	end
end
local function mark(slot)
	local f = Instance.new('Frame')
	f.Name = NAME
	f.Size = UDim2.fromScale(1, 1)
	f.BackgroundTransparency = 1
	f.ZIndex = 7
	local c = Instance.new('UICorner')
	c.CornerRadius = UDim.new(0, 5)
	c.Parent = f
	local s = Instance.new('UIStroke')
	s.Color, s.Thickness = GOLD, 3
	s.Parent = f
	f.Parent = slot.Frame
end
local function say(bar, text, color)
	if not label or label.Parent ~= bar then
		if label then
			label:Destroy()
		end
		label = Instance.new('TextLabel')
		label.Name = NAME
		label.AnchorPoint = Vector2.new(0.5, 1)
		label.AutomaticSize = Enum.AutomaticSize.X
		label.Size = UDim2.fromOffset(0, 20)
		label.BackgroundColor3, label.BackgroundTransparency = Color3.fromRGB(20, 20, 24), 0.2
		label.BorderSizePixel = 0
		label.TextColor3, label.TextSize = GOLD, 12
		label.FontFace = Font.fromEnum(Enum.Font.GothamMedium)
		label.ZIndex = 7
		local c = Instance.new('UICorner')
		c.CornerRadius = UDim.new(0, 5)
		c.Parent = label
		local p = Instance.new('UIPadding')
		p.PaddingLeft, p.PaddingRight = UDim.new(0, 8), UDim.new(0, 8)
		p.Parent = label
		label.Parent = bar
	end
	local skills = bar.Skills
	local rows = G.SB2SkillBarRows
	if type(rows) == 'table' and rows.on and rows.vertical then -- a column on the right: above it, growing to the left
		local at = skills.Position
		label.AnchorPoint = Vector2.new(1, 1)
		label.Position = at - UDim2.fromOffset(0, skills.Size.Y.Offset / 2 + 18)
	else
		label.AnchorPoint = Vector2.new(0.5, 1)
		label.Position = UDim2.new(0.5, 0, 1, -8 - skills.AbsoluteSize.Y)
	end
	label.Text, label.TextColor3 = text, color or GOLD
end
local function draw()
	local bar, skills = getBar()
	if not skills then
		return
	end
	local now, using, any = os.clock(), {}, false
	for name, at in pairs(type(G.SB2KillauraUsed) == 'table' and G.SB2KillauraUsed or {}) do
		if now - at < 1 then
			using[name], any = true, true
		end
	end
	if not any then
		if Used.shown then
			Used.shown = false
			clear(skills)
		end
		local lib = G.SB2PlayerToolsLibrary
		local aura, pick = lib and lib.Toggles.AutoAttack, lib and lib.Options.KillauraHitAs
		if aura and aura.Value then
			say(bar, 'Killaura: ' .. tostring(pick and pick.Value or 'on') .. ' - nothing to hit', Color3.fromRGB(185, 186, 196))
		elseif label then
			label:Destroy()
			label = nil
		end
		return
	end
	Used.shown = true
	for _, s in ipairs(skills:GetChildren()) do
		if s:IsA('TextButton') and s:FindFirstChild('Frame') then
			local m = s.Frame:FindFirstChild(NAME)
			local want = s.Visible and s.Text ~= '' and using[s.Text]
			if want and not m then
				mark(s)
			elseif m and not want then
				m:Destroy()
			end
			if want then
				using[s.Text] = nil
			end
		end
	end
	local rest = {}
	for name in pairs(using) do
		rest[#rest + 1] = name == '' and 'normal hits' or name
	end
	if #rest > 0 then
		table.sort(rest)
		say(bar, 'Killaura: ' .. table.concat(rest, ' + '))
	elseif label then
		label:Destroy()
		label = nil
	end
end
function Used.set(on)
	on = on == true
	if on == Used.on then
		return
	end
	Used.on = on
	Used.token += 1
	local my = Used.token
	if not on then
		local _, skills = getBar()
		clear(skills)
		Used.shown = false
		return
	end
	task.spawn(function()
		while Used.on and Used.token == my do
			local ok, err = pcall(draw)
			if not ok then
				Used.lastError = tostring(err)
			end
			task.wait(0.2)
		end
	end)
end

print('[SkillMarks] loaded ' .. VERSION)
