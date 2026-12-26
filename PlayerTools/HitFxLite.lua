--!nocheck
--!nolint
--[[
	HitFxLite.lua — PlayerTools module. Two optional, local-only lag cuts:

	  SB2SetHitFxLite(on)  hides hit sparks (workspace.HitEffects) and the Blackout soul orb.
	  SB2SetDmgNumbersOff(on) turns the game's own damage-number setting off while on.
	  SB2SetNoKillFade(on) skips the mob death effect (fade + shatter) and hides the body
	                       the moment the mob dies; the game removes it a few seconds later.
	  SB2SetMapFxLite(on)  turns off the map's static particles / beams / trails that exist
	                       when it is switched on (torches, smoke, glow strips). Anything
	                       spawned later (attacks, warnings, skills) is never touched, nor are
	                       players, mobs or boss attack folders. Restored when turned off.

	Nothing is destroyed; the game keeps running its code. SB2HitFxLiteStop() undoes both.
]]

local BUILD = 'hitfxlite-v5-flatsmooth'
local g = getgenv()
if type(g.SB2HitFxLiteStop) == 'function' then
	pcall(g.SB2HitFxLiteStop)
end

local Players = game:GetService('Players')
local RS = game:GetService('ReplicatedStorage')
local CLEAR = NumberSequence.new(1)

local H = { on = false, conns = {}, dmgWas = nil }
local M = { on = false, saved = {} }
g.SB2HitFxLiteBuild = BUILD

-- ── hit sparks + damage numbers ─────────────────────────────────────────────

local function dmgFlag()
	local lp = Players.LocalPlayer
	local profiles = RS:FindFirstChild('Profiles')
	local prof = lp and profiles and profiles:FindFirstChild(lp.Name)
	local settings = prof and prof:FindFirstChild('Settings')
	local f = settings and settings:FindFirstChild('DamageIndicators')
	return (f and f:IsA('BoolValue')) and f or nil
end

local function hideHit(d)
	pcall(function()
		if d:IsA('ParticleEmitter') then
			d.Enabled = false
			d.Transparency = CLEAR
		elseif d:IsA('Beam') or d:IsA('Trail') then
			d.Enabled = false
		elseif d:IsA('Light') then
			d.Enabled = false
		elseif d:IsA('BillboardGui') or d:IsA('SurfaceGui') then
			d.Enabled = false
		elseif d:IsA('BasePart') then
			d.LocalTransparencyModifier = 1
			d.CastShadow = false
		elseif d:IsA('Sound') then
			-- leave sounds alone
		end
	end)
end

local function watchHitFolder(folder)
	for _, d in ipairs(folder:GetDescendants()) do
		hideHit(d)
	end
	H.conns[#H.conns + 1] = folder.DescendantAdded:Connect(function(d)
		if H.on then
			hideHit(d)
		end
	end)
end

-- The Blackout wave's giant white soul orb (workspace.DarknerOrb): hide the glow, keep the
-- 'Souls: N' bar and its light so you can still read it.
local function isOrb(m)
	return m.Name == 'DarknerOrb' or m:GetAttribute('LightDuration') ~= nil
end
local function hideOrbBit(d)
	pcall(function()
		if d:IsA('ParticleEmitter') then
			if d:GetAttribute('_HFOrb') == nil then d:SetAttribute('_HFOrb', d.Enabled) end
			d.Enabled = false
			d:Clear()
		elseif d:IsA('Beam') or d:IsA('Trail') then
			if d:GetAttribute('_HFOrb') == nil then d:SetAttribute('_HFOrb', d.Enabled) end
			d.Enabled = false
		elseif d:IsA('BasePart') then
			d.LocalTransparencyModifier = 1
		end
	end)
end
local function watchOrb(m)
	if H.orbs[m] then return end
	H.orbs[m] = true
	for _, d in ipairs(m:GetDescendants()) do hideOrbBit(d) end
	H.conns[#H.conns + 1] = m.DescendantAdded:Connect(function(d)
		if H.on then hideOrbBit(d) end
	end)
end
local function showOrb(m)
	for _, d in ipairs(m:GetDescendants()) do
		pcall(function()
			local was = d:GetAttribute('_HFOrb')
			if was ~= nil then d.Enabled = was; d:SetAttribute('_HFOrb', nil) end
			if d:IsA('BasePart') then d.LocalTransparencyModifier = 0 end
		end)
	end
end

local function hitStart()
	if H.on then
		return
	end
	H.on = true
	g.SB2HitFxLiteOn = true
	local he = workspace:FindFirstChild('HitEffects')
	if he then
		watchHitFolder(he)
	end
	H.orbs = {}
	for _, ch in ipairs(workspace:GetChildren()) do
		if isOrb(ch) then watchOrb(ch) end
	end
	H.conns[#H.conns + 1] = workspace.ChildAdded:Connect(function(ch)
		if not H.on then return end
		if ch.Name == 'HitEffects' then
			watchHitFolder(ch)
		elseif isOrb(ch) then
			watchOrb(ch)
		else
			-- the LightDuration attribute can land a moment after the orb is parented
			task.delay(0.1, function()
				if H.on and ch.Parent and isOrb(ch) then watchOrb(ch) end
			end)
		end
	end)
end

local function hitStop()
	if not H.on then
		return
	end
	H.on = false
	g.SB2HitFxLiteOn = false
	for _, c in ipairs(H.conns) do
		pcall(function()
			c:Disconnect()
		end)
	end
	H.conns = {}
	for m in pairs(H.orbs or {}) do
		if m.Parent then showOrb(m) end
	end
	H.orbs = {}
	-- Sparks already hidden fade out on their own.
end

-- ── static map particles / beams / trails ───────────────────────────────────

-- Never touch these top-level workspace children (or anything under them).
local MAP_SKIP = {
	Characters = true, Mobs = true, Camera = true, HitEffects = true, Terrain = true,
	CharacterItems = true, -- weapon auras / body auras live here: keep them visible
	RedLightningLaserEffects = true, RedLightningEffects = true,
	RedLightningDiscEffects = true, RedGroundSpikes = true,
	Circle = true, EffectHitbox = true, Box = true, DarknerOrb = true,
}

local function mapStart(spread) -- spread: a little per frame (going through a whole map at once took 0.3 s)
	if M.on then
		return 0
	end
	M.on = true
	local run = {}
	M.run = run
	local at = os.clock()
	g.SB2MapFxLiteOn = true
	local players = {}
	for _, p in ipairs(Players:GetPlayers()) do
		if p.Character then
			players[p.Character] = true
		end
	end
	local n = 0
	for _, top in ipairs(workspace:GetChildren()) do
		if MAP_SKIP[top.Name] or players[top] or top:IsA('Camera') or top:IsA('Terrain') then
			continue
		end
		if top:FindFirstChildOfClass('Humanoid') then
			continue
		end
		for i, d in ipairs(top:GetDescendants()) do
			if spread and i % 100 == 1 and os.clock() - at > 0.005 then
				task.wait()
				at = os.clock()
				if not M.on or M.run ~= run then
					return n -- switched off meanwhile
				end
			end
			local cls = d.ClassName
			if (cls == 'ParticleEmitter' or cls == 'Beam' or cls == 'Trail'
				or cls == 'Fire' or cls == 'Smoke' or cls == 'Sparkles')
				and not d:FindFirstAncestor('LavaHazardRegion')
				and not d:FindFirstAncestor('WaveDefenseRifts')
			then
				if d.Enabled then
					local ok = pcall(function()
						d.Enabled = false
					end)
					if ok then
						M.saved[#M.saved + 1] = d
						n += 1
					end
				end
			end
		end
	end
	return n
end

local function mapStop()
	if not M.on then
		return
	end
	M.on = false
	g.SB2MapFxLiteOn = false
	for _, d in ipairs(M.saved) do
		pcall(function()
			if d.Parent then
				d.Enabled = true
			end
		end)
	end
	M.saved = {}
end

-- ── flat textures (v4) ──────────────────────────────────────────────────────
-- What graphics level 1 does to the map: no PBR SurfaceAppearance (the glossy red floors) and
-- no custom MaterialVariants. Map only (same skip list); only on your screen; undone when off.
local F = { on = false, sa = {}, var = {}, conns = {} }
local function isMap(d)
	local node = d
	while node and node.Parent ~= workspace do
		node = node.Parent
	end
	if not node or MAP_SKIP[node.Name] or node:FindFirstChildOfClass('Humanoid') then
		return false
	end
	return Players:GetPlayerFromCharacter(node) == nil
end
local function flatOne(d)
	if d:IsA('SurfaceAppearance') then
		if not F.sa[d] and d.Parent and isMap(d) then
			F.sa[d] = d.Parent
			pcall(function() d.Parent = nil end)
		end
	elseif d:IsA('BasePart') then
		local ok, v = pcall(function() return d.MaterialVariant end)
		if ok and v ~= '' and F.var[d] == nil and isMap(d) then
			-- v5: dropping only the variant showed the base material (brick); go plain instead
			F.var[d] = { v = v, m = d.Material }
			pcall(function()
				d.MaterialVariant = ''
				d.Material = Enum.Material.SmoothPlastic
			end)
		end
	end
end
local function flatStart()
	if F.on then return end
	F.on = true
	local n = 0
	for _, d in ipairs(workspace:GetDescendants()) do
		flatOne(d)
		n += 1
		if n % 4000 == 0 then task.wait() end
		if not F.on then return end
	end
	-- map pieces that stream in later
	F.conns[#F.conns + 1] = workspace.DescendantAdded:Connect(function(d)
		if F.on and (d:IsA('SurfaceAppearance') or d:IsA('BasePart')) then
			task.defer(flatOne, d)
		end
	end)
end
local function flatStop()
	F.on = false
	for _, c in ipairs(F.conns) do pcall(function() c:Disconnect() end) end
	F.conns = {}
	for sa, parent in pairs(F.sa) do
		pcall(function()
			if parent.Parent then sa.Parent = parent end
		end)
	end
	for part, rec in pairs(F.var) do
		pcall(function()
			if part.Parent then
				part.Material = rec.m
				part.MaterialVariant = rec.v
			end
		end)
	end
	F.sa, F.var = {}, {}
end
g.SB2SetFlatTextures = function(on)
	if on then task.spawn(flatStart) else flatStop() end
end

g.SB2SetHitFxLite = function(on)
	if on then
		hitStart()
	else
		hitStop()
	end
	return H.on
end
-- the terrain grass goes with the map particles (only on your screen)
local function setGrass(show)
	pcall(function() workspace.Terrain.Decoration = show end)
end
g.SB2SetMapFxLite = function(on, spread)
	if on then
		setGrass(false)
		-- flat textures are off: removing SurfaceAppearance shows the mesh's base material (brick)
		return mapStart(spread)
	end
	setGrass(true)
	flatStop()
	mapStop()
	return 0
end
-- ── damage numbers (own toggle) ─────────────────────────────────────────────
local D = { on = false, conn = nil, was = nil }
local function dmgStop()
	if not D.on then
		return
	end
	D.on = false
	g.SB2DmgNumbersOff = false
	if D.conn then
		pcall(function() D.conn:Disconnect() end)
		D.conn = nil
	end
	local f = dmgFlag()
	if f then
		pcall(function() f.Value = true end)
	end
end
g.SB2SetDmgNumbersOff = function(on)
	if not on then
		dmgStop()
		return false
	end
	if D.on then
		return true
	end
	D.on = true
	g.SB2DmgNumbersOff = true
	local f = dmgFlag()
	if f then
		f.Value = false
		-- The game may write it back from the server; keep it off while we're on.
		D.conn = f.Changed:Connect(function()
			if D.on and f.Value ~= false then
				f.Value = false
			end
		end)
	end
	return true
end

-- ── mob death effect ────────────────────────────────────────────────────────
-- The server fires Graphics "KillFade" on every kill (fade swoosh, a fading copy, shatter).
-- Skip it and hide the dead body right away instead.
local function hideBody(m)
	if typeof(m) ~= 'Instance' then
		return
	end
	pcall(function()
		for _, d in ipairs(m:GetDescendants()) do
			if d:IsA('BasePart') then
				d.LocalTransparencyModifier = 1
			elseif d:IsA('Decal') or d:IsA('Texture') then
				d.Transparency = 1
			elseif d:IsA('BillboardGui') or d:IsA('SurfaceGui') or d:IsA('ParticleEmitter')
				or d:IsA('Beam') or d:IsA('Trail') or d:IsA('Light') then
				d.Enabled = false
			end
		end
	end)
end
local function graphicsModule()
	local ok, G = pcall(function()
		return require(RS.CardinalClient.MainModule.Services.Graphics)
	end)
	return ok and type(G) == 'table' and G or nil
end
g.SB2SetNoKillFade = function(on)
	g.SB2NoKillFade = on == true
	if not on then
		return false
	end
	local G = graphicsModule()
	if not (G and type(G.DoEffect) == 'function') then
		return false
	end
	if G.DoEffect ~= g.SB2KillFadeWrapped then
		local old = G.DoEffect
		g.SB2KillFadeWrapped = function(name, data, ...)
			if name == 'KillFade' and g.SB2NoKillFade == true then
				hideBody(data)
				return
			end
			return old(name, data, ...)
		end
		G.DoEffect = g.SB2KillFadeWrapped
	end
	return true
end

g.SB2HitFxLiteStop = function()
	hitStop()
	mapStop()
	flatStop()
	dmgStop()
end

return g.SB2SetHitFxLite
