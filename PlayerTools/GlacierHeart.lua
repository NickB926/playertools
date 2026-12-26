--[[
	PlayerTools/GlacierHeart.lua  (glacier-heart-v2-extras)

	The real Glacier Heart Aura has a list of colors, each named after someone. Its key ( ; ) goes to the
	next one (here it is ] because ; is Infinite Yield's), and the name shoots out of the blade on a beam, letter by letter. The weapon aura preview only
	copies the particles, so this adds the colors and the name popup to it, from the game's own module:
	  ReplicatedStorage.CardinalClient.MainModule.Services.Tagged.Auras["Glacier Heart Aura"]
	Only you see it. Nothing is sent to the server. Does nothing unless the preview shows Glacier Heart.

	Extras: the tail, horns and body flames the module gives to a few players. Own switch, no aura needed,
	same color as above.

	  getgenv().SB2GlacierHeart.next()      -- next color, returns its name
	  getgenv().SB2GlacierHeart.active()    -- true while it colors the weapon
	  getgenv().SB2GlacierHeart.key = Enum.KeyCode.RightBracket
	  getgenv().SB2GlacierHeart.setExtras(true/false)
	  getgenv().SB2GlacierHeart.stop()
]]
local VERSION = 'glacier-heart-v2-extras'
local AURA = 'Glacier Heart Aura'
local MARK = '_SB2AuraPreviewClone' -- WeaponAuraPreview.lua puts this on its copies
local FILE = 'PlayerTools/glacier_color.txt'
local G = getgenv()
local RS = game:GetService('ReplicatedStorage')
local TweenService = game:GetService('TweenService')
local UIS = game:GetService('UserInputService')
local LP = game:GetService('Players').LocalPlayer

local wasExtras = type(G.SB2GlacierHeart) == 'table' and G.SB2GlacierHeart.extras == true
if type(G.SB2GlacierHeart) == 'table' and type(G.SB2GlacierHeart.stop) == 'function' then
	pcall(G.SB2GlacierHeart.stop)
end
local S = { version = VERSION, index = 1, key = Enum.KeyCode.RightBracket, popups = 0, extras = false }
G.SB2GlacierHeart = S
pcall(function()
	S.index = tonumber(readfile(FILE)) or 1
end)

local running = true
local conns = {}
local own = {} -- effect -> its own color (not a weak table: those forget instances)
local lastTool -- the tool that already showed its name
local rng = Random.new()

local colors
local function list()
	if not colors then
		local ok, details = pcall(function()
			return require(RS.Shared.Library.SharedItemDetails)[AURA]
		end)
		colors = ok and type(details) == 'table' and details or nil
	end
	return colors
end

local function assets()
	local ok, m = pcall(function()
		return RS.CardinalClient.MainModule.Services.Tagged.Auras[AURA]
	end)
	return ok and m or nil
end

-- the previewed Glacier Heart effects on your weapons, and the blades they sit on
local function find()
	local ci = workspace:FindFirstChild('CharacterItems')
	local mine = ci and ci:FindFirstChild(tostring(LP.UserId))
	local fx, blades, tool = {}, {}, nil
	for _, hand in ipairs({ 'RightWeapon', 'LeftWeapon' }) do
		local w = mine and mine:FindFirstChild(hand)
		local here, glacier = {}, false
		for _, d in ipairs(w and w:GetDescendants() or {}) do
			if d:GetAttribute(MARK) and (d:IsA('ParticleEmitter') or d:IsA('Trail') or d:IsA('Beam')) then
				here[#here + 1] = d
				glacier = glacier or d.Name == 'IciclesTrail' -- only this aura has it
			end
		end
		if glacier then
			for _, d in ipairs(here) do
				fx[#fx + 1] = d
				if d.Parent:IsA('BasePart') and not table.find(blades, d.Parent) then
					blades[#blades + 1] = d.Parent
				end
			end
			tool = tool or w:FindFirstChild('Tool') or w
		end
	end
	return fx, blades, tool
end

local function menuColor()
	local a = G.SB2AuraColor
	return type(a) == 'table' and type(a.weaponActive) == 'function' and a.weaponActive()
end

local function sequence(info)
	return info.Color and ColorSequence.new(info.Color) or nil
end

local function recolor(fx)
	local info = list() and list()[S.index]
	if not info then
		return
	end
	local seq = sequence(info)
	local star = G.SB2StarstrikeFX
	for _, d in ipairs(fx) do
		if own[d] == nil then
			-- the game's own copy is never recolored
			local ok, src = pcall(function()
				return RS.Database.Items[AURA][d.Name].Color
			end)
			own[d] = ok and src or type(star) == 'table' and type(star.ownColor) == 'function' and star.ownColor(d) or d.Color
		end
		local want = seq or own[d]
		if d.Color ~= want then
			d.Color = want
		end
	end
end

-- same steps and timings as the game's CreatePopup
local function popup(blade)
	local info, src = list() and list()[S.index], assets()
	if not info or not src then
		return
	end
	S.popups += 1
	local seq = ColorSequence.new(info.Color or info.TextColor)
	local from, to = Instance.new('Attachment'), Instance.new('Attachment')
	from.Name, to.Name = 'SB2GlacierFrom', 'SB2GlacierPopup'
	from.Parent, to.Parent = blade, blade
	game:GetService('Debris'):AddItem(from, 4)
	game:GetService('Debris'):AddItem(to, 4)
	local beam = src.Beam:Clone()
	beam.Color = seq
	beam.Attachment0, beam.Attachment1 = from, to
	beam.Parent = to
	local gui = src.Popup:Clone()
	gui.Parent = to
	TweenService:Create(to, TweenInfo.new(2, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
		Position = rng:NextUnitVector() * rng:NextNumber(3, 6),
	}):Play()
	local n = 0
	for a, b in utf8.graphemes(info.Popup) do
		n += 1
		local letter = src.Letter:Clone()
		letter.TextLabel.Text = string.sub(info.Popup, a, b)
		letter.TextLabel.UIGradient.Color = seq
		letter.TextLabel.Position = UDim2.fromScale(0, 1)
		letter.Parent = gui.Frame
		TweenService:Create(letter.TextLabel, TweenInfo.new(0.03 * n, Enum.EasingStyle.Back, Enum.EasingDirection.InOut), {
			Position = UDim2.fromScale(0, 0),
		}):Play()
	end
	local fade = TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.InOut)
	if info.Icon then
		local icon = src.Icon:Clone()
		icon.Image = 'rbxassetid://' .. info.Icon
		icon.ImageTransparency = 1
		icon.Parent = gui.Frame
		TweenService:Create(icon, fade, { ImageTransparency = 0 }):Play()
	end
	task.delay(1.25, function()
		if to.Parent then
			TweenService:Create(beam, fade, { Width0 = 0, Width1 = 0 }):Play()
			TweenService:Create(gui, fade, { Size = UDim2.fromScale(0, 0) }):Play()
		end
		task.wait(0.35)
		to:Destroy()
		from:Destroy()
	end)
end

-- ---- tail, horns and body flames ------------------------------------------
local made, worn = {}, nil -- what we added, and the character it is on
local madeFx = {} -- its effects -> their own color
local hidden = {} -- waist accessories the tail replaces -> their transparency

local function clearExtras()
	for _, x in ipairs(made) do
		pcall(x.Destroy, x)
	end
	for part, t in pairs(hidden) do
		pcall(function()
			part.Transparency = t
		end)
	end
	made, madeFx, hidden, worn = {}, {}, {}, nil
end

local function colorExtras()
	local info = list() and list()[S.index]
	local seq = info and sequence(info)
	for d, c in pairs(madeFx) do
		local want = seq or c
		if d.Color ~= want then
			d.Color = want
		end
	end
end

local function keep(x)
	made[#made + 1] = x
	local all = x:GetDescendants()
	all[#all + 1] = x
	for _, d in ipairs(all) do
		if d:IsA('ParticleEmitter') or d:IsA('Trail') or d:IsA('Beam') then
			madeFx[d] = d.Color
		elseif d:IsA('BasePart') then
			-- looks only: must not push you, touch anything or weigh you down
			d.CanCollide, d.CanTouch, d.CanQuery, d.Massless, d.Anchored = false, false, false, true, false
		end
	end
end

local function weld(a, b, up)
	local w = Instance.new('Weld')
	w.Part0, w.Part1 = a, b
	w.C0 = a.CFrame:ToObjectSpace(b.CFrame) + Vector3.new(0, up, 0)
	return w
end

local function buildExtras(char)
	clearExtras()
	local src = assets()
	local hrp, head, low = char:FindFirstChild('HumanoidRootPart'), char:FindFirstChild('Head'), char:FindFirstChild('LowerTorso')
	if not (src and hrp and head and low) then
		return -- not loaded yet: check() tries again
	end
	worn = char
	for _, folder in ipairs(src.BodyParts:GetChildren()) do
		local part = char:FindFirstChild(folder.Name)
		for _, fx in ipairs(part and folder:GetChildren() or {}) do
			local c = fx:Clone()
			keep(c)
			c.Parent = part
		end
	end
	local tail, horns = src.Tail:Clone(), src.Horns:Clone()
	keep(tail)
	keep(horns)
	tail:PivotTo(hrp.CFrame)
	horns:PivotTo(head.CFrame)
	weld(low, tail.RootPart, 0).Parent = tail
	weld(head, horns, hrp.Size.Y * 0.6).Parent = horns
	tail.Parent, horns.Parent = char, char
	pcall(function()
		tail.AnimationController:LoadAnimation(src.Animation):Play()
	end)
	for _, d in ipairs(char:GetDescendants()) do
		if d.Name == 'WaistBackAttachment' and d.Parent:IsA('BasePart') and d.Parent.Parent:IsA('Accessory') then
			hidden[d.Parent] = d.Parent.Transparency
			d.Parent.Transparency = 1
		end
	end
	colorExtras()
end

local function checkExtras()
	local char = LP.Character
	if not S.extras or not char or not char.Parent then
		return
	end
	local whole = worn == char and #made > 0
	for _, x in ipairs(made) do
		whole = whole and x.Parent ~= nil
	end
	if whole then
		colorExtras()
	else
		buildExtras(char)
	end
end

function S.setExtras(on)
	S.extras = on == true
	if S.extras then
		checkExtras()
	else
		clearExtras()
	end
	return S.extras
end

local shown = false
-- a color picked in the menu wins; otherwise this one beats Starstrike's blue
function S.active()
	return running and shown and not menuColor()
end

local function check()
	local fx, blades, tool = find()
	shown = #fx > 0
	for d in pairs(own) do
		if not d.Parent then
			own[d] = nil
		end
	end
	if not shown then
		lastTool = nil
		return
	end
	if not menuColor() then
		recolor(fx)
	end
	if tool ~= lastTool then -- just put on: the real one shows its name here too
		lastTool = tool
		for _, b in ipairs(blades) do
			task.spawn(pcall, popup, b)
		end
	end
end

function S.next()
	local fx, blades = find()
	local all = list()
	if (#fx == 0 and not S.extras) or not all then
		return nil
	end
	S.index = S.index % #all + 1
	pcall(writefile, FILE, tostring(S.index))
	if menuColor() then -- the newest choice wins
		local lib = G.SB2PlayerToolsLibrary
		local opt = lib and lib.Options and lib.Options.AuraWeaponPick
		if opt then
			pcall(opt.SetValue, opt, 'Original')
		end
		pcall(G.SB2AuraColor.pick, 'weapon', 'Original')
	end
	shown = #fx > 0
	recolor(fx)
	colorExtras()
	for _, b in ipairs(blades) do
		task.spawn(pcall, popup, b)
	end
	return all[S.index].Popup
end

function S.stop()
	running = false
	for _, c in ipairs(conns) do
		c:Disconnect()
	end
	table.clear(conns)
	for d, c in pairs(own) do
		pcall(function()
			d.Color = c
		end)
	end
	table.clear(own)
	clearExtras()
end

conns[1] = UIS.InputBegan:Connect(function(input, typing)
	if not typing and not UIS:GetFocusedTextBox() and input.KeyCode == S.key then
		pcall(S.next)
	end
end)
S.extras = wasExtras
task.spawn(function()
	while running do
		pcall(check)
		pcall(checkExtras)
		task.wait(0.5)
	end
end)

print('[GlacierHeart] loaded ' .. VERSION)
return S
