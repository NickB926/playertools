--!nocheck
--[[
	BossAttackMarkers.lua — draws where boss attacks land, from the server's own skill messages
	(ReplicatedStorage.ReplicateSkill), so a marker shows even when the game doesn't draw the attack.

	Aeganatos, The Sunken Sovereign (Atlantis):
	  'Circle' part tagged EnemySkillHitbox          -> orange circle that fills up and trails its
	                                                    player: the geyser lands where they were
	                                                    ~2s before it erupts, and the charge length
	                                                    varies (3.8-6.7s), so at any moment the
	                                                    circle is where it would land right now
	  OceanGyzer.CreateGyzer(position, seconds)      -> red circle + column until it ends
	  OmegaWave.FireWave(start, distance)            -> red lane + a wall moving with the wave
	Only on your screen: the parts can't be touched, clicked or stood on.

	getgenv().SB2BossAttackMarkers.set(on) / .unload()
]]
local G = getgenv()
if type(G.SB2BossAttackMarkers) == 'table' and G.SB2BossAttackMarkers.unload then
	pcall(G.SB2BossAttackMarkers.unload)
end

local RunService = game:GetService('RunService')
local Debris = game:GetService('Debris')
local S = { on = false, build = 'boss-attack-markers-v7-trail', drawn = 0 }
G.SB2BossAttackMarkers = S

-- The game's circle is 40 wide, but the 85,000 ticks kept landing until ~43 studs from the
-- geyser (measured Dec 23), so the 40 is its radius. A bit extra for lag.
local GEYSER_RADIUS = 45
local GEYSER_WARN = 5.8 -- the circle is full after this long; the geyser can come from 3.8s
local GEYSER_LAG = 2 -- it lands where the player was this long before it erupts (measured Dec 23)
local GEYSER_HEIGHT = 10
local GEYSER_EXTRA = 0.5
local WAVE_SIZE = Vector3.new(95, 37.3, 100.7) -- the wave part in the game's OmegaWave module
local WAVE_SECONDS = 3.5
local RED = Color3.fromRGB(255, 40, 40)
local ORANGE = Color3.fromRGB(255, 100, 0)
local CollectionService = game:GetService('CollectionService')

local conn, folder
local live = {}
local warns = {} -- [hitbox] = { pos, done() }

local function holder()
	if not folder or not folder.Parent then
		folder = Instance.new('Folder')
		folder.Name = 'SB2BossAttackMarkers'
		folder.Parent = workspace.CurrentCamera
	end
	return folder
end

local function part(shape, size, cf, transparency)
	local p = Instance.new('Part')
	p.Name = 'Marker'
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	p.Material = Enum.Material.Neon
	p.Color = RED
	p.Transparency = transparency
	p.Shape = shape
	p.Size = size
	p.CFrame = cf
	p.Parent = holder()
	return p
end

local function outline(p)
	local b = Instance.new('SelectionBox')
	b.Adornee = p
	b.Color3 = RED
	b.LineThickness = 0.25
	b.Parent = p
end

-- A solid edge around a geyser disc. It is attached to the disc, so it always lines up with it
-- and stays exactly as long as it does.
local function edge(disc, color)
	local e = Instance.new('CylinderHandleAdornment')
	e.Name = 'Edge'
	e.Color3 = color
	e.Transparency = 0
	e.Height = 1.6
	e.Radius = GEYSER_RADIUS
	e.InnerRadius = GEYSER_RADIUS - 1.2
	e.CFrame = CFrame.Angles(0, math.rad(90), 0) -- the disc lies along X
	e.Adornee = disc
	e.Parent = disc
end

-- The living player closest to where a warning starts: that is who the geyser follows.
local function targetAt(pos)
	local best, bestD
	for _, plr in ipairs(game:GetService('Players'):GetPlayers()) do
		local root = plr.Character and plr.Character:FindFirstChild('HumanoidRootPart')
		if root then
			local d = ((root.Position - pos) * Vector3.new(1, 0, 1)).Magnitude
			if d < 25 and (not bestD or d < bestD) then
				best, bestD = root, d
			end
		end
	end
	return best
end
S._targetAt = targetAt

local function geyser(pos, seconds)
	-- the warning for this geyser has done its job
	local best, bestD
	for _, warn_ in pairs(warns) do
		local d = ((warn_.pos - pos) * Vector3.new(1, 0, 1)).Magnitude
		if d < 60 and (not bestD or d < bestD) then
			best, bestD = warn_, d
		end
	end
	if best then
		S.lastMiss = bestD -- how far off the orange circle was
		best.done()
	end
	local life = (tonumber(seconds) or 3) + GEYSER_EXTRA
	local flat = CFrame.new(pos) * CFrame.Angles(0, 0, math.rad(90)) -- cylinders lie on X
	local disc = part(Enum.PartType.Cylinder, Vector3.new(1, GEYSER_RADIUS * 2, GEYSER_RADIUS * 2), flat, 0.45)
	local column = part(
		Enum.PartType.Cylinder,
		Vector3.new(GEYSER_HEIGHT, GEYSER_RADIUS * 2, GEYSER_RADIUS * 2),
		flat + Vector3.new(0, GEYSER_HEIGHT / 2, 0),
		0.88
	)
	edge(disc, RED)
	Debris:AddItem(disc, life)
	Debris:AddItem(column, life)
end

local function wave(root, start, distance)
	local cf = root.CFrame.Rotation + start
	local dir = cf.LookVector
	distance = tonumber(distance) or 300
	local length = distance + WAVE_SIZE.Z
	local lane = part(Enum.PartType.Block, Vector3.new(WAVE_SIZE.X, 1, length), cf + dir * (length / 2), 0.7)
	outline(lane)
	local from = cf + dir * (WAVE_SIZE.Z / 2)
	local wall = part(Enum.PartType.Block, WAVE_SIZE, from, 0.75)
	outline(wall)
	local began = os.clock()
	live[wall] = function()
		local t = (os.clock() - began) / WAVE_SECONDS
		if t >= 1 or not wall.Parent then
			live[wall] = nil
			wall:Destroy()
			lane:Destroy()
			return
		end
		wall.CFrame = from + dir * (distance * t)
	end
end

local function aegHere()
	local mobs = workspace:FindFirstChild('Mobs')
	for _, m in ipairs(mobs and mobs:GetChildren() or {}) do
		if string.find(m.Name, 'Aeganatos', 1, true) then
			return true
		end
	end
	return false
end

-- The geyser's real hitbox, seconds before it erupts. Follows it until the game removes it.
local function warnCircle(hit)
	if not hit:IsA('BasePart') or hit.Name ~= 'Circle' or live[hit] or not aegHere() then
		return
	end
	local w = GEYSER_RADIUS * 2
	local turn = CFrame.Angles(0, 0, math.rad(90))
	local disc = part(Enum.PartType.Cylinder, Vector3.new(1, w, w), hit.CFrame, 0.75)
	local fill = part(Enum.PartType.Cylinder, Vector3.new(1.3, 1, 1), hit.CFrame, 0.35)
	local column = part(Enum.PartType.Cylinder, Vector3.new(GEYSER_HEIGHT, w, w), hit.CFrame, 0.9)
	disc.Color, fill.Color, column.Color = ORANGE, ORANGE, ORANGE
	edge(disc, ORANGE)
	S.drawn += 1
	local began = os.clock()
	local half = hit.Size.Y / 2
	local rec = { pos = hit.Position }
	local target = targetAt(hit.Position) -- a respawn makes a new root, so a dead target stops moving it
	local trail, seen = {}, 1 -- where the target has been: { time, position }
	rec.done = function()
		live[hit], warns[hit] = nil, nil
		disc:Destroy()
		fill:Destroy()
		column:Destroy()
	end
	warns[hit] = rec
	live[hit] = function()
		local t = os.clock() - began
		if t > GEYSER_WARN + 2 then
			rec.done()
			return
		end
		if target and target.Parent then
			trail[#trail + 1] = { t, target.Position }
		end
		while trail[seen + 1] and trail[seen + 1][1] <= t - GEYSER_LAG do
			seen += 1
		end
		if trail[seen] and trail[seen][1] <= t - GEYSER_LAG then
			local was = trail[seen][2]
			rec.pos = Vector3.new(was.X, rec.pos.Y, was.Z)
		end
		-- the hitbox is 100 tall and centred ~50 above the floor
		local base = CFrame.new(rec.pos - Vector3.new(0, half - 0.6, 0)) * turn
		local f = math.max(1, w * math.min(t / GEYSER_WARN, 1))
		disc.CFrame = base
		fill.CFrame = base
		fill.Size = Vector3.new(1.3, f, f)
		column.CFrame = base + Vector3.new(0, GEYSER_HEIGHT / 2, 0)
	end
end
S._testCircle = warnCircle

local handlers = {
	OceanGyzer = function(enemy, method, pos, seconds)
		if method == 'CreateGyzer' and typeof(pos) == 'Vector3' then
			geyser(pos, seconds)
			return true
		end
	end,
	OmegaWave = function(enemy, method, start, distance)
		local root = enemy:FindFirstChild('HumanoidRootPart')
		if method == 'FireWave' and root and typeof(start) == 'Vector3' then
			wave(root, start, distance)
			return true
		end
	end,
}

local stepConn, tagConn
local function onSkill(enemy, phase, skill, ...)
	local h = phase == 'RunPhase' and handlers[skill]
	if not h or typeof(enemy) ~= 'Instance' then
		return
	end
	local ok, drew = pcall(h, enemy, ...)
	if ok and drew then
		S.drawn += 1
	elseif not ok then
		S.lastError = tostring(drew)
	end
end
S._test = onSkill

function S.set(on)
	on = on == true
	if on == S.on then
		return
	end
	S.on = on
	if on then
		conn = game:GetService('ReplicatedStorage'):WaitForChild('ReplicateSkill').OnClientEvent:Connect(onSkill)
		tagConn = CollectionService:GetInstanceAddedSignal('EnemySkillHitbox'):Connect(function(hit)
			local ok, err = pcall(warnCircle, hit)
			if not ok then
				S.lastError = tostring(err)
			end
		end)
		stepConn = RunService.Heartbeat:Connect(function()
			for _, fn in pairs(live) do
				fn()
			end
		end)
	else
		if conn then
			conn:Disconnect()
		end
		if stepConn then
			stepConn:Disconnect()
		end
		if tagConn then
			tagConn:Disconnect()
		end
		conn, stepConn, tagConn = nil, nil, nil
		table.clear(live)
		table.clear(warns)
		if folder then
			folder:Destroy()
			folder = nil
		end
	end
end

function S.unload()
	S.set(false)
end

return S
