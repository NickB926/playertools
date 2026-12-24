-- SpookyMobHide: Spooky Dungeon lag fix for the accounts that are NOT doing the clearing.
-- While Pyrixl spams ResetMobs, ~12 mobs a second spawn and die; building their models
-- (bones, health-bar GUIs, parts) is what lags the other clients. Once this client sees
-- 3 mobs die within 0.5s of spawning in the current run (= the clear spam is on), new
-- mob models are removed locally the moment they arrive. The server still kills them;
-- you just never build them. Resets every run, so you still see (and hit) the first mobs,
-- which is what arms Pyrixl's clear.
-- Measured on NickB926: fps 25-31 -> 36, worst frame 0.65-2.2s -> 0.33s, same run pace.
local G = getgenv()
local BUILD = 'spooky-mob-hide-v6-keep-terror'
local SPOOKY = 90146846345660

if G.SB2SpookyMobHide and G.SB2SpookyMobHide.unload then
	pcall(G.SB2SpookyMobHide.unload)
end

local S = { on = false, build = BUILD, removed = 0 }
G.SB2SpookyMobHide = S

local conns = {}
local function clear()
	for _, c in ipairs(conns) do
		pcall(function()
			c:Disconnect()
		end)
	end
	conns = {}
end

local function attach()
	clear()
	if tonumber(game.PlaceId) ~= SPOOKY then
		return
	end
	local mobs = workspace:WaitForChild('Mobs', 10)
	if not mobs then
		return
	end
	local fastDeaths, spawnAt, clearing = 0, {}, false
	local function active()
		return workspace:GetAttribute('DungeonTimeLimitFormatted') ~= nil
	end
	-- v3: as soon as THIS player has hit a mob this run (its name appears under the mob's
	-- Entity.Health, the same mark AutoBetween uses to arm), it no longer needs to see mobs:
	-- start hiding right away, and drop the ones already here too.
	local LP = game:GetService('Players').LocalPlayer
	local function startClearing()
		if clearing then
			return
		end
		clearing = true
		for _, m in ipairs(mobs:GetChildren()) do
			if m.Name ~= 'Reward Chest' then
				m.Parent = nil
				S.removed += 1
			end
		end
	end
	local function watchHits(m)
		do
			return -- v3 trigger OFF: hiding right after our own first hit stopped NickB926 attacking, the clear never armed, run stalled, both died (18:08)
		end
		if G.SB2AutoResetToken ~= nil then
			return -- the clearing account (AutoBetween) must keep seeing mobs until everyone has hit one
		end
		task.defer(function()
			local e = m:FindFirstChild('Entity')
			local hp = e and e:FindFirstChild('Health')
			if not hp then
				return
			end
			if hp:FindFirstChild(LP.Name) and active() then
				startClearing()
				return
			end
			local c
			c = hp.ChildAdded:Connect(function(ch)
				if ch.Name == LP.Name and active() then
					c:Disconnect()
					startClearing()
				end
			end)
			table.insert(conns, c)
		end)
	end
	-- v5: hidden mobs are kept (not thrown away). If the run stops progressing while we are
	-- hiding (no CurrentArea / MobsAlive change for STALL seconds = the clear is not running),
	-- stop hiding and put the still-alive mobs back so this account can see and hit them.
	-- 18:19 run #3927 stalled because this client kept hiding while nobody was clearing.
	local STALL = 1.5
	local hidden = {}
	local lastProgress = os.clock()
	local function alive(m)
		if m:GetAttribute('Died') == true then
			return false
		end
		local e = m:FindFirstChild('Entity')
		local hp = e and e:FindFirstChild('Health')
		return not (hp and hp:IsA('ValueBase') and tonumber(hp.Value) and hp.Value <= 0)
	end
	local function unstall()
		clearing, fastDeaths, spawnAt = false, 0, {}
		local back = 0
		for m in pairs(hidden) do
			if alive(m) then
				pcall(function()
					m.Parent = mobs
				end)
				back += 1
			end
		end
		hidden = {}
		S.unstalls = (S.unstalls or 0) + 1
		print(('[SpookyMobHide] clear stalled, showing mobs again (%d put back)'):format(back))
	end
	S.unstall = unstall
	for _, a in ipairs({ 'CurrentArea', 'MobsAlive', 'MobsToClear' }) do
		table.insert(conns, workspace:GetAttributeChangedSignal(a):Connect(function()
			lastProgress = os.clock()
		end))
	end
	table.insert(conns, game:GetService('RunService').Heartbeat:Connect(function()
		if clearing and active() and os.clock() - lastProgress > STALL then
			unstall()
			lastProgress = os.clock()
		end
	end))
	table.insert(conns, mobs.ChildAdded:Connect(function(m)
		-- the account doing the clearing (AutoBetween sets SB2SpookyResetArmed) knows right away
		-- v6: never hide Terror (area 15); a hidden Terror can't be seen or hit
		local bossArea = (tonumber(workspace:GetAttribute('CurrentArea')) or 0) >= 15 or string.find(m.Name, '^Terror Incarn') ~= nil
		if (clearing or G.SB2SpookyResetArmed == true) and active() and not bossArea then
			task.defer(function()
				if m.Parent == mobs and m.Name ~= 'Reward Chest' then
					m.Parent = nil
					hidden[m] = true
					S.removed += 1
				end
			end)
			return
		end
		spawnAt[m] = os.clock()
		watchHits(m)
	end))
	table.insert(conns, mobs.ChildRemoved:Connect(function(m)
		local t = spawnAt[m]
		if t then
			spawnAt[m] = nil
			if os.clock() - t < 0.5 then
				fastDeaths += 1
				if fastDeaths >= 3 and not clearing then
					clearing = true
					lastProgress = os.clock()
				end
			end
		end
	end))
	table.insert(conns, workspace:GetAttributeChangedSignal('DungeonTimeLimitFormatted'):Connect(function()
		if not active() then
			clearing, fastDeaths, spawnAt, hidden = false, 0, {}, {}
		end
	end))
end

function S.set(on)
	S.on = on == true
	if S.on then
		attach()
	else
		clear()
	end
end

function S.unload()
	S.on = false
	clear()
end

print('[SpookyMobHide] loaded ' .. BUILD)
return S
