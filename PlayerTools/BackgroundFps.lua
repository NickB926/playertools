--[[
	BackgroundFps.lua — caps this client's fps while its window isn't the one in front, so the client you
	are playing gets the processor (F11, 2026-12-25: 11 -> 16 fps with one other client slowed down).
	Never capped: while killaura is on, and in the Spooky Dungeon (farming needs the frames).
]]
local VERSION = 'background-fps-v1'
local CAP = 15
local SPOOKY = 90146846345660

local old = getgenv().SB2BackgroundFps
if type(old) == 'table' and type(old.set) == 'function' then
	pcall(old.set, false)
end

local S = { version = VERSION, on = false, capped = false }
getgenv().SB2BackgroundFps = S
local normal -- the cap to go back to
local run = 0

local function farming()
	return game.PlaceId == SPOOKY or getgenv().SB2AutoAttackOn == true
end

local function look()
	local want = S.on and not isrbxactive() and not farming()
	if want and not S.capped then
		local cap = getfpscap()
		normal = type(cap) == 'number' and cap ~= CAP and cap or 240
		S.capped = true
		setfpscap(CAP)
	elseif not want and S.capped then
		S.capped = false
		setfpscap(normal or 240)
	end
end

function S.set(on)
	if type(setfpscap) ~= 'function' or type(getfpscap) ~= 'function' or type(isrbxactive) ~= 'function' then
		return
	end
	run += 1
	S.on = on == true
	look()
	if S.on then
		local mine = run
		task.spawn(function()
			while S.on and run == mine do
				task.wait(0.15)
				if run == mine then
					look()
				end
			end
		end)
	end
end

print('[BackgroundFps] loaded ' .. VERSION)
