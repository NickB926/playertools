--[[
	BlessReroll — auto reroll at the Ancient Shrine until a chosen blessing is rolled.
	Panel is its own ScreenGui: pops up when the shrine opens, or open it any time from
	PlayerTools > Inventory > Blessing reroll. Rolling does not need the shrine menu open.
	Pick one or more blessings, press Start. It presses Reroll Blessing (same server call as the button)
	until the ROLLED slot shows one of them, then stops. With Auto-accept ON it then accepts that roll
	(same call as Accept → Yes); "Bless → 100%" accepts only after the potential step finishes.
	Stops on: target rolled, weapon changed, runes ran out, server not answering.
	Settings: PlayerTools/bless_reroll.json
]]

local BUILD = 'bless-reroll-v6' -- v6: optional auto-accept (ConfirmBlessing) + rolls with the shrine menu closed
-- (own panel: PlayerTools > Inventory > Blessing reroll > Open panel, or getgenv().SB2BlessRerollToggle())
-- v5: pick any weapon in your inventory (not just the equipped one)
-- v4 -- v4: "Bless → 100%" = roll to a ticked blessing, then potential to 100% / pity
-- v3: pity stops after the 151st roll (payout), not at 150
-- v2: "Reroll potential" button: rerolls only the potential of the ROLLED blessing until it is at
-- least X%, or the pity roll lands (counter hits Blessings.PotentialPity, 150). Never accepts.
local G = getgenv()
if type(G.SB2BlessRerollUnload) == 'function' then
	pcall(G.SB2BlessRerollUnload)
end

local Players = game:GetService('Players')
local RS = game:GetService('ReplicatedStorage')
local HttpService = game:GetService('HttpService')
local UIS = game:GetService('UserInputService')
local LP = Players.LocalPlayer

local SAVE = 'PlayerTools/bless_reroll.json'
local ROLL_GAP = 0.15 -- seconds between rerolls

local conns = {}
local alive = true
local function track(c)
	conns[#conns + 1] = c
	return c
end

local settings = { targets = {}, minPot = 90, autoAccept = true }
pcall(function()
	if isfile(SAVE) then
		local t = HttpService:JSONDecode(readfile(SAVE))
		if type(t) == 'table' and type(t.targets) == 'table' then
			settings.targets = t.targets
		end
		if type(t) == 'table' and tonumber(t.minPot) then
			settings.minPot = tonumber(t.minPot)
		end
		if type(t) == 'table' and type(t.autoAccept) == 'boolean' then
			settings.autoAccept = t.autoAccept
		end
	end
end)
local function save()
	pcall(function()
		writefile(SAVE, HttpService:JSONEncode(settings))
	end)
end

local function blessingsLib()
	local lib = RS:FindFirstChild('Shared')
	lib = lib and lib:FindFirstChild('Library')
	lib = lib and lib:FindFirstChild('Blessings')
	if not lib then
		return nil
	end
	local ok, B = pcall(require, lib)
	return ok and type(B) == 'table' and B or nil
end

local function profile()
	local p = RS:FindFirstChild('Profiles')
	return p and p:FindFirstChild(LP.Name)
end

local function rightItem()
	local prof = profile()
	local right = prof and prof:FindFirstChild('Equip') and prof.Equip:FindFirstChild('Right')
	if not right then
		return nil
	end
	local m = RS:FindFirstChild('CardinalClient')
	m = m and m:FindFirstChild('MainModule')
	m = m and m:FindFirstChild('Services')
	m = m and m:FindFirstChild('UI')
	m = m and m:FindFirstChild('Inventory')
	if not m then
		return nil
	end
	local ok, Inv = pcall(require, m)
	if not ok or type(Inv.GetItemById) ~= 'function' then
		return nil
	end
	local ok2, item = pcall(Inv.GetItemById, right.Value)
	return ok2 and item or nil
end

-- Picked weapon (any inventory copy, by its unique Value id); nil = the equipped right weapon.
local pickedId = nil
local function pickedItem()
	if pickedId == nil then
		return nil
	end
	local prof = profile()
	local inv = prof and prof:FindFirstChild('Inventory')
	if not inv then
		return nil
	end
	for _, c in ipairs(inv:GetChildren()) do
		if c.Value == pickedId then
			return c
		end
	end
	return nil
end
local function targetItem()
	if pickedId ~= nil then
		return pickedItem()
	end
	return rightItem()
end

local function runes()
	local prof = profile()
	local v = prof and prof:GetAttribute('Catalyst_Runes')
	if v == nil then
		v = LP:GetAttribute('Catalyst_Runes')
	end
	return tonumber(v) or 0
end

local function blessName(B, id)
	local d = B and B.Listed and B.Listed[tonumber(id) or id]
	return d and d.Name or ('#' .. tostring(id))
end

local function notify(msg)
	warn('[BlessReroll] ' .. msg)
	pcall(function()
		local lib = G.Library
		if lib and type(lib.Notify) == 'function' then
			lib:Notify(msg, 6)
		end
	end)
end

-- Accept the pending (rolled) blessing: same server call as the shrine's Accept → Yes.
-- Returns true once the weapon's current blessing is the rolled one.
local function acceptRolled(item, id)
	if not item then
		return false
	end
	local ok = pcall(function()
		RS.Event:FireServer('Shop', { 'ConfirmBlessing', item })
	end)
	if not ok then
		return false
	end
	local deadline = os.clock() + 4
	while os.clock() < deadline do
		local cur = item:GetAttribute('BlessingID')
		local pend = item:GetAttribute('_BlessingID')
		if tostring(cur) == tostring(id) and (pend == nil or tonumber(pend) == 0) then
			return true
		end
		task.wait(0.1)
	end
	return tostring(item:GetAttribute('BlessingID')) == tostring(id)
end

-- ---------------------------------------------------------------- UI
local gui, panel, statusLbl, startBtn, listFrame, potBtn, potBox, comboBtn, acceptBtn
local running = false
local rolls = 0

local function setStatus(t)
	if statusLbl then
		statusLbl.Text = t
	end
end

local function styleBtn(b, on)
	b.BackgroundColor3 = on and Color3.fromRGB(70, 140, 90) or Color3.fromRGB(45, 45, 52)
end

local function anyTarget()
	for _, v in pairs(settings.targets) do
		if v then
			return true
		end
	end
	return false
end

local function isTarget(id)
	return id ~= nil and settings.targets[tostring(id)] == true
end

local stopReason = nil
local function stop(reason)
	if running then
		running = false
		stopReason = reason
	end
	G.SB2BlessRerollRunning = false
	if startBtn then
		startBtn.Text = 'Start'
		styleBtn(startBtn, false)
	end
	if potBtn then
		potBtn.Text = 'Reroll potential'
		styleBtn(potBtn, false)
	end
	if comboBtn then
		comboBtn.Text = 'Bless → 100% potential'
		styleBtn(comboBtn, false)
	end
	if reason then
		setStatus(reason)
	end
end

-- Accept (if Auto-accept is on) and report. Returns the status text.
local function finishHit(item, id, pot, what)
	local B = blessingsLib()
	local label = ('%s (potential %.0f%%)'):format(blessName(B, id), (tonumber(pot) or 0) * 100)
	if not settings.autoAccept then
		notify(what .. ': ' .. label .. ' — left unaccepted')
		return what .. ': ' .. label .. '. Not accepted (Auto-accept is off).'
	end
	if acceptRolled(item, id) then
		notify(what .. ': ' .. label .. ' — ACCEPTED')
		return what .. ': ' .. label .. '. Accepted.'
	end
	notify(what .. ': ' .. label .. ' — accept did not go through, accept by hand')
	return what .. ': ' .. label .. '. Accept did not go through, accept it at the shrine.'
end

local function rollLoop(acceptOnHit)
	local B = blessingsLib()
	local item = targetItem()
	if not item then
		stop(pickedId and 'Picked weapon is gone from your inventory.' or 'No weapon in the right slot.')
		return
	end
	local startId = item
	rolls = 0
	local pending = item:GetAttribute('_BlessingID')
	if isTarget(pending) then
		if acceptOnHit then
			stop(finishHit(item, pending, item:GetAttribute('_BlessingPotential'), 'Already rolled'))
		else
			stop(('Rolled slot already has %s — not rerolling over it.'):format(blessName(B, pending)))
		end
		return true
	end
	local misses = 0
	while running and alive do
		local now = targetItem()
		if now ~= startId then
			stop(('Stopped: weapon changed (%d rolls).'):format(rolls))
			return
		end
		local before = runes()
		if before <= 0 then
			stop(('Stopped: out of Catalyst Runes (%d rolls).'):format(rolls))
			return
		end
		local ok, id, pot = pcall(function()
			return RS.Function:InvokeServer('Shop', { 'RerollBlessing', item })
		end)
		if not running then
			break
		end
		task.wait(0.05)
		local gotId = item:GetAttribute('_BlessingID')
		local gotPot = item:GetAttribute('_BlessingPotential')
		if ok and type(id) == 'number' then
			gotId = id
			gotPot = pot or gotPot
		end
		-- success = server sent the roll back, or runes went down
		if not ok or (id == nil and runes() >= before) then
			misses += 1
			if misses >= 3 then
				stop(('Stopped: reroll not going through (%s). %d rolls.%s'):format(ok and 'no answer' or tostring(id), rolls, (pickedId and rolls == 0) and ' The server may only accept your equipped weapon — equip it or pick "Equipped".' or ''))
				return
			end
		else
			misses = 0
			rolls += 1
		end
		setStatus(('Roll %d: %s (%.0f%%) — runes %d'):format(rolls, blessName(B, gotId), (tonumber(gotPot) or 0) * 100, runes()))
		if isTarget(gotId) then
			if acceptOnHit then
				stop(finishHit(item, gotId, gotPot, ('GOT after %d rolls'):format(rolls)))
			else
				stop(('GOT %s (potential %.0f%%) after %d rolls.'):format(blessName(B, gotId), (tonumber(gotPot) or 0) * 100, rolls))
			end
			return true
		end
		task.wait(ROLL_GAP)
	end
	if stopReason == nil then
		setStatus(('Stopped (%d rolls).'):format(rolls))
	end
end

-- Reroll only the potential of the pending (rolled) blessing.
local function potLoop(goalOverride)
	local B = blessingsLib()
	local item = targetItem()
	if not item then
		stop(pickedId and 'Picked weapon is gone from your inventory.' or 'No weapon in the right slot.')
		return
	end
	local pendingId = item:GetAttribute('_BlessingID')
	if pendingId == nil or tonumber(pendingId) == 0 then
		stop('No rolled blessing to reroll potential on. Roll a blessing first.')
		return
	end
	local goal = math.clamp((tonumber(goalOverride) or tonumber(settings.minPot) or 90) / 100, 0, 1)
	local pityMax = tonumber(B and B.PotentialPity) or 150
	local pot0 = tonumber(item:GetAttribute('_BlessingPotential')) or 0
	if pot0 >= goal then
		stop(finishHit(item, pendingId, pot0, ('Already at goal %.0f%%'):format(goal * 100)))
		return
	end
	local startItem = item
	rolls = 0
	local misses = 0
	while running and alive do
		if targetItem() ~= startItem then
			stop(('Stopped: weapon changed (%d rolls).'):format(rolls))
			return
		end
		local before = runes()
		if before <= 0 then
			stop(('Stopped: out of Catalyst Runes (%d rolls).'):format(rolls))
			return
		end
		local pityBefore = tonumber(item:GetAttribute('BlessingPotentialPity')) or 0
		local ok, id, pot = pcall(function()
			return RS.Function:InvokeServer('Shop', { 'RerollBlessingPotential', item })
		end)
		if not running then
			break
		end
		task.wait(0.05)
		local gotId = item:GetAttribute('_BlessingID')
		local gotPot = tonumber(item:GetAttribute('_BlessingPotential')) or 0
		if ok and type(pot) == 'number' then
			gotPot = pot
		end
		if not ok or (id == nil and pot == nil and runes() >= before) then
			misses += 1
			if misses >= 3 then
				stop(('Stopped: potential reroll not going through (%s). %d rolls.'):format(ok and 'no answer' or tostring(id), rolls))
				return
			end
		else
			misses = 0
			rolls += 1
		end
		local pity = tonumber(item:GetAttribute('BlessingPotentialPity')) or 0
		setStatus(('Potential roll %d: %.0f%% (goal %.0f%%) — pity %d/%d — runes %d'):format(rolls, gotPot * 100, goal * 100, pity, pityMax, runes()))
		if tostring(gotId) ~= tostring(pendingId) then
			stop(('Stopped: rolled blessing changed to %s (%d rolls).'):format(blessName(B, gotId), rolls))
			return
		end
		if gotPot >= goal then
			stop(finishHit(item, gotId, gotPot, ('Potential goal hit after %d rolls'):format(rolls)))
			return
		end
		-- Pity: at 150/150 the NEXT roll (the 151st) is the max-potential payout, so keep going
		-- through 150 and stop once that payout roll lands (counter drops back from the cap).
		if pityBefore >= pityMax and pity < pityBefore then
			stop(finishHit(item, gotId, gotPot, ('Pity paid out (roll %d)'):format(rolls)))
			return
		end
		task.wait(ROLL_GAP)
	end
	if stopReason == nil then
		setStatus(('Stopped (%d rolls).'):format(rolls))
	end
end

local function startPot()
	if running then
		stop(('Stopped by you (%d rolls).'):format(rolls))
		return
	end
	running = true
	G.SB2BlessRerollRunning = true
	stopReason = nil
	potBtn.Text = 'Stop'
	styleBtn(potBtn, true)
	setStatus('Rerolling potential…')
	task.spawn(function()
		local ok, err = pcall(potLoop)
		if not ok then
			stop('Error: ' .. tostring(err))
		end
	end)
end

-- One click: roll to a ticked blessing (not accepted), then reroll that blessing's potential
-- until 100% (the 151st roll pays out 100% through pity). Never accepts.
local function startCombo()
	if running then
		stop(('Stopped by you (%d rolls).'):format(rolls))
		return
	end
	if not anyTarget() then
		setStatus('Pick at least one blessing first.')
		return
	end
	running = true
	G.SB2BlessRerollRunning = true
	stopReason = nil
	comboBtn.Text = 'Stop'
	styleBtn(comboBtn, true)
	setStatus('Step 1/2: rolling for the blessing…')
	task.spawn(function()
		local ok, got = pcall(rollLoop, false)
		if not ok then
			stop('Error: ' .. tostring(got))
			return
		end
		if got ~= true then
			return -- stopped (runes, menu closed, you pressed Stop…); status already says why
		end
		local blessRolls = rolls
		local first = stopReason
		task.wait(0.3)
		running = true
		G.SB2BlessRerollRunning = true
		stopReason = nil
		comboBtn.Text = 'Stop'
		styleBtn(comboBtn, true)
		setStatus('Step 2/2: rerolling potential to 100%…')
		local ok2, err2 = pcall(potLoop, 100)
		if not ok2 then
			stop('Error: ' .. tostring(err2))
			return
		end
		if stopReason then
			setStatus(('%s (blessing took %d rolls)'):format(stopReason, blessRolls))
		end
	end)
end

local function start()
	if running then
		stop(('Stopped by you (%d rolls).'):format(rolls))
		return
	end
	if not anyTarget() then
		setStatus('Pick at least one blessing first.')
		return
	end
	running = true
	G.SB2BlessRerollRunning = true
	stopReason = nil
	startBtn.Text = 'Stop'
	styleBtn(startBtn, true)
	setStatus('Rolling…')
	task.spawn(function()
		local ok, err = pcall(rollLoop, true)
		if not ok then
			stop('Error: ' .. tostring(err))
		end
	end)
end

local function buildPanel(target)
	if panel then
		panel:Destroy()
	end
	gui = target
	local B = blessingsLib()
	panel = Instance.new('Frame')
	panel.Name = 'SB2BlessReroll'
	panel.Size = UDim2.fromOffset(250, 500)
	panel.Position = UDim2.new(1, -270, 0.5, -250)
	panel.BackgroundColor3 = Color3.fromRGB(22, 22, 28)
	panel.BackgroundTransparency = 0.08
	panel.BorderSizePixel = 0
	panel.ZIndex = 50
	panel.Active = true
	Instance.new('UICorner', panel).CornerRadius = UDim.new(0, 8)
	local stroke = Instance.new('UIStroke', panel)
	stroke.Color = Color3.fromRGB(90, 90, 110)

	local title = Instance.new('TextLabel')
	title.BackgroundTransparency = 1
	title.Size = UDim2.new(1, -40, 0, 24)
	title.Position = UDim2.fromOffset(8, 4)
	title.Font = Enum.Font.GothamBold
	title.TextSize = 14
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.TextColor3 = Color3.fromRGB(235, 235, 245)
	title.Text = 'Auto reroll to blessing'

	local closeBtn = Instance.new('TextButton')
	closeBtn.Size = UDim2.fromOffset(22, 22)
	closeBtn.Position = UDim2.new(1, -28, 0, 5)
	closeBtn.BorderSizePixel = 0
	closeBtn.Font = Enum.Font.GothamBold
	closeBtn.TextSize = 13
	closeBtn.TextColor3 = Color3.fromRGB(235, 235, 245)
	closeBtn.Text = 'X'
	closeBtn.ZIndex = 53
	styleBtn(closeBtn, false)
	Instance.new('UICorner', closeBtn).CornerRadius = UDim.new(0, 5)
	closeBtn.Parent = panel
	track(closeBtn.MouseButton1Click:Connect(function()
		if gui then
			gui.Enabled = false -- only hides the panel; a running roll keeps going
		end
	end))
	title.ZIndex = 51
	title.Parent = panel

	-- drag by the title
	do
		local dragging, dragStart, startPos
		track(title.InputBegan:Connect(function(i)
			if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
				dragging, dragStart, startPos = true, i.Position, panel.Position
			end
		end))
		track(UIS.InputChanged:Connect(function(i)
			if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
				local d = i.Position - dragStart
				panel.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
			end
		end))
		track(UIS.InputEnded:Connect(function(i)
			if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
				dragging = false
			end
		end))
	end
	title.Active = true

	-- weapon picker: [ search box ] -> results dropdown over the blessing list
	local DBI = RS:FindFirstChild('Database') and RS.Database:FindFirstChild('Items')
	local pickBox = Instance.new('TextBox')
	pickBox.Size = UDim2.new(1, -16, 0, 26)
	pickBox.Position = UDim2.fromOffset(8, 30)
	pickBox.BackgroundColor3 = Color3.fromRGB(30, 30, 38)
	pickBox.BorderSizePixel = 0
	pickBox.Font = Enum.Font.Gotham
	pickBox.TextSize = 12
	pickBox.TextXAlignment = Enum.TextXAlignment.Left
	pickBox.TextColor3 = Color3.fromRGB(240, 240, 240)
	pickBox.PlaceholderColor3 = Color3.fromRGB(150, 150, 165)
	pickBox.ClearTextOnFocus = true
	pickBox.ZIndex = 52
	Instance.new('UICorner', pickBox).CornerRadius = UDim.new(0, 6)
	Instance.new('UIPadding', pickBox).PaddingLeft = UDim.new(0, 6)
	pickBox.Parent = panel
	local results = Instance.new('ScrollingFrame')
	results.Size = UDim2.new(1, -16, 0, 160)
	results.Position = UDim2.fromOffset(8, 58)
	results.BackgroundColor3 = Color3.fromRGB(18, 18, 24)
	results.BorderSizePixel = 0
	results.ScrollBarThickness = 5
	results.AutomaticCanvasSize = Enum.AutomaticSize.Y
	results.CanvasSize = UDim2.new()
	results.Visible = false
	results.ZIndex = 60
	results.Parent = panel
	Instance.new('UIListLayout', results).Padding = UDim.new(0, 2)
	local function itemLabel(c)
		local up = c:FindFirstChild('Upgrade')
		local b = c:GetAttribute('BlessingID')
		local t = c.Name .. (up and (' +' .. tostring(up.Value)) or '')
		if b and tonumber(b) and tonumber(b) ~= 0 then
			t = t .. ' [' .. blessName(B, b) .. ']'
		end
		return t
	end
	local function showPicked()
		if pickedId == nil then
			pickBox.PlaceholderText = 'Weapon: equipped (type to pick another)'
		else
			local c = pickedItem()
			pickBox.PlaceholderText = 'Weapon: ' .. (c and itemLabel(c) or 'gone') .. '  (type to change)'
		end
		pickBox.Text = ''
	end
	local function addResult(text, onClick)
		local r = Instance.new('TextButton')
		r.Size = UDim2.new(1, -6, 0, 20)
		r.BorderSizePixel = 0
		r.Font = Enum.Font.Gotham
		r.TextSize = 12
		r.TextXAlignment = Enum.TextXAlignment.Left
		r.TextColor3 = Color3.fromRGB(225, 225, 235)
		r.Text = '  ' .. text
		r.ZIndex = 61
		styleBtn(r, false)
		track(r.MouseButton1Click:Connect(onClick))
		r.Parent = results
	end
	local function refreshResults()
		for _, c in ipairs(results:GetChildren()) do
			if c:IsA('TextButton') then
				c:Destroy()
			end
		end
		local q = pickBox.Text:lower()
		if q == '' then
			results.Visible = false
			return
		end
		addResult('Equipped weapon', function()
			if running then return end
			pickedId = nil
			results.Visible = false
			showPicked()
		end)
		local prof = profile()
		local inv = prof and prof:FindFirstChild('Inventory')
		local n = 0
		for _, c in ipairs(inv and inv:GetChildren() or {}) do
			if c.Name:lower():find(q, 1, true) then
				local d = DBI and DBI:FindFirstChild(c.Name)
				local ty = d and d:FindFirstChild('Type')
				if ty and ty.Value == 'Weapon' then
					n += 1
					addResult(itemLabel(c), function()
						if running then return end
						pickedId = c.Value
						results.Visible = false
						showPicked()
					end)
					if n >= 40 then
						break
					end
				end
			end
		end
		results.Visible = true
	end
	track(pickBox:GetPropertyChangedSignal('Text'):Connect(refreshResults))
	showPicked()

	listFrame = Instance.new('ScrollingFrame')
	listFrame.Size = UDim2.new(1, -16, 1, -250)
	listFrame.Position = UDim2.fromOffset(8, 62)
	listFrame.BackgroundColor3 = Color3.fromRGB(30, 30, 38)
	listFrame.BorderSizePixel = 0
	listFrame.ScrollBarThickness = 5
	listFrame.AutomaticCanvasSize = Enum.AutomaticSize.Y
	listFrame.CanvasSize = UDim2.new()
	listFrame.ZIndex = 51
	listFrame.Parent = panel
	local layout = Instance.new('UIListLayout', listFrame)
	layout.Padding = UDim.new(0, 2)
	layout.SortOrder = Enum.SortOrder.LayoutOrder

	local entries = {}
	for id, d in pairs(B and B.Listed or {}) do
		entries[#entries + 1] = { id = tostring(id), name = tostring(d.Name or id), curse = string.find(tostring(d.Name), '^Curse') ~= nil }
	end
	table.sort(entries, function(a, b)
		if a.curse ~= b.curse then
			return not a.curse
		end
		return a.name < b.name
	end)
	for i, e in ipairs(entries) do
		local b = Instance.new('TextButton')
		b.Size = UDim2.new(1, -6, 0, 20)
		b.LayoutOrder = i
		b.BorderSizePixel = 0
		b.AutoButtonColor = true
		b.Font = Enum.Font.Gotham
		b.TextSize = 12
		b.TextXAlignment = Enum.TextXAlignment.Left
		b.TextColor3 = e.curse and Color3.fromRGB(230, 170, 170) or Color3.fromRGB(225, 225, 235)
		b.ZIndex = 52
		local function paint()
			local on = settings.targets[e.id] == true
			b.Text = (on and '  [x] ' or '  [ ] ') .. e.name
			styleBtn(b, on)
		end
		paint()
		track(b.MouseButton1Click:Connect(function()
			settings.targets[e.id] = not (settings.targets[e.id] == true) or nil
			save()
			paint()
		end))
		b.Parent = listFrame
	end
	if #entries == 0 then
		setStatus('Blessing list not loaded.')
	end

	startBtn = Instance.new('TextButton')
	startBtn.Size = UDim2.new(1, -16, 0, 28)
	startBtn.Position = UDim2.new(0, 8, 1, -112)
	startBtn.BorderSizePixel = 0
	startBtn.Font = Enum.Font.GothamBold
	startBtn.TextSize = 14
	startBtn.TextColor3 = Color3.fromRGB(240, 240, 240)
	startBtn.Text = running and 'Stop' or 'Start'
	startBtn.ZIndex = 52
	styleBtn(startBtn, running)
	Instance.new('UICorner', startBtn).CornerRadius = UDim.new(0, 6)
	startBtn.Parent = panel
	track(startBtn.MouseButton1Click:Connect(start))

	comboBtn = Instance.new('TextButton')
	comboBtn.Size = UDim2.new(1, -16, 0, 28)
	comboBtn.Position = UDim2.new(0, 8, 1, -180)
	comboBtn.BorderSizePixel = 0
	comboBtn.Font = Enum.Font.GothamBold
	comboBtn.TextSize = 14
	comboBtn.TextColor3 = Color3.fromRGB(240, 240, 240)
	comboBtn.Text = 'Bless → 100% potential'
	comboBtn.ZIndex = 52
	styleBtn(comboBtn, false)
	Instance.new('UICorner', comboBtn).CornerRadius = UDim.new(0, 6)
	comboBtn.Parent = panel
	track(comboBtn.MouseButton1Click:Connect(startCombo))

	-- potential row: [ 90 ]% [Reroll potential]
	local potLbl = Instance.new('TextLabel')
	potLbl.BackgroundTransparency = 1
	potLbl.Size = UDim2.fromOffset(20, 28)
	potLbl.Position = UDim2.new(0, 8, 1, -146)
	potLbl.Font = Enum.Font.Gotham
	potLbl.TextSize = 12
	potLbl.TextColor3 = Color3.fromRGB(200, 200, 215)
	potLbl.Text = '≥'
	potLbl.ZIndex = 51
	potLbl.Parent = panel

	potBox = Instance.new('TextBox')
	potBox.Size = UDim2.fromOffset(44, 28)
	potBox.Position = UDim2.new(0, 28, 1, -146)
	potBox.BackgroundColor3 = Color3.fromRGB(30, 30, 38)
	potBox.BorderSizePixel = 0
	potBox.Font = Enum.Font.GothamBold
	potBox.TextSize = 13
	potBox.TextColor3 = Color3.fromRGB(240, 240, 240)
	potBox.ClearTextOnFocus = false
	potBox.Text = tostring(settings.minPot)
	potBox.ZIndex = 52
	Instance.new('UICorner', potBox).CornerRadius = UDim.new(0, 6)
	potBox.Parent = panel
	track(potBox.FocusLost:Connect(function()
		local n = tonumber((potBox.Text:gsub('%%', '')))
		if n then
			if n > 0 and n <= 1 then
				n = n * 100 -- typed 0.9 → 90%
			end
			settings.minPot = math.clamp(math.floor(n + 0.5), 1, 100)
			save()
		end
		potBox.Text = tostring(settings.minPot)
	end))

	local pctLbl = Instance.new('TextLabel')
	pctLbl.BackgroundTransparency = 1
	pctLbl.Size = UDim2.fromOffset(16, 28)
	pctLbl.Position = UDim2.new(0, 74, 1, -146)
	pctLbl.Font = Enum.Font.Gotham
	pctLbl.TextSize = 12
	pctLbl.TextColor3 = Color3.fromRGB(200, 200, 215)
	pctLbl.Text = '%'
	pctLbl.ZIndex = 51
	pctLbl.Parent = panel

	potBtn = Instance.new('TextButton')
	potBtn.Size = UDim2.new(1, -102, 0, 28)
	potBtn.Position = UDim2.new(0, 94, 1, -146)
	potBtn.BorderSizePixel = 0
	potBtn.Font = Enum.Font.GothamBold
	potBtn.TextSize = 13
	potBtn.TextColor3 = Color3.fromRGB(240, 240, 240)
	potBtn.Text = 'Reroll potential'
	potBtn.ZIndex = 52
	styleBtn(potBtn, false)
	Instance.new('UICorner', potBtn).CornerRadius = UDim.new(0, 6)
	potBtn.Parent = panel
	track(potBtn.MouseButton1Click:Connect(startPot))

	statusLbl = Instance.new('TextLabel')
	statusLbl.BackgroundTransparency = 1
	statusLbl.Size = UDim2.new(1, -16, 0, 44)
	statusLbl.Position = UDim2.new(0, 8, 1, -48)
	statusLbl.Font = Enum.Font.Gotham
	statusLbl.TextSize = 12
	statusLbl.TextWrapped = true
	statusLbl.TextXAlignment = Enum.TextXAlignment.Left
	statusLbl.TextYAlignment = Enum.TextYAlignment.Top
	statusLbl.TextColor3 = Color3.fromRGB(200, 200, 215)
	statusLbl.Text = 'Works with the shrine menu closed. Bless → 100%: roll a ticked blessing, then its potential to 100% (pity at 151).'
	statusLbl.ZIndex = 51
	statusLbl.Parent = panel

	-- Auto-accept toggle
	acceptBtn = Instance.new('TextButton')
	acceptBtn.Size = UDim2.new(1, -16, 0, 26)
	acceptBtn.Position = UDim2.new(0, 8, 1, -78)
	acceptBtn.BorderSizePixel = 0
	acceptBtn.Font = Enum.Font.GothamBold
	acceptBtn.TextSize = 12
	acceptBtn.TextColor3 = Color3.fromRGB(240, 240, 240)
	acceptBtn.ZIndex = 52
	Instance.new('UICorner', acceptBtn).CornerRadius = UDim.new(0, 6)
	local function paintAccept()
		acceptBtn.Text = settings.autoAccept and 'Auto-accept: ON (accepts the ticked blessing)' or 'Auto-accept: OFF (leaves it pending)'
		styleBtn(acceptBtn, settings.autoAccept)
	end
	paintAccept()
	acceptBtn.Parent = panel
	track(acceptBtn.MouseButton1Click:Connect(function()
		settings.autoAccept = not settings.autoAccept
		save()
		paintAccept()
	end))

	panel.Parent = target
end

-- Own ScreenGui, so the panel (and rolling) works with the shrine menu closed.
local pg = LP:WaitForChild('PlayerGui', 10)
if pg then
	local old = pg:FindFirstChild('SB2BlessRerollGui')
	if old then
		old:Destroy()
	end
	local sg = Instance.new('ScreenGui')
	sg.Name = 'SB2BlessRerollGui'
	sg.ResetOnSpawn = false
	sg.DisplayOrder = 50
	sg.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	sg.Enabled = false
	sg.Parent = pg
	buildPanel(sg)
	-- Still pops up on its own when you open the shrine.
	local function watchShrine(ch)
		if ch and ch:IsA('ScreenGui') and ch.Name == 'Blessings' then
			track(ch:GetPropertyChangedSignal('Enabled'):Connect(function()
				if ch.Enabled then
					sg.Enabled = true
				end
			end))
			if ch.Enabled then
				sg.Enabled = true
			end
		end
	end
	watchShrine(pg:FindFirstChild('Blessings'))
	track(pg.ChildAdded:Connect(watchShrine))
end

G.SB2BlessRerollToggle = function(on)
	if gui then
		if on == nil then
			on = not gui.Enabled
		end
		gui.Enabled = on and true or false
	end
end

G.SB2BlessRerollUnload = function()
	alive = false
	running = false
	G.SB2BlessRerollRunning = false
	for _, c in ipairs(conns) do
		pcall(function()
			c:Disconnect()
		end)
	end
	if gui and gui.Name == 'SB2BlessRerollGui' then
		gui:Destroy()
	elseif panel then
		panel:Destroy()
	end
	G.SB2BlessRerollUnload = nil
	G.SB2BlessRerollToggle = nil
end

warn('[BlessReroll] loaded ' .. BUILD)
