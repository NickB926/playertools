-- F8 hides everything that is drawn over the game (ours, the game's own bars and Roblox's buttons), F8 again brings it back.
-- For recording. Players and the names above their heads stay. Nothing is turned off, only not drawn.
local VERSION = 'hide-screen-v2-nolimit'
local KEY = Enum.KeyCode.F8
local G = getgenv()
if type(G.SB2HideScreen) == 'table' then
	pcall(G.SB2HideScreen.set, false)
end
local PG = game:GetService('Players').LocalPlayer:WaitForChild('PlayerGui')
local S = { version = VERSION, on = false, hidden = false }
G.SB2HideScreen = S

local KEEP = { RobloxPromptGui = true } -- 'you were disconnected' and the like
local held, conns = {}, {}
local function hide(o, k)
	if held[o] then
		return
	end
	local h = { key = k, was = o[k], n = 0 }
	held[o] = h
	o[k] = false
	h.conn = o:GetPropertyChangedSignal(k):Connect(function() -- turned on meanwhile: remember it, keep it hidden
		if not S.hidden or o[k] ~= true then
			return
		end
		h.was = true
		local now = os.clock() -- the limit is per half second: things like the freeze timers turn themselves on all day
		if now - (h.from or 0) > 0.5 then
			h.from, h.n = now, 0
		end
		h.n += 1
		if h.n < 200 then
			o[k] = false
		end
	end)
end
local function look(o)
	if o:IsA('ScreenGui') and not KEEP[o.Name] then
		if o.Name == 'CardinalUI' and o.Parent == PG then -- other scripts read its Enabled as 'the game has loaded'
			for _, x in ipairs(o:GetChildren()) do
				if x:IsA('GuiObject') then
					hide(x, 'Visible')
				end
			end
		else
			hide(o, 'Enabled')
		end
	end
end

local function tracers(show)
	local fn, state = G.SB2TracersSetEnabled, G.SB2Tracers
	if type(state) ~= 'table' then
		return
	end
	if not show then
		S.tracers = state.enabled == true
	end
	if S.tracers and type(fn) == 'function' then
		pcall(fn, show)
	end
end

function S.hide()
	if S.hidden then
		return
	end
	S.hidden = true
	tracers(false)
	task.spawn(function() -- catches anything the limit let through
		local mine = {}
		S.sweep = mine
		while S.hidden and S.sweep == mine do
			for o, h in pairs(held) do
				if o[h.key] == true then
					o[h.key] = false
				end
			end
			task.wait(0.25)
		end
	end)
	local roots = { PG, game:GetService('CoreGui') }
	local ok, own = pcall(gethui)
	if ok and typeof(own) == 'Instance' then
		roots[3] = own
	end
	for _, root in ipairs(roots) do
		for _, o in ipairs(root:GetDescendants()) do
			pcall(look, o)
		end
		conns[#conns + 1] = root.DescendantAdded:Connect(function(o)
			if S.hidden then
				pcall(look, o)
			end
		end)
	end
end
function S.show()
	if not S.hidden then
		return
	end
	S.hidden = false
	for _, c in ipairs(conns) do
		c:Disconnect()
	end
	table.clear(conns)
	for o, h in pairs(held) do
		h.conn:Disconnect()
		pcall(function()
			o[h.key] = h.was
		end)
	end
	table.clear(held)
	tracers(true)
end
function S.toggle()
	if S.hidden then
		S.show()
	else
		S.hide()
	end
end

function S.set(want)
	S.on = want == true
	if S.conn then
		S.conn:Disconnect()
		S.conn = nil
	end
	if S.on then
		S.conn = game:GetService('UserInputService').InputBegan:Connect(function(input)
			if input.KeyCode == KEY then
				S.toggle()
			end
		end)
	else
		S.show()
	end
end

print('[HideScreen] loaded ' .. VERSION)
