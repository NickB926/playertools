--!nocheck
--[[
	HideSkills.lua — PlayerTools module.
	Picks which skills the bar at the bottom (HotkeyBar, 12 slots) shows, so you can watch the
	cooldowns of the ones you care about.

	The game fills the bar from your key-bound skills only, first 12. This hooks that list
	(Services.UI.Hotbar.SetSkills): hidden skills are taken out, so your next key-bound skills
	move up into the free slots. Skills with no key bound never show (same as the game).
	Visual only: clicking a slot uses the skill like normal, keys and auto skill are unchanged.

	getgenv().SB2SetHiddenSkills({ ['Heal'] = true, ... })   -- or an array of names
	Saved in PlayerTools/hidden_skills.json
]]
if game:GetService('Players').LocalPlayer.Name ~= 'NickB926' then return end
local g = getgenv()
if type(g.SB2HideSkillsStop) == 'function' then pcall(g.SB2HideSkillsStop) end

local HttpService = game:GetService('HttpService')
local RS = game:GetService('ReplicatedStorage')
local SAVE = 'PlayerTools/hidden_skills.json'
local UIFolder = RS.CardinalClient.MainModule.Services.UI

local hidden = {}
local function load()
	pcall(function()
		if isfile(SAVE) then
			for _, n in ipairs(HttpService:JSONDecode(readfile(SAVE))) do hidden[n] = true end
		end
	end)
end
local function save()
	local arr = {}
	for n in pairs(hidden) do arr[#arr + 1] = n end
	table.sort(arr)
	pcall(writefile, SAVE, HttpService:JSONEncode(arr))
end

local okH, Hotbar = pcall(require, UIFolder.Hotbar)
local okS, SkillsUI = pcall(require, UIFolder.Skills)
local okU, UI = pcall(require, UIFolder)
if not (okH and type(Hotbar) == 'table' and type(Hotbar.SetSkills) == 'function') then
	warn('[HideSkills] Hotbar module not found')
	return
end

-- keep the game's real SetSkills even if this file is loaded twice
local origSet = g.SB2HotbarOrigSetSkills or Hotbar.SetSkills
g.SB2HotbarOrigSetSkills = origSet

local function otherSkills(have)
	local extra = {}
	if not (okS and type(SkillsUI) == 'table' and type(SkillsUI.getSkills) == 'function') then return extra end
	local ok, list = pcall(SkillsUI.getSkills, true)
	if not ok or type(list) ~= 'table' then return extra end
	for _, sd in ipairs(list) do
		local n = sd.Name
		if not have[n] and not hidden[n] and not sd:FindFirstChild('NoHotbar') then
			extra[#extra + 1] = { SkillData = sd, Name = n, Hotkey = '' }
		end
	end
	table.sort(extra, function(a, b) return a.Name < b.Name end)
	return extra
end

local function filtered(list)
	local out, have = {}, {}
	for _, e in ipairs(list or {}) do
		if type(e) == 'table' and not hidden[e.Name] then
			out[#out + 1] = e
			have[e.Name] = true
		end
	end
	-- key-bound skills only: the game's list already holds every bound skill (it only shows
	-- the first 12), so taking hidden ones out lets the next bound skills move up
	return out
end

Hotbar.SetSkills = function(list, ...)
	return origSet(filtered(list), ...)
end

local function rebuild()
	if okU and type(UI) == 'table' and type(UI.updateHotbar) == 'function' then
		task.spawn(pcall, UI.updateHotbar)
	end
end

g.SB2SetHiddenSkills = function(list)
	table.clear(hidden)
	if type(list) == 'table' then
		for k, v in pairs(list) do
			if type(k) == 'string' and v == true then hidden[k] = true
			elseif type(v) == 'string' then hidden[v] = true end
		end
	end
	save()
	rebuild()
end
g.SB2GetHiddenSkills = function()
	local t = {}
	for n in pairs(hidden) do t[n] = true end
	return t
end
g.SB2HideSkillsStop = function()
	Hotbar.SetSkills = origSet
	table.clear(hidden)
	rebuild()
end

load()
rebuild()
return g.SB2SetHiddenSkills
