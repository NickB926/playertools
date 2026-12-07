-- MeshForge: Crimson Oath, the blood katana.
-- A blackened katana with a crimson hamon that burns like blood-fire, veins of blood running through the
-- steel, blood flowing down the groove, a thorn vine coiling up from the guard, a black rose tsuba ringed
-- with thorns, and a crimson tassel with a blood crystal. Blood drops circle the blade.
-- Every hit feeds Bloodlust; at full Bloodlust the next swing unleashes one of its ultimates.
local G = getgenv()
local M = G.MeshForge
local S = G.MFSwing
assert(M and M.customs and M.newBuilder, 'load MeshForge.lua + MeshForge_Customs.lua first')
assert(S and S.orreryKit, 'load MeshForge_Orrery.lua first (Crimson Oath uses its effects kit)')
local K = S.orreryKit
local RunService = game:GetService('RunService')
local TweenService = game:GetService('TweenService')
local Debris = game:GetService('Debris')
local Lighting = game:GetService('Lighting')
local lp = game:GetService('Players').LocalPlayer

local NAME = 'Crimson Oath'
local function C(r, g, b) return Color3.fromRGB(r, g, b) end
local function V(x, y, z) return Vector3.new(x, y, z or 0) end
local function NS(a, b) return NumberSequence.new({ NumberSequenceKeypoint.new(0, a), NumberSequenceKeypoint.new(1, b) }) end
local rad = math.rad
local lerpList = M.lerpList
local sphere, torus = M.shapes.sphere, M.shapes.torus
local TEX_SPARK = 'rbxasset://textures/particles/sparkles_main.dds'
local TEX_SMOKE = 'rbxasset://textures/particles/smoke_main.dds'
local SR = Random.new()

-- palette
local BLOOD, BLOOD2, HOT, DEEP = C(220, 18, 40), C(150, 6, 22), C(255, 90, 100), C(70, 4, 14)
local BLACK, BLACK2, IRON = C(26, 20, 24), C(44, 32, 38), C(64, 52, 58)
local GOLD = C(92, 30, 36)

-- =====================================================================================================
-- the model (grip at the origin, blade up +Y; edge toward +X, spine toward -X)
-- =====================================================================================================
local Y0, Y1 = 1.95, 13.4
local L = Y1 - Y0
local KISS = 0.88
local function curveX(uu) return -0.6 * uu * uu end
local function fullW(uu) return 0.38 - 0.11 * uu end
local function width(uu)
	local w = fullW(uu)
	if uu > KISS then local k = (uu - KISS) / (1 - KISS); w = w * math.max(0.02, 1 - k ^ 1.7) end
	return w
end
local function thick(uu) return 0.078 - 0.032 * uu end
local function spineX(uu) return curveX(uu) - fullW(uu) / 2 end
local function edgeX(uu) return spineX(uu) + width(uu) end
local function shinogiX(uu) return spineX(uu) + width(uu) * 0.32 end
local function tz(uu) return thick(uu) * (uu > KISS and math.max(0.15, 1 - ((uu - KISS) / (1 - KISS)) ^ 2) or 1) end
-- the surface height of the flat (between edge and shinogi) at x
local function flatZ(uu, x)
	local ex, shx = edgeX(uu), shinogiX(uu)
	local k = math.clamp((ex - x) / math.max(0.001, ex - shx), 0, 1)
	return tz(uu) * k
end
local function ridgeZ(uu, x)
	local sx, shx = spineX(uu), shinogiX(uu)
	local k = math.clamp((x - sx) / math.max(0.001, shx - sx), 0, 1)
	return tz(uu) * (0.62 + 0.38 * k)
end
-- the hamon line: a wild, flame-like wave a third of the way up from the edge
local function hamonX(uu)
	local w = width(uu)
	local p = 0.5 + 0.5 * math.sin(uu * 44)
	local wave = p * p * p * 0.7 + 0.18 * math.sin(uu * 17 + 1.3) + 0.08 * math.sin(uu * 123)
	return edgeX(uu) - w * (0.18 + 0.2 * wave)
end

M.themes[NAME] = ColorSequence.new({ ColorSequenceKeypoint.new(0, C(255, 200, 200)), ColorSequenceKeypoint.new(0.4, BLOOD), ColorSequenceKeypoint.new(1, DEEP) })
M.customs[NAME] = function()
	local list = {}
	local function addB(b) list[#list + 1] = b return b end
	local steel = addB(M.newBuilder(Enum.Material.Metal))
	local dark = addB(M.newBuilder(Enum.Material.Metal))
	local wrap = addB(M.newBuilder(Enum.Material.Fabric))
	local glow = addB(M.newBuilder(Enum.Material.Neon))
	glow.fx = { light = BLOOD, range = 12, brightness = 1.8, particles = {
		-- crimson mist curling off the blade
		{ color = ColorSequence.new(C(160, 10, 30), C(60, 0, 10)), rate = 10, life = NumberRange.new(1, 1.8), speed = NumberRange.new(0, 0.3), size = NS(0.5, 1.4), texture = TEX_SMOKE, transparency = NS(0.7, 1) },
		-- blood drips falling from the edge
		{ color = ColorSequence.new(HOT, BLOOD2), rate = 6, life = NumberRange.new(0.6, 0.9), speed = NumberRange.new(0, 0.2), size = NS(0.06, 0.03), texture = TEX_SPARK, accel = Vector3.new(0, -18, 0) },
		{ color = ColorSequence.new(C(255, 200, 200), BLOOD), rate = 12, life = NumberRange.new(0.4, 0.8), speed = NumberRange.new(0.2, 0.8), size = NS(0.07, 0), texture = TEX_SPARK },
	} }
	local blood = addB(M.newBuilder(Enum.Material.Neon)); blood.transparency = 0.25

	-- ---------- blade ----------
	local steps = 120
	local rings, cols = {}, {}
	for i = 0, steps do
		local uu = i / steps
		local y = Y0 + uu * L
		local w, t = width(uu), tz(uu)
		local sx, ex, shx = spineX(uu), edgeX(uu), shinogiX(uu)
		rings[#rings + 1] = { V(ex, y, 0), V(shx, y, t), V(sx + w * 0.04, y, t * 0.62), V(sx, y, 0), V(sx + w * 0.04, y, -t * 0.62), V(shx, y, -t) }
		cols[#cols + 1] = BLACK:Lerp(BLACK2, uu)
	end
	steel:loft(rings, cols, true, true)
	-- the glowing edge
	local edge = {}
	for i = 0, steps, 2 do local uu = i / steps; edge[#edge + 1] = V(edgeX(uu) + 0.004, Y0 + uu * L, 0) end
	glow:tube(edge, { { 0, 0.012 }, { 0.9, 0.01 }, { 1, 0.004 } }, { { 0, BLOOD2 }, { 0.6, BLOOD }, { 1, HOT } }, { seg = 4, sub = 1 })
	for _, sz in ipairs({ 1, -1 }) do
		-- hamon of blood-fire
		local hm = {}
		for i = 0, 420 do
			local uu = i / 420 * 0.985
			local x = hamonX(uu)
			hm[#hm + 1] = V(x, Y0 + uu * L, sz * (flatZ(uu, x) + 0.014))
		end
		glow:tube(hm, { { 0, 0.016 }, { 0.5, 0.02 }, { 1, 0.008 } }, { { 0, BLOOD2 }, { 0.4, BLOOD }, { 1, HOT } }, { seg = 4, sub = 1 })
		-- ridge line (shinogi) in dull iron
		local rl = {}
		for i = 0, steps, 3 do local uu = i / steps * KISS; rl[#rl + 1] = V(shinogiX(uu), Y0 + uu * L, sz * (tz(uu) + 0.002)) end
		dark:tube(rl, 0.006, IRON, { seg = 3, sub = 1 })
		-- blood veins branching from the hamon up toward the ridge
		for v = 1, 11 do
			local uu = 0.05 + v * 0.072 + SR:NextNumber(-0.015, 0.015)
			if uu > 0.84 then break end
			local x0 = hamonX(uu)
			local pts = {}
			local x, u2 = x0, uu
			for s = 0, 5 do
				pts[#pts + 1] = V(x, Y0 + u2 * L, sz * (flatZ(u2, x) + 0.005))
				x = x - width(uu) * 0.11
				u2 = u2 + 0.009 + SR:NextNumber(0, 0.006)
			end
			glow:tube(pts, { { 0, 0.01 }, { 1, 0.003 } }, { { 0, BLOOD }, { 1, BLOOD2 } }, { seg = 3, sub = 2 })
			-- a fork
			local f0 = pts[3]
			glow:tube({ f0, f0 + V(-width(uu) * 0.12, 0.08, 0), f0 + V(-width(uu) * 0.2, 0.2, 0) }, { { 0, 0.007 }, { 1, 0.002 } }, BLOOD2, { seg = 3, sub = 2 })
		end
		-- blood flowing down the groove (bo-hi) on the spine side
		local bo = {}
		for i = 0, 60 do
			local uu = 0.02 + 0.6 * i / 60
			local x = spineX(uu) + width(uu) * 0.17
			bo[#bo + 1] = V(x, Y0 + uu * L, sz * (ridgeZ(uu, x) - 0.004))
		end
		blood:tube(bo, { { 0, 0.022 }, { 0.85, 0.02 }, { 1, 0.004 } }, { { 0, DEEP }, { 0.5, BLOOD2 }, { 1, BLOOD } }, { seg = 4, sub = 1, d = 0.35 })
	end
	-- blood drops hanging off the edge
	for _, uu in ipairs({ 0.32, 0.56, 0.74 }) do
		local p = V(edgeX(uu) + 0.02, Y0 + uu * L, 0)
		glow:tube({ p, p + V(0.03, -0.08, 0), p + V(0.04, -0.17, 0) }, { { 0, 0.012 }, { 0.7, 0.02 }, { 1, 0.003 } }, BLOOD, { seg = 5, sub = 2 })
		sphere(glow, p + V(0.04, -0.15, 0), 0.026, HOT, 5, 7)
	end
	-- the thorn vine coiling up from the guard
	do
		local pts = {}
		local turns = 3.2
		for i = 0, 80 do
			local tt = i / 80
			local uu = tt * 0.27
			local a = tt * turns * math.pi * 2
			local cx = curveX(uu) + (edgeX(uu) + spineX(uu)) / 2 - curveX(uu)
			pts[#pts + 1] = V(cx + math.cos(a) * (width(uu) * 0.62 + 0.03), Y0 + uu * L, math.sin(a) * (tz(uu) + 0.05))
		end
		dark:tube(pts, { { 0, 0.03 }, { 0.8, 0.022 }, { 1, 0.006 } }, { { 0, C(40, 8, 16) }, { 1, C(70, 14, 24) } }, { seg = 5, sub = 1 })
		for i = 6, #pts - 4, 6 do
			local p = pts[i]
			local out = (p - V(curveX(0.1) * 0, p.Y, 0)); out = Vector3.new(out.X, 0, out.Z)
			out = out.Magnitude > 0.001 and out.Unit or Vector3.xAxis
			dark:tube({ p, p + out * 0.09 + V(0, 0.04, 0) }, { { 0, 0.016 }, { 1, 0 } }, C(30, 6, 12), { seg = 4, sub = 1 })
		end
		-- a small blood rose where the vine ends
		local tip = pts[#pts]
		for k = 0, 4 do
			local a = k / 5 * math.pi * 2
			glow:gem(tip + V(math.cos(a) * 0.05, 0, math.sin(a) * 0.05), 0.045, 0.02, 0.045, (k % 2 == 0) and BLOOD or BLOOD2)
		end
		glow:gem(tip + V(0, 0.02, 0), 0.03, 0.03, 0.03, HOT)
	end

	-- ---------- habaki + seppa ----------
	local function box(b, cy, hx, hy, hz, cx, col)
		cx = cx or 0
		b:loft({ { V(cx - hx, cy - hy, -hz), V(cx + hx, cy - hy, -hz), V(cx + hx, cy - hy, hz), V(cx - hx, cy - hy, hz) },
			{ V(cx - hx, cy + hy, -hz), V(cx + hx, cy + hy, -hz), V(cx + hx, cy + hy, hz), V(cx - hx, cy + hy, hz) } }, { col, col }, true, true)
	end
	box(dark, 1.8, 0.22, 0.17, 0.07, 0, GOLD)
	for k = 0, 3 do glow:tube({ V(-0.22, 1.68 + k * 0.08, 0.072), V(0.22, 1.68 + k * 0.08, 0.072) }, 0.005, BLOOD2, { seg = 3, sub = 1 }) end
	box(dark, 1.6, 0.27, 0.018, 0.2, 0, GOLD)
	box(dark, 1.44, 0.27, 0.018, 0.2, 0, GOLD)

	-- ---------- tsuba: a black rose ringed with thorns ----------
	do
		local function petal(th) return 0.48 * (0.82 + 0.18 * math.abs(math.cos(2.5 * th))) end
		local outer = {}
		for i = 0, 59 do local th = i / 60 * math.pi * 2; outer[#outer + 1] = { th, petal(th) } end
		local function ringAt(y, s)
			local r = {}
			for i, o in ipairs(outer) do r[i] = Vector3.new(math.cos(o[1]) * o[2] * s, y, math.sin(o[1]) * o[2] * s * 0.85) end
			return r
		end
		dark:loft({ ringAt(1.47, 0.25), ringAt(1.47, 1), ringAt(1.58, 1), ringAt(1.58, 0.25) }, { C(20, 10, 14), C(36, 14, 22), C(36, 14, 22), C(20, 10, 14) }, true, false)
		local rim = {}
		for i = 0, 60 do local th = i / 60 * math.pi * 2; local r = petal(th); rim[#rim + 1] = Vector3.new(math.cos(th) * r, 1.525, math.sin(th) * r * 0.85) end
		glow:tube(rim, 0.022, BLOOD, { seg = 5, sub = 1 })
		-- petal lines spiralling into the middle, both faces
		for _, fy in ipairs({ 1.585, 1.465 }) do
			for k = 0, 4 do
				local pts = {}
				for i = 0, 8 do
					local tt = i / 8
					local th = k / 5 * math.pi * 2 + tt * 1.6
					local r = 0.44 - 0.3 * tt
					pts[#pts + 1] = Vector3.new(math.cos(th) * r, fy, math.sin(th) * r * 0.85)
				end
				glow:tube(pts, { { 0, 0.012 }, { 1, 0.004 } }, BLOOD2, { seg = 3, sub = 2 })
			end
		end
		-- thorns around the rim
		for k = 0, 9 do
			local th = (k + 0.5) / 10 * math.pi * 2
			local r = petal(th)
			local p = Vector3.new(math.cos(th) * r, 1.525, math.sin(th) * r * 0.85)
			local out = Vector3.new(math.cos(th), 0, math.sin(th) * 0.85).Unit
			dark:tube({ p, p + out * 0.16 + V(0, (k % 2 == 0) and 0.05 or -0.05, 0) }, { { 0, 0.03 }, { 1, 0 } }, C(36, 10, 18), { seg = 5, sub = 1 })
		end
	end

	-- ---------- tsuka ----------
	local GT, GB = 1.42, -1.95
	dark:tube({ V(0, GT), V(0, GT - 0.18) }, { { 0, 0.15 }, { 1, 0.145 } }, GOLD, { seg = 12, sub = 1 }) -- fuchi
	wrap:tube({ V(0, GT - 0.16), V(0, (GT + GB) / 2), V(0, GB + 0.16) }, { { 0, 0.13 }, { 0.5, 0.122 }, { 1, 0.13 } }, C(22, 18, 22), { seg = 12, d = 1 }) -- black samegawa
	local turns = 10
	for _, dir in ipairs({ 1, -1 }) do
		local pts = {}
		for i = 0, turns * 16 do
			local tt = i / (turns * 16)
			local a = dir * tt * turns * math.pi * 2
			local y = (GT - 0.2) + ((GB + 0.2) - (GT - 0.2)) * tt
			local r = 0.138 - 0.008 * math.sin(tt * math.pi)
			pts[#pts + 1] = V(math.cos(a) * r, y, math.sin(a) * r * 0.85)
		end
		wrap:tube(pts, 0.04, C(140, 8, 24), { seg = 4, sub = 1, d = 0.6 })
	end
	for _, s in ipairs({ 1, -1 }) do -- menuki: ruby blood drops under the wrap
		local c = V(0, s > 0 and 0.35 or -0.45, s * 0.14)
		glow:gem(c, 0.05, 0.08, 0.03, BLOOD)
		dark:gem(c + V(0, 0, s * -0.005), 0.07, 0.1, 0.02, GOLD)
	end
	dark:tube({ V(0, GB + 0.18), V(0, GB - 0.02) }, { { 0, 0.15 }, { 1, 0.13 } }, GOLD, { seg = 12, sub = 1 }) -- kashira
	-- a little crown of thorns on the pommel
	for k = 0, 5 do
		local a = k / 6 * math.pi * 2
		local p = V(math.cos(a) * 0.13, GB - 0.02, math.sin(a) * 0.11)
		dark:tube({ p, p + V(math.cos(a) * 0.06, -0.1, math.sin(a) * 0.05) }, { { 0, 0.025 }, { 1, 0 } }, C(36, 10, 18), { seg = 4, sub = 1 })
	end
	glow:gem(V(0, GB - 0.06, 0), 0.07, 0.05, 0.07, BLOOD)

	-- ---------- crimson tassel with a blood crystal ----------
	do
		local cord = addB(M.newBuilder(Enum.Material.Fabric))
		local top = V(0, GB - 0.08, 0)
		local loopA = { top, top + V(0.08, -0.12, 0.02), top + V(0.1, -0.3, 0.02), top + V(0.05, -0.45, 0) }
		cord:tube(loopA, 0.022, C(170, 14, 32), { seg = 5, sub = 4 })
		local knot = loopA[#loopA]
		sphere(cord, knot, 0.05, C(150, 10, 28), 6, 8)
		-- fringe
		for k = 0, 9 do
			local a = k / 10 * math.pi * 2
			local o = V(math.cos(a) * 0.035, 0, math.sin(a) * 0.035)
			cord:tube({ knot + o, knot + o * 1.6 + V(0.01, -0.25, 0), knot + o * 2 + V(0.02, -0.5, 0) }, { { 0, 0.012 }, { 1, 0.006 } }, { { 0, C(170, 14, 32) }, { 1, C(110, 6, 20) } }, { seg = 3, sub = 3 })
		end
		-- the blood crystal swinging beside the fringe
		local cp = knot + V(-0.09, -0.32, 0)
		cord:tube({ knot, cp + V(0, 0.08, 0) }, 0.008, C(120, 10, 24), { seg = 3, sub = 1 })
		glow:gem(cp, 0.05, 0.11, 0.05, HOT)
		glow:gem(cp + V(0, -0.02, 0), 0.035, 0.07, 0.035, BLOOD)
	end

	-- ---------- blood drops circling the blade ----------
	for s = 0, 2 do
		local d = addB(M.newBuilder(Enum.Material.Neon))
		local yy = Y0 + L * (0.3 + s * 0.2)
		local ax = V(curveX((yy - Y0) / L), yy, 0)
		d.anim = 'orbit'; d.axis = ax; d.tilt = CFrame.Angles(rad(18 - s * 14), 0, rad(-12 + s * 10)); d.speed = 1.6 + s * 0.4; d.phase = s * 2.1
		local p = ax + V(0.62, 0, 0)
		sphere(d, p, 0.045, BLOOD, 5, 7)
		d:tube({ p + V(0, 0.04, 0), p + V(0, 0.13, 0) }, { { 0, 0.03 }, { 1, 0 } }, BLOOD, { seg = 4, sub = 1 })
	end
	return list
end
M.styleOf[NAME] = 'katana'
do
	local have = false
	for _, n in ipairs(M.customOrder) do if n == NAME then have = true end end
	if not have then table.insert(M.customOrder, NAME) end
end

-- =====================================================================================================
-- helpers
-- =====================================================================================================
local sfx, sfxFx, sparkle, shake, fxPart, fadeOut = K.sfx, K.sfxFx, K.sparkle, K.shake, K.fxPart, K.fadeOut
local groundBelow, IMPACTS, ringPart, crescentMesh, FX = K.groundBelow, K.IMPACTS, K.ringPart, K.crescent, K.fx
local function myRoot()
	local ch = lp.Character
	return ch and ch:FindFirstChild('HumanoidRootPart'), ch and ch:FindFirstChildOfClass('Humanoid')
end
local function equipped() return G.MeshForgeDesign == NAME and G.MeshForgeConn ~= nil end
local function flatLook(cf)
	local l = Vector3.new(cf.LookVector.X, 0, cf.LookVector.Z)
	return l.Magnitude > 0.01 and l.Unit or Vector3.zAxis
end
local function ground(pos) return groundBelow(pos) or (pos - Vector3.new(0, 3, 0)) end
local function pinnedNow()
	return typeof(G.SB2DivePinPos) == 'Vector3' or G.SB2CombatAnchorHolding == true or G.SB2AutoFloorDodgeOn == true
end
local function move(name, dur)
	if not S.swings[name] then return end
	pcall(S.play, name, { replace = true, base = S.holds.katana, duration = dur })
end
local function flash(pos, col, range, bright, t)
	local p = fxPart({ Transparency = 1, Size = Vector3.one * 0.2, CFrame = CFrame.new(pos) })
	local l = Instance.new('PointLight'); l.Color = col; l.Range = range; l.Brightness = bright; l.Shadows = false; l.Parent = p
	TweenService:Create(l, TweenInfo.new(t or 0.3), { Brightness = 0 }):Play()
	Debris:AddItem(p, (t or 0.3) + 0.05)
end
local function flatRing(pos, col, r0, r1, life, tr0, thick)
	local r = ringPart(); r.Color = col
	local bs = r.Size
	r.CFrame = CFrame.new(pos); r.Size = Vector3.new(bs.X * r0, bs.Y * (thick or 1.5), bs.Z * r0); r.Transparency = tr0 or 0.05; r.Parent = FX
	TweenService:Create(r, TweenInfo.new(life, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Size = Vector3.new(bs.X * r1, bs.Y * (thick or 1.5) * 2, bs.Z * r1), Transparency = 1 }):Play()
	Debris:AddItem(r, life + 0.05)
end
local LITE = false
local function lite(on) LITE = on; pcall(K.setLite, on) end

-- a blood slash: a crescent of blood
local function bloodArc(pos, look, R, roll, col, life, thickK)
	local c = crescentMesh('thin')
	local bs = c.Size
	c.Color = col or BLOOD; c.Transparency = 0.02
	c.CFrame = CFrame.lookAt(pos, pos + look) * CFrame.Angles(0, 0, roll or 0)
	c.Size = Vector3.new(bs.X * R, bs.Y * (thickK or 1.6), bs.Z * R); c.Parent = FX
	TweenService:Create(c, TweenInfo.new(life or 0.32, Enum.EasingStyle.Quint, Enum.EasingDirection.Out),
		{ Size = Vector3.new(bs.X * R * 1.45, bs.Y * (thickK or 1.6) * 1.3, bs.Z * R * 1.45), Transparency = 1 }):Play()
	Debris:AddItem(c, (life or 0.32) + 0.05)
	return c
end
local SPRAY = ColorSequence.new(HOT, BLOOD2)
local function spray(pos, n, speed)
	sparkle(pos, SPRAY, n or 14, NumberRange.new(speed and speed * 0.5 or 5, speed or 12), 0.16)
end
-- a blood splat on the ground that soaks in and fades
local function splat(pos, size, life)
	if LITE and SR:NextNumber() < 0.5 then return end
	local g = ground(pos)
	local d = fxPart({ Shape = Enum.PartType.Cylinder, Material = Enum.Material.Neon, Color = BLOOD2, Transparency = 0.15,
		Size = Vector3.new(0.05, size * 0.3, size * 0.3), CFrame = CFrame.new(g + Vector3.new(0, 0.06, 0)) * CFrame.Angles(0, SR:NextNumber(0, 6.28), math.rad(90)) })
	TweenService:Create(d, TweenInfo.new(0.12, Enum.EasingStyle.Back), { Size = Vector3.new(0.05, size, size * SR:NextNumber(0.6, 1)) }):Play()
	task.delay(0.15, function() if d.Parent then TweenService:Create(d, TweenInfo.new(life or 2.5), { Transparency = 1, Color = DEEP }):Play() end end)
	Debris:AddItem(d, (life or 2.5) + 0.3)
	for _ = 1, 3 do
		local o = Vector3.new(SR:NextNumber(-1, 1), 0, SR:NextNumber(-1, 1)) * size * 0.9
		local s2 = size * SR:NextNumber(0.12, 0.25)
		local dd = fxPart({ Shape = Enum.PartType.Cylinder, Material = Enum.Material.Neon, Color = BLOOD2, Transparency = 0.2,
			Size = Vector3.new(0.05, s2, s2), CFrame = CFrame.new(g + o + Vector3.new(0, 0.07, 0)) * CFrame.Angles(0, 0, math.rad(90)) })
		TweenService:Create(dd, TweenInfo.new(life or 2.5), { Transparency = 1 }):Play()
		Debris:AddItem(dd, (life or 2.5) + 0.1)
	end
end
-- a blood thorn bursting out of the ground (two wedges back to back)
local function thorn(base, h, w, lean, life, col)
	local g = ground(base)
	local yaw = SR:NextNumber(0, 6.28)
	local tilt = CFrame.Angles(0, yaw, 0) * CFrame.Angles(math.rad(lean or SR:NextNumber(-18, 18)), 0, math.rad(SR:NextNumber(-12, 12)))
	for k = 0, 1 do
		local p = Instance.new('WedgePart'); p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.CastShadow = false
		p.Material = (k == 0) and Enum.Material.Neon or Enum.Material.Glass; p.Color = col or ((k == 0) and BLOOD2 or C(120, 6, 20)); p.Transparency = k == 0 and 0.05 or 0.1
		p.Size = Vector3.new(w, 0.1, w * 0.5)
		local rot = CFrame.Angles(0, k * math.pi, 0) * CFrame.new(0, 0, w * 0.25)
		p.CFrame = CFrame.new(g) * tilt * rot; p.Parent = FX
		TweenService:Create(p, TweenInfo.new(0.13, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
			{ Size = Vector3.new(w, h, w * 0.5), CFrame = CFrame.new(g) * tilt * CFrame.new(0, h / 2, 0) * rot }):Play()
		task.delay(life or 1.4, function()
			if p.Parent then fadeOut(p, 0.35, { Size = Vector3.new(w, 0.1, w * 0.5), CFrame = CFrame.new(g) * tilt * rot }) end
		end)
	end
	return g + tilt.UpVector * h
end
local function thornRing(center, n, r, h, w, life)
	for i = 1, n do
		local a = i / n * math.pi * 2 + SR:NextNumber(-0.2, 0.2)
		thorn(center + Vector3.new(math.cos(a), 0, math.sin(a)) * r * SR:NextNumber(0.8, 1.15), h * SR:NextNumber(0.7, 1.2), w, SR:NextNumber(10, 30), life)
	end
end
-- a straight cut line hanging in the air
local function cutLine(a, b, col, w, life)
	local d = b - a
	local p = fxPart({ Material = Enum.Material.Neon, Color = col or HOT, Size = Vector3.new(w or 0.12, w or 0.12, d.Magnitude), CFrame = CFrame.lookAt(a + d / 2, b) })
	TweenService:Create(p, TweenInfo.new(life or 0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Size = Vector3.new(0.01, (w or 0.12) * 3, d.Magnitude * 1.05), Transparency = 1 }):Play()
	Debris:AddItem(p, (life or 0.35) + 0.05)
	return p
end

-- =====================================================================================================
-- BLOODLUST: hits feed it; a ring of blood shards circles you, one per stack
-- =====================================================================================================
local LUST_MAX = 10
G.MFCrimsonLust = G.MFCrimsonLust or 0
local halo
local function killHalo()
	if halo and halo.folder then pcall(function() halo.folder:Destroy() end) end
	halo = nil
	local f = workspace.CurrentCamera:FindFirstChild('MFCrimsonHalo'); if f then f:Destroy() end
end
local function makeHalo()
	killHalo()
	local f = Instance.new('Folder'); f.Name = 'MFCrimsonHalo'; f.Parent = workspace.CurrentCamera
	local h = { folder = f, shards = {} }
	for i = 1, LUST_MAX do
		local p = Instance.new('Part'); p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.CastShadow = false
		p.Material = Enum.Material.Neon; p.Color = BLOOD; p.Size = Vector3.new(0.16, 0.55, 0.16); p.Transparency = 1; p.Parent = f
		h.shards[i] = p
	end
	local core = Instance.new('Part'); core.Anchored = true; core.CanCollide = false; core.CanQuery = false; core.CanTouch = false; core.Transparency = 1; core.Size = Vector3.one; core.Parent = f
	local mist = Instance.new('ParticleEmitter'); mist.Texture = TEX_SMOKE; mist.Color = ColorSequence.new(C(150, 10, 30), C(50, 0, 10))
	mist.LightEmission = 0.3; mist.LightInfluence = 0; mist.Size = NS(1.2, 2.6); mist.Lifetime = NumberRange.new(1, 1.6); mist.Rate = 0
	mist.Speed = NumberRange.new(0.3, 1); mist.SpreadAngle = Vector2.new(180, 180); mist.Transparency = NS(0.8, 1); mist.Parent = core
	local l = Instance.new('PointLight'); l.Color = BLOOD; l.Range = 10; l.Brightness = 0; l.Shadows = false; l.Parent = core
	h.core, h.mist, h.light = core, mist, l
	h.shown = 0
	halo = h
end
local function addLust(n)
	if G.MFCrimsonUltimate then return end
	G.MFCrimsonLust = math.min(LUST_MAX, (G.MFCrimsonLust or 0) + (n or 1))
end
local fullAt
if G.MFCrimsonConn then G.MFCrimsonConn:Disconnect() end
G.MFCrimsonConn = RunService.RenderStepped:Connect(function(dt)
	local root = myRoot()
	if not (equipped() and root) or G.MFCrimsonHaloOn == false then if halo then killHalo() end return end
	if not halo then pcall(makeHalo) if not halo then return end end
	local t = os.clock()
	local lust = math.clamp(G.MFCrimsonLust or 0, 0, LUST_MAX)
	halo.shown = halo.shown + (lust - halo.shown) * (1 - math.exp(-dt * 6))
	local full = lust >= LUST_MAX
	local c = root.Position + Vector3.new(0, 0.2, 0)
	halo.core.CFrame = CFrame.new(c)
	for i, p in ipairs(halo.shards) do
		local on = math.clamp(halo.shown - (i - 1), 0, 1)
		local a = t * (full and 2.4 or 1.1) + i / LUST_MAX * math.pi * 2
		local r = 2.6 + (full and math.sin(t * 6 + i) * 0.15 or 0)
		local pos = c + Vector3.new(math.cos(a) * r, math.sin(t * 2 + i) * 0.25, math.sin(a) * r)
		p.CFrame = CFrame.new(pos) * CFrame.Angles(0, -a, math.rad(25)) * CFrame.Angles(0, math.rad(45), 0)
		p.Transparency = 1 - on * (full and 0.95 or 0.8)
		p.Color = full and HOT:Lerp(BLOOD, 0.5 + 0.5 * math.sin(t * 8)) or BLOOD
	end
	halo.mist.Rate = full and 14 or lust * 0.8
	halo.light.Brightness = (lust / LUST_MAX) * 1.2 + (full and (0.6 + 0.6 * math.sin(t * 8)) or 0)
	if full and not fullAt then
		fullAt = t
		sfxFx('crimson', 0.7, 0.7, { reverb = 2 })
		sfx('chargeUp', 0.5, 1.3)
		spray(root.Position + Vector3.new(0, 1, 0), 30, 16)
		flatRing(ground(root.Position) + Vector3.new(0, 0.3, 0), BLOOD, 1, 10, 0.6)
	elseif not full then fullAt = nil end
end)

-- =====================================================================================================
-- swing effects
-- =====================================================================================================
local function slashFx(root)
	local look = flatLook(root.CFrame)
	local mid = root.Position + Vector3.new(0, 1.2, 0) + look * 2.5
	local roll = SR:NextNumber(-0.7, 0.7)
	bloodArc(mid, look, 6.5, roll, BLOOD, 0.3)
	bloodArc(mid + look * 0.4, look, 4.5, roll, HOT, 0.2, 1)
	spray(mid + look * 3, 16, 12)
	for _ = 1, 2 do splat(root.Position + look * SR:NextNumber(3, 7) + Vector3.new(SR:NextNumber(-2, 2), 0, SR:NextNumber(-2, 2)), SR:NextNumber(1.2, 2.2)) end
	sfx('swoosh', 0.55, SR:NextNumber(1.1, 1.3), 0.08)
	return mid + look * 4
end
local function spinFx(root)
	local g = ground(root.Position)
	flatRing(g + Vector3.new(0, 0.3, 0), BLOOD, 1, 15, 0.45)
	flatRing(g + Vector3.new(0, 0.4, 0), HOT, 1, 9, 0.35, 0.2)
	for k = 1, 4 do
		local a = k / 4 * math.pi * 2
		bloodArc(root.Position + Vector3.new(0, 1, 0), Vector3.new(math.cos(a), 0, math.sin(a)), 5.5, math.pi / 2 + SR:NextNumber(-0.3, 0.3), BLOOD, 0.35)
	end
	thornRing(root.Position, 6, 6, 2.8, 0.9, 0.9)
	for _ = 1, 3 do splat(root.Position + Vector3.new(SR:NextNumber(-6, 6), 0, SR:NextNumber(-6, 6)), SR:NextNumber(1.5, 2.5)) end
	sfx('crimson', 0.4, 1.4, 0.15)
	return g + Vector3.new(0, 1, 0)
end
local function thrustFx(root)
	local look = flatLook(root.CFrame)
	local a = root.Position + Vector3.new(0, 1, 0) + look * 2
	local b = a + look * 16
	cutLine(a, b, HOT, 0.25, 0.3)
	cutLine(a + Vector3.new(0, 0.1, 0), b, BLOOD, 0.6, 0.4)
	spray(b, 22, 14)
	splat(b, 2.6)
	thorn(b, 3.5, 1, 15, 0.9)
	sfx('swoosh', 0.6, 1.5, 0.08)
	return b
end
local function burstFx(root)
	local look = flatLook(root.CFrame)
	local p = ground(root.Position + look * 5)
	spray(p + Vector3.new(0, 1, 0), 34, 18)
	thornRing(p, 5, 2.5, 3.5, 1, 1)
	splat(p, 3.5)
	flash(p + Vector3.new(0, 2, 0), BLOOD, 18, 4, 0.3)
	sfx('crimson', 0.5, 1.1, 0.12)
	return p + Vector3.new(0, 2, 0)
end
local function shockFx(root)
	local look = flatLook(root.CFrame)
	local p = ground(root.Position + look * 6)
	-- a geyser of blood and a crown of thorns
	local gp = fxPart({ Transparency = 1, Size = Vector3.new(2, 1, 2), CFrame = CFrame.new(p + Vector3.new(0, 0.5, 0)) })
	local e = Instance.new('ParticleEmitter'); e.Texture = TEX_SPARK; e.Color = SPRAY; e.LightEmission = 0.8; e.LightInfluence = 0
	e.Size = NS(0.35, 0.1); e.Lifetime = NumberRange.new(0.6, 1); e.Speed = NumberRange.new(26, 40); e.SpreadAngle = Vector2.new(14, 14)
	e.Acceleration = Vector3.new(0, -60, 0); e.EmissionDirection = Enum.NormalId.Top; e.Rate = 0; e.Parent = gp
	e:Emit(LITE and 30 or 60)
	Debris:AddItem(gp, 1.4)
	thornRing(p, 9, 4, 5, 1.3, 1.3)
	thorn(p, 7, 1.8, 0, 1.3)
	splat(p, 6, 3)
	flatRing(p + Vector3.new(0, 0.3, 0), BLOOD, 1, 18, 0.6)
	pcall(IMPACTS.shockwave, p, BLOOD, 3)
	shake(0.7, 10)
	sfx('boom', 0.55, 1.2, 0.15); sfx('crimson', 0.5, 0.8, 0.15)
	return p + Vector3.new(0, 2, 0)
end

-- =====================================================================================================
-- ULTIMATES
-- =====================================================================================================
local function ultBegin(tint)
	if G.MFCrimsonUltimate then return nil end
	local root, hum = myRoot()
	if not (root and hum) then return nil end
	if S.ultCam then S.ultCam.claim() end
	G.MFCrimsonUltimate = true
	local cc = Instance.new('ColorCorrectionEffect'); cc.Name = 'MFCrimsonUlt'; cc.Parent = Lighting
	TweenService:Create(cc, TweenInfo.new(0.5), tint or { TintColor = C(255, 205, 205), Saturation = -0.2, Contrast = 0.2 }):Play()
	local u = { root = root, hum = hum, ground = ground(root.Position), look = flatLook(root.CFrame), pinned = pinnedNow(), cc = cc }
	u.right = u.look:Cross(Vector3.yAxis).Unit
	function u.flashScreen(b, back)
		TweenService:Create(cc, TweenInfo.new(0.04), { Brightness = b or 0.5 }):Play()
		task.delay(0.08, function() if cc.Parent then TweenService:Create(cc, TweenInfo.new(back or 0.5), { Brightness = 0 }):Play() end end)
	end
	return u
end
local function ultEnd(u)
	lite(false)
	pcall(function() TweenService:Create(u.cc, TweenInfo.new(1), { Brightness = 0, Contrast = 0, Saturation = 0, TintColor = Color3.new(1, 1, 1) }):Play() end)
	Debris:AddItem(u.cc, 1.2)
	if S.ultCam then pcall(S.ultCam.release, 0.5) end
	G.MFCrimsonLust = 0
	G.MFCrimsonUltimate = false
end
local function run(u, label, fn)
	task.spawn(function()
		local ok, err = pcall(fn)
		if not ok then warn('[MeshForge] crimson ' .. label .. ': ' .. tostring(err)) end
		ultEnd(u)
	end)
	return true
end
local function CAM(kind, dur, o) if S.ultCam then o = o or {}; if o.hold == nil then o.hold = true end; pcall(S.ultCam.shot, kind, dur, o) end end
local function IMPACT(f) if S.ultCam then pcall(S.ultCam.release, 0.22); pcall(S.ultCam.punch, f or 14, 0.9) end end
local function FOCUS(p) if S.ultCam and S.ultCam.focus then pcall(S.ultCam.focus, p) end end

-- I. THOUSAND CUTS: the air around you fills with cuts, freezes, then everything bleeds at once
local function ultCuts()
	local u = ultBegin(); if not u then return false end
	return run(u, 'Thousand Cuts', function()
		local c = u.root.Position + Vector3.new(0, 1.5, 0)
		CAM('orbit', 2.2, { dist = 16, h = 2, speed = 1.2 })
		sfxFx('crimson', 0.8, 0.6, { reverb = 3 })
		local lines = {}
		for i = 1, 46 do
			if i % 5 == 1 then move((i % 2 == 0) and 'CD1 Rising Cut' or 'CD2 Return Cut', 0.3) end
			for _ = 1, 2 do
				local d = Vector3.new(SR:NextNumber(-1, 1), SR:NextNumber(-0.5, 0.8), SR:NextNumber(-1, 1)).Unit
				local o = c + d * SR:NextNumber(3, 14)
				local dir = Vector3.new(SR:NextNumber(-1, 1), SR:NextNumber(-1, 1), SR:NextNumber(-1, 1)).Unit
				local a, b = o - dir * SR:NextNumber(2, 5), o + dir * SR:NextNumber(2, 5)
				-- the cut stays hanging in the air until the end
				lines[#lines + 1] = fxPart({ Material = Enum.Material.Neon, Color = HOT, Size = Vector3.new(0.08, 0.08, (b - a).Magnitude), CFrame = CFrame.lookAt((a + b) / 2, b) })
				if i % 3 == 0 then spray(o, 6, 8) end
			end
			if i % 2 == 0 then sfx('swoosh', 0.35, SR:NextNumber(1.3, 1.8), 0.06) end
			task.wait(0.04)
		end
		-- freeze
		CAM('push', 0.6)
		TweenService:Create(u.cc, TweenInfo.new(0.2), { Saturation = -1, Contrast = 0.4, TintColor = C(255, 180, 180) }):Play()
		sfx('crackSkill', 0.7, 0.8, 0.2)
		task.wait(0.65)
		-- everything bleeds
		IMPACT(18)
		TweenService:Create(u.cc, TweenInfo.new(0.3), { Saturation = 0.3, TintColor = C(255, 170, 170) }):Play()
		u.flashScreen(0.5)
		sfx('bigBoom', 0.9, 1.1); sfx('crimson', 0.8, 0.7)
		lite(true)
		for i, p in ipairs(lines) do
			if p.Parent then
				p.Color = BLOOD
				TweenService:Create(p, TweenInfo.new(0.35), { Size = Vector3.new(0.6, 0.02, p.Size.Z * 1.3), Transparency = 1 }):Play()
				Debris:AddItem(p, 0.4)
				if i % 4 == 0 then spray(p.Position, 8, 14) end
			end
			if i % 12 == 0 then task.wait() end
		end
		for _ = 1, 14 do splat(c + Vector3.new(SR:NextNumber(-14, 14), 0, SR:NextNumber(-14, 14)), SR:NextNumber(2, 4.5), 3.5) end
		thornRing(c, 12, 10, 6, 1.5, 1.6)
		flatRing(ground(c) + Vector3.new(0, 0.3, 0), BLOOD, 2, 34, 0.8)
		shake(1.6, 22)
		task.wait(1.6)
	end)
end

-- II. CRIMSON TIDE: a wave of blood surges out ahead of you, thorns rising in its wake
local function ultTide()
	local u = ultBegin(); if not u then return false end
	return run(u, 'Crimson Tide', function()
		CAM('low', 0.9)
		move('CD3 Pirouette', 0.8)
		sfxFx('crimson', 0.7, 0.5, { reverb = 2 })
		for _ = 1, 10 do spray(u.root.Position + Vector3.new(0, 0.5, 0), 6, 6); task.wait(0.07) end
		CAM('wide', 2.4, { dist = 46, ahead = 24 })
		move('CD4 Piercing Bloom', 0.6)
		sfx('swoosh', 0.9, 0.7); sfx('roarLev', 0.5, 1.4)
		local look, right = u.look, u.right
		local start = u.root.Position
		local L2, W, segs = 60, 14, 9
		FOCUS(start + look * 32)
		local wall = {}
		for i = 1, segs do
			wall[i] = fxPart({ Material = Enum.Material.Neon, Color = (i % 2 == 0) and BLOOD or BLOOD2, Transparency = 0.1, Size = Vector3.new(W * 2 / segs + 0.4, 0.2, 1.6) })
		end
		local crest = fxPart({ Transparency = 1, Size = Vector3.new(W * 2, 1, 1) })
		local e = Instance.new('ParticleEmitter'); e.Texture = TEX_SPARK; e.Color = SPRAY; e.LightEmission = 0.8; e.LightInfluence = 0
		e.Size = NS(0.3, 0.05); e.Lifetime = NumberRange.new(0.5, 0.9); e.Speed = NumberRange.new(8, 16); e.EmissionDirection = Enum.NormalId.Top
		e.SpreadAngle = Vector2.new(30, 30); e.Acceleration = Vector3.new(0, -40, 0); e.Rate = 110; e.Parent = crest
		local t0 = os.clock()
		local nextThorn = 0
		while true do
			local el = os.clock() - t0
			local e2 = math.min(1, el / 1.6)
			local d = 3 + L2 * e2
			local hgt = 4 + 4 * math.sin(e2 * math.pi)
			for i, p in ipairs(wall) do
				local s = (i - (segs + 1) / 2) / segs * W * 2
				local pos = ground(start + look * d + right * s)
				local hh = hgt * (1 - math.abs(s) / (W * 1.4)) + math.sin(el * 12 + i) * 0.5
				p.Size = Vector3.new(W * 2 / segs + 0.4, math.max(0.3, hh), 1.6)
				p.CFrame = CFrame.lookAt(pos + Vector3.new(0, hh / 2, 0), pos + Vector3.new(0, hh / 2, 0) + look) * CFrame.Angles(math.rad(-18), 0, 0)
			end
			crest.CFrame = CFrame.lookAt(start + look * d + Vector3.new(0, hgt, 0), start + look * (d + 1) + Vector3.new(0, hgt, 0))
			if d > nextThorn then
				nextThorn = d + 6
				for _ = 1, 2 do thorn(start + look * (d - 2) + right * SR:NextNumber(-W, W), SR:NextNumber(3, 6), 1.2, SR:NextNumber(-25, 5), 1.4) end
				splat(start + look * (d - 1) + right * SR:NextNumber(-W * 0.7, W * 0.7), SR:NextNumber(2.5, 4), 3)
				sfx('crimson', 0.35, SR:NextNumber(0.9, 1.2), 0.12)
			end
			if e2 >= 1 then break end
			RunService.Heartbeat:Wait()
		end
		-- the wave crashes
		IMPACT(16)
		local endP = ground(start + look * (L2 + 3))
		e.Enabled = false; Debris:AddItem(crest, 1)
		for _, p in ipairs(wall) do fadeOut(p, 0.4, { Size = Vector3.new(p.Size.X, 0.2, 3) }) end
		spray(endP + Vector3.new(0, 3, 0), 60, 24)
		thornRing(endP, 10, 7, 7, 1.6, 1.6)
		flatRing(endP + Vector3.new(0, 0.3, 0), BLOOD, 2, 30, 0.8)
		pcall(IMPACTS.shockwave, endP, BLOOD, 5)
		sfx('bigBoom', 0.9, 1.1)
		shake(1.3, 18)
		task.wait(1.4)
	end)
end

-- III. THORN GARDEN: a spiral of giant thorns blooms outward, then a blood rose opens at its heart
local function ultGarden()
	local u = ultBegin(); if not u then return false end
	return run(u, 'Thorn Garden', function()
		local c = u.ground
		CAM('top', 2.8, { h = 30 })
		move('CD3 Pirouette', 0.9)
		sfxFx('crimson', 0.7, 0.4, { reverb = 4 })
		lite(true)
		local n = 42
		for i = 1, n do
			local a = i * 0.55
			local r = 3 + i * 0.55
			local p = c + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
			thorn(p, 3 + i * 0.14, 1 + i * 0.02, -15 - SR:NextNumber(0, 15), 2.6 - i * 0.03)
			if i % 4 == 0 then splat(p, 2.5, 3); sfx('crimson', 0.3, 1 + i / n, 0.08) end
			task.wait(0.035)
		end
		CAM('low', 1.1)
		-- the rose: petals of blood opening around you
		sfx('roarLev', 0.6, 1.2)
		for layer = 1, 3 do
			for k = 0, 6 do
				local a = k / 7 * math.pi * 2 + layer * 0.4
				local d = Vector3.new(math.cos(a), 0.25 * layer, math.sin(a)).Unit
				bloodArc(c + Vector3.new(0, 1.5 + layer * 0.8, 0) + d * 2, d, 5 + layer * 2.5, math.pi / 2, (layer % 2 == 0) and HOT or BLOOD, 0.9, 2.4)
			end
			flash(c + Vector3.new(0, 3, 0), BLOOD, 30, 5, 0.4)
			task.wait(0.22)
		end
		task.wait(0.4)
		IMPACT(20)
		u.flashScreen(0.6)
		sfx('bigBoom', 1, 1); sfx('nuke', 0.6, 1.5)
		spray(c + Vector3.new(0, 3, 0), 80, 28)
		flatRing(c + Vector3.new(0, 0.3, 0), BLOOD, 2, 50, 1)
		flatRing(c + Vector3.new(0, 0.4, 0), HOT, 1, 32, 0.8, 0.2)
		pcall(IMPACTS.nova, c, BLOOD, 6)
		for _ = 1, 16 do splat(c + Vector3.new(SR:NextNumber(-22, 22), 0, SR:NextNumber(-22, 22)), SR:NextNumber(2.5, 5), 4) end
		shake(2, 26)
		task.wait(1.5)
	end)
end

-- IV. SEVERANCE: one draw, one cut across everything in front of you; a beat of silence, then it all splits
local function ultSever()
	local u = ultBegin({ TintColor = C(255, 190, 190), Saturation = -0.7, Contrast = 0.35 }); if not u then return false end
	return run(u, 'Severance', function()
		local look, right = u.look, u.right
		CAM('push', 1.1)
		sfxFx('crimson', 0.6, 0.45, { reverb = 5 })
		-- gathering: blood drawn into the blade
		for _ = 1, 14 do
			local from = u.root.Position + Vector3.new(SR:NextNumber(-10, 10), SR:NextNumber(0, 6), SR:NextNumber(-10, 10))
			cutLine(from, u.root.Position + Vector3.new(0, 1, 0), BLOOD, 0.08, 0.25)
			task.wait(0.06)
		end
		-- the draw
		CAM('wide', 2.2, { dist = 40, ahead = 14 })
		move('CD4 Piercing Bloom', 0.4)
		sfx('swoosh', 1, 0.6)
		local c = u.root.Position + look * 18 + Vector3.new(0, 1.5, 0)
		local b = c + right * 60
		FOCUS(c)
		local line = fxPart({ Material = Enum.Material.Neon, Color = Color3.new(1, 1, 1), Size = Vector3.new(0.35, 0.35, 120), CFrame = CFrame.lookAt(c, b) })
		TweenService:Create(line, TweenInfo.new(0.5), { Color = HOT, Size = Vector3.new(0.12, 0.12, 120) }):Play()
		u.flashScreen(0.7, 0.2)
		-- silence
		TweenService:Create(u.cc, TweenInfo.new(0.1), { Saturation = -1 }):Play()
		task.wait(0.9)
		-- it all splits
		IMPACT(24)
		line.Color = BLOOD
		TweenService:Create(line, TweenInfo.new(0.5), { Size = Vector3.new(2.5, 0.02, 130), Transparency = 1 }):Play()
		Debris:AddItem(line, 0.55)
		TweenService:Create(u.cc, TweenInfo.new(0.2), { Saturation = 0.4, TintColor = C(255, 160, 160) }):Play()
		u.flashScreen(0.6)
		sfx('bigBoom', 1, 0.9); sfx('nuke', 0.8, 1.2); sfx('crackSkill', 0.8, 0.7)
		lite(true)
		for i = -10, 10 do
			local p = c + right * (i * 5.5)
			spray(p, 10, 18)
			if i % 2 == 0 then thorn(p, SR:NextNumber(4, 8), 1.4, SR:NextNumber(-30, 30), 1.6) end
			splat(p + look * SR:NextNumber(-3, 3), SR:NextNumber(3, 5), 4)
			if i % 4 == 0 then task.wait() end
		end
		pcall(K.fissures, ground(c), BLOOD, 8, 30, 3)
		shake(2.2, 28)
		task.wait(1.6)
	end)
end

local ULTS = {
	{ name = 'Thousand Cuts', fn = ultCuts },
	{ name = 'Crimson Tide', fn = ultTide },
	{ name = 'Thorn Garden', fn = ultGarden },
	{ name = 'Severance', fn = ultSever },
}
local lastPick
local function ultimate(force)
	if G.MFCrimsonUltimate then return false end
	local pick
	if force then pick = ULTS[force] else repeat pick = ULTS[SR:NextInteger(1, #ULTS)] until pick ~= lastPick end
	if not pick then return false end
	lastPick = pick
	local ok, res = pcall(pick.fn)
	if not ok then warn('[MeshForge] crimson ultimate ' .. pick.name .. ': ' .. tostring(res)) return false end
	return res
end
S.crimsonUltimates = ULTS
S.crimsonUltimate = function(force)
	if not equipped() then pcall(M.equip, NAME) end
	local t = os.clock()
	while not equipped() and os.clock() - t < 6 do task.wait(0.1) end
	return ultimate(force)
end

-- =====================================================================================================
-- hooking the swing events (chained after the other weapons)
-- =====================================================================================================
local EV = S.events
S._crimsonOrig = S._crimsonOrig or { slash = EV.slash, spinring = EV.spinring, burst = EV.burst, ghost = EV.ghost, shock = EV.shock, thrust = EV.thrust }
local O = S._crimsonOrig
local function onHit(root, kind)
	if not G.MFCrimsonUltimate and (G.MFCrimsonLust or 0) >= LUST_MAX and G.MFCrimsonAutoUlt ~= false then
		task.spawn(ultimate)
		return
	end
	local where, n = nil, 1
	if kind == 'slash' then where = slashFx(root)
	elseif kind == 'spinring' then where = spinFx(root)
	elseif kind == 'burst' then where = burstFx(root)
	elseif kind == 'shock' then where = shockFx(root); n = 2
	elseif kind == 'thrust' then where = thrustFx(root)
	end
	if where then addLust(n) end
end
for _, kind in ipairs({ 'slash', 'spinring', 'burst', 'shock', 'thrust' }) do
	EV[kind] = function(root)
		if G.MeshForgeDesign == NAME then
			local ok, err = pcall(onHit, root, kind)
			if not ok then warn('[MeshForge] crimson ' .. kind .. ': ' .. tostring(err)) end
			return
		end
		if O[kind] then return O[kind](root) end
	end
end
EV.ghost = function(root)
	if O.ghost then pcall(O.ghost, root) end
	if G.MeshForgeDesign == NAME then spray(root.Position + Vector3.new(0, 1, 0), 6, 6) end
end

print('[MeshForge] Crimson Oath ready: bloodlust + ' .. #ULTS .. ' ultimates')
return true
