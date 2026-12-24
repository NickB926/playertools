--[[
	PlayerTools/AutoUpdate.lua
	Checks GitHub every few minutes. When a new version is out it downloads it in the
	background (Updater.apply - never writes a file that doesn't compile), then:
	  * hot-swaps small modules right away (Spooky float, OML trade, this file) - no interruption
	  * reloads the full PlayerTools only when you're NOT on a dungeon floor (hub / town),
	    so a run is never interrupted; otherwise it tells you the update is ready.
	Skipped on the dev machine (PlayerTools/_no_github_update).
]]
local VERSION = 'auto-update-v1'
local G = getgenv()
local old = G.SB2AutoUpdate
if type(old) == 'table' and type(old.stop) == 'function' then
	pcall(old.stop)
end

local A = {
	version = VERSION,
	on = true,
	intervalMin = 10,
	status = 'idle',
	lastCheck = 0,
	pendingReload = nil, -- version waiting for a safe moment
}
G.SB2AutoUpdate = A
if type(old) == 'table' then
	A.on = old.on ~= false
	A.intervalMin = tonumber(old.intervalMin) or A.intervalMin
	A.pendingReload = old.pendingReload
end

local HOT = {
	['PlayerTools/SpookyFloat.lua'] = function(src)
		local S = G.SB2SpookyFloat
		local wasOn = type(S) == 'table' and S.on
		local fn = (loadstring or load)(src, '=SpookyFloat')
		local new = fn and fn()
		if wasOn and type(new) == 'table' and new.set then
			new.set(true)
		end
	end,
	['PlayerTools/OmlTrade.lua'] = function(src)
		local M = G.SB2OmlTrade
		if type(M) == 'table' and M.running then
			return false -- mid-trade: pick it up next time
		end
		local fn = (loadstring or load)(src, '=OmlTrade')
		if fn then
			fn()
		end
	end,
}

local function notify(msg, t)
	print('[AutoUpdate] ' .. msg)
	pcall(function()
		local lib = G.SB2PlayerToolsLibrary
		if lib and lib.Notify then
			lib:Notify(msg, t or 6)
		end
	end)
end

local function read(path)
	local ok, body = pcall(function()
		return isfile(path) and readfile(path) or nil
	end)
	return ok and body or nil
end

local function updater()
	local U = G.SB2PlayerToolsUpdater
	if type(U) == 'table' and U.check then
		return U
	end
	local src = read('PlayerTools/Updater.lua')
	local fn = src and (loadstring or load)(src, '=Updater')
	if fn then
		local ok, res = pcall(fn)
		if ok and type(res) == 'table' then
			return res
		end
	end
	return nil
end

-- On a dungeon floor (a run, its countdown or its rewards) a 45-60s reload would cost the run.
local function safeToReload()
	if workspace:GetAttribute('DungeonFloor') then
		return false
	end
	local M = G.SB2OmlTrade
	if type(M) == 'table' and M.running then
		return false
	end
	return true
end

local function fullReload(ver)
	A.pendingReload = nil
	notify(('Reloading PlayerTools for %s...'):format(tostring(ver)), 8)
	task.wait(1)
	G.SB2ForceFullReload = true
	local src = read('PlayerTools/launch.lua')
	local fn = src and (loadstring or load)(src, '=launch')
	if fn then
		task.spawn(fn)
	else
		notify('launch.lua missing - rejoin to finish the update', 8)
	end
end

function A.checkNow()
	A.lastCheck = os.clock()
	local U = updater()
	if not U then
		A.status = 'Updater.lua missing'
		return
	end
	if U.isDevCopy and U.isDevCopy() then
		A.status = 'dev copy - not auto-updating'
		return
	end
	local info = U.check()
	if not (info and info.ok) then
		A.status = 'check failed: ' .. tostring(info and info.error)
		return
	end
	if not info.needsUpdate then
		A.status = 'on ' .. tostring(info.remoteVersion) .. ' (latest)'
		return
	end
	-- remember what the files looked like before
	local before = {}
	for _, rel in ipairs(info.files or {}) do
		rel = tostring(rel):gsub('^/+', '')
		before[rel] = read(rel) or ''
	end
	A.status = 'downloading ' .. tostring(info.remoteVersion)
	local ok = U.apply({ quietWarn = true, notify = function() end })
	if not ok then
		A.status = 'download had failures - will retry'
		return
	end
	local needFull, swapped = false, {}
	for rel, old in pairs(before) do
		local now = read(rel) or ''
		if now ~= old then
			if rel == 'PlayerTools/AutoUpdate.lua' then
				-- picked up after this check returns
				task.defer(function()
					local fn = (loadstring or load)(now, '=AutoUpdate')
					if fn then
						pcall(fn)
					end
				end)
			elseif HOT[rel] then
				local okSwap, res = pcall(HOT[rel], now)
				if okSwap and res ~= false then
					swapped[#swapped + 1] = rel:match('[^/]+$')
				else
					needFull = true
				end
			elseif rel:match('%.lua$') or rel:match('%.iy$') then
				needFull = true
			end
		end
	end
	local msg = info.message and (' - ' .. tostring(info.message)) or ''
	if needFull then
		A.pendingReload = info.remoteVersion
		if safeToReload() then
			fullReload(info.remoteVersion)
		else
			notify(('Update %s downloaded%s. It reloads PlayerTools once you leave the dungeon (or rejoin).'):format(tostring(info.remoteVersion), msg), 10)
		end
	else
		notify(('Updated to %s live%s'):format(tostring(info.remoteVersion), #swapped > 0 and (' (' .. table.concat(swapped, ', ') .. ')') or ''), 8)
	end
	A.status = 'updated to ' .. tostring(info.remoteVersion) .. (A.pendingReload and ' (reload pending)' or '')
end

local alive = true
function A.stop()
	alive = false
end

task.spawn(function()
	task.wait(30) -- let PlayerTools finish loading first
	while alive do
		if A.pendingReload and safeToReload() then
			fullReload(A.pendingReload)
		elseif A.on and os.clock() - A.lastCheck >= math.max(2, tonumber(A.intervalMin) or 10) * 60 then
			pcall(A.checkNow)
		end
		task.wait(15)
	end
end)

print('[AutoUpdate] loaded ' .. VERSION)
return A
