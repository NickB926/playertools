--[[
	PlayerTools/TrapImmune.lua  (trap-immune-v3)

	Ignores damage from floor traps (the Floor 1 swinging saws). Mob damage is not touched.

	Why it works: the saw hit is sent by YOUR client. PlayerScripts.Traps.Handler connects
	Axe.Touched on every model tagged "Trap" and then fires Event("Mobs", {"DamageSelf", 75, true}).
	With CanTouch off on the trap's parts that Touched never fires, so the hit is never sent.
	Nothing is hooked and no remote is used.

	Mob skills reach DamageSelf through EnemySkills.Base.DamageLocalPlayer, a separate path.
	Survivable mode (.setSurvivable) lets a hit through only while you have at least 95% of your
	CURRENT max health. A hit takes 75% of max, so one never kills. After each hit every saw is
	off again until you are back at 95%, which a swap to weaker armor (lower max) also gives you.

	SawSwap needs the saw to touch you, so it cannot work while this is on.

	API (getgenv().SB2TrapImmune):
	  .enabled            boolean
	  .setEnabled(bool)   turn on/off (off puts the original CanTouch values back)
	  .setSurvivable(bool) let saw hits through when you would survive them (needs .enabled)
	  .hits               saw hits let through
	  .stop()             full teardown
]]

local CollectionService = game:GetService('CollectionService')
local TAG = 'Trap'
local G = getgenv()

-- live-reload safe: tear down any previous copy, keep the on/off state
local wasOn, wasSurvivable = false, false
local prev = G.SB2TrapImmune
if type(prev) == 'table' then
	wasOn = prev.enabled == true
	wasSurvivable = prev.survivable == true
	if type(prev.stop) == 'function' then
		pcall(prev.stop)
	end
end

-- the old HP pin did not work and also hid mob damage
local old = G.SB2DamageIgnore
if type(old) == 'table' and type(old.stop) == 'function' then
	pcall(old.stop)
end

local state = { enabled = false, survivable = false, hits = 0, build = 'trap-immune-v3' }
G.SB2TrapImmune = state

local SAFE = 0.95 -- of your current max health
local WAIT = 1 -- longest wait after a hit for the lost health to show up; the next hit may come once it has
local open = false -- saws may touch right now
local lastHit = -1e9
local landed = true -- the last hit's damage has arrived
local hitFrom = 0 -- your health when it hit
local watching = 0

local tagConns = {}
local traps = {} -- [tagged instance] = its connections
local parts = {} -- [BasePart] = { original = CanTouch, conn = connection }

local function closeAll()
	open = false
	for part in pairs(parts) do
		part.CanTouch = false
	end
end

local function openAll()
	open = true
	for part, entry in pairs(parts) do
		part.CanTouch = entry.original
	end
end

local function health()
	local char = game:GetService('Players').LocalPlayer.Character
	local entity = char and char:FindFirstChild('Entity')
	return entity and entity:FindFirstChild('Health')
end

local function addPart(part)
	if parts[part] or not part:IsA('BasePart') then
		return
	end
	local entry = { original = part.CanTouch }
	parts[part] = entry
	if part.Name == 'Axe' then
		-- the game's own check: any character touching the saw makes your client report a hit
		entry.touch = part.Touched:Connect(function(other)
			if open and other.Parent and other.Parent:FindFirstChild('Humanoid') then
				lastHit = os.clock()
				local hp = health()
				landed, hitFrom = false, hp and hp.Value or 0
				state.hits += 1
				closeAll()
			end
		end)
	end
	entry.conn = part:GetPropertyChangedSignal('CanTouch'):Connect(function()
		-- something else switched it back on: remember that value, keep it off
		if parts[part] == entry and not open and part.CanTouch then
			entry.original = true
			part.CanTouch = false
		end
	end)
	if not open then
		part.CanTouch = false
	end
end

local function dropPart(part)
	local entry = parts[part]
	if not entry then
		return
	end
	parts[part] = nil
	entry.conn:Disconnect()
	if entry.touch then
		entry.touch:Disconnect()
	end
	pcall(function()
		part.CanTouch = entry.original
	end)
end

local function addTrap(trap)
	if traps[trap] then
		return
	end
	traps[trap] = {
		trap.DescendantAdded:Connect(addPart),
		trap.DescendantRemoving:Connect(dropPart),
	}
	addPart(trap)
	for _, d in ipairs(trap:GetDescendants()) do
		addPart(d)
	end
end

local function dropTrap(trap)
	local conns = traps[trap]
	if not conns then
		return
	end
	traps[trap] = nil
	for _, c in ipairs(conns) do
		c:Disconnect()
	end
	dropPart(trap)
	for _, d in ipairs(trap:GetDescendants()) do
		dropPart(d)
	end
end

local function healthy()
	local hp = health()
	return hp ~= nil and hp.MaxValue > 0 and hp.Value >= hp.MaxValue * SAFE
end

-- opens the saws when a hit is safe, shuts them the moment it is not
local function watch()
	watching += 1
	local id = watching
	if not (state.enabled and state.survivable) then
		closeAll()
		return
	end
	task.spawn(function()
		while watching == id do
			local hp = health()
			-- a saw hit takes 75%, so half your health gone means it arrived
			if not landed and (os.clock() - lastHit >= WAIT or (hp and hp.Value < hitFrom * 0.5)) then
				landed = true
			end
			local safe = landed and healthy()
			if safe and not open then
				openAll()
			elseif open and not safe then
				closeAll()
			end
			task.wait()
		end
	end)
end

function state.setSurvivable(on)
	state.survivable = on == true
	watch()
	return state.survivable
end

function state.setEnabled(on)
	on = on == true
	if on == state.enabled then
		return on
	end
	state.enabled = on
	if on then
		tagConns = {
			CollectionService:GetInstanceAddedSignal(TAG):Connect(addTrap),
			CollectionService:GetInstanceRemovedSignal(TAG):Connect(dropTrap),
		}
		for _, trap in ipairs(CollectionService:GetTagged(TAG)) do
			addTrap(trap)
		end
		watch()
	else
		watch()
		for _, c in ipairs(tagConns) do
			c:Disconnect()
		end
		table.clear(tagConns)
		for trap in pairs(table.clone(traps)) do
			dropTrap(trap)
		end
		for part in pairs(table.clone(parts)) do
			dropPart(part)
		end
	end
	return on
end

function state.stop()
	state.setEnabled(false)
end

state.survivable = wasSurvivable
if wasOn then
	state.setEnabled(true)
end

return state
