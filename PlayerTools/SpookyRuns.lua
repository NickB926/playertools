-- SpookyRuns.lua: counts finished Spooky Dungeon runs, and stops Auto retry / the Ignitus start after a number you pick.
-- The count is kept in PlayerTools/spooky_runs_<name>.json, so it goes on when a run puts you in another server.
-- SpookyLog.lua calls finished() when the server hands out a run's rewards. DungeonEndGround.lua and SpookyParty.lua
-- ask blocked() before they start another run. You can always start one yourself.
local VERSION = 'spooky-runs-v1'
local G = getgenv()
if type(G.SB2SpookyRuns) == 'table' and type(G.SB2SpookyRuns.unload) == 'function' then
	pcall(G.SB2SpookyRuns.unload)
end
local Http = game:GetService('HttpService')
local UIS = game:GetService('UserInputService')
local LP = game:GetService('Players').LocalPlayer
local PG = LP:WaitForChild('PlayerGui')
local SPOOKY = 90146846345660
local FILE = 'PlayerTools/spooky_runs_' .. LP.Name:lower() .. '.json'
local S = { version = VERSION, on = false, count = 0, goal = 50, stop = false, time = 0 }
G.SB2SpookyRuns = S

pcall(function()
	local d = isfile(FILE) and Http:JSONDecode(readfile(FILE))
	if type(d) == 'table' then
		S.count, S.goal = tonumber(d.count) or 0, tonumber(d.goal) or 50
		S.stop, S.time = d.stop == true, tonumber(d.time) or 0
		S.x, S.y = tonumber(d.x), tonumber(d.y)
	end
end)
local function save()
	pcall(function()
		writefile(FILE, Http:JSONEncode({ count = S.count, goal = S.goal, stop = S.stop, time = S.time, x = S.x, y = S.y }))
	end)
end
local function notify(text, secs)
	local lib = G.SB2PlayerToolsLibrary
	if lib and type(lib.Notify) == 'function' then
		pcall(lib.Notify, lib, text, secs or 4, true)
	end
end

function S.blocked()
	return S.stop and S.goal > 0 and S.count >= S.goal
end

local gui, main, small
local function clock(s)
	s = math.floor(s + 0.5)
	return ('%d:%02d'):format(s // 60, s % 60)
end
local function draw()
	if not gui then
		return
	end
	main.Text = S.stop and ('Runs  %d / %d'):format(S.count, S.goal) or ('Runs  %d'):format(S.count)
	main.TextColor3 = S.blocked() and Color3.fromRGB(93, 202, 165) or Color3.new(1, 1, 1)
	small.Text = S.blocked() and 'Done, stopped' or S.last and ('Last %s   avg %s'):format(clock(S.last), clock(S.time / math.max(1, S.count))) or 'Spooky Dungeon'
end

local lastAt
function S.finished(seconds)
	if lastAt and os.clock() - lastAt < 2 then -- the same run told twice
		return
	end
	lastAt = os.clock()
	local before = S.blocked()
	S.count += 1
	if tonumber(seconds) then
		S.last = seconds
		S.time += seconds
	end
	save()
	draw()
	if S.blocked() and not before then
		notify(('Spooky Dungeon: %d runs done, stopped.'):format(S.count), 15)
	end
end
function S.reset()
	S.count, S.time, S.last = 0, 0, nil
	save()
	draw()
end
function S.setGoal(n)
	n = math.floor(tonumber(n) or 0)
	if n >= 1 and n ~= S.goal then
		S.goal = n
		save()
		draw()
	end
end
function S.setStop(on) -- turning it on starts counting from zero
	on = on == true
	if on == S.stop then
		return
	end
	S.stop = on
	if on then
		S.count, S.time, S.last = 0, 0, nil
	end
	save()
	draw()
end

local move
local function hide()
	if move then
		move:Disconnect()
		move = nil
	end
	if gui then
		gui:Destroy()
		gui = nil
	end
end
local function show()
	hide()
	gui = Instance.new('ScreenGui')
	gui.Name, gui.ResetOnSpawn, gui.DisplayOrder = 'SB2SpookyRuns', false, 5
	local box = Instance.new('Frame')
	box.Size = UDim2.fromOffset(170, 58)
	box.Position = UDim2.fromOffset(S.x or 230, S.y or 345)
	box.BackgroundColor3, box.BackgroundTransparency, box.BorderSizePixel = Color3.fromRGB(20, 20, 24), 0.3, 0
	box.Active = true
	Instance.new('UICorner', box).CornerRadius = UDim.new(0, 6)
	local function label(class, y, h, size, bold)
		local l = Instance.new(class)
		l.BackgroundTransparency = 1
		l.Position, l.Size = UDim2.fromOffset(10, y), UDim2.new(1, -20, 0, h)
		l.FontFace = Font.fromEnum(bold and Enum.Font.GothamMedium or Enum.Font.Gotham)
		l.TextSize, l.TextXAlignment = size, Enum.TextXAlignment.Left
		l.TextColor3 = Color3.fromRGB(185, 186, 196)
		l.Parent = box
		return l
	end
	main, small = label('TextLabel', 7, 22, 16, true), label('TextLabel', 31, 18, 12)
	local reset = label('TextButton', 9, 18, 12)
	reset.AnchorPoint, reset.Position, reset.Size = Vector2.new(1, 0), UDim2.new(1, -10, 0, 9), UDim2.fromOffset(36, 18)
	reset.TextXAlignment, reset.TextColor3, reset.Text = Enum.TextXAlignment.Right, Color3.fromRGB(130, 170, 255), 'Reset'
	reset.Activated:Connect(S.reset)
	local from, start
	box.InputBegan:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
			from, start = i.Position, box.Position
			i.Changed:Connect(function()
				if i.UserInputState == Enum.UserInputState.End and from then
					from = nil
					S.x, S.y = box.Position.X.Offset, box.Position.Y.Offset
					save()
				end
			end)
		end
	end)
	move = UIS.InputChanged:Connect(function(i)
		if from and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
			local d = i.Position - from
			box.Position = start + UDim2.fromOffset(d.X, d.Y)
		end
	end)
	box.Parent = gui
	gui.Parent = type(gethui) == 'function' and gethui() or PG
	draw()
end
S.show = show -- for a look at it outside the dungeon

function S.set(on) -- the box on screen; counting and stopping go on without it
	S.on = on == true
	if S.on and game.PlaceId == SPOOKY then
		show()
	else
		hide()
	end
end
S.unload = hide

print('[SpookyRuns] loaded ' .. VERSION)
