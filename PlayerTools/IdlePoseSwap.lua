--!nocheck
--[[
	IdlePoseSwap.lua — copies the game's "wrong idle pose" bug on purpose.
	Only the Idle of one weapon style is swapped; walk, run, jump and swings stay normal.
	Visual only. Resets when you respawn (the game reloads its animations).

	getgenv().SB2SetIdlePose('SingleSword', '2HSword')  -- longsword stands like a 2H
	getgenv().SB2SetIdlePose('SingleSword')             -- put that style's idle back
	getgenv().SB2ResetIdlePoses()                       -- put every swapped idle back

	Style names: Unarmed SingleSword DualWield 2HSword Katana Rapier Berserker Samurai
	Vigilante Ninja Noble Spear SwissSabre Swiftstrike Scythe Reaper
	(the idle you see follows your weapon style, or the animation set chosen in settings)
]]
if game:GetService('Players').LocalPlayer.Name ~= 'NickB926' then return end
local g = getgenv()

local function packs()
	local char = game:GetService('Players').LocalPlayer.Character
	local a = char and char:FindFirstChild('Animate')
	if not a then return nil end
	local ok, env = pcall(getsenv, a)
	local fn = ok and type(env) == 'table' and env.PlayTrack
	if type(fn) ~= 'function' then return nil end
	for _, v in pairs(debug.getupvalues(fn)) do
		if type(v) == 'table' and type(v.Unarmed) == 'table' then return v, char end
	end
	return nil
end

-- original idle per style, kept per character so a respawn starts clean
g.SB2IdleOriginals = g.SB2IdleOriginals or {}

g.SB2SetIdlePose = function(onStyle, fromStyle)
	local P, char = packs()
	if not P then return false, 'animations not found' end
	local saved = g.SB2IdleOriginals
	if saved.char ~= char then
		table.clear(saved)
		saved.char = char
	end
	local target = P[onStyle]
	if type(target) ~= 'table' then return false, 'unknown style ' .. tostring(onStyle) end
	if saved[onStyle] == nil then saved[onStyle] = target.Idle end
	local newIdle
	if fromStyle == nil then
		newIdle = saved[onStyle]
	else
		local src = P[fromStyle]
		if type(src) ~= 'table' then return false, 'unknown style ' .. tostring(fromStyle) end
		newIdle = (saved[fromStyle] ~= nil and saved[fromStyle]) or src.Idle
	end
	if not newIdle then return false, 'no idle for ' .. tostring(fromStyle) end
	local old = target.Idle
	if old and old ~= newIdle and old.IsPlaying then old:Stop(0.15) end
	target.Idle = newIdle -- the game plays it again on its next frame if you are standing still
	return true
end

g.SB2ResetIdlePoses = function()
	local P, char = packs()
	local saved = g.SB2IdleOriginals
	if P and saved.char == char then
		for style, idle in pairs(saved) do
			if style ~= 'char' and type(P[style]) == 'table' then
				if P[style].Idle and P[style].Idle ~= idle and P[style].Idle.IsPlaying then P[style].Idle:Stop(0.15) end
				P[style].Idle = idle
			end
		end
	end
	table.clear(saved)
	return true
end

return g.SB2SetIdlePose
