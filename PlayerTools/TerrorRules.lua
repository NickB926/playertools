--[[
	PlayerTools/TerrorRules.lua  (terror-rules-v3)

	Kill-aura target rules for the Spooky Dungeon boss, Terror Incarnatus.
	PlayerTools' shouldSkipMob asks getgenv().SB2MobSkipHook(mob); true = don't hit it.
	  - Masks (Cursed Visage) alive: hit ONLY the masks.
	  - Primordial Tentacles: skipped while Entity.Immortal is true (they share one health
	    pool, so any of them is fine once they're hittable).
	  - Terror: skipped while you're marked (player attribute CursedByTerror) or while it
    has Entity.Immortal (its invincible phase).
	Only active in the Spooky Dungeon. Remove: getgenv().SB2TerrorRulesOff()
]]
if game:GetService('Players').LocalPlayer.Name ~= 'NickB926' then
	return
end

local VERSION = 'terror-rules-v3'
local SPOOKY_PLACE = 90146846345660
local G = getgenv()
local LP = game:GetService('Players').LocalPlayer

local function alive(m)
	local e = m:FindFirstChild('Entity')
	local hp = e and e:FindFirstChild('Health')
	return hp and tonumber(hp.Value) and hp.Value > 0
end

-- Cached once per frame-ish: are masks up, am I marked.
local cacheAt, masksUp, marked = 0, false, false
local MARK_WORDS = { 'cursedbyterror', 'mark' } -- real mark: player attribute CursedByTerror
local function hasMarkWord(n)
	n = string.lower(n)
	for _, w in ipairs(MARK_WORDS) do
		if string.find(n, w, 1, true) then
			return true
		end
	end
	return false
end
local function refresh()
	local now = os.clock()
	if now - cacheAt < 0.1 then
		return
	end
	cacheAt = now
	masksUp = false
	local mobs = workspace:FindFirstChild('Mobs')
	for _, m in ipairs(mobs and mobs:GetChildren() or {}) do
		if string.find(m.Name, 'Visage', 1, true) and alive(m) then
			masksUp = true
			break
		end
	end
	marked = false
	local ch = LP.Character
	if ch then
		for a, v in pairs(ch:GetAttributes()) do
			if hasMarkWord(a) and v then
				marked = true
			end
		end
	end
	if not marked then
		for a, v in pairs(LP:GetAttributes()) do
			if hasMarkWord(a) and v then
				marked = true
			end
		end
	end
	G.SB2TerrorState = { masks = masksUp, marked = marked }
end

G.SB2MobSkipHook = function(mob)
	if game.PlaceId ~= SPOOKY_PLACE then
		return false
	end
	refresh()
	local n = mob.Name
	if string.find(n, 'Visage', 1, true) then
		return false
	end
	if masksUp then
		return true -- masks first
	end
	if string.find(n, 'Tentacle', 1, true) then
		local e = mob:FindFirstChild('Entity')
		local im = e and e:FindFirstChild('Immortal')
		return im ~= nil and (not im:IsA('ValueBase') or im.Value == true)
	end
	if string.find(n, 'Terror', 1, true) then
		if marked then
			return true
		end
		local e = mob:FindFirstChild('Entity')
		return e ~= nil and e:FindFirstChild('Immortal') ~= nil -- invincible phase: don't waste hits
	end
	return false
end
G.SB2TerrorMarkWords = MARK_WORDS -- add a word here once the real mark's name is known
-- Console line whenever the mark goes on/off, so it's easy to check it was seen.
if G.SB2TerrorMarkConn then
	pcall(function()
		G.SB2TerrorMarkConn:Disconnect()
	end)
end
G.SB2TerrorMarkConn = LP:GetAttributeChangedSignal('CursedByTerror'):Connect(function()
	local v = LP:GetAttribute('CursedByTerror')
	cacheAt = 0
	print('[TerrorRules] mark ' .. (v and 'ON - not hitting Terror' or 'OFF - Terror hittable') .. ' (' .. tostring(v) .. ')')
end)
G.SB2TerrorRulesOff = function()
	G.SB2MobSkipHook = nil
	pcall(function()
		G.SB2TerrorMarkConn:Disconnect()
	end)
end
print('[TerrorRules] loaded ' .. VERSION)
