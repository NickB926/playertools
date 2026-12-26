--[[
	HiddenPartsFix.lua — the game's ReplicatedStorage.InvisibleParts script moves every part tagged
	InvisiblePart on every frame, however far away it is. F8 Blooming Plateau has 939 of them (a secret
	house), which cost about 9 ms a frame (33 -> 46 fps with it paused, 2026-12-25).

	This pauses the game's loop and runs the same one for nearby parts only. The game's own part list is
	used, so parts that stream in or out are still followed. Off gives the game's loop back.
	Floors without that script are left alone.
]]
local VERSION = 'hidden-parts-fix-v1'
local FADE = 100 -- the game's number: fully invisible from this far
local NEAR = 180 -- parts this close are moved every frame (room for running between looks)
local LOOK = 0.25 -- seconds between looks for nearby parts

local RunService = game:GetService('RunService')
local LocalPlayer = game:GetService('Players').LocalPlayer

local old = getgenv().SB2HiddenPartsFix
if type(old) == 'table' and type(old.set) == 'function' then
	pcall(old.set, false)
end

local S = { version = VERSION, on = false, near = 0, total = 0 }
getgenv().SB2HiddenPartsFix = S

local gameConn, parts, loop
local wanted = 0

-- The game's connection, and the list it goes through: { [part] = { RunningTime, StartCFrame } }
local function find()
	for _, c in ipairs(getconnections(RunService.RenderStepped)) do
		local ok, f = pcall(function()
			return c.Function
		end)
		if ok and type(f) == 'function' and tostring(debug.info(f, 's')):find('ReplicatedStorage.InvisibleParts', 1, true) then
			for _, up in pairs(debug.getupvalues(f)) do
				if type(up) == 'table' then
					local _, row = next(up)
					if type(row) == 'table' and typeof(row.StartCFrame) == 'CFrame' and type(row.RunningTime) == 'number' then
						return c, up
					end
				end
			end
		end
	end
end

local function start()
	local near, hidden = {}, setmetatable({}, { __mode = 'k' })
	local lookAt = 0
	loop = RunService.RenderStepped:Connect(function(dt)
		local char = LocalPlayer.Character
		local root = char and char:FindFirstChild('HumanoidRootPart')
		if not root then
			return
		end
		local here, now = root.Position, os.clock()
		if now >= lookAt then
			lookAt = now + LOOK
			table.clear(near)
			local total = 0
			for part, row in pairs(parts) do
				total += 1
				if (here - row.StartCFrame.Position).Magnitude < NEAR then
					near[part] = row
					hidden[part] = nil
				elseif not hidden[part] then
					hidden[part] = true
					part.Transparency = 1
				end
			end
			S.total = total
		end
		local n = 0
		for part, row in pairs(near) do
			n += 1
			local fade = math.clamp((here - part.Position).Magnitude / FADE, 0, 1)
			part.Transparency = fade
			if fade ~= 0 then
				row.RunningTime += dt * 3
				part.CFrame = row.StartCFrame + Vector3.new(0, math.sin(row.RunningTime) * 2, 0)
			end
		end
		S.near = n
	end)
end

function S.set(on)
	on = on == true
	if on == S.on then
		return
	end
	S.on = on
	wanted += 1
	if not on then
		if loop then
			loop:Disconnect()
			loop = nil
		end
		if gameConn then
			pcall(function()
				gameConn:Enable()
			end)
			gameConn, parts = nil, nil
		end
		return
	end
	local mine = wanted
	task.spawn(function()
		for _ = 1, 15 do -- the game's script can start after us
			if wanted ~= mine then
				return
			end
			local c, list = find()
			if c then
				gameConn, parts = c, list
				start()
				c:Disable()
				print('[HiddenPartsFix] on')
				return
			end
			task.wait(2)
		end
	end)
end

print('[HiddenPartsFix] loaded ' .. VERSION)
return S
