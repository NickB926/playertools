-- StatsEditor: change what the Player Stats panel (Stats tab) SHOWS. Visual only, on your screen:
-- nothing is sent to the server and your real stats are untouched.
-- The game refreshes that panel every second from a list of { Name, Callback } entries; this wraps
-- each Callback so a set value is returned instead. Saved in PlayerTools/stat_overrides.json.
-- API: getgenv().SB2StatsEditor  .start() .stop() .set(name, value) .clear(name) .clearAll()
--      .get(name) .names() .current(name)
if game:GetService('Players').LocalPlayer.Name ~= 'NickB926' then
	return
end

local BUILD = 'stats-editor-v1'
local FILE = 'PlayerTools/stat_overrides.json'
local HS = game:GetService('HttpService')
local g = getgenv()

if type(g.SB2StatsEditor) == 'table' and type(g.SB2StatsEditor.stop) == 'function' then
	pcall(g.SB2StatsEditor.stop)
end

local S = { on = false, mod = nil, orig = {}, overrides = {} }

local function load()
	S.overrides = {}
	pcall(function()
		if isfile(FILE) then
			local d = HS:JSONDecode(readfile(FILE))
			if type(d) == 'table' then
				S.overrides = d
			end
		end
	end)
end

local function save()
	pcall(function()
		writefile(FILE, HS:JSONEncode(S.overrides))
	end)
end

-- The Player Stats module: has an EntryTemplate child and returns { Display = 'Player Stats', Listed = {...} }.
local function findModule()
	if S.mod then
		return S.mod
	end
	local list = type(getloadedmodules) == 'function' and getloadedmodules() or {}
	for _, m in ipairs(list) do
		if m:FindFirstChild('EntryTemplate') then
			local ok, t = pcall(require, m)
			if ok and type(t) == 'table' and t.Display == 'Player Stats' and type(t.Listed) == 'table' then
				S.mod = t
				return t
			end
		end
	end
	return nil
end

-- What the game itself would show (before any override).
local function current(name)
	for _, e in ipairs(S.mod and S.mod.Listed or {}) do
		if e.Name == name then
			local f = S.orig[name] or e.Callback
			local ok, v = pcall(f)
			return ok and v or nil
		end
	end
	return nil
end

local function overrideValue(name, real)
	local v = S.overrides[name]
	if v == nil or v == '' then
		return real
	end
	-- Keep the game's formatting: numbers stay numbers (comma formatting), "%" stats keep their %.
	local n = tonumber((tostring(v):gsub(',', ''):gsub('%%$', '')))
	if type(real) == 'string' and string.sub(real, -1) == '%' then
		return (n and tostring(n) or tostring(v):gsub('%%$', '')) .. '%'
	end
	return n or tostring(v)
end

local function start()
	if S.on then
		return true
	end
	load()
	local mod = findModule()
	if not mod then
		return false
	end
	for _, e in ipairs(mod.Listed) do
		if type(e) == 'table' and type(e.Callback) == 'function' and not S.orig[e.Name] then
			local name, orig = e.Name, e.Callback
			S.orig[name] = orig
			e.Callback = function(...)
				local real = orig(...)
				if S.on and not game:GetService('Players').LocalPlayer:GetAttribute('ViewingProfile') then
					return overrideValue(name, real)
				end
				return real
			end
		end
	end
	S.on = true
	pcall(function()
		if mod.Indexed then
			mod.Update()
		end
	end)
	return true
end

local function stop()
	S.on = false
	if S.mod then
		for _, e in ipairs(S.mod.Listed) do
			if S.orig[e.Name] then
				e.Callback = S.orig[e.Name]
			end
		end
		pcall(function()
			if S.mod.Indexed then
				S.mod.Update()
			end
		end)
	end
	S.orig = {}
end

local function refresh()
	pcall(function()
		if S.mod and S.mod.Indexed then
			S.mod.Update()
		end
	end)
end

g.SB2StatsEditor = {
	build = BUILD,
	start = start,
	stop = stop,
	current = current,
	names = function()
		local out = {}
		local mod = findModule()
		for _, e in ipairs(mod and mod.Listed or {}) do
			out[#out + 1] = e.Name
		end
		return out
	end,
	get = function(name)
		return S.overrides[name]
	end,
	set = function(name, value)
		S.overrides[name] = value
		save()
		refresh()
	end,
	clear = function(name)
		S.overrides[name] = nil
		save()
		refresh()
	end,
	clearAll = function()
		S.overrides = {}
		save()
		refresh()
	end,
}

return g.SB2StatsEditor
