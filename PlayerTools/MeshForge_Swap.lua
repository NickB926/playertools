-- MeshForge weapon swap combos: two loadout weapons (A and B) and a swap key. Swapping right after a hit
-- plays a swap strike: the old weapon leaves an afterimage that finishes its slash, you dash through in a
-- crossing slash of both colours, and the new weapon comes in on its own finisher with its own effects.
-- Chain swap strikes back to back (within 3s) for x2 and x3 tiers.
-- The two loadout weapons are kept built after the first swap, so later swaps are instant.
--   S.swapNow()                swap A <-> B (from anything else: to A)
--   G.MFSwapA / G.MFSwapB      loadout design names
--   G.MFSwapKey                KeyCode name, e.g. 'X' (nil = no key, use the menu button)
local G = getgenv()
local M = G.MeshForge
local S = G.MFSwing
assert(M and S and S.orreryKit, 'load MeshForge_Orrery.lua first')
local K = S.orreryKit
local RunService = game:GetService('RunService')
local TweenService = game:GetService('TweenService')
local UIS = game:GetService('UserInputService')
local Debris = game:GetService('Debris')
local lp = game:GetService('Players').LocalPlayer
local sfx, sparkle, shake, fxPart = K.sfx, K.sparkle, K.shake, K.fxPart
local ringPart, crescentMesh, IMPACTS, FX = K.ringPart, K.crescent, K.IMPACTS, K.fx
local SR = Random.new()
local WHITE = Color3.new(1, 1, 1)

G.MFSwapA = G.MFSwapA or 'Tempest Heart'
G.MFSwapB = G.MFSwapB or 'Celestial Orrery (scythe)'
local WINDOW, CHAIN_WINDOW, COOLDOWN = 2.5, 3, 0.9

local function root()
	local ch = lp.Character
	return ch and ch:FindFirstChild('HumanoidRootPart'), ch and ch:FindFirstChildOfClass('Humanoid')
end
local function weaponFolder()
	local ci = workspace:FindFirstChild('CharacterItems')
	local f = ci and ci:FindFirstChild(tostring(lp.UserId))
	return f and f:FindFirstChild('RightWeapon')
end
local function colorOf(name)
	local t = M.themes and M.themes[name or '']
	if typeof(t) ~= 'ColorSequence' then return WHITE, WHITE end
	local k = t.Keypoints
	return k[#k].Value, k[math.max(1, math.ceil(#k / 2))].Value
end
local function flat(v)
	v = Vector3.new(v.X, 0, v.Z)
	return v.Magnitude > 0.01 and v.Unit or Vector3.zAxis
end
local function busyUlt()
	return G.MFTempestUltimate == true or G.MFScytheUltimate == true or G.MFOrreryUltimate == true or G.MFCrimsonUltimate == true or G.MFFrostUltimate == true or G.MFGearUltimate == true or G.MFVoidUltimate == true
end
local function pinned()
	return typeof(G.SB2DivePinPos) == 'Vector3' or G.SB2CombatAnchorHolding == true or G.SB2AutoFloorDodgeOn == true
end

-- ---------- keeping the two loadout weapons built ----------
-- When a loadout weapon is unequipped its parts are set aside instead of destroyed, and the next equip of
-- that weapon takes them back instead of rebuilding.
local cache = {}
local function inLoadout(n) return n and (n == G.MFSwapA or n == G.MFSwapB) end
M._swapBuildOrig = M._swapBuildOrig or M.buildParts
M._swapUnequipOrig = M._swapUnequipOrig or M.unequip
local function alive(p) return p and pcall(function() p.Parent = nil end) end
M.buildParts = function(name)
	local c = cache[name]
	cache[name] = nil
	if c and G.MFSwapCacheOn ~= false then
		local ok = #c > 0
		for _, e in ipairs(c) do if not alive(e.part) then ok = false break end end
		if ok then return c end
	end
	return M._swapBuildOrig(name)
end
M.unequip = function(...)
	local name = G.MeshForgeDesign
	if G.MFSwapCacheOn ~= false and inLoadout(name) then
		local f = weaponFolder()
		local list = {}
		if f then
			for _, d in ipairs(f:GetChildren()) do
				if d:IsA('BasePart') and d:GetAttribute('_MeshForge') then
					local w = d:FindFirstChildOfClass('Weld')
					if w then
						list[#list + 1] = { part = d, center = w.C0.Position }
						w:Destroy()
					end
				end
			end
		end
		if #list > 0 then
			for _, e in ipairs(list) do e.part.Parent = nil end
			cache[name] = list
		end
	end
	-- drop anything cached for weapons no longer in the loadout
	for n, list in pairs(cache) do
		if not inLoadout(n) then for _, e in ipairs(list) do pcall(function() e.part:Destroy() end) end cache[n] = nil end
	end
	return M._swapUnequipOrig(...)
end
function S.swapClearCache()
	for n, list in pairs(cache) do for _, e in ipairs(list) do pcall(function() e.part:Destroy() end) end cache[n] = nil end
end

-- ---------- when did you last hit something ----------
local EV = S.events
for _, kind in ipairs({ 'slash', 'spinring', 'burst', 'shock', 'thrust' }) do
	local orig = EV[kind]
	EV[kind] = function(r, ...)
		G.MFLastHitAt = os.clock()
		if orig then return orig(r, ...) end
	end
end

-- ---------- the effects ----------
local function toast(text, sub, col)
	local gp = (gethui and gethui()) or game:GetService('CoreGui')
	local old = gp:FindFirstChild('MFSwapToast'); if old then old:Destroy() end
	local gui = Instance.new('ScreenGui'); gui.Name = 'MFSwapToast'; gui.ResetOnSpawn = false; gui.IgnoreGuiInset = true; gui.DisplayOrder = 48
	local l = Instance.new('TextLabel'); l.BackgroundTransparency = 1; l.AnchorPoint = Vector2.new(0.5, 0.5); l.Position = UDim2.new(0.5, 0, 0.36, 0)
	l.Size = UDim2.new(0, 460, 0, 36); l.Font = Enum.Font.GothamBlack; l.TextSize = 24; l.TextColor3 = WHITE; l.Text = text
	l.TextStrokeColor3 = col; l.TextStrokeTransparency = 0.1; l.Parent = gui
	local s = Instance.new('TextLabel'); s.BackgroundTransparency = 1; s.Position = UDim2.new(0, 0, 1, -2); s.Size = UDim2.new(1, 0, 0, 16)
	s.Font = Enum.Font.GothamMedium; s.TextSize = 12; s.TextColor3 = col; s.Text = sub or ''; s.Parent = l
	gui.Parent = gp
	l.TextSize = 32
	TweenService:Create(l, TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { TextSize = 24 }):Play()
	task.delay(0.9, function()
		if not gui.Parent then return end
		local ti = TweenInfo.new(0.45)
		TweenService:Create(l, ti, { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
		TweenService:Create(s, ti, { TextTransparency = 1 }):Play()
		Debris:AddItem(gui, 0.5)
	end)
end
local function ground(pos)
	local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Include
	local t = { workspace.Terrain }; local bp = workspace:FindFirstChild('SB2LocalBaseplate'); if bp then t[2] = bp end
	rp.FilterDescendantsInstances = t
	local hit = workspace:Raycast(pos + Vector3.new(0, 6, 0), Vector3.new(0, -40, 0), rp)
	return hit and hit.Position or (pos - Vector3.new(0, 3, 0))
end
local function flatRing(pos, col, r0, r1, life, tr0)
	local r = ringPart(); r.Color = col
	local bs = r.Size
	r.CFrame = CFrame.new(pos); r.Size = Vector3.new(bs.X * r0, bs.Y * 1.5, bs.Z * r0); r.Transparency = tr0 or 0.05; r.Parent = FX
	TweenService:Create(r, TweenInfo.new(life, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Size = Vector3.new(bs.X * r1, bs.Y * 3, bs.Z * r1), Transparency = 1 }):Play()
	Debris:AddItem(r, life + 0.05)
end
local function slashArc(pos, look, col, R, roll, life)
	local c = crescentMesh('thin')
	local bs = c.Size
	c.Color = col; c.Transparency = 0.05
	c.CFrame = CFrame.lookAt(pos, pos + look) * CFrame.Angles(0, 0, roll)
	c.Size = Vector3.new(bs.X * R, bs.Y * 1.6, bs.Z * R); c.Parent = FX
	TweenService:Create(c, TweenInfo.new(life or 0.35, Enum.EasingStyle.Quint, Enum.EasingDirection.Out),
		{ Size = Vector3.new(bs.X * R * 1.6, bs.Y * 2.2, bs.Z * R * 1.6), Transparency = 1 }):Play()
	Debris:AddItem(c, (life or 0.35) + 0.05)
end
-- a quick dash forward that stops short of walls
local function dash(r, look, dist, t)
	if pinned() then return r.Position end
	local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Exclude
	local ex = { lp.Character, workspace.CurrentCamera }
	local ci = workspace:FindFirstChild('CharacterItems'); if ci then ex[#ex + 1] = ci end
	local mobs = workspace:FindFirstChild('Mobs'); if mobs then ex[#ex + 1] = mobs end
	rp.FilterDescendantsInstances = ex
	local hit = workspace:Raycast(r.Position, look * dist, rp)
	local d = hit and math.max(0, (hit.Position - r.Position).Magnitude - 2.5) or dist
	local from = r.Position
	local to = from + look * d
	local rot = r.CFrame - r.CFrame.Position
	local t0 = os.clock()
	while true do
		local e = math.min(1, (os.clock() - t0) / t)
		local k = 1 - (1 - e) ^ 3
		r.AssemblyLinearVelocity = Vector3.zero
		r.CFrame = CFrame.new(from:Lerp(to, k)) * rot
		if e >= 1 then break end
		RunService.Heartbeat:Wait()
	end
	return to
end

-- ---------- swapping ----------
local lastSwap, chain, lastComboAt = 0, 0, 0
local swapping = false
local function target()
	local cur = G.MeshForgeDesign
	if cur == G.MFSwapA then return G.MFSwapB end
	if cur == G.MFSwapB then return G.MFSwapA end
	return G.MFSwapA
end
local function swapStrike(fromName, toName, tier)
	local r = root(); if not r then return end
	local look = flat(r.CFrame.LookVector)
	local right = look:Cross(Vector3.yAxis).Unit
	local c1, c1b = colorOf(fromName)
	local c2, c2b = colorOf(toName)
	local start = r.Position
	-- the old weapon stays behind as an afterimage
	pcall(EV.ghost, r)
	slashArc(start + Vector3.new(0, 1.2, 0) + look * 2, look, c1, 6, 0.6)
	sfx('swoosh', 0.7, 0.9, 0.05)
	return function()
		-- the new weapon is in hand: dash through with a crossing slash
		local r2 = root(); if not r2 then return end
		sfx('crimson', 0.5, 1.2, 0.1)
		local mid = start + look * 6 + Vector3.new(0, 1.2, 0)
		slashArc(mid, look, c2, 8, -0.6, 0.4)
		slashArc(mid, look, WHITE, 5, 0, 0.25)
		local endPos = dash(r2, look, 11 + tier * 2, 0.16)
		local g = ground(endPos)
		flatRing(g + Vector3.new(0, 0.3, 0), c2, 1, 12 + tier * 5, 0.5)
		flatRing(g + Vector3.new(0, 0.4, 0), c1, 0.5, 8 + tier * 3, 0.6, 0.25)
		sparkle(endPos, ColorSequence.new(c1b, c2b), 20 + tier * 10, NumberRange.new(8, 18), 0.35)
		-- a trail of both colours along the dash
		for i = 0, 4 do
			local p = start:Lerp(endPos, i / 4) + Vector3.new(0, 1, 0)
			local part = fxPart({ Shape = Enum.PartType.Ball, Material = Enum.Material.Neon, Color = (i % 2 == 0) and c1 or c2, Size = Vector3.one * 1.4, CFrame = CFrame.new(p), Transparency = 0.3 })
			TweenService:Create(part, TweenInfo.new(0.35), { Size = Vector3.one * 0.1, Transparency = 1 }):Play()
			Debris:AddItem(part, 0.4)
		end
		shake(0.5 + tier * 0.3, 8 + tier * 3)
		if tier >= 2 then
			pcall(IMPACTS.shockwave, g, c2, 2 + tier)
			sfx('boom', 0.6, 1.1, 0.1)
		end
		if tier >= 3 then
			pcall(IMPACTS.nova, g, c1, 4)
			for k = 1, 6 do
				local a = k / 6 * math.pi * 2
				slashArc(endPos + Vector3.new(0, 1, 0), Vector3.new(math.cos(a), 0, math.sin(a)), (k % 2 == 0) and c1 or c2, 6, SR:NextNumber(-1, 1), 0.4)
			end
			sfx('bigBoom', 0.7, 1.2, 0.1)
		end
		-- the new weapon finishes with the last move of its own combo (and its own effects)
		task.delay(0.05, function()
			if not (S.m1Resolve and S.m1Set) then return end
			local _, set, base = S.m1Resolve(S.m1Set)
			if set and #set > 0 and S.swings[set[#set]] then pcall(S.play, set[#set], { replace = true, base = base }) end
		end)
		local label = tier >= 3 and 'SWAP COMBO x3!' or tier == 2 and 'SWAP COMBO x2' or 'SWAP STRIKE'
		toast(label, fromName .. '  \u{2192}  ' .. toName, c2)
	end
end
function S.swapNow(force)
	if swapping or busyUlt() then return false end
	if os.clock() - lastSwap < COOLDOWN then return false end
	local to = target()
	if not to or to == G.MeshForgeDesign then return false end
	local r = root()
	if not r then return false end
	swapping = true
	lastSwap = os.clock()
	local from = G.MeshForgeDesign
	local combo = force or (from and from ~= '' and G.MFLastHitAt and os.clock() - G.MFLastHitAt < WINDOW)
	local finish
	if combo then
		chain = (os.clock() - lastComboAt < CHAIN_WINDOW) and chain + 1 or 1
		lastComboAt = os.clock()
		finish = swapStrike(from, to, math.min(chain, 3))
	end
	local ok, err = pcall(M.equip, to)
	if not ok then warn('[MeshForge] swap: ' .. tostring(err)) end
	if finish then task.delay(0.08, function() local ok2, e2 = pcall(finish); if not ok2 then warn('[MeshForge] swap strike: ' .. tostring(e2)) end end)
	else
		local c = colorOf(to)
		local g = ground(r.Position)
		flatRing(g + Vector3.new(0, 0.3, 0), c, 1, 9, 0.45)
		sparkle(r.Position, ColorSequence.new(WHITE, c), 16, NumberRange.new(5, 12), 0.3)
		sfx('swoosh', 0.5, 1.3, 0.05)
	end
	swapping = false
	return true, combo and math.min(chain, 3) or 0
end

-- ---------- the key ----------
if G.MFSwapInputConn then G.MFSwapInputConn:Disconnect() end
G.MFSwapInputConn = UIS.InputBegan:Connect(function(input, processed)
	if processed or not G.MFSwapKey or G.MFSwapBinding then return end
	if input.KeyCode.Name == G.MFSwapKey then task.spawn(S.swapNow) end
end)

print('[MeshForge] weapon swap combos ready (' .. tostring(G.MFSwapA) .. ' / ' .. tostring(G.MFSwapB) .. ')')
return true
