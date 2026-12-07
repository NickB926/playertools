-- Loads all of MeshForge in the right order: swords, custom designs, swings, M1, Tachyon pet, then the menu.
local files = {
	'MeshForge.lua',
	'MeshForge_Customs.lua',
	'MeshForge_Swings.lua',
	'MeshForge_M1.lua', -- must come after Swings
	'MeshForge_M1_Grounded.lua', -- extra grounded movesets, after M1
	'MeshForge_M1_Chronos.lua', -- Clockwork Regalia's own moveset, after the other movesets
	'MeshForge_Clear.lua', -- hide the trees and rocks around you (only on your screen)
	'MeshForge_UltCam.lua', -- the cinematic ultimate camera (all weapons), after Swings
	'MeshForge_Orrery.lua', -- Celestial Orrery's planet aura and cosmic slashes, after Swings
	'MeshForge_OrreryScythe.lua', -- the Celestial Orrery scythe, its Harvest Moon and ultimates (uses Orrery's effects kit)
	'MeshForge_Tempest.lua', -- Tempest Heart, the storm greatsword: storm charge cloud + 7 ultimates (uses Orrery's effects kit)
	'MeshForge_Void.lua', -- Voidrend Gauntlets, the void fists: mass + 4 ultimates + Void Fist moveset (uses Orrery's effects kit)
	'MeshForge_Gear.lua', -- Gearbreaker, the clockwork war hammer: pressure + 4 ultimates (uses Orrery's effects kit)
	'MeshForge_Frost.lua', -- Glacial Requiem, the frost spear-bow: winter + 4 ultimates (uses Orrery's effects kit)
	'MeshForge_Crimson.lua', -- Crimson Oath, the blood katana: bloodlust + 4 ultimates (uses Orrery's effects kit)
	'MeshForge_WorldSever.lua', -- World Sever: the shared world-splitting ultimate, after every weapon
	'MeshForge_RiftBreach.lua', -- Rift Breach: the shared warp-tunnel ultimate, after World Sever
	'MeshForge_RiftOrb.lua', -- Rift Orb: the blue orb as its own weapon (Void Fist punches, Rift Breach ultimate), after Rift Breach
	'MeshForge_Swap.lua', -- weapon swap combos (loadout A/B + swap key), after every weapon's effects
	'MeshForge_Showcase.lua', -- the showcase hall, far away from the map (camera only)
	'MeshForge_Pet.lua',
	'MeshForge_UI.lua',
}
for _, f in ipairs(files) do
	local ok, err = pcall(function() loadstring(readfile('PlayerTools/' .. f), '=' .. f)() end)
	print((ok and '[MeshForge] loaded ' or '[MeshForge] FAILED ') .. f .. (ok and '' or (': ' .. tostring(err))))
end
getgenv().MeshForgeLoaded = true
