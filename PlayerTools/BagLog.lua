--[[
	PlayerTools/BagLog.lua  (bag-log-v2)

	Read-only. Logs every inventory change to PlayerTools/candybag_drops.txt so bag drops can be
	totalled. A bag being used is marked with ">>> BAG OPENED: <name>", and what arrives in the
	next 4s is tagged "[from bag]". Keeps running across teleports/rejoins (queue_on_teleport).

	  getgenv().SB2BagLogStop()
]]
if game:GetService('Players').LocalPlayer.Name ~= 'NickB926' then
	return
end
if not game:IsLoaded() then
	game.Loaded:Wait()
end

local VERSION = 'bag-log-v2'
local LOG = 'PlayerTools/candybag_drops.txt'
local G = getgenv()
if type(G.SB2BagLogStop) == 'function' then
	pcall(G.SB2BagLogStop)
end

local RS = game:GetService('ReplicatedStorage')
local LP = game:GetService('Players').LocalPlayer
local alive = true
local conns = {}
local bagUntil = 0

local function log(line)
	local text = os.date('%H:%M:%S') .. ' ' .. line .. '\n'
	pcall(function()
		if isfile(LOG) and type(appendfile) == 'function' then
			appendfile(LOG, text)
		else
			writefile(LOG, (isfile(LOG) and readfile(LOG) or '') .. text)
		end
	end)
end

local function isBag(name)
	local low = string.lower(name)
	return string.find(low, 'bag', 1, true) ~= nil and string.find(low, 'candy', 1, true) ~= nil
end

local function tag()
	return os.clock() < bagUntil and ' [from bag]' or ''
end

local function countOf(item)
	local c = item:FindFirstChild('Count')
	return c and tonumber(c.Value) or nil
end

task.spawn(function()
	local inv
	for _ = 1, 120 do
		local p = RS:FindFirstChild('Profiles')
		local prof = p and p:FindFirstChild(LP.Name)
		inv = prof and prof:FindFirstChild('Inventory')
		if inv then
			break
		end
		task.wait(1)
	end
	if not inv or not alive then
		return
	end
	log('=== bag logger started (' .. VERSION .. ', place ' .. tostring(game.PlaceId) .. ') ===')

	local last = {}
	local function watchCount(item)
		local c = item:FindFirstChild('Count')
		if not c then
			return
		end
		last[item] = tonumber(c.Value)
		conns[#conns + 1] = c.Changed:Connect(function()
			if not alive then
				return
			end
			local old, new = last[item], tonumber(c.Value)
			last[item] = new
			if old and new and new < old and isBag(item.Name) then
				bagUntil = os.clock() + 4
				log('>>> BAG OPENED: ' .. item.Name .. ' (' .. old .. ' -> ' .. new .. ')')
			else
				log(('Inventory ~ %s Count: %s -> %s%s'):format(item.Name, tostring(old), tostring(new), tag()))
			end
		end)
	end
	for _, item in ipairs(inv:GetChildren()) do
		watchCount(item)
	end
	conns[#conns + 1] = inv.ChildAdded:Connect(function(item)
		if not alive then
			return
		end
		task.wait() -- let Count get parented
		local n = countOf(item)
		log(('Inventory + %s%s%s'):format(item.Name, n and (' Count=' .. n) or '', tag()))
		watchCount(item)
	end)
	conns[#conns + 1] = inv.ChildRemoved:Connect(function(item)
		if not alive then
			return
		end
		if isBag(item.Name) then
			bagUntil = os.clock() + 4
			log('>>> BAG OPENED: ' .. item.Name .. ' (last one)')
		else
			log('Inventory - ' .. item.Name .. tag())
		end
		last[item] = nil
	end)
end)

-- keep logging after a teleport / rejoin
pcall(function()
	local q = queue_on_teleport or (syn and syn.queue_on_teleport)
	if type(q) == 'function' and not G.SB2BagLogQueued then
		G.SB2BagLogQueued = true
		q([[if isfile('PlayerTools/BagLog.lua') then loadstring(readfile('PlayerTools/BagLog.lua'))() end]])
	end
end)

G.SB2BagLogStop = function()
	alive = false
	for _, c in ipairs(conns) do
		pcall(function()
			c:Disconnect()
		end)
	end
end
print('[BagLog] logging inventory changes to ' .. LOG .. ' (' .. VERSION .. ')')
