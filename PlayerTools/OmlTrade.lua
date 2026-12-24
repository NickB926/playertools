--[[
	OmlTrade.lua — add a set number of OMLs to the open trade.
	OMLs = Life's Limit, Hellreaver, Orenmir, Requiem, Oblivion, Cataclysm, Suspension
	(same list as the View stats OML count). Skips equipped items and ones already offered.

	Paced like HiveMind's trade adds: the game's own AddItem has a 0.3s lock and adding faster
	bugs the trade, so one add every 0.5s, a short pause every 8, and each add is checked
	(the offer count must go up) before the next one. A dropped add is retried, never doubled.

	getgenv().SB2OmlTrade.add(n)   -- add n OMLs (open a trade first)
	getgenv().SB2OmlTrade.stop()
	getgenv().SB2OmlTrade.count()  -- OMLs you have that can go in
]]

local VERSION = 'oml-trade-v4'
local G = getgenv()
if type(G.SB2OmlTrade) == 'table' and type(G.SB2OmlTrade.stop) == 'function' then
	pcall(G.SB2OmlTrade.stop)
end

local Players = game:GetService('Players')
local ReplicatedStorage = game:GetService('ReplicatedStorage')
local LocalPlayer = Players.LocalPlayer
-- v4: always look the player up fresh (a copy loaded mid-teleport kept nil and silently did nothing)
local function lp()
	LocalPlayer = Players.LocalPlayer or LocalPlayer
	return LocalPlayer
end

local OML = {
	["Life's Limit"] = true, Hellreaver = true, Orenmir = true, Requiem = true,
	Oblivion = true, Cataclysm = true, Suspension = true,
}
local ADD_DELAY = 0.5 -- game AddItem lock is 0.3s
local PAUSE_EVERY = 8
local PAUSE = 0.6
local CONFIRM_WAIT = 1.5
local RETRIES = 3
local TRADE_MAX = 400

local M = { version = VERSION, running = false, added = 0, target = 0, status = 'idle' }
G.SB2OmlTrade = M
local stopFlag = false

local function notify(msg)
	print('[OmlTrade] ' .. msg)
	pcall(function()
		local lib = G.SB2PlayerToolsLibrary
		if lib and lib.Notify then
			lib:Notify(msg, 4)
		end
	end)
end

local function profile()
	local p = ReplicatedStorage:FindFirstChild('Profiles')
	return p and p:FindFirstChild(lp().Name)
end

local function tradeFrame()
	local pg = lp():FindFirstChildOfClass('PlayerGui')
	local card = pg and pg:FindFirstChild('CardinalUI')
	return (card and card:FindFirstChild('TradeFrame', true)) or (pg and pg:FindFirstChild('TradeFrame', true))
end

local function tradeOpen()
	local tf = tradeFrame()
	return tf ~= nil and tf.Visible == true
end

-- Items in our offer, read from the trade window (one entry per item).
local function offeredCount()
	local n = 0
	local fromLabel
	pcall(function()
		local tf = tradeFrame()
		local yf = tf and (tf:FindFirstChild('YourFrame') or tf:FindFirstChild('YourFrame', true))
		local lbl = yf and yf:FindFirstChild('YourName')
		local v = lbl and tonumber(string.match(lbl.Text, '%[(%d+)%]'))
		if v then
			fromLabel = v
		elseif lbl and lbl.Text == 'Your Offer' then
			fromLabel = 0
		end
	end)
	if fromLabel then
		return fromLabel
	end
	pcall(function()
		local tf = tradeFrame()
		local yf = tf and (tf:FindFirstChild('YourFrame') or tf:FindFirstChild('YourFrame', true))
		local list = yf and yf:FindFirstChild('List')
		for _, c in ipairs(list and list:GetChildren() or {}) do
			if c:IsA('Frame') or c:IsA('TextButton') or c:IsA('ImageButton') then
				n += 1
			end
		end
	end)
	return n
end

local function equippedIds()
	local ids = {}
	local p = profile()
	local eq = p and p:FindFirstChild('Equip')
	for _, c in ipairs(eq and eq:GetChildren() or {}) do
		if c:IsA('ValueBase') then
			ids[c.Value] = true
		end
	end
	return ids
end

local function omlItems()
	local out = {}
	local p = profile()
	local inv = p and p:FindFirstChild('Inventory')
	local eq = equippedIds()
	for _, it in ipairs(inv and inv:GetChildren() or {}) do
		if OML[it.Name] and not (it:IsA('ValueBase') and eq[it.Value]) then
			out[#out + 1] = it
		end
	end
	return out
end

function M.count()
	return #omlItems()
end

local function fireAdd(item)
	local ev = ReplicatedStorage:FindFirstChild('Event')
	if ev then
		pcall(ev.FireServer, ev, 'Trade', 'TradeAddItem', { item })
	end
end

-- Lag scaling: your ping (round trip) stretches every wait. ~1s ping -> ~2.3s between adds.
local function ping()
	local p = 0
	pcall(function()
		p = lp():GetNetworkPing() * 2
	end)
	return math.clamp(p, 0, 3)
end
local function addDelay()
	return math.max(ADD_DELAY, 0.35 + 2 * ping())
end
local function confirmWait()
	return CONFIRM_WAIT + 3 * ping()
end

local function waitGrow(before, t)
	local t0 = os.clock()
	while os.clock() - t0 < t do
		if offeredCount() > before or not tradeOpen() then
			return
		end
		task.wait(0.05)
	end
end

function M.stop()
	stopFlag = true
end

function M.add(n)
	n = math.floor(tonumber(n) or 0)
	if n <= 0 then
		notify('type how many OMLs to add')
		return false
	end
	if M.running then
		notify('already adding OMLs')
		return false
	end
	if not tradeOpen() then
		notify('open a trade first')
		return false
	end
	local items = omlItems()
	if #items == 0 then
		notify('no tradeable OMLs found')
		return false
	end
	if n > #items then
		notify(('only %d OMLs available — adding those'):format(#items))
		n = #items
	end
	M.running, M.added, M.target, M.status = true, 0, n, 'adding'
	stopFlag = false
	task.spawn(function()
		-- v2: stop on the real offer count (start + n). Adds can land late under lag, so an item
		-- is sent once only (never re-sent), and the count, not our own tally, decides when to stop.
		local start = offeredCount()
		local goal = start + n
		local idx = 0
		local sent = 0
		local function have()
			return offeredCount() - start
		end
		while not stopFlag do
			M.added = have()
			if M.added >= n then
				break
			end
			if not tradeOpen() then
				M.status = 'trade closed'
				break
			end
			if offeredCount() >= TRADE_MAX then
				M.status = 'trade full'
				break
			end
			-- adds still in flight: wait for them before sending more
			local pending = sent - M.added
			if pending >= 1 then
				local before = offeredCount()
				waitGrow(before, confirmWait())
				if offeredCount() <= before then
					-- nothing landed: count the in-flight add as lost and move on
					sent -= 1
				end
				continue
			end
			idx += 1
			local item = items[idx]
			while item and not item.Parent do
				idx += 1
				item = items[idx]
			end
			if not item then
				M.status = 'ran out of OMLs'
				break
			end
			local before = offeredCount()
			fireAdd(item)
			sent += 1
			-- one at a time: wait until it shows in the offer, then the lag gap, then the next
			waitGrow(before, M.added == 0 and confirmWait() + 1 or confirmWait())
			task.wait(addDelay())
			if sent % PAUSE_EVERY == 0 then
				task.wait(PAUSE)
			end
		end
		task.wait(1)
		M.added = have()
		if stopFlag then
			M.status = 'stopped'
		elseif M.added >= n then
			M.status = 'done'
		end
		M.running = false
		notify(('added %d/%d OMLs (%s)'):format(M.added, n, M.status))
	end)
	return true
end

print('[OmlTrade] loaded ' .. VERSION .. ' (' .. M.count() .. ' OMLs available)')
return M
