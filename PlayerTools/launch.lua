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

hideRobloxChat()
ensureGameChatVisible()
warn('[PlayerTools] launching Ataraxia')
return run(appPath)
