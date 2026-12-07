-- MeshForge: clear the trees and rocks around you (only on your screen) so they stop blocking the
-- ultimates and the camera. Everything is stashed, not deleted: S.clearRestore() puts it all back.
--   S.clearAround(radius)  hide trees / rocks / bushes within radius studs (default 220); returns how many
--   S.clearRestore()       put everything back
local G = getgenv()
local S = G.MFSwing
assert(S, 'load MeshForge_Swings.lua first')
local lp = game:GetService('Players').LocalPlayer

local WORDS = { 'tree', 'rock', 'bush', 'arch', 'stump', 'log', 'shrub', 'palm', 'foliage', 'plant', 'flower', 'vines', 'ivy', 'leaf', 'leaves', 'mushroom', 'fern' }
local function matches(name)
	name = string.lower(name)
	for _, w in ipairs(WORDS) do if string.find(name, w, 1, true) then return true end end
	return false
end
G.MFClearedMap = G.MFClearedMap or {}
local function stash()
	if not G.MFClearStash then G.MFClearStash = Instance.new('Folder'); G.MFClearStash.Name = 'MFClearStash' end
	return G.MFClearStash
end
local function posOf(inst)
	if inst:IsA('BasePart') then return inst.Position end
	if inst:IsA('Model') then local ok, cf = pcall(inst.GetPivot, inst); if ok then return cf.Position end end
	local p = inst:FindFirstChildWhichIsA('BasePart', true)
	return p and p.Position
end
local function isCharacterish(inst)
	local a = inst
	while a and a ~= workspace do
		if a:FindFirstChildOfClass('Humanoid') then return true end
		a = a.Parent
	end
	return false
end

function S.clearAround(radius)
	radius = radius or 220
	local ch = lp.Character
	local root = ch and ch:FindFirstChild('HumanoidRootPart')
	if not root then return 0 end
	local c = root.Position
	local n = 0
	local roots = {}
	for _, top in ipairs(workspace:GetChildren()) do
		if top ~= workspace.CurrentCamera and top ~= ch and top.Name ~= 'CharacterItems' and not top:IsA('Terrain') and not top:FindFirstChildOfClass('Humanoid') then
			roots[#roots + 1] = top
		end
	end
	local picked = {}
	for _, top in ipairs(roots) do
		-- a tree/rock sitting straight in workspace counts too, not just ones inside folders
		if (top:IsA('Model') or top:IsA('BasePart')) and matches(top.Name) and not picked[top] then
			local p = posOf(top)
			if p and Vector3.new(p.X - c.X, 0, p.Z - c.Z).Magnitude < radius then picked[top] = true end
		end
		for _, d in ipairs(top:GetDescendants()) do
			if (d:IsA('Model') or d:IsA('BasePart')) and matches(d.Name) then
				-- take the outermost matching piece so a whole tree goes at once
				local a, outer = d.Parent, d
				while a and a ~= top do if (a:IsA('Model') or a:IsA('BasePart')) and matches(a.Name) then outer = a end a = a.Parent end
				if not picked[outer] then
					local p = posOf(outer)
					if p and Vector3.new(p.X - c.X, 0, p.Z - c.Z).Magnitude < radius and not isCharacterish(outer) then
						picked[outer] = true
					end
				end
			end
		end
	end
	local box = stash()
	for inst in pairs(picked) do
		if inst.Parent and inst.Parent ~= box then
			table.insert(G.MFClearedMap, { inst = inst, parent = inst.Parent })
			inst.Parent = box
			n += 1
		end
	end
	return n
end

function S.clearRestore()
	local n = 0
	for i = #G.MFClearedMap, 1, -1 do
		local r = G.MFClearedMap[i]
		if r.inst and r.parent and r.parent.Parent then pcall(function() r.inst.Parent = r.parent end); n += 1 end
	end
	G.MFClearedMap = {}
	return n
end
function S.clearCount() return #G.MFClearedMap end
-- the whole map at once (the ultimates call this so the far camera shots aren't full of trees)
function S.clearAll() return S.clearAround(math.huge) end

print('[MeshForge] tree clearing ready')
return true
