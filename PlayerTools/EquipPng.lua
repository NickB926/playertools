--[[
	PlayerTools/EquipPng.lua  (equip-png-v1)

	Every time you equip something, saves that item's picture (the game's own icon render of
	the model, textured, transparent background, 420x420) as
	  PlayerTools/EquipPNGs/<Item Name>.png
	Already-saved items are skipped. Read-only: never touches your gear.

	  getgenv().SB2EquipPng.saveCurrent()   -- save everything you have on right now
	  getgenv().SB2EquipPng.unload()
]]
if game:GetService('Players').LocalPlayer.Name ~= 'NickB926' then
	return
end

local VERSION = 'equip-png-v1'
local FOLDER = 'PlayerTools/EquipPNGs'

local G = getgenv()
if type(G.SB2EquipPng) == 'table' and type(G.SB2EquipPng.unload) == 'function' then
	pcall(G.SB2EquipPng.unload)
end

local RS = game:GetService('ReplicatedStorage')
local HttpService = game:GetService('HttpService')
local LP = game:GetService('Players').LocalPlayer
local S = { version = VERSION, alive = true, saved = {} }
G.SB2EquipPng = S
local conns = {}

pcall(function()
	if not isfolder(FOLDER) then
		makefolder(FOLDER)
	end
end)

local function profile()
	local p = RS:FindFirstChild('Profiles')
	return p and p:FindFirstChild(LP.Name)
end

-- Equip slot value = the Value of your inventory entry; the entry's name is the item name.
local function itemNameFor(slotValue)
	local prof = profile()
	local inv = prof and prof:FindFirstChild('Inventory')
	if not inv or not slotValue or slotValue == 0 then
		return nil
	end
	for _, c in ipairs(inv:GetChildren()) do
		if c:IsA('ValueBase') and tonumber(c.Value) == slotValue then
			return c.Name
		end
	end
	return nil
end

local function iconAssetId(itemName)
	local it = RS.Database.Items:FindFirstChild(itemName)
	local icon = it and it:FindFirstChild('Icon')
	local tex = icon and (icon:IsA('Decal') and icon.Texture or (icon:IsA('ValueBase') and icon.Value))
	return tex and tostring(tex):match('(%d+)')
end

local function safeName(n)
	return (tostring(n):gsub('[\\/:*?"<>|]', '_'))
end

local function savePng(itemName)
	if not itemName or S.saved[itemName] then
		return
	end
	local path = FOLDER .. '/' .. safeName(itemName) .. '.png'
	if isfile(path) then
		S.saved[itemName] = path
		return
	end
	local id = iconAssetId(itemName)
	if not id then
		print('[EquipPng] no icon for ' .. itemName)
		return
	end
	local ok, err = pcall(function()
		-- Roblox renders some icons on demand ("Pending"): ask again until it's "Completed".
		local url, state
		for _ = 1, 10 do
			local meta = request({
				Url = 'https://thumbnails.roblox.com/v1/assets?assetIds=' .. id .. '&size=420x420&format=Png&isCircular=false',
				Method = 'GET',
			})
			local okJ, body = pcall(HttpService.JSONDecode, HttpService, meta.Body)
			local d = okJ and body and body.data and body.data[1]
			state = d and d.state or ('http ' .. tostring(meta.StatusCode))
			if d and d.state == 'Completed' and d.imageUrl and d.imageUrl ~= '' then
				url = d.imageUrl
				break
			end
			task.wait(3)
		end
		assert(url, 'thumbnail not ready (' .. tostring(state) .. ')')
		local img = request({ Url = url, Method = 'GET' })
		assert(img.StatusCode == 200 and #img.Body > 100, 'image download failed')
		writefile(path, img.Body)
	end)
	if ok then
		S.saved[itemName] = path
		print('[EquipPng] saved ' .. path)
	else
		print('[EquipPng] ' .. itemName .. ': ' .. tostring(err))
	end
end

-- One download at a time (also stops the same item being fetched twice for Left + Right).
local queue, busy = {}, false
local function pump()
	if busy then
		return
	end
	busy = true
	task.spawn(function()
		while S.alive and #queue > 0 do
			local name = table.remove(queue, 1)
			pcall(savePng, name)
		end
		busy = false
	end)
end

local function onSlot(slot)
	task.spawn(function()
		local name = itemNameFor(tonumber(slot.Value))
		if name and not S.saved[name] and not table.find(queue, name) then
			queue[#queue + 1] = name
			pump()
		end
	end)
end

S.saveCurrent = function()
	local prof = profile()
	local eq = prof and prof:FindFirstChild('Equip')
	if eq then
		for _, slot in ipairs(eq:GetChildren()) do
			if slot:IsA('ValueBase') then
				onSlot(slot)
			end
		end
	end
end

task.spawn(function()
	local prof
	for _ = 1, 60 do
		prof = profile()
		if prof and prof:FindFirstChild('Equip') then
			break
		end
		task.wait(1)
	end
	local eq = prof and prof:FindFirstChild('Equip')
	if not eq or not S.alive then
		return
	end
	local function hook(slot)
		if slot:IsA('ValueBase') then
			conns[#conns + 1] = slot.Changed:Connect(function()
				if S.alive then
					onSlot(slot)
				end
			end)
		end
	end
	for _, slot in ipairs(eq:GetChildren()) do
		hook(slot)
	end
	conns[#conns + 1] = eq.ChildAdded:Connect(function(slot)
		hook(slot)
		onSlot(slot)
	end)
end)

function S.unload()
	S.alive = false
	for _, c in ipairs(conns) do
		pcall(function()
			c:Disconnect()
		end)
	end
end

print('[EquipPng] loaded ' .. VERSION)
return S
