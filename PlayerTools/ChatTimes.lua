-- ChatTimes.lua: the time each chat message arrived, small on the right side of the chat.
-- Your PC's clock. Only you see it. Messages that were already there when it started have no time.
local VERSION = 'chat-times-v5-light'
local G = getgenv()
if type(G.SB2ChatTimes) == 'table' and type(G.SB2ChatTimes.set) == 'function' then
	pcall(G.SB2ChatTimes.set, false)
end
local PG = game:GetService('Players').LocalPlayer:WaitForChild('PlayerGui')
local TextService = game:GetService('TextService')
local NAME, SIZE, LINE, EDGE = 'SB2ChatTime', 13, 25, 12
local FONT = Enum.Font.SourceSans
local S = { version = VERSION, on = false, shown = 0 }
G.SB2ChatTimes = S

local function findChat()
	local ui = PG:FindFirstChild('CardinalUI')
	local pui = ui and ui:FindFirstChild('PlayerUI')
	local chat = pui and pui:FindFirstChild('Chat')
	local sc = chat and chat:FindFirstChild('ScrollContent')
	return sc and sc:IsA('ScrollingFrame') and sc or nil
end

-- MenuLook puts the whole chat under the game menu: then nothing here has to hide for it
local function menuCovers()
	local m, parts = G.SB2MenuLook, G.SB2MenuLookParts
	return type(m) == 'table' and m.on == true and not (type(parts) == 'table' and parts.chat == false)
end
local function trading()
	local ui = PG:FindFirstChild('CardinalUI')
	local pui = ui and ui:FindFirstChild('PlayerUI')
	local w = pui and pui:FindFirstChild('Trade')
	local menu = pui and pui:FindFirstChild('MainFrame') -- the game menu lies over the chat too
	return w ~= nil and w.Visible and G.SB2HideInTrade ~= false or menu ~= nil and menu.Visible and not menuCovers(), w, menu
end

local function clock(t)
	return (os.date('%I:%M %p', t):gsub('^0', ''))
end

local function stamp(sc, row, t)
	if not row:IsA('GuiObject') or not row.Parent or row:FindFirstChild(NAME) then
		return
	end
	local parts = {}
	for _, l in ipairs(row:GetChildren()) do
		if l:IsA('TextLabel') and l.RichText then -- the message itself, one label per line
			parts[#parts + 1] = l
		end
	end
	if #parts == 0 then
		return
	end
	table.sort(parts, function(a, b)
		return a.Position.Y.Offset < b.Position.Y.Offset
	end)
	local text = clock(t)
	local w = TextService:GetTextSize(text, SIZE, FONT, Vector2.new(200, 50)).X + 2
	local limit = sc.AbsoluteSize.X - EDGE - w - 6
	local y
	for _, l in ipairs({ parts[1], parts[#parts] }) do -- first line, else the end of the last one
		if l.Position.X.Offset + l.TextBounds.X <= limit then
			y = l.Position.Y.Offset
			break
		end
	end
	if not y then -- both full: give it a short line of its own
		y = row.Size.Y.Offset - 6
		local grow, top = 16, row.Position.Y.Offset
		for _, r in ipairs(sc:GetChildren()) do
			if r:IsA('GuiObject') and r.Visible and r.Position.Y.Offset <= top then
				r.Position -= UDim2.fromOffset(0, grow)
			end
		end
		row.Size += UDim2.fromOffset(0, grow)
		sc.CanvasSize += UDim2.fromOffset(0, grow)
	end
	local l = Instance.new('TextLabel')
	l.Name = NAME
	l.BackgroundTransparency = 1
	l.Font = FONT
	l.TextSize = SIZE
	l.TextColor3 = Color3.fromRGB(175, 175, 185)
	l.TextStrokeTransparency = 0.7
	l.TextXAlignment = Enum.TextXAlignment.Right
	l.TextYAlignment = Enum.TextYAlignment.Center
	l.AutoLocalize = false
	l.Text = text
	l.AnchorPoint = Vector2.new(1, 0)
	l.Position = UDim2.new(1, -EDGE, 0, y)
	l.Size = UDim2.fromOffset(w, LINE)
	l.Visible = not trading()
	l.Parent = row
	S.shown += 1
end

S.stamp = stamp

local conns = {}
function S.set(on)
	on = on == true
	if on == S.on then
		return
	end
	S.on = on
	S.token = (S.token or 0) + 1
	local my = S.token
	for _, c in ipairs(conns) do
		c:Disconnect()
	end
	table.clear(conns)
	local sc = findChat()
	if sc then -- hide or show the times already there
		for _, r in ipairs(sc:GetChildren()) do
			local l = r:FindFirstChild(NAME)
			if l then
				l.Visible = on
			end
		end
	end
	if not on then
		return
	end
	task.spawn(function()
		local hooked
		while S.on and S.token == my do
			local now = findChat()
			if now and now ~= hooked then
				hooked = now
				local _, trade, menu = trading()
				if trade then -- the trade window lies over the chat: keep out of its way
					local function refresh()
						for _, r in ipairs(now:GetChildren()) do
							local x = r:FindFirstChild(NAME)
							if x then
								x.Visible = not trading()
							end
						end
					end
					conns[#conns + 1] = trade:GetPropertyChangedSignal('Visible'):Connect(refresh)
					if menu then
						conns[#conns + 1] = menu:GetPropertyChangedSignal('Visible'):Connect(function()
							if not menuCovers() then
								refresh()
							end
						end)
					end
					refresh()
				end
				conns[#conns + 1] = now.ChildAdded:Connect(function(row)
					local t = os.time()
					task.defer(function() -- after the game has filled and placed the row
						local ok, err = pcall(stamp, now, row, t)
						if not ok then
							S.lastError = err
						end
					end)
				end)
			end
			task.wait(2)
		end
	end)
end

print('[ChatTimes] loaded ' .. VERSION)
