--[[
	PlayerFx.lua — takes the particles, beams, glow and lights off other players on your screen. Their
	weapons and armor stay. F9 with 22 players (about 2,200 effects), 2026-12-25: 56 -> 37 ms a frame.
	Switching the effects off (Enabled) gains nothing; they have to be out of the world.
	Swing trails belong to the "Less lag" switch. Yours are never touched.
]]
local VERSION = 'player-fx-v1'
local BUDGET = 0.004 -- seconds of work a frame
local SWEEP = 5
local KINDS = {
	ParticleEmitter = true, Beam = true, Highlight = true, PointLight = true, SpotLight = true,
	SurfaceLight = true, Fire = true, Smoke = true, Sparkles = true,
}

local Players = game:GetService('Players')
local RunService = game:GetService('RunService')
local LP = Players.LocalPlayer
local G = getgenv()

if type(G.SB2PlayerFx) == 'table' and type(G.SB2PlayerFx.set) == 'function' then
	pcall(G.SB2PlayerFx.set, false)
end
local S = { on = false, version = VERSION, out = 0 }
G.SB2PlayerFx = S

local out = {} -- [effect] = { parent, player, connection }
local conns = {}
local queue, at = {}, 1
local sweepAt = 0

local function ownerOf(d)
	local node = d
	while node and node.Parent do
		local up = node.Parent
		if up.Parent == workspace then
			if up.Name == 'CharacterItems' then
				return Players:GetPlayerByUserId(tonumber(node.Name) or 0) or Players:FindFirstChild(node.Name)
			elseif up.Name == 'Characters' then
				return Players:GetPlayerFromCharacter(node) or Players:FindFirstChild(node.Name)
			end
		end
		node = up
	end
end

local function forget(d)
	local row = out[d]
	if row then
		out[d] = nil
		row[3]:Disconnect()
		S.out -= 1
	end
end

local function take(d)
	-- SB2...: outlines and auras drawn by our own scripts
	if out[d] or not d.Parent or string.sub(d.Name, 1, 3) == 'SB2' then
		return
	end
	local plr = ownerOf(d)
	if not plr or plr == LP then
		return
	end
	local parent = d.Parent
	d.Parent = nil
	-- the game rebuilds some effects when gear comes and goes, and destroys the old ones
	out[d] = { parent, plr, d.Destroying:Connect(function()
		forget(d)
	end) }
	S.out += 1
end

local function add(d)
	if KINDS[d.ClassName] then
		queue[#queue + 1] = d
	end
end

-- Forget effects whose weapon or body is gone. FarPlayers keeps far gear out for a while; that is not gone.
local function sweep()
	local far = G.SB2FarPlayers
	for d, row in pairs(out) do
		if not row[1]:IsDescendantOf(game) and not (type(far) == 'table' and far.has and far.has(row[2])) then
			forget(d)
		end
	end
end

local function step()
	local now = os.clock()
	while queue[at] and os.clock() - now < BUDGET do
		pcall(take, queue[at])
		at += 1
	end
	if not queue[at] and at > 1 then
		table.clear(queue)
		at = 1
	end
	if now >= sweepAt then
		sweepAt = now + SWEEP
		sweep()
	end
end

function S.set(on)
	on = on == true
	if on == S.on then
		return
	end
	S.on = on
	for _, c in ipairs(conns) do
		c:Disconnect()
	end
	table.clear(conns)
	table.clear(queue)
	at = 1
	if on then
		for _, name in ipairs({ 'CharacterItems', 'Characters' }) do
			local folder = workspace:FindFirstChild(name) or workspace:WaitForChild(name, 30)
			if folder and S.on then
				conns[#conns + 1] = folder.DescendantAdded:Connect(add)
				for _, d in ipairs(folder:GetDescendants()) do
					add(d)
				end
			end
		end
		if S.on then
			conns[#conns + 1] = RunService.Heartbeat:Connect(step)
		end
	else
		for d, row in pairs(out) do
			row[3]:Disconnect()
			pcall(function()
				d.Parent = row[1]
			end)
		end
		table.clear(out)
		S.out = 0
	end
end

print('[PlayerFx] loaded ' .. VERSION)
