--[[
	PlayerTools/NoSelfDamage.lua  (no-self-damage-v2, no hooks)

	Some of the game's damage is applied by YOUR client telling the server to hurt you:
	  ReplicatedStorage.Event:FireServer("Mobs", {"DamageSelf", amount, ...})
	v1 caught those with a global __namecall hook, which crashed the game. v2 patches the
	game's own client modules instead, so nothing else is touched:
	  EnemySkills  EnemySkills.Base.DamageLocalPlayer      boss/enemy skill hits -> no-op
	  Undead       Halloween Door.Events.AI.AttackRange    trick-or-treat zombies/skeletons -> -1
	  NPCDialogue  InteractionController.Actions.Poof      the 100 dmg "Poof" action -> no-op
	  Mimic        character attribute MimicImmune=true    the Mimic AI ignores you
	Not touched: CursedThreeFoldSlash (your own skill's HP cost).

	  getgenv().SB2NoSelfDamage.set(true/false)        -- master on/off (restores the originals)
	  getgenv().SB2NoSelfDamage.block.EnemySkills=false -- skip a source, then .set(true) again
	  getgenv().SB2NoSelfDamage.report()               -- what is patched + blocked counts
]]
local VERSION = 'no-self-damage-v2'
local G = getgenv()
local RS = game:GetService('ReplicatedStorage')
local LP = game:GetService('Players').LocalPlayer

local S = G.SB2NoSelfDamage
if type(S) == 'table' and type(S.set) == 'function' then
	pcall(S.set, false) -- reload: undo the old version's patches first
end
S = type(S) == 'table' and S or {}
G.SB2NoSelfDamage = S
S.version = VERSION
S.filter = nil -- v1 hook (if one is still installed this session) passes everything through
S.block = S.block or {}
for k, v in pairs({ EnemySkills = true, Undead = true, NPCDialogue = true, Mimic = true }) do
	if S.block[k] == nil then
		S.block[k] = v
	end
end
S.counts = S.counts or {}
S.on = false
S.patched = {}

local saved = {} -- [key] = { table, field, original }
local conns = {}

local function mod(path)
	local inst = RS
	for _, name in ipairs(path) do
		inst = inst and inst:FindFirstChild(name)
	end
	if not (inst and inst:IsA('ModuleScript')) then
		return nil
	end
	local ok, t = pcall(require, inst)
	return ok and type(t) == 'table' and t or nil
end

local function patch(key, t, field, value)
	if not t or t[field] == nil then
		return false
	end
	if not saved[key] then
		saved[key] = { t, field, t[field] }
	end
	t[field] = value
	S.patched[key] = true
	return true
end

local function count(key)
	S.counts[key] = (S.counts[key] or 0) + 1
end

local function apply()
	if S.block.EnemySkills then
		patch('EnemySkills', mod({ 'CardinalClient', 'MainModule', 'Services', 'EnemySkills', 'Base' }), 'DamageLocalPlayer', function()
			count('EnemySkills')
		end)
	end
	if S.block.Undead then
		patch('Undead', mod({ 'Tags', 'Halloween', 'Player', 'Door', 'Events', 'AI' }), 'AttackRange', -1)
	end
	if S.block.NPCDialogue then
		patch('NPCDialogue', mod({ 'CardinalClient', 'MainModule', 'Services', 'NPCDialogue', 'InteractionController', 'Actions' }), 'Poof', function()
			count('NPCDialogue')
		end)
	end
	if S.block.Mimic then
		local function immune(ch)
			if not ch then return end
			ch:SetAttribute('MimicImmune', true)
			table.insert(conns, ch:GetAttributeChangedSignal('MimicImmune'):Connect(function()
				if S.on and S.block.Mimic and not ch:GetAttribute('MimicImmune') then
					count('Mimic')
					ch:SetAttribute('MimicImmune', true)
				end
			end))
		end
		immune(LP.Character)
		table.insert(conns, LP.CharacterAdded:Connect(immune))
		S.patched.Mimic = true
	end
end

local function totHolding()
	local tot = G.SB2TrickOrTreat
	return type(tot) == 'table' and type(tot.protect) == 'table' and tot.protect.on == true
end

local function restore()
	for key, s in pairs(saved) do
		local value = s[3]
		if key == 'Undead' then
			-- trick-or-treat protection may have set -1 before us; the game's real range is 5
			if type(value) ~= 'number' or value <= 0 then value = 5 end
			if totHolding() then value = -1 end
		end
		pcall(function() s[1][s[2]] = value end)
		saved[key] = nil
	end
	for _, c in ipairs(conns) do
		pcall(function() c:Disconnect() end)
	end
	table.clear(conns)
	if S.patched.Mimic then
		-- leave it on if the trick-or-treat protection is still holding it
		local ch = LP.Character
		if ch and not totHolding() then
			ch:SetAttribute('MimicImmune', nil)
		end
	end
	S.patched = {}
end

function S.set(on)
	restore()
	S.on = on == true
	if S.on then
		apply()
	end
	return S.on
end

function S.report()
	local p, c = {}, {}
	for k in pairs(S.patched) do p[#p + 1] = k end
	for k, v in pairs(S.counts) do c[#c + 1] = k .. '=' .. v end
	print(('[NoSelfDamage] on=%s patched: %s | blocked: %s'):format(tostring(S.on),
		#p > 0 and table.concat(p, ', ') or 'none', #c > 0 and table.concat(c, ', ') or 'nothing yet'))
end

print('[NoSelfDamage] loaded ' .. VERSION)
return S
