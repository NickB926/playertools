-- MeshForge ultimate camera: cinematic angles while an ultimate builds up, snapping back to your normal camera
-- for the impact. Runs right after the Roblox camera each frame and blends toward the shot, so it eases in and
-- out smoothly and never breaks the default camera; screen shake still stacks on top.
--   S.ultCam.shot(kind, dur, opts)  kinds: 'low', 'orbit', 'sky', 'wide', 'push', 'top', 'follow'
--   S.ultCam.release(t)            blend back to the normal camera over t seconds
--   S.ultCam.punch(fov, t)         FOV kick for an impact
--   S.ultCam.claim()               an ultimate that cues its own shots calls this before it starts
-- Any ultimate that does not cue shots (Orrery, the scythe) gets an automatic sequence.
-- G.MFUltCamOn = false turns it all off.
local G = getgenv()
local S = G.MFSwing
assert(S, 'load MeshForge_Swings.lua first')
local RunService = game:GetService('RunService')
local TweenService = game:GetService('TweenService')
local lp = game:GetService('Players').LocalPlayer

local C = {}
local shot, w, wTarget, blendRate = nil, 0, 0, 5
local baseFov, fovNow
local smoothPos
local claimedAt = 0
local seq = 0
-- where the ultimate's action is happening (shots frame both you and this point); nil = just you
local focus, focusNow
local ULT_FLAGS = { 'MFOrreryUltimate', 'MFScytheUltimate', 'MFTempestUltimate', 'MFCrimsonUltimate', 'MFFrostUltimate', 'MFGearUltimate', 'MFVoidUltimate' }
local function ultRunning()
	for _, f in ipairs(ULT_FLAGS) do if G[f] == true then return true end end
	return false
end

local function root()
	local ch = lp.Character
	return ch and ch:FindFirstChild('HumanoidRootPart')
end
local function flat(v)
	v = Vector3.new(v.X, 0, v.Z)
	return v.Magnitude > 0.01 and v.Unit or Vector3.zAxis
end
local function ease(x) return x * x * (3 - 2 * x) end
-- only real ground counts (the terrain and the flatten baseplate): trees and props are ignored so the camera
-- doesn't jump around them
local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Include
local function groundList()
	local t = { workspace.Terrain }
	local bp = workspace:FindFirstChild('SB2LocalBaseplate'); if bp then t[2] = bp end
	return t
end
local function unblock(target, camPos)
	rp.FilterDescendantsInstances = groundList()
	local d = camPos - target
	local hit = workspace:Raycast(target, d, rp)
	if hit then return target + d.Unit * math.max(2, (hit.Position - target).Magnitude - 1) end
	return camPos
end

function C.enabled() return G.MFUltCamOn ~= false end
function C.claim() claimedAt = os.clock(); focus = nil; focusNow = nil end
-- point the shots at where the action is (a Vector3, or a function returning one); nil goes back to framing you
function C.focus(p) focus = p end
function C.shot(kind, dur, o)
	if not C.enabled() then return end
	local r = root(); if not r then return end
	o = o or {}
	seq += 1
	if o.focus ~= nil then focus = o.focus end
	local look = flat(o.look or r.CFrame.LookVector)
	shot = { kind = kind, t0 = os.clock(), dur = dur or 1.5, o = o, look = look, right = look:Cross(Vector3.yAxis).Unit, side = o.side or ((math.random() < 0.5) and 1 or -1), a0 = math.atan2(-look.Z, -look.X), id = seq }
	if w <= 0.001 then baseFov = workspace.CurrentCamera.FieldOfView end
	wTarget = 1; blendRate = o.blend or 5
	local id = seq
	if o.hold ~= true and dur then
		task.delay(dur, function() if shot and shot.id == id and o.thenRelease ~= false then C.release(o.releaseT or 0.5) end end)
	end
end
function C.release(t)
	if t and t < 0.3 and ultRunning() and C.enabled() and shot then
		local r = root()
		C.shot('impact', 2, { hold = true, blend = 7, look = shot.look, side = shot.side })
		return
	end
	wTarget = 0; blendRate = 1 / math.max(0.05, t or 0.4) * 1.6
	shot = shot and { kind = shot.kind, t0 = shot.t0, dur = shot.dur, o = shot.o, look = shot.look, right = shot.right, side = shot.side, a0 = shot.a0, id = -1, releasing = true } or nil
end
function C.punch(add, t)
	if not C.enabled() then return end
	local cam = workspace.CurrentCamera
	local base = baseFov or cam.FieldOfView
	cam.FieldOfView = math.clamp(base + (add or 12), 20, 115)
	TweenService:Create(cam, TweenInfo.new(t or 0.8, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { FieldOfView = base }):Play()
end
function C.active() return w > 0.01 end
function C.state() return shot and shot.kind, w, shot and shot.releasing end

-- keep the camera above the ground (and anything solid) right where the camera itself is
local MIN_H = 4
local function aboveGround(pos)
	rp.FilterDescendantsInstances = groundList()
	local hit = workspace:Raycast(pos + Vector3.new(0, 60, 0), Vector3.new(0, -260, 0), rp)
	if hit and pos.Y < hit.Position.Y + MIN_H then return Vector3.new(pos.X, hit.Position.Y + MIN_H, pos.Z) end
	return pos
end

-- where each shot puts the camera (pos, lookAt, fov) for elapsed time e (0..1) around the player at p.
-- Distances are multiplied by G.MFUltCamScale (default 2.4) so the huge ultimates fit in frame.
local function frame(s, p, e, el, span)
	local look, right, side, o = s.look, s.right, s.side, s.o
	local K = (tonumber(G.MFUltCamScale) or 2.4) * (1 + (span or 0) / 55)
	if s.kind == 'low' then
		-- hero angle from low down, slowly pushing in
		local d = (10 - 2 * e) * K
		local pos = p - look * 3 * K + right * side * d + Vector3.new(0, 2, 0)
		return pos, p + look * (6 + (o.ahead or 0)) + Vector3.new(0, 4 + e * 2, 0), 66
	elseif s.kind == 'orbit' then
		local a = s.a0 + side * el * (o.speed or 0.6)
		local d = (o.dist or 18) * K
		local pos = p + Vector3.new(math.cos(a) * d, ((o.h or 4) + e * 3) * K, math.sin(a) * d)
		return pos, p + Vector3.new(0, 4, 0), 68
	elseif s.kind == 'sky' then
		-- from behind you, looking up past you into the sky
		local pos = p - look * 12 * K + right * side * 4 * K + Vector3.new(0, 3, 0)
		return pos, p + look * 14 + Vector3.new(0, 36 + e * 8, 0), 80
	elseif s.kind == 'wide' then
		local d = (o.dist or 40) * K
		local pos = p - look * d + right * side * d * 0.35 + Vector3.new(0, d * 0.55 + e * 4, 0)
		return pos, p + Vector3.new(0, 3, 0) + look * (o.ahead or 0), 70
	elseif s.kind == 'impact' then
		-- high three-quarter view from behind, pulled back to take in the whole hit
		local d = 26 * K
		local pos = p - look * d + right * side * d * 0.4 + Vector3.new(0, d * 0.6 + e * 3, 0)
		return pos, p + Vector3.new(0, 2, 0), 72
	elseif s.kind == 'top' then
		local pos = p + Vector3.new(0.01, (o.h or 55) * K, 0) - look * 10
		return pos, p, 70
	elseif s.kind == 'push' then
		-- a fast dolly in toward you right before the hit (starts far, ends at a medium close-up)
		local d = (12 - 6 * ease(e)) * math.sqrt(K)
		local pos = p + look * d + right * side * 3 + Vector3.new(0, 4, 0)
		return pos, p + Vector3.new(0, 2.6, 0), 58 - 8 * e
	elseif s.kind == 'path' then
		-- fully scripted: o.path(e, el) returns pos, lookAt, fov
		return o.path(e, el)
	elseif s.kind == 'follow' then
		-- chase something (o.target() returns a position and an optional direction)
		local tp, dir = o.target()
		if not tp then return nil end
		dir = flat(dir or look)
		local pos = tp - dir * (o.dist or 16) * K + Vector3.new(0, (o.h or 6) * K, 0) + dir:Cross(Vector3.yAxis) * side * 5
		return pos, tp + dir * 8, 75
	end
end

if G.MFUltCamBound then
	pcall(function() RunService:UnbindFromRenderStep('MFUltCam') end)
	pcall(function() RunService:UnbindFromRenderStep('MFUltCamPre') end)
end
G.MFUltCamBound = true
-- The Roblox camera works out its angle from wherever the camera pointed last frame, so a cinematic shot looking
-- up at the sky would leave it tilted up (and swung under the ground) after the hand-back. Just before it runs,
-- give it back its own camera from last frame, so it never inherits a cinematic angle.
local lastDefault
RunService:BindToRenderStep('MFUltCamPre', Enum.RenderPriority.Camera.Value - 1, function()
	if lastDefault and (shot or w > 0.001) then workspace.CurrentCamera.CFrame = lastDefault else lastDefault = nil end
end)
RunService:BindToRenderStep('MFUltCam', Enum.RenderPriority.Camera.Value + 1, function(dt)
	if not shot and w <= 0.001 then return end
	local cam = workspace.CurrentCamera
	local r = root()
	if not r or not C.enabled() then
		if fovNow and baseFov then cam.FieldOfView = baseFov end
		shot = nil; w = 0; fovNow = nil; lastDefault = nil; focus = nil; focusNow = nil
		return
	end
	w = w + (wTarget - w) * math.min(1, dt * blendRate)
	if wTarget == 0 and w < 0.004 then
		w = 0; shot = nil; lastDefault = nil; focus = nil; focusNow = nil
		if fovNow and baseFov then cam.FieldOfView = baseFov end
		fovNow = nil
		return
	end
	-- remember what the Roblox camera itself produced this frame; it gets handed back to it next frame
	lastDefault = cam.CFrame
	local p = r.Position
	smoothPos = smoothPos and smoothPos:Lerp(p, math.min(1, dt * 8)) or p
	local el = os.clock() - shot.t0
	local e = math.clamp(el / math.max(0.05, shot.dur), 0, 1)
	local subj, span = smoothPos, 0
	local fp = focus
	if type(fp) == 'function' then local ok, v = pcall(fp); fp = ok and v or nil end
	if typeof(fp) == 'Vector3' then
		focusNow = focusNow and focusNow:Lerp(fp, math.min(1, dt * 6)) or fp
		subj = smoothPos:Lerp(focusNow, 0.5); span = (focusNow - smoothPos).Magnitude
	else focusNow = nil end
	local pos, at, fov = frame(shot, subj, e, el, span)
	if not pos then return end
	if shot.o.free then pos = aboveGround(pos) else pos = aboveGround(unblock(at, aboveGround(pos))) end
	local cin = CFrame.lookAt(pos, at)
	local k = ease(math.clamp(w, 0, 1))
	-- blend, then make sure the blended camera is above ground too (and still looking at the same spot)
	local blended = cam.CFrame:Lerp(cin, k)
	local safe = aboveGround(blended.Position)
	if safe ~= blended.Position then blended = blended.Rotation + safe end
	cam.CFrame = blended
	if shot.o.fov ~= false and baseFov then
		fovNow = baseFov + ((shot.o.fovValue or fov) - baseFov) * k
		cam.FieldOfView = fovNow
	end
end)

-- the automatic sequence for ultimates that do not cue their own shots
local FLAGS = ULT_FLAGS
local was = {}
if G.MFUltCamWatch then G.MFUltCamWatch:Disconnect() end
G.MFUltCamWatch = RunService.Heartbeat:Connect(function()
	for _, f in ipairs(FLAGS) do
		local on = G[f] == true
		if on and not was[f] then
			if os.clock() - claimedAt > 0.5 and C.enabled() then
				C.shot('low', 1.3, { thenRelease = false, hold = true })
				task.delay(1.3, function() if G[f] then C.shot('orbit', 1.6, { hold = true }) end end)
			end
		elseif not on and was[f] then
			if shot then C.release(0.4) end
		end
		was[f] = on
	end
end)

S.ultCam = C
print('[MeshForge] ultimate camera ready')
return true
