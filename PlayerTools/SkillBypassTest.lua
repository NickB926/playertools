-- One-shot test: (1) does Eggsellent Shield stop stamina regen, and is it the client or the server,
-- (2) does the server accept another skill while Vampiric Rampage is active.
-- A few casts only. Aborts below 50% HP. Log: PlayerTools/_skill_bypass_test.txt
if game:GetService('Players').LocalPlayer.Name ~= 'NickB926' then return end
local RS = game:GetService('ReplicatedStorage')
local lp = game:GetService('Players').LocalPlayer
local G = getgenv()
local sk = G.SB2RequiredServices and G.SB2RequiredServices.Skills
local LOG = 'PlayerTools/_skill_bypass_test.txt'
pcall(writefile, LOG, '')
local t0 = os.clock()
local function log(s)
	local line = ('T+%5.2f %s'):format(os.clock() - t0, s)
	print('SBT ' .. line)
	pcall(appendfile, LOG, line .. '\n')
end
local function ent() local c = lp.Character return c and c:FindFirstChild('Entity') end
local function stam() local e = ent() return e and e.Stamina.Value or -1 end
local function hpf() local e = ent() if not e then return 0 end return e.Health.Value / e.Health.MaxValue end
local function tags() local c = lp.Character return c and table.concat(c:GetTags(), ',') or '' end
local function attrs()
	local c = lp.Character if not c then return '' end
	local a = {} for k, v in pairs(c:GetAttributes()) do a[#a + 1] = k .. '=' .. tostring(v) end
	return table.concat(a, ' ')
end
local function safe()
	if hpf() < 0.5 then log(('ABORT: HP %.0f%%'):format(hpf() * 100)) return false end
	return true
end
local function remote(name)
	local c = lp.Character
	local look = c.HumanoidRootPart.CFrame.LookVector
	local dir = Vector3.new(look.X, 0, look.Z).Unit
	RS.Event:FireServer('Skills', { 'UseSkill', name, { Direction = dir } })
end
-- watch what the server tells the client
local srvMsgs = {}
local oldSE = sk.ServerEvent
sk.ServerEvent = function(...)
	local a = { ... }
	local s = {}
	for i = 1, math.min(#a, 4) do s[#s + 1] = typeof(a[i]) == 'table' and ('{' .. tostring(a[i][1]) .. ',' .. tostring(a[i][2]) .. '}') or tostring(a[i]) end
	srvMsgs[#srvMsgs + 1] = ('%.2f %s'):format(os.clock() - t0, table.concat(s, ' '))
	return oldSE(...)
end
local stamConn = ent() and ent().Stamina.Changed:Connect(function(v) log('stamina -> ' .. tostring(v)) end)
local c = lp.Character
local tagConn = c and c:GetAttributeChangedSignal('EggShieldHits'):Connect(function() log('EggShieldHits=' .. tostring(c:GetAttribute('EggShieldHits'))) end)
local attrConn = c and c.AttributeChanged:Connect(function(n) log('attr ' .. n .. '=' .. tostring(c:GetAttribute(n))) end)

local function sampleRegen(label, secs)
	local s0 = stam()
	task.wait(secs)
	log(('%s: stamina %d -> %d over %ds (tags=%s)'):format(label, s0, stam(), secs, tags()))
end

log(('START stamina=%d hp=%.0f%% tags=%s attrs=%s'):format(stam(), hpf() * 100, tags(), attrs()))

-- 1) baseline regen: spend 35 then watch regen
if not safe() then return end
remote('Sweeping Strike')
task.wait(0.6)
log('after Sweeping Strike (remote): stamina=' .. stam())
sampleRegen('baseline regen', 3)

-- 2) Eggsellent Shield: spend again, cast shield, watch regen
task.wait(2.5)
if not safe() then return end
remote('Sweeping Strike')
task.wait(0.6)
if not safe() then return end
local eh = sk.skillHandlers['Eggsellent Shield']
log('casting Eggsellent Shield via game handler, stamina=' .. stam())
task.spawn(function() pcall(eh) end)
task.wait(0.8)
log(('shield up? tags=%s attrs=%s'):format(tags(), attrs()))
sampleRegen('regen with shield', 4)

-- 3) Vampiric Rampage: cast it, then send a different skill straight to the server
task.wait(1)
if not safe() then return end
local vh = sk.skillHandlers['Vampiric Rampage']
log('casting Vampiric Rampage, stamina=' .. stam())
task.spawn(function() pcall(vh) end)
local waited = 0
while waited < 4 and not lp.Character:HasTag('VampiricRampage') do task.wait(0.1) waited += 0.1 end
log(('VampiricRampage tag=%s after %.1fs, stamina=%d tags=%s'):format(tostring(lp.Character:HasTag('VampiricRampage')), waited, stam(), tags()))
if lp.Character:HasTag('VampiricRampage') and safe() then
	local before = stam()
	remote('Whirlwind Spin')
	task.wait(0.8)
	log(('Whirlwind Spin during Vampiric: stamina %d -> %d (a 35 drop means the server accepted it)'):format(before, stam()))
	task.wait(2.2)
	before = stam()
	remote('Sweeping Strike')
	task.wait(0.8)
	log(('Sweeping Strike during Vampiric: stamina %d -> %d'):format(before, stam()))
end
task.wait(2)
sk.ServerEvent = oldSE
for _, cn in ipairs({ stamConn, tagConn, attrConn }) do pcall(function() cn:Disconnect() end) end
log('server messages: ' .. table.concat(srvMsgs, ' | '))
log(('DONE hp=%.0f%% stamina=%d'):format(hpf() * 100, stam()))
