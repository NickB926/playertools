--!nocheck
-- One-shot: swap Angel's Grace <-> Ancient Godpiercer with different timings while
-- IdleBugWatch looks for a leftover idle. Always ends on Angel's Grace. Log: _idle_swap_test.txt
if game:GetService('Players').LocalPlayer.Name ~= 'NickB926' then return end
local g = getgenv()
local RS = game:GetService('ReplicatedStorage')
local LP = game:GetService('Players').LocalPlayer
local prof = RS.Profiles[LP.Name]
local LOGF = 'PlayerTools/_idle_swap_test.txt'
local lines = {}
local function log(s) lines[#lines + 1] = ('%6.2f %s'):format(os.clock() % 1000, s) pcall(writefile, LOGF, table.concat(lines, '\n')) end

local function itemById(id)
	for _, it in ipairs(prof.Inventory:GetChildren()) do if it.Value == id then return it end end
end
local MAIN = itemById(prof.Equip.Right.Value)
local TWOH
for _, it in ipairs(prof.Inventory:GetChildren()) do
	if it.Name == (getgenv().SB2IdleSwapTarget or 'Ancient Godpiercer') then TWOH = it break end
end
if not (MAIN and MAIN.Name == "Angel's Grace" and TWOH) then log('abort: main=' .. tostring(MAIN and MAIN.Name) .. ' 2h=' .. tostring(TWOH)) return end

-- watcher
if type(g.SB2IdleBugWatchStop) ~= 'function' then
	local fn = loadstring(readfile('PlayerTools/IdleBugWatch.lua'), 'IdleBugWatch')
	if fn then pcall(fn) end
end

local Skills
pcall(function() Skills = require(RS.CardinalClient.MainModule.Services.Skills) end)
local function hpOk()
	local ent = LP.Character and LP.Character:FindFirstChild('Entity')
	local h = ent and ent:FindFirstChild('Health')
	if not h then return false end
	local mx = ent:FindFirstChild('MaxHealth') and ent.MaxHealth.Value or h.Value
	return mx <= 0 or h.Value / mx >= 0.35
end
local function busy() return Skills and Skills.usingSkill and Skills.usingSkill ~= 'none' end

local function packNow()
	local a = LP.Character and LP.Character:FindFirstChild('Animate')
	local ok, env = pcall(getsenv, a)
	if not ok or type(env) ~= 'table' or type(env.PlayTrack) ~= 'function' then return '?' , {} end
	local packs, cur
	for _, v in pairs(debug.getupvalues(env.PlayTrack)) do
		if type(v) == 'table' and v.Unarmed then packs = v elseif type(v) == 'string' then cur = v end
	end
	local playing = {}
	if packs then
		for n, pk in pairs(packs) do if type(pk) == 'table' and pk.Idle and pk.Idle.IsPlaying then playing[#playing + 1] = n end end
	end
	table.sort(playing)
	return cur, playing
end

local function equip(it)
	local t = os.clock()
	local ok, r = pcall(function() return RS.Function:InvokeServer('Equipment', { 'EquipWeapon', it, 'Right' }) end)
	return ok, r, os.clock() - t
end

local delays = { 2, 1, 0.6, 0.4, 0.25, 0.25, 1.2, 0.3, 0.8, 0.25, 0.5, 2 }
log('start main=' .. MAIN.Name .. ' 2h=' .. TWOH.Name .. ' sheathed=' .. tostring(LP.Character and LP.Character:GetAttribute('Sheathed')))
local stopped
for i, d in ipairs(delays) do
	if not hpOk() then stopped = 'hp below 35%' break end
	local tries = 0
	while busy() and tries < 20 do task.wait(0.25) tries += 1 end
	local target = (i % 2 == 1) and TWOH or MAIN
	local ok, r, took = equip(target)
	task.wait(d)
	local cur, playing = packNow()
	log(('%2d -> %-18s ok=%s r=%s rtt=%.2f wait=%.2f | pack=%s idlePlaying=%s | sheathed=%s'):format(
		i, target.Name, tostring(ok), tostring(r), took, d, tostring(cur), table.concat(playing, ','), tostring(LP.Character and LP.Character:GetAttribute('Sheathed'))))
end
-- always end on the main weapon
if prof.Equip.Right.Value ~= MAIN.Value then
	for _ = 1, 5 do
		equip(MAIN)
		task.wait(0.6)
		if prof.Equip.Right.Value == MAIN.Value then break end
	end
end
task.wait(1.5)
local cur, playing = packNow()
log(('end: equipped=%s pack=%s idlePlaying=%s %s'):format(tostring(itemById(prof.Equip.Right.Value) and itemById(prof.Equip.Right.Value).Name), tostring(cur), table.concat(playing, ','), stopped and ('STOPPED: ' .. stopped) or ''))
log('watcher events:\n' .. tostring(g.SB2IdleBugWatchEvents and g.SB2IdleBugWatchEvents()))
print('[IdleSwapTest] done')
