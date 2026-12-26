--[[
	PlayerTools/SecretHunt.lua — finds the hidden "???" spots (5 per floor, floors 1-11 = 55) and claims them.
	The server checks how close you are, so it has to stand at each one. Claiming from far away is ignored.
	  local S = getgenv().SB2SecretHunt
	  S.setAuto(on) -> claims the ones on this floor and on every floor you go to after that
	  S.setHop(on)  -> when a floor is done, teleports you to the next one that still has some
	  S.setShow(on) -> only marks them on screen (through walls), for claiming by hand
	  S.floor()     -> claims this floor once, then takes you back to where you were
	  S.stop()      -> both off
	Progress is kept per account in PlayerTools/secret_hunt_<UserId>.json
]]
local VERSION = 'secret-hunt-v5-walls'
local Players = game:GetService('Players')
local HttpService = game:GetService('HttpService')
local TeleportService = game:GetService('TeleportService')
local LP = Players.LocalPlayer
local G = getgenv()
if type(G.SB2SecretHunt) == 'table' and G.SB2SecretHunt.stop then
	pcall(G.SB2SecretHunt.stop, true)
end

local PER_FLOOR, TOTAL = 5, 55
local FLOORS = {
	{ 542351431, 'Virhst Woodlands' }, { 548231754, 'Redveil Grove' }, { 555980327, 'Avalanche Expanse' },
	{ 572487908, 'Hidden Wilds' }, { 580239979, 'Desolate Dunes' }, { 566212942, 'Helmfirth' },
	{ 582198062, 'Entoloma Gloomlands' }, { 548878321, 'Blooming Plateau' }, { 573267292, "Va' Rok" },
	{ 2659143505, 'Transylvania' }, { 5287433115, 'Hypersiddia' },
}
-- Only hop away from these, so it never pulls you out of a dungeon or The Between.
local HOP_FROM = { [540240728] = true, [737272595] = true }
for _, f in ipairs(FLOORS) do
	HOP_FROM[f[1]] = true
end
local FILE = 'PlayerTools/secret_hunt_' .. LP.UserId .. '.json'
local M = { VERSION = VERSION, status = 'Ready' }
local running, token = false, 0

local state = { done = {}, tries = {}, auto = false, hop = false, count = 0 }
pcall(function()
	if isfile(FILE) then
		for k, v in pairs(HttpService:JSONDecode(readfile(FILE))) do
			state[k] = v
		end
	end
end)
local function save()
	pcall(writefile, FILE, HttpService:JSONEncode(state))
end

local function say(text)
	M.status = text
	if M.onStatus then
		pcall(M.onStatus, text)
	end
end

local function root()
	local char = LP.Character
	return char and char:FindFirstChild('HumanoidRootPart')
end

local function posOf(prompt)
	local p = prompt.Parent
	if not p then
		return nil
	end
	return p:IsA('Attachment') and p.WorldPosition or p:IsA('BasePart') and p.Position or nil
end

local function keyOf(pos)
	return string.format('%d,%d,%d', math.round(pos.X), math.round(pos.Y), math.round(pos.Z))
end

-- The spots are attachments on Terrain, so they are all there no matter how far away you are.
local function spots()
	local out = {}
	for _, d in ipairs(workspace.Terrain:GetDescendants()) do
		if d:IsA('ProximityPrompt') and (d.ActionText == '???' or d.ObjectText == '???') then
			local pos = posOf(d)
			if pos then
				out[#out + 1] = { prompt = d, pos = pos, key = keyOf(pos) }
			end
		end
	end
	return out
end
M.spots = spots

local function doneHere()
	local t = state.done[tostring(game.PlaceId)]
	if type(t) ~= 'table' then
		t = {}
		state.done[tostring(game.PlaceId)] = t
	end
	return t
end

local function countOf(t)
	local n = 0
	for _ in pairs(type(t) == 'table' and t or {}) do
		n += 1
	end
	return n
end

-- Highest "Found ??? n / 55" in chat: how the game says a claim went through.
local function chatCount()
	local best = 0
	pcall(function()
		for _, d in ipairs(LP.PlayerGui.CardinalUI.PlayerUI.Chat:GetDescendants()) do
			if d:IsA('TextLabel') then
				local n = d.Text:match('Found %?%?%? (%d+)')
				best = math.max(best, tonumber(n) or 0)
			end
		end
	end)
	return best
end

-- Own mover: the menu's SB2MoveCharacter keeps your old height while you are falling, which missed
-- spots far above or below the last one. This puts you there every frame until release().
local holdConn, wallConn
local solid = {} -- body parts made pass-through while holding: some spots are behind solid walls that push you out
local function release()
	if holdConn then
		holdConn:Disconnect()
		holdConn = nil
	end
	if wallConn then
		wallConn:Disconnect()
		wallConn = nil
	end
	for part in pairs(solid) do
		pcall(function()
			part.CanCollide = true
		end)
	end
	table.clear(solid)
end
local function holdAt(pos)
	release()
	pcall(function()
		G.SB2BreakSoftMovementPin()
	end)
	local cf = CFrame.new(pos)
	local function put()
		local char, hrp = LP.Character, root()
		if char and hrp then
			hrp.AssemblyLinearVelocity = Vector3.zero
			if (hrp.Position - pos).Magnitude > 0.5 then
				char:PivotTo(cf)
			end
		end
	end
	local function ghost()
		local char = LP.Character
		for _, d in ipairs(char and char:GetDescendants() or {}) do
			if d:IsA('BasePart') and d.CanCollide then
				solid[d] = true
				d.CanCollide = false
			end
		end
	end
	ghost()
	put()
	wallConn = game:GetService('RunService').Stepped:Connect(ghost)
	holdConn = game:GetService('RunService').Heartbeat:Connect(put)
end

-- 'new' = counted, 'quiet' = triggered in range but no message (already had it), 'fail' = never got there
local function claim(spot, live)
	local before = chatCount()
	local arrived = false
	for _ = 1, 3 do
		if not live() then
			return 'stopped'
		end
		if not spot.prompt.Parent then
			return 'quiet'
		end
		holdAt(spot.pos + Vector3.new(0, 3, 0))
		task.spawn(pcall, function()
			LP:RequestStreamAroundAsync(spot.pos, 2)
		end)
		task.wait(0.7) -- let the server see you there
		local hrp = root()
		if hrp and (hrp.Position - spot.pos).Magnitude <= 12 then
			arrived = true
			pcall(fireproximityprompt, spot.prompt)
			local t0 = os.clock()
			while os.clock() - t0 < 2.2 do
				if chatCount() > before then
					return 'new'
				end
				task.wait(0.1)
			end
		end
	end
	return arrived and 'quiet' or 'fail'
end

local function runFloor(live)
	local list = spots()
	local t0 = os.clock()
	while #list == 0 and os.clock() - t0 < 12 and live() do
		task.wait(0.5)
		list = spots()
	end
	if #list == 0 then
		return 0, 0, 'No ??? on this floor'
	end
	local done = doneHere()
	local hrp = root()
	local home = hrp and hrp.Position
	local new, failed, round = 0, 0, 1
	while live() do
		-- nearest one first
		local from, best, bestDist = root() and root().Position or home or list[1].pos, nil, math.huge
		for _, s in ipairs(list) do
			local d = (s.pos - from).Magnitude
			if not done[s.key] and not s.skip and d < bestDist then
				best, bestDist = s, d
			end
		end
		if not best then
			if failed == 0 or round >= 3 then
				break
			end
			-- go back for the ones it could not reach
			round, failed = round + 1, 0
			for _, s in ipairs(list) do
				s.skip = nil
			end
			task.wait(1)
			continue
		end
		say(('Going to ??? %d / %d on this floor'):format(countOf(done) + 1, #list))
		local result = claim(best, live)
		if result == 'new' or result == 'quiet' then
			done[best.key] = true
			if result == 'new' then
				new += 1
				state.count = math.max(state.count or 0, chatCount())
			end
			save()
		elseif result == 'fail' then
			best.skip = true
			failed += 1
			warn(('[SecretHunt] could not reach %s, at %s'):format(best.key, root() and keyOf(root().Position) or 'no character'))
		end
	end
	if home and live() then
		holdAt(home)
		task.wait(0.8)
	end
	release()
	return new, failed
end

local function nextFloor()
	for _, f in ipairs(FLOORS) do
		local id = tostring(f[1])
		if f[1] ~= game.PlaceId and countOf(state.done[id]) < PER_FLOOR and (state.tries[id] or 0) < 3 then
			return f
		end
	end
	return nil
end

local function start()
	if running then
		return false, 'Already going'
	end
	if type(fireproximityprompt) ~= 'function' then
		return false, 'Your executor can\'t press prompts'
	end
	running = true
	token += 1
	local mine = token
	local function live()
		return running and mine == token
	end
	task.spawn(function()
		local ok, new, failed, why = pcall(runFloor, live)
		if mine ~= token then
			return
		end
		release()
		if not ok then
			warn('[SecretHunt] ' .. tostring(new))
			running = false
			say('Something broke, see F9')
			return
		end
		local note = why
			or ('This floor: %d new%s. Total %s / %d'):format(
				new,
				failed > 0 and (', %d not reached'):format(failed) or '',
				(state.count or 0) > 0 and tostring(state.count) or '?',
				TOTAL
			)
		say(note)
		if state.auto and state.hop and HOP_FROM[game.PlaceId] and live() then
			local f = (state.count or 0) < TOTAL and nextFloor() or nil
			if f then
				local id = tostring(f[1])
				state.tries[id] = (state.tries[id] or 0) + 1
				save()
				say('Next: ' .. f[2])
				task.wait(2)
				if live() and state.auto and state.hop then
					local okTp, err = pcall(function()
						TeleportService:Teleport(f[1], LP)
					end)
					if not okTp then
						say('Teleport failed: ' .. tostring(err))
					end
				end
			else
				M.finish()
				say(note .. '. All floors done')
			end
		end
		if mine == token then
			running = false
		end
	end)
	return true
end

function M.floor()
	return start()
end

local function sync()
	save()
	if M.onToggles then
		pcall(M.onToggles, state.auto == true, state.hop == true)
	end
end

function M.setAuto(on)
	on = on == true
	if on == (state.auto == true) then
		return
	end
	state.auto = on
	if on then
		state.tries = {}
		save()
		start()
	else
		token += 1
		release()
		running = false
		save()
		say('Off')
	end
end

function M.setHop(on)
	on = on == true
	if on == (state.hop == true) then
		return
	end
	state.hop = on
	state.tries = {}
	save()
	if on and state.auto then
		start() -- this floor may already be done: then it goes straight to the next one
	end
end

-- Everything visited: turn both off so it doesn't start again on the next join.
function M.finish()
	state.auto, state.hop, state.tries = false, false, {}
	sync()
end

-- Markers: one per spot you have not claimed yet, gone once you hold the prompt.
local marks, markConns, showToken = {}, {}, 0
local function clearMarks()
	showToken += 1
	for _, c in ipairs(markConns) do
		c:Disconnect()
	end
	for _, m in ipairs(marks) do
		m.gui:Destroy()
	end
	table.clear(markConns)
	table.clear(marks)
end
local function drawMarks()
	clearMarks()
	local mine = showToken
	local parent = (gethui and gethui()) or game:GetService('CoreGui')
	local known = {}
	task.spawn(function()
		while mine == showToken do
			local done, hrp = doneHere(), root()
			for i, s in ipairs(spots()) do
				if not known[s.key] and not done[s.key] then
					known[s.key] = true
					local gui = Instance.new('BillboardGui')
					gui.Name = 'SecretHuntMark'
					gui.AlwaysOnTop = true
					gui.LightInfluence = 0
					gui.Size = UDim2.fromOffset(120, 36)
					gui.Adornee = s.prompt.Parent
					local text = Instance.new('TextLabel')
					text.BackgroundTransparency = 1
					text.Size = UDim2.fromScale(1, 1)
					text.Font = Enum.Font.GothamBold
					text.TextSize = 15
					text.TextColor3 = Color3.fromRGB(255, 220, 90)
					text.TextStrokeTransparency = 0
					text.Parent = gui
					gui.Parent = parent
					marks[#marks + 1] = { gui = gui, text = text, pos = s.pos, key = s.key, n = i }
					markConns[#markConns + 1] = s.prompt.Triggered:Connect(function(who)
						if who == nil or who == LP then
							doneHere()[s.key] = true
							save()
						end
					end)
				end
			end
			for _, m in ipairs(marks) do
				m.gui.Enabled = not done[m.key]
				m.text.Text = ('??? %d\n%s'):format(m.n, hrp and math.floor((hrp.Position - m.pos).Magnitude) .. ' studs' or '')
			end
			task.wait(0.25)
		end
	end)
end
function M.setShow(on)
	state.show = on == true
	save()
	if state.show then
		drawMarks()
	else
		clearMarks()
	end
end
function M.marks()
	return marks
end

function M.stop(quiet)
	if quiet then
		clearMarks() -- a newer copy is loading and draws its own
	end
	token += 1
	release()
	running = false
	if not quiet then
		state.auto, state.hop = false, false
		sync()
		say('Stopped')
	end
end

-- Forget what was claimed, so it visits everything again.
function M.reset()
	M.stop()
	state = { done = {}, tries = {}, auto = false, hop = false, count = 0, show = state.show }
	save()
	if state.show then
		drawMarks()
	end
	say('Forgot progress, it will visit all of them again')
end

function M.isRunning()
	return running
end

function M.build(box, Library)
	local label = box:AddLabel(M.status, true)
	M.onStatus = function(text)
		pcall(function()
			label:SetText(text)
		end)
	end
	box:AddToggle('SecretHuntShow', {
		Text = 'Show ???',
		Default = state.show == true,
		Tooltip = 'Marks every hidden ??? you have not claimed on this floor, through walls, with how far it is. Claim them yourself.',
	}):OnChanged(function(v)
		if v ~= (state.show == true) then
			M.setShow(v)
		end
	end)
	-- Remembered per account in the json above, not in the shared menu settings.
	local auto = box:AddToggle('SecretHuntAuto', {
		Text = 'Auto claim ???',
		Default = state.auto == true,
		Tooltip = 'Teleports you to every hidden ??? on the floor and claims it, also on each floor you go to after this. Then puts you back where you were.',
	})
	local hop = box:AddToggle('SecretHuntHop', {
		Text = 'Hop floors by itself',
		Default = state.hop == true,
		Tooltip = 'With Auto claim on: when a floor is done, goes to the next floor that still has some. Turns itself off at the end.',
	})
	auto:OnChanged(function(v)
		M.setAuto(v)
	end)
	hop:OnChanged(function(v)
		M.setHop(v)
		if v and not state.auto then
			Library:Notify('Turn on Auto claim ??? too', 4)
		end
	end)
	M.onToggles = function(a, h)
		auto:SetValue(a)
		hop:SetValue(h)
	end
	box:AddButton('Forget ??? progress', function()
		M.reset()
		Library:Notify('It will visit all of them again', 4)
	end)
end

G.SB2SecretHunt = M

if state.show then
	drawMarks()
end

-- Carry on after a floor change.
if state.auto then
	task.spawn(function()
		local t0 = os.clock()
		repeat
			task.wait(0.5)
		until (root() and LP:GetAttribute('ClientLoaded')) or os.clock() - t0 > 60
		task.wait(3)
		if state.auto and not running and G.SB2SecretHunt == M then
			start()
		end
	end)
end

print('[SecretHunt] loaded ' .. VERSION)
return M
