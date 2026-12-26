--[[
	PlayerTools/DamageIgnore.lua  (damage-ignore-v1)

	"Ignore damage" / godmode: pins your own Entity.Health back to its MaxValue the
	instant anything drops it. Tested live on the floor-1 saw trap (75% hits + 10%/tick
	DoT): the server knocked HP to 0% repeatedly and death never landed, because the
	restore writes back on the same event the damage arrives.

	How it stays both alive AND visually full:
	  - Entity.Health.Changed  -> restore immediately (same event as the hit; this is
	    what beats the server death routine, and keeps the HP bar from dipping).
	  - RenderStepped          -> a pre-render backup so the bar never shows a drop even
	    if a Changed somehow slips through.
	Rebinds automatically on respawn (CharacterAdded / new Entity).

	Caveats (told to the user): this is a numeric HP pin on YOUR OWN character only. It
	does not touch anyone else. A single hit of >= 100% max HP that also fires the death
	routine in the very same frame before our write lands could still kill (none seen on
	the saw). It is a blatant exploit, so a future server anti-cheat could flag it.

	API (getgenv().SB2DamageIgnore):
	  .enabled            boolean
	  .setEnabled(bool)   turn on/off
	  .stop()             full teardown
]]

local Players = game:GetService('Players')
local RunService = game:GetService('RunService')
local LocalPlayer = Players.LocalPlayer
local G = getgenv()

-- live-reload safe: tear down any previous copy, keep the on/off state
local prev = G.SB2DamageIgnore
local wasOn = false
if type(prev) == 'table' then
	wasOn = prev.enabled == true
	if type(prev.stop) == 'function' then
		pcall(prev.stop)
	end
end

local state = { enabled = wasOn, build = 'damage-ignore-v1' }
G.SB2DamageIgnore = state

local conns = {}
local health -- current Entity.Health IntConstrainedValue
local healthConn

local function restore()
	if not state.enabled or not health then
		return
	end
	local h = health
	-- only write when below max, so Changed doesn't loop forever
	if h.Value < h.MaxValue then
		h.Value = h.MaxValue
	end
end

local function bind(char)
	if healthConn then
		pcall(function()
			healthConn:Disconnect()
		end)
		healthConn = nil
	end
	health = nil
	if not char then
		return
	end
	local ent = char:FindFirstChild('Entity')
	if not ent then
		-- Entity can arrive a frame late on spawn
		local t0 = os.clock()
		task.spawn(function()
			while char.Parent and os.clock() - t0 < 10 do
				ent = char:FindFirstChild('Entity')
				if ent then
					break
				end
				task.wait(0.1)
			end
			if ent and char.Parent then
				health = ent:FindFirstChild('Health')
				if health then
					healthConn = health.Changed:Connect(restore)
					restore()
				end
			end
		end)
		return
	end
	health = ent:FindFirstChild('Health')
	if health then
		healthConn = health.Changed:Connect(restore)
		restore()
	end
end

-- (re)bind on respawn
table.insert(conns, LocalPlayer.CharacterAdded:Connect(function(char)
	task.wait(0.05)
	bind(char)
end))
-- pre-render backup pass (keeps the bar from showing a dip)
table.insert(conns, RunService.RenderStepped:Connect(restore))

bind(LocalPlayer.Character)

function state.setEnabled(on)
	state.enabled = on == true
	if state.enabled then
		-- make sure we're bound to the current character
		if not health then
			bind(LocalPlayer.Character)
		end
		restore()
	end
	return state.enabled
end

function state.stop()
	state.enabled = false
	if healthConn then
		pcall(function()
			healthConn:Disconnect()
		end)
		healthConn = nil
	end
	for _, c in ipairs(conns) do
		pcall(function()
			c:Disconnect()
		end)
	end
	table.clear(conns)
end

print('[DamageIgnore] loaded damage-ignore-v1' .. (state.enabled and ' (ON)' or ''))
return state
