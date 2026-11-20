-- Loads all of MeshForge in the right order: swords, custom designs, swings, M1, Tachyon pet, then the menu.
local files = {
	'MeshForge.lua',
	'MeshForge_Customs.lua',
	'MeshForge_Swings.lua',
	'MeshForge_M1.lua', -- must come after Swings
	'MeshForge_M1_Grounded.lua', -- extra grounded movesets, after M1
	'MeshForge_M1_Chronos.lua', -- Clockwork Regalia's own moveset, after the other movesets
	'MeshForge_Orrery.lua', -- Celestial Orrery's planet aura and cosmic slashes, after Swings
	'MeshForge_Pet.lua',
	'MeshForge_UI.lua',
}
for _, f in ipairs(files) do
	local ok, err = pcall(function() loadstring(readfile('PlayerTools/' .. f), '=' .. f)() end)
	print((ok and '[MeshForge] loaded ' or '[MeshForge] FAILED ') .. f .. (ok and '' or (': ' .. tostring(err))))
end
getgenv().MeshForgeLoaded = true
