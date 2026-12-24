--[[
	PlayerTools/InventoryScrollKeep.lua  (inv-scroll-keep-v2)

	The game's inventory list (CardinalUI...InventoryFrame.Inventory.List) jumps back to the top
	every time the inventory is closed and opened (it reloads the list). This remembers where you were scrolled and puts
	you back there when it opens again. Works with InventoryLagFix (its virtual list follows
	CanvasPosition). No hooks: polls visibility every 0.1s.

	  getgenv().SB2InvScrollKeep.set(false)   -- off
	  getgenv().SB2InvScrollKeep.savedY       -- remembered position
]]
local VERSION = 'inv-scroll-keep-v2'
local G = getgenv()
local RunService = game:GetService('RunService')
local UIS = game:GetService('UserInputService')
local PG = game:GetService('Players').LocalPlayer:WaitForChild('PlayerGui')

local S = G.SB2InvScrollKeep
if type(S) == 'table' and type(S.set) == 'function' then
	pcall(S.set, false)
end
S = type(S) == 'table' and S or {}
G.SB2InvScrollKeep = S
S.version = VERSION
S.savedY = S.savedY or 0
S.maxRestore = 15 -- longest we keep following the list down after it opens (seconds)
S.stallFor = 1.5 -- give up if the list stops growing for this long before reaching the spot
S.log = {}

local token = 0
local conns = {}

local function findList()
	local ui = PG:FindFirstChild('CardinalUI')
	local pui = ui and ui:FindFirstChild('PlayerUI')
	local mf = pui and pui:FindFirstChild('MainFrame')
	local tf = mf and mf:FindFirstChild('TabFrames')
	local inf = tf and tf:FindFirstChild('InventoryFrame')
	local inv = inf and inf:FindFirstChild('Inventory')
	local list = inv and inv:FindFirstChild('List')
	return list and list:IsA('ScrollingFrame') and list or nil
end

-- visible on screen: the frame and every GuiObject above it Visible, and its ScreenGui Enabled
local function shown(gui)
	local p = gui
	while p and p ~= PG do
		if p:IsA('GuiObject') and not p.Visible then
			return false
		end
		if p:IsA('LayerCollector') and not p.Enabled then
			return false
		end
		p = p.Parent
	end
	return p == PG
end

local function note(s)
	table.insert(S.log, ('%.2f %s'):format(os.clock(), s))
	if #S.log > 30 then
		table.remove(S.log, 1)
	end
end

local function run(my)
	local wasShown = false
	local prevY, prevPrevY = 0, 0
	local restoringUntil = 0
	local lastCanvas, lastGrowAt, reachedAt = -1, 0, nil
	local userScrolled = false
	table.insert(conns, UIS.InputChanged:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseWheel then
			userScrolled = true
		end
	end))
	table.insert(conns, UIS.InputBegan:Connect(function(input)
		local t = input.UserInputType
		if t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch then
			userScrolled = true -- scrollbar drag / touch drag
		end
	end))
	while token == my do
		local list = findList()
		local isShown = list ~= nil and shown(list)
		local now = os.clock()
		if isShown and not wasShown then
			-- just opened: put it back where it was. The list refills over several seconds
			-- (InventoryLagFix parents 40 items a frame), so follow it down as it grows.
			restoringUntil = S.savedY > 0 and now + S.maxRestore or 0
			lastCanvas, lastGrowAt, reachedAt = -1, now, nil
			userScrolled = false
			note(('open, restoring y=%d'):format(S.savedY))
		elseif wasShown and not isShown then
			-- just closed: keep the position from before any close-time reset
			S.savedY = math.max(prevPrevY, 0)
			note(('close, saved y=%d'):format(S.savedY))
		end
		if isShown then
			local y = list.CanvasPosition.Y
			if now < restoringUntil and not userScrolled then
				local canvas = list.AbsoluteCanvasSize.Y
				if canvas > lastCanvas + 1 then
					lastCanvas, lastGrowAt = canvas, now
				end
				local maxY = math.max(0, canvas - list.AbsoluteWindowSize.Y)
				local want = math.min(S.savedY, maxY)
				if math.abs(y - want) > 2 then
					list.CanvasPosition = Vector2.new(list.CanvasPosition.X, want)
				end
				if maxY >= S.savedY - 2 then
					reachedAt = reachedAt or now
					if now - reachedAt > 0.4 then -- held it through a few layout passes: done
						note(('restored y=%d'):format(S.savedY))
						restoringUntil = 0
					end
				elseif now - lastGrowAt > S.stallFor then
					note(('list stopped growing at %d, left at bottom'):format(maxY))
					restoringUntil = 0
				end
			else
				restoringUntil = 0
				prevPrevY, prevY = prevY, y
			end
		end
		wasShown = isShown
		if now < restoringUntil then
			RunService.Heartbeat:Wait()
		else
			task.wait(0.1)
		end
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
print('[InventoryScrollKeep] loaded ' .. VERSION)
return S
