--[[
	PlayerTools/CrocAnims.lua  (croc-anims-v7-freakier)

	Wattlechin Crocodiles are solid meshes with no joints, so they slide around stiff. This builds one
	bendable copy of their mesh (bones: head, 4 legs, 4 tail pieces), puts it over every croc on the map
	and moves it: walking legs, tail sway, looking around when idle, a bite when it is next to a player.
	Only on your screen: the real croc (hitbox, position, health) is never touched, only hidden from view.

	  getgenv().SB2CrocAnims.set(true/false)   -- on/off (off puts the originals back)
	  getgenv().SB2CrocAnims.report()
	  getgenv().SB2FreakyCrocs.set(true/false) -- googly eyes, tongue, stands up and stares when you are close
]]
local VERSION = 'croc-anims-v7-freakier'
local G = getgenv()
if type(G.SB2CrocAnims) == 'table' and type(G.SB2CrocAnims.set) == 'function' then
	pcall(G.SB2CrocAnims.set, false)
end
local S = { version = VERSION, on = false }
G.SB2CrocAnims = S

local Players = game:GetService('Players')
local RunService = game:GetService('RunService')
local AssetService = game:GetService('AssetService')
local BODY = '5615598383'
local BEND = { ['5615598383'] = true, ['5615598381'] = true, ['5615598376'] = true, ['5615598380'] = true, ['5615598377'] = true, ['949996807'] = true }
local FAR = 5000 -- studs from the camera; further away the original is shown
-- whole map: near ones move every frame, far ones less often, ones behind the camera rarely
local function every(cam, pos)
	local d = (pos - cam.CFrame.Position).Magnitude
	if d < 60 then
		return 1
	end
	local _, seen = cam:WorldToViewportPoint(pos)
	return not seen and 10 or d < 200 and 1 or d < 500 and 2 or 4
end

-- Mesh space is the body part's space: +X forward, +Y up, +Z right.
local BONES = {
	{ 'Body', nil, Vector3.new(3, -0.6, 0) },
	{ 'Head', 'Body', Vector3.new(8.4, 0.2, 0) },
	{ 'Tail1', 'Body', Vector3.new(-1.5, -0.8, 0) },
	{ 'Tail2', 'Tail1', Vector3.new(-4, -0.9, 0) },
	{ 'Tail3', 'Tail2', Vector3.new(-7, -1, 0) },
	{ 'Tail4', 'Tail3', Vector3.new(-10, -1.1, 0) },
	{ 'FR', 'Body', Vector3.new(7.4, -0.5, 1.6) },
	{ 'FL', 'Body', Vector3.new(7.4, -0.5, -1.6) },
	{ 'BR', 'Body', Vector3.new(-0.3, -0.6, 1.6) },
	{ 'BL', 'Body', Vector3.new(-0.3, -0.6, -1.6) },
}
local AT = {}
for _, b in ipairs(BONES) do
	AT[b[1]] = b[3]
end

local function smooth(a, b, x)
	local t = math.clamp((x - a) / (b - a), 0, 1)
	return t * t * (3 - 2 * t)
end

local function weights(p) -- which bones a point follows, and how much
	local side = math.abs(p.Z)
	local right = p.Z > 0
	local leg = smooth(1.7, 2.6, side)
	if leg > 0 and p.X > 5 and p.X < 9.5 then
		return right and 'FR' or 'FL', leg, 'Body'
	elseif leg > 0 and p.X > -3 and p.X < 1.8 then
		return right and 'BR' or 'BL', leg, 'Body'
	end
	if p.X > 7.6 then
		return 'Head', smooth(7.6, 9.4, p.X), 'Body'
	end
	local chain = { { 'Body', 0.5 }, { 'Tail1', -2.7 }, { 'Tail2', -5.5 }, { 'Tail3', -8.5 }, { 'Tail4', -11.5 } }
	for i = 2, #chain do
		if p.X > chain[i][2] then
			return chain[i][1], smooth(chain[i - 1][2], chain[i][2], p.X), chain[i - 1][1]
		end
	end
	return 'Tail4', 1, 'Tail3'
end

local function idOf(part)
	return part:IsA('MeshPart') and part.MeshId:match('%d+') or nil
end

local function template(model, body) -- once: all the bendable meshes joined into one, with bones
	local out = AssetService:CreateEditableMesh()
	local ids = {}
	for _, b in ipairs(BONES) do
		ids[b[1]] = out:AddBone({ Name = b[1], ParentId = b[2] and ids[b[2]] or nil, CFrame = CFrame.new(b[3]), Virtual = false })
	end
	local done = {}
	for _, part in ipairs(model:GetChildren()) do
		local id = part:IsA('BasePart') and idOf(part)
		if id and BEND[id] and not done[id] then
			done[id] = true
			local src = AssetService:CreateEditableMeshAsync(Content.fromUri('rbxassetid://' .. id))
			local rel = body.CFrame:ToObjectSpace(part.CFrame)
			local scale = part.Size / part.MeshSize
			local color = out:AddColor(part.Color, 1)
			local vmap, nmap = {}, {}
			for _, v in ipairs(src:GetVertices()) do
				local p = rel * (src:GetPosition(v) * scale)
				local nv = out:AddVertex(p)
				vmap[v] = nv
				local a, w, b = weights(p)
				out:SetVertexBones(nv, { ids[a], ids[b] })
				out:SetVertexBoneWeights(nv, { w, 1 - w })
			end
			for _, f in ipairs(src:GetFaces()) do
				local vs, ns = src:GetFaceVertices(f), src:GetFaceNormals(f)
				local ok, nf = pcall(out.AddTriangle, out, vmap[vs[1]], vmap[vs[2]], vmap[vs[3]])
				if ok and nf then
					out:SetFaceColors(nf, { color, color, color })
					local mine = {}
					for i, n in ipairs(ns) do
						if not nmap[n] then
							local d = src:GetNormal(n)
							nmap[n] = out:AddNormal(d and rel:VectorToWorldSpace(d) or nil)
						end
						mine[i] = nmap[n]
					end
					if #mine == 3 then
						out:SetFaceNormals(nf, mine)
					end
				end
			end
			src:Destroy()
		end
	end
	local mesh = AssetService:CreateMeshPartAsync(Content.fromObject(out), { CollisionFidelity = Enum.CollisionFidelity.Box })
	mesh.Name = 'Croc'
	mesh.Anchored, mesh.CanCollide, mesh.CanQuery, mesh.CanTouch = true, false, false, false
	mesh.Material = Enum.Material.Pebble
	mesh.Color = Color3.new(1, 1, 1)
	local made = {}
	for _, b in ipairs(BONES) do
		local bone = mesh:FindFirstChild(b[1], true)
		if not bone then
			bone = Instance.new('Bone')
			bone.Name = b[1]
			bone.CFrame = CFrame.new(b[3] - (b[2] and AT[b[2]] or Vector3.zero))
			bone.Parent = b[2] and made[b[2]] or mesh
		else
			S.engineBones = true
		end
		made[b[1]] = bone
	end
	S.mesh, S.edit = mesh, out
	-- the mesh is centred on its own middle: how far that is from the body part's middle
	S.middle = out:GetCenter()
	return mesh
end

local crocs, conns, folder = {}, {}, nil

local function hide(c, on)
	for _, p in ipairs(c.parts) do
		p.LocalTransparencyModifier = on and 1 or 0
	end
	c.view.Parent = on and folder or nil
	c.shown = on
end

local function drop(model)
	local c = crocs[model]
	if c then
		crocs[model] = nil
		pcall(hide, c, false)
		c.view:Destroy()
	end
end

local function add(model)
	if crocs[model] or not S.on then
		return
	end
	local body, root = nil, model:FindFirstChild('HumanoidRootPart')
	for _, p in ipairs(model:GetChildren()) do
		if p:IsA('MeshPart') and idOf(p) == BODY then
			body = p
		end
	end
	if not (body and root) then
		return
	end
	if not S.mesh then
		if S.building then
			return
		end
		S.building = true
		local ok, err = pcall(template, model, body)
		S.building = false
		if not ok then
			S.err = tostring(err)
			warn('[CrocAnims] could not build: ' .. S.err)
			S.set(false)
			return
		end
		if not S.on or not model.Parent then
			return
		end
	end
	local c = { model = model, body = body, root = root, parts = {}, extra = {}, seed = math.random() * 50, walk = 0, sway = math.random() * 6, speed = 0, mark = root.Position, markAt = os.clock(), pace = 0, bite = -9, nextBite = 0 }
	c.view = Instance.new('Folder')
	c.view.Name = 'CrocView'
	c.mesh = S.mesh:Clone()
	c.mesh.Size = S.mesh.Size
	c.mesh.Parent = c.view
	c.bones = {}
	for _, b in ipairs(BONES) do
		c.bones[b[1]] = c.mesh:FindFirstChild(b[1], true)
	end
	for _, p in ipairs(model:GetChildren()) do
		if p:IsA('BasePart') and p.Transparency < 1 and p ~= root then
			c.parts[#c.parts + 1] = p
			local id = idOf(p)
			if not (id and BEND[id]) then -- eyes, and the one mesh Roblox will not let us open
				local copy = p:Clone()
				for _, d in ipairs(copy:GetDescendants()) do
					if not d:IsA('DataModelMesh') then
						d:Destroy()
					end
				end
				copy.Anchored, copy.CanCollide, copy.CanQuery, copy.CanTouch = true, false, false, false
				copy.LocalTransparencyModifier = 0
				copy.Parent = c.view
				c.extra[#c.extra + 1] = { o = copy, rel = body.CFrame:ToObjectSpace(p.CFrame), head = not id }
			end
		end
	end
	crocs[model] = c
end

local A = CFrame.Angles

-- ---------- freaky ----------
local LINKS = 14 -- pieces of tongue
local LINES = {
	'hey bestie 👀', 'i can smell you', 'nice ankles', 'where u going', 'i live in your walls', 'come closer', 'hehehehe', 'u look crunchy',
	'dont turn around', 'i counted your toes', 'new friend??', 'i seen what you did', 'blink twice', 'can i have a bite', 'im not a log',
}
local function freakParts(c, on)
	if not on then
		if c.freak then
			for _, o in ipairs(c.freak.all) do
				o:Destroy()
			end
			c.freak = nil
		end
		return
	end
	if c.freak then
		return
	end
	local f = { all = {}, eyes = {}, tongue = {} }
	local function part(shape, size, color)
		local o = Instance.new('Part')
		o.Name = 'Freaky'
		o.Shape, o.Size, o.Color = shape, size, color
		o.Material = Enum.Material.SmoothPlastic
		o.TopSurface, o.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		o.Anchored, o.CanCollide, o.CanQuery, o.CanTouch, o.CastShadow = true, false, false, false, false
		o.Parent = c.view
		f.all[#f.all + 1] = o
		return o
	end
	for i, side in ipairs({ -1, 1 }) do
		f.eyes[i] = {
			side = side,
			white = part(Enum.PartType.Ball, Vector3.one * (i == 1 and 1.9 or 1.6), Color3.new(1, 1, 1)), -- one bigger than the other
			pupil = part(Enum.PartType.Ball, Vector3.one * (i == 1 and 0.75 or 0.95), Color3.new(0, 0, 0)),
		}
	end
	for i = 1, LINKS do
		f.tongue[i] = part(Enum.PartType.Block, Vector3.new(0.72, 0.16, 0.95 - i * 0.04), Color3.fromRGB(255, 105, 140))
	end
	f.teeth, f.brows = {}, {}
	for i = 1, 8 do
		f.teeth[i] = part(Enum.PartType.Block, Vector3.new(0.16, 0.42, 0.2), Color3.fromRGB(250, 248, 235))
	end
	for i, e in ipairs(f.eyes) do
		f.brows[i] = { side = e.side, o = part(Enum.PartType.Block, Vector3.new(0.25, 0.28, 1.5), Color3.fromRGB(25, 18, 14)) }
	end
	local bubble = Instance.new('BillboardGui')
	bubble.Name = 'Freaky'
	bubble.Size, bubble.StudsOffsetWorldSpace = UDim2.fromOffset(190, 34), Vector3.new(0, 3.2, 0)
	bubble.MaxDistance, bubble.LightInfluence, bubble.Enabled = 90, 0, false
	bubble.Adornee = f.eyes[1].white
	local text = Instance.new('TextLabel')
	text.Size, text.BackgroundColor3, text.TextColor3 = UDim2.fromScale(1, 1), Color3.new(1, 1, 1), Color3.fromRGB(20, 20, 20)
	text.Font, text.TextSize = Enum.Font.FredokaOne, 17
	text.Parent = bubble
	local corner = Instance.new('UICorner')
	corner.CornerRadius = UDim.new(0, 12)
	corner.Parent = text
	bubble.Parent = c.view
	f.all[#f.all + 1] = bubble
	f.bubble, f.text, f.nextLine, f.lineEnds = bubble, text, os.clock() + math.random() * 5, 0
	c.freak = f
end

local function freakPose(c, now, dt, me) -- on its back legs, tail on the ground, head tilted at you
	local close = me and (me - c.root.Position).Magnitude < (S.near or 45)
	c.stand = (c.stand or 0) + ((close and 1 or 0) - (c.stand or 0)) * math.min(1, dt * 3)
	local up, t, B = c.stand, now + c.seed, c.bones
	local lean = math.rad(62) * up
	local hips = Vector3.new(-0.3, -1.5, 0)
	B.Tail1.Transform *= A(0, 0, -lean)
	local reach = math.max(0, math.sin(t * 1.3)) ^ 2 * 4.5 * up -- the neck stretches out and back
	local spin = t % 9 -- every 9 seconds the head goes all the way round
	spin = spin < 1.1 and smooth(0, 1.1, spin) * math.pi * 2 * up or 0
	local twitch = math.sin(t * 2.3) > 0.93 and math.sin(t * 70) * 0.25 or 0
	B.Head.Transform = CFrame.new(reach, 0, 0) * A(math.sin(t * 1.1) * 0.7, math.sin(t * 9) * 0.06 + twitch, 0) * B.Head.Transform * A(0, 0, -lean * 0.85) * A(spin, 0, 0)
	B.FR.Transform *= A(math.sin(t * 7) * 0.5 * up, 0.5 * up, 0) -- wiggly little arms
	B.FL.Transform *= A(math.sin(t * 7 + 1) * 0.5 * up, -0.5 * up, 0)
	B.BR.Transform *= A(0, 0, -lean * 0.8)
	B.BL.Transform *= A(0, 0, -lean * 0.8)
	return CFrame.new(hips) * A(0, math.sin(t * 5) * 0.12 * up, 0) * A(0, 0, lean) * CFrame.new(-hips)
end

local function freakFace(c, now, head, me) -- head: where head space is in the world
	local f, t = c.freak, now + c.seed
	local clear = c.body.Transparency
	for _, e in ipairs(f.eyes) do
		local pop = math.max(0, math.sin(t * 2.1 + e.side)) ^ 6 * 1.1 -- eyes pop out now and then
		local at = head * Vector3.new(8.9 + pop * 0.5, 1.55 + pop + math.sin(t * 6 + e.side) * 0.06, e.side * (0.85 + pop * 0.4))
		local forward = head:VectorToWorldSpace(Vector3.new(1, 0.15, 0))
		local to = me and (me + Vector3.new(0, 1.5, 0) - at).Unit or forward
		if to:Dot(forward) < -0.2 then
			to = forward -- cannot look through its own head
		end
		e.white.CFrame = CFrame.new(at)
		e.pupil.CFrame = CFrame.new(at + to * (e.white.Size.X / 2 - e.pupil.Size.X * 0.3))
		e.white.Transparency, e.pupil.Transparency = clear, clear
	end
	for i, b in ipairs(f.brows) do
		b.o.CFrame = head * CFrame.new(8.9, 2.85 + math.max(0, math.sin(t * 7 + i * 1.6)) * 0.55, b.side * 0.9) * A(b.side * -0.35, 0, 0)
		b.o.Transparency = clear
	end
	for i, o in ipairs(f.teeth) do -- a grin round the front of the snout
		local a = (i - 4.5) / 4.5 * 1.25
		o.CFrame = head * CFrame.new(11.75 + math.cos(a) * 0.75, 0.62 + math.abs(i - 4.5) * 0.05, math.sin(a) * 0.85) * A(0, -a, 0)
		o.Transparency = clear
	end
	local far = me and (me - head * Vector3.new(12, 0.7, 0)).Magnitude or 999
	if far < 80 and now > f.nextLine then
		f.nextLine, f.lineEnds = now + 5 + math.random() * 7, now + 2.8
		f.text.Text = LINES[math.random(#LINES)]
	end
	f.bubble.Enabled = now < f.lineEnds and clear < 1
	local want = far < 26 and 0.16 + math.sin(t * 3) * 0.1 or 0 -- close enough: the tongue goes for you
	local cf = head * CFrame.new(12.3, 0.4, 0)
	for i, o in ipairs(f.tongue) do -- hangs down, flops about
		cf *= A(0, math.sin(t * 8 - i * 0.8) * 0.2, (i < 6 and -0.17 or -0.05) + math.sin(t * 5 - i * 0.7) * 0.16)
		if want > 0 and (me - cf.Position).Magnitude > 1.5 then
			cf = cf:Lerp(CFrame.lookAt(cf.Position, me) * A(0, math.pi / 2, 0), want)
		end
		o.CFrame = cf * CFrame.new(0.3, 0, 0)
		o.Transparency = clear
		cf *= CFrame.new(0.58, 0, 0)
	end
end
local function nearPlayer(pos)
	for _, pl in ipairs(Players:GetPlayers()) do
		local ch = pl.Character
		local r = ch and ch:FindFirstChild('HumanoidRootPart')
		if r and (r.Position - pos).Magnitude < 16 then
			return true
		end
	end
	return false
end

local function animate(c, now, dt)
	local pos = c.root.Position
	-- Speed from how far it really got in a quarter second: next to a player crocs shake on the spot,
	-- and frame-by-frame speed made the legs and tail jump between walking and standing (flicker).
	local now0 = now - c.markAt
	if now0 > 0.25 then
		local got = Vector3.new(pos.X - c.mark.X, 0, pos.Z - c.mark.Z).Magnitude
		c.pace = got > 20 and 0 or got / now0
		c.mark, c.markAt = pos, now
	end
	c.speed += ((c.pace > 1.5 and c.pace or 0) - c.speed) * math.min(1, dt * 4)
	local go = math.clamp(c.speed / 6, 0, 1) -- 0 standing, 1 walking
	c.walk += math.min(c.speed * 0.6, 11) * dt -- legs follow the ground, but never a blur
	c.sway += (1.3 + go * math.min(c.speed * 0.45, 5)) * dt -- always runs forward smoothly
	local t = now + c.seed
	local w = c.walk

	if now > c.nextBite then
		c.nextBite = now + 1.4 + math.random()
		if nearPlayer(c.body.CFrame * Vector3.new(9, 0, 0)) then
			c.bite = now
		end
	end
	local b = (now - c.bite) / 0.5
	local rear, snap = 0, 0
	if b < 1 then
		rear = b < 0.45 and smooth(0, 0.45, b) or 1 - smooth(0.45, 0.6, b) -- head up...
		snap = smooth(0.45, 0.6, b) * (1 - smooth(0.7, 1, b)) -- ...then down and forward
	end

	local wave = 0.05 + 0.06 * go
	local ph = c.sway
	local B = c.bones
	local bob = math.sin(t * 1.8) * 0.04 * (1 - go) + math.abs(math.sin(w)) * 0.12 * go
	B.Body.Transform = CFrame.new(snap * 0.9, bob, 0) * A(math.sin(w) * 0.05 * go, math.sin(w) * 0.07 * go, 0)
	local look = math.sin(t * 0.6) * math.sin(t * 0.23) * 0.28 * (1 - go)
	B.Head.Transform = A(0, look - math.sin(w) * 0.13 * go + math.sin(b * 25) * 0.12 * snap, rear * 0.38 - snap * 0.16 + math.sin(t * 1.8) * 0.02)
	for i = 1, 4 do
		B['Tail' .. i].Transform = A(0, math.sin(ph - i * 0.75) * wave * (0.7 + i * 0.2), 0)
	end
	-- diagonal legs move together, like a real croc
	for name, q in pairs({ FR = { 1, 0 }, BL = { -1, 0 }, FL = { -1, math.pi }, BR = { 1, math.pi } }) do
		local s, p = q[1], w + q[2]
		local swing = math.sin(p) * 0.38 * go
		local lift = math.max(0, math.cos(p)) * 0.28 * go
		B[name].Transform = CFrame.new(0, -bob, 0) * A(-s * lift, s * swing, 0)
	end

	local at = c.body.CFrame
	local meme = G.SB2MobMeme -- PlayerTools/MobMeme.lua: meme mode
	local wild, _, wt
	if type(meme) == 'table' and meme.on and not S.freaky then -- freaky wins
		wild, _, wt = meme.move(c.model, now, 4)
	end
	if wild then
		at = c.root.CFrame * wild * c.root.CFrame:Inverse() * at
		for i = 1, 4 do
			B['Tail' .. i].Transform = A(0, math.sin(wt * 16 - i) * 0.6, math.sin(wt * 11 - i) * 0.35)
		end
		B.Head.Transform = A(math.sin(wt * 19) * 0.5, math.sin(wt * 23) * 0.6, math.sin(wt * 15) * 0.5)
		for i, name in ipairs({ 'FR', 'BL', 'FL', 'BR' }) do
			B[name].Transform = A(0, 0, -wt * 20 + i * 1.6)
		end
	end
	local mine = Players.LocalPlayer.Character
	mine = mine and mine:FindFirstChild('HumanoidRootPart')
	local me = mine and mine.Position
	freakParts(c, S.freaky == true)
	if S.freaky then
		at *= freakPose(c, now, dt, me)
	end
	c.mesh.CFrame = at * CFrame.new(S.middle)
	local bodyMove = CFrame.new(AT.Body) * B.Body.Transform * CFrame.new(-AT.Body)
	local headMove = bodyMove * CFrame.new(AT.Head) * B.Head.Transform * CFrame.new(-AT.Head)
	for _, e in ipairs(c.extra) do
		e.o.CFrame = at * (e.head and headMove or bodyMove) * e.rel
		e.o.Transparency = c.body.Transparency
	end
	if c.freak then
		freakFace(c, now, at * headMove, me)
	end
	c.mesh.Transparency = c.body.Transparency
end

function S.set(on)
	on = on == true
	if on == S.on then
		return
	end
	S.on = on
	if not on then
		for _, x in ipairs(conns) do
			x:Disconnect()
		end
		conns = {}
		for model in pairs(crocs) do
			drop(model)
		end
		if folder then
			folder:Destroy()
			folder = nil
		end
		if S.mesh then
			S.mesh:Destroy()
			S.edit:Destroy()
			S.mesh, S.edit = nil, nil
		end
		return
	end
	S.err = nil
	folder = Instance.new('Folder')
	folder.Name = 'SB2CrocAnims'
	folder.Parent = workspace
	local lastScan = -9
	conns[1] = RunService.PreSimulation:Connect(function(dt)
		local now = os.clock()
		if now - lastScan > 1 then
			lastScan = now
			local mobs = workspace:FindFirstChild('Mobs')
			for _, m in ipairs(mobs and mobs:GetChildren() or {}) do
				if not crocs[m] and m:IsA('Model') and m.Name:find('Crocodile', 1, true) then
					task.spawn(add, m)
				end
			end
		end
		local cam = workspace.CurrentCamera
		local eye = cam.CFrame.Position
		S.frame = (S.frame or 0) + 1
		local t0 = os.clock()
		local shown = 0
		for model, c in pairs(crocs) do
			if not model:IsDescendantOf(workspace) or not c.body.Parent or not c.root.Parent then
				drop(model)
			else
				local near = (c.root.Position - eye).Magnitude < FAR
				if near ~= (c.shown == true) then
					hide(c, near)
					c.mark, c.markAt, c.pace = c.root.Position, now, 0
				end
				if near then
					shown += 1
					c.wait = (c.wait or 0) + dt
					c.skip = (c.skip or 0) + 1
					if c.skip >= every(cam, c.root.Position) then
						animate(c, now, math.min(c.wait, 0.25))
						c.wait, c.skip = 0, 0
					end
				end
			end
		end
		S.shown, S.ms = shown, (S.ms or 0) * 0.95 + (os.clock() - t0) * 1000 * 0.05
	end)
end

function S.report()
	local n = 0
	for _ in pairs(crocs) do
		n += 1
	end
	return ('%s on=%s crocs=%d shown=%s ms=%.2f err=%s'):format(VERSION, tostring(S.on), n, tostring(S.shown), S.ms or 0, tostring(S.err))
end
S.crocs = function()
	return crocs
end

G.SB2FreakyCrocs = {
	set = function(on)
		S.freaky = on == true
	end,
}

print('[CrocAnims] loaded ' .. VERSION)
return S
