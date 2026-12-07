--[[
	PlayerTools/OmlStat.lua  (oml-stat-v1)

	Adds an "OMLs" row to the Stats tab's Player Stats panel, right under
	"Instance Inventory Count". It counts every copy of these items in the inventory
	the panel is showing (yours, or the profile you're viewing):
	  Life's Limit, Hellreaver, Orenmir, Requiem, Oblivion, Cataclysm, Suspension

	Visual only, nothing is sent. The game refreshes the panel every second and this
	row updates with it.
	Remove: getgenv().SB2OmlStatRemove()
]]
if game:GetService('Players').LocalPlayer.Name ~= 'NickB926' then
	return
end

local G = getgenv()
local VERSION = 'oml-stat-v1'
local ROW = 'OMLs'
local AFTER = 'Instance Inventory Count'
local OMLS = {
	["Life's Limit"] = true,
	Hellreaver = true,
	Orenmir = true,
	Requiem = true,
	Oblivion = true,
	Cataclysm = true,
	Suspension = true,
}

if type(G.SB2OmlStatRemove) == 'function' then
	pcall(G.SB2OmlStatRemove)
end

local RS = game:GetService('ReplicatedStorage')
local LP = game:GetService('Players').LocalPlayer
local modScript = RS:WaitForChild('CardinalClient'):WaitForChild('MainModule'):WaitForChild('Services')
	:WaitForChild('UI'):WaitForChild('Stats'):WaitForChild('Categories'):WaitForChild('PlayerStats')
local ok, mod = pcall(require, modScript)
if not ok or type(mod) ~= 'table' or type(mod.Listed) ~= 'table' then
	warn('[OmlStat] Player Stats module not found')
	return
end

local function count()
	local prof = mod.Profile
	if typeof(prof) ~= 'Instance' then
		prof = RS:FindFirstChild('Profiles') and RS.Profiles:FindFirstChild(LP.Name)
	end
	local inv = prof and prof:FindFirstChild('Inventory')
	if not inv then
		return 0
	end
	local n = 0
	for _, it in ipairs(inv:GetChildren()) do
		if OMLS[it.Name] then
			n += 1
		end
	end
	return n
end

local entry = { Name = ROW, Callback = count }
local row -- our cloned panel row, if the panel was already built

local function placeRows()
	local contents = mod.CategoryClass and mod.CategoryClass.Contents
	if not contents then
		return
	end
	-- Rows all have LayoutOrder 0; give them explicit orders so ours sits in the right spot.
	for i, e in ipairs(mod.Listed) do
		local r = mod.Indexed and mod.Indexed[e.Name]
		if r then
			r.LayoutOrder = i * 10
		end
	end
end

-- If the panel already exists, its row must exist before the entry is listed
-- (the game's Update indexes Indexed[name] for every listed entry).
if type(mod.Indexed) == 'table' and next(mod.Indexed) and mod.CategoryClass and mod.CategoryClass.Contents then
	row = modScript.EntryTemplate:Clone()
	row.Name = ROW
	row.Parent = mod.CategoryClass.Contents
	mod.Indexed[ROW] = row
end

local pos = #mod.Listed + 1
for i, e in ipairs(mod.Listed) do
	if e.Name == AFTER then
		pos = i + 1
		break
	end
end
table.insert(mod.Listed, pos, entry)
placeRows()
pcall(function()
	if row then
		row.Holder.HeaderLabel.Text = mod.Stats.FormatStat(ROW, count())
	end
end)

G.SB2OmlStatRemove = function()
	local i = table.find(mod.Listed, entry)
	if i then
		table.remove(mod.Listed, i)
	end
	if mod.Indexed and mod.Indexed[ROW] == row then
		mod.Indexed[ROW] = nil
	end
	if row then
		row:Destroy()
	end
end
G.SB2OmlStatVersion = VERSION
print('[OmlStat] loaded ' .. VERSION .. ', OMLs = ' .. count())
