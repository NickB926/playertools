--[[
	PlayerTools/MobMeme.lua  (mob-meme-v4-chests)

	Meme mode: every mob on the map goes insane (chests too). Only on your screen: a copy of the mob
	does the moves while the real one (hitbox, position, health) stays where it is, hidden from view.
	Animated crocodiles do it with their own bones (CrocAnims.lua asks this file for the moves).

	  getgenv().SB2MobMeme.set(true/false)
	  getgenv().SB2MobMeme.report()
]]
local VERSION = 'mob-meme-v4-chests'
local G = getgenv()
if type(G.SB2MobMeme) == 'table' and type(G.SB2MobMeme.set) == 'function' then
	pcall(G.SB2MobMeme.set, false)
end
local S = { version = VERSION, on = false }
G.SB2MobMeme = S

local RunService = game:GetService('RunService')
local FAR, MOST, MOST_PARTS, ALL_PARTS = 5000, 150, 80, 3000
-- whole map: near ones move every frame, far ones less often, ones behind the camera rarely
local function every(cam, pos)
	local d = (pos - cam.CFrame.Position).Magnitude
	if d < 60 then
		return 1
	end
	local _, seen = cam:WorldToViewportPoint(pos)
	return not seen and 10 or d < 200 and 1 or d < 500 and 2 or 4
end
local A, V = CFrame.Angles, CFrame.new
local sin, abs, pi = math.sin, math.abs, math.pi

-- every move: (time, height of the mob) -> where the body goes, and how big it is
local MOVES = {
	{ 'helicopter', function(t, h) return V(0, h * 0.6 + sin(t * 3) * h * 0.3, 0) * A(sin(t * 5) * 0.3, t * 22, 0), 1 end },
	{ 'breakdance', function(t, h) return V(0, h * 0.1, 0) * A(pi + sin(t * 9) * 0.25, 0, sin(t * 7) * 0.25) * A(0, t * 13, 0), 1 end },
	{ 'moonflip', function(t, h)
		local p = (t * 0.75) % 1
		return V(0, 4 * p * (1 - p) * (h * 2 + 6), 0) * A(-p * pi * 4, 0, 0), 1
	end },
	{ 'shaking', function(t, h) return V(sin(t * 61) * 0.6, abs(sin(t * 17)) * 1.2, sin(t * 53) * 0.6) * A(sin(t * 47) * 0.35, sin(t * 39) * 0.5, sin(t * 43) * 0.35), 1 end },
	{ 'balloon', function(t, h)
		local k = 1.15 + sin(t * 6) * 0.65
		return V(0, h * 0.5 * (k - 1), 0) * A(0, sin(t * 4) * 1.2, sin(t * 6) * 0.2), k
	end },
	{ 'zoomies', function(t, h) return A(0, t * 5, 0) * V(7, abs(sin(t * 12)) * 2, 0) * A(0, 0, sin(t * 12) * 0.5), 1 end },
	{ 'tumble', function(t, h) return V(0, h * 0.4 + abs(sin(t * 5)) * 3, 0) * A(t * 8, t * 5, t * 6), 1 end },
}

local picks = setmetatable({}, { __mode = 'k' })
local function pick(model) -- the same mob keeps the same problem
	local p = picks[model]
	if p == nil then
		p = { move = MOVES[math.random(#MOVES)], seed = math.random() * 40 }
		picks[model] = p
	end
	return p
end

function S.move(model, now, h) -- for CrocAnims: nil when this one stays normal
	local p = S.on and pick(model)
	if p then
		local cf, k = p.move[2](now + p.seed, h)
		return cf, k, now + p.seed
	end
end

local KEEP = { 'DataModelMesh', 'Decal', 'SurfaceAppearance', 'Bone' }
local wild, folder, conn = {}, nil, nil

local function drop(model)
	local w = wild[model]
	if w then
		wild[model] = nil
		for _, x in ipairs(w.parts) do
			x.from.LocalTransparencyModifier = 0
		end
		w.view:Destroy()
	end
end

local function add(model, root)
	local p = pick(model)
	if not p then
		return
	end
	local w = { root = root, pick = p, parts = {}, view = Instance.new('Folder') }
	for _, from in ipairs(model:GetDescendants()) do
		if from:IsA('BasePart') and from.Transparency < 1 and from ~= root and #w.parts < MOST_PARTS then
			local arch = from.Archivable
			from.Archivable = true
			local o = from:Clone()
			from.Archivable = arch
			if o then
				for _, d in ipairs(o:GetDescendants()) do
					local keep = false
					for _, class in ipairs(KEEP) do
						keep = keep or d:IsA(class)
					end
					if not keep then
						d:Destroy()
					end
				end
				o.Anchored, o.CanCollide, o.CanQuery, o.CanTouch, o.Massless = true, false, false, false, true
				o.LocalTransparencyModifier = 0
				o.Parent = w.view
				local mesh = o:FindFirstChildWhichIsA('SpecialMesh')
				w.parts[#w.parts + 1] = { from = from, o = o, size = from.Size, mesh = mesh, scale = mesh and mesh.Scale }
			end
		end
	end
	if #w.parts == 0 then
		w.view:Destroy()
		picks[model] = false
		return
	end
	local _, size = model:GetBoundingBox()
	w.h = math.clamp(math.min(size.Y, root.Size.Y * 3), 2, 16)
	w.view.Name = model.Name
	w.view.Parent = folder
	wild[model] = w
end

local function scan(eye)
	local mobs = workspace:FindFirstChild('Mobs')
	local near = {}
	local croc = G.SB2CrocAnims
	local crocs = type(croc) == 'table' and croc.on and croc.crocs and croc.crocs() or {}
	for _, m in ipairs(mobs and mobs:GetChildren() or {}) do
		local root = m:IsA('Model') and m:FindFirstChild('HumanoidRootPart')
		if root and not crocs[m] and pick(m) then
			local d = (root.Position - eye).Magnitude
			if d < FAR then
				near[#near + 1] = { m = m, root = root, d = d }
			end
		end
	end
	table.sort(near, function(a, b)
		return a.d < b.d
	end)
	local want = {}
	for i = 1, math.min(MOST, #near) do
		want[near[i].m] = near[i].root
	end
	for m in pairs(wild) do
		if not want[m] then
			drop(m)
		end
	end
	local parts, new = S.total or 0, 0
	for i = 1, math.min(MOST, #near) do -- nearest first, a few at a time so nothing hitches
		if new >= 6 or parts > ALL_PARTS then
			break
		end
		if not wild[near[i].m] then
			add(near[i].m, near[i].root)
			new += 1
		end
	end
end

function S.set(on)
	on = on == true
	if on == S.on then
		return
	end
	S.on = on
	if not on then
		if conn then
			conn:Disconnect()
			conn = nil
		end
		for m in pairs(wild) do
			drop(m)
		end
		if folder then
			folder:Destroy()
			folder = nil
		end
		return
	end
	folder = Instance.new('Folder')
	folder.Name = 'SB2MobMeme'
	folder.Parent = workspace
	local last = -9
	conn = RunService.PreRender:Connect(function()
		local now = os.clock()
		if now - last > 0.7 then
			last = now
			local ok, err = pcall(scan, workspace.CurrentCamera.CFrame.Position)
			S.err = not ok and tostring(err) or S.err
		end
		local list, at, total = {}, {}, 0
		local cam = workspace.CurrentCamera
		for m, w in pairs(wild) do
			if not w.root:IsDescendantOf(workspace) then
				drop(m)
				continue
			end
			total += #w.parts
			w.skip = (w.skip or 0) + 1
			if w.skip >= every(cam, w.root.Position) then
				w.skip = 0
				local cf, k = w.pick.move[2](now + w.pick.seed, w.h)
				local base = w.root.CFrame
				local go, back = base * cf, base:Inverse()
				for _, x in ipairs(w.parts) do
					local rel = back * x.from.CFrame
					if k ~= 1 then
						rel = rel.Rotation + rel.Position * k
						x.o.Size = x.size * k
						if x.mesh and x.mesh.MeshType == Enum.MeshType.FileMesh then
							x.mesh.Scale = x.scale * k
						end
					end
					x.from.LocalTransparencyModifier = 1
					x.o.Transparency = x.from.Transparency
					list[#list + 1], at[#at + 1] = x.o, go * rel
				end
			end
		end
		workspace:BulkMoveTo(list, at, Enum.BulkMoveMode.FireCFrameChanged)
		S.parts, S.total = #list, total
		S.ms = (S.ms or 0) * 0.95 + (os.clock() - now) * 50
	end)
end

function S.report()
	local n, moves = 0, {}
	for m, w in pairs(wild) do
		n += 1
		moves[#moves + 1] = m.Name .. '=' .. w.pick.move[1]
	end
	return ('%s on=%s wild=%d moved=%s ms=%.2f err=%s [%s]'):format(VERSION, tostring(S.on), n, tostring(S.parts), S.ms or 0, tostring(S.err), table.concat(moves, ', '))
end
S.wild = function()
	return wild
end

print('[MobMeme] loaded ' .. VERSION)
return S
