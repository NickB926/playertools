-- TradeQueue.lua: click trade items as fast as you like without bugging the trade.
-- The game sends every click straight away (0.3 s apart at most) and never checks that the item arrived. With any
-- lag the clicks overlap, or send the same copy of an item twice, and the trade breaks.
-- This puts the clicks in line. They go out 0.05 s apart, a few on the way at a time, and
-- each one is checked off when it shows up in the offer. If one ever goes missing: one at a time from then on.
-- Every click picks its own copy, so the same copy is never sent twice. Crystals and such are one item with a count,
-- and can go in as often as that count. S.pending says what is still coming: TradeLook shows that right away.
-- Confirm, Accept and Cancel drop whatever is still in line. It never presses Confirm or Accept.
local VERSION = 'trade-queue-v7-faster'
local G = getgenv()
if type(G.SB2TradeQueue) == 'table' and type(G.SB2TradeQueue.set) == 'function' then
	pcall(G.SB2TradeQueue.set, false)
end
local RS = game:GetService('ReplicatedStorage')
local LP = game:GetService('Players').LocalPlayer
local PG = LP:WaitForChild('PlayerGui')
local S = { version = VERSION, on = false, waiting = 0, sent = 0, landed = 0, lost = 0 }
G.SB2TradeQueue = S

S.apart = 0.05 -- the game's own button allows 0.3; tested Dec 24, none lost. Slows down by itself, see below
S.onTheWay = 16 -- sent, not arrived yet
local FULL = 400 -- the game's limit per side

local Trade, frame, original, env
local conns = {}
local line = {} -- { item, add }: not sent yet
local flying = {} -- { item, add, from }: sent, not arrived yet, oldest first
local pending = {} -- [item] = how many more (+) or fewer (-) of it once everything has arrived
S.pending = pending
local seen = {} -- [item] = how many were in the offer when we last looked
local clickedAt = setmetatable({}, { __mode = 'k' }) -- [item] = click number, so rows keep their order
S.clickedAt = clickedAt
local clicks = 0
local stackOf = setmetatable({}, { __mode = 'k' }) -- [item] = the stack it was clicked in
local working = false

local function current()
	local t = debug.getupvalue(original.OnTradeChanged, 1)
	return type(t) == 'table' and type(t.RequesterItems) == 'table' and t or nil
end
local function offer(t) -- [item] = how many of it are in your offer
	local set = {}
	for _, e in pairs(t.Partner == LP and t.PartnerItems or t.RequesterItems) do
		set[e.item] = (set[e.item] or 0) + 1
	end
	return set
end
local function most(item) -- how many of it you have
	local n = item:FindFirstChild('Count')
	return n and tonumber(n.Value) or 1
end
local function waits()
	local ping = 0
	pcall(function()
		ping = math.clamp(LP:GetNetworkPing() * 2, 0, 3)
	end)
	return 1.5 + 3 * ping
end
local function count()
	S.waiting = #line + #flying
	local look = G.SB2TradeLook
	if type(look) == 'table' and look.on and look.refresh then
		pcall(look.refresh)
	end
end
local function shift(item, by)
	local n = (pending[item] or 0) + by
	pending[item] = n ~= 0 and n or nil
end
function S.clear() -- drop what has not been sent
	for _, job in ipairs(line) do
		shift(job.item, job.add and -1 or 1)
	end
	table.clear(line)
	count()
end
local function forgetAll()
	table.clear(pending)
	table.clear(flying)
	table.clear(line)
	count()
end

-- check off what has arrived since we last looked
function S.sync()
	local t = #flying > 0 and current()
	if not t then
		return false
	end
	local now, moved = offer(t), false
	local i = 1
	while i <= #flying do
		local f = flying[i]
		local change = (now[f.item] or 0) - (seen[f.item] or 0)
		if (f.add and change > 0) or (not f.add and change < 0) then
			seen[f.item] = (seen[f.item] or 0) + (f.add and 1 or -1)
			table.remove(flying, i)
			shift(f.item, f.add and -1 or 1)
			S.landed += 1
			S.lastTook = os.clock() - f.from
			moved = true
		else
			i += 1
		end
	end
	if moved then
		S.silent = 0
	end
	return moved
end

local function work(trade)
	local last = 0
	S.silent = 0
	while S.on and (#line > 0 or #flying > 0) do
		local t = current()
		if not (t and frame.Visible and t.TradeUID == trade) then
			break
		end
		local moved = S.sync()
		if flying[1] and os.clock() - flying[1].from > waits() then -- never arrived
			local f = table.remove(flying, 1)
			shift(f.item, f.add and -1 or 1)
			S.lost += 1
			S.careful = trade -- one at a time for the rest of this trade
			S.apart, S.onTheWay = 0.1, 8 -- and slower in the next ones, until you rejoin
			S.silent += 1
			moved = true
		end
		if S.silent >= 3 then -- the server has stopped answering: do not pile more on
			S.stopped = os.clock()
			break
		end
		if #line > 0 and #flying < (S.careful == trade and 1 or S.onTheWay) and os.clock() - last >= S.apart then
			local job = table.remove(line, 1)
			local item = job.item
			moved = true
			if not item.Parent then
				shift(item, job.add and -1 or 1)
			else
				local flies = false
				for _, f in ipairs(flying) do
					flies = flies or f.item == item
				end
				if not flies then
					seen[item] = offer(t)[item] or 0
				end
				last = os.clock()
				flying[#flying + 1] = { item = item, add = job.add, from = last }
				S.sent += 1
				RS.Event:FireServer('Trade', job.add and 'TradeAddItem' or 'TradeRemoveItem', { item })
			end
		end
		if moved then
			count()
		end
		task.wait()
	end
	forgetAll()
end

-- amount: how many of it (as many as there are, if fewer)
local function ask(add, item, amount)
	local t = current()
	if not (t and frame.Visible) then
		return
	end
	local copies = { item }
	if type(item) == 'table' then
		copies = item
	elseif add then -- every copy in the slot that was clicked
		local id = stackOf[item]
		if not id then
			for k, s in pairs(Trade.LastStack or {}) do
				if s.Data and s.Data.item == item then
					id = k
					break
				end
			end
		end
		-- (the slot is redrawn when a copy leaves it: clicks on the old one still count for the same stack)
		stackOf[item] = id
		for _, other in ipairs(id and Trade.PureStack and Trade.PureStack[id] or {}) do
			if other ~= item then
				copies[#copies + 1] = other
			end
		end
	end
	S.sync()
	local inOffer, n = offer(t), 0
	for _, k in pairs(inOffer) do
		n += k
	end
	for _, k in pairs(pending) do
		n += k
	end
	local left = math.max(1, math.floor(amount or 1))
	if add then
		left = math.min(left, FULL - n)
	end
	local by, asked, tried = add and 1 or -1, left, {}
	for _, c in ipairs(copies) do
		if left <= 0 then
			break
		end
		if c.Parent and not tried[c] then
			tried[c] = true
			local will = (inOffer[c] or 0) + (pending[c] or 0)
			local room = math.min(left, add and most(c) - will or will)
			if room > 0 then
				left -= room
				shift(c, by * room)
				for i = #line, 1, -1 do -- still in line the other way round: just take that out of the line
					if room > 0 and line[i].item == c and line[i].add ~= add then
						table.remove(line, i)
						room -= 1
					end
				end
				clicks += 1
				clickedAt[c] = clicks
				for _ = 1, room do
					line[#line + 1] = { item = c, add = add }
				end
			end
		end
	end
	if left == asked then
		return
	end
	count()
	if not working and #line > 0 then
		working = true
		task.spawn(function()
			local ok, err = pcall(work, t.TradeUID)
			working = false
			if not ok then
				S.lastError = err
				forgetAll()
			end
		end)
	end
end
function S.remove(items, amount) -- this many of these copies
	ask(false, items, amount)
end

local function stop()
	for _, c in ipairs(conns) do
		c:Disconnect()
	end
	table.clear(conns)
	if frame then
		forgetAll()
	end
	if env and G.SB2TradeInvOrig and env.buildTradeInventory ~= G.SB2TradeInvOrig then
		env.buildTradeInventory = G.SB2TradeInvOrig
	end
	if original then
		Trade.AddItem, Trade.RemoveItem = original.AddItem, original.RemoveItem
	end
end

function S.set(want)
	want = want == true
	if want == S.on then
		return
	end
	S.on = want
	S.token = (S.token or 0) + 1
	local my = S.token
	if not want then
		stop()
		return
	end
	task.spawn(function()
		local ui
		repeat -- never load the game's own code before the game has
			ui = PG:FindFirstChild('CardinalUI')
			if not (ui and ui.Enabled) then
				task.wait(1)
			end
			if not S.on or S.token ~= my then
				return
			end
		until ui and ui.Enabled
		frame = ui:WaitForChild('PlayerUI'):WaitForChild('Trade')
		Trade = require(RS.CardinalClient.MainModule.Services.UI.Trade)
		G.SB2TradeOrig = G.SB2TradeOrig or { AddItem = Trade.AddItem, RemoveItem = Trade.RemoveItem, OnTradeChanged = Trade.OnTradeChanged }
		original = G.SB2TradeOrig
		if not S.on or S.token ~= my then
			return
		end
		Trade.AddItem = function(item)
			local look = G.SB2TradeLook -- the "How many" box
			ask(true, item, type(look) == 'table' and look.on and look.takeAmount and look.takeAmount() or 1)
		end
		Trade.RemoveItem = function(item)
			ask(false, item)
		end
		env = getfenv(original.OnTradeChanged)
		G.SB2TradeInvOrig = G.SB2TradeInvOrig or env.buildTradeInventory
		local rebuild, last, planned = G.SB2TradeInvOrig, 0, false
		env.buildTradeInventory = function() -- your items: at most once a second while a line is going in
			if #line + #flying < 5 or not frame.Visible or os.clock() - last > 1 then
				last = os.clock()
				return rebuild()
			end
			if not planned then
				planned = true
				task.delay(1, function()
					planned = false
					if S.on and S.token == my and frame.Visible and current() then
						if type(setthreadidentity) == 'function' then
							pcall(setthreadidentity, 2)
						end
						last = os.clock()
						rebuild()
					end
				end)
			end
		end
		for _, name in ipairs({ 'Confirm', 'Accept', 'Cancel' }) do
			conns[#conns + 1] = frame.TradeFrame[name].MouseButton1Down:Connect(S.clear)
		end
		conns[#conns + 1] = frame:GetPropertyChangedSignal('Visible'):Connect(function()
			S.stopped = nil
			forgetAll()
		end)
		S.ready = true
	end)
end

print('[TradeQueue] loaded ' .. VERSION)
