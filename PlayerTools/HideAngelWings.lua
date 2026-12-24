--[[
	PlayerTools/HideAngelWings.lua  (hide-angel-wings-v1)

	Permanently hides the Angel's Grace wings on your own character (client-side only):
	the wing mesh goes invisible and its trails / particles are switched off. Matches the
	wings by their mesh (rbxassetid://119493682733863), so other wing cosmetics are left alone.
	Survives respawns and re-equips.

	  getgenv().SB2HideAngelWings.unload()   -- stop hiding (wings come back on next equip)
]]
if game:GetService('Players').LocalPlayer.Name ~= 'NickB926' then
	return
end

local VERSION = 'hide-angel-wings-v1'
local WING_MESH = '119493682733863'

local G = getgenv()
if type(G.SB2HideAngelWings) == 'table' and type(G.SB2HideAngelWings.unload) == 'function' then
	pcall(G.SB2HideAngelWings.unload)
end

local Players = game:GetService('Players')
local LP = Players.LocalPlayer
local S = { version = VERSION, alive = true, hidden = 0 }
G.SB2HideAngelWings = S
local conns = {}

local function track(c)
	conns[#conns + 1] = c
	return c
end

local function hideOne(d)
	if d:IsA('BasePart') then
		d.Transparency = 1
		d.LocalTransparencyModifier = 1
		track(d:GetPropertyChangedSignal('Transparency'):Connect(function()
			if S.alive and d.Transparency ~= 1 then
				d.Transparency = 1
			end
		end))
	elseif d:IsA('Trail') or d:IsA('ParticleEmitter') or d:IsA('Beam') then
		d.Enabled = false
		track(d:GetPropertyChangedSignal('Enabled'):Connect(function()
			if S.alive and d.Enabled then
				d.Enabled = false
			end
		end))
	elseif d:IsA('Decal') or d:IsA('Texture') then
		d.Transparency = 1
	end
end

local function isAngelWings(model)
	if not model:IsA('Model') or model.Name ~= 'Wings' then
		return false
	end
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA('MeshPart') and string.find(tostring(d.MeshId), WING_MESH, 1, true) then
			return true
		end
	end
	return false
end

local function hideWings(model)
	if model:GetAttribute('SB2WingsHidden') then
		return
	end
	model:SetAttribute('SB2WingsHidden', true)
	for _, d in ipairs(model:GetDescendants()) do
		pcall(hideOne, d)
	end
	track(model.DescendantAdded:Connect(function(d)
		if S.alive then
			pcall(hideOne, d)
		end
	end))
	S.hidden += 1
end

local function check(child)
	if not S.alive or child.Name ~= 'Wings' then
		return
	end
	-- Mesh may stream in a moment after the model.
	for _ = 1, 20 do
		if not child.Parent then
			return
		end
		if isAngelWings(child) then
			hideWings(child)
			return
		end
		task.wait(0.1)
	end
end

local function watchCharacter(char)
	if not char then
		return
	end
	for _, c in ipairs(char:GetChildren()) do
		task.spawn(check, c)
	end
	track(char.ChildAdded:Connect(function(c)
		task.spawn(check, c)
	end))
end

watchCharacter(LP.Character)
track(LP.CharacterAdded:Connect(watchCharacter))

function S.unload()
	S.alive = false
	for _, c in ipairs(conns) do
		pcall(function()
			c:Disconnect()
		end)
	end
end

print('[HideAngelWings] loaded ' .. VERSION)
return S
