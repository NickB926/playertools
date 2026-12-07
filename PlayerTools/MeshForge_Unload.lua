-- Unloads all of MeshForge: custom sword, swing / M1 replacement, Tachyon pet, picker menu and effects.
-- Everything goes back to the game's own look (your real sword and Mini Atheon come back).
--   loadstring(readfile('PlayerTools/MeshForge_Unload.lua'))()      (MeshForge_Load.lua loads it again)
local G = getgenv()
local function try(f) pcall(f) end
local function drop(key) local c = G[key]; if c then try(function() c:Disconnect() end) end; G[key] = nil end

-- swings and M1: stop everything, then hand the joints back to the game's animations
local S = G.MFSwing
if S then
	G.MFM1SetSaved = S.m1Set or false -- MeshForge_M1.lua puts it back on the next load
	try(function() S.auto(false) end)
	S.m1Set = nil; S.current = nil; S.recover = nil
end
for _, k in ipairs({ 'MFSwingConn', 'MFM1AnimConn', 'MFM1CharConn', 'MFM1InputConn' }) do drop(k) end
if S and S.resetJoints then try(S.resetJoints) end

-- the custom sword: restores the real sword and its effects
local M = G.MeshForge
-- the showcase hall: put the camera back first
try(function() if S and S.showcaseOpen and S.showcaseOpen() then S.showcase(false) end end)
try(function() game:GetService('RunService'):UnbindFromRenderStep('MFShowcase') end)
drop('MFShowcaseWheel')
try(function() local f = workspace:FindFirstChild('MFShowcase'); if f then f:Destroy() end end)
-- weapon swap: stop caching and throw away the spare built weapon
drop('MFSwapInputConn')
try(function() if M and M._swapUnequipOrig then M.unequip = M._swapUnequipOrig end end)
try(function() if S and S.swapClearCache then S.swapClearCache() end end)
try(function() local g = ((gethui and gethui()) or game:GetService('CoreGui')):FindFirstChild('MFSwapToast'); if g then g:Destroy() end end)
if M and M.unequip then try(M.unequip) end
G.MeshForgeDesign = nil
for _, k in ipairs({ 'MeshForgeConn', 'MeshForgeFxConn', 'MFAnimConn' }) do drop(k) end
if G.MFAnimParts then table.clear(G.MFAnimParts) end

-- the Tachyon pet: brings the Mini Atheon back
local P = G.MFPet
if P and P.enable then try(function() P.enable(false) end) end
try(function() game:GetService('RunService'):UnbindFromRenderStep('MFPet') end)
for _, home in ipairs({ workspace, workspace.CurrentCamera }) do try(function() local f = home:FindFirstChild('MFPet'); if f then f:Destroy() end end) end
if P then P.parts = nil end

-- Celestial Orrery's planet aura
drop('MFOrreryConn')
drop('MFOrbitConn')
drop('MFGestureConn')
try(function() local f = workspace:FindFirstChild('MFOrreryOrbit'); if f then f:Destroy() end end)
for _, home in ipairs({ workspace, workspace.CurrentCamera }) do try(function() local f = home:FindFirstChild('MFOrreryAura'); if f then f:Destroy() end end) end
G.MFOrreryAura = nil; G.MFOrreryBuilding = false

-- the Orrery scythe's Harvest Moon
drop('MFScytheMoonConn')
try(function() local f = workspace.CurrentCamera:FindFirstChild('MFScytheMoon'); if f then f:Destroy() end end)
try(function() local cc = game:GetService('Lighting'):FindFirstChild('MFScytheUlt'); if cc then cc:Destroy() end end)
G.MFScytheUltimate = false; G.MFScytheMoonGone = nil
-- the cinematic ultimate camera
try(function() game:GetService('RunService'):UnbindFromRenderStep('MFUltCam') end)
try(function() game:GetService('RunService'):UnbindFromRenderStep('MFUltCamPre') end)
G.MFUltCamBound = nil
drop('MFUltCamWatch')
-- Crimson Oath's bloodlust halo
drop('MFCrimsonConn')
try(function() local f = workspace.CurrentCamera:FindFirstChild('MFCrimsonHalo'); if f then f:Destroy() end end)
try(function() local cc = game:GetService('Lighting'):FindFirstChild('MFCrimsonUlt'); if cc then cc:Destroy() end end)
G.MFCrimsonUltimate = false
-- Glacial Requiem's winter halo
drop('MFFrostConn')
try(function() local f = workspace.CurrentCamera:FindFirstChild('MFFrostHalo'); if f then f:Destroy() end end)
try(function() local cc = game:GetService('Lighting'):FindFirstChild('MFFrostUlt'); if cc then cc:Destroy() end end)
G.MFFrostUltimate = false
-- Voidrend Gauntlets: the mass black hole and the hand pieces
drop('MFVoidConn')
drop('MFVoidAttachConn')
try(function() local f = workspace.CurrentCamera:FindFirstChild('MFVoidHalo'); if f then f:Destroy() end end)
try(function() local cc = game:GetService('Lighting'):FindFirstChild('MFVoidUlt'); if cc then cc:Destroy() end end)
G.MFVoidUltimate = false
-- World Sever: put any carved terrain back, drop its colour grade
try(function() local c = G.MFWorldSeverCarved; if c and G.MFWorldSeverRestore then G.MFWorldSeverRestore(c) end end)
G.MFWorldSeverCarved = nil
try(function() if G.MFWorldSeverExpo then game:GetService('Lighting').ExposureCompensation = G.MFWorldSeverExpo end end)
G.MFWorldSeverExpo = nil
try(function() if G.MFRiftClear then G.MFRiftClear() end end)
try(function() if G.MFRiftLightRestore then G.MFRiftLightRestore() end end)
try(function() local L = game:GetService('Lighting'); for _, n in ipairs({ 'MFRiftBreach', 'MFRiftBlur', 'MFRiftAtmo' }) do local x = L:FindFirstChild(n); if x then x:Destroy() end end; local pg = game:GetService('Players').LocalPlayer:FindFirstChildOfClass('PlayerGui'); local g = pg and pg:FindFirstChild('MFRiftScreen'); if g then g:Destroy() end end)
try(function() local cc = game:GetService('Lighting'):FindFirstChild('MFWorldSever'); if cc then cc:Destroy() end end)
try(function() local b = game:GetService('Lighting'):FindFirstChild('MFWorldSeverBlur'); if b then b:Destroy() end; local pg = game:GetService('Players').LocalPlayer:FindFirstChildOfClass('PlayerGui'); for _, g in ipairs(pg and pg:GetChildren() or {}) do if g.Name == 'MFWorldSeverScreen' then g:Destroy() end end end)
-- Gearbreaker's pressure clock
drop('MFGearConn')
try(function() local f = workspace.CurrentCamera:FindFirstChild('MFGearHalo'); if f then f:Destroy() end end)
try(function() local cc = game:GetService('Lighting'):FindFirstChild('MFGearUlt'); if cc then cc:Destroy() end end)
G.MFGearUltimate = false
-- Tempest Heart's storm cloud
drop('MFTempestConn')
try(function() local f = workspace.CurrentCamera:FindFirstChild('MFTempestCloud'); if f then f:Destroy() end end)
try(function() local cc = game:GetService('Lighting'):FindFirstChild('MFTempestUlt'); if cc then cc:Destroy() end end)
G.MFTempestUltimate = false
-- Tempest Heart's awakened form
drop('MFTempestAwakenConn')
try(function() local f = workspace.CurrentCamera:FindFirstChild('MFTempestAwaken'); if f then f:Destroy() end end)
try(function() local g = ((gethui and gethui()) or game:GetService('CoreGui')):FindFirstChild('MFTempestAwakenGui'); if g then g:Destroy() end end)
try(function() local cc = game:GetService('Lighting'):FindFirstChild('MFTempestAwakenCC'); if cc then cc:Destroy() end end)
G.MFTempestAwakened = false
try(function() local g = ((gethui and gethui()) or game:GetService('CoreGui')):FindFirstChild('MFTempestStanceToast'); if g then g:Destroy() end end)

-- menus, previews and leftover effects
for _, c in ipairs(G.MFPickerConns or {}) do try(function() c:Disconnect() end) end
G.MFPickerConns = nil
for _, k in ipairs({ 'MFPickerGui', 'MeshForgePreview' }) do
	local g = G[k]; if g then try(function() g:Destroy() end) end; G[k] = nil
end
for _, home in ipairs({ workspace, workspace.CurrentCamera }) do try(function() local f = home:FindFirstChild('MFSwingFX'); if f then f:Destroy() end end) end
try(function() local cc = game:GetService('Lighting'):FindFirstChild('MFTimeStop'); if cc then cc:Destroy() end end)

-- forget the libraries so the next load starts clean
G.MeshForge = nil; G.MFSwing = nil; G.MFPet = nil
G.MeshForgeLoaded = false
print('[MeshForge] unloaded')
return true
