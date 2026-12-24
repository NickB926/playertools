--[[
	PlayerTools/Waypoints.lua — saved waypoints (World tab). Replaces the IY plugin Waypoints.iy and its WP pill.
	File: PlayerTools/waypoints.json (shared by every account on this PC).
	Solo resume, Boss route and HiveMind reach it through the getgenv().SB2Waypoints* functions below.
	  local WP = getgenv().SB2WaypointsApi
	  WP.build(tab, Library, Options)   -> adds the Waypoints box to a tab
]]
local VERSION = 'waypoints-v1'
local PATH = 'PlayerTools/waypoints.json'
local IY_SAVE = 'IY_FE.iy'
local NONE = '(none)'
local FLOORS = {
	[542351431] = 'F1', [548231754] = 'F2', [555980327] = 'F3', [572487908] = 'F4', [580239979] = 'F5',
	[566212942] = 'F6', [582198062] = 'F7', [548878321] = 'F8', [573267292] = 'F9', [2659143505] = 'F10',
	[5287433115] = 'F11', [6144637080] = 'F12', [134019705603409] = 'Atlantis', [16810524216] = 'Eternal Garden',
}

local G = getgenv()
local HttpService = game:GetService('HttpService')
local LP = game:GetService('Players').LocalPlayer
local WP = { version = VERSION }
local state = { path = PATH, store = { version = 1, waypoints = {} }, readFailed = false }
local refreshUi = function() end

-- ── file ─────────────────────────────────────────────────────────────────────

-- Another account may have changed the file, so the list is re-read before every change.
-- The selected waypoint stays this account's own after the first load.
local function sync(first)
	local okE, exists = pcall(isfile, PATH)
	if not okE or not exists then
		state.readFailed = false
		return
	end
	local ok, data = pcall(function()
		return HttpService:JSONDecode(readfile(PATH))
	end)
	if not ok or type(data) ~= 'table' or type(data.waypoints) ~= 'table' then
		state.readFailed = true
		return
	end
	state.readFailed = false
	state.store.waypoints = data.waypoints
	if first then
		state.store.selected = data.selected
	end
end

local function save()
	if state.readFailed then
		return false, 'The waypoint file could not be read, so nothing was saved'
	end
	local ok = pcall(function()
		writefile(PATH, HttpService:JSONEncode({
			version = 1,
			waypoints = state.store.waypoints,
			selected = state.store.selected,
		}))
	end)
	return ok, not ok and 'Could not write the waypoint file' or nil
end

-- ── data ─────────────────────────────────────────────────────────────────────

local function clean(name)
	name = tostring(name or ''):gsub('^%s+', ''):gsub('%s+$', '')
	return name ~= '' and name or nil
end

local function isHere(rec)
	return rec.placeId == nil or tonumber(rec.placeId) == game.PlaceId
end

local function find(name, anyPlace)
	name = clean(name)
	if not name then
		return nil
	end
	local other, otherI
	for i, rec in ipairs(state.store.waypoints) do
		if type(rec) == 'table' and type(rec.name) == 'string' and rec.name:lower() == name:lower() then
			if isHere(rec) then
				return rec, i
			end
			if not other then
				other, otherI = rec, i
			end
		end
	end
	if anyPlace then
		return other, otherI
	end
	return nil
end

local function list(all)
	local out = {}
	for _, rec in ipairs(state.store.waypoints) do
		if type(rec) == 'table' and type(rec.name) == 'string' and (all or isHere(rec)) then
			out[#out + 1] = rec
		end
	end
	table.sort(out, function(a, b)
		return a.name:lower() < b.name:lower()
	end)
	return out
end

local function getSelected()
	local rec = find(state.store.selected)
	if rec then
		return rec.name, rec
	end
	return nil
end

-- Tell the Resume dropdown the list changed.
local function announce()
	local cb = G.SB2OnWaypointSelected
	if type(cb) == 'function' then
		pcall(cb, (getSelected()))
	end
end

local function publishHive(rec, doTp)
	local Hive = G.SB2Hive
	if type(Hive) ~= 'table' or Hive._alive ~= true or type(Hive.issue) ~= 'function' then
		return
	end
	if type(Hive.fileOptedIn) == 'function' and Hive.fileOptedIn() ~= true then
		return
	end
	local key = table.concat({ tostring(rec.name), tostring(doTp == true), tostring(rec.x), tostring(rec.z) }, ':')
	local now = os.clock()
	if G.SB2HiveWpKey == key and now - (tonumber(G.SB2HiveWpAt) or 0) < 0.9 then
		return
	end
	G.SB2HiveWpKey, G.SB2HiveWpAt = key, now
	pcall(function()
		Hive.issue('goto_wp', {
			name = rec.name,
			x = tonumber(rec.x),
			y = tonumber(rec.y),
			z = tonumber(rec.z),
			placeId = tonumber(rec.placeId) or game.PlaceId,
			tp = doTp == true,
		}, true)
	end)
end

local function setSelected(name, quiet)
	name = clean(name)
	if state.store.selected == name then
		return name
	end
	sync()
	state.store.selected = name
	save()
	refreshUi()
	if not quiet then
		local rec = find(name, true)
		if rec then
			publishHive(rec, false)
		end
		announce()
	end
	return name
end

function WP.save(name)
	local root = LP.Character and LP.Character:FindFirstChild('HumanoidRootPart')
	if not root then
		return false, 'Your character is not loaded'
	end
	name = clean(name) or ('wp_' .. tostring(os.time() % 100000))
	if name == NONE then
		return false, 'Pick another name'
	end
	sync()
	local pos = root.Position
	local rec = { name = name, x = pos.X, y = pos.Y, z = pos.Z, placeId = game.PlaceId, updated = os.time() }
	local _, i = find(name)
	if i then
		state.store.waypoints[i] = rec
	else
		table.insert(state.store.waypoints, rec)
	end
	local ok, err = save()
	refreshUi(rec)
	announce()
	return ok, ok and ('Saved ' .. name) or err, rec
end

function WP.delete(target)
	sync()
	for i, rec in ipairs(state.store.waypoints) do
		if rec.name == target.name and rec.placeId == target.placeId then
			table.remove(state.store.waypoints, i)
			if state.store.selected and not find(state.store.selected, true) then
				state.store.selected = nil
			end
			local ok, err = save()
			refreshUi()
			announce()
			return ok, ok and ('Deleted ' .. target.name) or err
		end
	end
	refreshUi()
	return false, 'That waypoint is already gone'
end

function WP.clearFloor()
	sync()
	local kept, removed = {}, 0
	for _, rec in ipairs(state.store.waypoints) do
		if type(rec) == 'table' and tonumber(rec.placeId) == game.PlaceId then
			removed += 1
		else
			kept[#kept + 1] = rec
		end
	end
	state.store.waypoints = kept
	if state.store.selected and not find(state.store.selected, true) then
		state.store.selected = nil
	end
	local ok, err = save()
	refreshUi()
	announce()
	return ok, ok and ('Deleted %d waypoints on this floor'):format(removed) or err
end

function WP.tp(rec)
	if type(rec) ~= 'table' then
		return false, 'Pick a waypoint first'
	end
	if not isHere(rec) then
		return false, ('%s is on another floor (%s)'):format(rec.name, FLOORS[tonumber(rec.placeId)] or tostring(rec.placeId))
	end
	local char = LP.Character
	if not (char and char:FindFirstChild('HumanoidRootPart')) then
		return false, 'Your character is not loaded'
	end
	local cf = CFrame.new(tonumber(rec.x) or 0, tonumber(rec.y) or 0, tonumber(rec.z) or 0)
	pcall(function()
		G.SB2Hive.stopMovement()
	end)
	pcall(function()
		LP:RequestStreamAroundAsync(cf.Position, 3)
	end)
	if type(G.SB2UprightWorldCFrame) == 'function' then
		local ok, out = pcall(G.SB2UprightWorldCFrame, cf)
		if ok and typeof(out) == 'CFrame' then
			cf = out
		end
	end
	-- PlayerTools' own mover: a bare CFrame write leaves other players seeing you at the old spot.
	local moved = false
	for _, fn in ipairs({ 'SB2MoveCharacter', 'SB2PinTeleportCFrame' }) do
		if not moved and type(G[fn]) == 'function' then
			moved = pcall(G[fn], cf, 0.75)
		end
	end
	if not moved then
		moved = pcall(function()
			char:PivotTo(cf)
		end)
	end
	if type(G.SB2FixCamera) == 'function' then
		pcall(G.SB2FixCamera, char)
	end
	publishHive(rec, true)
	return moved, moved and ('Teleported to ' .. rec.name) or 'Teleport failed'
end

-- ── shared functions (same names the IY plugin used) ─────────────────────────

local lastSync = os.clock()
local exports = {
	SB2WaypointsGetSelected = getSelected,
	SB2WaypointsPeekSelected = function()
		return clean(state.store.selected)
	end,
	SB2WaypointsSetSelected = setSelected,
	SB2WaypointsTeleportSelected = function()
		local _, rec = getSelected()
		return WP.tp(rec)
	end,
	SB2WaypointsTeleportNamed = function(name)
		return WP.tp((find(name, true)))
	end,
	SB2WaypointsListForPlace = function()
		if os.clock() - lastSync > 2 then
			lastSync = os.clock()
			sync()
		end
		local names = {}
		for _, rec in ipairs(list(false)) do
			names[#names + 1] = rec.name
		end
		return names
	end,
	SB2WaypointOnThisFloor = function(name)
		return find(name) ~= nil
	end,
	SB2WaypointsRefreshGui = function()
		refreshUi()
	end,
}

-- ── retire the IY plugin ─────────────────────────────────────────────────────

local function claim()
	G.SB2Waypoints = state
	G.SB2WaypointsApi = WP
	for k, fn in pairs(exports) do
		G[k] = fn
	end
	G.SB2WaypointsToggleGui, G.SB2WaypointsOpenGui = nil, nil
	for _, c in ipairs(type(G.SB2WaypointsConns) == 'table' and G.SB2WaypointsConns or {}) do
		pcall(function()
			c:Disconnect()
		end)
	end
	G.SB2WaypointsConns = nil
	pcall(function()
		G.SB2WaypointsGui:Destroy()
	end)
	G.SB2WaypointsGui = nil
	pcall(function()
		local pills = G.SB2PillDock.pills
		if pills.WP then
			pills.WP:Destroy()
			pills.WP = nil
		end
	end)
end

local function forgetPlugin()
	pcall(function()
		if not isfile(IY_SAVE) then
			return
		end
		local data = HttpService:JSONDecode(readfile(IY_SAVE))
		local hit = false
		for i = #data.PluginsTable, 1, -1 do
			if tostring(data.PluginsTable[i]):lower() == 'waypoints.iy' then
				table.remove(data.PluginsTable, i)
				hit = true
			end
		end
		if hit then
			writefile(IY_SAVE, HttpService:JSONEncode(data))
		end
	end)
end

-- ── World tab box ────────────────────────────────────────────────────────────

function WP.build(tab, Library, Options)
	local box = tab:AddRightGroupbox('Waypoints')
	local pick, records, showing = nil, {}, nil
	local showAll = false

	local function notify(ok, msg)
		Library:Notify(tostring(msg), ok and 4 or 6)
	end
	local function label(rec)
		if isHere(rec) then
			return rec.name
		end
		return ('%s  (%s)'):format(rec.name, FLOORS[tonumber(rec.placeId)] or ('place ' .. tostring(rec.placeId)))
	end

	box:AddDropdown('WorldWaypoint', {
		Text = 'Waypoint',
		Values = { NONE },
		Default = NONE,
		AllowNull = false,
		Searchable = true,
		Tooltip = 'The one you pick is also what Resume uses.',
	})
	local dd = Options.WorldWaypoint
	local info = box:AddLabel('No waypoints on this floor')

	local function rebuild(newPick)
		if dd.Destroyed then
			return
		end
		pick = newPick or pick
		local names, keep = { NONE }, nil
		records = {}
		for _, rec in ipairs(list(showAll)) do
			local text = label(rec)
			names[#names + 1] = text
			records[text] = rec
			if pick and rec.name == pick.name and rec.placeId == pick.placeId then
				keep = text
			end
		end
		if not newPick then
			local _, sel = getSelected()
			if sel and records[label(sel)] then
				keep = label(sel)
			end
		end
		pick = keep and records[keep] or nil
		showing = keep or NONE
		dd:SetValues(names)
		if dd.Value ~= showing then
			dd:SetValue(showing)
		end
		local text
		if pick then
			text = ('%.0f, %.0f, %.0f'):format(tonumber(pick.x) or 0, tonumber(pick.y) or 0, tonumber(pick.z) or 0)
		else
			text = ('%d saved %s'):format(#names - 1, showAll and 'on all floors' or 'on this floor')
		end
		pcall(function()
			info:SetText(text)
		end)
	end
	refreshUi = function(newPick)
		pcall(rebuild, newPick)
	end

	dd:OnChanged(function(value)
		if value == showing then
			return
		end
		showing = value
		pick = records[value]
		local want = pick and pick.name or nil
		if pick and not isHere(pick) then
			-- kept for when you go to that floor; Resume here is not touched
			refreshUi(pick)
			return
		end
		setSelected(want)
		refreshUi()
	end)

	box:AddButton('Teleport to waypoint', function()
		local rec = pick
		if rec and isHere(rec) then
			setSelected(rec.name, true)
			announce()
		end
		notify(WP.tp(rec))
	end)
	box:AddInput('WorldWaypointName', { Text = 'New waypoint name', Default = '', Placeholder = 'name', Finished = true })
	box:AddButton('Save where I stand', function()
		local ok, msg = WP.save(Options.WorldWaypointName.Value)
		if ok then
			Options.WorldWaypointName:SetValue('')
		end
		notify(ok, msg)
	end)
	box:AddToggle('WorldWaypointAll', { Text = 'Show every floor', Default = false }):OnChanged(function(v)
		showAll = v == true
		refreshUi()
	end)

	-- second click within 3 seconds does it
	local function confirmButton(text, ready, run)
		local btn, armed, token = nil, false, 0
		btn = box:AddButton(text, function()
			if not ready() then
				return
			end
			token += 1
			local mine = token
			if armed then
				armed = false
				btn.Text = text
				notify(run())
				return
			end
			armed = true
			btn.Text = 'Click again to confirm'
			task.wait(3)
			if token == mine then
				armed = false
				btn.Text = text
			end
		end)
	end
	confirmButton('Delete waypoint', function()
		if not pick then
			notify(false, 'Pick a waypoint first')
			return false
		end
		return true
	end, function()
		return WP.delete(pick)
	end)
	confirmButton('Delete all on this floor', function()
		if #list(false) == 0 then
			notify(false, 'No waypoints on this floor')
			return false
		end
		return true
	end, WP.clearFloor)

	refreshUi()
	return box
end

sync(true)
claim()
forgetPlugin()
-- IY can start after PlayerTools and bring the old plugin back on an older setup
for _, wait in ipairs({ 5, 15, 40 }) do
	task.delay(wait, function()
		if G.SB2WaypointsApi == WP and (G.SB2WaypointsGui or G.SB2WaypointsSetSelected ~= setSelected) then
			claim()
		end
	end)
end

return WP
