-- CopyWeapon: equip the same weapon(s) another player is holding, from your own inventory.
-- getgenv().SB2CopyWeapon.equipFrom(name)  -> ok, message   (one-time copy)
-- getgenv().SB2CopyWeapon.follow(name|nil) -> keep copying whenever they switch (nil stops)
local VERSION = 'copy-weapon-v1'

local Players = game:GetService('Players')
local RS = game:GetService('ReplicatedStorage')
local LP = Players.LocalPlayer

local old = getgenv().SB2CopyWeapon
if type(old) == 'table' and type(old.stop) == 'function' then
	pcall(old.stop)
end

local function profileOf(name)
	local profiles = RS:FindFirstChild('Profiles')
	return profiles and profiles:FindFirstChild(name)
end

local function itemById(profile, id)
	local inv = profile and profile:FindFirstChild('Inventory')
	if not (inv and id and id ~= 0) then
		return nil
	end
	for _, it in ipairs(inv:GetChildren()) do
		if it.Value == id then
			return it
		end
	end
	return nil
end

-- What the target holds in each hand: { Right = {name=, skin=}, Left = {...} }
local function heldBy(name)
	local held = {}
	local prof = profileOf(name)
	local equip = prof and prof:FindFirstChild('Equip')
	for _, hand in ipairs({ 'Right', 'Left' }) do
		local slot = equip and equip:FindFirstChild(hand)
		local it = slot and itemById(prof, slot.Value)
		if it then
			local skin = it:FindFirstChild('Skin')
			held[hand] = { name = it.Name, skin = skin and skin.Value or '' }
		end
	end
	-- Fallback: the weapon model on their character.
	local plr = Players:FindFirstChild(name)
	local items = workspace:FindFirstChild('CharacterItems')
	local holder = plr and items and items:FindFirstChild(tostring(plr.UserId))
	for _, hand in ipairs({ 'Right', 'Left' }) do
		if not held[hand] then
			local w = holder and holder:FindFirstChild(hand .. 'Weapon')
			local nm = w and w:GetAttribute('Name')
			if type(nm) == 'string' and nm ~= '' then
				held[hand] = { name = nm, skin = '' }
			end
		end
	end
	return held
end

-- Best copy of an item I own: same aura as theirs first, then highest upgrade.
local function myBestCopy(itemName, wantSkin, exclude)
	local inv = profileOf(LP.Name)
	inv = inv and inv:FindFirstChild('Inventory')
	local best, bestScore
	for _, it in ipairs(inv and inv:GetChildren() or {}) do
		if it.Name == itemName and it ~= exclude then
			local up = it:FindFirstChild('Upgrade')
			local skin = it:FindFirstChild('Skin')
			local score = (up and up.Value or 0)
			if wantSkin ~= '' and skin and skin.Value == wantSkin then
				score += 1000
			end
			if not bestScore or score > bestScore then
				best, bestScore = it, score
			end
		end
	end
	return best
end

local function myHeldId(hand)
	local prof = profileOf(LP.Name)
	local equip = prof and prof:FindFirstChild('Equip')
	local slot = equip and equip:FindFirstChild(hand)
	return slot and slot.Value or 0
end

local function equip(item, hand)
	local fn = RS:FindFirstChild('Function')
	if not fn then
		return false
	end
	return pcall(function()
		fn:InvokeServer('Equipment', { 'EquipWeapon', item, hand })
	end)
end

local function equipFrom(name)
	if type(name) ~= 'string' or name == '' then
		return false, 'Pick a player first'
	end
	local held = heldBy(name)
	if not held.Right and not held.Left then
		return false, name .. ' is not holding a weapon (or is not in this server)'
	end
	local done, missing, used = {}, {}, nil
	for _, hand in ipairs({ 'Right', 'Left' }) do
		local h = held[hand]
		if h then
			local mine = myBestCopy(h.name, h.skin, hand == 'Left' and used or nil)
			if not mine then
				missing[#missing + 1] = h.name .. (hand == 'Left' and ' (2nd copy for left hand)' or '')
			else
				if mine.Value ~= myHeldId(hand) then
					equip(mine, hand)
				end
				done[#done + 1] = h.name .. (hand == 'Left' and ' (left)' or '')
				if hand == 'Right' then
					used = mine
				end
			end
		end
	end
	local msg
	if #done > 0 then
		msg = 'Equipped ' .. table.concat(done, ' + ') .. ' like ' .. name
		if #missing > 0 then
			msg ..= '. You don\'t own: ' .. table.concat(missing, ', ')
		end
	else
		msg = name .. ' is using ' .. table.concat(missing, ', ') .. ' — you don\'t own it'
	end
	return #done > 0, msg
end

local followName, followThread
local lastKey
local function stop()
	followName = nil
	lastKey = nil
	if followThread then
		pcall(task.cancel, followThread)
		followThread = nil
	end
end

local function follow(name, onChange)
	stop()
	if type(name) ~= 'string' or name == '' then
		return
	end
	followName = name
	followThread = task.spawn(function()
		while followName == name do
			local held = heldBy(name)
			local key = (held.Right and held.Right.name or '') .. '|' .. (held.Left and held.Left.name or '')
			if key ~= '|' and key ~= lastKey then
				lastKey = key
				local ok, msg = equipFrom(name)
				if type(onChange) == 'function' then
					pcall(onChange, ok, msg)
				end
			end
			task.wait(1)
		end
	end)
end

getgenv().SB2CopyWeapon = {
	version = VERSION,
	heldBy = heldBy,
	equipFrom = equipFrom,
	follow = follow,
	stop = stop,
	following = function()
		return followName
	end,
}
print('[CopyWeapon] loaded ' .. VERSION)
