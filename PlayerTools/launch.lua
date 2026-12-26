--[[
	PlayerTools/launch.lua

	Ataraxia-only entry: loads PlayerTools_Obsidian.lua (feature app) with
	AtaraxiaLibrary.lua chrome. No Starlight / Obsidian UI backends.
]]

local compile = loadstring or load

local APP_PATHS = {
	'PlayerTools/PlayerTools_Obsidian.lua',
	'PlayerTools_Obsidian.lua',
}
local ATA_PATHS = {
	'PlayerTools/AtaraxiaLibrary.lua',
	'AtaraxiaLibrary.lua',
}

local function exists(path)
	if type(isfile) ~= 'function' then
		return false
	end
	local ok, is = pcall(isfile, path)
	return ok and is == true
end

local function run(path)
	local src = readfile(path)
	local fn, err = compile(src, path)
	if not fn then
		error('[PlayerTools] compile failed (' .. path .. '): ' .. tostring(err))
	end
	return fn()
end

local function hideRobloxChat()
	pcall(function()
		game:GetService('StarterGui'):SetCoreGuiEnabled(Enum.CoreGuiType.Chat, false)
	end)
	pcall(function()
		local ec = game:GetService('CoreGui'):FindFirstChild('ExperienceChat')
		if ec and ec:IsA('ScreenGui') then
			ec.Enabled = false
		end
	end)
end

local function ensureGameChatVisible()
	pcall(function()
		local ui = getgenv().SB2RequiredServices and getgenv().SB2RequiredServices.UI
		if ui and ui.Pui and ui.Pui.Chat then
			ui.Pui.Chat.Visible = true
		end
	end)
end

getgenv().SB2HideGameChat = hideRobloxChat
getgenv().SB2EnsureGameChat = ensureGameChatVisible

local ataPath
for _, path in ipairs(ATA_PATHS) do
	if exists(path) then
		ataPath = path
		break
	end
end
if not ataPath then
	error('[PlayerTools] AtaraxiaLibrary.lua missing — required for Ataraxia chrome')
end

local appPath
for _, path in ipairs(APP_PATHS) do
	if exists(path) then
		appPath = path
		break
	end
end
if not appPath then
	error('[PlayerTools] PlayerTools_Obsidian.lua missing')
end

if exists('PlayerTools/_friend_build') then
	getgenv().SB2FriendDefaultsOff = true -- friend install: toggles start off
end
getgenv().SB2UseAtaraxiaLib = true
getgenv().SB2PlayerToolsBackend = 'ataraxia'
getgenv().SB2PlayerToolsBackendError = nil
getgenv().SB2AllowObsidianFallback = nil
getgenv().SB2StarlightAdapterSource = nil

-- Start bundled plugins that don't need Infinite Yield, so nobody has to add
-- them in IY first. Skipped when IY already runs that plugin (its owner flag is
-- set); if IY loads it later, the plugin's own stop hook replaces this copy.
-- CCI.iy is not here: it calls IY commands, so it must stay an IY plugin.
local STANDALONE_PLUGINS = {
	{ path = 'PlayerTools/AutoBlock.iy', owner = 'SB2AutoBlockIyOwner' },
	{ path = 'PlayerTools/StuckLoadRejoin.iy', owner = 'SB2StuckLoadIyOwner' },
}
for _, p in ipairs(STANDALONE_PLUGINS) do
	if getgenv()[p.owner] ~= true and exists(p.path) then
		-- Own thread: runs right away (owner flag is set before PlayerTools checks
		-- it) but a slow plugin can't hold up the window.
		task.spawn(function()
			local ok, err = pcall(function()
				local fn, cerr = compile(readfile(p.path), p.path)
				if not fn then
					error(cerr)
				end
				fn()
			end)
			if ok then
				warn('[PlayerTools] started ' .. p.path)
			else
				warn('[PlayerTools] could not start ' .. p.path .. ': ' .. tostring(err))
			end
		end)
	end
end

-- Test on the owner's PC only: let the game finish its own loading before PlayerTools starts its work.
-- PlayerTools/_wait_hud: on = always wait, off = never, test = every other floor. Each join is written to
-- load_wait.csv, to compare with load_times.csv. Without the file nothing changes.
local function waitForHud()
	local g = getgenv()
	if not (exists('PlayerTools/_no_github_update') and exists('PlayerTools/_wait_hud')) then
		return true
	end
	local mode = readfile('PlayerTools/_wait_hud'):match('%a+')
	local function hud()
		local lp = game:GetService('Players').LocalPlayer
		local pg = lp and lp:FindFirstChildOfClass('PlayerGui')
		local ui = pg and pg:FindFirstChild('CardinalUI')
		return ui ~= nil and ui:IsA('LayerCollector') and ui.Enabled
	end
	if hud() then
		return true -- a reload in the middle of a floor
	end
	local wait = mode == 'on'
	if mode == 'test' then
		local LAST = 'PlayerTools/_wait_hud_last'
		wait = not (exists(LAST) and readfile(LAST) == 'wait')
		writefile(LAST, wait and 'wait' or 'normal')
	end
	local t0 = os.clock()
	if wait then
		-- hold the "loading" flag, so the other starters do not start a second copy
		g.SB2PlayerToolsLoading = true
		g.SB2PlayerToolsLoadingSince = t0
		warn('[PlayerTools] waiting for the HUD')
		while not hud() and os.clock() - t0 < 45 do
			task.wait(0.1)
			if g.SB2PlayerToolsManualUnload then
				g.SB2PlayerToolsLoading = false
				return false
			end
		end
		local okBar, barErr = pcall(earlySkillBar)
		if not okBar then
			warn('[PlayerTools] early skill bar: ' .. tostring(barErr))
		end
		task.wait(0.5)
		g.SB2PlayerToolsLoadingSince = os.clock()
		if tonumber(g.SB2MenuHopGraceUntil) then
			g.SB2MenuHopGraceUntil = os.clock() + 25
			g.SB2UiKeeperQuietUntil = os.clock() + 25
		end
	end
	pcall(function()
		local LOG = 'PlayerTools/load_wait.csv'
		if not exists(LOG) then
			writefile(LOG, 'when,place,job,mode,waited_s\n')
		end
		appendfile(LOG, table.concat({
			os.date('%Y-%m-%d %H:%M:%S'), tostring(game.PlaceId), tostring(game.JobId):sub(1, 8),
			wait and 'wait' or 'normal', string.format('%.1f', os.clock() - t0),
		}, ',') .. '\n')
	end)
	return true
end

-- The skill bar in your saved layout as soon as the game shows it. The menu comes seconds later: until then
-- it was the game's own bar, then the default layout, then yours.
local function earlySkillBar()
	local g = getgenv()
	local FILE, ROOT = 'PlayerTools/SkillBarRows.lua', 'Ataraxia/playertools/'
	if type(g.SB2SkillBarRows) == 'table' or not exists(FILE) then
		return
	end
	local lp = game:GetService('Players').LocalPlayer
	local ui = lp.PlayerGui:FindFirstChild('CardinalUI')
	if not (ui and ui.Enabled) then
		return
	end
	local key = string.lower(lp.Name):gsub('[^%w_%-]', '_')
	local path = ROOT .. 'accounts/' .. key .. '.json'
	if exists(ROOT .. 'autoload/' .. key .. '.txt') then
		local name = readfile(ROOT .. 'autoload/' .. key .. '.txt'):gsub('^%s+', ''):gsub('%s+$', '')
		if name ~= '' and name ~= 'none' and exists(ROOT .. 'profiles/' .. name .. '.json') then
			path = ROOT .. 'profiles/' .. name .. '.json'
		end
	end
	if not exists(path) then
		return
	end
	local Http = game:GetService('HttpService')
	local t = Http:JSONDecode(readfile(path))
	if type(t.SkillBarRows) ~= 'boolean' or type(t.SkillBarVertical) ~= 'boolean' then
		return
	end
	g.SB2SkillBarVertical, g.SB2SkillBarDrag = t.SkillBarVertical, t.SkillBarDrag ~= false
	g.SB2SkillBarDown = t.SkillBarDirection == 'Vertical' or t.SkillBarDirection == 'Block'
	g.SB2SkillBarBlock = t.SkillBarDirection == 'Block'
	if type(g.SB2GetHiddenSkills) ~= 'function' and exists('PlayerTools/hidden_skills.json') then
		local hidden = {} -- HideSkills.lua replaces this when it loads
		for _, n in ipairs(Http:JSONDecode(readfile('PlayerTools/hidden_skills.json'))) do
			hidden[n] = true
		end
		g.SB2GetHiddenSkills = function()
			return hidden
		end
	end
	compile(readfile(FILE), '=SkillBarRows.lua')()
	g.SB2SkillBarRows.set(t.SkillBarRows)
end

hideRobloxChat()
ensureGameChatVisible()
do
	local ok, go = pcall(waitForHud)
	if not ok then
		warn('[PlayerTools] HUD wait skipped: ' .. tostring(go))
	elseif go == false then
		return
	end
end
warn('[PlayerTools] launching Ataraxia')
-- Reading and compiling the big script is one job, running it is another: a frame in between, so the
-- game does not stand still for both at once. The loading flag stops a second copy from starting.
do
	local g = getgenv()
	g.SB2PlayerToolsLoading = true
	g.SB2PlayerToolsLoadingSince = os.clock()
	local before = g.SB2PlayerToolsManualUnload
	local appSrc = readfile(appPath)
	task.wait() -- reading the file and starting the plugins above is one frame, compiling the next
	local fn, err = compile(appSrc, appPath)
	appSrc = nil
	if not fn then
		g.SB2PlayerToolsLoading = false
		error('[PlayerTools] compile failed (' .. appPath .. '): ' .. tostring(err))
	end
	-- (the unload flag may still be set from an earlier Unload: only one set during this frame counts)
	task.wait()
	if g.SB2PlayerToolsManualUnload and not before then
		g.SB2PlayerToolsLoading = false
		return
	end
	return fn()
end
