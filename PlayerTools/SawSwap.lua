--[[
	PlayerTools/SawSwap.lua — World tab > "Saw swap" (Floor 1 swinging saws).
	Teleports you beside the nearest saw from anywhere on the floor. While on: wear the highest defense armor, wait for full health, step into the nearest saw,
	swap to the lowest defense armor the moment it touches you, take one more hit, hop back. Repeats.
	Turning it off (or dying) stops it; the armor you started with goes back on. Never saved.
	  getgenv().SB2SawSwap.set(true/false)   getgenv().SB2SawSwap.pick()  -- highest, lowest
	  getgenv().SB2SawSwap.max = 1           -- optional: stop after this many rounds
]]
local VERSION = 'saw-swap-v4-neverkill'
local NEAR = 60 -- further than this: teleport beside the saw first
local REST = 14 -- studs beside the saw where you wait and heal
local SAW_COOLDOWN = 0.53 -- the game's own wait between two hits of one saw is 0.5s

local G = getgenv()
if type(G.SB2SawSwap) == 'table' and type(G.SB2SawSwap.set) == 'function' then
	pcall(G.SB2SawSwap.set, false)
end
local RS = game:GetService('ReplicatedStorage')
local LP = game:GetService('Players').LocalPlayer

local S = { on = false, version = VERSION, rounds = 0, log = {} }
G.SB2SawSwap = S
local run = 0

local function say(msg)
	S.last = msg
	local lib = G.SB2PlayerToolsLibrary
	if lib and lib.Notify then
		pcall(lib.Notify, lib, 'Saw swap: ' .. msg, 5)
	end
end

local function note(msg)
	S.log[#S.log + 1] = ('%.2f %s'):format(os.clock(), msg)
	if #S.log > 80 then
		table.remove(S.log, 1)
	end
end

local function profile()
	local p = RS:FindFirstChild('Profiles')
	return p and p:FindFirstChild(LP.Name)
end

local function wornId()
	local p = profile()
	local e = p and p:FindFirstChild('Equip')
	return e and e:FindFirstChild('Clothing') and e.Clothing.Value or 0
end

local function itemById(id)
	local inv = profile() and profile():FindFirstChild('Inventory')
	for _, i in ipairs(inv and inv:GetChildren() or {}) do
		if i:IsA('ValueBase') and i.Value == id then
			return i
		end
	end
end

-- highest and lowest defense clothing you own and have the level for (+2% defense per upgrade)
function S.pick()
	local p = profile()
	local inv = p and p:FindFirstChild('Inventory')
	local db = RS:FindFirstChild('Database') and RS.Database:FindFirstChild('Items')
	if not inv or not db then
		return
	end
	local exp = p:FindFirstChild('Stats') and p.Stats:FindFirstChild('Exp')
	local level = exp and math.floor(exp.Value ^ (1 / 3) + 1e-6) or 1
	local hi, lo, hiD, loD
	for _, i in ipairs(inv:GetChildren()) do
		local d = db:FindFirstChild(i.Name)
		local ty = d and d:FindFirstChild('Type')
		if ty and ty.Value == 'Clothing' and i:IsA('ValueBase') then
			local st = d:FindFirstChild('Stats')
			local def = (st and st:FindFirstChild('Defense')) or d:FindFirstChild('Defense', true)
			local need = d:FindFirstChild('Level')
			local v = def and tonumber(def.Value)
			if v and v > 1 and (not need or level >= need.Value) then
				local up = i:FindFirstChild('Upgrade')
				v *= 1 + 0.02 * (up and up.Value or 0)
				if not hiD or v > hiD then
					hi, hiD = i, v
				end
				if not loD or v < loD then
					lo, loD = i, v
				end
			end
		end
	end
	return hi, lo, hiD, loD
end

local function wear(item)
	pcall(function()
		if setthreadidentity then
			setthreadidentity(2)
		end
		RS.Function:InvokeServer('Equipment', { 'Wear', item })
	end)
	return wornId() == item.Value
end

local function flat(a, b)
	return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude
end

local function nearestSaw(pos)
	local folder = workspace:FindFirstChild('traps')
	local best, bd
	for _, t in ipairs(folder and folder:GetChildren() or {}) do
		local axe, pivot = t:FindFirstChild('Axe'), t:FindFirstChild('Pivot')
		if axe and pivot then
			local d = flat(pivot.Position, pos)
			if not bd or d < bd then
				best, bd = t, d
			end
		end
	end
	return best, bd
end

local function castFloor(from, skip)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = skip
	return workspace:Raycast(from, Vector3.new(0, -60, 0), params)
end

-- Stand beside a saw, out of its swing. Holds you in place until the floor there has loaded.
local function goBeside(saw, char, root, live)
	local pivot = saw.Pivot.CFrame
	local skip = { char, saw, workspace:FindFirstChild('Mobs') }
	task.spawn(function()
		pcall(LP.RequestStreamAroundAsync, LP, pivot.Position, 4)
	end)
	local rot = root.CFrame.Rotation
	local hold = pivot.Position + pivot.LookVector * REST - Vector3.new(0, 8, 0)
	local began, seen = os.clock(), 0
	while live() and os.clock() - began < 8 do
		char:PivotTo(CFrame.new(hold) * rot)
		root.AssemblyLinearVelocity = Vector3.zero
		root.AssemblyAngularVelocity = Vector3.zero
		local under = castFloor(pivot.Position - Vector3.new(0, 2, 0), skip)
		local spot
		for _, side in ipairs({ 1, -1 }) do
			local at = pivot.Position + pivot.LookVector * REST * side - Vector3.new(0, 8, 0)
			local floor = castFloor(at, skip)
			if not spot and under and floor and math.abs(floor.Position.Y - under.Position.Y) < 3 then
				spot = floor.Position + Vector3.new(0, 3.2, 0)
			end
		end
		seen = spot and seen + 1 or 0
		if seen >= 10 and os.clock() - began > 0.5 then
			char:PivotTo(CFrame.new(spot) * rot)
			root.AssemblyLinearVelocity = Vector3.zero
			return true
		end
		task.wait()
	end
	return false
end

local function finish(id, original, why)
	if run ~= id then
		return
	end
	run += 1
	S.on = false
	if original and wornId() ~= original.Value and original.Parent then
		wear(original)
	end
	if why then
		say(why)
	end
	note('stopped ' .. tostring(why))
	if type(S.onStop) == 'function' then
		pcall(S.onStop)
	end
end

local function loop(id)
	local char = LP.Character
	local root = char and char:FindFirstChild('HumanoidRootPart')
	local health = char and char:FindFirstChild('Entity') and char.Entity:FindFirstChild('Health')
	local original = itemById(wornId())
	local function live()
		return run == id and LP.Character == char and char.Parent and root.Parent and health.Value > 0
	end
	if not root or not health then
		return finish(id, original, 'wait until you have spawned.')
	end
	local hi, lo, hiD, loD = S.pick()
	if not hi or hi == lo or hi.Name == lo.Name then
		return finish(id, original, 'needs two different armors.')
	end
	if not nearestSaw(root.Position) then
		return finish(id, original, 'no saws here. They are in the Floor 1 dungeon.')
	end
	say(('%s (high), %s (low)'):format(hi.Name, lo.Name))
	note(('high %s %.0f low %s %.0f'):format(hi.Name, hiD, lo.Name, loD))

	do
		local saw, dist = nearestSaw(root.Position)
		if dist > NEAR then
			local back = char:GetPivot()
			note(('teleporting %.0f studs'):format(dist))
			if not goBeside(saw, char, root, live) then
				if char.Parent and root.Parent and health.Value > 0 then
					char:PivotTo(back)
					root.AssemblyLinearVelocity = Vector3.zero
				end
				return finish(id, original, 'the floor by the saw did not load, put you back.')
			end
			note('beside the saw')
		end
	end

	while live() do
		if wornId() ~= hi.Value and not wear(hi) then
			return finish(id, original, 'could not put on ' .. hi.Name .. '.')
		end
		task.wait(0.4)
		-- 0.5% slack: small mob hits keep knocking a little off
		while live() and health.Value < health.MaxValue * 0.995 do
			task.wait(0.1)
		end
		if not live() then
			break
		end
		local saw, dist = nearestSaw(root.Position)
		if not saw then
			return finish(id, original, 'the saws are gone.')
		end
		if dist > NEAR and not goBeside(saw, char, root, live) then -- you walked off or got moved
			return finish(id, original, 'could not get back to the saw.')
		end
		local pivot = saw.Pivot.Position
		local floor = castFloor(pivot - Vector3.new(0, 2, 0), { char, saw, workspace:FindFirstChild('Mobs') })
		if not floor then
			return finish(id, original, 'no floor under that saw.')
		end

		if flat(root.Position, pivot) < 10 and not goBeside(saw, char, root, live) then
			return finish(id, original, 'could not stand beside the saw.')
		end
		local home = char:GetPivot()
		local spot = CFrame.new(pivot.X, floor.Position.Y + 3.2, pivot.Z) * home.Rotation
		local first, second
		local conn = saw.Axe.Touched:Connect(function(part)
			if part.Parent ~= char then
				return
			end
			local now = os.clock()
			if not first then
				first = now
				note('hit 1 from ' .. health.Value)
				task.spawn(function()
					task.wait() -- let the saw's own hit go out first
					wear(lo)
					note('swapped, worn ' .. wornId())
				end)
			elseif not second and now - first >= SAW_COOLDOWN then
				second = now
				note('hit 2 from ' .. health.Value)
			end
		end)
		local began = os.clock()
		char:PivotTo(spot)
		root.AssemblyLinearVelocity = Vector3.zero
		while live() and not second and os.clock() - began < 8 do
			task.wait()
			local off = root.Position - spot.Position
			if Vector3.new(off.X, 0, off.Z).Magnitude > 1.5 then
				char:PivotTo(spot)
			end
		end
		conn:Disconnect()
		-- hop off and stay off while hit 2 lands; the big armor only goes on once you are clear
		local off = os.clock()
		while char.Parent and root.Parent and health.Value > 0 and os.clock() - off < 0.8 do
			if flat(root.Position, home.Position) > 3 then
				char:PivotTo(home)
				root.AssemblyLinearVelocity = Vector3.zero
			end
			task.wait()
		end
		if char.Parent and root.Parent and health.Value > 0 and flat(root.Position, pivot) < 8 then
			return finish(id, nil, 'could not get off the saw, left the low armor on.')
		end
		note('after ' .. health.Value .. '/' .. health.MaxValue)
		if not second and live() then
			return finish(id, original, 'the saw did not hit twice.')
		end
		S.rounds += 1
		if S.max and S.rounds >= S.max then
			return finish(id, original, 'done.')
		end
	end
	if run == id then
		finish(id, nil, 'stopped (you died or respawned).')
	elseif LP.Character == char and original and original.Parent and wornId() ~= original.Value then
		wear(original) -- switched off by hand
	end
end

function S.set(on)
	if on == S.on then
		return S.on
	end
	run += 1
	S.on = on == true
	if S.on then
		S.rounds = 0
		local id = run
		task.spawn(function()
			local ok, err = pcall(loop, id)
			if not ok then
				note('error ' .. tostring(err))
				finish(id, nil, 'error: ' .. tostring(err))
			end
		end)
	end
	return S.on
end

function S.build(tab, Library)
	local backToImmune = false
	local box = tab:AddRightGroupbox('Saw swap')
	box:AddToggle('SawSwap', {
		Text = 'Saw swap (Floor 1)',
		Default = false,
		Tooltip = 'Use on Floor 1. Teleports you to the nearest saw, wears your highest defense armor, takes a saw hit, swaps to your lowest defense armor, takes a second hit, hops off, heals and repeats. Turns on "Let saws hit, never kill" so the hits cannot kill you. Off puts your armor back.',
	}):OnChanged(function(on)
		-- 'Let saws hit, never kill' (TrapImmune.lua): a saw only hits while one hit cannot kill you.
		-- The weak armor counts as full health, so the second hit still gets through.
		local T = Library.Toggles or {}
		local safe, immune = T.TrapSurvivable, T.TrapImmune
		if on and safe then
			if not safe.Value then
				backToImmune = immune ~= nil and immune.Value == true
				safe:SetValue(true)
			end
		elseif on and immune and immune.Value then
			immune:SetValue(false) -- no such mode here: plain immunity would block every hit
		elseif not on and backToImmune then
			backToImmune = false
			if safe and safe.Value then
				safe:SetValue(false) -- you had full immunity on before
			end
		end
		if G.SB2SawSwap == S then
			S.set(on == true)
		end
	end)
	S.onStop = function()
		local t = Library.Toggles and Library.Toggles.SawSwap
		if t and t.Value then
			t:SetValue(false)
		end
	end
	return box
end

return S
