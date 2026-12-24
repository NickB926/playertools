-- SkillBarChat.lua: the skill bar is centered and grows both ways, so with many skills it covers the chat.
-- This slides it right, only as far as it has to, and back when there is room again.
-- It is hidden while a window that reaches down to it is open (trade, upgrade, dismantle, crystal forge).
local VERSION = 'skillbar-chat-v4-right'
local G = getgenv()
if type(G.SB2SkillBarChat) == 'table' and type(G.SB2SkillBarChat.set) == 'function' then
	pcall(G.SB2SkillBarChat.set, false)
end
local PG = game:GetService('Players').LocalPlayer:WaitForChild('PlayerGui')
local GAP = 12
local S = { version = VERSION, on = false, shift = 0 }
G.SB2SkillBarChat = S

local moved -- the bar we are holding out of place
local function put(bar, shift)
	if bar ~= moved then
		S.shift = 0
		moved = bar
	end
	if math.abs(shift - S.shift) >= 1 then
		bar.Position += UDim2.fromOffset(shift - S.shift, 0)
		S.shift = shift
	end
end

local WINDOWS = { 'Trade', 'Upgrade', 'Dismantle', 'CrystalForge' }
local function windowOpen(pui)
	if G.SB2HideInTrade == false then -- the 'Hide in trades' toggle
		return false
	end
	for _, n in ipairs(WINDOWS) do
		local w = pui:FindFirstChild(n)
		if w and w:IsA('GuiObject') and w.Visible then
			return true
		end
	end
	return false
end

local update
local watched, winConns = nil, {}
local function watch(pui) -- react at once instead of on the next check
	if watched == pui then
		return
	end
	for _, c in ipairs(winConns) do
		c:Disconnect()
	end
	table.clear(winConns)
	watched = pui
	for _, n in ipairs(pui and WINDOWS or {}) do
		local w = pui:FindFirstChild(n)
		if w and w:IsA('GuiObject') then
			winConns[#winConns + 1] = w:GetPropertyChangedSignal('Visible'):Connect(function()
				if S.on then
					pcall(update)
				end
			end)
		end
	end
end

function update()
	local ui = PG:FindFirstChild('CardinalUI')
	local pui = ui and ui:FindFirstChild('PlayerUI')
	local bar, chat = pui and pui:FindFirstChild('HotkeyBar'), pui and pui:FindFirstChild('Chat')
	local skills = bar and bar:FindFirstChild('Skills')
	if not (skills and chat) then
		return
	end
	watch(pui)
	skills.Visible = not windowOpen(pui) -- the inner frame: the game uses the bar's own Visible
	local rows = G.SB2SkillBarRows
	if type(rows) == 'table' and rows.on and rows.vertical then -- on the right side: nowhere near the chat
		put(bar, 0)
		return
	end
	local left, right = math.huge, -math.huge
	for _, s in ipairs(skills:GetChildren()) do
		if s:IsA('GuiObject') and s.Visible then
			left = math.min(left, s.AbsolutePosition.X)
			right = math.max(right, s.AbsolutePosition.X + s.AbsoluteSize.X)
		end
	end
	if left == math.huge or not chat.Visible or not bar.Visible then
		put(bar, 0)
		return
	end
	local held = bar == moved and S.shift or 0
	left -= held
	right -= held
	local need = chat.AbsolutePosition.X + chat.AbsoluteSize.X + GAP - left
	local room = pui.AbsolutePosition.X + pui.AbsoluteSize.X - 8 - right -- never off the screen
	put(bar, math.floor(math.max(0, math.min(need, room))))
end

function S.set(on)
	on = on == true
	if on == S.on then
		return
	end
	S.on = on
	S.token = (S.token or 0) + 1
	local my = S.token
	if not on then
		if watched then
			local bar = watched:FindFirstChild('HotkeyBar')
			if bar and bar:FindFirstChild('Skills') then
				bar.Skills.Visible = true
			end
		end
		watch(nil)
		if moved and moved.Parent then
			put(moved, 0)
		end
		return
	end
	task.spawn(function()
		while S.on and S.token == my do
			local ok, err = pcall(update)
			if not ok then
				S.lastError = err
			end
			task.wait(0.5)
		end
	end)
end

print('[SkillBarChat] loaded ' .. VERSION)
