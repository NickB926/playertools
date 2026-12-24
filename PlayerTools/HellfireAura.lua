--[[
	PlayerTools/HellfireAura.lua (hellfire-aura-v1)
	Hellfire Chains as extra damage next to Killaura: every cooldown it sends the skill straight to
	the server at the best boss within reach (bosses only by default; the most health first). The server does
	the 6 swipes (100% each) + kick (800%) by itself — no hook, no animation, you don't move.
	Tested: the server only lands it within ~11 studs of the target (its Damage Range is 8 + hitbox).
	  getgenv().SB2HellfireAura.set(true|false)
	  getgenv().SB2HellfireAura.reach      -- studs (default 12)
	  getgenv().SB2HellfireAura.strangers  -- false = pause while a non-whitelisted player is here
]]
local G = getgenv()
local OLD = G.SB2HellfireAura
if type(OLD) == 'table' and type(OLD.set) == 'function' then
	pcall(OLD.set, false, true)
end

local RS = game:GetService('ReplicatedStorage')
local Http = game:GetService('HttpService')
local CS = game:GetService('CollectionService')
local LP = game:GetService('Players').LocalPlayer
local FILE = 'PlayerTools/hellfire_aura.txt'
local SKILL = 'Hellfire Chains'

local S = {
	on = false,
	token = 0,
	reach = 12,
	interval = 5.15, -- skill cooldown is 5s
	strangers = false, -- v9: false = pause while a non-whitelisted player is here (whitelist rule)
	casts = 0,
	goTo = true, -- v2: no mob in reach -> go next to the best one within goRange for the cast
	goRange = 300,
	hold = 3.3, -- seconds to stay (swipes + kick), then back where you were
	skip = setmetatable({}, { __mode = 'k' }), -- v3: mob -> skip until (a cast did no damage: immune phase)
	mode = 'normal', -- v4: 'normal' = the game's own cast (animation + hook), 'server' = remote only
	hookRange = 70, -- hook reaches 80; farther targets get a hop to 30 studs first
	status = 'off',
	killauraDuringCast = true, -- v6: Killaura on while the combo hits, off after (if it was off)
	bossOnly = true, -- v9: only cast at mobs tagged Boss (set false for any mob)
	build = 'hellfire-aura-v9-bossonly',
}
G.SB2HellfireAura = S

local function owns()
	local p = RS:FindFirstChild('Profiles')
	p = p and p:FindFirstChild(LP.Name)
	local s = p and p:FindFirstChild('Skills')
	return s and s:FindFirstChild(SKILL) ~= nil
end

local function health(m)
	local e = m:FindFirstChild('Entity')
	local h = e and (e:FindFirstChild('Health') or e:FindFirstChild('HitLives'))
	return h and tonumber(h.Value) or nil
end

-- a hit on hit-based mobs drops HitLives, not Health; count either as damage
local function hurtScore(m)
	local e = m:FindFirstChild('Entity')
	if not e then return 0 end
	local h = e:FindFirstChild('Health')
	local l = e:FindFirstChild('HitLives')
	return (h and tonumber(h.Value) or 0) * 1000 + (l and tonumber(l.Value) or 0)
end

local function pick(maxDist)
	local ch = LP.Character
	local root = ch and ch:FindFirstChild('HumanoidRootPart')
	local hum = ch and ch:FindFirstChildOfClass('Humanoid')
	local mobs = workspace:FindFirstChild('Mobs')
	if not (root and hum and hum.Health > 0 and mobs) then
		return nil
	end
	local best, bestBoss, bestHp
	for _, m in ipairs(mobs:GetChildren()) do
		local r = m:IsA('Model') and (m:FindFirstChild('HumanoidRootPart') or m.PrimaryPart)
		local hp = r and health(m)
		if r and hp and hp > 0 and m:GetAttribute('Died') ~= true
			and (r.Position - root.Position).Magnitude <= (maxDist or S.reach)
			and os.clock() >= (S.skip[m] or 0)
		then
			local boss = CS:HasTag(m, 'Boss')
			if S.bossOnly and not boss then
				-- v9: bosses only
			elseif not best or (boss and not bestBoss) or (boss == bestBoss and hp > bestHp) then
				best, bestBoss, bestHp = m, boss, hp
			end
		end
	end
	return best
end

local function strangersHere()
	local f = G.SB2ListStrangerPlayers
	if type(f) ~= 'function' then
		return false
	end
	local ok, list = pcall(f)
	return ok and type(list) == 'table' and #list > 0
end

-- v4 'normal' mode: the game's own cast (hook + pull + swipes + kick, full animation), with the
-- target handed straight to HellfireChains.Run instead of a mouse click. The click path drops the
-- cast whenever your weapon is mid-swing; this doesn't. Walls check off (tiny parts were "Blocked").
local HC
local function hcModule()
	if not HC then
		local ok, m = pcall(require, RS.CardinalClient.MainModule.Services.SkillEffects.HellfireChains)
		HC = ok and m or nil
	end
	return HC
end
local function services()
	local s = G.SB2RequiredServices
	return type(s) == 'table' and type(s.Skills) == 'table' and s or nil
end
-- the skill lock Run sets during a cast; if a cast gets cut off it can stay stuck (blocks all skills)
local function unstickSkills()
	local ch = LP.Character
	if ch and ch:GetAttribute('SkillsEnabled') == false and not S.casting then
		ch:SetAttribute('SkillsEnabled', nil)
		ch:SetAttribute('NoLookAt', nil)
	end
end
local function normalReady(svc)
	local sk = svc.Skills
	if sk.usingSkill ~= 'none' then
		return false, 'you are casting a skill'
	end
	local okCd, cd = pcall(sk.GetCooldown, SKILL)
	if okCd and type(cd) == 'number' and cd < 0 then
		return false, 'cooldown'
	end
	local okSt, has = pcall(sk.HasStamina, 15)
	if okSt and has == false then
		return false, 'low stamina'
	end
	return true
end
-- v5 ground checks: raycast straight down, ignoring characters and mobs
local function rayParams()
	local p = RaycastParams.new()
	p.FilterType = Enum.RaycastFilterType.Exclude
	local ex = {}
	for _, plr in ipairs(game:GetService('Players'):GetPlayers()) do
		if plr.Character then ex[#ex + 1] = plr.Character end
	end
	local mobs = workspace:FindFirstChild('Mobs')
	if mobs then ex[#ex + 1] = mobs end
	local ci = workspace:FindFirstChild('CharacterItems')
	if ci then ex[#ex + 1] = ci end
	p.FilterDescendantsInstances = ex
	p.RespectCanCollide = true
	return p
end
local function groundBelow(pos, depth)
	local hit = workspace:Raycast(pos + Vector3.new(0, 2, 0), Vector3.new(0, -(depth + 2), 0), rayParams())
	return hit and hit.Position or nil
end
-- a spot 10-25 studs from the mob with real floor under it (tries 8 directions, prefers your side)
local function groundedSpotNear(target, from)
	local base = Vector3.new(from.X - target.X, 0, from.Z - target.Z)
	local a0 = base.Magnitude > 0.1 and math.atan2(base.Z, base.X) or 0
	for _, dist in ipairs({ 25, 18, 12 }) do
		for i = 0, 7 do
			local a = a0 + (i % 2 == 0 and 1 or -1) * math.ceil(i / 2) * math.pi / 4
			local p = target + Vector3.new(math.cos(a) * dist, 8, math.sin(a) * dist)
			local g = groundBelow(p, 40)
			if g and math.abs(g.Y - target.Y) < 25 then
				return g + Vector3.new(0, 3.5, 0)
			end
		end
	end
	local g = groundBelow(target + Vector3.new(0, 4, 0), 40)
	return g and g + Vector3.new(0, 3.5, 0) or nil
end
local function rescue(why)
	local ch = LP.Character
	local root = ch and ch:FindFirstChild('HumanoidRootPart')
	if root and S.lastSafe then
		root.AssemblyLinearVelocity = Vector3.zero
		root.CFrame = S.lastSafe
		S.rescues = (S.rescues or 0) + 1
		warn('[HellfireAura] back to safe ground: ' .. tostring(why))
	end
end

local function castNormal(m, svc)
	local ch = LP.Character
	local root = ch and ch:FindFirstChild('HumanoidRootPart')
	local mr = m:FindFirstChild('HumanoidRootPart') or m.PrimaryPart
	local hc = hcModule()
	if not (root and mr and hc) then
		return false
	end
	-- v5: remember where you stood (on ground) so a bad hop / pull never leaves you in the void
	local safe = groundBelow(root.Position, 12) and root.CFrame or S.lastSafe
	if safe then
		S.lastSafe = safe
	end
	-- out of hook range: hop next to it, but only onto a spot with floor under it
	local d = (mr.Position - root.Position).Magnitude
	if d > S.hookRange then
		local spot = groundedSpotNear(mr.Position, root.Position)
		if not spot then
			return false, { Reason = 'NoGroundNearTarget' }
		end
		root.CFrame = CFrame.new(spot, Vector3.new(mr.Position.X, spot.Y, mr.Position.Z))
		root.AssemblyLinearVelocity = Vector3.zero
		task.wait(0.45)
	end
	local sk = svc.Skills
	local cdBase = 5
	pcall(function()
		cdBase = RS.Database.Skills[SKILL].Cooldown.Value
	end)
	local red = 0
	pcall(function()
		local b = ch.Entity.Buffs:FindFirstChild('SkillReduction')
		red = b and b.Value or 0
	end)
	local cd = cdBase + 0.3 -- server uses the full cooldown (a cast at the reduced 4.25s was ignored)
	local _ = red
	pcall(sk.SetCooldown, SKILL, cd)
	pcall(function() svc.UI.SkillUsed(SKILL, cd) end)
	sk.usingSkill = SKILL
	S.casting = true
	-- v6: Killaura on for the combo (you're right on the mob, so its hits land), back off after
	local kaToggle, kaWasOff
	if S.killauraDuringCast then
		local lib = G.SB2PlayerToolsLibrary or G.Library
		kaToggle = lib and lib.Toggles and lib.Toggles.AutoAttack
		if type(kaToggle) == 'table' and kaToggle.Value ~= true and type(kaToggle.SetValue) == 'function' then
			kaWasOff = true
			pcall(function() kaToggle:SetValue(true) end)
		end
	end
	local ok, res = pcall(hc.Run, { Character = ch, Target = m, RespectWalls = false }, svc)
	if kaWasOff and type(kaToggle) == 'table' and kaToggle.Value == true then
		pcall(function() kaToggle:SetValue(false) end)
	end
	S.casting = false
	S.castEndAt = os.clock()
	if sk.usingSkill == SKILL then
		sk.usingSkill = 'none'
	end
	unstickSkills()
	-- ended over nothing (pulled off an edge / onto a flying mob): put you back on solid ground
	task.wait(0.15)
	if root.Parent and not groundBelow(root.Position, 25) then
		rescue('no floor under you after the cast')
	end
	return ok, res
end

function S.set(on, keepFile)
	on = on == true
	S.token += 1
	S.on = on
	if not keepFile then
		pcall(writefile, FILE, on and 'true' or 'false')
	end
	if not on then
		S.status = 'off'
		return
	end
	local my = S.token
	-- v5 void guard: keep the last spot you stood on; falling 40+ studs below it puts you back
	task.spawn(function()
		while S.on and S.token == my do
			local ch = LP.Character
			local root = ch and ch:FindFirstChild('HumanoidRootPart')
			if root then
				if not S.casting and groundBelow(root.Position, 8) then
					S.lastSafe = root.CFrame
				elseif S.lastSafe and root.Position.Y < S.lastSafe.Position.Y - 40 then
					-- v8: only right after one of our casts, only over real void (no floor within
					-- 400 studs down), at most once per 3s and 3 per 30s. Anything else (floats,
					-- drops, other scripts moving you) is left alone.
					local now = os.clock()
					S.rescueLog = S.rescueLog or {}
					local recent = 0
					for _, t in ipairs(S.rescueLog) do
						if now - t < 30 then recent += 1 end
					end
					if now - (S.castEndAt or -1e9) < 8
						and not groundBelow(root.Position, 400)
						and now - (S.lastRescueAt or -1e9) > 3
						and recent < 3
					then
						S.lastRescueAt = now
						table.insert(S.rescueLog, now)
						if #S.rescueLog > 10 then table.remove(S.rescueLog, 1) end
						rescue('fell below the floor')
					end
				end
			end
			task.wait(0.15)
		end
	end)
	task.spawn(function()
		local last = -math.huge
		while S.on and S.token == my do
		local okLoop, errLoop = pcall(function()
			local svc = S.mode == 'normal' and services()
			if not owns() then
				S.status = "you don't own Hellfire Chains"
			elseif not S.strangers and strangersHere() then
				S.status = 'paused: stranger in server'
			elseif svc then
				unstickSkills()
				local ready, why = normalReady(svc)
				if not ready then
					if why ~= 'cooldown' then
						S.status = 'waiting: ' .. why
					end
				else
					local m = pick(S.goRange)
					if m then
						local hpBefore = hurtScore(m)
						local okc, res = castNormal(m, svc)
						S.casts += 1
						local reason = type(res) == 'table' and tostring(res.Reason) or tostring(res)
						S.status = ('cast #%d on %s (%s)'):format(S.casts, m.Name, reason)
						if m.Parent and hurtScore(m) >= hpBefore and hpBefore > 0 then
							S.skip[m] = os.clock() + 20 -- no damage: immune right now
						end
						task.wait(0.2)
					else
						S.status = ((S.bossOnly and 'no boss within %d studs') or 'no mob within %d studs'):format(S.goRange)
					end
				end
			elseif os.clock() - last >= S.interval then
				local m = pick()
				local went = false
				if not m and S.goTo then
					m = pick(S.goRange)
					went = m ~= nil
				end
				if m then
					last = os.clock()
					local ch = LP.Character
					local root = ch and ch:FindFirstChild('HumanoidRootPart')
					local mr = m:FindFirstChild('HumanoidRootPart') or m.PrimaryPart
					local home = root and root.CFrame
					local function stick()
						if root and mr and mr.Parent then
							root.CFrame = CFrame.new(mr.Position + mr.CFrame.LookVector * 5 + Vector3.new(0, 2, 0), mr.Position)
							root.AssemblyLinearVelocity = Vector3.zero
						end
					end
					if went then
						G.SB2HellfireHolding = true
						stick()
						task.wait(0.2)
					end
					local hpBefore = hurtScore(m)
					task.delay(3.4, function()
						-- no damage at all from a whole cast: it's immune right now, try others for 20s
						if m.Parent and hurtScore(m) >= hpBefore and hpBefore > 0 then
							S.skip[m] = os.clock() + 20
						end
					end)
					local ok = pcall(function()
						RS.Event:FireServer('Skills', { 'UseSkill', SKILL, {
							Target = m,
							TimeStarted = workspace:GetServerTimeNow(),
							CastId = Http:GenerateGUID(false),
						} })
					end)
					if ok then
						S.casts += 1
						S.status = ('cast #%d on %s%s'):format(S.casts, m.Name, went and ' (went to it)' or '')
					end
					if went then
						-- stay next to it through the swipes + kick (server checks range on every hit)
						local t0 = os.clock()
						while os.clock() - t0 < S.hold and S.on and S.token == my and m.Parent
							and (health(m) or 0) > 0 and m:GetAttribute('Died') ~= true
						do
							stick()
							task.wait()
						end
						if root and root.Parent and home then
							root.CFrame = home
							root.AssemblyLinearVelocity = Vector3.zero
						end
						G.SB2HellfireHolding = false
					end
				else
					S.status = S.goTo and ('no mob within %d studs'):format(S.goRange)
						or ('waiting for a mob within %d studs'):format(S.reach)
				end
			end
		end)
		if not okLoop then
			S.status = 'error (retrying): ' .. tostring(errLoop)
			S.casting = false
			G.SB2HellfireHolding = false
			task.wait(1)
		end
			task.wait(0.1)
		end
	end)
end

function S.saved()
	local ok, v = pcall(function()
		return isfile(FILE) and tostring(readfile(FILE)):gsub('%s+', '') == 'true'
	end)
	return ok and v == true
end

warn('[HellfireAura] loaded ' .. S.build)
