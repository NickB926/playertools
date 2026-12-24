--!nocheck
--!nolint
--[[
	ItemEditor.lua — PlayerTools module. Purely visual item editing for YOUR inventory screen.

	Wraps the game's UI.Inventory.GetItemData (what the inventory uses to draw each item) and
	swaps in your own display name, rarity, level and stat values for chosen items. Nothing is
	sent to the server and real stats are unchanged; only what your inventory shows.

	Edits are per item copy (its unique id) and saved in PlayerTools/item_overrides.json.

	getgenv().SB2ItemEditor = {
		start(), stop(),
		set(id, override), get(id), clear(id), clearAll(),
		list(query, limit) -> { {label=, id=, name=}, ... },
		current(id) -> { name, rarity, level, stats = { {label, value}, ... } }  (game's own values)
	}
	override = { name = 'text', rarity = 'Tribute', level = 500, amount = 999,
	             stats = { Damage = '999,999', Crit = '100%', ['Health Regeneration'] = '5%' } }
]]

local BUILD = 'itemeditor-v12'
local g = getgenv()
if type(g.SB2ItemEditor) == 'table' and type(g.SB2ItemEditor.stop) == 'function' then
	pcall(g.SB2ItemEditor.stop)
end

local Players = game:GetService('Players')
local RS = game:GetService('ReplicatedStorage')
local HS = game:GetService('HttpService')
local LocalPlayer = Players.LocalPlayer
local FILE = 'PlayerTools/item_overrides.json'

local S = { on = false, inv = nil, orig = nil, overrides = {}, ver = {} }

local function load()
	S.overrides = {}
	pcall(function()
		if isfile(FILE) then
			local d = HS:JSONDecode(readfile(FILE))
			if type(d) == 'table' then
				S.overrides = d
			end
		end
	end)
end

local function save()
	pcall(function()
		writefile(FILE, HS:JSONEncode(S.overrides))
	end)
end

local function key(id)
	return tostring(id)
end

local function inventoryFolder()
	local profiles = RS:FindFirstChild('Profiles')
	local prof = profiles and profiles:FindFirstChild(LocalPlayer.Name)
	return prof and prof:FindFirstChild('Inventory')
end

local function inventoryModule()
	local ok, m = pcall(function()
		return require(RS.CardinalClient.MainModule.Services.UI.Inventory)
	end)
	if ok and type(m) == 'table' and type(m.GetItemData) == 'function' then
		return m
	end
	return nil
end

-- Percent stats (regens, crit, lifesteal, speed) get their % added if you typed a bare number.
local function formatStat(label, value)
	if type(value) ~= 'string' or value == '' then
		return value
	end
	local l = string.lower(tostring(label))
	local pct = string.find(l, 'regen', 1, true) or l == 'crit' or string.find(l, 'lifesteal', 1, true)
		or string.find(l, 'speed', 1, true)
	if pct and string.match(value, '^%s*[%d%.,%-%+]+%s*$') then
		return (string.gsub(value, '%s', '')) .. '%'
	end
	return value
end

-- The item panel re-calculates lines labelled exactly "Damage" / "Defense" (adds the match-best
-- bonus and the upgrade bonus), which turned a typed 676,767 into 1,488,887. A trailing space
-- keeps the label looking the same but makes the panel show the value exactly as typed.
local function asTyped(label)
	if label == 'Damage' or label == 'Defense' then
		return label .. ' '
	end
	return label
end

-- What the panel actually shows for Damage / Defense (same formula as the game's item panel),
-- so the editor pre-fills the number you see rather than the raw stored value.
local function shownValue(data, label, raw)
	local v = tonumber(raw)
	if not v or (label ~= 'Damage' and label ~= 'Defense') or type(data) ~= 'table' or not data.itemref then
		return raw
	end
	local ok, out = pcall(function()
		local ref = data.itemref
		local sbl = ref:FindFirstChild('ScaleByLevel')
		local mb = ref:FindFirstChild('MatchBest')
		if sbl then
			local exp = RS.Profiles[LocalPlayer.Name].Stats.Exp.Value
			v = v * (sbl.Value * math.floor(exp ^ (1 / 3)))
		end
		if mb then
			local pref = require(RS.Shared.Util.GetItemPerferedStat)(ref.Name)
			local mult = mb:IsA('ValueBase') and (mb.Value or 1) or 1
			v = v + (LocalPlayer:GetAttribute('Highest' .. tostring(pref)) or 0) * mult
		end
		v = math.floor(v)
		local up = tonumber(data.upgrade) or 0
		if up > 0 then
			local RD = require(RS.Shared.Library.RarityData)
			local maxUp = RD.RarityUpgrades[data.rarity]
			local m = RD.UpgradeLevelMultipliers[maxUp] or RD.UpgradeLevelMultipliers.default
			local du = ref:FindFirstChild('Stats') and ref.Stats:FindFirstChild('DamageUpgrade')
			if du then
				m = du.Value or m
			end
			if label == 'Defense' then
				m = RD.UpgradeLevelMultipliers.default
			end
			if maxUp then
				v = math.floor(v + up / maxUp * m * v)
			end
		end
		return tostring(v)
	end)
	return ok and out or raw
end

local rarityColors = nil
local function normalizeRarity(r)
	if not rarityColors then
		pcall(function()
			for _, o in next, getgc(true) do
				if type(o) == 'table' and type(rawget(o, 'rarityColors')) == 'table' then
					rarityColors = rawget(o, 'rarityColors')
					break
				end
			end
		end)
	end
	local want = string.lower(tostring(r))
	if rarityColors then
		for name in pairs(rarityColors) do
			if string.lower(tostring(name)) == want then
				return name
			end
		end
		return nil
	end
	for _, name in ipairs({ 'Common', 'Uncommon', 'Rare', 'Legendary', 'Tribute', 'Burst' }) do
		if string.lower(name) == want then
			return name
		end
	end
	return nil
end

local function applyOverride(data, ov)
	if type(data) ~= 'table' or type(ov) ~= 'table' then
		return data
	end
	-- Only once per data table: the slot data can already be edited (GetItemData hook), and a
	-- second pass would add stats again (e.g. Damage listed twice).
	if data.__itemEditorApplied then
		return data
	end
	data.__itemEditorApplied = true
	if type(ov.name) == 'string' and ov.name ~= '' then
		data.name = ov.name
	end
	if type(ov.classname) == 'string' and ov.classname ~= '' then
		data.classname = ov.classname
	end
	if type(ov.rarity) == 'string' and ov.rarity ~= '' then
		-- Must be an exact game rarity name ('Tribute', not 'tribute'): an unknown one makes the
		-- slot builder error and the whole inventory list / aura picker stays empty.
		local r = normalizeRarity(ov.rarity)
		if r then
			data.rarity = r
		end
	end
	if tonumber(ov.level) then
		data.level = tonumber(ov.level)
	end
	-- Stack amount shown on the slot (e.g. Upgrade Crystals x500). Visual only.
	if tonumber(ov.amount) and tonumber(ov.amount) >= 0 then
		data.count = math.floor(tonumber(ov.amount))
	end
	if type(ov.stats) == 'table' and next(ov.stats) ~= nil then
		local out, seen = {}, {}
		local src = type(data.stats) == 'table' and data.stats or {}
		local maxI = 0
		for i in pairs(src) do
			if type(i) == 'number' and i > maxI then
				maxI = i
			end
		end
		for i = 1, maxI do
			local e = src[i]
			if type(e) == 'table' then
				local label = e[1]
				local plain = type(label) == 'string' and (string.match(label, '^%s*(.-)%s*$')) or label
				local want = ov.stats[label]
				if want == nil then
					want = ov.stats[plain]
				end
				if want ~= nil then
					seen[label] = true
					seen[plain] = true
					if want ~= '' then
						out[#out + 1] = { asTyped(label), formatStat(label, want) }
					end
				else
					out[#out + 1] = { e[1], e[2] }
				end
			end
		end
		for label, value in pairs(ov.stats) do
			if not seen[label] and type(value) == 'string' and value ~= '' then
				out[#out + 1] = { asTyped(label), formatStat(label, value) }
			end
		end
		data.stats = out
	end
	return data
end

-- Stack number text: exactly what the game itself shows (it sets Text = the number; today that
-- is the full digits, and the slot label is TextScaled, so very long numbers just get smaller).
local function amountText(n)
	return tostring(tonumber(n) or 0)
end

local function start()
	if S.on then
		return true
	end
	load()
	-- Slots built before this (re)load don't carry the edits yet: rebuild edited ones once.
	for k in pairs(S.overrides) do
		S.ver[k] = (S.ver[k] or 0) + 1
	end
	local inv = inventoryModule()
	if not inv then
		return false
	end
	local orig = inv.GetItemData
	S.inv, S.orig = inv, orig
	inv.GetItemData = function(item, ...)
		local data = orig(item, ...)
		if S.on and type(data) == 'table' and data.id ~= nil then
			-- The mod "view inventory" shows other players' items: leave those alone.
			if not LocalPlayer:GetAttribute('ViewingProfile') then
				local ov = S.overrides[key(data.id)]
				if ov then
					data = applyOverride(data, ov)
				end
			end
		end
		return data
	end
	-- The slot's stack number comes from StackItems, which reads the game's own (unhooked) item
	-- data. Swap in the Amount override there, so the number changes and the game rebuilds the
	-- slot (it compares Count against the cached slot).
	if type(inv.StackItems) == 'function' then
		local origStack = inv.StackItems
		S.origStack = origStack
		inv.StackItems = function(holder, list, ...)
			local stacks = origStack(holder, list, ...)
			if S.on and type(stacks) == 'table' and not LocalPlayer:GetAttribute('ViewingProfile') then
				for _, v in pairs(stacks) do
					local d = type(v) == 'table' and v.Data
					local ov = type(d) == 'table' and d.id ~= nil and S.overrides[key(d.id)]
					if ov then
						-- Slots are built from this data (unhooked), so level/stats/name must be edited here too.
						pcall(function()
							v.Data = applyOverride(table.clone(d), ov)
						end)
						if tonumber(ov.amount) then
							v.Count = math.max(0, math.floor(tonumber(ov.amount)))
						end
					end
				end
			end
			return stacks
		end
	end
	-- Faster inventory list fill (also used by the "Apply Aura" weapon picker). The game makes
	-- every missing slot first, then parents 3 per frame and re-measures the canvas after each
	-- one: with ~1000 weapon stacks the picker sat empty for seconds. Same logic, but slots are
	-- made and shown in order, ~25 per frame, canvas re-measured once per batch.
	if getgenv().SB2InvFastFill ~= false and type(inv.IncrementInventoryPlacement) == 'function'
		and type(inv.StackItems) == 'function' and type(inv.ClearupActiveThread) == 'function'
	then
		S.origIncrement = inv.IncrementInventoryPlacement
		inv.IncrementInventoryPlacement = function(u68, u69, u70, u71)
			inv.ClearupActiveThread(u68)
			if not u68.LastStack then
				u68.LastStack = {}
			end
			u68.ActiveUpdateThread = task.defer(function()
				local okRun, errRun = pcall(function()
				local stacks = inv.StackItems(u68, u69)
				local order = {}
				for i, v in pairs(stacks) do
					order[#order + 1] = { i, v }
				end
				table.sort(order, function(a, b)
					return (tonumber(a[2].Index) or 0) < (tonumber(b[2].Index) or 0)
				end)
				local batch = 0
				for _, pair in ipairs(order) do
					local i, v = pair[1], pair[2]
					local v75 = u68.LastStack[i]
					if v75 and v.Data and (v75.EditVer or 0) ~= (S.ver[key(v.Data.id)] or 0) then
						-- Edited since this slot was made: drop it so it is rebuilt (on the game's own thread).
						pcall(function()
							v75.BTN:Destroy()
						end)
						u68.LastStack[i] = nil
						v75 = nil
					end
					if not v75 then
						-- One broken item must not empty the whole list: skip it instead.
						local okMake = pcall(function()
						local Data = v.Data
						local btn, after = u70(v.Index, Data)
						local fav = Data.item:GetAttribute('Favorited') ~= nil
						local locked = Data.item:GetAttribute('Locked') ~= nil
						btn:SetAttribute('Stack', i)
						btn.Frame.Favorited.Visible = locked or fav
						btn.Frame.Favorited.ImageTransparency = fav and 0 or 0.6
						btn.Frame.Lock.Visible = locked
						btn.Frame.Count.Text = v.Count > 1 and (v.Count or '') or ''
						local ovA = S.overrides[key(Data.id)]
						if ovA and tonumber(ovA.amount) and not LocalPlayer:GetAttribute('ViewingProfile') then
							btn.Frame.Count.Text = amountText(v.Count)
						end
						v.AfterParented = after
						v.BTN = btn
						v.EditVer = S.ver[key(Data.id)] or 0
						u68.LastStack[i] = v
						end)
						v75 = okMake and u68.LastStack[i] or nil
						batch += 1
					end
					if v75 then
					-- Reused slots keep their old text, so refresh the number on edited stacks every time.
					pcall(function()
						local ovR = v.Data and S.overrides[key(v.Data.id)]
						if ovR and tonumber(ovR.amount) and not LocalPlayer:GetAttribute('ViewingProfile') then
							v75.BTN.Frame.Count.Text = amountText(v.Count)
						end
					end)
					v75.BTN.Name = v.Index
					v75.BTN.LayoutOrder = v.Index
					if v75.BTN.Parent ~= u68.iFrame then
						v75.BTN.Parent = u68.iFrame
						if v75.AfterParented then
							pcall(v75.AfterParented)
						end
						batch += 1
					end
					end
					if batch >= 25 then
						batch = 0
						u71()
						task.wait()
					end
				end
				u71()
				end)
				if not okRun then
					getgenv().SB2InvFastFillErr = tostring(errRun)
					warn('[ItemEditor] fast fill: ' .. tostring(errRun))
				end
			end)
		end
	end
	S.on = true
	return true
end

local function stop()
	S.on = false
	if S.inv and S.orig then
		S.inv.GetItemData = S.orig
	end
	if S.inv and S.origIncrement then
		S.inv.IncrementInventoryPlacement = S.origIncrement
	end
	if S.inv and S.origStack then
		S.inv.StackItems = S.origStack
	end
	S.inv, S.orig, S.origIncrement, S.origStack = nil, nil, nil, nil
end

local function itemById(id)
	local inv = inventoryFolder()
	if not inv then
		return nil
	end
	for _, it in ipairs(inv:GetChildren()) do
		if it:IsA('ValueBase') and tostring(it.Value) == tostring(id) then
			return it
		end
	end
	return nil
end

-- Game's own values for one item (before overrides), for prefilling the editor.
local function current(id)
	local it = itemById(id)
	if not it or not S.orig then
		return nil
	end
	local ok, data = pcall(S.orig, it)
	if not ok or type(data) ~= 'table' then
		return nil
	end
	local stats = {}
	local maxI = 0
	for i in pairs(data.stats or {}) do
		if type(i) == 'number' and i > maxI then
			maxI = i
		end
	end
	for i = 1, maxI do
		local e = data.stats[i]
		if type(e) == 'table' and type(e[2]) ~= 'boolean' then
			stats[#stats + 1] = { tostring(e[1]), shownValue(data, e[1], tostring(e[2])) }
		end
	end
	return { name = data.name, classname = data.classname, rarity = data.rarity, level = data.level, amount = data.count, stats = stats }
end

local function list(query, limit)
	limit = limit or 80
	query = string.lower(tostring(query or ''))
	local inv = inventoryFolder()
	local items = RS:FindFirstChild('Database') and RS.Database:FindFirstChild('Items')
	local out = {}
	if not inv or not items then
		return out
	end
	for _, it in ipairs(inv:GetChildren()) do
		-- Every item type, stackables (Upgrade Crystals, materials, auras) included.
		if it:IsA('ValueBase') then
			local db = items:FindFirstChild(it.Name)
			if db and (query == '' or string.find(string.lower(it.Name), query, 1, true)) then
				local up = it:FindFirstChild('Upgrade')
				local cnt = it:FindFirstChild('Count')
				local label = ('%s%s%s  #%s%s'):format(
					it.Name,
					up and (' +' .. up.Value) or '',
					cnt and (' x' .. tostring(cnt.Value)) or '',
					tostring(it.Value),
					S.overrides[key(it.Value)] and '  (edited)' or ''
				)
				out[#out + 1] = { label = label, id = it.Value, name = it.Name }
				if #out >= limit then
					break
				end
			end
		end
	end
	table.sort(out, function(a, b)
		return a.label < b.label
	end)
	return out
end

g.SB2ItemEditor = {
	build = BUILD,
	start = start,
	stop = stop,
	set = function(id, ov)
		S.overrides[key(id)] = ov
		S.ver[key(id)] = (S.ver[key(id)] or 0) + 1
		save()
	end,
	get = function(id)
		return S.overrides[key(id)]
	end,
	clear = function(id)
		S.overrides[key(id)] = nil
		S.ver[key(id)] = (S.ver[key(id)] or 0) + 1
		save()
	end,
	clearAll = function()
		for k in pairs(S.overrides) do
			S.ver[k] = (S.ver[k] or 0) + 1
		end
		S.overrides = {}
		save()
	end,
	count = function()
		local n = 0
		for _ in pairs(S.overrides) do
			n += 1
		end
		return n
	end,
	list = list,
	current = current,
}

return g.SB2ItemEditor
