--[[
	PlayerTools/EmpressWings.lua  (empress-wings-v3)

	Puts the wings from the Empress of the Crimson Veil body aura (Sanguine Reverie Bundle) on
	your character, whatever body aura you have equipped (client-side: only you see them).

	The wings come from PlayerTools/EmpressWings.rbxmx (wing mesh, bones, bats, trails), saved
	off the real aura. If that file is missing and you are wearing the Empress aura, it captures
	the wings again and saves the file. While the real aura is on, the copy steps aside so the
	wings are not doubled.

	  getgenv().SB2EmpressWings.set(false)   -- take them off
	  getgenv().SB2EmpressWings.capture()    -- re-save the file from the worn aura
]]
local VERSION = 'empress-wings-v3'
local FILE = 'PlayerTools/EmpressWings.rbxmx'
local AURA = 'Empress of the Crimson Veil'
local IDLE = 'rbxassetid://107968128989852' -- the aura's WingsIdle animation
local COPY = 'SB2EmpressWings'

local G = getgenv()
local Players = game:GetService('Players')
local LP = Players.LocalPlayer

local S = G.SB2EmpressWings
if type(S) == 'table' and type(S.set) == 'function' then
	pcall(S.set, false)
end
S = { version = VERSION, on = false, status = 'off' }
G.SB2EmpressWings = S

local conns = {}
local template -- loaded Model (never parented)
local copy -- the one on the character
local turn = 0 -- goes up on every attach / switch: a slower, older attach sees it and stops

local function track(c)
	conns[#conns + 1] = c
	return c
end

local function itemsFolder()
	local ci = workspace:FindFirstChild('CharacterItems')
	return ci and ci:FindFirstChild(tostring(LP.UserId))
end

local function realAura()
	local f = itemsFolder()
	return f and f:FindFirstChild(AURA)
end

-- build the wings model from the worn aura (its UpperTorso holds RootPart bones + Plane.005 wing mesh)
local function buildFromAura(acc)
	local UT = acc and acc:FindFirstChild('UpperTorso')
	if not (UT and UT:FindFirstChild('RootPart') and UT:FindFirstChild('Plane.005')) then
		return nil
	end
	local model = Instance.new('Model')
	model.Name = COPY
	local root = Instance.new('Part')
	root.Name = 'UpperTorso' -- the WingsIdle animation's poses are rooted at a part named UpperTorso
	root.Size = UT.Size
	root.Transparency = 1
	root.CFrame = UT.CFrame
	root.Parent = model
	model.PrimaryPart = root
	for _, name in ipairs({ 'RootPart', 'Plane.005' }) do
		local c = UT[name]:Clone()
		c.CFrame = UT[name].CFrame
		c.Parent = root
		local wc = Instance.new('WeldConstraint')
		wc.Part0 = root
		wc.Part1 = c
		wc.Parent = root
	end
	local ac = UT:FindFirstChildOfClass('AnimationController')
	if ac then
		ac:Clone().Parent = root
	end
	return model
end

-- saveinstance ignores the path and writes Place_<id>_Inst_*.rbxmx in the workspace root
function S.capture()
	local m = buildFromAura(realAura())
	if not m then
		return false, 'wear the Empress of the Crimson Veil aura first'
	end
	local before = {}
	for _, f in ipairs(listfiles('')) do
		before[f] = true
	end
	pcall(saveinstance, m)
	local t0 = os.clock()
	while os.clock() - t0 < 10 do
		for _, f in ipairs(listfiles('')) do
			if not before[f] and f:match('Place_.-%.rbxmx?$') then
				task.wait(0.3)
				writefile(FILE, readfile(f))
				pcall(delfile, f)
				template = m
				return true, 'saved ' .. FILE
			end
		end
		task.wait(0.2)
	end
	template = m -- works this session even if the save failed
	return false, 'saveinstance wrote nothing (using the live copy this session)'
end

local function getTemplate()
	if template then
		return template
	end
	if isfile(FILE) then
		local ok, objs = pcall(function()
			return game:GetObjects(getcustomasset(FILE))
		end)
		if ok and type(objs) == 'table' and objs[1] then
			template = objs[1]
			return template
		end
	end
	if realAura() then
		S.capture()
	end
	return template
end

local function removeCopy()
	if copy then
		pcall(function() copy:Destroy() end)
		copy = nil
	end
end

local function attach(char)
	turn += 1
	local mine = turn
	removeCopy()
	if not (S.on and char) then
		return
	end
	if realAura() then
		S.status = 'real Empress aura is on, copy stepped aside'
		return
	end
	local tpl = getTemplate()
	local torso = char:WaitForChild('UpperTorso', 15)
	if mine ~= turn or not S.on then
		return -- switched off, or a newer attach started, while the wings file was loading
	end
	if not (tpl and torso) then
		S.status = tpl and 'no UpperTorso' or 'no wings saved yet: wear the Empress aura once'
		return
	end
	local src = tpl:Clone()
	local srcRoot = src.PrimaryPart or src:FindFirstChild('UpperTorso') or src:FindFirstChild('WingRoot')
	-- The wing mesh only bends with its bones when the rig root is a torso MeshPart (like the
	-- aura's own UpperTorso); with a plain Part the bones animate but the mesh stays frozen.
	-- Your character's UpperTorso is a MeshPart in every server, so a copy of it is the root.
	local was = torso.Archivable
	torso.Archivable = true
	local root = torso:Clone()
	torso.Archivable = was
	root:ClearAllChildren()
	root.Name = 'UpperTorso' -- the WingsIdle animation's poses are rooted at a part named UpperTorso
	root.Transparency = 1
	root.LocalTransparencyModifier = 1
	root.Size = srcRoot.Size
	root.CFrame = srcRoot.CFrame
	for _, d in ipairs(srcRoot:GetChildren()) do
		d.Parent = root
	end
	local m = Instance.new('Model')
	m.Name = COPY
	root.Parent = m
	m.PrimaryPart = root
	src:Destroy()
	-- WeldConstraints loaded from the file lose their offsets (parts snap onto the root), so
	-- replace them with Welds that carry the offsets from the saved positions.
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA('WeldConstraint') then
			d:Destroy()
		end
	end
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA('BasePart') then
			d.Anchored = false
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.Massless = true
			if d ~= root then
				local w = Instance.new('Weld')
				w.Part0 = root
				w.Part1 = d
				w.C0 = root.CFrame:ToObjectSpace(d.CFrame)
				w.Parent = root
			end
		end
	end
	local w = Instance.new('Weld')
	w.Part0 = torso
	w.Part1 = root
	w.Parent = root
	-- kept outside the character model (like the game's own CharacterItems), welded to your back
	local holder = workspace:FindFirstChild('SB2Cosmetics')
	if not holder then
		holder = Instance.new('Folder')
		holder.Name = 'SB2Cosmetics'
		holder.Parent = workspace
	end
	m.Parent = holder
	copy = m
	local ac = root:FindFirstChildOfClass('AnimationController') or Instance.new('AnimationController', root)
	if not ac:FindFirstChildOfClass('Animator') then
		Instance.new('Animator', ac)
	end
	local anim = Instance.new('Animation')
	anim.AnimationId = IDLE
	pcall(function()
		local tr = ac:LoadAnimation(anim)
		tr.Looped = true
		tr:Play()
	end)
	S.status = 'on'
end

local function refresh()
	attach(LP.Character)
end

function S.set(on)
	for _, c in ipairs(conns) do
		pcall(function() c:Disconnect() end)
	end
	table.clear(conns)
	S.on = on == true
	turn += 1
	removeCopy()
	if not S.on then
		S.status = 'off'
		return false
	end
	track(LP.CharacterRemoving:Connect(removeCopy)) -- the copy lives outside the character
	track(LP.CharacterAdded:Connect(function(char)
		task.wait(1)
		attach(char)
	end))
	-- step aside / come back when the real aura is equipped or removed
	task.spawn(function()
		local ci = workspace:WaitForChild('CharacterItems', 60)
		if not (ci and S.on) then return end
		local function hook(f)
			track(f.ChildAdded:Connect(function(c)
				if c.Name == AURA then task.wait(0.5) refresh() end
			end))
			track(f.ChildRemoved:Connect(function(c)
				if c.Name == AURA then task.wait(0.5) refresh() end
			end))
		end
		local f = itemsFolder()
		if f then
			hook(f)
		else
			track(ci.ChildAdded:Connect(function(c)
				if c.Name == tostring(LP.UserId) then hook(c) refresh() end
			end))
		end
	end)
	task.spawn(refresh)
	return true
end

-- stays off until the menu switch (or SB2EmpressWings.set(true)) turns it on
print('[EmpressWings] loaded ' .. VERSION)
return S
