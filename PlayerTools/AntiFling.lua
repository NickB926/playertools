--[[
	PlayerTools/AntiFling.lua — anti ragdoll + anti fling, one switch (Self tab).
	  Anti ragdoll: your humanoid can't enter FallingDown / Ragdoll; if something forces it, you
	  get straight back up. Left alone while fly / dodge has PlatformStand on.
	  Anti fling: other players' bodies don't collide with you (on your screen only), and a launch
	  far past any normal speed is cancelled and you're put back where you were the frame before.
	  Falling is never slowed, and teleports aren't touched (they carry no speed).
	  Also switches AntiAnchor.lua (admin anchor) and AntiWeb.lua (Pumpkin Spider web) on and off with it.
	  getgenv().SB2AntiFling.set(true/false)
]]
local VERSION = 'anti-fling-v7-web'
local MAX_SIDE = 600 -- studs/s; the walkspeed slider tops out at 500
local MAX_UP = 500
local MAX_SPIN = 80 -- radians/s

local G = getgenv()
if type(G.SB2AntiFling) == 'table' and type(G.SB2AntiFling.set) == 'function' then
	pcall(G.SB2AntiFling.set, false)
end

local Players = game:GetService('Players')
local RunService = game:GetService('RunService')
local LP = Players.LocalPlayer
local HS = Enum.HumanoidStateType
local BLOCK = { HS.FallingDown, HS.Ragdoll }

local S = { on = false, version = VERSION, flingsStopped = 0, ragdollsStopped = 0 }
G.SB2AntiFling = S

local conns = {}
local parts = {} -- [player] = { char = Model, list = { BasePart } }
local collided = setmetatable({}, { __mode = 'k' }) -- parts we turned collision off on
local humOrig = setmetatable({}, { __mode = 'k' }) -- [Humanoid] = { [state] = was enabled }
local lastCF, lastRoot
local partsAt = 0

local function rebuild()
	parts = {}
	for _, plr in ipairs(Players:GetPlayers()) do
		local char = plr ~= LP and plr.Character
		if char then
			local list = {}
			for _, d in ipairs(char:GetDescendants()) do
				-- only body parts get their collision switched back on; accessories need one look
				if d:IsA('BasePart') and (d.Parent == char or d.CanCollide) then
					list[#list + 1] = d
				end
			end
			parts[plr] = list
		end
	end
end

-- Before physics: humanoids switch their body parts' collision back on every step.
local function beforePhysics()
	local now = os.clock()
	if now - partsAt > 0.5 then
		partsAt = now
		rebuild()
	end
	for _, list in pairs(parts) do
		for _, p in ipairs(list) do
			if p.CanCollide then
				collided[p] = true
				p.CanCollide = false
			end
		end
	end
end

local function afterPhysics()
	local char = LP.Character
	local hum = char and char:FindFirstChildOfClass('Humanoid')
	local root = char and char:FindFirstChild('HumanoidRootPart')
	if not hum or not root or hum.Health <= 0 then
		lastCF, lastRoot = nil, nil
		return
	end

	-- ragdoll
	if not hum.PlatformStand then
		if not humOrig[hum] then
			humOrig[hum] = {}
			for _, st in ipairs(BLOCK) do
				humOrig[hum][st] = hum:GetStateEnabled(st)
			end
		end
		for _, st in ipairs(BLOCK) do
			if hum:GetStateEnabled(st) then
				hum:SetStateEnabled(st, false)
			end
		end
		local now = hum:GetState()
		if now == HS.FallingDown or now == HS.Ragdoll then
			S.ragdollsStopped += 1
			hum:ChangeState(HS.GettingUp)
		end
	end

	-- fling
	if root.Anchored then
		lastCF, lastRoot = root.CFrame, root
		return
	end
	if G.SB2WalkFlingOn then -- WalkFling.lua spikes your own speed on purpose
		lastCF, lastRoot = root.CFrame, root
		return
	end
	local v = root.AssemblyLinearVelocity
	local spin = root.AssemblyAngularVelocity.Magnitude
	local flung = Vector3.new(v.X, 0, v.Z).Magnitude > MAX_SIDE or v.Y > MAX_UP or v ~= v
	if flung then
		S.flingsStopped += 1
		root.AssemblyLinearVelocity = Vector3.zero
		root.AssemblyAngularVelocity = Vector3.zero
		if lastCF and lastRoot == root then
			root.CFrame = lastCF
		end
		return -- keep the last good spot
	elseif spin > MAX_SPIN then
		root.AssemblyAngularVelocity = Vector3.zero
	end
	lastCF, lastRoot = root.CFrame, root
end

-- the ones that go with this switch, each its own file with a .set(on)
local function companion(file, key, on)
	local m = G[key]
	if type(m) ~= 'table' and on and type(isfile) == 'function' and isfile('PlayerTools/' .. file) then
		pcall(function()
			(loadstring or load)(readfile('PlayerTools/' .. file), '=' .. file)()
		end)
		m = G[key]
	end
	if type(m) == 'table' and type(m.set) == 'function' then
		pcall(m.set, on)
	end
end

function S.set(on)
	on = on == true
	if on == S.on then
		return S.on
	end
	S.on = on
	companion('AntiAnchor.lua', 'SB2AntiAnchor', on)
	companion('AntiWeb.lua', 'SB2AntiWeb', on)
	for _, c in ipairs(conns) do
		c:Disconnect()
	end
	table.clear(conns)
	if on then
		partsAt = 0
		lastCF, lastRoot = nil, nil
		conns[1] = RunService.Stepped:Connect(beforePhysics)
		conns[2] = RunService.Heartbeat:Connect(afterPhysics)
	else
		for p in pairs(collided) do
			pcall(function()
				p.CanCollide = true
			end)
		end
		table.clear(collided)
		for hum, orig in pairs(humOrig) do
			pcall(function()
				-- fly / dodge own these while PlatformStand is on and put them back themselves
				if hum.Parent and not hum.PlatformStand then
					for st, was in pairs(orig) do
						hum:SetStateEnabled(st, was)
					end
				end
			end)
		end
		table.clear(humOrig)
		parts = {}
	end
	return S.on
end

return S
