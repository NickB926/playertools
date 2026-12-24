-- ReviveStuckRestart: in a Wave Defense run, if the revive screen stays up for 20s while you
-- are actually dead (no hearts left, revive failed, etc.), start a new Between run on the
-- selected difficulty. Never presses the paid revive and never returns to the lobby.
-- Live-reload safe: a newer copy stops the older loop.
local BUILD = 'revive-stuck-restart-v1'
local STUCK_SECONDS = 20
local RETRY_COOLDOWN = 30
local RUN_PLACE = 78945654064532

return function(env)
	env = env or {}
	local G = getgenv()
	local Players = game:GetService('Players')
	local LocalPlayer = Players.LocalPlayer
	if LocalPlayer.Name ~= 'NickB926' then
		return
	end
	G.SB2ReviveStuckGen = (G.SB2ReviveStuckGen or 0) + 1
	local gen = G.SB2ReviveStuckGen
	G.SB2ReviveStuckBuild = BUILD

	local enabled = true
	if env.WdBox then
		pcall(function()
			env.WdBox:AddToggle('ReviveStuckRestart', {
				Text = 'New run if revive screen stuck 20s',
				Default = true,
				Tooltip = 'Wave Defense run: if you stay dead on the revive screen for 20s (no hearts, revive failed), start a new run on the Between difficulty. Never uses the paid revive.',
			}):OnChanged(function(v)
				enabled = v == true
			end)
		end)
	end

	local function notify(msg, t)
		local lib = env.Library or G.SB2Library
		if lib and lib.Notify then
			pcall(lib.Notify, lib, msg, t or 5)
		else
			warn('[ReviveStuckRestart] ' .. msg)
		end
	end

	local function guiShown(o)
		while o and not o:IsA('ScreenGui') do
			if o:IsA('GuiObject') and not o.Visible then
				return false
			end
			o = o.Parent
		end
		return o == nil or o.Enabled
	end

	local function reviveScreenUp()
		local f = nil
		pcall(function()
			f = LocalPlayer.PlayerGui.CardinalUI.PlayerUI.Popups.WaveDefense.ReviveFrame
		end)
		return f ~= nil and guiShown(f)
	end

	-- The revive frame can stay flagged visible while you are alive, so also require that the
	-- game's own character entity is dead or gone.
	local function actuallyDead()
		local chars = workspace:FindFirstChild('Characters')
		local m = chars and chars:FindFirstChild(LocalPlayer.Name)
		local ent = m and m:FindFirstChild('Entity')
		local hp = ent and ent:FindFirstChild('Health')
		return not (hp and typeof(hp.Value) == 'number' and hp.Value > 0)
	end

	local function pickMode()
		local m = nil
		if type(G.SB2BetweenChainMode) == 'function' then
			pcall(function()
				m = G.SB2BetweenChainMode()
			end)
		end
		if type(m) ~= 'string' or m == '' then
			local o = G.Options or env.Options
			local v = o and o.BetweenDifficulty and o.BetweenDifficulty.Value
			if type(v) == 'table' then
				v = next(v)
			end
			m = v
		end
		if m ~= 'Hard' and m ~= 'Elite' then
			m = 'Normal'
		end
		return m
	end

	task.spawn(function()
		local since = nil
		local lastStart = -1e9
		while G.SB2ReviveStuckGen == gen do
			task.wait(1)
			if not enabled or game.PlaceId ~= RUN_PLACE then
				since = nil
				continue
			end
			if reviveScreenUp() and actuallyDead() then
				since = since or os.clock()
			else
				since = nil
			end
			if since and os.clock() - since >= STUCK_SECONDS and os.clock() - lastStart >= RETRY_COOLDOWN then
				lastStart = os.clock()
				local start = G.SB2BetweenStartRun
				if type(start) ~= 'function' then
					notify('Revive screen stuck, but the Between start function is not loaded', 6)
				else
					local mode = pickMode()
					notify(('Revive screen stuck %ds — starting a new %s run'):format(STUCK_SECONDS, mode), 5)
					local ok, res, err = pcall(start, { keepLobbySettings = false, mode = mode })
					if not (ok and res) then
						warn('[ReviveStuckRestart] start failed: ', ok and tostring(err) or tostring(res))
					end
				end
			end
		end
	end)
	print('[ReviveStuckRestart] loaded ' .. BUILD)
end
