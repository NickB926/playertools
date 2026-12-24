-- PlayerTools/ToTLog.lua (tot-log-v3): passive Trick or Treat outcome counter.
-- Listens to ReplicatedStorage.TrickOrTreat (args: outcome, "Treats"/"Tricks", ...) and
-- logs each knock result plus what landed in your inventory in the next 3 seconds.
--   getgenv().SB2ToTLog.report()  -> prints counts + percentages
--   getgenv().SB2ToTLog.stop()
if game:GetService('Players').LocalPlayer.Name ~= 'NickB926' then return end
local G = getgenv()
local OLD = G.SB2ToTLog
if OLD and OLD.stop then pcall(OLD.stop) end

local RS = game:GetService('ReplicatedStorage')
local LP = game:GetService('Players').LocalPlayer
local FILE = 'PlayerTools/trickortreat_log.txt'
local S = { counts = {}, total = 0, items = {}, conns = {} }
if type(OLD) == 'table' and OLD.counts then S.counts, S.total, S.items = OLD.counts, OLD.total or 0, OLD.items or {} end
G.SB2ToTLog = S

local function inv()
	local t = {}
	local p = RS:FindFirstChild('Profiles') and RS.Profiles:FindFirstChild(LP.Name)
	local i = p and p:FindFirstChild('Inventory')
	for _, it in ipairs(i and i:GetChildren() or {}) do
		local c = it:FindFirstChild('Count')
		t[it.Name] = (t[it.Name] or 0) + (c and c.Value or 1)
	end
	t['Candy (counter)'] = p and p:GetAttribute('Candy') or 0
	return t
end

local function line(s)
	pcall(function()
		if isfile(FILE) then appendfile(FILE, s .. '\n') else writefile(FILE, s .. '\n') end
	end)
end

if not (isfile and isfile(FILE)) then
	line('# Trick or Treat log (tot-log-v3). time\tkind\toutcome\textra args\tinventory gained (3s)')
end
line(('# session start %s'):format(os.date('%Y-%m-%d %H:%M:%S')))


-- effect probe: watch speed / head size / forcefield / attributes for 90s after a result
local function snap()
	local ch = LP.Character
	local hum = ch and ch:FindFirstChildOfClass('Humanoid')
	local head = ch and ch:FindFirstChild('Head')
	local attrs = {}
	for k, v in pairs(ch and ch:GetAttributes() or {}) do attrs[#attrs + 1] = k .. '=' .. tostring(v) end
	table.sort(attrs)
	return {
		speed = hum and math.floor(hum.WalkSpeed * 10 + 0.5) / 10 or 0,
		jump = hum and math.floor((hum.UseJumpPower and hum.JumpPower or hum.JumpHeight) * 10 + 0.5) / 10 or 0,
		head = head and ('%.2f'):format(head.Size.Y) or '?',
		ff = ch and ch:FindFirstChildOfClass('ForceField') and 'yes' or 'no',
		attrs = table.concat(attrs, ','),
	}
end
local function probe(tag)
	task.spawn(function()
		local t0, last = os.clock(), snap()
		line(('%s	probe	%s	start speed=%s jump=%s head=%s ff=%s attrs={%s}'):format(os.date('%H:%M:%S'), tag, last.speed, last.jump, last.head, last.ff, last.attrs))
		while os.clock() - t0 < 90 do
			task.wait(0.25)
			local now = snap()
			for _, k in ipairs({ 'speed', 'jump', 'head', 'ff', 'attrs' }) do
				if tostring(now[k]) ~= tostring(last[k]) then
					local msg = ('%s	probe	%s	+%.1fs %s: %s -> %s'):format(os.date('%H:%M:%S'), tag, os.clock() - t0, k, tostring(last[k]), tostring(now[k]))
					line(msg)
				end
			end
			last = now
		end
	end)
end

local remote = RS:WaitForChild('TrickOrTreat', 10)
if not remote then warn('[ToTLog] TrickOrTreat remote not found') return end

table.insert(S.conns, remote.OnClientEvent:Connect(function(outcome, kind, ...)
	if kind ~= 'Treats' and kind ~= 'Tricks' then return end
	local extra = {}
	for _, v in ipairs({ ... }) do extra[#extra + 1] = tostring(v) end
	local before = inv()
	S.total += 1
	local key = kind .. '/' .. tostring(outcome)
	S.counts[key] = (S.counts[key] or 0) + 1
	probe(('#%d %s'):format(S.total, tostring(outcome)))
	task.delay(3, function()
		local after, got = inv(), {}
		for name, n in pairs(after) do
			local d = n - (before[name] or 0)
			if d > 0 then
				got[#got + 1] = name .. ' x' .. d
				S.items[name] = (S.items[name] or 0) + d
			end
		end
		table.sort(got)
		line(('%s\t%s\t%s\t%s\t%s'):format(os.date('%H:%M:%S'), kind, tostring(outcome),
			table.concat(extra, ','), table.concat(got, ', ')))
		warn(('[ToTLog] #%d %s %s | %s'):format(S.total, kind, tostring(outcome), table.concat(got, ', ')))
	end)
end))

function S.report()
	local keys = {}
	for k in pairs(S.counts) do keys[#keys + 1] = k end
	table.sort(keys, function(a, b) return S.counts[a] > S.counts[b] end)
	warn(('[ToTLog] REPORT total=%d'):format(S.total))
	for _, k in ipairs(keys) do
		warn(('[ToTLog] REPORT %s %d (%.1f%%)'):format(k, S.counts[k], 100 * S.counts[k] / S.total))
	end
	for name, n in pairs(S.items) do warn(('[ToTLog] REPORT item %s x%d'):format(name, n)) end
end

function S.stop()
	for _, c in ipairs(S.conns) do pcall(function() c:Disconnect() end) end
	S.conns = {}
end

warn('[ToTLog] listening')
