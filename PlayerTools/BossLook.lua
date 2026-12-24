-- BossLook.lua: the game's own boss bars, with the real HP written on them, in the top middle and a bit bigger.
-- In the corner they sit where the party list goes; from the middle both fit (PartyLook.lua).
-- Only a number is added and the box is moved: the game still makes, fills and removes the bars. Off puts it all back.
local VERSION = 'boss-look-v7-percent'
local G = getgenv()
if type(G.SB2BossLook) == 'table' and type(G.SB2BossLook.set) == 'function' then
	pcall(G.SB2BossLook.set, false)
end
local Tags = game:GetService('CollectionService')
local LP = game:GetService('Players').LocalPlayer
local PG = LP:WaitForChild('PlayerGui')
local S = { version = VERSION, on = false, token = 0 }
G.SB2BossLook = S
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

local function draw(bars)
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
	for _, b in ipairs(bars:GetChildren()) do
		local f = b:IsA('GuiObject') and b:FindFirstChild('Frame')
		local bar, name = f and f:FindFirstChild('Bar'), f and f:FindFirstChild('NameLabel')
		local theirs = bar and bar:FindFirstChild('Health')
		if theirs and name then
			local list, pick = byName[name.Text] or {}, nil
			for i, h in ipairs(list) do
				if math.floor(math.clamp(h.Value / h.MaxValue, 0, 1) * 100) .. '%' == theirs.Text then
					pick = i
					break
				end
			end
			local h = #list > 0 and table.remove(list, pick or 1)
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
				t.Text = short(h.Value) .. ' / ' .. short(h.MaxValue) .. (h.Name == 'HitLives' and ' hits' or '')
			end
		end
	end
	for b in pairs(labels) do
		if not b.Parent then
			labels[b] = nil
		end
	end
	for o in pairs(changed) do -- bars of dead bosses
		if not o.Parent or not o:IsDescendantOf(PG) then
			changed[o] = nil
		end
	end
end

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
	table.clear(labels)
	table.clear(changed)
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
			Size = UDim2.new(size.X.Scale * BIGGER, size.X.Offset * BIGGER, size.Y.Scale * BIGGER, size.Y.Offset * BIGGER),
		})
		local grid = bars:FindFirstChildOfClass('UIGridLayout')
		if grid then
			set(grid, { HorizontalAlignment = Enum.HorizontalAlignment.Center })
		end
		S.ready = true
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
