--[[
	PlayerTools/SpookyFloat.lua  (spooky-float-v8-bosslift)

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
	  getgenv().SB2SpookyFloat.height = 150   -- studs above the mobs
	  getgenv().SB2SpookyFloat.speed = 120    -- glide speed, studs/second (only when teleport = false)
	  getgenv().SB2SpookyFloat.teleport = true -- v7: teleport to each group (default)
]]
if game:GetService('Players').LocalPlayer.Name ~= 'NickB926' then
	return
end

local VERSION = 'spooky-float-v8-bosslift'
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
	height = 150,
	speed = 120,
	teleport = true, -- v7: teleport to each new group instead of gliding
	version = VERSION,
}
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
			if r and hp and tonumber(hp.Value) and hp.Value > 0 then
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
local function dangerBoxes()
	local out = {}
	for _, c in ipairs(workspace:GetChildren()) do
		if c.Name == 'Box' and c:IsA('BasePart') then
			local sz = c.Size
			if math.max(sz.X, sz.Y, sz.Z) >= 60 then
				out[#out + 1] = c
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
	if mobs.boss or mobs.masks or mobs.hitTentacles then
		-- Boss fight: masks first, then hittable tentacles, else Terror. Teleport, don't glide.
		local focus
		if mobs.masks then
			focus = nearest(mobs.masks, hrp.Position)
		elseif mobs.hitTentacles then
			focus = nearest(mobs.hitTentacles, hrp.Position)
			avoidTentacles = false
		else
			focus = mobs.boss
		end
		anchor = focus
		goal = focus + Vector3.new(0, S.height, 0)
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
	local boxes = (mobs.boss or mobs.tentacles) and dangerBoxes() or {}
	goal = clearOfBoxes(goal, boxes)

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
	end)
end

print('[SpookyFloat] loaded ' .. VERSION)
return S
