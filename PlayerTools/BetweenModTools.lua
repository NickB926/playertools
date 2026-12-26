--[[
	BetweenModTools.lua — the "Players" tab of AutoBetween.lua (Pyrixl).
	  • Spectate / Spectate (stream) / Inventory: same behaviour as PlayerTools.
	  • Join user: sends the mod command JoinUser;<name>.
	  • Load profile: sends CreateProfile;<name>, which loads the profile of someone who is not in
	    this server, then shows their inventory.
	  • Check ban time: turns the name into a user id and sends GetBanTimeLeft;<id>. The game
	    answers in chat; the answer is copied into the menu.
	  • Ban: sends TotalBanByName;<name>;10y;exploiting after a second confirming click.
	    The game bans ALL of that person's accounts with it, so it refuses yourself, anyone on
	    the whitelist, and names that don't exist on Roblox.
	Loaded by AutoBetween.lua: returns function(ctx) -> api { stop }.
]]
local BAN_LENGTH = '10y'
local BAN_REASON = 'exploiting'
local CONFIRM_SECONDS = 5
local CONFIRM_MIN_GAP = 0.5 -- an accidental fast double-click never bans
local STREAM_Y = 600

return function(ctx)
	local Library, Tab = ctx.Library, ctx.Tab
	local Players, LocalPlayer = ctx.Players, ctx.LocalPlayer
	local isWhitelistedId = ctx.isWhitelistedId
	local runCommand = ctx.runCommand
	local track = ctx.track
	local running = true
	local api = {}

	local function notify(text, seconds)
		-- Shows even with notifications turned off: these all answer a click.
		local gate = rawget(Library, 'IsNotifyEnabled')
		Library.IsNotifyEnabled = nil
		pcall(Library.Notify, Library, text, seconds or 5)
		Library.IsNotifyEnabled = gate
	end
	local function trim(s)
		return (tostring(s or ''):gsub('^%s+', ''):gsub('%s+$', ''):gsub('^@', ''))
	end

	-----------------------------------------------------------------------
	-- Target: the typed name if there is one, otherwise the dropdown pick
	-----------------------------------------------------------------------
	local PickBox = Tab:AddLeftGroupbox('Player')
	local ViewBox = PickBox -- one box: pick a player, then view them
	local ModBox = Tab:AddRightGroupbox('Mod commands')

	local function playerNames()
		local out = {}
		for _, p in ipairs(Players:GetPlayers()) do
			if p ~= LocalPlayer then
				out[#out + 1] = p.Name
			end
		end
		table.sort(out, function(a, b)
			return string.lower(a) < string.lower(b)
		end)
		return out
	end

	local pick = PickBox:AddDropdown('ABModPlayer', {
		Text = 'Player in this server',
		Values = playerNames(),
		AllowNull = true, -- never picks someone by itself
		Searchable = true,
	})
	local typed = PickBox:AddInput('ABModName', {
		Text = 'Or type a username (not in this server)',
		Placeholder = 'Username',
		Default = '',
		AllowEmpty = true,
	})
	local targetLabel = PickBox:AddLabel('Target: nobody')

	local function rawTarget()
		local t = trim(typed.Value)
		if t ~= '' then
			return t
		end
		return trim(pick.Value)
	end
	local function findPlayer(name)
		local low = string.lower(name)
		for _, p in ipairs(Players:GetPlayers()) do
			if string.lower(p.Name) == low then
				return p
			end
		end
		return nil
	end
	local function refreshLabel()
		local t = rawTarget()
		if t == '' then
			targetLabel:SetText('Target: nobody')
		else
			targetLabel:SetText('Target: ' .. t .. (findPlayer(t) and ' (in this server)' or ' (not in this server)'))
		end
	end
	local function refreshList()
		if not running then
			return
		end
		-- The pick is kept when they leave, so someone who runs can still be banned.
		pick:SetValues(playerNames())
		refreshLabel()
	end
	track(Players.PlayerAdded:Connect(function()
		task.defer(refreshList)
	end))
	track(Players.PlayerRemoving:Connect(function()
		task.delay(0.2, refreshList)
	end))

	-----------------------------------------------------------------------
	-- Spectate
	-----------------------------------------------------------------------
	local view = { gen = 0, mode = nil, name = nil }
	local viewToggle, streamToggle

	local function characterOf(name)
		local plr = findPlayer(name)
		local char = plr and plr.Character
		if char and char.Parent then
			return char, plr
		end
		local folder = workspace:FindFirstChild('Characters')
		local alt = plr and folder and folder:FindFirstChild(plr.Name)
		return alt, plr
	end
	local function isAlive(char)
		if not (char and char.Parent and char:FindFirstChild('HumanoidRootPart')) then
			return false
		end
		local ent = char:FindFirstChild('Entity')
		local health = ent and ent:FindFirstChild('Health')
		if health then
			local ok, v = pcall(function()
				return health.Value
			end)
			return ok and type(v) == 'number' and v > 0
		end
		local hum = char:FindFirstChildOfClass('Humanoid')
		return ent ~= nil or (hum ~= nil and hum.Health > 0)
	end
	local function lookAt(char)
		local cam = workspace.CurrentCamera
		local subject = char and (char:FindFirstChildOfClass('Humanoid') or char:FindFirstChild('HumanoidRootPart') or char:FindFirstChild('Head'))
		if cam and subject then
			pcall(function()
				if cam.CameraType ~= Enum.CameraType.Custom then
					cam.CameraType = Enum.CameraType.Custom
				end
				cam.CameraSubject = subject
			end)
		end
	end
	local function streamAround(pos)
		task.spawn(function()
			pcall(function()
				LocalPlayer:RequestStreamAroundAsync(pos, 40)
			end)
		end)
	end
	local function endView()
		if view.mode == nil then
			return
		end
		view.gen += 1
		view.mode, view.name = nil, nil
		local char = LocalPlayer.Character
		local hrp = char and char:FindFirstChild('HumanoidRootPart')
		if hrp then
			pcall(function()
				LocalPlayer.ReplicationFocus = hrp
			end)
			streamAround(hrp.Position)
		end
		lookAt(char)
		ctx.setRendering(false) -- back to what the FPS boost setting says
	end
	local function togglesOff()
		viewToggle:SetValue(false)
		streamToggle:SetValue(false)
	end

	local function startView(mode)
		local want = rawTarget()
		local plr = want ~= '' and findPlayer(want) or nil
		if not plr or plr == LocalPlayer then
			notify(want == '' and 'Pick a player first' or (want .. ' is not in this server'))
			task.defer(togglesOff)
			return
		end
		view.gen += 1
		view.mode, view.name = mode, plr.Name
		local gen, name = view.gen, plr.Name
		ctx.setRendering(true) -- the FPS boost turns the 3D world off; you'd see nothing

		task.spawn(function()
			if mode == 'stream' then
				local mine = LocalPlayer.Character
				local myHrp = mine and mine:FindFirstChild('HumanoidRootPart')
				local tChar = characterOf(name)
				local tHrp = tChar and tChar:FindFirstChild('HumanoidRootPart')
				if not myHrp or not tHrp then
					notify("Can't stream " .. name .. ": your character or theirs isn't loaded")
					togglesOff()
					return
				end
				-- hop above them so their area loads, then straight back
				local home = myHrp.CFrame
				local function moveTo(cf)
					pcall(function()
						myHrp.AssemblyLinearVelocity = Vector3.zero
						myHrp.AssemblyAngularVelocity = Vector3.zero
						myHrp.CFrame = cf
					end)
				end
				moveTo(CFrame.new(tHrp.Position + Vector3.new(0, STREAM_Y, 0)))
				pcall(function()
					LocalPlayer.ReplicationFocus = tHrp
				end)
				streamAround(tHrp.Position)
				task.wait(0.4)
				if myHrp.Parent then
					moveTo(home)
				end
			end
			if view.gen ~= gen then
				return
			end
			notify((mode == 'stream' and 'Stream spectating ' or 'Spectating ') .. name)
			local waiting, lastPull = false, 0
			while running and view.gen == gen do
				local char, live = characterOf(name)
				if not live then
					notify(name .. ' left the server; spectate off')
					togglesOff()
					return
				end
				local hrp = char and char:FindFirstChild('HumanoidRootPart')
				if isAlive(char) then
					if waiting then
						waiting = false
						notify('Spectating ' .. name .. ' again', 3)
					end
				elseif not waiting then
					waiting = true
					notify(name .. ' died or is out of range; waiting for them...', 4)
				end
				lookAt(char)
				if hrp then
					if mode == 'stream' and LocalPlayer.ReplicationFocus ~= hrp then
						pcall(function()
							LocalPlayer.ReplicationFocus = hrp
						end)
					end
					if (mode == 'stream' or waiting) and os.clock() - lastPull >= 2.5 then
						lastPull = os.clock()
						streamAround(hrp.Position)
					end
				end
				task.wait(0.1)
			end
		end)
	end

	viewToggle = ViewBox:AddToggle('ABViewPlayer', { Text = 'Spectate' })
	streamToggle = ViewBox:AddToggle('ABViewPlayerStream', {
		Text = 'Spectate (stream)',
		Tooltip = 'For players far away: hops 600 studs above them so their area loads, comes straight back, then keeps viewing them. The area around you may unload meanwhile, so avoid it mid-run.',
	})
	viewToggle:OnChanged(function(on)
		if on then
			streamToggle:SetValue(false)
			startView('view')
		elseif view.mode == 'view' then
			endView()
		end
	end)
	streamToggle:OnChanged(function(on)
		if on then
			viewToggle:SetValue(false)
			startView('stream')
		elseif view.mode == 'stream' then
			endView()
		end
	end)

	-----------------------------------------------------------------------
	-- Inventory: points the game's own inventory menu at their profile
	-----------------------------------------------------------------------
	local invToggle
	local invName
	local loadedAs = {} -- what you typed -> the name their profile came under (reset names)
	local function profileOf(name)
		local folder = ctx.ReplicatedStorage:FindFirstChild('Profiles')
		local low = string.lower(name)
		low = loadedAs[low] or low
		for _, profile in ipairs(folder and folder:GetChildren() or {}) do
			if string.lower(profile.Name) == low and profile:FindFirstChild('Inventory') then
				return profile
			end
		end
		return nil
	end
	local function pointInventoryAt(profile)
		if not profile then
			return false
		end
		local ok, done = pcall(function()
			local ui = ctx.getInventoryUI()
			-- InventoryLagFix wraps GetInventoryData; the profile lives on the game's original.
			local fix = ctx.G.SB2InvFixOrig
			local get = type(fix) == 'table' and fix.GetInventoryData or ui.GetInventoryData
			if typeof(debug.getupvalue(get, 2)) ~= 'Instance' then
				return false -- the game changed this function: leave it alone
			end
			debug.setupvalue(get, 2, profile)
			return debug.getupvalue(get, 2) == profile
		end)
		return ok and done == true
	end
	local function ownInventory()
		if invName then
			invName = nil
			if not pointInventoryAt(profileOf(LocalPlayer.Name)) then
				notify('Could not switch the inventory back to yours. Rejoin to fix it.', 10)
			end
		end
	end
	local function startInventory()
		local want = rawTarget()
		local plr = want ~= '' and findPlayer(want) or nil
		local profile = want ~= '' and plr ~= LocalPlayer and string.lower(want) ~= string.lower(LocalPlayer.Name) and profileOf(want)
		if not profile then
			notify(want == '' and 'Pick a player first' or ('No inventory for ' .. want .. ' (if they are not in this server, press Load profile first)'))
		elseif pointInventoryAt(profile) then
			invName = profile.Name
			notify('Open (or reopen) your inventory in-game to see ' .. profile.Name .. "'s items")
			return
		else
			notify("Inventory viewing isn't ready yet, try again in a few seconds")
		end
		task.defer(function()
			invToggle:SetValue(false)
		end)
	end
	invToggle = ViewBox:AddToggle('ABViewInventory', {
		Text = 'Inventory',
		Tooltip = 'Your in-game inventory menu shows their items until you turn this off.',
	})
	invToggle:OnChanged(function(on)
		if on then
			startInventory()
		else
			ownInventory()
		end
	end)
	track(Players.PlayerRemoving:Connect(function(plr)
		if invName and plr.Name == invName then
			notify(plr.Name .. ' left; the inventory is back to yours')
			invToggle:SetValue(false)
		end
	end))

	-----------------------------------------------------------------------
	-- Mod commands
	-----------------------------------------------------------------------
	-- Letters, digits and _ only: a ; , or @ would change what the command does.
	local function validName(name)
		if name:match('^roblox_user_%d+$') then -- Roblox reset their name: longer than 20
			return true
		end
		return #name >= 3 and #name <= 20 and name:match('^[%w_]+$') ~= nil
	end

	ModBox:AddButton('Join user', function()
		local name = rawTarget()
		if name == '' then
			return notify('Pick or type a username first')
		elseif not validName(name) then
			return notify('"' .. name .. '" is not a valid username')
		elseif findPlayer(name) then
			return notify(name .. ' is already in this server')
		end
		local ok, err = runCommand('JoinUser;' .. name)
		notify(ok and ('Sent JoinUser;' .. name) or ('Join failed: ' .. tostring(err)))
	end)

	-- CreateProfile puts the player's profile in ReplicatedStorage.Profiles, where Inventory finds it.
	local profileButton
	local loadingProfile = false
	profileButton = ModBox:AddButton({
		Text = 'Load profile',
		Tooltip = 'Sends CreateProfile for someone who is not in this server, then shows their items in your inventory menu.',
		Func = function()
			if loadingProfile then
				return
			end
			local raw = rawTarget()
			if raw == '' then
				return notify('Pick or type a username first')
			elseif not validName(raw) then
				return notify('"' .. raw .. '" is not a valid username')
			elseif string.lower(raw) == string.lower(LocalPlayer.Name) then
				return notify("That's you, your profile is already loaded")
			end
			local function show()
				if invToggle.Value then
					startInventory()
				else
					invToggle:SetValue(true)
				end
			end
			if profileOf(raw) then -- in this server, or loaded before
				return show()
			end
			loadingProfile = true
			profileButton.Text = 'Loading ' .. raw .. '...'
			local answer
			local con
			local function finish(text)
				if con then
					con:Disconnect()
				end
				loadingProfile = false
				if running then
					profileButton.Text = 'Load profile'
					if text then
						notify(text, 8)
					end
				end
			end
			local id, name
			pcall(function()
				id = Players:GetUserIdFromNameAsync(raw)
				name = Players:GetNameFromUserIdAsync(id)
			end)
			if not (id and name and validName(name)) then
				return finish('Could not find "' .. raw .. '" on Roblox. Nothing was sent.')
			end
			con = ctx.ReplicatedStorage.Event.OnClientEvent:Connect(function(kind, data)
				if kind ~= 'UI' or type(data) ~= 'table' or data[1] ~= 'Chat' then
					return
				end
				for k = 3, 6 do -- 2 is the kind of line
					local low = type(data[k]) == 'string' and string.lower(data[k]) or ''
					if string.find(low, string.lower(name), 1, true) or string.find(low, 'profile', 1, true) then
						answer = data[k]
					end
				end
			end)
			local started, profile
			for _, who in ipairs({ name, string.format('%d', id) }) do -- by name, then by id
				local ok, err = runCommand('CreateProfile;' .. who)
				if not ok then
					return finish('Load profile failed to send: ' .. tostring(err))
				end
				started = os.clock()
				while running and not profile and os.clock() - started < 8 do
					task.wait(0.1)
					profile = profileOf(name) or profileOf(string.format('%d', id)) or profileOf(raw)
				end
				if profile or not running then
					break
				end
			end
			if profile then
				loadedAs[string.lower(raw)] = string.lower(profile.Name)
			end
			if not running then
				return finish()
			elseif not profile then
				return finish('No profile came for ' .. name .. (answer and ('. The game said: ' .. answer) or '. Look in the game chat.'))
			end
			local count = -1 -- a big inventory arrives in pieces
			while running and os.clock() - started < 20 do
				local now = #profile.Inventory:GetChildren()
				if now == count then
					break
				end
				count = now
				task.wait(0.5)
			end
			finish(name .. "'s profile is loaded (" .. #profile.Inventory:GetChildren() .. ' items)')
			if running and string.lower(rawTarget()) == string.lower(raw) then
				show()
			end
		end,
	})

	-- GetBanTimeLeft only takes a user id. The server answers with a chat line,
	-- Event('UI', { 'Chat', 'ImageAndText', 'NickB925 is not banned!', <image> }).
	local banTimeButton, banTimeLabel
	local checking = false
	banTimeButton = ModBox:AddButton('Check ban time', function()
		if checking then
			return
		end
		local raw = rawTarget()
		if raw == '' then
			return notify('Pick or type a username first')
		elseif not validName(raw) then
			return notify('"' .. raw .. '" is not a valid username')
		end
		checking = true
		banTimeButton.Text = 'Checking ' .. raw .. '...'
		local function finish(text)
			checking = false
			if not running then
				return
			end
			banTimeButton.Text = 'Check ban time'
			banTimeLabel:SetText(text)
			notify(text, 8)
		end
		local live = findPlayer(raw)
		local id, name = live and live.UserId, live and live.Name or raw
		if not live then
			pcall(function()
				id = Players:GetUserIdFromNameAsync(raw)
				name = Players:GetNameFromUserIdAsync(id)
			end)
		end
		if not id then
			return finish('Could not find "' .. raw .. '" on Roblox')
		end
		-- A banned player gets several lines, and not all of them hold the name
		-- ("Banned by 360470140!"), so keep every ban line and wait a moment for the rest.
		local lines, firstAt = {}, nil
		local con = ctx.ReplicatedStorage.Event.OnClientEvent:Connect(function(kind, data)
			if kind ~= 'UI' or type(data) ~= 'table' or data[1] ~= 'Chat' then
				return
			end
			for k = 2, 6 do
				local text = data[k]
				local low = type(text) == 'string' and string.lower(text) or ''
				if string.find(low, string.lower(name), 1, true)
					or string.find(low, tostring(id), 1, true)
					or string.find(low, '%f[%a]ban')
					or (firstAt and k > 2 and string.find(low, '%d'))
				then
					lines[#lines + 1] = text
					firstAt = firstAt or os.clock()
				end
			end
		end)
		local ok, err = runCommand('GetBanTimeLeft;' .. string.format('%d', id))
		local started = os.clock()
		while ok and running and os.clock() - started < 6 and not (firstAt and os.clock() - firstAt > 1) do
			task.wait(0.1)
		end
		con:Disconnect()
		if not ok then
			return finish('Check failed to send: ' .. tostring(err))
		elseif #lines == 0 then
			return finish('No answer for ' .. name .. ' (' .. id .. '). Look in the game chat.')
		end
		local answer = table.concat(lines, '\n')
		local byId = string.match(answer, '[Bb]anned by (%d+)')
		if byId then
			local okBy, by = pcall(Players.GetNameFromUserIdAsync, Players, tonumber(byId))
			if okBy then
				answer = string.gsub(answer, byId, by .. ' (' .. byId .. ')', 1)
			end
		end
		if not string.find(string.lower(answer), string.lower(name), 1, true) then
			answer = name .. ': ' .. answer
		end
		finish(answer)
	end)
	banTimeLabel = ModBox:AddLabel('Ban time: type or pick a name, then check')

	local banButton
	local armed -- { raw, name, at }
	local busy = false
	local function disarm()
		armed = nil
		if banButton then
			banButton.Text = 'Ban ' .. BAN_LENGTH .. ' (' .. BAN_REASON .. ')'
		end
	end

	banButton = ModBox:AddButton('Ban', function()
		if busy then
			return
		end
		local raw = rawTarget()
		if armed and armed.raw == raw and os.clock() - armed.at <= CONFIRM_SECONDS then
			if os.clock() - armed.at < CONFIRM_MIN_GAP then
				return
			end
			local name = armed.name
			disarm()
			local cmd = ('TotalBanByName;%s;%s;%s'):format(name, BAN_LENGTH, BAN_REASON)
			local ok, err = runCommand(cmd)
			notify(ok and ('Sent ' .. cmd) or ('Ban failed to send: ' .. tostring(err)), 8)
			return
		end

		disarm()
		if raw == '' then
			return notify('Pick or type a username first')
		elseif not validName(raw) then
			return notify('"' .. raw .. '" is not a valid username')
		end
		busy = true
		banButton.Text = 'Checking ' .. raw .. '...'
		local live = findPlayer(raw)
		local id, name = live and live.UserId, live and live.Name
		if not live then
			pcall(function()
				id = Players:GetUserIdFromNameAsync(raw)
				name = Players:GetNameFromUserIdAsync(id)
			end)
		end
		busy = false
		disarm()
		if not running then
			return
		elseif rawTarget() ~= raw then
			return notify('Target changed, click Ban again')
		elseif not (id and name and validName(name)) then
			return notify('Could not find "' .. raw .. '" on Roblox. Nothing was sent.')
		elseif id == LocalPlayer.UserId then
			return notify("That's you. Nothing was sent.")
		elseif isWhitelistedId(id) then
			return notify(name .. ' is on your whitelist. Nothing was sent.', 8)
		end
		local mine = { raw = raw, name = name, at = os.clock() }
		armed = mine
		banButton.Text = 'Click again to ban ' .. name
		task.delay(CONFIRM_SECONDS, function()
			if armed == mine then
				disarm()
			end
		end)
	end)
	disarm()
	ModBox:AddLabel('Bans every account they own. Click once to check the name, then again within ' .. CONFIRM_SECONDS .. 's to send.')

	-----------------------------------------------------------------------
	pick:OnChanged(function(v)
		disarm()
		if trim(v) ~= '' and trim(typed.Value) ~= '' then
			typed:SetValue('') -- the latest choice wins
		end
		refreshLabel()
		-- already viewing someone: follow the new pick
		if trim(v) ~= '' then
			if view.mode and view.name ~= v then
				startView(view.mode)
			end
			if invName and invName ~= v then
				startInventory()
			end
		end
	end)
	typed:OnChanged(function()
		disarm()
		refreshLabel()
	end)

	function api.stop()
		if not running then
			return
		end
		disarm()
		endView()
		ownInventory()
		running = false
	end
	return api
end
