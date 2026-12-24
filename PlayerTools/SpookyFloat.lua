--[[
	PlayerTools/SpookyFloat.lua  (spooky-float-v18-deadcheck)

	Spooky Dungeon only. Floats you HEIGHT studs (default 150) above the current group of
	mobs and teleports (v7; glides if teleport = false) to the next group as it spawns. With no mobs alive it holds you in
	the air where you are until the next group appears.
	Noclip is on while it's moving/holding you (walls and ceilings don't stop it) and your
	collisions come back when it's off or paused for a non-whitelisted player.
	v4: Terror (the boss) gets priority: when it spawns you TELEPORT straight above it (no
	glide) and stay there. You're also kept TENTACLE_AVOID studs sideways from any Primordial
	Tentacle, and lifted out of the boss's line attacks (the 'Box' parts) so you never sit in one.
	v5: during the boss: masks (Cursed Visage) up -> teleport above the nearest mask; tentacles
	hittable (Immortal off) -> above the nearest tentacle; otherwise above Terror.

	  getgenv().SB2SpookyFloat.set(true/false)
	  getgenv().SB2SpookyFloat.height = 14   -- studs above the mobs
	  getgenv().SB2SpookyFloat.speed = 120    -- glide speed, studs/second (only when teleport = false)
	  getgenv().SB2SpookyFloat.teleport = true -- v7: teleport to each group (default)
]]
local VERSION = 'spooky-float-v18-deadcheck'
local SPOOKY_PLACE = 90146846345660
local GROUP_RADIUS = 70 -- mobs within this of the group's centre count as one group
local BOSS_PATTERN = 'Terror' -- boss name: snap above it, ignore other groups while it lives
local TENTACLE_PATTERN = 'Tentacle'
local TENTACLE_AVOID = 90 -- keep at least this far sideways from tentacles
local BOX_MARGIN = 12 -- clearance over the top of a line attack box
local SNAP_DIST = 40 -- farther than this from the boss goal = teleport, not glide

local G = getgenv()
if type(G.SB2SpookyFloat) == 'table' and type(G.SB2SpookyFloat.unload) == 'function' then
	pcall(G.SB2SpookyFloat.unload)
end

local Players = game:GetService('Players')
local RunService = game:GetService('RunService')
local LP = Players.LocalPlayer

local S = {
	on = false,
	height = 14,
	speed = 120,
	teleport = true, -- v7: teleport to each new group instead of gliding
	boxDelay = 4, -- v10: seconds a line box is up before dodging it (it fires ~5s in)
	under = false, -- v13: under the floor turned off (hits still reach there); sit above instead
	underDepth = 3, -- studs below the floor
	underMax = 20, -- never more than this far below the target's centre (floating masks)
	bossHeight = 4, -- studs above Terror / hittable tentacles (v10/v11 value)
	lure = false, -- v9: pull Terror out of tentacle reach, then drop onto him; in/out on tentacles
	lureHeight = 35, -- studs above the lure spot while he walks over
	lureMargin = 25, -- how far past the tentacle reach the lure spot is
	lureGiveUp = 8, -- seconds before giving up on a lure (he's following someone else)
	lurePause = 6, -- seconds of the old behaviour before trying again
	tentIn = 3, -- seconds on a hittable tentacle
	tentOut = 0, -- seconds out of its reach (0 = stay on it; tentacle hits do not matter)
	version = VERSION,
}
local lure -- v9 Terror lure state
local tentCycle -- v9 tentacle in/out clock
G.SB2SpookyFloat = S

local anchor -- centre of the group we're on (Vector3), nil = pick the nearest
local holdPos -- where to hold when there are no mobs

-- Same check PlayerTools uses: any player not on the whitelist in this server.
local strangerAt, strangerNow = 0, false
local function strangersPresent()
	local now = os.clock()
	if now - strangerAt > 0.5 then
		strangerAt = now
		local ok, v = pcall(function()
			if G.SB2StrangerCombatLock == true then
				return true
			end
			local f = G.SB2OtherPlayersPresent
			return type(f) == 'function' and f() == true
		end)
		strangerNow = ok and v == true
	end
	return strangerNow
end

-- Noclip: turn off collisions on your character while the float drives it; remember
-- what each part had so it can be put back exactly.
local NOCLIP_ATTR = 'SB2SpookyCol'
local noclipOn = false
local function setNoclip(on)
	local ch = LP.Character
	if on then
		if noclipOn then
			return -- already on; Stepped keeps it applied
		end
		noclipOn = true
		if ch then
			for _, p in ipairs(ch:GetDescendants()) do
				if p:IsA('BasePart') and p.CanCollide then
					if p:GetAttribute(NOCLIP_ATTR) == nil then
						p:SetAttribute(NOCLIP_ATTR, true)
					end
					p.CanCollide = false
				end
			end
		end
	elseif noclipOn then
		noclipOn = false
		if ch then
			for _, p in ipairs(ch:GetDescendants()) do
				if p:IsA('BasePart') and p:GetAttribute(NOCLIP_ATTR) ~= nil then
					p.CanCollide = p:GetAttribute(NOCLIP_ATTR) == true
					p:SetAttribute(NOCLIP_ATTR, nil)
				end
			end
		end
	end
end

-- v13: floor height under a point (ignores you and the mobs), cached briefly
local groundCache = {}
local function groundY(pos)
	local key = math.floor(pos.X / 4) .. ',' .. math.floor(pos.Z / 4)
	local c = groundCache[key]
	local now = os.clock()
	if c and now - c.t < 2 then
		return c.y
	end
	local y
	pcall(function()
		local rp = RaycastParams.new()
		rp.FilterType = Enum.RaycastFilterType.Exclude
		local ex = { workspace:FindFirstChild('Mobs') }
		if LP.Character then
			ex[#ex + 1] = LP.Character
		end
		for _, pl in ipairs(Players:GetPlayers()) do
			if pl.Character then
				ex[#ex + 1] = pl.Character
			end
		end
		rp.FilterDescendantsInstances = ex
		local r = workspace:Raycast(pos + Vector3.new(0, 4, 0), Vector3.new(0, -300, 0), rp)
		y = r and r.Position.Y
	end)
	if next(groundCache) and math.random() < 0.01 then
		groundCache = {}
	end
	groundCache[key] = { y = y, t = now }
	return y
end
local function underGoal(focus)
	local g = groundY(focus)
	if not g then
		return focus + Vector3.new(0, tonumber(S.bossHeight) or 4, 0)
	end
	local y = math.max(g - (tonumber(S.underDepth) or 3), focus.Y - (tonumber(S.underMax) or 20))
	return Vector3.new(focus.X, y, focus.Z)
end

local function rootPart()
	local ch = LP.Character
	return ch and ch:FindFirstChild('HumanoidRootPart')
end

local function aliveMobs()
	local out = {}
	local folder = workspace:FindFirstChild('Mobs')
	if not folder then
		return out
	end
	for _, m in ipairs(folder:GetChildren()) do
		if m:IsA('Model') then
			local e = m:FindFirstChild('Entity')
			local hp = e and e:FindFirstChild('Health')
			local r = m:FindFirstChild('HumanoidRootPart')
			-- v18: a killed mob keeps its health value and stays ~4s with Died = true; skip it at once
			local died = m:GetAttribute('Died') == true or (e and e:GetAttribute('Died') == true)
			if r and not died and hp and tonumber(hp.Value) and hp.Value > 0 then
				out[#out + 1] = r.Position
				if m.Name:find(BOSS_PATTERN, 1, true) then
					out.boss = r.Position
				elseif m.Name:find('Visage', 1, true) then
					out.masks = out.masks or {}
					table.insert(out.masks, r.Position)
				elseif m.Name:find(TENTACLE_PATTERN, 1, true) then
					out.tentacles = out.tentacles or {}
					table.insert(out.tentacles, r.Position)
					local im = e:FindFirstChild('Immortal')
					if not (im and (not im:IsA('ValueBase') or im.Value == true)) then
						out.hitTentacles = out.hitTentacles or {}
						table.insert(out.hitTentacles, r.Position)
					end
				end
			end
		end
	end
	return out
end

local function flat(v)
	return Vector3.new(v.X, 0, v.Z)
end

-- Centre of the group around `near` (mobs within GROUP_RADIUS of it).
local function groupCentre(mobs, near)
	local sum, n = Vector3.zero, 0
	for _, p in ipairs(mobs) do
		if (flat(p) - flat(near)).Magnitude <= GROUP_RADIUS then
			sum += p
			n += 1
		end
	end
	if n == 0 then
		return nil
	end
	return sum / n
end

local function nearest(mobs, from)
	local best, bd = nil, math.huge
	for _, p in ipairs(mobs) do
		local d = (flat(p) - flat(from)).Magnitude
		if d < bd then
			best, bd = p, d
		end
	end
	return best
end

-- The boss's line attacks: big 'Box' parts straight under workspace (100x100x370).
-- v10: a line box is a warning; the attack fires a few seconds later. Only dodge once a box
-- has been up S.boxDelay seconds, so you stay on the mob for the warning time.
local boxSeen = setmetatable({}, { __mode = 'k' })
local function dangerBoxes()
	local out = {}
	local now = os.clock()
	for _, c in ipairs(workspace:GetChildren()) do
		if c.Name == 'Box' and c:IsA('BasePart') then
			local sz = c.Size
			if math.max(sz.X, sz.Y, sz.Z) >= 60 then
				if not boxSeen[c] then
					boxSeen[c] = now
					c.AncestryChanged:Once(function()
						local life = getgenv().SB2BoxLife or {}
						getgenv().SB2BoxLife = life
						life[#life + 1] = math.floor((os.clock() - now) * 10) / 10
						if #life > 30 then table.remove(life, 1) end
					end)
				end
				if now - boxSeen[c] >= (tonumber(S.boxDelay) or 4) then
					out[#out + 1] = c
				end
			end
		end
	end
	return out
end

-- Lift `p` above any line box whose footprint it is in (oriented, with margin).
local function clearOfBoxes(p, boxes)
	for _ = 1, 3 do
		local moved = false
		for _, b in ipairs(boxes) do
			local lp = b.CFrame:PointToObjectSpace(p)
			local h = b.Size / 2 + Vector3.new(BOX_MARGIN, BOX_MARGIN, BOX_MARGIN)
			if math.abs(lp.X) <= h.X and math.abs(lp.Y) <= h.Y and math.abs(lp.Z) <= h.Z then
				-- top = highest corner Y of the box
				local top = b.Position.Y + (math.abs(b.CFrame.RightVector.Y) * b.Size.X
					+ math.abs(b.CFrame.UpVector.Y) * b.Size.Y + math.abs(b.CFrame.LookVector.Y) * b.Size.Z) / 2
				p = Vector3.new(p.X, top + BOX_MARGIN + 1, p.Z)
				moved = true
			end
		end
		if not moved then
			break
		end
	end
	return p
end

-- v15: every boss hit is a one-shot (100 HP) and each death costs 10s of the run timer.
-- Dodge the telegraphs: 'Indicator' parts inside 'Circle' / 'Box' warnings and the
-- EffectHitbox / Circle hit parts. Step sideways out of the footprint, come straight back after.
local TELE_MARGIN = 6
local teleParts = setmetatable({}, { __mode = 'k' })
local function isTele(d)
	if not d:IsA('BasePart') then
		return false
	end
	local n, pn = d.Name, d.Parent and d.Parent.Name
	if n == 'Indicator' and (pn == 'Circle' or pn == 'Box') then
		return true
	end
	if (n == 'EffectHitbox' or n == 'Circle') and d.Parent == workspace then
		return true
	end
	if n == 'Box' and d.Parent == workspace and math.max(d.Size.X, d.Size.Z) >= 60 then
		return true
	end
	return false
end
for _, d in ipairs(workspace:GetDescendants()) do
	if isTele(d) then
		teleParts[d] = true
	end
end
local teleConn = workspace.DescendantAdded:Connect(function(d)
	if isTele(d) then
		teleParts[d] = true
	end
end)
S.dodges = 0
local function clearOfTelegraphs(p)
	if S.dodge == false then
		return p
	end
	for _ = 1, 4 do
		local moved = false
		for part in pairs(teleParts) do
			if not part.Parent then
				teleParts[part] = nil
			else
				local cf, sz = part.CFrame, part.Size
				local isCircle = part.Name == 'Circle' or (part.Parent and part.Parent.Name == 'Circle')
					or part.Name == 'EffectHitbox'
				if isCircle then
					local r = math.max(sz.X, sz.Z) / 2 + TELE_MARGIN
					local d = Vector3.new(p.X - cf.X, 0, p.Z - cf.Z)
					if d.Magnitude < r then
						local dir = d.Magnitude > 0.5 and d.Unit or Vector3.new(1, 0, 0)
						p = Vector3.new(cf.X + dir.X * r, p.Y, cf.Z + dir.Z * r)
						moved = true
					end
				else
					local lp = cf:PointToObjectSpace(Vector3.new(p.X, cf.Y, p.Z))
					local hx, hz = sz.X / 2 + TELE_MARGIN, sz.Z / 2 + TELE_MARGIN
					if math.abs(lp.X) < hx and math.abs(lp.Z) < hz then
						-- leave through the nearest side
						local ex, ez = hx - math.abs(lp.X), hz - math.abs(lp.Z)
						local np
						if ex < ez then
							np = Vector3.new((lp.X >= 0 and 1 or -1) * hx, lp.Y, lp.Z)
						else
							np = Vector3.new(lp.X, lp.Y, (lp.Z >= 0 and 1 or -1) * hz)
						end
						local w = cf:PointToWorldSpace(np)
						p = Vector3.new(w.X, p.Y, w.Z)
						moved = true
					end
				end
			end
		end
		if not moved then
			break
		end
		S.dodging = os.clock()
	end
	return p
end

-- Push `p` sideways so it's at least TENTACLE_AVOID from every tentacle.
local function clearOfTentacles(p, tents)
	if not tents then
		return p
	end
	for _ = 1, 3 do
		for _, t in ipairs(tents) do
			local d = flat(p) - flat(t)
			if d.Magnitude < TENTACLE_AVOID then
				local dir = d.Magnitude > 0.5 and d.Unit or Vector3.new(1, 0, 0)
				local np = flat(t) + dir * TENTACLE_AVOID
				p = Vector3.new(np.X, p.Y, np.Z)
			end
		end
	end
	return p
end

local conn = RunService.Heartbeat:Connect(function(dt)
	if not S.on or game.PlaceId ~= SPOOKY_PLACE then
		setNoclip(false)
		return
	end
	if strangersPresent() then
		anchor, holdPos = nil, nil
		setNoclip(false)
		return -- hand movement back while a stranger is here
	end
	local hrp = rootPart()
	if not hrp then
		anchor, holdPos = nil, nil
		return
	end
	local mobs = aliveMobs()
	local goal
	local snap = false
	local avoidTentacles = true
	local onTerror = false
	if mobs.boss or mobs.masks or mobs.hitTentacles then
		-- Boss fight: masks first, then hittable tentacles, else Terror. Teleport, don't glide.
		local focus
		local lift = S.height
		onTerror = false
		if mobs.masks then
			focus = nearest(mobs.masks, hrp.Position)
			lure = nil
		elseif mobs.hitTentacles then
			focus = nearest(mobs.hitTentacles, hrp.Position)
			avoidTentacles = false
			lure = nil
			-- v11: respawn is instant, so just sit low on the tentacle and keep hitting (no box lift)
			lift = tonumber(S.bossHeight) or 4
			onTerror = true
			-- v9: in and out of the tentacle's reach (S.tentIn s on it, S.tentOut s away) so
			-- short-range weapons get hits in without sitting in its attacks the whole time.
			if S.lure ~= false then
				local now = os.clock()
				tentCycle = tentCycle or now
				local t = (now - tentCycle) % (S.tentIn + S.tentOut)
				if t >= S.tentIn then
					focus = clearOfTentacles(focus, mobs.tentacles)
					avoidTentacles = true
				end
			end
		else
			focus = mobs.boss
			tentCycle = nil
			-- v10: sit low right on Terror (no tentacle push, no box lift) so short-range weapons hit him
			lift = tonumber(S.bossHeight) or 4
			avoidTentacles = false
			onTerror = true
			-- v9 lure: Terror follows a player. While he's in tentacle reach, hover a little above
			-- the nearest spot out of their reach so he walks after you; once he's out, drop down
			-- onto him (S.height) so M1 / short-range skills hit. Gives up for a while if he
			-- won't follow (he may be chasing someone else).
			if S.lure ~= false and mobs.tentacles then
				local now = os.clock()
				local function inReach(p)
					for _, t in ipairs(mobs.tentacles) do
						if (flat(p) - flat(t)).Magnitude < TENTACLE_AVOID then
							return true
						end
					end
					return false
				end
				if lure and lure.pauseUntil and now < lure.pauseUntil then
					-- not following: old behaviour (above him, pushed out of tentacle reach)
				elseif inReach(focus) then
					lure = lure or { since = now }
					if now - lure.since > S.lureGiveUp then
						lure.pauseUntil = now + S.lurePause
						lure.since = now + S.lurePause
					else
						local spot = focus
						for _ = 1, 3 do
							spot = clearOfTentacles(spot, mobs.tentacles)
						end
						-- a bit past the edge so he ends up clear, not on it
						local away = flat(spot) - flat(focus)
						if away.Magnitude > 0.5 then
							spot = spot + away.Unit * S.lureMargin
						end
						focus = Vector3.new(spot.X, focus.Y, spot.Z)
						lift = S.lureHeight
						S.luring = true
					end
				else
					lure = nil
					avoidTentacles = false -- he's clear: sit right on him
				end
			end
		end
		if lift ~= S.lureHeight then
			S.luring = false
		end
		anchor = focus
		goal = focus + Vector3.new(0, lift, 0)
		if S.under ~= false and lift ~= S.lureHeight then
			goal = underGoal(focus)
		end
		holdPos = nil
		snap = true
		S.focus = focus
	elseif #mobs > 0 then
		local centre = anchor and groupCentre(mobs, anchor)
		if not centre then
			-- current group is dead: move on to the nearest live group
			local seed = nearest(mobs, hrp.Position)
			centre = groupCentre(mobs, seed)
		end
		anchor = centre
		goal = centre + Vector3.new(0, S.height, 0)
		if S.under ~= false then
			goal = underGoal(centre)
		end
		holdPos = nil
	else
		anchor = nil
		holdPos = holdPos or hrp.Position
		goal = holdPos
	end

	if avoidTentacles and not mobs.masks then
		goal = clearOfTentacles(goal, mobs.tentacles)
	end
	-- v8: only lift out of 'Box' line attacks during the Terror fight (boss or tentacles up);
	-- normal mobs' big Box parts were lifting you above the usual height.
	local boxes = (not onTerror and (mobs.boss or mobs.tentacles)) and dangerBoxes() or {}
	goal = clearOfBoxes(goal, boxes)
	-- v17: attack-warning dodge removed entirely (it kept you off the mobs); always stay on and hit

	local pos = hrp.Position
	local delta = goal - pos
	local dist = delta.Magnitude
	local step = math.max(1, tonumber(S.speed) or 120) * dt
	local newPos
	if dist <= step or (snap and dist > SNAP_DIST) or S.teleport ~= false then
		-- v7: teleport straight to the goal (default). S.teleport = false brings the glide back.
		newPos = goal
	else
		newPos = pos + delta.Unit * step
		-- never glide through a line box: if this step lands in one, go straight to the goal
		if #boxes > 0 and clearOfBoxes(newPos, boxes) ~= newPos then
			newPos = goal
		end
	end
	S.last = { goal = goal, boss = mobs.boss ~= nil, boxes = #boxes }
	local look = hrp.CFrame.LookVector
	look = Vector3.new(look.X, 0, look.Z)
	if look.Magnitude < 0.01 then
		look = Vector3.new(0, 0, -1)
	end
	setNoclip(true)
	hrp.CFrame = CFrame.lookAt(newPos, newPos + look)
	hrp.AssemblyLinearVelocity = Vector3.zero
	hrp.AssemblyAngularVelocity = Vector3.zero
end)

local stepConn = RunService.Stepped:Connect(function()
	if noclipOn then
		local ch = LP.Character
		if ch then
			for _, p in ipairs(ch:GetDescendants()) do
				if p:IsA('BasePart') and p.CanCollide then
					if p:GetAttribute(NOCLIP_ATTR) == nil then
						p:SetAttribute(NOCLIP_ATTR, true)
					end
					p.CanCollide = false
				end
			end
		end
	end
end)

function S.set(on)
	if on == true then
		strangerAt = 0 -- fresh check
		if strangersPresent() then
			warn('[SpookyFloat] not turning on: non-whitelist player in server')
			on = false
		end
	end
	S.on = on == true
	anchor, holdPos = nil, nil
	if not S.on then
		setNoclip(false)
		-- let gravity take over again cleanly
		local hrp = rootPart()
		if hrp then
			hrp.AssemblyLinearVelocity = Vector3.zero
		end
	end
	return S.on
end

function S.unload()
	S.on = false
	setNoclip(false)
	pcall(function()
		conn:Disconnect()
		stepConn:Disconnect()
		teleConn:Disconnect()
	end)
end

print('[SpookyFloat] loaded ' .. VERSION)
return S
