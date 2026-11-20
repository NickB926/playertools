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
