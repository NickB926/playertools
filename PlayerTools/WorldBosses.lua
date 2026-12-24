--[[
	PlayerTools/WorldBosses.lua — boss spots per floor + teleport (World tab).
	Spots recorded in game on Dec 22 2026. y is where the boss stands, not where it rises from.
	  local W = getgenv().SB2WorldBosses
	  W.list()    -> boss names on this floor
	  W.tp(name)  -> ok, message   (yields; stands you next to the boss, or its spawn if it isn't up)
	  W.tp(name, { near = true, move = fn(cf), alive = fn() })   for Boss route: closer, own mover, can be cancelled
]]
local VERSION = 'world-bosses-v3'
local V = Vector3.new

-- { name, where it is, exact place to stand (optional: skips the search for ground around it) }
local FLOORS = {
	[542351431] = { -- F1 Virhst Woodlands
		{ 'Rahjin the Thief King', V(-2945.1, -226.3, 1214.0) },
		{ 'Ruined Kobold Lord', V(-4066.0, -46.5, 2457.7) },
		{ 'Dire Wolf', V(-1130.2, 75.0, -1849.2) },
	},
	[548231754] = { -- F2 Redveil Grove
		{ 'Borik the BeeKeeper', V(-2005.0, 445.5, -8955.0) },
		{ 'Pearl Guardian', V(-1402.6, 299.5, -853.1) },
	},
	[555980327] = { -- F3 Avalanche Expanse
		{ "Ra'thae the Ice King", V(-395.2, 4176.3, -403.6) },
		{ 'Qerach the Forgotten Golem', V(-394.4, 4071.3, -1000.9) },
		{ 'Alpha Icewhal', V(1139.4, 6646.7, 2071.9) },
	},
	[572487908] = { -- F4 Hidden Wilds
		{ 'Irath the Lion', V(-2328.8, 2075.5, 103.9) },
		{ 'Rotling', V(2347.2, 4636.9, -1015.2) },
	},
	[580239979] = { -- F5 Desolate Dunes
		{ "Sa'jun the Centurian Chieftain", V(2193.4, 1245.0, -699.0) },
		{ 'Fire Scorpion', V(-1296.0, 2746.0, -1721.8) },
	},
	[582198062] = { -- F7 Entoloma Gloomlands
		{ 'Smashroom the Mushroom Behemoth', V(3341.6, 736.4, -473.4) },
		{ 'Frogazoid', V(-148.6, 1214.3, -731.1) },
	},
	[548878321] = { -- F8 Blooming Plateau
		{ 'Formaug the Jungle Giant', V(1555.9, 4087.3, 7723.3) },
		{ 'Hippogriff', V(3785.6, 5744.0, -9678.9) },
	},
	[573267292] = { -- F9 Va' Rok
		{ 'Mortis the Flaming Sear', V(12394.1, 434.0, -3419.1) },
		{ 'Polyserpant', V(1919.4, 2891.4, -11343.6) },
		{ 'Gargoyle Reaper', V(-3621.5, 2909.4, -7694.9) },
	},
	[2659143505] = { -- F10 Transylvania
		{ 'Grim, The Overseer', V(104.6, 935.7, 23871.7) },
		{ 'Baal, The Tormentor', V(8.9, 265.5, 18058.2) },
	},
	[5287433115] = { -- F11 Hypersiddia (Ra, Da and Ka share one area)
		{ 'Saurus, the All-Seeing', V(5235.7, 2351.9, 6245.2) },
		{ 'Duality Reaper', V(6153.4, 851.0, -4255.4) },
		{ 'Za, the Eldest', V(1765.3, 930.7, -6387.2) },
		{ 'Wa, the Curious', V(5211.3, 3220.9, 6082.4) },
		{ 'Ra, the Enlightener', V(5126.0, 1614.0, 2108.6) },
		{ 'Da, the Demeanor', V(5126.0, 1614.0, 2108.6) },
		{ 'Ka, the Mischief', V(5126.0, 1614.0, 2108.6) },
	},
	[6144637080] = { -- F12 Sector-235 (Boss route goes in this order)
		{ 'Warlord', V(1028.0, 114.3, 5490.7) },
		{ 'C-618 Uriotol, The Forgotten Hunter', V(1693.7, 300.1, 3746.4) },
		{ 'Limor the Devourer', V(414.6, -321.1, 7913.8) }, -- the game's own spawn area
		{ 'Radioactive Experiment', V(-3766.2, 171.7, 3572.5) },
		{ 'Suspended Unborn', V(-2444.2, 89.2, 5391.7) },
		{ 'Ancient Wood Chest', V(-639.3, 166.2, 3501.8), V(-641.5, 164.7, 3497.5) },
	},
	[134019705603409] = { -- Atlantis
		{ 'Aeganatos, The Sunken Sovereign', V(1496.0, 827.1, 159.9) },
		{ 'Leviathan', V(-136.3, 1333.3, -690.2) },
		{ 'Kraken', V(343.1, -301.6, 228.5) },
	},
	[16810524216] = { -- Eternal Garden
		{ 'Azeis, Spirit of the Eternal Blossom', V(60.4, 43.4, -58.3) },
		{ 'Tworz, The Ancient', V(696.0, 19.9, -72.0) },
	},
}

local G = getgenv()
local Players = game:GetService('Players')
local RunService = game:GetService('RunService')
local LP = Players.LocalPlayer
local W = { version = VERSION, floors = FLOORS }
G.SB2WorldBosses = W

function W.list()
	local out = {}
	for _, b in ipairs(FLOORS[game.PlaceId] or {}) do
		out[#out + 1] = b[1]
	end
	return out
end

local function root()
	local c = LP.Character
	return c and c:FindFirstChild('HumanoidRootPart')
end

local function liveBoss(name)
	local mobs = workspace:FindFirstChild('Mobs')
	for _, m in ipairs(mobs and mobs:GetChildren() or {}) do
		if m.Name == name and m:GetAttribute('Died') ~= true then
			local r = m:FindFirstChild('HumanoidRootPart')
			if r then
				return r.Position
			end
		end
	end
	return nil
end

-- Solid, walkable ground around the target, as level with it as possible.
local function findGround(target, wide, near)
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Exclude
	rp.RespectCanCollide = true
	local skip = {}
	for _, n in ipairs({ 'Mobs', 'Characters', 'CharacterItems' }) do
		skip[#skip + 1] = workspace:FindFirstChild(n)
	end
	for _, p in ipairs(Players:GetPlayers()) do
		skip[#skip + 1] = p.Character
	end
	rp.FilterDescendantsInstances = skip
	local best, bestOff
	local rings = wide and { 35, 60, 90, 130, 180 } or { 35, 50, 65 }
	if near then
		rings = wide and { 14, 20, 28, 40, 60, 90 } or { 10, 14, 20, 28 }
	end
	for _, d in ipairs(rings) do
		for a = 0, 330, 30 do
			local from = target + V(math.cos(math.rad(a)) * d, 25, math.sin(math.rad(a)) * d)
			local hit = workspace:Raycast(from, V(0, wide and -250 or -120, 0), rp)
			if hit and hit.Normal.Y > 0.7 then
				local off = math.abs(hit.Position.Y - target.Y) + (near and math.abs(d - 14) or d) * 0.2
				if not bestOff or off < bestOff then
					best, bestOff = hit.Position, off
				end
			end
		end
	end
	return best
end

-- Ground right under a saved standing spot.
local function groundUnder(stand)
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Exclude
	rp.RespectCanCollide = true
	local skip = {}
	for _, n in ipairs({ 'Mobs', 'Characters', 'CharacterItems' }) do
		skip[#skip + 1] = workspace:FindFirstChild(n)
	end
	rp.FilterDescendantsInstances = skip
	local hit = workspace:Raycast(stand + V(0, 1, 0), V(0, -15, 0), rp)
	return hit and hit.Position
end

local busy = false
function W.tp(name, opts)
	opts = opts or {}
	if busy then
		return false, 'Already teleporting'
	end
	local spot, stand
	for _, b in ipairs(FLOORS[game.PlaceId] or {}) do
		if b[1] == name then
			spot, stand = b[2], b[3]
		end
	end
	if not spot then
		return false, 'Pick a boss on this floor'
	end
	local hrp = root()
	if not hrp then
		return false, 'Your character is not loaded'
	end
	busy = true
	local ok, res, msg = pcall(function()
		local start = hrp.CFrame
		local live = liveBoss(name)
		local target = live or spot
		task.spawn(function()
			pcall(function()
				LP:RequestStreamAroundAsync(target, 4)
			end)
		end)
		-- wait in the air until the ground there has loaded, so you never drop through the map
		local t0, checked, ground, seen = os.clock(), 0, nil, 0
		local air = stand or target + V(0, 45, 0)
		if opts.near and not workspace.StreamingEnabled then
			-- whole map is loaded: no need to wait in the air
			target = liveBoss(name) or spot
			if stand then
				ground = groundUnder(stand)
			else
				ground = findGround(target, false, true) or findGround(target, true, true)
			end
		end
		local ready = ground ~= nil
		while not ready and os.clock() - t0 < 6 do
			if opts.alive and not opts.alive() then
				return false, 'stopped'
			end
			local r = root()
			if not r then
				return false, 'Your character is not loaded'
			end
			LP.Character:PivotTo(CFrame.new(air) * start.Rotation)
			r.AssemblyLinearVelocity = Vector3.zero
			r.AssemblyAngularVelocity = Vector3.zero
			local t = os.clock() - t0
			if t > 0.5 and t - checked > 0.2 then
				checked = t
				live = liveBoss(name)
				target = live or spot
				if stand then
					ground = groundUnder(stand)
				else
					ground = findGround(target, t > 2.5, opts.near)
				end
				seen = ground and seen + 1 or 0
				ready = seen >= 2
			end
			RunService.Heartbeat:Wait()
		end
		if opts.alive and not opts.alive() then
			return false, 'stopped'
		end
		if not root() then
			return false, 'Your character is not loaded'
		end
		if not ground then
			LP.Character:PivotTo(start)
			return false, 'No solid ground found there, put you back'
		end
		local pos = ground + V(0, 4, 0)
		local look = V(target.X, pos.Y, target.Z)
		local cf = (look - pos).Magnitude > 1 and CFrame.lookAt(pos, look) or CFrame.new(pos)
		if type(opts.move) == 'function' then
			local moved, why = opts.move(cf)
			if not moved then
				return false, tostring(why or 'teleport failed')
			end
		elseif type(G.SB2PinTeleportCFrame) == 'function' then
			G.SB2PinTeleportCFrame(cf, 0.55)
		else
			LP.Character:PivotTo(cf)
			root().AssemblyLinearVelocity = Vector3.zero
		end
		return true, live and (name .. ' is up') or (name .. ' is not up right now, this is where it spawns')
	end)
	busy = false
	if not ok then
		return false, 'Teleport failed: ' .. tostring(res)
	end
	return res, msg
end

return W
