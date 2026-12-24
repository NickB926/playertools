-- BossLook.lua: boss health bars in the top middle, one under the other, with real numbers.
-- The game hides the party list while a boss bar is up; with these it can stay where it is (PartyLook.lua).
-- The game's own bars stay as they are, only out of sight, because AutoFloorDodge.lua reads the names on them.
-- Turning it off shows the game's bars again.
local VERSION = 'boss-look-v3-trail'
local G = getgenv()
if type(G.SB2BossLook) == 'table' and type(G.SB2BossLook.set) == 'function' then
	pcall(G.SB2BossLook.set, false)
end
local Tags = game:GetService('CollectionService')
local TS = game:GetService('TweenService')
local LP = game:GetService('Players').LocalPlayer
local PG = LP:WaitForChild('PlayerGui')
local S = { version = VERSION, on = false, token = 0 }
G.SB2BossLook = S

local rgb = Color3.fromRGB
local BACK, LINE, MUTED = rgb(20, 20, 24), rgb(58, 58, 68), rgb(170, 171, 182)
local RED, SHADE = rgb(200, 58, 58), ColorSequence.new(rgb(255, 255, 255), rgb(165, 165, 170))
local FONT, BOLD = Font.fromEnum(Enum.Font.Gotham), Font.fromEnum(Enum.Font.GothamMedium)
-- TOP is above zero: the strip next to Roblox's own buttons is free, and two bars end before the wave / dungeon box starts
local WIDE, TOP, TALL, GAP = 400, -50, 42, 4

local panel, theirs, watch
local rows = {}
local function new(class, parent, props)
	local o = Instance.new(class)
	o.Name = 'SB2Boss'
	for k, v in pairs(props) do
		o[k] = v
	end
	o.Parent = parent
	return o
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
-- the boss's own colour, made light enough to read on the dark back
local function colorOf(e)
	local c = e:GetAttribute('Color')
	c = typeof(c) == 'ColorSequence' and c.Keypoints[1].Value or typeof(c) == 'Color3' and c or nil
	if not c then
		return rgb(255, 255, 255)
	end
	local h, s, v = c:ToHSV()
	return Color3.fromHSV(h, math.min(s, 0.6), math.max(v, 0.95))
end

local function makeRow(e, name)
	local f = new('Frame', panel, { Size = UDim2.new(1, 0, 0, TALL), BackgroundColor3 = BACK, BackgroundTransparency = 0.15, BorderSizePixel = 0, ZIndex = 2 })
	new('UICorner', f, { CornerRadius = UDim.new(0, 8) })
	new('UIStroke', f, { Color = LINE, Thickness = 1 })
	local function text(props)
		local t = new('TextLabel', f, { BackgroundTransparency = 1, TextColor3 = MUTED, FontFace = FONT, TextSize = 11, ZIndex = 5, Text = '' })
		for k, v in pairs(props) do
			t[k] = v
		end
		return t
	end
	local title = text({
		Position = UDim2.fromOffset(10, 3), Size = UDim2.new(1, -66, 0, 18), Text = name, TextColor3 = colorOf(e), FontFace = BOLD, TextSize = 14,
		TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, RichText = true,
	})
	local percent = text({
		AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 3), Size = UDim2.fromOffset(52, 18), FontFace = BOLD, TextSize = 13,
		TextColor3 = rgb(255, 255, 255), TextXAlignment = Enum.TextXAlignment.Right,
	})
	local back = new('Frame', f, {
		Position = UDim2.fromOffset(10, 22), Size = UDim2.new(1, -20, 0, 14), BackgroundColor3 = rgb(12, 12, 15), BorderSizePixel = 0, ZIndex = 3,
	})
	new('UICorner', back, { CornerRadius = UDim.new(0, 5) })
	local lost = new('Frame', back, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = rgb(243, 207, 122), BorderSizePixel = 0, ZIndex = 3 })
	new('UICorner', lost, { CornerRadius = UDim.new(0, 5) })
	local fill = new('Frame', back, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = RED, BorderSizePixel = 0, ZIndex = 4 })
	new('UICorner', fill, { CornerRadius = UDim.new(0, 5) })
	new('UIGradient', fill, { Rotation = 90, Color = SHADE })
	local amount = text({ Position = UDim2.fromOffset(10, 22), Size = UDim2.new(1, -20, 0, 14), TextColor3 = rgb(255, 255, 255), FontFace = BOLD, TextStrokeTransparency = 0.5 })
	local note = tostring(e:GetAttribute('Note') or ''):gsub('[<>&]', '')
	note = note ~= '' and '   <font color="#' .. MUTED:ToHex() .. '" size="11">' .. note .. '</font>' or ''
	return { frame = f, title = title, percent = percent, fill = fill, lost = lost, amount = amount, note = note }
end

local function draw(hud)
	local cam = workspace.CurrentCamera.CFrame.Position
	local seen = {}
	for _, e in ipairs(Tags:GetTagged('BossBar')) do
		local mob = e.Parent
		local h = e:FindFirstChild('HitLives') or e:FindFirstChild('Health')
		local root = mob and mob:FindFirstChild('HumanoidRootPart')
		local far = tonumber(e:GetAttribute('MaxBarDistance'))
		if mob and h and h.Value > 0 and e:IsDescendantOf(workspace) and not (far and (not root or (root.Position - cam).Magnitude > far)) then
			seen[e] = true
			local row = rows[e]
			if not row then
				row = makeRow(e, mob.Name)
				S.count = (S.count or 0) + 1
				row.frame.LayoutOrder = S.count
				rows[e] = row
			end
			local max = math.max(1, h.MaxValue)
			local part = math.clamp(h.Value / max, 0, 1)
			local p = part * 100
			row.percent.Text = (p < 10 and '%.1f%%' or '%.0f%%'):format(p)
			row.amount.Text = short(h.Value) .. ' / ' .. short(max) .. (h.Name == 'HitLives' and ' hits' or '')
			local variant = mob:GetAttribute('Variant')
			row.title.Text = (variant and tostring(variant) .. ' ' or '') .. mob.Name .. row.note
			if row.part ~= part then
				row.part = part
				TS:Create(row.fill, TweenInfo.new(0.2), { Size = UDim2.fromScale(part, 1) }):Play()
			end
			-- the yellow piece just lost: follows a bit later, also while the boss keeps losing health
			local trail = row.trail or part
			trail = trail <= part and part or math.max(part, trail - math.max(0.004, (trail - part) * 0.2))
			if trail ~= row.trail then
				row.trail = trail
				TS:Create(row.lost, TweenInfo.new(0.1, Enum.EasingStyle.Linear), { Size = UDim2.fromScale(trail, 1) }):Play()
			end
		end
	end
	for e, row in pairs(rows) do
		if not seen[e] then
			row.frame:Destroy()
			rows[e] = nil
		end
	end
	panel.Visible = hud == nil or hud.Visible
end

local function undo()
	if watch then
		watch:Disconnect()
		watch = nil
	end
	if panel then
		panel:Destroy()
		panel = nil
	end
	table.clear(rows)
	if theirs and theirs.Parent then -- the game shows either its bars or the party list
		local up = false
		for _, b in ipairs(theirs:GetChildren()) do
			up = up or (b:IsA('GuiObject') and b.Visible)
		end
		theirs.Visible = up
	end
	theirs, S.ready = nil, false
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
		theirs = pui:WaitForChild('BossHealthBars')
		if not S.on or S.token ~= my then
			return
		end
		panel = new('Frame', pui, {
			AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, TOP), Size = UDim2.fromOffset(WIDE, 0), BackgroundTransparency = 1, ZIndex = 2,
		})
		new('UIListLayout', panel, { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, GAP) })
		local bars = theirs
		watch = bars:GetPropertyChangedSignal('Visible'):Connect(function()
			if S.on and bars.Visible then
				bars.Visible = false
			end
		end)
		bars.Visible = false
		S.ready = true
		local hud = pui:FindFirstChild('HUD')
		local mine = panel
		while S.on and S.token == my and mine.Parent do
			local ok, err = pcall(draw, hud)
			if not ok then
				S.lastError = tostring(err)
			end
			task.wait(0.1)
		end
	end)
end

print('[BossLook] loaded ' .. VERSION)
