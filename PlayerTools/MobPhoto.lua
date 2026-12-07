--[[
	PlayerTools/MobPhoto.lua (mob-photo-v4-shift) — NickB925
	Wiki pictures of a mob: copies a live mob (only on your screen), puts it alone high in the sky
	in front of a plain backdrop, and points your camera at it. Take the screenshot, then end it.
	  getgenv().SB2MobPhoto('Pumpkin Spider')    -- waits up to 120s for one to be alive
	  getgenv().SB2MobPhotoTurn(45)              -- spin the model (degrees)
	  getgenv().SB2MobPhotoZoom(1.2)             -- >1 = farther, <1 = closer
	  getgenv().SB2MobPhotoBg('dark'|'grey'|'white'|'green')
	  getgenv().SB2MobPhotoEnd()                 -- remove the copy, give the camera back
]]
if game:GetService('Players').LocalPlayer.Name ~= 'NickB925' then
	return
end
local G = getgenv()
if type(G.SB2MobPhotoEnd) == 'function' then
	pcall(G.SB2MobPhotoEnd)
end

local RunService = game:GetService('RunService')
local cam = workspace.CurrentCamera
local SPOT = Vector3.new(0, 3000, 0)
local BG = {
	dark = Color3.fromRGB(28, 30, 36),
	grey = Color3.fromRGB(120, 124, 132),
	white = Color3.fromRGB(235, 235, 235),
	green = Color3.fromRGB(0, 255, 0),
}
local S = { yaw = 0, zoom = 1, bg = 'dark' } -- yaw 0 = straight on, facing the camera

local function clear()
	if S.conn then
		S.conn:Disconnect()
		S.conn = nil
	end
	if S.folder then
		S.folder:Destroy()
		S.folder = nil
	end
	if S.camType then
		cam.CameraType = S.camType
		S.camType = nil
	end
end

local function findMob(name)
	local mobs = workspace:FindFirstChild('Mobs')
	for _, m in ipairs(mobs and mobs:GetChildren() or {}) do
		if m.Name == name and m:IsA('Model') and m:GetAttribute('Died') ~= true then
			return m
		end
	end
end

local function copyOf(mob)
	local was = mob.Archivable
	mob.Archivable = true
	for _, d in ipairs(mob:GetDescendants()) do
		pcall(function() d.Archivable = true end)
	end
	local c = mob:Clone()
	mob.Archivable = was
	for _, d in ipairs(c:GetDescendants()) do
		if d:IsA('BaseScript') or d:IsA('BillboardGui') or d:IsA('Humanoid') == false and d.Name == 'Entity' then
			d:Destroy()
		end
	end
	for _, d in ipairs(c:GetDescendants()) do
		if d:IsA('BasePart') then
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
		elseif d:IsA('Humanoid') then
			d.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
			d.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
		end
	end
	return c
end

local function place()
	local c = S.model
	if not c then return end
	-- v2: face the camera (camera sits on +Z). The mob's front = its root part's LookVector.
	local root = c:FindFirstChild('HumanoidRootPart') or c.PrimaryPart or c:FindFirstChildWhichIsA('BasePart', true)
	local look = root and root.CFrame.LookVector or Vector3.new(0, 0, -1)
	local flatLook = Vector3.new(look.X, 0, look.Z)
	if flatLook.Magnitude < 0.01 then flatLook = Vector3.new(0, 0, -1) end
	local cur = math.atan2(-flatLook.X, -flatLook.Z) -- yaw of the mob's facing
	local want = math.rad(180 + S.yaw) -- 180 = looking at +Z (the camera)
	local pivot = c:GetPivot()
	local spin = CFrame.Angles(0, want - cur, 0)
	c:PivotTo(CFrame.new(pivot.Position) * spin * (pivot - pivot.Position))
	-- then move so the centre of the VISIBLE parts sits on SPOT (v3: invisible hitbox parts
	-- made the box 100+ studs long and the mob tiny)
	local mn, mx
	for _, p in ipairs(c:GetDescendants()) do
		if p:IsA('BasePart') and p.Transparency < 0.95 and p.Size.Magnitude < 60 then
			local h = p.Size / 2
			for _, sx in ipairs({ -1, 1 }) do
				for _, sy in ipairs({ -1, 1 }) do
					for _, sz in ipairs({ -1, 1 }) do
						local w = p.CFrame:PointToWorldSpace(Vector3.new(h.X * sx, h.Y * sy, h.Z * sz))
						mn = mn and mn:Min(w) or w
						mx = mx and mx:Max(w) or w
					end
				end
			end
		end
	end
	local centre, size
	if mn then
		centre, size = (mn + mx) / 2, mx - mn
	else
		local cf
		cf, size = c:GetBoundingBox()
		centre = cf.Position
	end
	c:PivotTo(c:GetPivot() + (SPOT - centre))
	local r = math.max(size.X, size.Y, size.Z)
	S.radius = r
	S.backdrop.Size = Vector3.new(r * 12, r * 12, 1)
	S.backdrop.CFrame = CFrame.new(SPOT + Vector3.new(0, 0, -r * 3))
	S.backdrop.Color = BG[S.bg] or BG.dark
	S.floor.Size = Vector3.new(r * 12, 1, r * 12)
	S.floor.CFrame = CFrame.new(SPOT - Vector3.new(0, size.Y / 2 + 0.5, 0))
	S.floor.Color = S.backdrop.Color
end

G.SB2MobPhoto = function(name)
	clear()
	local mob
	local t0 = os.clock()
	repeat
		mob = findMob(name)
		if not mob then task.wait(0.5) end
	until mob or os.clock() - t0 > 120
	if not mob then
		warn('[MobPhoto] no live ' .. tostring(name) .. ' in 120s')
		return false
	end
	local folder = Instance.new('Folder')
	folder.Name = 'SB2MobPhoto'
	local c = copyOf(mob)
	c.Name = name .. ' (photo)'
	c.Parent = folder
	local function slab(n)
		local p = Instance.new('Part')
		p.Name = n
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.Material = Enum.Material.SmoothPlastic
		p.CastShadow = false
		p.Parent = folder
		return p
	end
	S.backdrop = slab('Backdrop')
	S.floor = slab('Floor')
	local light = Instance.new('PointLight')
	light.Range = 60
	light.Brightness = 1.5
	S.model = c
	folder.Parent = workspace
	S.folder = folder
	place()
	local lp = Instance.new('Part')
	lp.Anchored, lp.CanCollide, lp.Transparency = true, false, 1
	lp.CFrame = CFrame.new(SPOT + Vector3.new(0, S.radius, S.radius * 2))
	lp.Parent = folder
	light.Range = S.radius * 6
	light.Parent = lp
	S.camType = cam.CameraType
	cam.CameraType = Enum.CameraType.Scriptable
	S.conn = RunService.RenderStepped:Connect(function()
		local d = S.radius * 1.9 * S.zoom
		-- v4: shift = fraction of the half screen width to move the mob right (+) / left (-)
		local half = d * math.tan(math.rad(cam.FieldOfView / 2)) * (cam.ViewportSize.X / math.max(1, cam.ViewportSize.Y))
		local off = Vector3.new(-(S.shift or 0) * half, 0, 0)
		local eye = SPOT + off + Vector3.new(0, S.radius * 0.35, d)
		cam.CFrame = CFrame.lookAt(eye, SPOT + off)
	end)
	warn('[MobPhoto] showing ' .. name .. ' — take the screenshot, then SB2MobPhotoEnd()')
	return true
end
G.SB2MobPhotoTurn = function(deg)
	S.yaw += tonumber(deg) or 45
	place()
end
G.SB2MobPhotoZoom = function(z)
	S.zoom = math.clamp(tonumber(z) or 1, 0.3, 5)
end
G.SB2MobPhotoBg = function(name)
	S.bg = BG[name] and name or 'dark'
	place()
end
G.SB2MobPhotoShift = function(f)
	S.shift = math.clamp(tonumber(f) or 0, -0.9, 0.9)
end
G.SB2MobPhotoEnd = function()
	clear()
	S.model = nil
end
warn('[MobPhoto] loaded mob-photo-v4-shift')
