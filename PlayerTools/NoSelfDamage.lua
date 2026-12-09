--[[
	PlayerTools/NoSelfDamage.lua  (no-self-damage-v1)

	Some of the game's damage is applied by YOUR client telling the server to hurt you:
	  ReplicatedStorage.Event:FireServer("Mobs", {"DamageSelf", amount, ...})
	This drops those calls, per source script. Sources found by decompiling every client script:
	  Mimic        Tags.Halloween.Mimic                 999 (jumpscare)
	  DoorHelpers  Tags.Halloween.Player.Door.Events.AI 5 per hit
	  NPCDialogue  NPCDialogue.InteractionController     100
	  EnemySkills  EnemySkills.Base                      boss/enemy skill hits
	  ThreeFold    SkillEffects.CursedThreeFoldSlash     your own skill's HP cost
	  Unknown      any other caller

	  getgenv().SB2NoSelfDamage.set("EnemySkills", false)   -- toggle a source
	  getgenv().SB2NoSelfDamage.report()                     -- blocked counts
	  getgenv().SB2NoSelfDamage.enabled = false               -- master off
]]
local VERSION = 'no-self-damage-v1'
local G = getgenv()
local RS = game:GetService('ReplicatedStorage')

local S = G.SB2NoSelfDamage
if type(S) ~= 'table' then
	S = {}
	G.SB2NoSelfDamage = S
end
S.version = VERSION
S.enabled = true
S.block = S.block or {
	Mimic = true,
	DoorHelpers = true,
	NPCDialogue = true,
	EnemySkills = true,
	ThreeFold = false, -- your own skill cost: off by default
	Unknown = false,
}
S.counts = S.counts or {}
S.recent = S.recent or {}

local function classify(scr)
	local n = scr and scr:GetFullName() or ''
	if n:find('Halloween%.Mimic') then return 'Mimic' end
	if n:find('Door%.Events') then return 'DoorHelpers' end
	if n:find('NPCDialogue') then return 'NPCDialogue' end
	if n:find('EnemySkills') then return 'EnemySkills' end
	if n:find('CursedThreeFoldSlash') then return 'ThreeFold' end
	return 'Unknown', n
end

function S.set(src, on)
	S.block[src] = on == true
	return S.block[src]
end

function S.report()
	local parts = {}
	for k, v in pairs(S.counts) do
		parts[#parts + 1] = k .. '=' .. v .. (S.block[k] and '' or ' (allowed)')
	end
	print('[NoSelfDamage] ' .. (#parts > 0 and table.concat(parts, ', ') or 'nothing caught yet'))
end

-- decides per call; reloading this file replaces it without re-hooking
-- returns true to drop the call
function S.filter(a2, fromExecutor)
	if not S.enabled then return false end
	if fromExecutor and not S.testBypass then return false end
	local src, raw = classify(getcallingscript())
	if fromExecutor then src, raw = 'Test', nil end
	S.counts[src] = (S.counts[src] or 0) + 1
	local blocked = S.block[src] == true
	local note = ('%s %s dmg=%s%s'):format(os.date('%X'), src, tostring(a2[2]), blocked and ' BLOCKED' or ' allowed')
	if raw and raw ~= '' then note ..= ' from ' .. raw end
	table.insert(S.recent, note)
	if #S.recent > 50 then table.remove(S.recent, 1) end
	return blocked
end

-- install the hook once per client
if not S.hooked2 then
	S.hooked2 = true
	S.hooked = true
	local Event = RS:WaitForChild('Event')
	local old
	old = hookmetamethod(game, '__namecall', newcclosure(function(self, ...)
		if self == Event and getnamecallmethod() == 'FireServer' then
			local a1, a2 = ...
			if a1 == 'Mobs' and type(a2) == 'table' and a2[1] == 'DamageSelf' then
				local f = S.filter
				if f then
					local ok, drop = pcall(f, a2, checkcaller())
					if ok and drop then
						return nil
					end
				end
			end
		end
		return old(self, ...)
	end))
end

print('[NoSelfDamage] loaded ' .. VERSION)
return S
