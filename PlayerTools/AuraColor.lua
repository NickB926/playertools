--[[
	PlayerTools/AuraColor.lua  (aura-color-v2-weapon)

	Recolors your auras on YOUR screen, with one color for the body aura and another for the
	weapon aura. Local only: other players see the normal colors. Black parts stay black so the
	look holds. 'Original' leaves that aura alone. While a weapon color is picked, StarstrikeFX
	does not paint the weapon blue.

	  getgenv().SB2AuraColor.set(true/false)
	  getgenv().SB2AuraColor.pick('body' | 'weapon', 'Purple')  -- shows only while it is on
	  getgenv().SB2AuraColor.cycle()         -- next BODY color, returns its name
	  getgenv().SB2AuraColor.setByName('Purple')                -- body color, and turns it on
	  getgenv().SB2AuraColor.weaponActive()  -- true while a weapon color is showing
	  getgenv().SB2AuraColor.key = Enum.KeyCode.X   -- optional cycle key; none by default, ] is GlacierHeart.lua's
]]
local VERSION = 'aura-color-v2-weapon'
local G = getgenv()
local Players = game:GetService('Players')
local RunService = game:GetService('RunService')
local UIS = game:GetService('UserInputService')
local LP = Players.LocalPlayer

local prev = G.SB2AuraColor
if type(prev) == 'table' and type(prev.set) == 'function' then
	pcall(prev.set, false)
end

local S = { version = VERSION, on = false, index = 1, weaponIndex = 1, key = nil }
G.SB2AuraColor = S

local PALETTE = {
	{ name = 'Original' },
	{ name = 'Red', c = Color3.fromRGB(255, 60, 60) },
	{ name = 'Orange', c = Color3.fromRGB(255, 140, 0) },
	{ name = 'Gold', c = Color3.fromRGB(255, 215, 0) },
	{ name = 'Green', c = Color3.fromRGB(80, 255, 120) },
	{ name = 'Cyan', c = Color3.fromRGB(80, 230, 255) },
	{ name = 'Blue', c = Color3.fromRGB(70, 120, 255) },
	{ name = 'Purple', c = Color3.fromRGB(180, 80, 255) },
	{ name = 'Pink', c = Color3.fromRGB(255, 110, 200) },
	{ name = 'White', c = Color3.fromRGB(255, 255, 255) },
	{ name = 'Rainbow' },
}
S.names = (function()
	local t = {}
	for i, p in ipairs(PALETTE) do
		t[i] = p.name
	end
	return t
end)()

local conns = {}
local originals = {} -- effect -> its own color
local painted = {} -- effect -> the color we gave it
local tracked = { body = {}, weapon = {} }
local guards = {} -- effect -> connection, for effects the game keeps recoloring (some swords cycle colors)
local lastScan = 0

local function track(c)
	conns[#conns + 1] = c
	return c
end

local function itemsFolder()
	local ci = workspace:FindFirstChild('CharacterItems')
	return ci and ci:FindFirstChild(tostring(LP.UserId))
end

-- body aura: the children whose name mentions "Aura"; weapon aura: everything inside the held weapons
local function models(kind)
	local f = itemsFolder()
	local out = {}
	for _, c in ipairs(f and f:GetChildren() or {}) do
		local weapon = c.Name == 'RightWeapon' or c.Name == 'LeftWeapon'
		if (kind == 'weapon' and weapon) or (kind == 'body' and not weapon and string.find(string.lower(c.Name), 'aura')) then
			out[#out + 1] = c
		end
	end
	return out
end

local function isEffect(d, kind)
	if d:IsA('ParticleEmitter') or d:IsA('Trail') or d:IsA('Beam') then
		return true
	end
	return kind == 'weapon' and (d:IsA('Light') or d:IsA('Highlight'))
end

local function getColor(d)
	if d:IsA('Highlight') then
		return { d.FillColor, d.OutlineColor }
	end
	return d.Color
end

local function sameColor(a, b)
	if type(a) == 'table' and type(b) == 'table' then
		return a[1] == b[1] and a[2] == b[2]
	end
	return a == b
end

local function setColor(d, v)
	if type(v) == 'table' then
		d.FillColor, d.OutlineColor = v[1], v[2]
	else
		d.Color = v
	end
end

-- black parts are the outline of the look
local function isBlack(d, own)
	if string.find(string.lower(d.Name), 'black') then
		return true
	end
	if typeof(own) ~= 'ColorSequence' then
		return false
	end
	for _, k in ipairs(own.Keypoints) do
		if math.max(k.Value.R, k.Value.G, k.Value.B) > 0.08 then
			return false
		end
	end
	return true
end

-- put our color straight back whenever something else changes it
local function guard(d)
	if guards[d] or d:IsA('Highlight') then
		return
	end
	guards[d] = d:GetPropertyChangedSignal('Color'):Connect(function()
		local mine = painted[d]
		if mine ~= nil and d.Color ~= mine then
			originals[d] = d.Color
			d.Color = mine
		end
	end)
end

-- collect the effects of one aura and remember their own colors
local function rescan(kind)
	local list = {}
	local fx = G.SB2StarstrikeFX
	for _, m in ipairs(models(kind)) do
		for _, d in ipairs(m:GetDescendants()) do
			if isEffect(d, kind) then
				local now = getColor(d)
				if painted[d] == nil or not sameColor(now, painted[d]) then
					-- new, or a dye / the game repainted it. If Starstrike has it blue, take the color under that.
					local under = type(fx) == 'table' and type(fx.ownColor) == 'function' and fx.ownColor(d)
					originals[d] = under or now
					if painted[d] ~= nil then
						guard(d)
					end
					painted[d] = nil
				end
				if not isBlack(d, originals[d]) then
					list[#list + 1] = d
				end
			end
		end
	end
	tracked[kind] = list
	for d in pairs(originals) do
		if not d.Parent then
			originals[d], painted[d] = nil, nil
		end
	end
	for d, c in pairs(guards) do
		if not d.Parent then
			c:Disconnect()
			guards[d] = nil
		end
	end
end

local function paint(kind, col)
	local seq = ColorSequence.new(col)
	for _, d in ipairs(tracked[kind]) do
		if d.Parent then
			local v = seq
			if d:IsA('Light') then
				v = col
			elseif d:IsA('Highlight') then
				v = { col, col }
			end
			painted[d] = v -- before the change, so guard() knows it is ours
			setColor(d, v)
			painted[d] = getColor(d)
		end
	end
end

local function restore(kind)
	for _, d in ipairs(tracked[kind]) do
		local had, back = painted[d] ~= nil, originals[d]
		painted[d], originals[d] = nil, nil
		if guards[d] then
			guards[d]:Disconnect()
			guards[d] = nil
		end
		if had and back ~= nil then
			pcall(setColor, d, back)
		end
	end
	tracked[kind] = {}
end

local function entry(kind)
	return PALETTE[kind == 'weapon' and S.weaponIndex or S.index] or PALETTE[1]
end

local function rainbowColor()
	return Color3.fromHSV((tick() * 0.15) % 1, 1, 1)
end

local function applyKind(kind)
	local p = entry(kind)
	if p.name == 'Original' then
		restore(kind)
	else
		rescan(kind)
		paint(kind, p.c or rainbowColor())
	end
	return p.name
end

function S.weaponActive()
	return S.on and entry('weapon').name ~= 'Original'
end

-- apply the current picks to the live auras; returns the body color's name
function S.apply()
	applyKind('weapon')
	return applyKind('body')
end

local function indexOf(name)
	for i, p in ipairs(PALETTE) do
		if string.lower(p.name) == string.lower(tostring(name)) then
			return i
		end
	end
	return nil
end

-- the menu's dropdowns: remember the color, show it if the switch is on
function S.pick(kind, name)
	local i = indexOf(name)
	if not i then
		return nil
	end
	if kind == 'weapon' then
		S.weaponIndex = i
	else
		S.index = i
	end
	if S.on then
		applyKind(kind == 'weapon' and 'weapon' or 'body')
	end
	return PALETTE[i].name
end

function S.setByName(name)
	S.index = indexOf(name) or S.index
	if not S.on then
		S.set(true)
		return PALETTE[S.index].name
	end
	return applyKind('body')
end

function S.cycle()
	S.index = S.index % #PALETTE + 1
	if not S.on then
		S.set(true)
		return PALETTE[S.index].name
	end
	local name = applyKind('body')
	pcall(function()
		local lib = G.Library
		if lib and lib.Notify then
			lib:Notify('Aura color: ' .. name)
		end
	end)
	return name
end

function S.set(on)
	on = on == true
	for _, c in ipairs(conns) do
		pcall(function()
			c:Disconnect()
		end)
	end
	table.clear(conns)
	S.on = on
	if not on then
		restore('weapon')
		restore('body')
		return false
	end
	S.apply()
	-- re-apply after respawn / when the aura streams back in
	track(LP.CharacterAdded:Connect(function()
		task.wait(2)
		if S.on then
			S.apply()
		end
	end))
	-- pick up new effects twice a second; Rainbow moves every frame
	track(RunService.Heartbeat:Connect(function()
		local scan = os.clock() - lastScan > 0.5
		if scan then
			lastScan = os.clock()
		end
		for _, kind in ipairs({ 'body', 'weapon' }) do
			local p = entry(kind)
			if p.name ~= 'Original' and (scan or p.name == 'Rainbow') then
				if scan then
					rescan(kind)
				end
				paint(kind, p.c or rainbowColor())
			end
		end
	end))
	-- cycle key
	track(UIS.InputBegan:Connect(function(input, gpe)
		if gpe or UIS:GetFocusedTextBox() then
			return
		end
		if S.key and input.KeyCode == S.key then
			S.cycle()
		end
	end))
	return true
end

print('[AuraColor] loaded ' .. VERSION)
return S
