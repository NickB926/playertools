-- PlayerTools/ToTLogAll.lua (tot-log-all-v2-rewards): Arcadia Trick or Treat outcomes and rewards, any account.
-- File: PlayerTools/tot_full_<name>.txt
--   TREAT / TRICK  each outcome (name + any extra args) and what landed in your inventory within 3s
--   SUM            running totals every 25 outcomes
-- No health, door or position logging.
--   getgenv().SB2ToTLogAll.report() / .stop()
local G = getgenv()
if type(G.SB2ToTLogAll) == 'table' and G.SB2ToTLogAll.stop then pcall(G.SB2ToTLogAll.stop) end

local RS = game:GetService('ReplicatedStorage')
local LP = game:GetService('Players').LocalPlayer
local FILE = ('PlayerTools/tot_full_%s.txt'):format(LP.Name:lower())
local Remote = RS:WaitForChild('TrickOrTreat', 10)
if not Remote then warn('[ToTLogAll] no TrickOrTreat remote') return end

local S = { conns = {}, counts = {}, items = {}, total = 0, t0 = os.clock(), on = true }
G.SB2ToTLogAll = S

local function line(kind, msg)
	local s = os.date('%Y-%m-%d %H:%M:%S') .. '\t' .. kind .. '\t' .. msg .. '\n'
	pcall(function() if isfile(FILE) then appendfile(FILE, s) else writefile(FILE, '# Trick or Treat log (tot-log-all-v2-rewards)\n' .. s) end end)
end

local function inv()
	local t = {}
	local p = RS:FindFirstChild('Profiles') and RS.Profiles:FindFirstChild(LP.Name)
	local i = p and p:FindFirstChild('Inventory')
	for _, it in ipairs(i and i:GetChildren() or {}) do
		local c = it:FindFirstChild('Count')
		t[it.Name] = (t[it.Name] or 0) + (c and tonumber(c.Value) or 1)
	end
	for k, v in pairs(p and p:GetAttributes() or {}) do if type(v) == 'number' then t[k] = v end end
	return t
end

line('START', 'v2 (rewards and tricks only)')

table.insert(S.conns, Remote.OnClientEvent:Connect(function(...)
	local a, b = ...
	if b ~= 'Treats' and b ~= 'Tricks' then return end
	S.total += 1
	local key = b .. '/' .. tostring(a)
	S.counts[key] = (S.counts[key] or 0) + 1
	local extra = {}
	for i = 3, select('#', ...) do
		local v = select(i, ...)
		if typeof(v) ~= 'Instance' and typeof(v) ~= 'Vector3' and typeof(v) ~= 'CFrame' then extra[#extra + 1] = tostring(v) end
	end
	local before, n = inv(), S.total
	task.delay(3, function()
		local after, got = inv(), {}
		for name, v in pairs(after) do
			local d = v - (before[name] or 0)
			if d > 0 then got[#got + 1] = name .. ' x' .. d; S.items[name] = (S.items[name] or 0) + d end
		end
		table.sort(got)
		line(b == 'Tricks' and 'TRICK' or 'TREAT', ('#%d %s%s -> %s'):format(n, tostring(a),
			#extra > 0 and (' (' .. table.concat(extra, ', ') .. ')') or '',
			#got > 0 and table.concat(got, ', ') or 'nothing'))
		if n % 25 == 0 then S.report(true) end
	end)
end))

function S.report(toFile)
	local keys = {}
	for k in pairs(S.counts) do keys[#keys + 1] = k end
	table.sort(keys, function(x, y) return S.counts[x] > S.counts[y] end)
	local parts = {}
	for _, k in ipairs(keys) do parts[#parts + 1] = ('%s %d (%.1f%%)'):format(k, S.counts[k], 100 * S.counts[k] / S.total) end
	local it = {}
	for k, v in pairs(S.items) do it[#it + 1] = k .. ' x' .. v end
	table.sort(it)
	local msg = ('%d outcomes in %.1f min | %s | items: %s'):format(S.total, (os.clock() - S.t0) / 60, table.concat(parts, ', '), #it > 0 and table.concat(it, ', ') or 'none')
	if toFile then line('SUM', msg) else print('[ToTLogAll] ' .. msg) end
end

function S.stop()
	S.on = false
	for _, c in ipairs(S.conns) do pcall(function() c:Disconnect() end) end
	S.conns = {}
end

print('[ToTLogAll] logging rewards to ' .. FILE)
