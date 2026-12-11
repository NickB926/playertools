--[[
	PlayerTools/InventoryScanner.lua  (inventory-scanner-v1)

	Scans the inventory of every player in the server for one item.
	Reads ReplicatedStorage.Profiles.<player>.Inventory: each entry is one copy, a Count child
	means a stack, Upgrade / Skin children and Locked / Favorited attributes describe that copy.
	The menu (Inventory tab > Inventory scanner) gives the type-to-autofill item picker.

	  local S = getgenv().SB2InventoryScanner
	  S.search('angel', 20)          -- item names matching the text (prefix matches first)
	  S.scan("Angel's Grace")        -- rows, one per player who has it
	  S.report("Angel's Grace")      -- the same as readable text
]]
local VERSION = 'inventory-scanner-v1'
local RS = game:GetService('ReplicatedStorage')
local Players = game:GetService('Players')

local S = { version = VERSION }
getgenv().SB2InventoryScanner = S

local names, lowerNames
local function loadNames()
	if names then
		return names
	end
	names, lowerNames = {}, {}
	local db = RS:FindFirstChild('Database')
	local items = db and db:FindFirstChild('Items')
	for _, it in ipairs(items and items:GetChildren() or {}) do
		names[#names + 1] = it.Name
	end
	table.sort(names, function(a, b)
		return a:lower() < b:lower()
	end)
	for i, n in ipairs(names) do
		lowerNames[i] = n:lower()
	end
	return names
end

-- Item names that match the typed text: names starting with it first, then names with a
-- word starting with it, then names containing it anywhere.
function S.search(text, limit)
	loadNames()
	limit = limit or 25
	local q = tostring(text or ''):lower():gsub('^%s+', ''):gsub('%s+$', '')
	if q == '' then
		return {}
	end
	local starts, word, any = {}, {}, {}
	for i, low in ipairs(lowerNames) do
		local at = low:find(q, 1, true)
		if at == 1 then
			starts[#starts + 1] = names[i]
		elseif at then
			local wordStart = false
			local pos = at
			while pos do
				local prev = low:sub(pos - 1, pos - 1)
				if prev:match('[%s%(%-\'’]') then
					wordStart = true
					break
				end
				pos = low:find(q, pos + 1, true)
			end
			if wordStart then
				word[#word + 1] = names[i]
			else
				any[#any + 1] = names[i]
			end
		end
	end
	local out = {}
	for _, list in ipairs({ starts, word, any }) do
		for _, n in ipairs(list) do
			if #out >= limit then
				return out
			end
			out[#out + 1] = n
		end
	end
	return out
end

function S.exact(text)
	loadNames()
	local q = tostring(text or ''):lower():gsub('^%s+', ''):gsub('%s+$', '')
	for i, low in ipairs(lowerNames) do
		if low == q then
			return names[i]
		end
	end
	return nil
end

local function equippedIds(profile)
	local ids = {}
	local eq = profile:FindFirstChild('Equip')
	for _, v in ipairs(eq and eq:GetDescendants() or {}) do
		if v:IsA('IntValue') or v:IsA('NumberValue') then
			ids[v.Value] = true
		end
	end
	return ids
end

-- One row per player (in this server) who owns the item.
function S.scan(itemName)
	local rows = {}
	local profiles = RS:FindFirstChild('Profiles')
	if not (profiles and itemName) then
		return rows, 0
	end
	local checked = 0
	for _, profile in ipairs(profiles:GetChildren()) do
		local inv = profile:FindFirstChild('Inventory')
		if inv then
			checked += 1
			local eq = equippedIds(profile)
			local row = {
				player = profile.Name,
				inServer = Players:FindFirstChild(profile.Name) ~= nil,
				amount = 0,
				copies = 0,
				upgrades = {},
				skins = {},
				locked = 0,
				favorited = 0,
				equipped = false,
			}
			for _, entry in ipairs(inv:GetChildren()) do
				if entry.Name == itemName then
					row.copies += 1
					local count = entry:FindFirstChild('Count')
					local n = (count and tonumber(count.Value)) or 1
					if n < 1 then
						n = 1
					end
					row.amount += n
					local up = entry:FindFirstChild('Upgrade')
					local u = up and tonumber(up.Value) or 0
					row.upgrades[u] = (row.upgrades[u] or 0) + 1
					local skin = entry:FindFirstChild('Skin')
					if skin and skin.Value ~= '' then
						row.skins[skin.Value] = (row.skins[skin.Value] or 0) + 1
					end
					if entry:GetAttribute('Locked') then
						row.locked += 1
					end
					if entry:GetAttribute('Favorited') then
						row.favorited += 1
					end
					if entry:IsA('IntValue') and eq[entry.Value] then
						row.equipped = true
					end
				end
			end
			if row.amount > 0 then
				rows[#rows + 1] = row
			end
		end
	end
	table.sort(rows, function(a, b)
		if a.amount ~= b.amount then
			return a.amount > b.amount
		end
		return a.player:lower() < b.player:lower()
	end)
	return rows, checked
end

local function upgradeText(map)
	local levels = {}
	for u in pairs(map) do
		levels[#levels + 1] = u
	end
	if #levels == 1 and levels[1] == 0 then
		return nil
	end
	table.sort(levels, function(a, b)
		return a > b
	end)
	local parts = {}
	for _, u in ipairs(levels) do
		parts[#parts + 1] = '+' .. u .. (map[u] > 1 and (' x' .. map[u]) or '')
	end
	return table.concat(parts, ', ')
end

function S.format(itemName, rows, checked)
	if not itemName then
		return 'Pick an item first.'
	end
	if #rows == 0 then
		return ('%s: nobody has it (%d players checked).'):format(itemName, checked or 0)
	end
	local total = 0
	for _, r in ipairs(rows) do
		total += r.amount
	end
	local lines = {
		('%s: %d of %d players, %s total'):format(itemName, #rows, checked or 0, tostring(total)),
	}
	for _, r in ipairs(rows) do
		local bits = {}
		local up = upgradeText(r.upgrades)
		if up then
			bits[#bits + 1] = up
		end
		local skins = {}
		for s, n in pairs(r.skins) do
			skins[#skins + 1] = s .. (n > 1 and (' x' .. n) or '')
		end
		if #skins > 0 then
			bits[#bits + 1] = 'skin: ' .. table.concat(skins, ', ')
		end
		if r.equipped then
			bits[#bits + 1] = 'equipped'
		end
		if r.locked > 0 then
			bits[#bits + 1] = r.locked .. ' locked'
		end
		if not r.inServer then
			bits[#bits + 1] = 'left'
		end
		lines[#lines + 1] = ('• %s: %d%s'):format(r.player, r.amount, #bits > 0 and ('  (' .. table.concat(bits, ' · ') .. ')') or '')
	end
	return table.concat(lines, '\n')
end

function S.report(itemName)
	itemName = S.exact(itemName) or itemName
	local rows, checked = S.scan(itemName)
	return S.format(itemName, rows, checked), rows
end

print('[InventoryScanner] loaded ' .. VERSION)
return S
