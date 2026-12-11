--[[
	PlayerTools/ChatStickBottom.lua  (chat-stick-bottom-v1)

	Keeps the game's chat box (CardinalUI.PlayerUI.Chat.ScrollContent) scrolled to the newest
	message at all times. No hooks: re-pins whenever the chat grows, moves or resizes, plus a
	light 0.25s check.

	  getgenv().SB2ChatStickBottom.set(false)   -- off
]]
local VERSION = 'chat-stick-bottom-v1'
local G = getgenv()
local PG = game:GetService('Players').LocalPlayer:WaitForChild('PlayerGui')

local S = G.SB2ChatStickBottom
if type(S) == 'table' and type(S.set) == 'function' then
	pcall(S.set, false)
end
S = { version = VERSION, on = false }
G.SB2ChatStickBottom = S

local token = 0
local conns = {}

local function findChat()
	local ui = PG:FindFirstChild('CardinalUI')
	local pui = ui and ui:FindFirstChild('PlayerUI')
	local chat = pui and pui:FindFirstChild('Chat')
	local sc = chat and chat:FindFirstChild('ScrollContent')
	return sc and sc:IsA('ScrollingFrame') and sc or nil
end

local function pin(sc)
	local maxY = math.max(0, sc.AbsoluteCanvasSize.Y - sc.AbsoluteWindowSize.Y)
	if sc.CanvasPosition.Y < maxY - 1 then
		sc.CanvasPosition = Vector2.new(sc.CanvasPosition.X, maxY)
	end
end

local function hook(sc)
	for _, c in ipairs(conns) do
		pcall(function() c:Disconnect() end)
	end
	table.clear(conns)
	local function p()
		if S.on then
			task.defer(pin, sc) -- after the layout settles this frame
		end
	end
	for _, prop in ipairs({ 'AbsoluteCanvasSize', 'AbsoluteWindowSize', 'CanvasPosition' }) do
		table.insert(conns, sc:GetPropertyChangedSignal(prop):Connect(p))
	end
	table.insert(conns, sc.ChildAdded:Connect(p))
	pin(sc)
end

local function run(my)
	local hooked
	while token == my do
		local sc = findChat()
		if sc and sc ~= hooked then
			hooked = sc
			hook(sc) -- chat UI rebuilt (respawn / teleport): hook the new one
		elseif sc then
			pin(sc)
		end
		task.wait(0.25)
	end
end

function S.set(on)
	token += 1
	for _, c in ipairs(conns) do
		pcall(function() c:Disconnect() end)
	end
	table.clear(conns)
	S.on = on == true
	if S.on then
		task.spawn(run, token)
	end
	return S.on
end

S.set(true)
print('[ChatStickBottom] loaded ' .. VERSION)
return S
