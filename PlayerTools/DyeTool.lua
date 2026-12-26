--[[
	PlayerTools/DyeTool.lua  (dye-tool-v1)

	Inventory tab -> "Weapon dye": pick a dye you own, then Apply it to the weapon you're
	holding (Equip.Right) or Remove the dye from it. Uses the game's own inventory calls:
	  Function:InvokeServer('Equipment', { 'ApplyDye', dyeItem, weaponItem })  -- consumes 1 dye
	  Function:InvokeServer('Equipment', { 'RemoveDye', weaponItem })

	Also usable without the hub:
	  getgenv().SB2DyeApply('Hellfire Dye')
	  getgenv().SB2DyeRemove()
	  getgenv().SB2DyeHeld()  -> weaponName, dyeName|nil
	  getgenv().SB2DyedWeapons()  -> { {item, label}, ... } every dyed weapon you own (v2)
	  getgenv().SB2DyeRemoveFrom(item)  -- remove the dye from that weapon, held or not (v2)
  getgenv().SB2DyeSwitcherStart() / SB2DyeSwitcherStop() / SB2DyeSwitcherSpeed(sec)  (v3)
    cycles the held weapon through your dyes; every switch USES UP one dye
  getgenv().SB2DyeLocalApply('Starry Dye') / SB2DyeLocalClear() / SB2AllDyes()  (v4)
    any of the 8 dyes on your held weapon, on your screen only, free
]]

local VERSION = 'dye-tool-v8-nolag'
local RS = game:GetService('ReplicatedStorage')
local LP = game:GetService('Players').LocalPlayer
local G = getgenv()
if type(G.SB2DyeSwitcherStop) == 'function' then
	pcall(G.SB2DyeSwitcherStop) -- stop an older copy's switcher loop on reload
end
if type(G.SB2DyeLocalClear) == 'function' then
	pcall(G.SB2DyeLocalClear) -- and its local-dye keeper loop
end

local function profile()
	local p = RS:FindFirstChild('Profiles')
	return p and p:FindFirstChild(LP.Name)
end

local IDDB
pcall(function()
	IDDB = require(RS.Shared.Util.ItemID_Database)
end)

local function dbItem(name)
	local items = RS:FindFirstChild('Database') and RS.Database:FindFirstChild('Items')
	return items and items:FindFirstChild(name)
end

local function nameFromId(id)
	if not id then
		return nil
	end
	local ok, item = pcall(function()
		return IDDB and IDDB.GetByID(id)
	end)
	return ok and item and item.Name or ('ID ' .. tostring(id))
end

-- the weapon in your right hand (Equip.Right holds its inventory value)
local function heldWeapon()
	local prof = profile()
	local right = prof and prof:FindFirstChild('Equip') and prof.Equip:FindFirstChild('Right')
	if not right or right.Value == 0 then
		return nil
	end
	for _, it in ipairs(prof.Inventory:GetChildren()) do
		if it:IsA('ValueBase') and it.Value == right.Value then
			return it
		end
	end
	return nil
end

-- v8: is-this-a-dye answered once per item name (was a database lookup for all 13k+ items every scan)
local isDyeName = {}
local atStart = false -- the first fill uses the inventory list the main script already read
local function startSnap()
	return atStart and type(G.SB2InvSnap) == 'function' and G.SB2InvSnap() or nil
end
local function ownedDyes()
	local prof = profile()
	local list, counts = {}, {}
	if not prof then
		return list, counts
	end
	local snap = startSnap()
	for i, it in ipairs(snap and snap.items or prof.Inventory:GetChildren()) do
		local name = snap and snap.names[i] or it.Name
		local dye = isDyeName[name]
		if dye == nil then
			local db = dbItem(name)
			dye = (db and db:FindFirstChild('DyeSettings')) and true or false
			isDyeName[name] = dye
		end
		if dye then
			local c = it:FindFirstChild('Count')
			counts[it.Name] = (counts[it.Name] or 0) + (c and c.Value or 1)
		end
	end
	for name in pairs(counts) do
		list[#list + 1] = name
	end
	table.sort(list)
	return list, counts
end

local function findDyeItem(name)
	local prof = profile()
	for _, it in ipairs(prof and prof.Inventory:GetChildren() or {}) do
		if it.Name == name then
			local c = it:FindFirstChild('Count')
			if not c or c.Value > 0 then
				return it
			end
		end
	end
	return nil
end

local function held()
	local w = heldWeapon()
	if not w then
		return nil, nil
	end
	return w.Name, nameFromId(w:GetAttribute('Dye'))
end

local function apply(dyeName)
	local w = heldWeapon()
	if not w then
		return false, 'You are not holding a weapon'
	end
	local wdb = dbItem(w.Name)
	if wdb and wdb:FindFirstChild('CantBeDyed') then
		return false, w.Name .. ' cannot be dyed'
	end
	local dye = dyeName and findDyeItem(dyeName)
	if not dye then
		return false, 'You have no ' .. tostring(dyeName)
	end
	local before = w:GetAttribute('Dye')
	local ok, err = pcall(function()
		RS.Function:InvokeServer('Equipment', { 'ApplyDye', dye, w })
	end)
	if not ok then
		return false, 'Server error: ' .. tostring(err)
	end
	task.wait(0.5)
	local after = w:GetAttribute('Dye')
	if after and after ~= before then
		return true, ('%s applied to %s'):format(dyeName, w.Name)
	end
	return false, 'The server did not apply it'
end

-- v2: every weapon in your inventory that has a dye on it
local function dyedWeapons()
	local prof = profile()
	local out, seen = {}, {}
	local snap = startSnap()
	for _, it in ipairs(snap and snap.dyed or prof and prof.Inventory:GetChildren() or {}) do
		local id = it:GetAttribute('Dye')
		if id then
			local base = ('%s  —  %s'):format(it.Name, nameFromId(id))
			seen[base] = (seen[base] or 0) + 1
			local label = seen[base] > 1 and ('%s  (#%d)'):format(base, seen[base]) or base
			out[#out + 1] = { item = it, label = label }
		end
	end
	table.sort(out, function(a, b)
		return a.label:lower() < b.label:lower()
	end)
	return out
end

local function removeFrom(w)
	if typeof(w) ~= 'Instance' or not w.Parent then
		return false, 'That weapon is gone'
	end
	if not w:GetAttribute('Dye') then
		return false, w.Name .. ' has no dye'
	end
	local ok, err = pcall(function()
		RS.Function:InvokeServer('Equipment', { 'RemoveDye', w })
	end)
	if not ok then
		return false, 'Server error: ' .. tostring(err)
	end
	task.wait(0.5)
	if not w:GetAttribute('Dye') then
		return true, 'Dye removed from ' .. w.Name
	end
	return false, 'The server did not remove it'
end

local function remove()
	local w = heldWeapon()
	if not w then
		return false, 'You are not holding a weapon'
	end
	if not w:GetAttribute('Dye') then
		return false, w.Name .. ' has no dye'
	end
	local ok, err = pcall(function()
		RS.Function:InvokeServer('Equipment', { 'RemoveDye', w })
	end)
	if not ok then
		return false, 'Server error: ' .. tostring(err)
	end
	task.wait(0.5)
	if not w:GetAttribute('Dye') then
		return true, 'Dye removed from ' .. w.Name
	end
	return false, 'The server did not remove it'
end

-- v4: local dye preview. The game paints dyes on YOUR screen from the weapon model's
-- DyeName attribute (Services.Tagged.Tech.Dyed watches models tagged 'Dyed'). Setting it locally
-- shows any of the 8 dyes on any weapon for free; only you see it, nothing goes to the server.
-- shared across reloaded copies so only ONE keeper loop ever paints (two copies fought each other)
local LD = G.SB2DyeLocalState or { wanted = nil, token = 0 }
G.SB2DyeLocalState = LD

local function allDyes()
	local list = {}
	local items = RS:FindFirstChild('Database') and RS.Database:FindFirstChild('Items')
	for _, it in ipairs(items and items:GetChildren() or {}) do
		if it:FindFirstChild('DyeSettings') then
			list[#list + 1] = it.Name
		end
	end
	table.sort(list)
	return list
end

local function weaponModel()
	local ci = workspace:FindFirstChild('CharacterItems')
	local mine = ci and ci:FindFirstChild(tostring(LP.UserId))
	return mine and mine:FindFirstChild('RightWeapon')
end

local function paint(m, name)
	if not m then
		return
	end
	if m:GetAttribute('SB2RealDyeName') == nil then
		-- remember what the server put there so Clear can put it back
		m:SetAttribute('SB2RealDyeName', m:GetAttribute('DyeName') or false)
		m:SetAttribute('SB2RealDyedTag', m:HasTag('Dyed'))
	end
	if not m:HasTag('Dyed') then
		m:AddTag('Dyed')
	end
	if m:GetAttribute('DyeName') ~= name then
		m:SetAttribute('DyeName', name)
	end
end

local function unpaint(m)
	if not m or m:GetAttribute('SB2RealDyeName') == nil then
		return
	end
	local real = m:GetAttribute('SB2RealDyeName')
	m:SetAttribute('DyeName', real or nil)
	if not m:GetAttribute('SB2RealDyedTag') then
		task.delay(0.2, function()
			pcall(function()
				m:RemoveTag('Dyed')
			end)
		end)
	end
	m:SetAttribute('SB2RealDyeName', nil)
	m:SetAttribute('SB2RealDyedTag', nil)
end

local function localClear()
	LD.wanted = nil
	LD.token += 1
	unpaint(weaponModel())
	return true, 'Local dye cleared'
end

local function localApply(name)
	if not name or not (RS.Database.Items:FindFirstChild(name) and RS.Database.Items[name]:FindFirstChild('DyeSettings')) then
		return false, 'Unknown dye ' .. tostring(name)
	end
	local m = weaponModel()
	if not m then
		return false, 'You are not holding a weapon'
	end
	LD.wanted = name
	paint(m, name)
	-- keep it on through weapon swaps / respawns (the model gets rebuilt)
	LD.token += 1
	local my = LD.token
	task.spawn(function()
		while LD.token == my and LD.wanted do
			task.wait(1)
			if LD.token ~= my then
				break
			end
			local cur = weaponModel()
			if cur and cur:GetAttribute('DyeName') ~= LD.wanted then
				pcall(paint, cur, LD.wanted)
			end
		end
	end)
	return true, name .. ' shown on your weapon (only you see it)'
end

G.SB2DyeLocalApply = localApply
G.SB2DyeLocalClear = localClear
G.SB2AllDyes = allDyes

-- v3: dye switcher. Cycles the held weapon through every dye you own, one every N seconds.
-- Each switch is a real ApplyDye, so it USES UP one dye each time. Stops by itself when you
-- run out of dyes, put the weapon away, or the server stops applying them.
local SW = G.SB2DyeSwitcherState or { on = false, seconds = 3, token = 0, idx = 0, fails = 0 }
G.SB2DyeSwitcherState = SW

local function switchOnce()
	if SW.localMode then
		-- v4: free mode, cycles all 8 dyes on your screen only
		local list = allDyes()
		if #list == 0 then
			return false, 'No dyes found', true
		end
		SW.idx = SW.idx % #list + 1
		-- no weapon out is fine here: it just waits for the next tick
		local _, msg = localApply(list[SW.idx])
		return true, msg, false
	end
	local w = heldWeapon()
	if not w then
		return false, 'You are not holding a weapon', true
	end
	local list = ownedDyes()
	if #list == 0 then
		return false, 'Out of dyes', true
	end
	-- v7 fast: don't wait for the server between switches. Remember the last dye we SENT (the
	-- weapon's Dye attribute lags behind while calls are in flight) and go to the next one by name.
	-- (Applying a dye takes it out of the inventory and gives the old one back, so the owned list
	-- changes size every switch; going by name still reaches every dye you own.)
	local curName = SW.lastPick or nameFromId(w:GetAttribute('Dye'))
	if (SW.inflight or 0) >= 4 then
		return true, 'waiting on server', false
	end
	local pick
	for _, name in ipairs(list) do
		if (curName == nil or name > curName) and findDyeItem(name) then
			pick = name
			break
		end
	end
	if not pick then
		for _, name in ipairs(list) do
			if name ~= curName and findDyeItem(name) then
				pick = name
				break
			end
		end
	end
	if not pick then
		return false, 'Only ' .. tostring(curName) .. ' left and it is already on', true
	end
	local dye = findDyeItem(pick)
	SW.lastPick = pick
	SW.inflight = (SW.inflight or 0) + 1
	task.spawn(function()
		pcall(function()
			RS.Function:InvokeServer('Equipment', { 'ApplyDye', dye, w })
		end)
		SW.inflight = math.max(0, (SW.inflight or 1) - 1)
	end)
	return true, pick, false
end

local function switcherStop()
	SW.on = false
	SW.token += 1
end

local function switcherStart(onStopped)
	switcherStop()
	SW.on = true
	SW.fails = 0
	SW.lastPick = nil
	SW.inflight = 0
	local my = SW.token
	task.spawn(function()
		while SW.on and SW.token == my do
			local ok, msg, fatal = switchOnce()
			if ok then
				SW.fails = 0
			else
				SW.fails += 1
			end
			if fatal or SW.fails >= 3 then
				if SW.token == my then
					switcherStop()
					warn('[DyeTool] switcher stopped: ' .. tostring(msg))
					if onStopped then
						pcall(onStopped, msg)
					end
				end
				return
			end
			local t0 = os.clock()
			while SW.on and SW.token == my and os.clock() - t0 < math.max(0.05, SW.seconds) do
				task.wait(0.02)
			end
		end
	end)
end

G.SB2DyeSwitcherStart = switcherStart
G.SB2DyeSwitcherStop = switcherStop
G.SB2DyeSwitcherSpeed = function(s)
	SW.seconds = math.clamp(tonumber(s) or 3, 0.05, 60)
end
G.SB2DyeSwitcherOn = function()
	return SW.on
end

G.SB2DyeApply = apply
G.SB2DyeRemove = remove
G.SB2DyeHeld = held
G.SB2DyedWeapons = dyedWeapons
G.SB2DyeRemoveFrom = removeFrom
G.SB2DyeToolBuild = VERSION

-- hub UI (PlayerTools_Obsidian passes env)
return function(env)
	local Tab = env and env.InvTab
	local Library = env and env.Library
	if not Tab then
		return
	end
	local NONE = env.NONE or '---'
	local box = Tab:AddRightGroupbox('Weapon dye')
	local heldLabel = box:AddLabel('Held: ...', true)
	local drop = box:AddDropdown('DyeToolDye', {
		Text = 'Dye',
		Values = { NONE },
		AllowNull = true,
		Searchable = true,
		Tooltip = 'Dyes in your inventory. Applying uses up one.',
	})

	local labelToName = {}
	local function notify(msg)
		if Library and Library.Notify then
			Library:Notify(msg, 4)
		end
	end
	local function refreshHeld()
		local wn, dn = held()
		pcall(function()
			heldLabel:SetText(wn and ('Held: %s\nDye: %s'):format(wn, dn or 'none') or 'Held: no weapon')
		end)
	end
	local function refresh()
		refreshHeld()
		local list, counts = ownedDyes()
		local values = {}
		labelToName = {}
		for _, name in ipairs(list) do
			local label = ('%s (x%d)'):format(name, counts[name])
			labelToName[label] = name
			values[#values + 1] = label
		end
		if #values == 0 then
			values = { NONE }
		end
		local cur = drop.Value
		pcall(function()
			drop:SetValues(values)
		end)
		-- keep the same dye selected after the count changes
		local curName = cur and (labelToName[cur] or cur:match('^(.-) %(x%d+%)$'))
		for label, name in pairs(labelToName) do
			if name == curName then
				pcall(function()
					drop:SetValue(label)
				end)
			end
		end
	end

	box:AddButton('Apply to held weapon', function()
		local label = drop.Value
		local name = label and labelToName[label]
		if not name then
			notify('Pick a dye first')
			return
		end
		task.spawn(function()
			local _, msg = apply(name)
			notify(msg)
			refresh()
		end)
	end)
	box:AddButton('Remove dye from held weapon', function()
		task.spawn(function()
			local _, msg = remove()
			notify(msg)
			refresh()
		end)
	end)
	-- v2: remove the dye from any weapon you own, held or not
	local wDrop = box:AddDropdown('DyeToolWeapon', {
		Text = 'Dyed weapon',
		Values = { NONE },
		AllowNull = true,
		Searchable = true,
		Tooltip = 'Every weapon in your inventory that has a dye on it.',
	})
	local labelToItem = {}
	local function refreshWeapons()
		local values = {}
		labelToItem = {}
		for _, e in ipairs(dyedWeapons()) do
			labelToItem[e.label] = e.item
			values[#values + 1] = e.label
		end
		if #values == 0 then
			values = { NONE }
		end
		local cur = wDrop.Value
		pcall(function()
			wDrop:SetValues(values)
		end)
		if cur and not labelToItem[cur] then
			pcall(function()
				wDrop:SetValue(nil)
			end)
		end
	end
	box:AddButton('Remove dye from selected weapon', function()
		local item = wDrop.Value and labelToItem[wDrop.Value]
		if not item then
			notify('Pick a dyed weapon first')
			return
		end
		task.spawn(function()
			local _, msg = removeFrom(item)
			notify(msg)
			refresh()
		end)
	end)
	local baseRefresh = refresh
	refresh = function()
		baseRefresh()
		refreshWeapons()
	end
	box:AddButton('Refresh', function()
		refresh()
	end)

	-- v4: local dye preview (any of the 8 dyes, free, only you see it)
	local lDrop = box:AddDropdown('DyeToolLocalDye', {
		Text = 'Local dye (only you see)',
		Values = allDyes(),
		AllowNull = true,
		Searchable = true,
		Tooltip = 'Every dye in the game, owned or not. Shown on your held weapon on your screen only. Free: nothing is used up or sent to the server.',
	})
	box:AddButton('Show local dye', function()
		local name = lDrop.Value
		if not name or name == NONE then
			notify('Pick a local dye first')
			return
		end
		local _, msg = localApply(name)
		notify(msg)
	end)
	box:AddButton('Clear local dye', function()
		if SW.on and SW.localMode then
			switcherStop()
			pcall(function()
				Library.Toggles.DyeToolSwitcher:SetValue(false)
			end)
		end
		local _, msg = localClear()
		notify(msg)
	end)

	-- v3: dye switcher (uses up one dye per switch)
	local swToggle = box:AddToggle('DyeToolSwitcher', {
		Text = 'Dye switcher (uses dyes!)',
		Default = false,
		Tooltip = 'Switches your held weapon to the next dye you own every few seconds. Every switch USES UP one dye. Stops when you run out or put the weapon away. Always off after you join.',
	})
	swToggle:OnChanged(function(on)
		if on and G.SB2ConfigLoading then
			-- never start from a saved profile: it would eat dyes on join
			task.defer(function()
				pcall(function()
					swToggle:SetValue(false)
				end)
			end)
			return
		end
		if on then
			switcherStart(function(why)
				notify('Dye switcher stopped: ' .. tostring(why))
				pcall(function()
					swToggle:SetValue(false)
				end)
				refresh()
			end)
			notify(SW.localMode and 'Dye switcher on — free, only you see it' or 'Dye switcher on — each switch uses one dye')
		else
			switcherStop()
		end
	end)
	box:AddToggle('DyeToolSwitcherLocal', {
		Text = 'Switcher: free (local only)',
		Default = false,
		Tooltip = 'On: the switcher cycles all 8 dyes on your screen only and uses nothing up. Off: real dyes, one used per switch.',
	}):OnChanged(function(on)
		SW.localMode = on and true or false
	end)
	box:AddSlider('DyeToolSwitcherSeconds', {
		Text = 'Switch every (s)',
		Default = 3,
		Min = 0.05,
		Max = 30,
		Rounding = 2,
		Tooltip = 'Seconds between dye switches. Faster = dyes run out faster.',
	}):OnChanged(function(v)
		G.SB2DyeSwitcherSpeed(v)
	end)

	-- follow weapon swaps and dye changes
	task.spawn(function()
		local prof
		for _ = 1, 60 do
			prof = profile()
			if prof and prof:FindFirstChild('Equip') then
				break
			end
			task.wait(1)
		end
		if not prof then
			return
		end
		atStart = true
		baseRefresh()
		task.wait() -- two short jobs in two frames
		refreshWeapons()
		atStart = false
		local right = prof.Equip:FindFirstChild('Right')
		if right then
			-- v8: one listener only (reloads used to stack them), and swapping weapons only
			-- updates the Held line: your dye counts don't change when you equip.
			if G.SB2DyeToolEquipConn then
				pcall(function()
					G.SB2DyeToolEquipConn:Disconnect()
				end)
			end
			G.SB2DyeToolEquipConn = right.Changed:Connect(function()
				task.wait(0.2)
				refreshHeld()
			end)
		end
	end)
end
