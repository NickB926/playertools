-- InventoryLagFix: makes SB2's inventory menu open fast with huge inventories.
-- Client-side only. Nothing about your items changes; only how the menu reads and draws them.
--
-- What the game does on every open (13.6k items measured: ~0.8s freeze):
--   * GetInventoryData rebuilds data for EVERY item copy, re-reading database stats/icon/class
--     for each one, then sorts with GetAttribute calls inside the comparator.
--   * StackItems runs twice on the same list (cleanup + placement).
--   * Placement adds 3 buttons a frame and re-measures the whole grid after every single one.
-- What this does instead:
--   * Database-derived fields are computed once per item TYPE and reused (identical values:
--     the first copy of each type goes through the game's own GetItemData).
--   * Favorited is read once per row before sorting; same order as the game.
--   * The second StackItems call on the same list reuses the first result.
--   * Placement adds 40 buttons a frame and resizes the scroll area at most once a frame.
--   * v9: slots scrolled out of view are taken out of the grid (not just hidden), so the grid
--     only ever lays out ~80 buttons instead of ~1.8k; item rows are kept per item, so a
--     changed inventory only redoes the changed items plus a sort.
--   * v8: the full sorted item list is kept and only rebuilt when your inventory/equipment
--     actually changes; searches and filter tabs just narrow the kept list. Search boxes wait
--     until you stop typing (0.25s) instead of rebuilding on every letter.
--   * v15: the grouped list (22k items -> 1.8k stacks) is remembered, so opening with nothing changed does
--     no work; a few new or changed items are slotted into the kept order instead of sorting everything;
--     equipping only touches the items it concerns; and after joining the list is prepared a little at a
--     time in the background, new slots a few per frame.
-- Any error falls back to the game's original function. getgenv().SB2InvFixRestore() undoes it.

local BUILD = 'invlagfix-v24-huge'
local g = getgenv()

-- On/off switch (PlayerTools > Inventory > "Inventory lag fix"), saved for every account.
local SETTING = 'PlayerTools/invlagfix.json'
do
	local enabled = true
	if isfile and isfile(SETTING) then
		local ok, cfg = pcall(function()
			return game:GetService('HttpService'):JSONDecode(readfile(SETTING))
		end)
		if ok and type(cfg) == 'table' and cfg.enabled == false then
			enabled = false
		end
	end
	if not enabled then
		print('[InventoryLagFix] turned off in settings; not loading')
		return
	end
end

local RS = game:GetService('ReplicatedStorage')
local Players = game:GetService('Players')
local LP = Players.LocalPlayer
local UI = RS.CardinalClient.MainModule.Services.UI
local Inv = require(UI.Inventory)
local Theme = require(UI.Theme)
local DB = RS.Database.Items
local MY = RS.Profiles:WaitForChild(LP.Name, 30)
if not MY then
	warn('[InventoryLagFix] no profile')
	return
end

-- Keep the game's originals once, across reloads.
g.SB2InvFixOrig = g.SB2InvFixOrig
	or {
		GetItemData = Inv.GetItemData,
		GetInventoryData = Inv.GetInventoryData,
		StackItems = Inv.StackItems,
		IncrementInventoryPlacement = Inv.IncrementInventoryPlacement,
	}
local O = g.SB2InvFixOrig
O.CleanupInventory = O.CleanupInventory or Inv.CleanupInventory

-- Filled in by the virtual list further down: which slot buttons count as in a list even
-- while parked outside it, and how to forget one.
local VIRT = {
	inList = function(btn, frame)
		return btn.Parent == frame
	end,
	forget = function(btn) end,
	keep = function(btn, frame) -- take in a slot that is out of view without putting it in the list
		return false
	end,
	refresh = function() end,
}

-- v19: the trade window's own item list, kept short the same way (filled in further down)
local TV = { members = {}, order = {}, dirty = true, list = nil }
-- v20: and the item picker that Upgrade, Dismantle, "Wear as vanity" and "Apply aura" share
local PV = { members = {}, order = {}, dirty = true, list = nil }
local function shortList(frame)
	if frame ~= nil then
		return frame == TV.list and TV or frame == PV.list and PV or nil
	end
end
local function inList(btn, frame)
	local sl = shortList(frame)
	if sl then
		return sl.members[btn] == true
	end
	return VIRT.inList(btn, frame)
end
local function forget(btn)
	for _, sl in ipairs({ TV, PV }) do
		if sl.members[btn] then
			sl.members[btn] = nil
			sl.dirty = true
		end
	end
	VIRT.forget(btn)
end

local SCREENFUL = 48 -- slots put in the list straight away; the rest wait outside it until you scroll there

local typeCache = {} -- [itemName] = { itemref, classname, class, Type, icon, level, rarity, stats, basePriority }
g.SB2InvFixTypeCache = typeCache

-- The game's inventory reads its profile from GetInventoryData's upvalue 2 (shared with
-- isEquipped). PlayerTools' "view player inventory" repoints that upvalue on the game's
-- original, so read it from there every time instead of assuming our own profile.
local function baseProfile()
	local ok, p = pcall(debug.getupvalue, O.GetInventoryData, 2)
	if ok and typeof(p) == 'Instance' and p:FindFirstChild('Inventory') and p:FindFirstChild('Equip') then
		return p
	end
	return MY
end

local function equipSet(base)
	base = base or baseProfile()
	local s = {}
	for _, c in ipairs(base.Equip:GetChildren()) do
		s[c.Value] = true
	end
	return s
end

local function typeInfo(item)
	local name = item.Name
	local t = typeCache[name]
	if t then
		return t
	end
	local ref = DB:FindFirstChild(name)
	if not ref then
		return nil
	end
	local d = O.GetItemData(item) -- the game's own code, so every value matches
	local ty = d.Type
	t = {
		itemref = d.itemref,
		classname = d.classname,
		class = d.class,
		Type = ty,
		icon = d.icon,
		level = d.level,
		rarity = d.rarity,
		stats = d.stats,
		basePriority = ty == 'Weapon' and 1 or (ty == 'Clothing' and 2 or (ty == 'Accessory' and 3 or 4)),
	}
	typeCache[name] = t
	return t
end

local function fastItemData(item, eq, baseInv)
	local t = typeInfo(item)
	if not t then
		return O.GetItemData(item)
	end
	local isInt = item:IsA('IntValue')
	local upg = item:FindFirstChild('Upgrade')
	local cnt = item:FindFirstChild('Count')
	local skinV = item:FindFirstChild('Skin')
	local equipped = false
	local base = baseInv or baseProfile()
	if isInt and item.Parent == base.Inventory then
		eq = eq or equipSet(base)
		equipped = eq[item.Value] == true
	end
	local name = item.Name
	if upg then
		name = name .. ' +' .. tostring(upg.Value)
	end
	local d = {
		item = item,
		itemref = t.itemref,
		name = name,
		count = cnt and (cnt.Value or 1) or 1,
		stacked = cnt,
		equipped = equipped,
		classname = t.classname,
		class = t.class,
		Type = t.Type,
		icon = t.icon,
	}
	d.priority = equipped and 1 or t.basePriority
	d.level = t.level
	d.upgrade = upg and upg.Value or 0
	d.id = isInt and (item.Value or -1) or -1
	d.rarity = t.rarity
	d.stats = table.clone(t.stats)
	d.skin = skinV and DB:FindFirstChild(skinV.Value) or nil
	d.skinicon = ''
	d.price = (isInt or item:IsA('NumberValue')) and (item.Value or 0) or 0
	d.blessing = item:GetAttribute('BlessingID')
	d.blessingpot = item:GetAttribute('BlessingPotential')
	-- v12: dyes (same as the game). Without dyeid the item menu has no "Remove Dye"
	-- and the slot doesn't show the dye.
	d.dyeid = item:GetAttribute('Dye')
	if d.dyeid then
		pcall(function()
			local IDDB = require(game:GetService('ReplicatedStorage').Shared.Util.ItemID_Database)
			local dyeRef = IDDB.GetByID(d.dyeid)
			local ds = dyeRef and dyeRef:FindFirstChild('DyeSettings')
			if ds then
				local a = ds:GetAttributes()
				a.Name = dyeRef.Name
				d.dyesettings = a
			end
		end)
	end
	local skin = d.skin
	if skin then
		local ic = skin:FindFirstChild('Icon')
		if ic then
			d.skinicon = ic.Texture
		end
		if d.skinicon == '' then
			local pe = skin:FindFirstChildWhichIsA('ParticleEffect')
			if pe then
				d.skinicon = pe.Texture
			end
		end
	end
	return d
end

-- Same as the game's passesFilter.
local function passesFilter(p22, p23)
	if not p23 then
		return true
	end
	local itemref = p22.itemref
	if p23.includenames then
		for _, v in pairs(p23.includenames) do
			if p22.item.Name:lower() == v:lower() then
				return true
			end
		end
	end
	if p23.equipped ~= nil and p23.equipped ~= p22.equipped then
		return false
	end
	if p23.class then
		local any, hit = nil, nil
		for i, v in pairs(p23.class) do
			any = true
			if
				v
				and (
					p22.class == i
					or (
						itemref.Type.Value == i
						or i == 'Misc' and (itemref.Type.Value ~= 'Weapon' and itemref.Type.Value ~= 'Clothing')
					)
				)
			then
				hit = true
				break
			end
		end
		if any and not hit then
			return false
		end
	end
	if p23.name then
		local q = p23.name:lower()
		local parts = string.split(q:lower(), ' ')
		local cap = string.upper(string.sub(q, 1, 1)) .. string.sub(q, 2, #q)
		local cls = string.lower(p22.classname)
		local Skin = p22.item:FindFirstChild('Skin')
		local Special = p22.item:GetAttribute('Special')
		local Fav = p22.item:GetAttribute('Favorited')
		local Bless = p22.item:GetAttribute('BlessingID')
		if q == 'equippedauras' and (Skin and Skin.Value ~= '') then
			return true
		end
		if parts[1] and (parts[1] == 'level' and (parts[2] and (p22.level and p22.level == tonumber(parts[2])))) then
			return true
		end
		if Theme.rarityColors[cap] and p22.rarity == cap then
			return true
		end
		if q == 'favorites' and Fav then
			return true
		end
		if q == cls then
			return true
		end
		if Special and q == string.lower(Special) then
			return true
		end
		if q == 'blessed' and Bless then
			return true
		end
		if not string.find(p22.item.Name:lower(), p23.name) then
			return false
		end
	end
	return true
end

local rowCache = setmetatable({}, { __mode = 'k' }) -- [item] = row (your own inventory only)
local rowCacheAt = os.clock()
local function before(a, b) -- the game's order
	if a.equipped ~= b.equipped then
		return a.equipped
	end
	if a._fav ~= b._fav then
		return a._fav
	end
	if a.priority ~= b.priority then
		return a.priority < b.priority
	end
	if a.level ~= b.level then
		return a.level < b.level
	end
	return a.id > b.id
end
local function newRow(c, eq, base)
	local r = fastItemData(c, eq, base)
	r._fav = c:GetAttribute('Favorited') and true or false
	return r
end
-- Sort in pieces, so it can be spread over frames: breathe() is called between them.
local function sortRows(rows, breathe)
	if not breathe then
		table.sort(rows, before)
		return rows
	end
	local n, size = #rows, 1000
	for i = 1, n, size do
		local part = table.move(rows, i, math.min(i + size - 1, n), 1, {})
		table.sort(part, before)
		table.move(part, 1, #part, i, rows)
		breathe()
	end
	while size < n do
		local out, k, steps = table.create(n), 1, 0
		for i = 1, n, size * 2 do
			local x, xe = i, math.min(i + size - 1, n)
			local y, ye = i + size, math.min(i + size * 2 - 1, n)
			while x <= xe or y <= ye do
				if y > ye or (x <= xe and not before(rows[y], rows[x])) then
					out[k] = rows[x]
					x += 1
				else
					out[k] = rows[y]
					y += 1
				end
				k += 1
				steps += 1
				if steps % 1000 == 0 then
					breathe()
				end
			end
		end
		rows = out
		size *= 2
	end
	return rows
end
local function buildSorted(prof, base, useRowCache, breathe)
	local eq = equipSet(base)
	local rows = {}
	if useRowCache and not breathe and os.clock() - rowCacheAt > 600 then
		table.clear(rowCache) -- safety refresh every 10 min
		rowCacheAt = os.clock()
	end
	for i, c in ipairs(prof.Inventory:GetChildren()) do
		local r = useRowCache and rowCache[c]
		if not r then
			r = newRow(c, eq, base)
			if useRowCache then
				rowCache[c] = r
			end
		end
		rows[#rows + 1] = r
		if breathe and i % 50 == 0 then
			breathe()
		end
	end
	return sortRows(rows, breathe)
end

-- Kept list for YOUR inventory. Any change to it (items in/out, Count/Upgrade/Skin values,
-- attributes like Favorited/Locked/blessing) or to your equipment marks it stale.
local listVersion = 0
local cached = { ver = -1, rows = nil, at = 0 }
local shownList -- the list last handed to the game's own inventory page
local keptFor -- the list last handed to the trade window
local watchConns = {}
local touched, touchedN = {}, 0 -- items added, removed or changed since the kept list was made
local equipTouched = false
local function touch(item)
	if not touched[item] then
		touched[item] = true
		touchedN += 1
	end
	listVersion += 1
end
local function bumpAll() -- something was equipped or taken off
	equipTouched = true
	listVersion += 1
end
-- Per-item connections (Dec 16 leak fix): kept by item and disconnected when the item leaves
-- the inventory. Before, they piled up in watchConns forever (78k live after ~3h of farming).
local itemConns = {}
local function dropItem(item)
	local list = itemConns[item]
	if list then
		itemConns[item] = nil
		for _, c in ipairs(list) do
			pcall(function()
				c:Disconnect()
			end)
		end
	end
end
local function watchItem(item)
	dropItem(item)
	local list = {}
	itemConns[item] = list
	local function dirty()
		rowCache[item] = nil
		touch(item)
	end
	list[#list + 1] = item.AttributeChanged:Connect(dirty)
	list[#list + 1] = item.Changed:Connect(dirty)
	list[#list + 1] = item.ChildAdded:Connect(function(v)
		dirty()
		if v:IsA('ValueBase') and itemConns[item] == list then
			list[#list + 1] = v.Changed:Connect(dirty)
		end
	end)
	list[#list + 1] = item.ChildRemoved:Connect(dirty)
	for _, v in ipairs(item:GetChildren()) do
		if v:IsA('ValueBase') then
			list[#list + 1] = v.Changed:Connect(dirty)
		end
	end
end
local function startWatch()
	local inv = MY:FindFirstChild('Inventory')
	local eqf = MY:FindFirstChild('Equip')
	if not inv or not eqf then
		return false
	end
	for _, c in ipairs(inv:GetChildren()) do
		watchItem(c)
	end
	watchConns[#watchConns + 1] = inv.ChildAdded:Connect(function(c)
		touch(c)
		watchItem(c)
	end)
	watchConns[#watchConns + 1] = inv.ChildRemoved:Connect(function(c)
		dropItem(c)
		rowCache[c] = nil
		touch(c)
	end)
	for _, e in ipairs(eqf:GetChildren()) do
		if e:IsA('ValueBase') then
			watchConns[#watchConns + 1] = e.Changed:Connect(bumpAll)
		end
	end
	watchConns[#watchConns + 1] = eqf.ChildAdded:Connect(function(e)
		bumpAll()
		if e:IsA('ValueBase') then
			watchConns[#watchConns + 1] = e.Changed:Connect(bumpAll)
		end
	end)
	watchConns[#watchConns + 1] = eqf.ChildRemoved:Connect(bumpAll)
	return true
end
local watching = pcall(startWatch)
local function stopWatch()
	for _, c in ipairs(watchConns) do
		pcall(function()
			c:Disconnect()
		end)
	end
	table.clear(watchConns)
	for item in pairs(itemConns) do
		dropItem(item)
	end
	cached.rows = nil
	keptFor = nil
	shownList = nil
	table.clear(rowCache)
end
g.SB2InvFixCacheStats = function()
	return { version = listVersion, cachedVersion = cached.ver, rows = cached.rows and #cached.rows or 0, watching = watching, conns = #watchConns }
end

local BIG, countedAt = 20000, 0
local function tooOld() -- safety: everything again now and then, even if no change was seen
	return os.clock() - cached.at > (cached.rows and #cached.rows >= BIG and 3600 or 600)
end
-- put new rows in their place in a sorted list
local function slotIn(rows, new)
	if #new <= 50 then
		for _, r in ipairs(new) do
			local lo, hi = 1, #rows + 1
			while lo < hi do
				local mid = (lo + hi) // 2
				if before(r, rows[mid]) then
					hi = mid
				else
					lo = mid + 1
				end
			end
			table.insert(rows, lo, r)
		end
		return rows
	end
	table.sort(new, before)
	local out, j = table.create(#rows + #new), 1
	for _, r in ipairs(rows) do
		while new[j] and before(new[j], r) do
			out[#out + 1] = new[j]
			j += 1
		end
		out[#out + 1] = r
	end
	table.move(new, j, #new, #out + 1, out)
	return out
end

-- Bring the kept list up to date. Take the changed rows out and slot the new ones in; too many changes: all again.
local function refreshKept()
	local eq = equipSet(MY)
	if equipTouched then
		for item, r in pairs(rowCache) do
			local now = item.Parent == MY.Inventory and item:IsA('IntValue') and eq[item.Value] == true
			if now ~= r.equipped then
				rowCache[item] = nil
				if not touched[item] then
					touched[item] = true
					touchedN += 1
				end
			end
		end
	end
	local rows = cached.rows
	if rows and touchedN <= math.max(400, #rows / 4) and not tooOld() then
		local out = table.create(#rows)
		for _, r in ipairs(rows) do
			if not touched[r.item] then
				out[#out + 1] = r
			end
		end
		local new = {}
		for item in pairs(touched) do
			if item.Parent == MY.Inventory then
				local row = rowCache[item] or newRow(item, eq, MY)
				rowCache[item] = row
				new[#new + 1] = row
			end
		end
		out = slotIn(out, new)
		cached.rows = out
		-- counting a huge inventory takes a while by itself: not on every new item
		if #out < BIG or os.clock() - countedAt > 60 then
			countedAt = os.clock()
			if #out ~= #MY.Inventory:GetChildren() then -- missed something: do it properly
				cached.rows = nil
			end
		end
		if cached.rows and shownList and shownList.delta then -- what the open page still has to take in
			for item in pairs(touched) do
				shownList.delta[item] = true
			end
		end
	else
		cached.rows = nil
	end
	if not cached.rows then
		cached.rows = buildSorted(MY, MY, true)
		cached.at = os.clock()
		if shownList then
			shownList.delta = nil
		end
	end
	table.clear(touched)
	touchedN = 0
	equipTouched = false
	cached.ver = listVersion
end

-- What each list handed out was made from, so StackItems can tell "same as last time".
local madeFrom = setmetatable({}, { __mode = 'k' })
local function filterKey(f)
	if not f then
		return 'all'
	end
	local t = { 'n=' .. tostring(f.name), 'e=' .. tostring(f.equipped) }
	for _, k in ipairs({ 'class', 'includenames' }) do
		local part = {}
		for a, b in pairs(f[k] or {}) do
			if b then
				part[#part + 1] = tostring(a) .. '=' .. tostring(b)
			end
		end
		table.sort(part)
		t[#t + 1] = k .. ':' .. table.concat(part, ',')
	end
	return table.concat(t, '|')
end

-- May this item go in a trade? Same answer as the game's own check, remembered on the kept row (which is
-- dropped the moment anything on the item changes). The game asks this for every item on every trade change.
local Restrict
pcall(function()
	Restrict = require(RS.Shared.Util.ItemRestrictions)
end)
O.CanOfferTrading = O.CanOfferTrading or (Restrict and Restrict.CanOfferTrading)
local TradeMod
pcall(function()
	TradeMod = require(UI.Trade)
end)
local bypass = Restrict and type(Restrict.TradeBypassWhitelist) == 'table' and table.find(Restrict.TradeBypassWhitelist, LP.UserId) ~= nil
local tradeAt = 0
local function mayTrade(prof, item)
	local r = prof == MY and rowCache[item]
	if not r then
		return O.CanOfferTrading(prof, item)
	end
	if r._trade and os.clock() - tradeAt < 0.05 then -- the game asking again about the list we just gave it
		return true
	end
	if item.Parent ~= MY.Inventory then
		return nil
	end
	if r._trade == nil then
		local t = typeInfo(item)
		if bypass or not t or r.blessing ~= nil then
			r._trade = O.CanOfferTrading(prof, item) == true
		else
			if t.untradeable == nil then
				t.untradeable = t.itemref:FindFirstChild('Untradeable') ~= nil
			end
			r._trade = not (t.untradeable or r._fav or r.dyeid or item:GetAttribute('Locked') or item:FindFirstChild('Skin'))
		end
	end
	return r._trade or nil
end
if Restrict and O.CanOfferTrading then
	Restrict.CanOfferTrading = mayTrade
end

-- v20: the same for Dismantle and Upgrade, which asked it for every item each time you picked one.
O.CanOfferDismantle = O.CanOfferDismantle or (Restrict and Restrict.CanOfferDismantle)
O.CanOfferUpgrade = O.CanOfferUpgrade or (Restrict and Restrict.CanOfferUpgrade)
local function mayDismantle(prof, item)
	local r = prof == MY and item.Parent == MY.Inventory and rowCache[item]
	if not r then
		return O.CanOfferDismantle(prof, item)
	end
	if r._dis == nil then
		r._dis = O.CanOfferDismantle(prof, item) == true
	end
	return r._dis or nil
end
local function mayUpgrade(prof, item) -- depends only on what kind of item it is
	local t = prof == MY and item.Parent == MY.Inventory and typeInfo(item)
	if not t then
		return O.CanOfferUpgrade(prof, item)
	end
	if t.upgradable == nil then
		t.upgradable = O.CanOfferUpgrade(prof, item) == true
	end
	return t.upgradable or nil
end
if Restrict and O.CanOfferDismantle and O.CanOfferUpgrade then
	Restrict.CanOfferDismantle = mayDismantle
	Restrict.CanOfferUpgrade = mayUpgrade
end
local PickMod, ForgeMod
pcall(function()
	PickMod = require(UI.InventoryMenu)
end)
pcall(function()
	ForgeMod = require(UI.CrystalForge)
end)

-- v20: Dismantle rebuilt the whole list for every item you picked, and compared each of your items with each
-- picked one, so it got slower with every click. Now a click only changes the slot it was on.
local PICK = { sel = {} } -- how the list on screen was made: rows, key, which items were already picked
O.BuildInv = O.BuildInv or (PickMod and PickMod.BuildInv)
local function dismantling(f)
	return type(f) == 'function' and tostring(debug.info(f, 's')):sub(-21) == 'Services.UI.Dismantle'
end
local function picked() -- the game's own list of picked items, as a set
	local set, n = {}, 0
	for _, u in pairs(debug.getupvalues(PICK.fn)) do
		local mt = type(u) == 'table' and getmetatable(u)
		if type(mt) == 'table' and rawget(mt, '__call') and rawget(mt, '__newindex') then
			for i = 1, rawlen(u) do
				local d = rawget(u, i)
				set[d.item] = true
				n += 1
			end
			return set, n
		end
	end
	error('picked items not found')
end
local function filterPicked(rows)
	local set, out = picked(), {}
	PICK.sel = set
	for _, v in ipairs(rows) do
		if not set[v.item] and mayDismantle(MY, v.item) then
			out[#out + 1] = v
		end
	end
	return out
end
-- called for every full build of the picker, just before the game filters it
function PICK.building(key)
	PICK.rows, PICK.key, PICK.placed = nil, nil, false
	if dismantling(PickMod.filterItemData) then
		PICK.fn = PickMod.filterItemData
		if pcall(picked) then
			PickMod.filterItemData = filterPicked
			PICK.rows, PICK.key = cached.rows, key
		end
	end
end
local function oneSlot() -- true when the list on screen could be brought up to date without building it
	if not (PICK.rows and PICK.placed and PICK.rows == cached.rows and cached.ver == listVersion and PV.list and not PICK.edited()) then
		return false
	end
	if filterKey(PickMod.invFilter) ~= PICK.key then
		return false
	end
	local set = picked()
	local stacks, pure = PickMod.LastStack, PickMod.PureStack
	for item in pairs(PICK.sel) do
		if not set[item] then
			return false -- something was put back: build it properly
		end
	end
	local todo = {}
	for item in pairs(set) do
		if not PICK.sel[item] then
			local row = rowCache[item]
			local id = row and row._sid
			local at = id and stacks[id] and PV.members[stacks[id].BTN] and pure[id] and table.find(pure[id], item)
			if not at then
				return false
			end
			todo[#todo + 1] = { item, id }
		end
	end
	for _, t in ipairs(todo) do
		local item, id = t[1], t[2]
		local st, list = stacks[id], pure[id]
		table.remove(list, table.find(list, item))
		local nextRow = list[1] and rowCache[list[1]]
		if not nextRow then
			stacks[id], pure[id] = nil, nil
			forget(st.BTN)
			st.BTN.Parent = nil
			PV.queue()
		else
			if st.Data.item == item then -- the slot now stands for the next copy
				local d = st.Data
				table.clear(d)
				for k, v in pairs(nextRow) do
					d[k] = v
				end
				d.stats = table.clone(nextRow.stats)
				d.StackID = id
			end
			st.Count = #list
			st.BTN.Frame.Count.Text = #list > 1 and tostring(#list) or ''
		end
		PICK.sel[item] = true
	end
	return true
end
if PickMod and O.BuildInv then
	PickMod.BuildInv = function(...)
		if PICK.hold then -- many at once: one refresh when all are in
			return
		end
		if PICK.rows then
			local ok, done = pcall(oneSlot)
			if ok and done then
				g.SB2InvFixOneSlot = (g.SB2InvFixOneSlot or 0) + 1
				return
			elseif not ok then
				g.SB2InvFixPickError = done
			end
		end
		return O.BuildInv(...)
	end
end

-- "How many" in Dismantle (the box is in CraftLook.lua): one click adds or takes out that many of the same item.
local DisMod
pcall(function()
	DisMod = require(UI.Dismantle)
end)
local function many()
	local look = g.SB2CraftLook
	return type(look) == 'table' and look.on and type(look.takeAmount) == 'function' and look.takeAmount() or 1
end
local function pickedList() -- the game's list of picked items and the slots that show them, in the same order
	local list, slots
	for _, u in pairs(debug.getupvalues(O.DisRemove)) do
		if type(u) == 'table' and type(getmetatable(u)) == 'table' and rawget(getmetatable(u), '__call') then
			list = u
		end
	end
	for _, u in pairs(debug.getupvalues(rawget(getmetatable(list), '__call'))) do
		if type(u) == 'table' and typeof(rawget(u, 1)) == 'Instance' then
			slots = u
		end
	end
	return list, slots
end
local disWindow
pcall(function()
	disWindow = LP.PlayerGui.CardinalUI.PlayerUI.Dismantle
end)
O.SelectItems = O.SelectItems or (PickMod and PickMod.SelectItems)
if PickMod and DisMod and O.SelectItems then
	local env = getfenv(DisMod.Init)
	local fns = type(env.pointers) == 'table' and env.pointers.functions
	O.DisRemove = O.DisRemove or (fns and fns.Remove)
	PickMod.SelectItems = function(click, options)
		if not (dismantling(click) and O.DisRemove and disWindow) then
			return O.SelectItems(click, options)
		end
		return O.SelectItems(function(data, btn)
			if PICK.hold then -- still adding the last lot
				return
			end
			local n = many()
			local copies = n > 1 and PickMod.PureStack and PickMod.PureStack[data.StackID]
			if not copies then
				return click(data, btn)
			end
			copies = table.clone(copies)
			local list = pickedList()
			PICK.hold = true
			local ok, err = pcall(function()
				local start = os.clock()
				for i = 1, math.min(n, #copies) do
					click({ item = copies[i] }, btn)
					if os.clock() - start > 0.012 then
						task.wait()
						start = os.clock()
						if not disWindow.Visible or pickedList() ~= list then -- closed, or dismantled already
							break
						end
					end
				end
			end)
			PICK.hold = nil
			if not ok then
				g.SB2InvFixPickError = err
			end
			if disWindow.Visible then
				PickMod.BuildInv()
			end
		end, options)
	end
	if O.DisRemove then
		local function takeOut(e) -- the game only hides the slot and never deletes it, so they pile up
			local _, slot = pcall(function()
				local list, slots = pickedList()
				return slots[table.find(list, e)]
			end)
			O.DisRemove(e)
			if typeof(slot) == 'Instance' then
				slot.Visible = false
				task.defer(slot.Destroy, slot)
			end
		end
		fns.Remove = function(entry)
			local n = many()
			if n <= 1 or PICK.hold then
				return takeOut(entry)
			end
			local row = rowCache[entry.item]
			local id = row and row._sid
			local same = {}
			for _, e in ipairs((pickedList())) do
				local r = rowCache[e.item]
				if e ~= entry and id and r and r._sid == id then
					same[#same + 1] = e
				end
			end
			PICK.hold = true
			local ok, err = pcall(function()
				for i = #same, math.max(1, #same - n + 2), -1 do -- newest first; the clicked one goes last
					takeOut(same[i])
				end
				takeOut(entry)
			end)
			PICK.hold = nil
			if not ok then
				g.SB2InvFixPickError = err
			end
			PickMod.BuildInv()
		end
		PICK.fns = fns
		g.SB2InvFixMany = true
	end
end

-- v20: the forge counted every ingredient of every recipe from scratch (0.5 s) each time any item came or went,
-- and kept doing it after it was closed. Count once per change, and let go of the recipes when it closes.
O.ForgeCount = O.ForgeCount or (ForgeMod and ForgeMod.GetItemCount)
local forgeConn
if ForgeMod and O.ForgeCount and Restrict then
	local at, byName, counts = -1, {}, {}
	ForgeMod.GetItemCount = function(name)
		if not watching then
			return O.ForgeCount(name)
		end
		if at ~= listVersion then
			at = listVersion
			table.clear(byName)
			table.clear(counts)
			for _, c in ipairs(MY.Inventory:GetChildren()) do
				local n = c.Name
				local l = byName[n]
				if l then
					l[#l + 1] = c
				else
					byName[n] = { c }
				end
			end
		end
		local n = counts[name]
		if not n then
			local l = byName[name]
			local stack = l and l[1]:FindFirstChild('Count')
			if stack then
				n = stack.Value
			else
				n = 0
				for _, c in ipairs(l or {}) do
					n += Restrict.CanOfferCrafting(MY, c) and 1 or 0
				end
			end
			counts[name] = n
		end
		return n
	end
	pcall(function()
		local ui = LP.PlayerGui.CardinalUI.PlayerUI.CrystalForge
		local function closed()
			task.defer(function()
				if not ui.Visible and #ForgeMod.Updates > 0 then
					ForgeMod.CurrentSection = nil
					ForgeMod.Cleanup()
				end
			end)
		end
		forgeConn = ui:GetPropertyChangedSignal('Visible'):Connect(closed)
		closed()
	end)
end

-- One new item used to rebuild every row and stack of the open page (300,000 items: over a second). This takes the
-- list and the stacks it already shows and changes only what is different. nil = build it the normal way.
local last = {} -- the newest stacks (Inv.StackItems below)
local function patchShown(sorted, key, filter)
	local kept = shownList
	local set, was = kept.delta, kept.stacks
	if not (set and was) or PICK.edited() then
		return nil
	end
	local n = 0
	for _ in pairs(set) do
		n += 1
	end
	if n == 0 or n > 2000 then
		return nil
	end
	local new, hit = {}, {}
	for item in pairs(set) do
		local row = item.Parent == MY.Inventory and rowCache[item]
		if row and row.equipped then
			return nil
		end
		if row and passesFilter(row, filter) then
			local v = table.clone(row)
			local id = row._sid
			if not id then
				id = v.name
				for _, rule in ipairs(PICK.rules) do
					id = id .. (rule(v, {}) or '')
				end
				row._sid = id
			end
			v.StackID, v._sid = id, id
			hit[id] = true
			new[#new + 1] = v
		end
	end
	local out = table.create(#kept.out + #new)
	for _, v in ipairs(kept.out) do
		if not set[v.item] then
			out[#out + 1] = v
		elseif v.equipped or not v.StackID then
			return nil
		else
			hit[v.StackID] = true
		end
	end
	out = slotIn(out, new)
	-- the stacks these items were or are in get filled again; the others only get their new place
	local stacks, pure = was.out, was.pure
	for id in pairs(hit) do
		stacks[id], pure[id] = nil, nil
	end
	for i, v in ipairs(out) do
		local id = v.StackID
		local s = stacks[id]
		if not s then
			stacks[id] = { Count = v.count, Data = v, Index = i }
			pure[id] = { v.item }
		else
			s.Index = i
			if hit[id] then
				s.Count += 1
				local list = pure[id]
				list[#list + 1] = v.item
			end
		end
	end
	madeFrom[out] = { rows = sorted, key = key }
	shownList = { rows = sorted, key = key, out = out, stacks = was, delta = {} }
	last = { data = out, out = stacks, pure = pure, t = os.clock(), owner = was.owner, rows = sorted, key = key }
	g.SB2InvFixPatched = (g.SB2InvFixPatched or 0) + 1
	return out
end

local function fastInventoryData(filter, forPage, forTrade, forPick)
	local view = LP:GetAttribute('ViewingProfile')
	local base = baseProfile()
	local prof = view and RS.Profiles:FindFirstChild(view) or base
	if forPick then -- you pick from your own items, also while you are looking at someone else's inventory
		base, prof = MY, MY
	end
	local sorted
	if watching and prof == MY and base == MY then
		-- safety: all again at least every 10 min even if no change was seen
		if cached.rows == nil or cached.ver ~= listVersion or tooOld() then
			refreshKept()
		end
		sorted = cached.rows
	else
		sorted = buildSorted(prof, base, false) -- someone else's inventory: no keeping
	end
	-- the inventory page only reads its list: with nothing changed it can have the same one again
	local key = sorted == cached.rows and not forTrade and not forPick and filterKey(filter) or nil
	if forPage and key and shownList and shownList.rows == sorted and shownList.key == key and not LP:GetAttribute('ViewingProfile') then
		return shownList.out
	end
	if forPage and key and shownList and shownList.key == key and not LP:GetAttribute('ViewingProfile') then
		local ok, out = pcall(patchShown, sorted, key, filter)
		if ok and out then
			return out
		elseif not ok then
			g.SB2InvFixPatchError = out
			last = {} -- its stacks may be half changed
		end
	end
	-- trade window: while your inventory stays the same, the same rows again with their counts put back
	-- (the game lowers the counts of what is already in the offer)
	local tradeKey = (forTrade or forPick) and sorted == cached.rows and filterKey(filter) or nil
	if forPick then
		PICK.building(tradeKey)
		tradeKey = nil -- always its own copies: a slot's row is changed in place when one of its items is picked
	end
	local tradeKept = tradeKey and keptFor
	if tradeKept and tradeKept.rows == sorted and tradeKept.key == tradeKey then
		local counts = tradeKept.counts
		for i, r in ipairs(tradeKept.out) do
			if r.count ~= counts[i] then
				r.count = counts[i]
			end
		end
		tradeAt = os.clock()
		return table.clone(tradeKept.out)
	end
	-- Narrow + hand out copies (menus change row fields like count; the kept list stays clean).
	local out = {}
	for _, d in ipairs(sorted) do
		if passesFilter(d, filter) and (not forTrade or mayTrade(prof, d.item)) then
			out[#out + 1] = table.clone(d)
		end
	end
	if tradeKey then
		local counts = table.create(#out)
		for i, r in ipairs(out) do
			counts[i] = r.count
		end
		keptFor = { rows = sorted, key = tradeKey, out = out, counts = counts }
		out = table.clone(out)
		tradeAt = os.clock()
	end
	if key then
		madeFrom[out] = { rows = sorted, key = key }
		if forPage then
			shownList = { rows = sorted, key = key, out = out, delta = {} }
		end
	end
	return out
end

function Inv.GetItemData(item)
	local ok, d = pcall(fastItemData, item)
	if ok and d then
		return d
	end
	return O.GetItemData(item)
end

local function fastGet(filter)
	local src, name = debug.info(2, 'sn') -- who asks (not through pcall: that would count as a caller)
	local forPage = name == 'buildInventoryList' and tostring(src):sub(-11) == 'Services.UI'
	local forTrade = name == 'buildTradeInventory' and Restrict ~= nil
	local forPick = false
	if name == 'buildInventory' and tostring(src):sub(-13) == 'InventoryMenu' then
		forPick = true
	elseif not forPage and not forTrade then -- through PlayerTools' own filter
		local src3, name3 = debug.info(3, 'sn')
		forPick = name3 == 'buildInventory' and tostring(src3):sub(-13) == 'InventoryMenu'
	end
	local ok, rows = pcall(fastInventoryData, filter, forPage, forTrade, forPick)
	if ok and rows then
		return rows
	end
	warn('[InventoryLagFix] fallback: ' .. tostring(rows))
	return O.GetInventoryData(filter)
end
g.SB2InvFixGet = fastGet
-- PlayerTools treats SB2OrigGetInventoryData as the base it restores to / wraps (locked-only
-- filter), so make that our fast version. Don't replace its filter wrapper if it's installed;
-- the wrapper calls SB2OrigGetInventoryData, which is now us.
g.SB2OrigGetInventoryData = fastGet
if not g.SB2InvLockedOnlyHooked then
	Inv.GetInventoryData = fastGet
end

-- The game's own rules for which items share a slot (a list of small functions inside StackItems).
-- ItemEditor may sit on top of StackItems: go down to the game's one, and note its edits table.
local rules, editor
do
	local f = O.StackItems
	for _ = 1, 5 do
		local ok, ups = pcall(debug.getupvalues, f)
		if not ok then
			break
		end
		local below
		for _, u in pairs(ups) do
			if type(u) == 'table' and type(u[1]) == 'function' and #u >= 5 then
				rules = u
			elseif type(u) == 'table' and type(rawget(u, 'overrides')) == 'table' then
				editor = u
			elseif type(u) == 'function' then
				local okS, src = pcall(debug.info, u, 's')
				if okS and tostring(src):find('Services.UI.Inventory', 1, true) then
					below = u
				end
			end
		end
		if rules or not below then
			break
		end
		f = below
	end
end
local function edited()
	local e = editor or g.SB2ItemEditor
	return type(e) == 'table' and type(e.overrides) == 'table' and next(e.overrides) ~= nil
end
PICK.edited, PICK.rules = edited, rules or {}
-- Same result as the game's StackItems; the name an item stacks under is remembered per item.
local function fastStack(data)
	local out, pure, seen = {}, {}, {}
	for i, v in ipairs(data) do
		local kept = rowCache[v.item]
		local id = kept and not v.equipped and kept._sid
		if not id then
			id = v.name
			for _, rule in ipairs(rules) do
				id = id .. (rule(v, seen) or '')
			end
			if kept and not v.equipped then
				kept._sid = id
			end
		end
		v.StackID = id
		local s = out[id]
		if s then
			s.Count += 1
			s.Index = i
			local list = pure[id]
			list[#list + 1] = v.item
		else
			out[id] = { Count = v.count, Data = v, Index = i }
			pure[id] = { v.item }
		end
	end
	return out, pure
end
local function copyLists(pure) -- the game's bulk delete takes items out of these: always give it its own
	local c = {}
	for id, list in pairs(pure) do
		c[id] = table.clone(list)
	end
	return c
end

-- Cleanup and placement both stack the same list in the same frame, and most opens stack the same items as
-- the open before: do it once. (`last` is up at patchShown)
function Inv.StackItems(owner, data)
	local from = madeFrom[data]
	local same = last.out and (data == last.data and os.clock() - last.t < 1 or from ~= nil and owner == last.owner and from.rows == last.rows and from.key == last.key)
	if same and not (data ~= last.data and edited()) then
		owner.PureStack = copyLists(last.pure)
		last.data, last.t = data, os.clock()
		return last.out
	end
	local out, pure
	if (from or (owner ~= nil and (owner == TradeMod or owner == PickMod))) and rules and not edited() then
		local ok
		ok, out, pure = pcall(fastStack, data)
		if not ok then
			g.SB2InvFixStackError = out
			out = nil
		end
	end
	if not out then
		out = O.StackItems(owner, data)
		pure = owner.PureStack
	end
	last = { data = data, out = out, pure = pure, t = os.clock(), owner = owner, rows = from and from.rows, key = from and from.key }
	if from and shownList and shownList.out == data then
		shownList.stacks = rules and not edited() and last or nil
	end
	owner.PureStack = copyLists(pure)
	return out
end

-- The game's modules refuse to load ("Cannot require a non-RobloxScript module...") when a click
-- runs with executor permissions, so the item menu never opens. Drop to the game's own level first.
local function asGame()
	if type(setthreadidentity) == 'function' then
		pcall(setthreadidentity, 2)
	end
end

-- Same as the game's placement, but 40 per frame and one grid resize per frame.
function Inv.IncrementInventoryPlacement(u68, u69, u70, u71)
	Inv.ClearupActiveThread(u68)
	local total = #u69
	if not u68.LastStack then
		u68.LastStack = {}
	end
	local sl = shortList(u68.iFrame)
	if sl then
		u71 = sl.update -- the game would measure only the slots on screen
	end
	local pending = false
	local function resize()
		if pending then
			return
		end
		pending = true
		task.defer(function()
			pending = false
			pcall(u71)
		end)
	end
	-- slots inherit the permissions of the thread that builds them: note who asked if it was not the game
	local level = type(getthreadidentity) == 'function' and getthreadidentity() or nil
	if level and level > 2 then
		g.SB2InvFixRaised = { n = ((g.SB2InvFixRaised or {}).n or 0) + 1, level = level, trace = debug.traceback() }
	end
	u68.ActiveUpdateThread = task.defer(function()
		asGame()
		local stacks = Inv.StackItems(u68, u69)
		local order = {}
		for i, v in pairs(stacks) do
			order[#order + 1] = { i, v }
		end
		table.sort(order, function(a, b)
			return a[2].Index < b[2].Index
		end)
		local t0, shownAt = os.clock(), os.clock()
		for at, pair in ipairs(order) do
			local i, v = pair[1], pair[2]
			local cur = u68.LastStack[i]
			if not cur then
				local Data = v.Data
				local btn, after = u70(v.Index, Data)
				local fav = Data.item:GetAttribute('Favorited') ~= nil
				local locked = Data.item:GetAttribute('Locked') ~= nil
				btn:SetAttribute('Stack', i)
				btn.Frame.Favorited.Visible = locked or fav
				btn.Frame.Favorited.ImageTransparency = fav and 0 or 0.6
				btn.Frame.Lock.Visible = locked
				btn.Frame.Count.Text = v.Count > 1 and (v.Count or '') or ''
				-- its own record: the remembered list is shared between opens
				cur = { Data = Data, Count = v.Count, Index = v.Index, AfterParented = after, BTN = btn }
				u68.LastStack[i] = cur
			end
			cur.Index = v.Index
			local btn = cur.BTN
			local name = tostring(v.Index)
			if btn.Name ~= name then
				btn.Name = name
			end
			if btn.LayoutOrder ~= v.Index then
				if sl then
					sl.dirty = true
				end
				btn.LayoutOrder = v.Index
			end
			if sl then
				if not sl.members[btn] then
					sl.members[btn] = true
					sl.dirty = true
				end
				if at == SCREENFUL then
					sl.update()
				end
			elseif not VIRT.inList(btn, u68.iFrame) then
				if at <= SCREENFUL or cur.AfterParented or not VIRT.keep(btn, u68.iFrame) then
					btn.Parent = u68.iFrame
					if cur.AfterParented then
						cur.AfterParented()
					end
				end
			end
			-- the first screenful goes in over a few frames, the rest slower; the list only catches up now and then
			if os.clock() - t0 > (at > SCREENFUL and 0.004 or 0.012) then
				if os.clock() - shownAt > 0.5 then
					VIRT.refresh()
					resize()
					shownAt = os.clock()
				end
				task.wait()
				asGame()
				t0 = os.clock()
			end
		end
		VIRT.refresh()
		pcall(u71)
		if sl == PV then
			PICK.placed = true
		end
		-- The resize callback reads UIGridLayout.AbsoluteContentSize, which only updates after
		-- layout runs. Called right after parenting a batch it reads the old height, so the
		-- popup picker (Wear as vanity / Apply aura) got a too-short canvas and could not
		-- scroll. Run it again once layout has settled.
		local frame = u68.iFrame
		local thread = u68.ActiveUpdateThread
		for _, w in ipairs({ 0, 0.1, 0.4 }) do
			if w == 0 then
				task.wait()
			else
				task.wait(w)
			end
			if u68.ActiveUpdateThread ~= thread or not (frame and frame.Parent) then
				break
			end
			pcall(u71)
		end
	end)
end

-- Same as the game's cleanup, but a slot parked by the virtual list still counts as being in
-- its list (so it gets put away / destroyed correctly), and no console spam.
function Inv.CleanupInventory(u83, u84, u85)
	Inv.ClearupActiveThread(u83)
	u83.ActiveCleanupThread = task.spawn(function()
		local last = u83.LastStack or {}
		local new = Inv.StackItems(u83, u84)
		for i, v in pairs(last) do
			local nv = new[i]
			local changed = nil
			if nv then
				changed = (nv.Data.item ~= v.Data.item or nv.Count ~= v.Count) or nv.Data.skin ~= v.Data.skin
			end
			local putAway = false
			if inList(v.BTN, u83.iFrame) then
				putAway = u85 or not nv
			end
			if not v.Data.item.Parent or changed then
				forget(v.BTN)
				v.BTN:Destroy()
				u83.LastStack[i] = nil
			elseif putAway then
				local trade = shortList(u83.iFrame) ~= nil
				forget(v.BTN)
				if trade then
					v.BTN.Parent = nil -- LastStack holds on to it
				else
					v.BTN.Parent = UI.Inventory
				end
			end
		end
		local sl = shortList(u83.iFrame)
		if sl then
			sl.queue()
		end
	end)
end

-- FPS while the menu is open: every item slot gets the AnimatedRarities tag, which adds a
-- VisibilityTracker that listens to the scroll position, canvas size and its own screen
-- position. ~1.9k slots means ~1.9k trackers waking up every frame you scroll, while the list
-- fills in, and during the open animation, even with Animated Rarity Effects turned OFF in
-- settings (then the trackers do nothing useful). While that setting is off, strip both tags
-- from UI item slots; put them back the moment it is turned on.
local CS = game:GetService('CollectionService')
local SlotMod = require(UI.ItemSlot)
local PG = LP:WaitForChild('PlayerGui')
local animSetting = MY:FindFirstChild('Settings') and MY.Settings:FindFirstChild('AnimatedRarityEffects')
O.SetRarity = O.SetRarity or SlotMod.SetRarity
local stripped = setmetatable({}, { __mode = 'k' })

local function animOff()
	return animSetting ~= nil and animSetting.Value == false
end

local function strip(inst)
	if inst:IsDescendantOf(PG) and inst:HasTag('AnimatedRarities') then
		inst:RemoveTag('AnimatedRarities')
		inst:RemoveTag('VisibilityTracker')
		stripped[inst] = true
	end
end

function SlotMod.SetRarity(slot, ...)
	O.SetRarity(slot, ...)
	if animOff() then
		local f = slot:FindFirstChild('Frame') or slot
		pcall(strip, f)
	end
end

local function stripAll()
	local n = 0
	for _, inst in ipairs(CS:GetTagged('AnimatedRarities')) do
		if inst:IsDescendantOf(PG) then
			strip(inst)
			n += 1
		end
	end
	return n
end

local function restoreTags()
	for inst in pairs(stripped) do
		if inst.Parent and inst:GetAttribute('RarityString') then
			inst:AddTag('AnimatedRarities')
		end
	end
	table.clear(stripped)
end

if g.SB2InvFixAnimConn then
	pcall(function()
		g.SB2InvFixAnimConn:Disconnect()
	end)
end
if animSetting then
	g.SB2InvFixAnimConn = animSetting.Changed:Connect(function()
		if animOff() then
			stripAll()
		else
			restoreTags()
		end
	end)
end
-- Removing the tag doesn't always stop the tracker: its setup runs deferred, so if the tag is
-- removed before that, it still hooks the list's CanvasPosition/CanvasSize/Visible and every
-- ancestor with nothing left to clean it up (measured: 1,788 such hooks, 14 fps while scrolling).
-- Find trackers whose instance no longer carries the tag and Destroy them (the game's own
-- cleanup: disconnects everything, cancels its threads).
local function killOrphanTrackers()
	local list = PG:FindFirstChild('CardinalUI') and PG.CardinalUI:FindFirstChild('InventoryFrame', true)
	list = list and list:FindFirstChild('List', true)
	if not (list and getconnections and debug.getupvalues) then
		return 0
	end
	local killed = 0
	local done = {}
	for _, sigName in ipairs({ 'CanvasPosition', 'CanvasSize', 'Visible' }) do
		for _, c in ipairs(getconnections(list:GetPropertyChangedSignal(sigName))) do
			local f = c.Function
			if f then
				local okS, src = pcall(debug.info, f, 's')
				if okS and tostring(src):find('VisibilityTracker', 1, true) then
					local okU, ups = pcall(debug.getupvalues, f)
					if okU then
						for _, u in pairs(ups) do
							if type(u) == 'table' and rawget(u, 'Connections') and typeof(rawget(u, 'Instance')) == 'Instance' and not done[u] then
								done[u] = true
								local inst = u.Instance
								if not inst:HasTag('VisibilityTracker') then
									if pcall(function()
										u:Destroy()
									end) then
										killed += 1
									end
								end
							end
						end
					end
				end
			end
		end
	end
	return killed
end
g.SB2InvFixKillOrphans = killOrphanTrackers

local sweepQueued = false
local function queueSweep()
	if sweepQueued then
		return
	end
	sweepQueued = true
	task.delay(0.5, function()
		sweepQueued = false
		pcall(killOrphanTrackers)
	end)
end
local prevSetRarity = SlotMod.SetRarity
SlotMod.SetRarity = function(slot, ...)
	prevSetRarity(slot, ...)
	if animOff() then
		queueSweep()
	end
end

g.SB2InvFixStripped = animOff() and stripAll() or 0
g.SB2InvFixOrphansKilled = animOff() and killOrphanTrackers() or 0

-- Scroll FPS: wheel-scrolling a list with ~1.8k slot buttons ran at ~16 fps; with ~150 it ran at
-- ~59 fps (measured). So only the rows near the view stay Visible. Hidden buttons drop out of
-- the UIGridLayout, so a UIPadding pushes the visible block down to its real row, and the
-- canvas height is held at what the full grid would be. Same positions, same order.
local VIRT_ENABLED = true
local MARGIN_ROWS = 3 -- extra rows kept above and below the view

local virtConns = {}
local virtList = nil
local members = {} -- [btn] = true: buttons the game has in the list (parented or parked)
local parked = {} -- [btn] = true: taken out of the grid by us
local myOp = false
-- Slots the game thinks are in the list but that sit unparented (left by an older load).
local function adoptOrphans(List)
	local okU, UIt = pcall(require, UI)
	if not okU or type(UIt) ~= 'table' or rawget(UIt, 'iFrame') ~= List then
		return 0
	end
	local n = 0
	for _, v in pairs(rawget(UIt, 'LastStack') or {}) do
		local b = type(v) == 'table' and v.BTN
		if typeof(b) == 'Instance' and b.Parent == nil and not parked[b] then
			pcall(function()
				b.Parent = List
				n += 1
			end)
		end
	end
	return n
end
local function virtStop()
	for _, c in ipairs(virtConns) do
		pcall(function()
			c:Disconnect()
		end)
	end
	table.clear(virtConns)
	local List = virtList
	if List then
		myOp = true
		for b in pairs(parked) do
			if b.Parent == nil and members[b] then
				pcall(function()
					b.Parent = List
				end)
			end
		end
		myOp = false
		for b in pairs(members) do
			if b.Parent and not b.Visible then
				b.Visible = true
			end
		end
		local pad = List:FindFirstChild('SB2VirtPad')
		if pad then
			pad:Destroy()
		end
		local gl = List:FindFirstChildOfClass('UIGridLayout')
		if gl then
			List.CanvasSize = UDim2.fromOffset(0, gl.AbsoluteContentSize.Y + 15)
		end
	end
	table.clear(parked)
	table.clear(members)
	if List then
		pcall(adoptOrphans, List)
	end
	VIRT.inList = function(btn, frame)
		return btn.Parent == frame
	end
	VIRT.forget = function() end
	VIRT.keep = function()
		return false
	end
	VIRT.refresh = function() end
end

local function virtStart()
	local invFrame = PG:FindFirstChild('CardinalUI') and PG.CardinalUI:FindFirstChild('InventoryFrame', true)
	local List = invFrame and invFrame:FindFirstChild('List', true)
	local gl = List and List:FindFirstChildOfClass('UIGridLayout')
	if not (List and List:IsA('ScrollingFrame') and gl) then
		return false
	end
	if List:FindFirstChildOfClass('UIPadding') and not List:FindFirstChild('SB2VirtPad') then
		return false -- game added its own padding; do not fight it
	end
	virtList = List
	g.SB2InvFixAdopted = adoptOrphans(List)
	local pad = List:FindFirstChild('SB2VirtPad') or Instance.new('UIPadding')
	pad.Name = 'SB2VirtPad'
	pad.PaddingTop = UDim.new(0, 0)
	pad.Parent = List

	local order = {}
	local dirty = true
	local shown0, shown1 = 1, 0
	local wantCanvas = nil
	local settingCanvas = false
	local hooked = setmetatable({}, { __mode = 'k' })

	local function addMember(b)
		if members[b] then
			return
		end
		members[b] = true
		if b.Visible == false then
			b.Visible = true
		end
		if not hooked[b] then
			hooked[b] = true
			table.insert(virtConns, b:GetPropertyChangedSignal('LayoutOrder'):Connect(function()
				dirty = true
			end))
			table.insert(virtConns, b.Destroying:Connect(function()
				members[b] = nil
				parked[b] = nil
				dirty = true
			end))
		end
		dirty = true
	end
	for _, b in ipairs(List:GetChildren()) do
		if b:IsA('GuiButton') then
			addMember(b)
		end
	end

	VIRT.inList = function(btn, frame)
		if frame == List then
			return btn.Parent == List or (parked[btn] == true and members[btn] == true)
		end
		return btn.Parent == frame
	end
	VIRT.forget = function(btn)
		if members[btn] then
			members[btn] = nil
			parked[btn] = nil
			dirty = true
		end
	end

	local function geom()
		local cell = gl.CellSize.Y.Offset
		local padY = gl.CellPadding.Y.Offset
		local padX = gl.CellPadding.X.Offset
		local rowH = cell + padY
		local sc = (gl.CellSize.X.Offset > 0) and (gl.AbsoluteCellSize.X / gl.CellSize.X.Offset) or 1
		if sc <= 0 then
			sc = 1
		end
		local win = List.AbsoluteWindowSize
		local cols = math.max(1, math.floor((win.X / sc + padX) / (gl.CellSize.X.Offset + padX)))
		if gl.FillDirectionMaxCells > 0 then
			cols = math.min(cols, gl.FillDirectionMaxCells)
		end
		return cols, rowH, padY, win.Y / sc
	end

	local function setCanvas(h)
		wantCanvas = UDim2.fromOffset(0, h)
		if List.CanvasSize ~= wantCanvas then
			settingCanvas = true
			List.CanvasSize = wantCanvas
			settingCanvas = false
		end
	end

	local function rebuildOrder()
		table.clear(order)
		for b in pairs(members) do
			order[#order + 1] = b
		end
		table.sort(order, function(a, b)
			if a.LayoutOrder ~= b.LayoutOrder then
				return a.LayoutOrder < b.LayoutOrder
			end
			return a.Name < b.Name
		end)
		dirty = false
	end

	local function update()
		if not List.Parent then
			return
		end
		local full = dirty
		if dirty then
			rebuildOrder()
		end
		local n = #order
		local cols, rowH, padY, viewH = geom()
		local rows = math.ceil(n / cols)
		setCanvas(math.max(0, rows * rowH - padY) + 15)
		local y = List.CanvasPosition.Y
		local r0 = math.max(0, math.floor(y / rowH) - MARGIN_ROWS)
		local r1 = math.floor((y + viewH) / rowH) + MARGIN_ROWS
		local i0 = r0 * cols + 1
		local i1 = math.min(n, (r1 + 1) * cols)
		if full or i0 ~= shown0 or i1 ~= shown1 then
			myOp = true
			for i, b in ipairs(order) do
				local want = i >= i0 and i <= i1
				if want then
					if parked[b] then
						parked[b] = nil
						b.Parent = List
					end
					if not b.Visible then
						b.Visible = true
					end
				elseif not parked[b] and b.Parent == List then
					parked[b] = true
					b.Parent = nil
				end
			end
			myOp = false
			shown0, shown1 = i0, i1
		end
		local top = UDim.new(0, r0 * rowH)
		if pad.PaddingTop ~= top then
			pad.PaddingTop = top
		end
	end

	local function safeUpdate()
		local ok, e = pcall(update)
		myOp = false
		if not ok then
			warn('[InventoryLagFix] virtual list error, turning it off: ' .. tostring(e))
			virtStop()
		end
	end
	local queued = false
	local function queue()
		if queued then
			return
		end
		queued = true
		task.defer(function()
			queued = false
			safeUpdate()
		end)
	end

	VIRT.keep = function(btn, frame)
		if frame ~= List then
			return false
		end
		addMember(btn)
		parked[btn] = true
		return true
	end
	VIRT.refresh = queue

	-- last position seen while the canvas was at our full virtual height (see CanvasSize below)
	local goodY = List.CanvasPosition.Y
	table.insert(virtConns, List:GetPropertyChangedSignal('CanvasPosition'):Connect(function()
		if wantCanvas and List.CanvasSize == wantCanvas then
			goodY = List.CanvasPosition.Y
		end
		safeUpdate()
	end))
	table.insert(virtConns, List:GetPropertyChangedSignal('AbsoluteWindowSize'):Connect(function()
		dirty = true
		queue()
	end))
	-- (these signals can arrive late, after our own parking already moved the button again)
	table.insert(virtConns, List.ChildAdded:Connect(function(b)
		if myOp or not b:IsA('GuiButton') or b.Parent ~= List then
			return
		end
		parked[b] = nil
		addMember(b)
		queue()
	end))
	table.insert(virtConns, List.ChildRemoved:Connect(function(b)
		if myOp or parked[b] or b.Parent == List then
			return
		end
		if members[b] then
			members[b] = nil
			parked[b] = nil
			dirty = true
			queue()
		end
	end))
	table.insert(virtConns, List:GetPropertyChangedSignal('CanvasSize'):Connect(function()
		if not settingCanvas and wantCanvas and List.CanvasSize ~= wantCanvas then
			-- The game's own resize pass (runs 3x while the inventory opens) sets the canvas to
			-- just the parked buttons' height, which clamps the scroll up and makes it jitter.
			-- Put our full height back in the same frame and undo the clamp.
			local y = goodY
			settingCanvas = true
			List.CanvasSize = wantCanvas
			settingCanvas = false
			if math.abs(List.CanvasPosition.Y - y) > 1 then
				List.CanvasPosition = Vector2.new(List.CanvasPosition.X, y)
			end
			queue()
		end
	end))
	table.insert(virtConns, pad.AncestryChanged:Connect(function()
		if not pad:IsDescendantOf(List) then
			virtStop()
		end
	end))
	g.SB2InvFixVirtStats = function()
		local m, pk = 0, 0
		for _ in pairs(members) do
			m += 1
		end
		for _ in pairs(parked) do
			pk += 1
		end
		return { members = m, parked = pk, order = #order, inGrid = #List:GetChildren() - 2, s0 = shown0, s1 = shown1 }
	end
	dirty = true
	queue()
	return true
end

-- The trade window: every one of its slots (1,271 here, 44,000 pieces) sat in the grid, 21 fps. Same idea as
-- above, simpler: slots only ever come and go through our own placement and cleanup.
local function listStop(TV)
	local tradeConns, tradeOff = TV.conns or {}, TV.off or {}
	for _, c in ipairs(tradeConns) do
		c:Disconnect()
	end
	table.clear(tradeConns)
	for _, c in ipairs(tradeOff) do
		pcall(function()
			c:Enable()
		end)
	end
	table.clear(tradeOff)
	local list = TV.list
	TV.list = nil
	if list then
		list.Position = TV.home
		for b in pairs(TV.members) do
			pcall(function()
				b.Parent = list
			end)
		end
	end
	table.clear(TV.members)
	table.clear(TV.order)
end
local function listStart(TV, scroll, owner, stats)
	local tradeConns, tradeOff = {}, {}
	TV.conns, TV.off, TV.dirty = tradeConns, tradeOff, true
	local list = scroll.List
	TV.home = list.Position
	local gap = TV.home.Y.Offset
	local gl = list.UIGridLayout
	-- the game sizes the scroll area from what is in the grid; with only the rows on screen in it, we do that
	for _, c in ipairs(getconnections(gl:GetPropertyChangedSignal('AbsoluteContentSize'))) do
		local f = c.Function
		if f and tostring(debug.info(f, 's')):sub(-#owner) == owner then
			c:Disable()
			tradeOff[#tradeOff + 1] = c
		end
	end
	-- Rows r0..r1 are in the list. What is on screen goes in at once; the two rows beyond it on each side come
	-- one per frame (a row of new slots costs the game 3-5 ms), and only rows that change are touched.
	local busy, r0, r1, colsWas, stepping = false, 0, -1, 0, false
	local function putRow(r, cols, parent)
		for i = r * cols + 1, math.min(#TV.order, (r + 1) * cols) do
			local b = TV.order[i]
			if b.Parent ~= parent then
				b.Parent = parent
			end
		end
	end
	function TV.update()
		if busy or TV.list ~= list or not list.Parent then
			return
		end
		busy = true
		local ok, err = pcall(function()
			local full = TV.dirty
			if full then
				TV.dirty = false
				table.clear(TV.order)
				for b in pairs(TV.members) do
					TV.order[#TV.order + 1] = b
				end
				table.sort(TV.order, function(a, b)
					return a.LayoutOrder < b.LayoutOrder
				end)
			end
			local size = list.AbsoluteSize
			local cell, pad = gl.CellSize, gl.CellPadding
			local w, h = size.X * cell.X.Scale + cell.X.Offset, size.Y * cell.Y.Scale + cell.Y.Offset
			local pw, ph = size.X * pad.X.Scale + pad.X.Offset, size.Y * pad.Y.Scale + pad.Y.Offset
			local rowH = h + ph
			if w < 2 or rowH < 2 then
				return
			end
			local cols = math.max(1, math.floor((size.X + pw + 0.5) / (w + pw)))
			local n = #TV.order
			local canvas = UDim2.fromOffset(0, math.ceil(math.ceil(n / cols) * rowH) + 25)
			if scroll.CanvasSize ~= canvas then
				scroll.CanvasSize = canvas
			end
			local y, lastRow = scroll.CanvasPosition.Y, math.ceil(n / cols) - 1
			local see0 = math.clamp(math.floor((y - gap) / rowH), 0, math.max(0, lastRow))
			local see1 = math.min(lastRow, math.floor((y + scroll.AbsoluteWindowSize.Y) / rowH))
			local want0, want1 = math.max(0, see0 - 2), math.min(lastRow, see1 + 2)
			local was0 = r0
			if full or cols ~= colsWas or r1 < see0 - 1 or r0 > see1 + 1 then -- new list, or a jump past everything
				if full or cols ~= colsWas then
					if r0 > see0 or r1 < see1 then
						r0, r1 = see0, see1
					end
					r0, r1 = math.max(r0, want0), math.min(r1, want1)
				else
					r0, r1 = see0, see1
				end
				colsWas = cols
				local a, z = r0 * cols + 1, math.min(n, (r1 + 1) * cols)
				for i, b in ipairs(TV.order) do
					local want = i >= a and i <= z and list or nil
					if b.Parent ~= want then
						b.Parent = want
					end
				end
				was0 = nil
			else
				local added = false
				while r1 < see1 do
					r1 += 1
					putRow(r1, cols, list)
					added = true
				end
				while r0 > see0 do
					r0 -= 1
					putRow(r0, cols, list)
					added = true
				end
				if not added then
					if r1 < want1 then
						r1 += 1
						putRow(r1, cols, list)
					elseif r0 > want0 then
						r0 -= 1
						putRow(r0, cols, list)
					elseif r0 < want0 - 1 then
						putRow(r0, cols, nil)
						r0 += 1
					elseif r1 > want1 + 1 then
						putRow(r1, cols, nil)
						r1 -= 1
					end
				end
			end
			if r0 ~= was0 then
				list.Position = TV.home + UDim2.fromOffset(0, math.floor(r0 * rowH + 0.5))
			end
			if not stepping and (r1 < want1 or r0 > want0 or r0 < want0 - 1 or r1 > want1 + 1) then
				stepping = true
				task.delay(0, function() -- next frame
					stepping = false
					TV.update()
				end)
			end
		end)
		busy = false
		if not ok then
			warn('[InventoryLagFix] ' .. owner .. ' list error, turning that part off: ' .. tostring(err))
			listStop(TV)
		end
	end
	local queued = false
	function TV.queue()
		if not queued then
			queued = true
			task.defer(function()
				queued = false
				TV.update()
			end)
		end
	end
	local function again()
		TV.dirty = true
		TV.queue()
	end
	for _, b in ipairs(list:GetChildren()) do
		if b:IsA('GuiButton') then
			TV.members[b] = true
		end
	end
	TV.list = list
	-- After a join the game may still be filling this list itself (it began before we took over its
	-- placement). Those slots were never counted: scroll area 0 high, all 1,265 of them drawn at once.
	-- We only ever put known slots in the list, so an unknown one is the game's: take it in.
	tradeConns[#tradeConns + 1] = list.ChildAdded:Connect(function(b)
		if b:IsA('GuiButton') and not TV.members[b] then
			TV.members[b] = true
			again()
		end
	end)
	-- and its last step sets the scroll area from the few rows that are on screen
	tradeConns[#tradeConns + 1] = scroll:GetPropertyChangedSignal('CanvasSize'):Connect(function()
		if not busy then
			TV.queue()
		end
	end)
	tradeConns[#tradeConns + 1] = scroll:GetPropertyChangedSignal('CanvasPosition'):Connect(TV.update)
	tradeConns[#tradeConns + 1] = scroll:GetPropertyChangedSignal('AbsoluteWindowSize'):Connect(again)
	tradeConns[#tradeConns + 1] = gl:GetPropertyChangedSignal('CellSize'):Connect(again)
	tradeConns[#tradeConns + 1] = gl:GetPropertyChangedSignal('CellPadding'):Connect(again)
	again()
	g[stats] = function()
		local shown = 0
		for _, b in ipairs(list:GetChildren()) do
			shown += b:IsA('GuiButton') and 1 or 0
		end
		return { slots = #TV.order, shown = shown }
	end
end
local function tradeStop()
	listStop(TV)
	listStop(PV)
end
if g.SB2InvFixTradeStop then
	pcall(g.SB2InvFixTradeStop)
end
g.SB2InvFixTradeStop = tradeStop
do
	local ui = PG.CardinalUI.PlayerUI
	local ok, err = pcall(function()
		listStart(TV, ui.Trade.TradeInventory.TabFrames.InventoryFrame.Inventory, 'Services.UI.Trade', 'SB2InvFixTradeStats')
	end)
	g.SB2InvFixTrade = ok or tostring(err)
	if not ok then
		listStop(TV)
	end
	ok, err = pcall(function()
		assert(PickMod and rules, 'no picker')
		listStart(PV, ui.Inventory.TabFrames.InventoryFrame.Inventory, 'Services.UI.InventoryMenu', 'SB2InvFixPickStats')
	end)
	g.SB2InvFixPick = ok or tostring(err)
	if not ok then
		listStop(PV)
	end
end

if g.SB2InvFixUncull then
	pcall(g.SB2InvFixUncull)
	g.SB2InvFixUncull = nil
end
if g.SB2InvFixVirtStop then
	pcall(g.SB2InvFixVirtStop)
end
g.SB2InvFixVirtStop = virtStop
g.SB2InvFixCull = false
g.SB2InvFixVirt = VIRT_ENABLED and virtStart() or false
local function uncullAll()
	virtStop()
end


-- Watchdog: other scripts (PlayerTools reload) can put the game's originals back, and new
-- slots can pick the trackers up again. Re-apply every few seconds; cheap when nothing changed.
local watchGen = (g.SB2InvFixWatchGen or 0) + 1
g.SB2InvFixWatchGen = watchGen
task.spawn(function()
	while g.SB2InvFixWatchGen == watchGen do
		task.wait(3)
		if g.SB2InvFixWatchGen ~= watchGen then
			break
		end
		pcall(function()
			if g.SB2OrigGetInventoryData == O.GetInventoryData or g.SB2OrigGetInventoryData == nil then
				g.SB2OrigGetInventoryData = fastGet
			end
			if Inv.GetInventoryData == O.GetInventoryData then
				Inv.GetInventoryData = fastGet
			end
			if Inv.StackItems == O.StackItems or Inv.IncrementInventoryPlacement == O.IncrementInventoryPlacement or SlotMod.SetRarity == O.SetRarity then
				warn('[InventoryLagFix] other hooks were reset; reload the fix from the toggle')
			end
			if animOff() then
				local n = 0
				for _, inst in ipairs(CS:GetTagged('AnimatedRarities')) do
					if inst:IsDescendantOf(PG) then
						n += 1
						break
					end
				end
				if n > 0 then
					stripAll()
				end
				killOrphanTrackers()
			end
		end)
	end
end)

-- Search boxes: the game rebuilds the whole list on every letter. Wait until typing pauses.
local DEBOUNCE = 0.25
-- The wait happens INSIDE the game's own search handler (hooked in place), so the list is still
-- built from the game's thread. (Calling the handler from our own connection made every slot it
-- created unclickable: their click handlers then ran in our context and could not require game
-- modules.)
local hookedFns = {} -- [fn] = old
local function debounceBox(box)
	if not box:IsA('TextBox') or box.Name ~= 'SearchBox' then
		return
	end
	if not (box.Parent and box.Parent.Name == 'SearchFrame') then
		return
	end
	if type(hookfunction) ~= 'function' then
		return
	end
	pcall(function()
		for _, sig in ipairs({ box.Changed, box:GetPropertyChangedSignal('Text') }) do
			for _, c in ipairs(getconnections(sig)) do
				local f = c.Function
				if f and not hookedFns[f] and not (iscclosure and iscclosure(f)) then
					local okS, src = pcall(debug.info, f, 's')
					if okS and tostring(src):find('CardinalClient', 1, true) then
						local seq = 0
						local old
						old = hookfunction(f, function(...)
							local prop = ...
							if prop ~= nil and prop ~= 'Text' then
								return old(...)
							end
							seq += 1
							local my = seq
							task.wait(DEBOUNCE)
							if my ~= seq then
								return
							end
							return old(...)
						end)
						hookedFns[f] = old
					end
				end
			end
		end
	end)
end
local function undebounceAll()
	for f, old in pairs(hookedFns) do
		local ok = type(restorefunction) == 'function' and pcall(restorefunction, f)
		if not ok then
			pcall(hookfunction, f, old)
		end
	end
	table.clear(hookedFns)
end
-- undo the old (v8/v9) connection-based debounce if it is still active from an earlier load
if type(g.SB2InvFixUndoOldDebounce) == 'function' then
	pcall(g.SB2InvFixUndoOldDebounce)
end
if type(getconnections) == 'function' then
	for _, d in ipairs(PG:GetDescendants()) do
		if d.Name == 'SearchBox' then
			debounceBox(d)
		end
	end
	g.SB2InvFixSearchConn = PG.DescendantAdded:Connect(function(d)
		if d.Name == 'SearchBox' then
			task.defer(debounceBox, d)
		end
	end)
end

g.SB2InvFixRestore = function()
	stopWatch()
	undebounceAll()
	if g.SB2InvFixSearchConn then
		g.SB2InvFixSearchConn:Disconnect()
		g.SB2InvFixSearchConn = nil
	end
	g.SB2InvFixWatchGen = (g.SB2InvFixWatchGen or 0) + 1
	uncullAll()
	tradeStop()
	if forgeConn then
		forgeConn:Disconnect()
		forgeConn = nil
	end
	if g.SB2OrigGetInventoryData == fastGet then
		g.SB2OrigGetInventoryData = O.GetInventoryData
	end
	for k, f in pairs(O) do
		if k == 'SetRarity' then
			SlotMod.SetRarity = f
		elseif k == 'CanOfferTrading' or k == 'CanOfferDismantle' or k == 'CanOfferUpgrade' then
			Restrict[k] = f
		elseif k == 'BuildInv' then
			if PickMod then
				PickMod.BuildInv = f
			end
		elseif k == 'SelectItems' then
			if PickMod then
				PickMod.SelectItems = f
			end
		elseif k == 'DisRemove' then
			if PICK.fns then
				PICK.fns.Remove = f
			end
			g.SB2InvFixMany = nil
		elseif k == 'ForgeCount' then
			if ForgeMod then
				ForgeMod.GetItemCount = f
			end
		elseif k == 'GetInventoryData' then
			if Inv.GetInventoryData == fastGet then
				Inv.GetInventoryData = f
			end
		else
			Inv[k] = f
		end
	end
	if g.SB2InvFixAnimConn then
		g.SB2InvFixAnimConn:Disconnect()
		g.SB2InvFixAnimConn = nil
	end
	restoreTags()
	g.SB2InvFixLoaded = nil
	print('[InventoryLagFix] restored game originals')
end

-- After joining: get the list ready a little at a time (2 ms a frame), so the first open is quick too.
task.spawn(function()
	local mine = watchGen
	local t0 = os.clock()
	local function breathe()
		if os.clock() - t0 > 0.002 then
			task.wait()
			t0 = os.clock()
			if g.SB2InvFixWatchGen ~= mine then
				error('stopped', 0)
			end
		end
	end
	local ok, err = pcall(function()
		if not watching or baseProfile() ~= MY then
			return
		end
		local ver = listVersion
		local rows = buildSorted(MY, MY, true, breathe)
		if cached.rows == nil then
			-- anything that changed meanwhile is in "touched" and gets slotted in on the first open
			cached.rows, cached.at, cached.ver = rows, os.clock(), ver
			if rules then
				local seen = {}
				for i, r in ipairs(rows) do
					if not r.equipped and not r._sid and rowCache[r.item] == r then
						local id = r.name
						for _, rule in ipairs(rules) do
							id = id .. (rule(r, seen) or '')
						end
						r._sid = id
					end
					if rowCache[r.item] == r and Restrict then
						mayTrade(MY, r.item)
						if O.CanOfferDismantle then
							mayDismantle(MY, r.item)
						end
					end
					if i % 50 == 0 then
						breathe()
					end
				end
			end
		end
	end)
	g.SB2InvFixReady = ok and os.clock() or err
end)

g.SB2InvFixLoaded = BUILD
print('[InventoryLagFix] ' .. BUILD .. ' active')
