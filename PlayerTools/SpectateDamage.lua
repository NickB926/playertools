--[[
	SpectateDamage.lua — damage numbers while spectating someone.
	The server only sends the game's own "Damage Text" for fights near you, so far away nothing
	shows. This draws the same popup from the health mobs lose around the player you are viewing.
	Active whenever the camera is on another player (PlayerTools or AutoBetween spectate), idle
	otherwise. Red = the player you are viewing (or unknown), gray = someone else's hit.
	Loaded by PlayerTools_Obsidian.lua and AutoBetween.lua; loading it again replaces the old one.
]]
local Players = game:GetService('Players')
local ReplicatedStorage = game:GetService('ReplicatedStorage')
local RunService = game:GetService('RunService')
local TweenService = game:GetService('TweenService')
local Debris = game:GetService('Debris')
local LocalPlayer = Players.LocalPlayer

local RANGE = 250 -- studs around the viewed player
local HIT_MEMORY = 0.6 -- a "Combat Hit" this recent explains a health drop
local MAX_PER_SECOND = 40
local RED, GRAY = Color3.fromRGB(255, 57, 57), Color3.fromRGB(170, 170, 170)

local G = getgenv()
if type(G.SB2SpectateDamage) == 'table' and type(G.SB2SpectateDamage.stop) == 'function' then
	pcall(G.SB2SpectateDamage.stop)
end

local api = { drawn = 0, running = true, viewing = nil }
G.SB2SpectateDamage = api
local cons = {}

local template
local function getTemplate()
	if not template then
		pcall(function()
			template = ReplicatedStorage.CardinalClient.MainModule.Services.Graphics.DamageText
		end)
	end
	return template
end

-- The player whose character the camera is on, or nil when it is you or nobody.
local function viewedPlayer()
	local cam = workspace.CurrentCamera
	local subject = cam and cam.CameraSubject
	if not subject then
		return nil
	end
	for _, plr in ipairs(Players:GetPlayers()) do
		if plr ~= LocalPlayer then
			local char = plr.Character
			local folder = workspace:FindFirstChild('Characters')
			local alt = folder and folder:FindFirstChild(plr.Name)
			if (char and subject:IsDescendantOf(char)) or (alt and subject:IsDescendantOf(alt)) then
				return plr, char and char.Parent and char or alt
			end
		end
	end
	return nil
end

local function short(n)
	if n >= 1e9 then
		return string.format('%.2fB', n / 1e9)
	elseif n >= 1e6 then
		return string.format('%.2fM', n / 1e6)
	elseif n >= 1e4 then
		return string.format('%.1fK', n / 1e3)
	end
	return tostring(math.floor(n + 0.5))
end

local function draw(pos, text, color)
	local source = getTemplate()
	if not source then
		return
	end
	local part = Instance.new('Part')
	part.Name = 'DamageText'
	part.Size = Vector3.zero
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
	part.Transparency = 1
	part.CFrame = CFrame.new(pos)
	local gui = source:Clone()
	gui.Enabled = true
	gui.Label.Text = text
	gui.Label.TextColor3 = color
	gui.Parent = part
	part.Parent = workspace
	Debris:AddItem(part, 2.2)
	local t = 1 + math.random() * 0.25
	TweenService:Create(gui.Label, TweenInfo.new(t, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), {
		Position = UDim2.fromScale(math.random() * 2.5 - 1.25, -0.25 - math.random()),
	}):Play()
	TweenService:Create(gui.Label, TweenInfo.new(t * 0.5, Enum.EasingStyle.Sine, Enum.EasingDirection.Out, 0, false, t * 0.25), {
		TextTransparency = 1,
	}):Play()
	api.drawn += 1
end

local hits = {} -- mob name -> { [attacker name] = time }
local native = {} -- the game's own recent popups { pos, at }
local function nameOf(v)
	return typeof(v) == 'Instance' and v.Name or tostring(v)
end
cons[#cons + 1] = ReplicatedStorage:WaitForChild('Event').OnClientEvent:Connect(function(kind, data)
	if kind ~= 'Graphics' or not api.viewing or type(data) ~= 'table' or type(data[2]) ~= 'table' then
		return
	end
	local info, now = data[2], os.clock()
	if data[1] == 'Combat Hit' and info.EntityA and info.EntityB then
		local mob = nameOf(info.EntityB)
		hits[mob] = hits[mob] or {}
		hits[mob][nameOf(info.EntityA)] = now
	elseif data[1] == 'Damage Text' and typeof(info.Position) == 'Vector3' then
		table.insert(native, 1, { pos = info.Position, at = now })
		native[21] = nil
	end
end)

local function alreadyShown(pos)
	local now = os.clock()
	for _, n in ipairs(native) do
		if now - n.at < 0.4 and (n.pos - pos).Magnitude < 30 then
			return true
		end
	end
	return false
end

local tracked = {} -- mob -> { hp = ValueBase, last = number, root = part }
local window, windowAt = 0, 0
local function onDrop(mob, info, lost, viewed)
	local now = os.clock()
	if now - windowAt >= 1 then
		window, windowAt = 0, now
	end
	window += 1
	if window > MAX_PER_SECOND or not info.root.Parent then
		return
	end
	local pos = info.root.Position
	-- Wait a moment: the hit message and the game's own popup can land just after the health.
	task.delay(0.1, function()
		if not api.running or alreadyShown(pos) then
			return
		end
		local known, theirs = false, false
		for who, at in pairs(hits[mob.Name] or {}) do
			if os.clock() - at <= HIT_MEMORY then
				known = true
				theirs = theirs or who == viewed
			end
		end
		pcall(draw, pos, short(lost), (theirs or not known) and RED or GRAY)
	end)
end

local pickAt = 0
cons[#cons + 1] = RunService.Heartbeat:Connect(function()
	local now = os.clock()
	if now - pickAt >= 0.25 then
		pickAt = now
		local plr, char = viewedPlayer()
		local root = char and char:FindFirstChild('HumanoidRootPart')
		local folder = workspace:FindFirstChild('Mobs')
		if not plr or not root or not folder then
			if api.viewing then
				api.viewing = nil
				table.clear(tracked)
				table.clear(hits)
				table.clear(native)
			end
			return
		end
		api.viewing = plr.Name
		local seen = {}
		for _, mob in ipairs(folder:GetChildren()) do
			local mr = mob:IsA('Model') and (mob:FindFirstChild('HumanoidRootPart') or mob.PrimaryPart)
			local ent = mr and mob:FindFirstChild('Entity')
			local hp = ent and (ent:FindFirstChild('HitLives') or ent:FindFirstChild('Health'))
			if hp and (mr.Position - root.Position).Magnitude <= RANGE then
				seen[mob] = true
				local info = tracked[mob]
				if not info or info.hp ~= hp then
					tracked[mob] = { hp = hp, last = hp.Value, root = mr }
				end
			end
		end
		for mob in pairs(tracked) do
			if not seen[mob] then
				tracked[mob] = nil
			end
		end
	end
	if not api.viewing then
		return
	end
	for mob, info in pairs(tracked) do
		local v = info.hp.Value
		if v < info.last then
			onDrop(mob, info, info.last - math.max(v, 0), api.viewing)
		end
		info.last = v
	end
end)

function api.stop()
	api.running = false
	api.viewing = nil
	for _, c in ipairs(cons) do
		c:Disconnect()
	end
	if G.SB2SpectateDamage == api then
		G.SB2SpectateDamage = nil
	end
end

return api
