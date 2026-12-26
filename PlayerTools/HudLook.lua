-- HudLook.lua: the game's own top left corner, with better numbers in it. Only text changes, nothing moves.
-- Your real health on the health bar, stamina as a percentage (and how long until it is full again), XP with commas and a percentage, and the boost as "Boost 1h 23m"
-- (green while it runs, amber while it is paused) instead of "Boost (01:23 - Paused)".
local VERSION = 'hud-look-v10-stamina'
local G = getgenv()
if type(G.SB2HudLook) == 'table' and type(G.SB2HudLook.set) == 'function' then
	pcall(G.SB2HudLook.set, false)
end
local RS = game:GetService('ReplicatedStorage')
local LP = game:GetService('Players').LocalPlayer
local PG = LP:WaitForChild('PlayerGui')
local S = { version = VERSION, on = false, token = 0 }
G.SB2HudLook = S
local conns, own, made, hidden = {}, {}, {}, {}
-- the font of the numbers here and on the boss bars (BossLook.lua reads G.SB2NumberFont)
local FONTS = {
	Plain = Enum.Font.SourceSans, Arcade = Enum.Font.Arcade, Gotham = Enum.Font.Gotham, Builder = Enum.Font.BuilderSans,
	Condensed = Enum.Font.RobotoCondensed, Ubuntu = Enum.Font.Ubuntu, Highway = Enum.Font.Highway, Mono = Enum.Font.RobotoMono,
	Sarpanch = Enum.Font.Sarpanch, SciFi = Enum.Font.SciFi, Michroma = Enum.Font.Michroma, Denk = Enum.Font.DenkOne, Lucky = Enum.Font.LuckiestGuy,
}
local numbers = {} -- [label] = the font it had
function S.setFont(name)
	local font = Font.fromEnum(FONTS[name] or FONTS.SciFi)
	font.Weight = Enum.FontWeight.Bold
	G.SB2NumberFont = font
	for label in pairs(numbers) do
		label.FontFace = font
	end
end
if not G.SB2NumberFont then
	S.setFont('SciFi')
end

local function commas(n)
	return (('%d'):format(n):reverse():gsub('(%d%d%d)', '%1,'):reverse():gsub('^,', ''))
end
-- a copy of one of the game's labels in the same spot; the game keeps writing in its own, which is see-through now
local function instead(label)
	local c = label:Clone()
	c.Name = 'SB2Hud'
	c.Parent = label.Parent
	made[#made + 1] = c
	hidden[label] = { label.TextTransparency, label.TextStrokeTransparency }
	label.TextTransparency, label.TextStrokeTransparency = 1, 1
	return c
end

local function build(hud)
	local rim = hud:WaitForChild('HealthBarFrame')
	-- on the bar, in the plain bold font the boss bars use: the game's wide font runs together at this size
	local amount = Instance.new('TextLabel')
	amount.Name = 'SB2Hud'
	amount.BackgroundTransparency = 1
	amount.Position, amount.Size = UDim2.fromScale(0.11, 0.17), UDim2.fromScale(0.86, 0.3)
	amount.TextSize = 17
	amount.TextColor3 = Color3.new(1, 1, 1)
	amount.ZIndex = 5
	local edge = Instance.new('UIStroke')
	edge.Color, edge.Thickness, edge.Transparency = Color3.fromRGB(20, 40, 10), 1.5, 0.15
	edge.Parent = amount
	amount.Text = ''
	amount.Parent = rim
	made[#made + 1] = amount
	-- the same on the stamina bar
	local stam = amount:Clone()
	stam.Name = 'SB2HudStamina'
	stam.AnchorPoint = Vector2.new(0, 0.5)
	stam.Position, stam.Size = UDim2.fromScale(0.328, 0.833), UDim2.fromScale(0.61, 0.3)
	stam.TextSize = 14
	stam.UIStroke.Color = Color3.fromRGB(8, 25, 50)
	stam.Parent = rim
	made[#made + 1] = stam
	local xp = instead(hud:WaitForChild('EXPBar'):WaitForChild('Status'))
	local boost = instead(hud:WaitForChild('BoostFrame'):WaitForChild('FadeBarStart'):WaitForChild('Timer'))

	for _, label in ipairs({ amount, stam, xp, rim:WaitForChild('Percent') }) do
		numbers[label] = label.FontFace
		label.FontFace = G.SB2NumberFont
	end

	local prof = RS.Profiles:WaitForChild(LP.Name)
	local function drawBoost()
		local v = math.max(0, math.floor(prof.Boost.Value))
		local paused = v > 0 and (RS:FindFirstChild('Town') or RS:FindFirstChild('BoostDisabled'))
		local h, m = math.floor(v / 3600), math.floor(v / 60) % 60
		boost.Text = v <= 0 and 'No boost' or 'Boost ' .. (h > 0 and ('%dh %02dm'):format(h, m) or m > 0 and ('%dm %02ds'):format(m, v % 60) or v .. 's')
			.. (paused and ' (paused)' or '')
		boost.TextColor3 = v <= 0 and Color3.fromRGB(200, 200, 205) or paused and Color3.fromRGB(235, 175, 80) or Color3.fromRGB(120, 225, 140)
	end
	local function drawXp()
		local total = prof.Stats.Exp.Value
		local lv = math.floor(total ^ (1 / 3))
		local from, need = lv ^ 3, (lv + 1) ^ 3 - lv ^ 3
		xp.Text = ('XP %s / %s (%d%%)'):format(commas(math.floor(total - from)), commas(math.floor(need)), (total - from) / need * 100)
	end
	conns[1] = prof.Boost.Changed:Connect(drawBoost)
	conns[2] = prof.Stats.Exp.Changed:Connect(drawXp)
	drawXp()

	local following
	local my = S.token
	task.spawn(function()
		while S.on and S.token == my and amount.Parent do
			drawBoost() -- the town mark comes and goes without a signal
			local e = LP.Character and LP.Character:FindFirstChild('Entity')
			local health = e and e:FindFirstChild('Health')
			if health and health ~= following then -- after a respawn it is a new one
				following = health
				for _, c in ipairs(own) do
					c:Disconnect()
				end
				table.clear(own)
				local function draw()
					amount.Text = commas(health.Value) .. ' / ' .. commas(health.MaxValue)
				end
				own[1] = health.Changed:Connect(draw)
				own[2] = health:GetPropertyChangedSignal('MaxValue'):Connect(draw)
				draw()
				local stamina = e:FindFirstChild('Stamina')
				local from, since -- where and when it started filling up again
				local before = stamina and stamina.Value or 0
				local function drawStamina()
					local v, max = stamina.Value, math.max(1, stamina.MaxValue)
					local now = os.clock()
					if v < before or v >= max then
						from = nil
					elseif v > before and not from then
						from, since = before, now
					end
					before = v
					local text = ('%d%%'):format(v / max * 100 + 0.5)
					if from and now - since > 0.35 and v > from then
						text = ('%s   full in %.1fs'):format(text, (max - v) / ((v - from) / (now - since)))
					end
					stam.Text = text
					stam.TextColor3 = v / max <= 0.1 and Color3.fromRGB(255, 110, 100) or v / max <= 0.3 and Color3.fromRGB(255, 205, 110) or Color3.new(1, 1, 1)
				end
				stam.Text = ''
				if stamina then
					own[3] = stamina.Changed:Connect(drawStamina)
					drawStamina()
				end
			end
			task.wait(0.5)
		end
	end)
end

local function undo()
	for _, list in ipairs({ conns, own }) do
		for _, c in ipairs(list) do
			c:Disconnect()
		end
		table.clear(list)
	end
	for label, font in pairs(numbers) do
		label.FontFace = font
	end
	table.clear(numbers)
	for _, o in ipairs(made) do
		o:Destroy()
	end
	table.clear(made)
	for label, t in pairs(hidden) do
		label.TextTransparency, label.TextStrokeTransparency = t[1], t[2]
	end
	table.clear(hidden)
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
		local ok, err = pcall(build, ui:WaitForChild('PlayerUI'):WaitForChild('HUD'))
		if ok then
			S.ready = true
		else
			S.lastError = tostring(err)
			warn('[HudLook] using the game\'s own text: ' .. S.lastError)
			S.on = false
			undo()
		end
	end)
end

print('[HudLook] loaded ' .. VERSION)
