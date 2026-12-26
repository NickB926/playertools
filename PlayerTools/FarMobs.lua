--[[
	FarMobs.lua — takes mobs far away from you out of the game on your screen, and puts them back before
	you reach them. F9 with ~150 far mobs, 2026-12-25: 15 -> 30 fps, physics 17 -> 7 ms a frame.
	The server still has them; nothing changes for anyone else.
	A mob that is out keeps its last known spot (updates stop), so SHOW is far beyond what mobs wander.
	Stays: bosses, chests, gorillas, mobs you have hit. Paused: event vacuum, dungeons.
]]
local VERSION = 'far-mobs-v1'
local HIDE = 350 -- studs
local SHOW = 300
local SETTLE = 3 -- seconds a new mob gets to finish loading first
local LOOK = 0.25
local BUDGET_OUT, BUDGET_IN = 0.012, 0.008 -- seconds of work a frame

local RunService = game:GetService('RunService')
local LP = game:GetService('Players').LocalPlayer
local G = getgenv()

if type(G.SB2FarMobs) == 'table' and type(G.SB2FarMobs.set) == 'function' then
	pcall(G.SB2FarMobs.set, false)
end
local S = { on = false, version = VERSION, out = 0, taken = 0, back = 0 }
G.SB2FarMobs = S

local hidden = {} -- [mob] = { root, gone = connection }
local seenAt = setmetatable({}, { __mode = 'k' })
local conn, folder
local lookAt = 0
local outList, inList = {}, {}

local function alive(m)
	if m:GetAttribute('Died') == true then
		return false
	end
	local e = m:FindFirstChild('Entity')
	local hp = e and e:FindFirstChild('Health')
	return hp ~= nil and hp.Value > 0
end

local function big(e, name)
	local v = e:FindFirstChild(name)
	return v and v:IsA('ValueBase') and tonumber(v.Value) and v.Value > 1
end

local function keep(m)
	local e = m:FindFirstChild('Entity')
	local hp = e and e:FindFirstChild('Health')
	if not hp or not alive(m) or hp:FindFirstChild(LP.Name) then
		return true -- still loading, dying, or yours
	end
	local name = string.lower(m.Name)
	for _, w in ipairs({ 'chest', 'boss', 'warlord', 'gorilla', 'phantom' }) do
		if string.find(name, w, 1, true) then
			return true
		end
	end
	if e:FindFirstChild('Boss') or e:FindFirstChild('Miniboss') or big(e, 'HealthbarCount') or big(e, 'HitLives') then
		return true
	end
	if not string.find(name, 'elite', 1, true) and type(G.SB2IsBossMob) == 'function' then
		local ok, boss = pcall(G.SB2IsBossMob, m)
		return not ok or boss == true
	end
	return false
end

local function paused()
	return G.SB2DiveFarmOn == true or workspace:GetAttribute('DungeonTimeLimitFormatted') ~= nil
end

local function forget(m)
	local h = hidden[m]
	if h then
		hidden[m] = nil
		h.gone:Disconnect()
		S.out -= 1
	end
end

local function take(m)
	local root = m.PrimaryPart or m:FindFirstChild('HumanoidRootPart')
	if not root or m.Parent ~= folder then
		return
	end
	hidden[m] = { root = root, gone = m.Destroying:Connect(function()
		forget(m) -- the server removed it
	end) }
	S.out += 1
	S.taken += 1
	m.Parent = nil
end

local function giveBack(m)
	if not hidden[m] then
		return
	end
	local ok = alive(m)
	forget(m)
	if ok then
		if pcall(function()
			m.Parent = folder
		end) then
			S.back += 1
		end
	end
end

-- The nearest of you and the camera counts, so a mob you are looking at from far away shows too.
local function look()
	table.clear(outList)
	table.clear(inList)
	local stop = paused()
	local char = LP.Character
	local root = char and char:FindFirstChild('HumanoidRootPart')
	local cam = workspace.CurrentCamera
	if not stop and not (root and cam) then
		return
	end
	local a, b = root and root.Position, cam and cam.CFrame.Position
	local function dist(p)
		return math.min((p - a).Magnitude, (p - b).Magnitude)
	end
	for m, h in pairs(hidden) do
		local d = stop and 0 or dist(h.root.Position)
		if d < SHOW then
			inList[#inList + 1] = { m, d }
		end
	end
	table.sort(inList, function(x, y)
		return x[2] < y[2]
	end)
	if stop then
		return
	end
	local now = os.clock()
	for _, m in ipairs(folder:GetChildren()) do
		if not seenAt[m] then
			seenAt[m] = now
		end
		local p = m:IsA('Model') and (m.PrimaryPart or m:FindFirstChild('HumanoidRootPart'))
		if p and now - seenAt[m] > SETTLE and dist(p.Position) > HIDE then
			outList[#outList + 1] = m
		end
	end
end

local function step()
	local now = os.clock()
	if now >= lookAt then
		lookAt = now + LOOK
		look()
	end
	while #inList > 0 do
		giveBack(table.remove(inList, 1)[1])
		if os.clock() - now > BUDGET_IN then
			return
		end
	end
	now = os.clock()
	while #outList > 0 and os.clock() - now < BUDGET_OUT do
		local m = table.remove(outList)
		if not keep(m) then
			take(m)
		end
	end
end

function S.set(on)
	on = on == true
	if on == S.on then
		return
	end
	S.on = on
	if conn then
		conn:Disconnect()
		conn = nil
	end
	if not on then
		local n = 0
		for m in pairs(table.clone(hidden)) do
			giveBack(m)
			n += 1
			if n % 10 == 0 and not S.fast then
				task.wait()
			end
		end
		return
	end
	folder = workspace:FindFirstChild('Mobs') or workspace:WaitForChild('Mobs', 60)
	if folder and S.on and not conn then
		conn = RunService.Heartbeat:Connect(function()
			local ok, err = pcall(step)
			if not ok and S.err ~= err then
				S.err = err
				warn('[FarMobs] ' .. tostring(err))
			end
		end)
	end
end

print('[FarMobs] loaded ' .. VERSION)
