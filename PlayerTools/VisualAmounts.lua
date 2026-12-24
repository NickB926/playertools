-- VisualAmounts.lua: shows more of every item you already have, in your own inventory page and on the item card.
-- Only the numbers on your screen: no items are made, nothing is sent to the server, and trades, selling and crafting
-- keep using your real amounts. Someone else's inventory is left alone.
local VERSION = 'visual-amounts-v1'
local G = getgenv()
if type(G.SB2VisualAmounts) == 'table' and type(G.SB2VisualAmounts.set) == 'function' then
	pcall(G.SB2VisualAmounts.set, false)
end
local LP = game:GetService('Players').LocalPlayer
local S = { version = VERSION, on = false, amount = 100000, token = 0 }
G.SB2VisualAmounts = S

local slots = {} -- label -> { real, shown, size, pos, anchor, conn }
local conns, list = {}, nil

function S.extra() -- what is added right now
	return S.on and not LP:GetAttribute('ViewingProfile') and S.amount or 0
end

local function draw(label, e)
	local extra = S.extra()
	if extra > 0 then
		label.AnchorPoint = Vector2.new(1, e.anchor.Y) -- wider to the left, or a long number gets tiny
		label.Position = UDim2.new(e.pos.X.Scale + (1 - e.anchor.X) * e.size.X.Scale, e.pos.X.Offset + (1 - e.anchor.X) * e.size.X.Offset, e.pos.Y.Scale, e.pos.Y.Offset)
		label.Size = UDim2.new(0.85, 0, e.size.Y.Scale, e.size.Y.Offset)
		e.shown = ('%d'):format((tonumber(e.real) or 1) + extra)
	else
		label.AnchorPoint, label.Position, label.Size = e.anchor, e.pos, e.size
		e.shown = e.real
	end
	label.Text = e.shown
end

local function drop(label)
	local e = slots[label]
	if e then
		slots[label] = nil
		e.conn:Disconnect()
		e.gone:Disconnect()
	end
end

local function add(btn)
	local frame = btn:FindFirstChild('Frame')
	local label = frame and frame:FindFirstChild('Count')
	if not label or not label:IsA('TextLabel') or slots[label] then
		return
	end
	local e = { real = label.Text, size = label.Size, pos = label.Position, anchor = label.AnchorPoint }
	slots[label] = e
	e.conn = label:GetPropertyChangedSignal('Text'):Connect(function()
		if label.Text ~= e.shown then -- the game wrote the real number
			e.real = label.Text
			draw(label, e)
		end
	end)
	e.gone = label.Destroying:Connect(function()
		drop(label)
	end)
	draw(label, e)
end

local function redraw()
	for label, e in pairs(slots) do
		pcall(draw, label, e)
	end
end

local function letGo()
	for _, c in ipairs(conns) do
		c:Disconnect()
	end
	table.clear(conns)
	for label in pairs(table.clone(slots)) do
		drop(label)
	end
	list = nil
end

local function find()
	local ok, l = pcall(function()
		return LP.PlayerGui.CardinalUI.PlayerUI.MainFrame.TabFrames.InventoryFrame.Inventory.List
	end)
	return ok and l or nil
end

function S.setAmount(n) -- how many more of each
	S.amount = math.clamp(math.floor(tonumber(n) or 0), 0, 1000000000)
	redraw()
end

function S.set(on)
	on = on == true
	if on == S.on then
		return
	end
	S.on = on
	S.token += 1
	local my = S.token
	if not on then
		redraw() -- the real numbers
		letGo()
		return
	end
	task.spawn(function()
		while S.on and S.token == my do
			local l = find()
			if l ~= list then -- first time, or the game made its screen again
				letGo()
				list = l
				if l then
					conns[1] = l.ChildAdded:Connect(add)
					conns[2] = LP:GetAttributeChangedSignal('ViewingProfile'):Connect(redraw)
					for _, b in ipairs(l:GetChildren()) do
						add(b)
					end
				end
			end
			task.wait(1)
		end
	end)
end

print('[VisualAmounts] loaded ' .. VERSION)
