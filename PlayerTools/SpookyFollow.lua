-- SpookyFollow: in a Spooky Dungeon run, keep this account next to the other (whitelisted) players.
-- In Terror's area it stands back (S.terrorDist) and does not run off after someone who died and
-- respawned at the start.
local G = getgenv()
if type(G.SB2SpookyFollow) == 'table' and G.SB2SpookyFollow.unload then
	pcall(G.SB2SpookyFollow.unload)
end
local Players = game:GetService('Players')
local RunService = game:GetService('RunService')
local LP = Players.LocalPlayer
local SPOOKY, TERROR_AREA = 90146846345660, 15
local S = { on = false, build = 'spooky-follow-v1', terrorDist = 60, moves = 0, status = 'off' }
G.SB2SpookyFollow = S
local conn, target, hoverCF

local function rootOf(p)
	local c = p.Character
	local h = c and c:FindFirstChildOfClass('Humanoid')
	local r = c and c:FindFirstChild('HumanoidRootPart')
	return h and h.Health > 0 and r or nil
end
local function flat(a, b)
	return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude
end
local function groundUnder(p)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local skip = {}
	for _, n in ipairs({ 'Characters', 'Mobs', 'CharacterItems', 'HitEffects', 'MobSpawnEffects' }) do
		skip[#skip + 1] = workspace:FindFirstChild(n)
	end
	for _, p2 in ipairs(Players:GetPlayers()) do
		if p2.Character then
			skip[#skip + 1] = p2.Character
		end
	end
	params.FilterDescendantsInstances = skip
	params.RespectCanCollide = true
	local hit = workspace:Raycast(p + Vector3.new(0, 4, 0), Vector3.new(0, -44, 0), params)
	return hit and hit.Position or nil
end
local function terrorPos()
	local f = workspace:FindFirstChild('Mobs')
	for _, m in ipairs(f and f:GetChildren() or {}) do
		if string.find(m.Name, '^Terror Incarn') then
			local r = m:FindFirstChild('HumanoidRootPart')
			return r and r.Position
		end
	end
end
local function pick(me, inTerror)
	local boss = inTerror and terrorPos() or nil
	local list = {}
	for _, p in ipairs(Players:GetPlayers()) do
		local r = p ~= LP and rootOf(p)
		local allowed = G.SB2ABIgnoreWhitelist == true or type(G.SB2IsOwnAltId) ~= 'function' or G.SB2IsOwnAltId(p.UserId) == true
		if r and allowed and r.Position.Y > -450 and not (boss and (r.Position - boss).Magnitude > 400) then
			list[#list + 1] = { p = p, r = r }
		end
	end
	if #list == 0 then
		return nil
	end
	for _, x in ipairs(list) do
		if x.p == target then
			return x.r
		end
	end
	-- whoever has the most company, then the closest
	table.sort(list, function(a, b)
		local na, nb = 0, 0
		for _, y in ipairs(list) do
			na += (y.r.Position - a.r.Position).Magnitude < 60 and 1 or 0
			nb += (y.r.Position - b.r.Position).Magnitude < 60 and 1 or 0
		end
		if na ~= nb then
			return na > nb
		end
		return (a.r.Position - me.Position).Magnitude < (b.r.Position - me.Position).Magnitude
	end)
	target = list[1].p
	return list[1].r
end
local function spotFor(tp, me, dist)
	local dir = Vector3.new(me.Position.X - tp.X, 0, me.Position.Z - tp.Z)
	dir = dir.Magnitude > 1 and dir.Unit or Vector3.new(1, 0, 0)
	for _, d in ipairs({ dist, dist * 0.6, 5 }) do
		for _, deg in ipairs({ 0, 45, -45, 90, -90, 135, -135, 180 }) do
			local p = tp + (CFrame.Angles(0, math.rad(deg), 0) * dir) * d
			local g = groundUnder(p)
			if g then
				return g + Vector3.new(0, 3.2, 0), true
			end
		end
	end
	return tp + dir * 4, false
end
local last = 0
local function step()
	local me = rootOf(LP)
	if not me or tonumber(game.PlaceId) ~= SPOOKY or workspace:GetAttribute('DungeonTimeLimitFormatted') == nil then
		hoverCF, target, S.status = nil, nil, 'waiting for a run'
		return
	end
	if hoverCF then -- no floor there: hold still instead of falling into the void
		me.CFrame = hoverCF
		me.AssemblyLinearVelocity = Vector3.zero
	end
	if os.clock() - last < 0.15 then
		return
	end
	last = os.clock()
	local inTerror = (tonumber(workspace:GetAttribute('CurrentArea')) or 0) >= TERROR_AREA
	local r = pick(me, inTerror)
	if not r then
		S.status = 'nobody to follow'
		return
	end
	local want = inTerror and math.max(5, tonumber(S.terrorDist) or 60) or 5
	local d = flat(me.Position, r.Position)
	S.status = ('following %s (%d studs)'):format(target.Name, d)
	-- close enough: leave you alone so you can still walk and swing
	if d <= want + 15 and math.abs(me.Position.Y - r.Position.Y) < 40 then
		if not hoverCF or not groundUnder(me.Position) then
			return
		end
	end
	local pos, floor = spotFor(r.Position, me, want)
	local cf = CFrame.new(pos) * me.CFrame.Rotation
	hoverCF = not floor and cf or nil
	me.CFrame = cf
	me.AssemblyLinearVelocity = Vector3.zero
	S.moves += 1
end
S._spotFor = spotFor
function S.set(on)
	S.on = on == true
	if conn then
		conn:Disconnect()
		conn = nil
	end
	hoverCF, target = nil, nil
	S.status = S.on and 'on' or 'off'
	if S.on then
		conn = RunService.Heartbeat:Connect(function()
			local ok, err = pcall(step)
			if not ok then
				S.err = tostring(err)
			end
		end)
	end
end
function S.unload()
	S.set(false)
end
return S
