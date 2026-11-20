-- MeshForge M1 Grounded: realistic movesets that sit alongside the original (more cartoonish) ones.
-- No spins, flips, leaps or afterimages: every cut is a real weight shift — a small step in, the hips and
-- torso turning through the strike, the arms following, a short follow-through, then settling back into
-- the weapon's guard. Loaded after MeshForge_M1.lua (MeshForge_Load.lua runs it right after); safe to reload.
--   Sets: Kenjutsu (katana), Vanguard (greatsword), Harvest (scythe), Phalanx (spear / glaive),
--         Fencer (rapier), Staff Form (twinblade), Soldier (any sword), and 'By weapon (grounded)'.
local G = getgenv()
local S = G.MFSwing
assert(S and S.m1Sets and S.holds, 'load MeshForge_M1.lua first')
local W = S.swings

local function sw(len, keys) return { len = len, keys = keys } end
local function E(x) return { x, 0, 0 } end
-- every key starts from the weapon's guard and only lists what changes
local function typed(hold, len, keys)
	local used = {}
	for _, k in ipairs(keys) do for jn in pairs(k) do if jn ~= 't' then used[jn] = true end end end
	local out = {}
	for _, k in ipairs(keys) do
		local J = {}
		for jn, v in pairs(hold) do J[jn] = table.clone(v) end
		if used.Root then J.Root = { 0, 0, 0, 0, 0, 0 } end
		if used.RHip then J.RHip = J.RHip or { 0, 0, 0 } end
		if used.LHip then J.LHip = J.LHip or { 0, 0, 0 } end
		for jn, v in pairs(k) do if jn ~= 't' then J[jn] = v end end
		out[#out + 1] = { t = k.t, J = J }
	end
	return sw(len, out)
end

-- a plain one-handed guard for the 'Soldier' set (sword low and forward, off hand relaxed)
local GUARD = {
	Waist = { 0, 12, 0 }, Neck = { 0, -6, 0 },
	RShoulder = { 40, 0, 12 }, RElbow = E(40), RWrist = { 0, 0, 0 },
	LShoulder = { 18, 0, -16 }, LElbow = E(30),
	RHip = { 10, 0, 2 }, LHip = { -8, 0, -2 },
}
local H = S.holds

-- ===== Kenjutsu (katana): shomen, kesa-giri, rising reverse cut, thrust =====
local K = H.katana or GUARD
W['GK1 Shomen'] = typed(K, 0.78, {
	{ t = 0.00 },
	{ t = 0.20, Root = { 0, 0, 0, 0, 0.02, 0.15 }, Waist = { -6, 10, 0 }, RShoulder = { 148, 0, -14 }, RElbow = E(30), LShoulder = { 152, 0, 28 }, LElbow = E(38) },
	{ t = 0.33, Root = { 0, 0, 0, 0, -0.18, -0.7 }, Waist = { -12, 6, 0 }, RShoulder = { 62, 0, -16 }, RElbow = E(8), LShoulder = { 70, 0, 30 }, LElbow = E(14), RHip = { 30, 0, 0 }, LHip = { -18, 0, 0 } },
	{ t = 0.78, Root = { 0, 0, 0, 0, -0.12, -0.6 }, Waist = { -8, 8, 0 }, RShoulder = { 55, 0, -17 }, RElbow = E(20), LShoulder = { 62, 0, 32 }, LElbow = E(28), RHip = { 24, 0, 0 }, LHip = { -14, 0, 0 } },
})
W['GK2 Kesa-giri'] = typed(K, 0.76, {
	{ t = 0.00, Root = { 0, 0, 0, 0, -0.1, -0.45 } },
	{ t = 0.18, Root = { 0, 14, 0, 0, -0.02, -0.2 }, Waist = { 0, 34, 0 }, RShoulder = { 138, 0, 10 }, RElbow = E(35), LShoulder = { 128, 0, 50 }, LElbow = E(45) },
	{ t = 0.32, Root = { 0, -12, 0, 0, -0.2, -0.75 }, Waist = { -8, -30, 0 }, RShoulder = { 50, 0, -40 }, RElbow = E(6), LShoulder = { 55, 0, 20 }, LElbow = E(10), RHip = { 28, 0, 0 }, LHip = { -16, 0, 0 } },
	{ t = 0.76, Root = { 0, -10, 0, 0, -0.14, -0.65 }, Waist = { -6, -24, 0 }, RShoulder = { 46, 0, -34 }, RElbow = E(18), LShoulder = { 52, 0, 22 }, LElbow = E(22), RHip = { 22, 0, 0 }, LHip = { -12, 0, 0 } },
})
W['GK3 Gyaku-kesa'] = typed(K, 0.74, {
	{ t = 0.00, Root = { 0, -10, 0, 0, -0.14, -0.6 }, Waist = { -6, -24, 0 }, RShoulder = { 46, 0, -34 }, LShoulder = { 52, 0, 22 } },
	{ t = 0.16, Root = { 0, -18, 0, 0, -0.25, -0.4 }, Waist = { 6, -34, 0 }, RShoulder = { 25, 0, -45 }, RElbow = E(20), LShoulder = { 30, 0, 10 }, LElbow = E(25), RHip = { 20, 0, 0 }, LHip = { 10, 0, 0 } },
	{ t = 0.30, Root = { 0, 12, 0, 0, -0.06, -0.85 }, Waist = { -4, 30, 0 }, RShoulder = { 132, 0, 14 }, RElbow = E(12), LShoulder = { 122, 0, 48 }, LElbow = E(20), RHip = { 26, 0, 0 }, LHip = { -14, 0, 0 } },
	{ t = 0.74, Root = { 0, 8, 0, 0, -0.08, -0.75 }, Waist = { -2, 24, 0 }, RShoulder = { 118, 0, 8 }, RElbow = E(24), LShoulder = { 110, 0, 42 }, LElbow = E(30), RHip = { 20, 0, 0 }, LHip = { -10, 0, 0 } },
})
W['GK4 Tsuki'] = typed(K, 0.82, {
	{ t = 0.00 },
	{ t = 0.17, Root = { 0, 0, 0, 0, -0.1, 0.3 }, Waist = { 0, 20, 0 }, RShoulder = { 40, 0, -10 }, RElbow = E(95), LShoulder = { 48, 0, 30 }, LElbow = E(100), RHip = { 6, 0, 0 } },
	{ t = 0.29, Root = { 0, 0, 0, 0, -0.32, -1.35 }, Waist = { -8, 4, 0 }, RShoulder = { 88, 0, -14 }, RElbow = E(4), LShoulder = { 92, 0, 26 }, LElbow = E(8), RHip = { 46, 0, 0 }, LHip = { -28, 0, 0 } },
	{ t = 0.82, Root = { 0, 0, 0, 0, -0.24, -1.2 }, Waist = { -6, 6, 0 }, RShoulder = { 80, 0, -14 }, RElbow = E(16), LShoulder = { 84, 0, 26 }, LElbow = E(20), RHip = { 38, 0, 0 }, LHip = { -22, 0, 0 } },
})

-- ===== Vanguard (greatsword): heavy, slow, the whole body throws each cut =====
local GS = H.greatsword or GUARD
W['GV1 Falling Cleave'] = typed(GS, 1.0, {
	{ t = 0.00 },
	{ t = 0.32, Root = { 0, 6, 0, 0, 0.02, 0.25 }, Waist = { 10, 6, 0 }, Neck = { 6, 6, 0 }, RShoulder = { 150, 0, -6 }, RElbow = E(40), LShoulder = { 160, -30, 60 } },
	{ t = 0.48, Root = { 0, 0, 0, 0, -0.35, -0.9 }, Waist = { -24, 0, 0 }, Neck = { -6, 6, 0 }, RShoulder = { 50, 0, -8 }, RElbow = E(10), LShoulder = { 62, -30, 70 }, RHip = { 44, 0, 0 }, LHip = { -26, 0, 0 } },
	{ t = 1.00, Root = { 0, 0, 0, 0, -0.28, -0.8 }, Waist = { -18, -2, 0 }, RShoulder = { 46, 0, -8 }, RElbow = E(24), LShoulder = { 60, -30, 72 }, RHip = { 36, 0, 0 }, LHip = { -20, 0, 0 } },
})
W['GV2 Horizontal Sweep'] = typed(GS, 1.0, {
	{ t = 0.00, Root = { 0, 0, 0, 0, -0.25, -0.7 } },
	{ t = 0.30, Root = { 0, 28, 0, 0, -0.18, -0.4 }, Waist = { 0, 45, 0 }, RShoulder = { 85, 0, 40 }, RElbow = E(30), LShoulder = { 95, -10, 90 } },
	{ t = 0.48, Root = { 0, -26, 0, 0, -0.3, -0.8 }, Waist = { -6, -40, 0 }, RShoulder = { 88, 0, -30 }, RElbow = E(8), LShoulder = { 82, -40, 50 }, RHip = { 30, 0, 0 }, LHip = { -20, 0, 0 } },
	{ t = 1.00, Root = { 0, -22, 0, 0, -0.24, -0.7 }, Waist = { -4, -34, 0 }, RShoulder = { 78, 0, -24 }, RElbow = E(20), LShoulder = { 76, -40, 56 }, RHip = { 24, 0, 0 }, LHip = { -16, 0, 0 } },
})
W['GV3 Rising Return'] = typed(GS, 0.95, {
	{ t = 0.00, Root = { 0, -22, 0, 0, -0.24, -0.7 }, Waist = { -4, -34, 0 } },
	{ t = 0.26, Root = { 0, -14, 0, 0, -0.4, -0.5 }, Waist = { 10, -20, 0 }, RShoulder = { 20, 0, -6 }, RElbow = E(20), LShoulder = { 30, -30, 70 }, RHip = { 30, 0, 0 }, LHip = { 22, 0, 0 } },
	{ t = 0.44, Root = { 0, 12, 0, 0, 0, -0.95 }, Waist = { -8, 18, 0 }, Neck = { 8, 0, 0 }, RShoulder = { 150, 0, -6 }, RElbow = E(14), LShoulder = { 155, -30, 64 }, RHip = { 32, 0, 0 }, LHip = { -18, 0, 0 } },
	{ t = 0.95, Root = { 0, 8, 0, 0, -0.04, -0.85 }, Waist = { -4, 14, 0 }, RShoulder = { 138, 0, -6 }, RElbow = E(26), LShoulder = { 144, -30, 66 }, RHip = { 26, 0, 0 }, LHip = { -14, 0, 0 } },
})
W['GV4 Committed Cut'] = typed(GS, 1.15, {
	{ t = 0.00, Root = { 0, 8, 0, 0, -0.04, -0.8 }, RShoulder = { 138, 0, -6 }, LShoulder = { 144, -30, 66 } },
	{ t = 0.36, Root = { 0, 14, 0, 0, 0, -0.5 }, Waist = { 14, 14, 0 }, Neck = { 8, 0, 0 }, RShoulder = { 168, 0, -6 }, RElbow = E(44), LShoulder = { 172, -30, 58 } },
	{ t = 0.54, Root = { 0, -4, 0, 0, -0.5, -1.4 }, Waist = { -30, -4, 0 }, Neck = { -8, 0, 0 }, RShoulder = { 40, 0, -8 }, RElbow = E(4), LShoulder = { 50, -30, 72 }, RHip = { 58, 0, 0 }, LHip = { -34, 0, 0 } },
	{ t = 1.15, Root = { 0, -4, 0, 0, -0.42, -1.3 }, Waist = { -24, -4, 0 }, RShoulder = { 40, 0, -8 }, RElbow = E(18), LShoulder = { 50, -30, 74 }, RHip = { 48, 0, 0 }, LHip = { -28, 0, 0 } },
})

-- ===== Harvest (scythe): pulls and draws — the blade is dragged through, not twirled =====
local SC = H.scythe or GUARD
W['GH1 Draw Cut'] = typed(SC, 0.9, {
	{ t = 0.00 },
	{ t = 0.24, Root = { 0, -28, 0, 0, -0.1, 0 }, Waist = { 0, -20, 0 }, RShoulder = { 40, 0, 30 }, LShoulder = { 55, 60, 112 } },
	{ t = 0.42, Root = { 0, 30, 0, 0, -0.26, -0.6 }, Waist = { -8, 30, 0 }, RShoulder = { 30, 0, 10 }, RElbow = E(70), LShoulder = { 25, 55, 80 }, Grip = { 30, 14, -16 }, RHip = { 28, 0, 0 }, LHip = { -16, 0, 0 } },
	{ t = 0.90, Root = { 0, 26, 0, 0, -0.2, -0.5 }, Waist = { -6, 26, 0 }, RShoulder = { 28, 0, 12 }, RElbow = E(66), LShoulder = { 26, 56, 84 }, Grip = { 24, 14, -16 }, RHip = { 22, 0, 0 }, LHip = { -12, 0, 0 } },
})
W['GH2 Low Reap'] = typed(SC, 0.92, {
	{ t = 0.00, Root = { 0, 26, 0, 0, -0.2, -0.5 } },
	{ t = 0.24, Root = { 0, 36, 0, 0, -0.32, -0.3 }, Waist = { 8, 40, 0 }, RShoulder = { 20, 0, 25 }, RElbow = E(40), LShoulder = { 45, 60, 115 }, RHip = { 30, 0, 0 }, LHip = { 20, 0, 0 } },
	{ t = 0.44, Root = { 0, -24, 0, 0, -0.42, -0.7 }, Waist = { 12, -30, 0 }, RShoulder = { 25, 0, 5 }, RElbow = E(75), LShoulder = { 20, 50, 70 }, Grip = { 25, 14, -16 }, RHip = { 40, 0, 0 }, LHip = { -10, 0, 0 } },
	{ t = 0.92, Root = { 0, -20, 0, 0, -0.34, -0.6 }, Waist = { 8, -26, 0 }, RShoulder = { 24, 0, 8 }, RElbow = E(70), LShoulder = { 22, 52, 74 }, Grip = { 20, 14, -16 }, RHip = { 32, 0, 0 }, LHip = { -8, 0, 0 } },
})
W['GH3 Overhead Hook'] = typed(SC, 0.95, {
	{ t = 0.00, Root = { 0, -20, 0, 0, -0.3, -0.5 } },
	{ t = 0.28, Root = { 0, 0, 0, 0, 0, 0.1 }, Waist = { -8, 0, 0 }, RShoulder = { 120, 0, 15 }, RElbow = E(30), LShoulder = { 140, 40, 70 }, Grip = { -20, 14, -16 } },
	{ t = 0.46, Root = { 0, 0, 0, 0, -0.3, -0.9 }, Waist = { -18, 0, 0 }, RShoulder = { 40, 0, 15 }, RElbow = E(60), LShoulder = { 40, 55, 85 }, Grip = { 30, 14, -16 }, RHip = { 36, 0, 0 }, LHip = { -20, 0, 0 } },
	{ t = 0.95, Root = { 0, 0, 0, 0, -0.24, -0.8 }, Waist = { -14, 2, 0 }, RShoulder = { 34, 0, 15 }, RElbow = E(58), LShoulder = { 36, 56, 90 }, Grip = { 22, 14, -16 }, RHip = { 28, 0, 0 }, LHip = { -16, 0, 0 } },
})
W['GH4 Haft Strike'] = typed(SC, 0.85, {
	{ t = 0.00 },
	{ t = 0.18, Root = { 0, 18, 0, 0, -0.1, 0.2 }, Waist = { 0, 30, 0 }, RShoulder = { 10, 0, 20 }, RElbow = E(90) },
	{ t = 0.30, Root = { 0, -10, 0, 0, -0.22, -1.0 }, Waist = { -6, -10, 0 }, RShoulder = { 70, 0, 10 }, RElbow = E(15), LShoulder = { 60, 50, 95 }, RHip = { 40, 0, 0 }, LHip = { -24, 0, 0 } },
	{ t = 0.85, Root = { 0, -8, 0, 0, -0.16, -0.85 }, Waist = { -4, -6, 0 }, RShoulder = { 60, 0, 12 }, RElbow = E(28), LShoulder = { 54, 52, 98 }, RHip = { 32, 0, 0 }, LHip = { -18, 0, 0 } },
})

-- ===== Phalanx (spear / glaive): tight, repeatable thrusts and a short butt-end check =====
local function phalanx(hold, tag)
	W[tag .. '1 Thrust'] = typed(hold, 0.62, {
		{ t = 0.00 },
		{ t = 0.12, Root = { 0, 4, 0, 0, -0.06, 0.25 }, RShoulder = { 18, 0, 12 }, RElbow = E(90) },
		{ t = 0.24, Root = { 0, -4, 0, 0, -0.2, -1.1 }, Waist = { -4, 22, 0 }, RShoulder = { 62, 0, 6 }, RElbow = E(14), RHip = { 40, 0, 0 }, LHip = { -24, 0, 0 } },
		{ t = 0.62, Root = { 0, -2, 0, 0, -0.14, -0.9 }, Waist = { -2, 24, 0 }, RShoulder = { 50, 0, 8 }, RElbow = E(30), RHip = { 32, 0, 0 }, LHip = { -18, 0, 0 } },
	})
	W[tag .. '2 Double Thrust'] = typed(hold, 0.78, {
		{ t = 0.00, Root = { 0, 0, 0, 0, -0.12, -0.8 } },
		{ t = 0.10, Root = { 0, 4, 0, 0, -0.08, -0.4 }, RShoulder = { 20, 0, 12 }, RElbow = E(85) },
		{ t = 0.20, Root = { 0, -4, 0, 0, -0.18, -1.0 }, RShoulder = { 60, 0, 6 }, RElbow = E(16), RHip = { 34, 0, 0 }, LHip = { -20, 0, 0 } },
		{ t = 0.32, Root = { 0, 4, 0, 0, -0.1, -0.6 }, RShoulder = { 22, 0, 12 }, RElbow = E(85) },
		{ t = 0.44, Root = { 0, -5, 0, 0, -0.24, -1.3 }, RShoulder = { 64, 0, 6 }, RElbow = E(10), RHip = { 44, 0, 0 }, LHip = { -26, 0, 0 } },
		{ t = 0.78, Root = { 0, -3, 0, 0, -0.18, -1.15 }, RShoulder = { 54, 0, 8 }, RElbow = E(26), RHip = { 36, 0, 0 }, LHip = { -20, 0, 0 } },
	})
	W[tag .. '3 Low Sweep'] = typed(hold, 0.85, {
		{ t = 0.00, Root = { 0, -3, 0, 0, -0.18, -1.0 } },
		{ t = 0.22, Root = { 0, -30, 0, 0, -0.2, -0.6 }, Waist = { 0, -5, 0 }, RShoulder = { 40, 0, 35 } },
		{ t = 0.42, Root = { 0, 34, 0, 0, -0.32, -0.8 }, Waist = { 6, 50, 0 }, RShoulder = { 55, 0, 15 }, RElbow = E(40), RHip = { 30, 0, 0 }, LHip = { -12, 0, 0 } },
		{ t = 0.85, Root = { 0, 28, 0, 0, -0.24, -0.7 }, Waist = { 4, 44, 0 }, RShoulder = { 48, 0, 15 }, RElbow = E(50), RHip = { 24, 0, 0 }, LHip = { -10, 0, 0 } },
	})
	W[tag .. '4 Driving Lunge'] = typed(hold, 0.95, {
		{ t = 0.00, Root = { 0, 20, 0, 0, -0.2, -0.6 } },
		{ t = 0.22, Root = { 0, 6, 0, 0, -0.25, 0.3 }, Waist = { 6, 36, 0 }, RShoulder = { 15, 0, 14 }, RElbow = E(100), RHip = { 20, 0, 0 }, LHip = { 14, 0, 0 } },
		{ t = 0.36, Root = { 0, -6, 0, 0, -0.45, -1.9 }, Waist = { -10, 18, 0 }, RShoulder = { 70, 0, 4 }, RElbow = E(4), RHip = { 62, 0, 0 }, LHip = { -38, 0, 0 } },
		{ t = 0.95, Root = { 0, -4, 0, 0, -0.38, -1.75 }, Waist = { -8, 20, 0 }, RShoulder = { 62, 0, 6 }, RElbow = E(18), RHip = { 52, 0, 0 }, LHip = { -32, 0, 0 } },
	})
end
phalanx(H.spear or GUARD, 'GP')
phalanx(H.glaive or H.spear or GUARD, 'GG')

-- ===== Fencer (rapier): small, precise blade work driven from the legs =====
local RP = H.rapier or GUARD
W['GF1 Extension'] = typed(RP, 0.62, {
	{ t = 0.00 },
	{ t = 0.10, RShoulder = { 78, 0, 6 }, RElbow = E(38) },
	{ t = 0.22, Root = { 0, 0, 0, 0, -0.32, -1.4 }, RShoulder = { 90, 0, 2 }, RElbow = E(0), LShoulder = { 26, 0, -78 }, LElbow = E(60), RHip = { 55, 0, 0 }, LHip = { -32, 0, 0 } },
	{ t = 0.62, Root = { 0, 0, 0, 0, -0.26, -1.25 }, RShoulder = { 86, 0, 3 }, RElbow = E(8), LShoulder = { 28, 0, -76 }, LElbow = E(70), RHip = { 46, 0, 0 }, LHip = { -26, 0, 0 } },
})
W['GF2 Parry Riposte'] = typed(RP, 0.62, {
	{ t = 0.00, Root = { 0, 0, 0, 0, -0.26, -1.1 } },
	{ t = 0.12, Root = { 0, 6, 0, 0, -0.12, -0.4 }, RShoulder = { 82, 0, 30 }, RElbow = E(30), RWrist = { 0, 0, 25 } },
	{ t = 0.26, Root = { 0, -4, 0, 0, -0.28, -1.2 }, RShoulder = { 88, 0, -6 }, RElbow = E(4), RWrist = { 0, 0, -8 }, RHip = { 48, 0, 0 }, LHip = { -28, 0, 0 } },
	{ t = 0.62, Root = { 0, -3, 0, 0, -0.22, -1.05 }, RShoulder = { 84, 0, -2 }, RElbow = E(12), RWrist = { 0, 0, -4 }, RHip = { 40, 0, 0 }, LHip = { -22, 0, 0 } },
})
W['GF3 Disengage'] = typed(RP, 0.66, {
	{ t = 0.00, Root = { 0, -3, 0, 0, -0.22, -1.0 } },
	{ t = 0.14, Root = { 0, 0, 0, 0, -0.1, -0.3 }, RShoulder = { 72, 0, -12 }, RElbow = E(35), RWrist = { 0, 0, -20 } },
	{ t = 0.24, RShoulder = { 74, 0, 14 }, RElbow = E(30), RWrist = { 0, 0, 20 } },
	{ t = 0.34, Root = { 0, 0, 0, 0, -0.3, -1.3 }, RShoulder = { 90, 0, 0 }, RElbow = E(0), RWrist = { 0, 0, 0 }, RHip = { 52, 0, 0 }, LHip = { -30, 0, 0 } },
	{ t = 0.66, Root = { 0, 0, 0, 0, -0.24, -1.15 }, RShoulder = { 86, 0, 2 }, RElbow = E(10), RHip = { 44, 0, 0 }, LHip = { -24, 0, 0 } },
})
W['GF4 Balestra Lunge'] = typed(RP, 0.85, {
	{ t = 0.00 },
	{ t = 0.16, Root = { 0, 0, 0, 0, 0.12, -0.5 }, RShoulder = { 70, 0, 6 }, RElbow = E(40), RHip = { 14, 0, 0 }, LHip = { 8, 0, 0 } },
	{ t = 0.24, Root = { 0, 0, 0, 0, -0.08, -0.8 }, RHip = { 10, 0, 0 }, LHip = { -6, 0, 0 } },
	{ t = 0.36, Root = { 0, 0, 0, 0, -0.48, -2.2 }, RShoulder = { 92, 0, 0 }, RElbow = E(0), LShoulder = { 22, 0, -84 }, LElbow = E(30), RHip = { 70, 0, 0 }, LHip = { -42, 0, 0 } },
	{ t = 0.85, Root = { 0, 0, 0, 0, -0.42, -2.05 }, RShoulder = { 88, 0, 2 }, RElbow = E(8), LShoulder = { 24, 0, -82 }, LElbow = E(40), RHip = { 62, 0, 0 }, LHip = { -36, 0, 0 } },
})

-- ===== Staff Form (twinblade): short alternating end strikes, the staff turned with the hips =====
local TW = H.twinblade or GUARD
W['GT1 Front End'] = typed(TW, 0.66, {
	{ t = 0.00 },
	{ t = 0.16, Root = { 0, 22, 0, 0, -0.1, 0 }, Waist = { 0, 24, 0 } },
	{ t = 0.30, Root = { 0, -24, 0, 0, -0.2, -0.6 }, Waist = { -4, -28, 0 }, RHip = { 28, 0, 0 }, LHip = { -16, 0, 0 } },
	{ t = 0.66, Root = { 0, -20, 0, 0, -0.15, -0.5 }, Waist = { -2, -22, 0 }, RHip = { 22, 0, 0 }, LHip = { -12, 0, 0 } },
})
W['GT2 Back End'] = typed(TW, 0.66, {
	{ t = 0.00, Root = { 0, -20, 0, 0, -0.15, -0.5 }, Waist = { -2, -22, 0 } },
	{ t = 0.16, Root = { 0, -30, 0, 0, -0.12, -0.3 }, Waist = { 0, -34, 0 } },
	{ t = 0.30, Root = { 0, 26, 0, 0, -0.22, -0.7 }, Waist = { -4, 30, 0 }, RHip = { -14, 0, 0 }, LHip = { 28, 0, 0 } },
	{ t = 0.66, Root = { 0, 22, 0, 0, -0.16, -0.6 }, Waist = { -2, 24, 0 }, RHip = { -10, 0, 0 }, LHip = { 22, 0, 0 } },
})
W['GT3 Rising Block Cut'] = typed(TW, 0.72, {
	{ t = 0.00, Root = { 0, 22, 0, 0, -0.16, -0.6 } },
	{ t = 0.18, Root = { 0, 0, 0, 0, -0.32, -0.3 }, Waist = { 10, 0, 0 }, RShoulder = { 20, 0, 5 }, LShoulder = { 110, -55, 112 }, RHip = { 26, 0, 0 }, LHip = { 20, 0, 0 } },
	{ t = 0.32, Root = { 0, 0, 0, 0, 0.02, -0.8 }, Waist = { -6, 0, 0 }, RShoulder = { 90, 0, 5 }, LShoulder = { 165, -55, 112 }, RHip = { 26, 0, 0 }, LHip = { -14, 0, 0 } },
	{ t = 0.72, Root = { 0, 0, 0, 0, -0.04, -0.7 }, Waist = { -4, 0, 0 }, RShoulder = { 78, 0, 5 }, LShoulder = { 158, -55, 112 }, RHip = { 20, 0, 0 }, LHip = { -10, 0, 0 } },
})
W['GT4 Pressing Strike'] = typed(TW, 0.85, {
	{ t = 0.00, Root = { 0, 0, 0, 0, -0.04, -0.7 } },
	{ t = 0.20, Root = { 0, 18, 0, 0, -0.16, -0.4 }, Waist = { 4, 22, 0 } },
	{ t = 0.34, Root = { 0, -14, 0, 0, -0.38, -1.5 }, Waist = { -10, -18, 0 }, RHip = { 50, 0, 0 }, LHip = { -30, 0, 0 } },
	{ t = 0.85, Root = { 0, -10, 0, 0, -0.3, -1.35 }, Waist = { -6, -14, 0 }, RHip = { 42, 0, 0 }, LHip = { -24, 0, 0 } },
})

-- ===== Soldier (any one-handed sword): forehand, backhand, overhead, thrust =====
W['GS1 Forehand'] = typed(GUARD, 0.66, {
	{ t = 0.00 },
	{ t = 0.16, Root = { 0, 14, 0, 0, -0.04, 0.1 }, Waist = { 0, 32, 0 }, RShoulder = { 100, 0, 60 }, RElbow = E(50), LShoulder = { 30, 0, -10 } },
	{ t = 0.30, Root = { 0, -14, 0, 0, -0.16, -0.6 }, Waist = { -6, -30, 0 }, RShoulder = { 80, 0, -30 }, RElbow = E(8), LShoulder = { 14, 0, -26 }, RHip = { 28, 0, 0 }, LHip = { -16, 0, 0 } },
	{ t = 0.66, Root = { 0, -10, 0, 0, -0.12, -0.5 }, Waist = { -4, -24, 0 }, RShoulder = { 70, 0, -22 }, RElbow = E(22), LShoulder = { 16, 0, -22 }, RHip = { 22, 0, 0 }, LHip = { -12, 0, 0 } },
})
W['GS2 Backhand'] = typed(GUARD, 0.66, {
	{ t = 0.00, Root = { 0, -10, 0, 0, -0.12, -0.5 }, Waist = { -4, -24, 0 }, RShoulder = { 70, 0, -22 } },
	{ t = 0.16, Root = { 0, -18, 0, 0, -0.1, -0.3 }, Waist = { 0, -36, 0 }, RShoulder = { 95, 0, -45 }, RElbow = E(55) },
	{ t = 0.30, Root = { 0, 14, 0, 0, -0.18, -0.7 }, Waist = { -6, 30, 0 }, RShoulder = { 85, 0, 55 }, RElbow = E(6), RHip = { 30, 0, 0 }, LHip = { -16, 0, 0 } },
	{ t = 0.66, Root = { 0, 10, 0, 0, -0.14, -0.6 }, Waist = { -4, 24, 0 }, RShoulder = { 75, 0, 45 }, RElbow = E(20), RHip = { 24, 0, 0 }, LHip = { -12, 0, 0 } },
})
W['GS3 Overhead'] = typed(GUARD, 0.74, {
	{ t = 0.00, Root = { 0, 10, 0, 0, -0.14, -0.6 } },
	{ t = 0.20, Root = { 0, 4, 0, 0, 0.02, -0.2 }, Waist = { -6, 10, 0 }, RShoulder = { 160, 0, 10 }, RElbow = E(45), LShoulder = { 40, 0, -20 } },
	{ t = 0.34, Root = { 0, 0, 0, 0, -0.24, -0.9 }, Waist = { -16, 4, 0 }, RShoulder = { 55, 0, 4 }, RElbow = E(6), LShoulder = { 12, 0, -30 }, RHip = { 34, 0, 0 }, LHip = { -20, 0, 0 } },
	{ t = 0.74, Root = { 0, 0, 0, 0, -0.18, -0.8 }, Waist = { -10, 6, 0 }, RShoulder = { 48, 0, 6 }, RElbow = E(22), LShoulder = { 16, 0, -24 }, RHip = { 28, 0, 0 }, LHip = { -16, 0, 0 } },
})
W['GS4 Thrust'] = typed(GUARD, 0.78, {
	{ t = 0.00, Root = { 0, 0, 0, 0, -0.18, -0.8 } },
	{ t = 0.16, Root = { 0, 10, 0, 0, -0.1, -0.3 }, Waist = { 0, 24, 0 }, RShoulder = { 50, 0, 20 }, RElbow = E(100) },
	{ t = 0.28, Root = { 0, -6, 0, 0, -0.3, -1.4 }, Waist = { -6, -10, 0 }, RShoulder = { 90, 0, 4 }, RElbow = E(2), LShoulder = { 20, 0, -40 }, RHip = { 48, 0, 0 }, LHip = { -28, 0, 0 } },
	{ t = 0.78, Root = { 0, -4, 0, 0, -0.24, -1.25 }, Waist = { -4, -8, 0 }, RShoulder = { 84, 0, 6 }, RElbow = E(14), LShoulder = { 20, 0, -36 }, RHip = { 40, 0, 0 }, LHip = { -24, 0, 0 } },
})

-- ---------- register the sets (originals untouched) ----------
local SETS = {
	['Kenjutsu'] = { { 'GK1 Shomen', 'GK2 Kesa-giri', 'GK3 Gyaku-kesa', 'GK4 Tsuki' }, K },
	['Vanguard'] = { { 'GV1 Falling Cleave', 'GV2 Horizontal Sweep', 'GV3 Rising Return', 'GV4 Committed Cut' }, GS },
	['Harvest'] = { { 'GH1 Draw Cut', 'GH2 Low Reap', 'GH3 Overhead Hook', 'GH4 Haft Strike' }, SC },
	['Phalanx'] = { { 'GP1 Thrust', 'GP2 Double Thrust', 'GP3 Low Sweep', 'GP4 Driving Lunge' }, H.spear or GUARD },
	['Phalanx (glaive)'] = { { 'GG1 Thrust', 'GG2 Double Thrust', 'GG3 Low Sweep', 'GG4 Driving Lunge' }, H.glaive or H.spear or GUARD },
	['Fencer'] = { { 'GF1 Extension', 'GF2 Parry Riposte', 'GF3 Disengage', 'GF4 Balestra Lunge' }, RP },
	['Staff Form'] = { { 'GT1 Front End', 'GT2 Back End', 'GT3 Rising Block Cut', 'GT4 Pressing Strike' }, TW },
	['Soldier'] = { { 'GS1 Forehand', 'GS2 Backhand', 'GS3 Overhead', 'GS4 Thrust' }, GUARD },
}
S.m1Bases = S.m1Bases or {}
for name, v in pairs(SETS) do S.m1Sets[name] = v[1]; S.m1Bases[name] = v[2] end
S.m1ByTypeGrounded = { katana = 'Kenjutsu', greatsword = 'Vanguard', scythe = 'Harvest', spear = 'Phalanx',
	glaive = 'Phalanx (glaive)', rapier = 'Fencer', twinblade = 'Staff Form' }

-- 'By weapon (grounded)' picks the grounded set for the equipped design's weapon type (Soldier otherwise)
-- (re-wrap only the original: if M1 was reloaded, its fresh resolve is the one to wrap)
local origResolve = (S.m1Resolve == S._m1ResolveWrap and S._m1ResolveOrig) or S.m1Resolve
S._m1ResolveOrig = origResolve
function S._m1ResolveWrap(name)
	name = name or S.m1Set
	if name ~= 'By weapon (grounded)' then return origResolve(name) end
	local MF = G.MeshForge
	local typ = MF and MF.weaponType and MF.weaponType(G.MeshForgeDesign)
	local set = (typ and S.m1ByTypeGrounded[typ]) or 'Soldier'
	return set, S.m1Sets[set], S.m1Bases[set]
end
S.m1Resolve = S._m1ResolveWrap
S.m1Sets['By weapon (grounded)'] = {} -- placeholder; playStep and the demo both go through m1Resolve

for _, n in ipairs({ 'By weapon (grounded)', 'Kenjutsu', 'Vanguard', 'Harvest', 'Phalanx', 'Fencer', 'Staff Form', 'Soldier' }) do
	if not table.find(S.m1Order, n) then S.m1Order[#S.m1Order + 1] = n end
end
print('[MeshForge] grounded movesets ready (' .. #S.m1Order .. ' movesets in the menu)')
