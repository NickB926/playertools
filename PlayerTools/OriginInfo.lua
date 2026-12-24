--!nocheck
--!nolint
--[[
	OriginInfo.lua — PlayerTools module.
	Adds the item's original owner to the menu you get when you click an item in your
	inventory:  "Origin: <name> [<UserId>]"  (or "Origin: you" for items you got yourself).
	Clicking that line copies the name.

	Fast names:
	  - every name found is saved in PlayerTools/origin_names.json, so it is instant next time
	  - lookups go 100 at a time (UserService) instead of one request per player, which is
	    what kept hitting Roblox's "too many requests" limit with 300+ origin players
	  - the item you clicked jumps the queue, and its button updates the moment the name arrives

	Uses the Origin attribute every item already carries. Read-only: nothing is sent to the server.
	getgenv().SB2SetOriginInfo(true/false)
]]

local BUILD = 'origininfo-v6-clickfix'
local g = getgenv()
local prevState = g.SB2OriginInfoState
if type(g.SB2OriginInfoStop) == 'function' then
	pcall(g.SB2OriginInfoStop)
end

local Players = game:GetService('Players')
local RS = game:GetService('ReplicatedStorage')
local HttpService = game:GetService('HttpService')
local UserService = game:GetService('UserService')
local LocalPlayer = Players.LocalPlayer

local S = { on = false, inv = nil, orig = nil, names = {} }
g.SB2OriginInfoState = S
g.SB2OriginInfoBuild = BUILD

local PREFIX = 'Origin: '
local AURA_PREFIX = 'Aura: ' -- v5: items with an aura (Skin value) list its name; click copies it
local CACHE_PATH = 'PlayerTools/origin_names.json'
local BATCH = 100

-- ── name cache (memory + disk) ─────────────────────────────────────────────
local function loadCache()
	pcall(function()
		if isfile(CACHE_PATH) then
			local t = HttpService:JSONDecode(readfile(CACHE_PATH))
			for k, v in pairs(t) do
				local id = tonumber(k)
				if id and type(v) == 'string' then S.names[id] = v end
			end
		end
	end)
	if prevState and type(prevState.names) == 'table' then
		for id, n in pairs(prevState.names) do S.names[id] = S.names[id] or n end
	end
end
local saveQueued = false
local function saveCache()
	if saveQueued then return end
	saveQueued = true
	task.delay(3, function()
		saveQueued = false
		pcall(function()
			local t = {}
			for id, n in pairs(S.names) do t[tostring(id)] = n end
			writefile(CACHE_PATH, HttpService:JSONEncode(t))
		end)
	end)
end

-- ── live button update ─────────────────────────────────────────────────────
local function optionButtons()
	local ok, btns = pcall(function()
		return LocalPlayer.PlayerGui.CardinalUI.PlayerUI.MainFrame.TabFrames.InventoryFrame.ItemOptionsFrame.Options.Buttons
	end)
	return ok and btns or nil
end
local function refreshButtons(id)
	local btns = optionButtons()
	if not btns then return end
	local tag = '[' .. tostring(id) .. ']'
	for _, b in ipairs(btns:GetDescendants()) do
		if (b:IsA('TextButton') or b:IsA('TextLabel')) and b.Text:sub(1, #PREFIX) == PREFIX and b.Text:find(tag, 1, true) then
			b.Text = PREFIX .. S.names[id] .. ' ' .. tag
		end
	end
end
local function gotName(id, name)
	if type(name) ~= 'string' or name == '' then return end
	S.names[id] = name
	saveCache()
	pcall(refreshButtons, id)
end

-- ── lookup queue (priority ids first, then batches) ────────────────────────
local queue, queued, priority = {}, {}, {}
local function want(id, urgent)
	if not id or S.names[id] then return end
	if urgent then
		priority[id] = true
	end
	if not queued[id] then
		queued[id] = true
		if urgent then table.insert(queue, 1, id) else queue[#queue + 1] = id end
	elseif urgent then
		local i = table.find(queue, id)
		if i and i > 1 then table.remove(queue, i) table.insert(queue, 1, id) end
	end
end

local function is429(err)
	return tostring(err):find('429') ~= nil or tostring(err):lower():find('too many') ~= nil
end

local function startWorker()
	local token = {}
	S.workerToken = token
	task.spawn(function()
		local backoff = 0
		while S.workerToken == token do
			if #queue == 0 then
				task.wait(0.25)
				continue
			end
			if backoff > 0 then
				task.wait(backoff)
				if S.workerToken ~= token then break end
			end
			-- take up to BATCH ids (priority ones are already at the front)
			local ids = {}
			while #ids < BATCH and #queue > 0 do
				local id = table.remove(queue, 1)
				if not S.names[id] then ids[#ids + 1] = id else queued[id] = nil end
			end
			if #ids == 0 then continue end
			local ok, infos = pcall(UserService.GetUserInfosByUserIdsAsync, UserService, ids)
			if ok and type(infos) == 'table' then
				backoff = 0
				for _, info in ipairs(infos) do
					local id = tonumber(info.Id)
					if id then gotName(id, info.Username) end
				end
				for _, id in ipairs(ids) do
					queued[id] = nil
					if not S.names[id] then
						-- deleted / banned accounts come back empty: stop asking about them
						S.names[id] = S.names[id] or nil
						S.missing = S.missing or {}
						S.missing[id] = true
					end
					priority[id] = nil
				end
				task.wait(0.5)
			else
				-- batch failed: put them back, and try the urgent one on the other endpoint
				for i = #ids, 1, -1 do table.insert(queue, 1, ids[i]) end
				local first = ids[1]
				if first and priority[first] then
					local ok2, n = pcall(Players.GetNameFromUserIdAsync, Players, first)
					if ok2 and type(n) == 'string' then
						gotName(first, n)
						priority[first] = nil
						queued[first] = nil
						table.remove(queue, table.find(queue, first) or 1)
					end
				end
				backoff = is429(infos) and math.clamp(backoff * 2, 3, 30) or 2
				g.SB2OriginLastErr = os.date('%H:%M:%S') .. ' batch ' .. tostring(infos)
			end
		end
	end)
end

local function prefetchInventory()
	pcall(function()
		local inv = RS.Profiles[LocalPlayer.Name].Inventory
		for _, it in ipairs(inv:GetChildren()) do
			local id = tonumber(it:GetAttribute('Origin'))
			if id and id ~= LocalPlayer.UserId then
				want(id)
			end
		end
		S.invConn = inv.ChildAdded:Connect(function(it)
			local id = tonumber(it:GetAttribute('Origin'))
			if id and id ~= LocalPlayer.UserId then
				want(id)
			end
		end)
	end)
end

local function nameOf(id)
	local cached = S.names[id]
	if cached then return cached end
	local p = Players:GetPlayerByUserId(id)
	if p then
		gotName(id, p.Name)
		return p.Name
	end
	-- never call Roblox from inside the menu code: queue it at the front instead
	want(id, true)
	return nil
end

local function originLine(item)
	local id = tonumber(item and item:GetAttribute('Origin'))
	if not id then
		return PREFIX .. 'unknown'
	end
	if id == LocalPlayer.UserId then
		return PREFIX .. 'you [' .. id .. ']'
	end
	local name = nameOf(id)
	if not name and S.missing and S.missing[id] then
		name = '(deleted account)'
	end
	return PREFIX .. (name or 'looking up...') .. ' [' .. id .. ']'
end

-- ── click: copy the name ───────────────────────────────────────────────────
local function copyOrigin(action)
	local id = tonumber(string.match(action, '%[(%d+)%]'))
	local text
	if id == LocalPlayer.UserId then
		text = LocalPlayer.Name
	elseif id then
		text = S.names[id]
	end
	local shown
	if text and type(setclipboard) == 'function' then
		pcall(setclipboard, text)
		shown = 'Copied: ' .. text
	elseif id and type(setclipboard) == 'function' then
		pcall(setclipboard, tostring(id))
		want(id, true)
		shown = 'Name not loaded yet, copied the ID'
	else
		shown = 'Clipboard unavailable'
	end
	pcall(function()
		game:GetService('StarterGui'):SetCore('SendNotification', { Title = 'Origin', Text = shown, Duration = 2 })
	end)
end

local function inventoryModule()
	local ok, m = pcall(function()
		return require(RS.CardinalClient.MainModule.Services.UI.Inventory)
	end)
	if ok and type(m) == 'table' and type(m.GetOptions) == 'function' then
		return m
	end
	return nil
end

-- The game's modules refuse to load ("Cannot require a non-RobloxScript module...") when a click
-- runs with executor permissions, so the item menu never opens. Drop to the game's own level first.
local function asGame()
	if type(setthreadidentity) == 'function' then
		pcall(setthreadidentity, 2)
	end
end

local function start()
	if S.on then
		return true
	end
	local inv = inventoryModule()
	if not inv then
		return false
	end
	loadCache()
	S.inv = inv
	S.orig = inv.GetOptions
	local orig = S.orig
	inv.GetOptions = function(data, ...)
		asGame()
		local opts = orig(data, ...)
		-- The mod view already lists the owner; only add ours for your own inventory.
		if S.on and type(opts) == 'table' and not LocalPlayer:GetAttribute('ViewingProfile') then
			local ok, line = pcall(originLine, data and data.item)
			local okA, skin = pcall(function()
				local sv = data and data.item and data.item:FindFirstChild('Skin')
				return sv and sv:IsA('ValueBase') and tostring(sv.Value) or nil
			end)
			if okA and skin and skin ~= '' then
				local at = table.find(opts, 'Cancel') or (#opts + 1)
				table.insert(opts, at, AURA_PREFIX .. skin)
			end
			if ok and line then
				local at = table.find(opts, 'Cancel') or (#opts + 1)
				table.insert(opts, at, line)
			end
		end
		return opts
	end
	if type(inv.itemAction) == 'function' then
		local origAction = inv.itemAction
		S.origAction = origAction
		inv.itemAction = function(data, action, ...)
			if type(action) == 'string' and action:sub(1, #PREFIX) == PREFIX then
				task.spawn(copyOrigin, action)
				return
			end
			if type(action) == 'string' and action:sub(1, #AURA_PREFIX) == AURA_PREFIX then
				local name = action:sub(#AURA_PREFIX + 1)
				task.spawn(function()
					if type(setclipboard) == 'function' then pcall(setclipboard, name) end
					pcall(function()
						game:GetService('StarterGui'):SetCore('SendNotification', { Title = 'Aura', Text = 'Copied: ' .. name, Duration = 2 })
					end)
				end)
				return
			end
			asGame()
			return origAction(data, action, ...)
		end
	end
	S.on = true
	startWorker()
	prefetchInventory()
	return true
end

local function stop()
	S.on = false
	S.workerToken = nil
	if S.invConn then
		pcall(function()
			S.invConn:Disconnect()
		end)
		S.invConn = nil
	end
	if S.inv then
		if S.orig then
			S.inv.GetOptions = S.orig
		end
		if S.origAction then
			S.inv.itemAction = S.origAction
		end
	end
	S.inv, S.orig, S.origAction = nil, nil, nil
end

g.SB2SetOriginInfo = function(on)
	if on then
		return start()
	end
	stop()
	return false
end
g.SB2OriginInfoStop = stop

return g.SB2SetOriginInfo
