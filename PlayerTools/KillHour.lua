-- KillHour: counts mob + boss kills for one hour, starting at wave 1 of the next Wave Defense run.
-- State lives in PlayerTools/_kill_hour.json so it survives teleports between runs.
-- Arm it:   writefile('PlayerTools/_kill_hour.json','{"armed":true}')
-- Start the hour as soon as it loads (no wave-1 wait): '{"armed":true,"now":true}'
local G = getgenv()
if G.SB2KillHourRunning then return end
G.SB2KillHourRunning = true

local HS = game:GetService('HttpService')
local Players = game:GetService('Players')
local RS = game:GetService('ReplicatedStorage')
local STATE = 'PlayerTools/_kill_hour.json'
local LOG = 'PlayerTools/_kill_hour_log.txt'
local DURATION = 3600

local function load()
	local ok, t = pcall(function() return HS:JSONDecode(readfile(STATE)) end)
	return ok and type(t) == 'table' and t or nil
end
local function save(t) pcall(writefile, STATE, HS:JSONEncode(t)) end
local function log(s)
	local line = os.date('%Y-%m-%d %H:%M:%S') .. '  ' .. s .. string.char(10)
	if not isfile(LOG) then writefile(LOG, '') end
	pcall(appendfile, LOG, line)
end

local st = load()
if not (st and st.armed and not st.done) then G.SB2KillHourRunning = false return end

local lp = Players.LocalPlayer
local prof = RS:WaitForChild('Profiles', 60) and RS.Profiles:WaitForChild(lp.Name, 60)
if not prof then G.SB2KillHourRunning = false return end
local function counts()
	return tonumber(prof:GetAttribute('Seasonal_MobKills')) or 0, tonumber(prof:GetAttribute('Seasonal_BossKills')) or 0
end

-- small on-screen label
local gui = Instance.new('ScreenGui')
gui.Name = 'SB2KillHour'; gui.ResetOnSpawn = false
local lbl = Instance.new('TextLabel', gui)
lbl.Size = UDim2.fromOffset(260, 26); lbl.Position = UDim2.new(0.5, -130, 0, 6)
lbl.BackgroundColor3 = Color3.new(0, 0, 0); lbl.BackgroundTransparency = 0.35
lbl.TextColor3 = Color3.new(1, 1, 1); lbl.Font = Enum.Font.GothamBold; lbl.TextSize = 14
pcall(function() gui.Parent = (gethui and gethui()) or game:GetService('CoreGui') end)

task.spawn(function()
	-- wait for wave 1 of a new run
	if not st.startUnix then
		lbl.Text = 'Kill hour: waiting for next run'
		while not st.now do
			local w = tonumber(workspace:GetAttribute('Wave'))
			if w and w <= 1 and workspace:GetAttribute('WaveDefenseMode') then break end
			task.wait(1)
		end
		local m, b = counts()
		st.startUnix = os.time(); st.baseMob = m; st.baseBoss = b
		save(st)
		log(('START  mobKills=%d bossKills=%d'):format(m, b))
	end
	local lastLog = 0
	while true do
		local m, b = counts()
		local dm, db = m - st.baseMob, b - st.baseBoss
		local el = os.time() - st.startUnix
		st.mob = dm; st.boss = db; st.elapsed = math.min(el, DURATION)
		if el >= DURATION then
			st.done = true; save(st)
			log(('DONE   1 hour: %d kills (%d mobs + %d bosses)'):format(dm + db, dm, db))
			lbl.Text = ('Kill hour DONE: %d kills (%d boss)'):format(dm + db, db)
			break
		end
		local left = DURATION - el
		lbl.Text = ('Kill hour: %d kills (%d boss)  %d:%02d left'):format(dm + db, db, left // 60, left % 60)
		if os.clock() - lastLog > 300 then
			lastLog = os.clock(); save(st)
			log(('%2d min  %d kills (%d mobs + %d bosses) wave=%s'):format(el // 60, dm + db, dm, db, tostring(workspace:GetAttribute('Wave'))))
		end
		task.wait(1)
	end
	G.SB2KillHourRunning = false
end)
