--[[
	PlayerTools/RespawnLagFix.lua
	Game bug: every respawn, the game's Actions service connects a new ChildAdded and
	ChildRemoved listener to your Workspace.CharacterItems.<UserId> folder, and never
	disconnects the old ones. Each listener rebuilds the whole hotbar when a weapon model
	is swapped, so after N deaths one respawn rebuilds the hotbar ~4*N times
	(108 deaths = ~430 rebuilds = a 1.5-2s freeze, getting worse every death).
	Fix: after each respawn, keep only the newest Actions listener of each kind.
]]
local VERSION = 'respawn-lag-fix-v1'
local G = getgenv()
if type(G.SB2RespawnLagFix) == 'table' and G.SB2RespawnLagFix.stop then
	pcall(G.SB2RespawnLagFix.stop)
end
local M = { version = VERSION, removed = 0 }
G.SB2RespawnLagFix = M

local Players = game:GetService('Players')
local lp = Players.LocalPlayer

local function fromActions(c)
	local ok, src = pcall(debug.info, c.Function, 's')
	return ok and type(src) == 'string' and src:find('MainModule.Services.Actions', 1, true) ~= nil
end

local function prune(signal)
	if type(getconnections) ~= 'function' then
		return 0
	end
	local ok, conns = pcall(getconnections, signal)
	if not ok then
		return 0
	end
	local mine = {}
	for _, c in ipairs(conns) do
		if c.Function and fromActions(c) then
			mine[#mine + 1] = c
		end
	end
	-- getconnections lists in connect order: the last one belongs to the current character
	local n = 0
	for i = 1, #mine - 1 do
		if pcall(function()
			mine[i]:Disconnect()
		end) then
			n += 1
		end
	end
	return n
end

function M.run()
	local ci = workspace:FindFirstChild('CharacterItems')
	local folder = ci and ci:FindFirstChild(tostring(lp.UserId))
	if not folder then
		return 0
	end
	local n = prune(folder.ChildAdded) + prune(folder.ChildRemoved)
	M.removed += n
	return n
end

local conn = lp.CharacterAdded:Connect(function()
	-- the game hooks the folder a moment after spawning; prune after it has
	task.delay(3, M.run)
end)
function M.stop()
	conn:Disconnect()
end

local n = M.run()
print(('[RespawnLagFix] loaded %s (removed %d stale listeners)'):format(VERSION, n))
return M
