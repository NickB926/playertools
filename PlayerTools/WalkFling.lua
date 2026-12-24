--[[
	PlayerTools/WalkFling.lua — Infinite Yield's "walkfling" as a switch (Self tab).
	Runs the real IY command (as if you typed it). If IY isn't loaded, uses the same method here:
	noclip on, and your speed spikes for one frame.
	Turns itself off when you die, like the command. Never starts by itself.
	  getgenv().SB2WalkFling.set(true/false)
	  getgenv().SB2WalkFling.onStop = function() end   -- called when it stops by itself
]]
local VERSION = 'walkfling-v2-iy'
local POWER = 10000

local G = getgenv()
if type(G.SB2WalkFling) == 'table' and type(G.SB2WalkFling.set) == 'function' then
	pcall(G.SB2WalkFling.set, false)
end

local RunService = game:GetService('RunService')
local LP = game:GetService('Players').LocalPlayer

local S = { on = false, version = VERSION, steps = 0 }
G.SB2WalkFling = S
G.SB2WalkFlingOn = false

local run = 0
local clipConn
local clipped = {}

local function rootOf()
	local char = LP.Character
	local hum = char and char:FindFirstChildOfClass('Humanoid')
	local root = char and char:FindFirstChild('HumanoidRootPart')
	if hum and root and hum.Health > 0 then
		return root, char
	end
end

local function noclip(on)
	if clipConn then
		clipConn:Disconnect()
		clipConn = nil
	end
	if on then
		clipConn = RunService.Stepped:Connect(function()
			local char = LP.Character
			if not char then
				return
			end
			for _, p in ipairs(char:GetDescendants()) do
				if p:IsA('BasePart') and p.CanCollide then
					clipped[p] = true
					p.CanCollide = false
				end
			end
		end)
	else
		for p in pairs(clipped) do
			if p.Parent then
				p.CanCollide = true
			end
		end
		table.clear(clipped)
	end
end

-- Infinite Yield's own environment: has execCmd, addcmd and the walkflinging flag
local iyEnv
local function findIY()
	if iyEnv and type(rawget(iyEnv, 'execCmd')) == 'function' then
		return iyEnv
	end
	iyEnv = nil
	if type(getgc) ~= 'function' then
		return nil
	end
	for _, f in ipairs(getgc(false)) do
		if type(f) == 'function' and debug.info(f, 'n') == 'execCmd' and debug.info(f, 's') ~= '[C]' then
			local ok, env = pcall(getfenv, f)
			if ok and type(env) == 'table' and rawget(env, 'execCmd') == f and rawget(env, 'walkflinging') ~= nil then
				iyEnv = env
				return env
			end
		end
	end
end
S.findIY = findIY

-- IY does the flinging; this only notices when it stops (you died or typed unwalkfling)
local function watchIY(id, env, startChar)
	task.wait(0.5)
	while S.on and run == id do
		local root, char = rootOf()
		if not root or char ~= startChar or env.walkflinging ~= true then
			S.set(false)
			if type(S.onStop) == 'function' then
				pcall(S.onStop)
			end
			return
		end
		task.wait(0.2)
	end
end

local function loop(id, startChar)
	local nudge = 0.1
	while S.on and run == id do
		RunService.Heartbeat:Wait()
		if not S.on or run ~= id then
			break
		end
		local root, char = rootOf()
		if not root or char ~= startChar then
			S.set(false) -- died or respawned
			if type(S.onStop) == 'function' then
				pcall(S.onStop)
			end
			break
		end
		local vel = root.AssemblyLinearVelocity
		root.AssemblyLinearVelocity = vel * POWER + Vector3.new(0, POWER, 0)
		RunService.RenderStepped:Wait()
		-- always put the real speed back, even if it was switched off in between
		if root.Parent then
			root.AssemblyLinearVelocity = vel
		end
		RunService.Stepped:Wait()
		if root.Parent then
			root.AssemblyLinearVelocity = vel + Vector3.new(0, nudge, 0)
			nudge = -nudge
		end
		S.steps += 1
	end
end

function S.set(on)
	on = on == true
	if on == S.on then
		return S.on
	end
	if on then
		local root, char = rootOf()
		if not root then
			return false
		end
		S.on = true
		G.SB2WalkFlingOn = true
		run += 1
		local env = findIY()
		local sent = env and pcall(env.execCmd, 'walkfling')
		S.via = sent and 'iy' or 'own'
		if sent then
			task.spawn(watchIY, run, env, char)
		else
			noclip(true)
			task.spawn(loop, run, char)
		end
	else
		S.on = false
		run += 1
		if S.via == 'iy' and iyEnv then
			pcall(iyEnv.execCmd, 'unwalkfling')
		else
			noclip(false)
		end
		-- the loop restores your speed within this frame; anti fling waits until then
		local mine = run
		task.delay(0.25, function()
			if run == mine then
				G.SB2WalkFlingOn = false
			end
		end)
	end
	return S.on
end

return S
