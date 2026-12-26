--[[
	FarPlayers.lua — players far from you are cut down to their body on your screen: weapons, armor pieces,
	auras and accessories are taken out, and come back when they get near. They keep walking around, with
	their name, health bar and tracer outline. F9 with 23 of them, 2026-12-25: 19 -> 29 fps on average.
	(The whole player can't be taken out: a body that is out stops moving on your screen.)

	Gear that comes back makes the game set it up again, and what it made the first time stays inside. One
	Starstrike had 463 sets of stars after an evening of dungeon runs (1 fps), so the old sets are removed.
]]
local VERSION = 'far-players-v2-nopile'
local STRIP = 150 -- studs
local SHOW = 120
local LOOK = 0.3
local BUDGET = 0.006 -- seconds of work a frame

local Players = game:GetService('Players')
local RunService = game:GetService('RunService')
local LP = Players.LocalPlayer
local G = getgenv()

if type(G.SB2FarPlayers) == 'table' and type(G.SB2FarPlayers.set) == 'function' then
	pcall(G.SB2FarPlayers.set, false)
end
local S = { on = false, version = VERSION, stripped = 0, parts = 0, cleaned = 0 }
G.SB2FarPlayers = S

local out = {} -- [player] = { char, list = { { thing, parent, connection } } }
local conn
local lookAt = 0
local work = {}
local junk = {} -- old copies, removed a few a frame
local made = setmetatable({}, { __mode = 'k' }) -- things the game added to gear that came back
local tidyAt = 0

local function drop(d)
	junk[#junk + 1] = d
end

-- keep only the newest set of stars on every sword (the game moves only that one)
local function tidy()
	local all = workspace:FindFirstChild('CharacterItems')
	for _, items in ipairs(all and all:GetChildren() or {}) do
		for _, w in ipairs(items:GetChildren()) do
			local tool = w:FindFirstChild('Tool')
			local last
			for _, c in ipairs(tool and tool:GetChildren() or {}) do
				if c.Name == 'Stars' and c:IsA('Folder') then
					if last then
						drop(last)
					end
					last = c
				end
			end
		end
	end
end

-- the same for anything else the game adds again when gear comes back
local function watchReturn(thing)
	local had = { [thing] = true }
	for _, d in ipairs(thing:GetDescendants()) do
		had[d] = true
	end
	task.delay(1.5, function()
		if not thing.Parent then
			return
		end
		for _, d in ipairs(thing:GetDescendants()) do
			local p = d.Parent
			if not had[d] and p and had[p] then
				for _, old in ipairs(p:GetChildren()) do
					if old ~= d and made[old] and had[old] and old.Name == d.Name and old.ClassName == d.ClassName then
						made[old] = nil
						drop(old)
					end
				end
				made[d] = true
			end
		end
	end)
end

local function takeOne(row, thing)
	local parent = thing.Parent
	local gone
	gone = thing.Destroying:Connect(function() -- the server removed it: nothing to bring back
		gone:Disconnect()
		for i, x in ipairs(row.list) do
			if x[1] == thing then
				table.remove(row.list, i)
				S.parts -= 1
				break
			end
		end
	end)
	row.list[#row.list + 1] = { thing, parent, gone }
	S.parts += 1
	thing.Parent = nil
end

local function strip(plr, char)
	local row = out[plr]
	if not row then
		row = { char = char, list = {} }
		out[plr] = row
		S.stripped += 1
	end
	for _, d in ipairs(char:GetChildren()) do
		if d:IsA('Accessory') or (d:IsA('Model') and d.Name ~= 'Healthbar') then
			takeOne(row, d)
		end
	end
	local all = workspace:FindFirstChild('CharacterItems')
	local items = all and (all:FindFirstChild(tostring(plr.UserId)) or all:FindFirstChild(plr.Name))
	if items then
		takeOne(row, items)
	end
end

local function giveBack(plr)
	local row = out[plr]
	if not row then
		return
	end
	out[plr] = nil
	S.stripped -= 1
	for _, x in ipairs(row.list) do
		S.parts -= 1
		x[3]:Disconnect()
		-- an old body (respawned or left) keeps nothing
		if x[2].Parent and plr.Parent then
			local twin = x[1]:IsA('Folder') and x[2]:FindFirstChild(x[1].Name) -- the game made a new one meanwhile
			if not twin then
				pcall(function()
					watchReturn(x[1])
					x[1].Parent = x[2]
				end)
			end
		end
	end
end

local function look()
	table.clear(work)
	local mine = LP.Character
	local root = mine and mine:FindFirstChild('HumanoidRootPart')
	local cam = workspace.CurrentCamera
	if not root or not cam then
		return
	end
	local a, b = root.Position, cam.CFrame.Position
	for plr, row in pairs(out) do
		if plr.Parent ~= Players or plr.Character ~= row.char then
			work[#work + 1] = { giveBack, plr }
		end
	end
	for _, plr in ipairs(Players:GetPlayers()) do
		local char = plr ~= LP and plr.Character
		local r = char and char:FindFirstChild('HumanoidRootPart')
		if r then
			local d = math.min((r.Position - a).Magnitude, (r.Position - b).Magnitude)
			if d > STRIP then
				work[#work + 1] = { strip, plr, char } -- also catches things put on since
			elseif d < SHOW and out[plr] then
				table.insert(work, 1, { giveBack, plr })
			end
		end
	end
end

local function step()
	local now = os.clock()
	if now >= lookAt then
		lookAt = now + LOOK
		look()
	end
	if now >= tidyAt and #junk == 0 then
		tidyAt = now + 5
		tidy()
	end
	while #junk > 0 and os.clock() - now < BUDGET do
		local d = table.remove(junk)
		pcall(d.Destroy, d)
		S.cleaned += 1
	end
	while #work > 0 and os.clock() - now < BUDGET do
		local w = table.remove(work, 1)
		w[1](w[2], w[3])
	end
end

function S.has(plr) -- PlayerFx.lua: this player's gear is out, not gone
	return out[plr] ~= nil
end

function S.set(on)
	on = on == true
	if on == S.on then
		return
	end
	S.on = on
	if on then
		conn = RunService.Heartbeat:Connect(function()
			local ok, err = pcall(step)
			if not ok and S.err ~= err then
				S.err = err
				warn('[FarPlayers] ' .. tostring(err))
			end
		end)
	else
		if conn then
			conn:Disconnect()
			conn = nil
		end
		for plr in pairs(table.clone(out)) do
			pcall(giveBack, plr)
		end
	end
end

print('[FarPlayers] loaded ' .. VERSION)
