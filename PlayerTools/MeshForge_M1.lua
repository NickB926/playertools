-- MeshForge M1: replaces the game's M1 swing animations with custom combo movesets.
-- When the game starts one of its SwingN tracks (or you click and it plays none), the next step of the
-- chosen moveset plays in full-replace mode. Steps always go in order (1,2,3,4,1...), and a click while a
-- step is still mid-swing is queued instead of cutting it off, so no move loses its second half.
-- The game's track keeps running underneath, so its hit timing / damage are untouched.
local G = getgenv()
local RS = game:GetService('ReplicatedStorage')
local UIS = game:GetService('UserInputService')
local Players = game:GetService('Players')
local lp = Players.LocalPlayer
local S = G.MFSwing
assert(S and S.play, 'load MeshForge_Swings.lua first')

-- combat stance every moveset rests in between steps (joints a move doesn't animate sit here)
local STANCE = {
	Root = { 0, -18, 0 }, Waist = { 0, 14, 0 }, Neck = { 0, 4, 0 },
	RShoulder = { 55, 0, 18 }, RElbow = { 42, 0, 0 }, RWrist = { 0, 0, 0 },
	LShoulder = { 28, 0, -22 }, LElbow = { 38, 0, 0 },
	RHip = { 14, 0, 4 }, LHip = { -10, 0, -4 },
}
local HEAVY = {
	Root = { 0, 0, 0, 0, -0.15, 0 }, Waist = { -6, 0, 0 }, Neck = { 0, 0, 0 },
	RShoulder = { 70, 0, 10 }, RElbow = { 35, 0, 0 }, LShoulder = { 62, 0, -6 }, LElbow = { 40, 0, 0 },
	RHip = { 18, 0, 6 }, LHip = { -12, 0, -6 },
}

local W = S.swings
local function sw(len, keys, events) return { len = len, keys = keys, events = events } end

-- ===== Crimson Dance: fast, flowing, every cut leads into the next =====
W['CD1 Rising Cut'] = sw(0.55, {
	{ t = 0.00, J = { Root = { 0, -30, 0, 0, -0.1, 0 }, Waist = { 4, -30, 0 }, RShoulder = { 25, 0, 40 }, RElbow = { 30, 0, 0 }, RWrist = { 0, 0, 30 }, LShoulder = { 30, 0, -30 } } },
	{ t = 0.12, J = { Root = { 0, -38, 0, 0, -0.16, 0 }, Waist = { 6, -40, 0 }, RShoulder = { 12, 0, 48 }, RElbow = { 22, 0, 0 }, RWrist = { 0, 0, 38 }, LShoulder = { 32, 0, -34 } } },
	{ t = 0.21, J = { Root = { 0, -15, 0, 0, -0.02, 0 }, Waist = { -2, 5, 0 }, RShoulder = { 95, 0, 20 }, RElbow = { 8, 0, 0 }, RWrist = { 0, 0, 0 }, LShoulder = { 22, 0, -45 } } },
	{ t = 0.29, J = { Root = { 0, -4, 0, 0, 0.1, 0 }, Waist = { -10, 38, 0 }, RShoulder = { 160, 0, -14 }, RElbow = { 12, 0, 0 }, RWrist = { 0, 0, -32 }, LShoulder = { 15, 0, -58 } } },
	{ t = 0.55, J = { Root = { 0, -8, 0, 0, 0.02, 0 }, Waist = { -6, 34, 0 }, RShoulder = { 150, 0, -12 }, RElbow = { 24, 0, 0 }, RWrist = { 0, 0, -26 }, LShoulder = { 20, 0, -46 } } },
}, { { t = 0.24, fn = 'slash' } })
W['CD2 Return Cut'] = sw(0.55, {
	{ t = 0.00, J = { Root = { 0, 6, 0 }, Waist = { -4, 40, 0 }, RShoulder = { 152, 0, -20 }, RElbow = { 26, 0, 0 }, RWrist = { 0, 0, -28 }, LShoulder = { 20, 0, -44 } } },
	{ t = 0.10, J = { Root = { 0, 12, 0, 0, -0.04, 0 }, Waist = { -2, 50, 0 }, RShoulder = { 162, 0, -30 }, RElbow = { 30, 0, 0 }, RWrist = { 0, 0, -36 } } },
	{ t = 0.19, J = { Root = { 0, -8, 0, 0, -0.08, 0 }, Waist = { -6, 2, 0 }, RShoulder = { 98, 0, 38 }, RElbow = { 6, 0, 0 }, RWrist = { 0, 0, 18 }, LShoulder = { 30, 0, -30 } } },
	{ t = 0.27, J = { Root = { 0, -32, 0, 0, -0.14, 0 }, Waist = { -8, -46, 0 }, RShoulder = { 82, 0, 88 }, RElbow = { 0, 0, 0 }, RWrist = { 0, 0, 40 }, LShoulder = { 42, 0, -18 } } },
	{ t = 0.55, J = { Root = { 0, -30, 0, 0, -0.1, 0 }, Waist = { -5, -40, 0 }, RShoulder = { 76, 0, 78 }, RElbow = { 14, 0, 0 }, RWrist = { 0, 0, 30 }, LShoulder = { 36, 0, -22 } } },
}, { { t = 0.22, fn = 'slash' } })
W['CD3 Pirouette'] = sw(0.68, {
	{ t = 0.00, J = { Root = { 0, -30, 0, 0, -0.1, 0 }, Waist = { -4, -38, 0 }, RShoulder = { 78, 0, 78 }, RElbow = { 12, 0, 0 }, LShoulder = { 34, 0, -24 } } },
	{ t = 0.10, J = { Root = { 0, -48, 0, 0, -0.18, 0 }, Waist = { 0, -44, 0 }, RShoulder = { 84, 0, 86 }, RElbow = { 6, 0, 0 }, LShoulder = { 34, 0, -40 } } },
	{ t = 0.30, J = { Root = { 0, 150, 0, 0, 0.3, 0 }, Waist = { 0, 0, 0 }, RShoulder = { 90, 0, 90 }, RElbow = { 0, 0, 0 }, LShoulder = { 40, 0, -82 }, LElbow = { 8, 0, 0 }, RHip = { 25, 0, 0 } } },
	{ t = 0.46, J = { Root = { 0, 300, 0, 0, 0.22, 0 }, Waist = { 0, 18, 0 }, RShoulder = { 90, 0, 86 }, LShoulder = { 38, 0, -70 }, RHip = { 15, 0, 0 } } },
	{ t = 0.68, J = { Root = { 0, 340, 0, 0, 0, 0 }, Waist = { -4, 26, 0 }, RShoulder = { 66, 0, 46 }, RElbow = { 28, 0, 0 }, LShoulder = { 30, 0, -34 } } },
}, { { t = 0.22, fn = 'spinring' }, { t = 0.3, fn = 'ghost' } })
W['CD4 Piercing Bloom'] = sw(0.8, {
	{ t = 0.00, J = { Root = { 0, -20, 0 }, Waist = { -2, 22, 0 }, RShoulder = { 62, 0, 40 }, RElbow = { 30, 0, 0 } } },
	{ t = 0.17, J = { Root = { 0, -36, 0, 0, -0.26, 0.4 }, Waist = { 8, -40, 0 }, RShoulder = { 55, 0, 20 }, RElbow = { 122, 0, 0 }, LShoulder = { 60, 0, -8 }, LElbow = { 60, 0, 0 }, RHip = { 30, 0, 0 }, LHip = { -14, 0, 0 } } },
	{ t = 0.26, J = { Root = { 0, 14, 0, 0, -0.36, -1.5 }, Waist = { -10, 24, 0 }, RShoulder = { 92, 0, 0 }, RElbow = { 0, 0, 0 }, LShoulder = { 18, 0, -62 }, LElbow = { 10, 0, 0 }, RHip = { 62, 0, 0 }, LHip = { -42, 0, 0 } } },
	{ t = 0.34, J = { Root = { 0, 18, 0, 0, -0.4, -1.8 }, Waist = { -12, 26, 0 }, RShoulder = { 94, 0, -2 }, LShoulder = { 16, 0, -66 }, RHip = { 64, 0, 0 }, LHip = { -44, 0, 0 } } },
	{ t = 0.80, J = { Root = { 0, 14, 0, 0, -0.3, -1.6 }, Waist = { -8, 22, 0 }, RShoulder = { 88, 0, 2 }, RElbow = { 6, 0, 0 }, LShoulder = { 24, 0, -54 }, RHip = { 56, 0, 0 }, LHip = { -36, 0, 0 } } },
}, { { t = 0.2, fn = 'ghost' }, { t = 0.27, fn = 'thrust' } })

-- ===== Titan: heavy, two-handed, ground-shaking =====
W['TI1 Overhead Cleave'] = sw(0.8, {
	{ t = 0.00, J = { RShoulder = { 90, 0, 10 }, LShoulder = { 82, 0, -8 }, RElbow = { 30, 0, 0 }, LElbow = { 32, 0, 0 } } },
	{ t = 0.26, J = { Root = { 0, 0, 0, 0, 0.08, 0.2 }, Waist = { 18, 0, 0 }, Neck = { 10, 0, 0 }, RShoulder = { 176, 0, 8 }, LShoulder = { 166, 0, -8 }, RElbow = { 36, 0, 0 }, LElbow = { 36, 0, 0 }, RHip = { 20, 0, 0 }, LHip = { -6, 0, 0 } } },
	{ t = 0.31, J = { Root = { 0, 0, 0, 0, 0.1, 0.2 }, Waist = { 20, 0, 0 }, Neck = { 12, 0, 0 }, RShoulder = { 180, 0, 8 }, LShoulder = { 170, 0, -8 }, RElbow = { 38, 0, 0 }, LElbow = { 38, 0, 0 }, RHip = { 22, 0, 0 }, LHip = { -6, 0, 0 } } },
	{ t = 0.40, J = { Root = { 0, 0, 0, 0, -0.2, -0.15 }, Waist = { -8, 0, 0 }, RShoulder = { 105, 0, 4 }, LShoulder = { 100, 0, -4 }, RElbow = { 8, 0, 0 }, LElbow = { 8, 0, 0 }, RHip = { 40, 0, 0 }, LHip = { -18, 0, 0 } } },
	{ t = 0.46, J = { Root = { 0, 0, 0, 0, -0.5, -0.35 }, Waist = { -36, 0, 0 }, Neck = { -10, 0, 0 }, RShoulder = { 44, 0, 0 }, LShoulder = { 40, 0, 0 }, RElbow = { 0, 0, 0 }, LElbow = { 0, 0, 0 }, RHip = { 62, 0, 0 }, LHip = { -32, 0, 0 } } },
	{ t = 0.80, J = { Root = { 0, 0, 0, 0, -0.42, -0.3 }, Waist = { -30, 0, 0 }, RShoulder = { 42, 0, 0 }, LShoulder = { 38, 0, 0 }, RElbow = { 6, 0, 0 }, LElbow = { 6, 0, 0 }, RHip = { 55, 0, 0 }, LHip = { -28, 0, 0 } } },
}, { { t = 0.46, fn = 'shock' } })
W['TI2 Wide Sweep'] = sw(0.82, {
	{ t = 0.00, J = { Root = { 0, 0, 0, 0, -0.35, 0 }, Waist = { -26, 0, 0 }, RShoulder = { 46, 0, 8 }, LShoulder = { 40, 0, 0 } } },
	{ t = 0.24, J = { Root = { 0, -36, 0, 0, -0.18, 0 }, Waist = { 0, -66, 0 }, RShoulder = { 82, 0, 76 }, RElbow = { 14, 0, 0 }, LShoulder = { 76, 0, -10 }, LElbow = { 40, 0, 0 } } },
	{ t = 0.29, J = { Root = { 0, -40, 0, 0, -0.2, 0 }, Waist = { 0, -70, 0 }, RShoulder = { 84, 0, 80 }, RElbow = { 12, 0, 0 }, LShoulder = { 78, 0, -10 }, LElbow = { 40, 0, 0 } } },
	{ t = 0.40, J = { Root = { 0, 8, 0, 0, -0.24, 0 }, Waist = { -5, 8, 0 }, RShoulder = { 88, 0, 20 }, RElbow = { 0, 0, 0 }, LShoulder = { 86, 0, -30 }, LElbow = { 10, 0, 0 } } },
	{ t = 0.49, J = { Root = { 0, 42, 0, 0, -0.28, 0 }, Waist = { -6, 56, 0 }, RShoulder = { 86, 0, -30 }, LShoulder = { 80, 0, -66 } } },
	{ t = 0.82, J = { Root = { 0, 36, 0, 0, -0.22, 0 }, Waist = { -2, 50, 0 }, RShoulder = { 76, 0, -20 }, RElbow = { 18, 0, 0 }, LShoulder = { 66, 0, -55 }, LElbow = { 20, 0, 0 } } },
}, { { t = 0.42, fn = 'spinring' } })
W['TI3 Upheaval'] = sw(0.85, {
	{ t = 0.00, J = { Root = { 0, 30, 0, 0, -0.2, 0 }, Waist = { 0, 40, 0 }, RShoulder = { 72, 0, -15 }, LShoulder = { 62, 0, -45 } } },
	{ t = 0.20, J = { Root = { 0, 0, 0, 0, -0.62, 0 }, Waist = { -26, 0, 0 }, RShoulder = { 14, 0, 16 }, RElbow = { 10, 0, 0 }, LShoulder = { 16, 0, -16 }, RHip = { 62, 0, 0 }, LHip = { 52, 0, 0 } } },
	{ t = 0.25, J = { Root = { 0, 0, 0, 0, -0.66, 0 }, Waist = { -28, 0, 0 }, RShoulder = { 10, 0, 16 }, RElbow = { 10, 0, 0 }, LShoulder = { 12, 0, -16 }, RHip = { 66, 0, 0 }, LHip = { 56, 0, 0 } } },
	{ t = 0.36, J = { Root = { 0, 0, 0, 0, 0.7, 0 }, Waist = { 10, 0, 0 }, RShoulder = { 122, 0, 5 }, LShoulder = { 104, 0, -5 }, RHip = { 20, 0, 0 }, LHip = { 0, 0, 0 } } },
	{ t = 0.46, J = { Root = { 0, 0, 0, 0, 1.3, 0 }, Waist = { 20, 0, 0 }, Neck = { 16, 0, 0 }, RShoulder = { 182, 0, 0 }, LShoulder = { 162, 0, 0 }, RHip = { 10, 0, 0 }, LHip = { -12, 0, 0 } } },
	{ t = 0.85, J = { Root = { 0, 0, 0, 0, 0.15, 0 }, Waist = { 10, 0, 0 }, RShoulder = { 160, 0, 5 }, RElbow = { 16, 0, 0 }, LShoulder = { 140, 0, -5 }, LElbow = { 16, 0, 0 } } },
}, { { t = 0.38, fn = 'burst' }, { t = 0.4, fn = 'ghost' } })
W['TI4 Cataclysm'] = sw(1.2, {
	{ t = 0.00, J = { Root = { 0, 0, 0, 0, 0.1, 0 }, Waist = { 10, 0, 0 }, RShoulder = { 160, 0, 5 }, LShoulder = { 140, 0, -5 }, RElbow = { 16, 0, 0 }, LElbow = { 16, 0, 0 } } },
	{ t = 0.18, J = { Root = { 0, 0, 0, 0, -0.5, 0 }, Waist = { -14, 0, 0 }, RShoulder = { 120, 0, 10 }, LShoulder = { 110, 0, -10 }, RHip = { 55, 0, 0 }, LHip = { 45, 0, 0 } } },
	{ t = 0.45, J = { Root = { -20, 0, 0, 0, 3.0, 0 }, Waist = { 26, 0, 0 }, Neck = { 18, 0, 0 }, RShoulder = { 185, 0, 6 }, LShoulder = { 178, 0, -6 }, RElbow = { 30, 0, 0 }, LElbow = { 30, 0, 0 }, RHip = { 50, 0, 0 }, LHip = { -20, 0, 0 } } },
	{ t = 0.56, J = { Root = { -24, 0, 0, 0, 2.8, 0 }, Waist = { 30, 0, 0 }, Neck = { 20, 0, 0 }, RShoulder = { 190, 0, 6 }, LShoulder = { 182, 0, -6 }, RElbow = { 24, 0, 0 }, LElbow = { 24, 0, 0 }, RHip = { 45, 0, 0 }, LHip = { -18, 0, 0 } } },
	{ t = 0.68, J = { Root = { 10, 0, 0, 0, -0.8, -0.4 }, Waist = { -46, 0, 0 }, Neck = { -12, 0, 0 }, RShoulder = { 48, 0, 0 }, LShoulder = { 44, 0, 0 }, RElbow = { 0, 0, 0 }, LElbow = { 0, 0, 0 }, RHip = { 78, 0, 0 }, LHip = { -46, 0, 0 } } },
	{ t = 1.20, J = { Root = { 6, 0, 0, 0, -0.62, -0.35 }, Waist = { -36, 0, 0 }, RShoulder = { 46, 0, 0 }, LShoulder = { 42, 0, 0 }, RHip = { 64, 0, 0 }, LHip = { -38, 0, 0 } } },
}, { { t = 0.3, fn = 'ghost' }, { t = 0.68, fn = 'shock' } })

-- ===== Phantom: acrobatic, afterimages everywhere =====
W['PH1 Flip Slash'] = sw(0.78, {
	{ t = 0.00, J = { RShoulder = { 60, 0, 22 }, RElbow = { 40, 0, 0 } } },
	{ t = 0.12, J = { Root = { -12, 0, 0, 0, -0.46, 0 }, Waist = { -16, 0, 0 }, RShoulder = { 30, 0, 30 }, RElbow = { 50, 0, 0 }, RHip = { 52, 0, 0 }, LHip = { 46, 0, 0 } } },
	{ t = 0.30, J = { Root = { 170, 0, 0, 0, 2.0, 0 }, Waist = { -20, 0, 0 }, RShoulder = { 170, 0, 15 }, RElbow = { 10, 0, 0 }, LShoulder = { 60, 0, -30 }, RHip = { 100, 0, 0 }, LHip = { 100, 0, 0 } } },
	{ t = 0.46, J = { Root = { 320, 0, 0, 0, 1.3, 0 }, Waist = { -26, 0, 0 }, RShoulder = { 62, 0, 5 }, RElbow = { 4, 0, 0 }, LShoulder = { 40, 0, -40 }, RHip = { 72, 0, 0 }, LHip = { 62, 0, 0 } } },
	{ t = 0.58, J = { Root = { 360, 0, 0, 0, -0.3, 0 }, Waist = { -26, 0, 0 }, RShoulder = { 44, 0, 0 }, LShoulder = { 30, 0, -30 }, RHip = { 46, 0, 0 }, LHip = { -20, 0, 0 } } },
	{ t = 0.78, J = { Root = { 360, 0, 0, 0, -0.2, 0 }, Waist = { -16, 0, 0 }, RShoulder = { 50, 0, 10 }, RElbow = { 20, 0, 0 }, LShoulder = { 30, 0, -26 }, RHip = { 36, 0, 0 }, LHip = { -14, 0, 0 } } },
}, { { t = 0.2, fn = 'ghost' }, { t = 0.36, fn = 'ghost' }, { t = 0.5, fn = 'slash' } })
W['PH2 Cartwheel Cut'] = sw(0.75, {
	{ t = 0.00, J = { Root = { 0, 0, 0, 0, -0.1, 0 }, RShoulder = { 70, 0, 50 }, RElbow = { 20, 0, 0 } } },
	{ t = 0.10, J = { Root = { 0, 0, -18, 0, -0.32, 0 }, RShoulder = { 100, 0, 70 }, LShoulder = { 90, 0, -70 } } },
	{ t = 0.34, J = { Root = { 0, 0, 180, 0, 1.6, 0 }, RShoulder = { 170, 0, 40 }, LShoulder = { 170, 0, -40 }, RHip = { 0, 0, 40 }, LHip = { 0, 0, -40 } } },
	{ t = 0.54, J = { Root = { 0, 0, 340, 0, 0.3, 0 }, RShoulder = { 100, 0, 70 }, LShoulder = { 60, 0, -60 }, RHip = { 0, 0, 10 }, LHip = { 0, 0, -10 } } },
	{ t = 0.75, J = { Root = { 0, 0, 360, 0, -0.1, 0 }, RShoulder = { 80, 0, 60 }, RElbow = { 20, 0, 0 }, LShoulder = { 30, 0, -30 } } },
}, { { t = 0.22, fn = 'ghost' }, { t = 0.34, fn = 'spinring' }, { t = 0.44, fn = 'ghost' } })
W['PH3 Shadow Step'] = sw(0.65, {
	{ t = 0.00, J = { Root = { 0, -20, 0 }, RShoulder = { 62, 0, 30 }, RElbow = { 40, 0, 0 } } },
	{ t = 0.08, J = { Root = { 0, -30, 0, 0, -0.26, -0.6 }, Waist = { 10, -40, 0 }, RShoulder = { 90, 0, 76 }, RElbow = { 30, 0, 0 }, RHip = { 40, 0, 0 }, LHip = { -30, 0, 0 } } },
	{ t = 0.16, J = { Root = { 0, -30, 0, 0, -0.3, -3.2 }, Waist = { 10, -46, 0 }, RShoulder = { 90, 0, 82 }, RElbow = { 20, 0, 0 }, RHip = { 40, 0, 0 }, LHip = { -30, 0, 0 } } },
	{ t = 0.26, J = { Root = { 0, 22, 0, 0, -0.3, -3.4 }, Waist = { -6, 46, 0 }, RShoulder = { 86, 0, -26 }, RElbow = { 0, 0, 0 }, RHip = { 30, 0, 0 }, LHip = { -20, 0, 0 } } },
	{ t = 0.45, J = { Root = { 0, 12, 0, 0, -0.1, -1.6 }, Waist = { 0, 36, 0 }, RShoulder = { 76, 0, -16 }, RElbow = { 16, 0, 0 } } },
	{ t = 0.65, J = { Root = { 0, -6, 0, 0, 0, -0.3 }, Waist = { 0, 18, 0 }, RShoulder = { 60, 0, 14 }, RElbow = { 34, 0, 0 } } },
}, { { t = 0.04, fn = 'ghost' }, { t = 0.12, fn = 'ghost' }, { t = 0.24, fn = 'slash' } })

-- ===== weapon-type combos =====
-- Every key starts from the weapon's held stance (so the hands stay on the shaft / grip) and only lists
-- what changes. Root is filled with zero when a key leaves it out.
local function typed(holdName, len, keys, events)
	local hold = S.holds[holdName] or {}
	local used = {}
	for _, k in ipairs(keys) do for jn in pairs(k) do if jn ~= 't' then used[jn] = true end end end
	local out = {}
	for _, k in ipairs(keys) do
		local J = {}
		for jn, v in pairs(hold) do J[jn] = table.clone(v) end
		if used.Root then J.Root = { 0, 0, 0, 0, 0, 0 } end
		for jn, v in pairs(k) do if jn ~= 't' then J[jn] = v end end
		out[#out + 1] = { t = k.t, J = J }
	end
	return sw(len, out, events)
end

-- Reaper (scythe): wide body-driven reaps, a rising hook, a spinning spiral, a leaping execution
W['RE1 Reaping Sweep'] = typed('scythe', 0.72, {
	{ t = 0.00 },
	{ t = 0.18, Root = { 0, -55, 0, 0, -0.18, 0 }, Waist = { 0, -25, 0 }, RShoulder = { 30, 0, 35 }, LShoulder = { 40, 60, 110 } },
	{ t = 0.34, Root = { 0, 75, 0, 0, -0.25, -0.3 }, Waist = { -8, 40, 0 }, RShoulder = { 70, 0, 25 }, RElbow = { 25, 0, 0 }, LShoulder = { 70, 50, 85 }, Grip = { 75, 14, -16 }, RHip = { 30, 0, 0 }, LHip = { -15, 0, 0 } },
	{ t = 0.72, Root = { 0, 62, 0, 0, -0.15, -0.2 }, Waist = { -4, 32, 0 }, RShoulder = { 60, 0, 25 }, RElbow = { 30, 0, 0 }, LShoulder = { 62, 50, 88 }, Grip = { 65, 14, -16 } },
}, { { t = 0.28, fn = 'slash' }, { t = 0.3, fn = 'ghost' } })
W['RE2 Rising Hook'] = typed('scythe', 0.72, {
	{ t = 0.00, Root = { 0, 50, 0, 0, -0.1, 0 } },
	{ t = 0.16, Root = { 0, 25, 0, 0, -0.55, 0 }, Waist = { 14, 10, 0 }, RShoulder = { 0, 0, 25 }, RElbow = { 35, 0, 0 }, Grip = { 45, 14, -16 }, RHip = { 55, 0, 0 }, LHip = { 45, 0, 0 } },
	{ t = 0.34, Root = { 0, -30, 0, 0, 0.45, 0 }, Waist = { -12, -20, 0 }, RShoulder = { 150, 0, 10 }, RElbow = { 20, 0, 0 }, LShoulder = { 150, 40, 70 }, Grip = { -25, 14, -16 }, RHip = { 10, 0, 0 }, LHip = { -20, 0, 0 } },
	{ t = 0.72, Root = { 0, -25, 0, 0, 0.1, 0 }, Waist = { -6, -15, 0 }, RShoulder = { 130, 0, 10 }, RElbow = { 25, 0, 0 }, LShoulder = { 130, 40, 70 }, Grip = { -15, 14, -16 } },
}, { { t = 0.3, fn = 'slash' }, { t = 0.33, fn = 'burst' } })
W['RE3 Death Spiral'] = typed('scythe', 0.88, {
	{ t = 0.00, Root = { 0, -25, 0 } },
	{ t = 0.12, Root = { 0, -50, 0, 0, -0.2, 0 }, Waist = { 0, -20, 0 }, RShoulder = { 60, 0, 60 }, LShoulder = { 70, 50, 70 } },
	{ t = 0.42, Root = { 0, 200, 0, 0, 0.35, 0 }, Waist = { 0, 10, 0 }, RShoulder = { 90, 0, 80 }, RElbow = { 5, 0, 0 }, LShoulder = { 90, 40, 45 }, RHip = { 20, 0, 0 } },
	{ t = 0.66, Root = { 0, 380, 0, 0, 0.2, 0 }, Waist = { 0, 20, 0 }, RShoulder = { 90, 0, 80 }, LShoulder = { 90, 40, 45 } },
	{ t = 0.88, Root = { 0, 360, 0, 0, 0, 0 } },
}, { { t = 0.3, fn = 'spinring' }, { t = 0.42, fn = 'ghost' }, { t = 0.6, fn = 'slash' } })
W['RE4 Execution'] = typed('scythe', 1.05, {
	{ t = 0.00 },
	{ t = 0.16, Root = { 0, 0, 0, 0, -0.5, 0 }, Waist = { -12, 0, 0 }, RShoulder = { 60, 0, 15 }, LShoulder = { 70, 50, 90 }, RHip = { 50, 0, 0 }, LHip = { 40, 0, 0 } },
	{ t = 0.44, Root = { -15, 0, 0, 0, 2.8, 0 }, Waist = { 24, 0, 0 }, Neck = { 16, 0, 0 }, RShoulder = { 175, 0, 10 }, RElbow = { 20, 0, 0 }, LShoulder = { 170, 30, 40 }, Grip = { -40, 14, -16 }, RHip = { 45, 0, 0 }, LHip = { -20, 0, 0 } },
	{ t = 0.6, Root = { 12, 0, 0, 0, -0.75, -0.5 }, Waist = { -40, 0, 0 }, Neck = { -10, 0, 0 }, RShoulder = { 45, 0, 10 }, RElbow = { 0, 0, 0 }, LShoulder = { 45, 30, 60 }, Grip = { -5, 14, -16 }, RHip = { 75, 0, 0 }, LHip = { -45, 0, 0 } },
	{ t = 1.05, Root = { 8, 0, 0, 0, -0.6, -0.4 }, Waist = { -32, 0, 0 }, RShoulder = { 42, 0, 10 }, LShoulder = { 42, 30, 60 }, Grip = { 0, 14, -16 }, RHip = { 62, 0, 0 }, LHip = { -36, 0, 0 } },
}, { { t = 0.3, fn = 'ghost' }, { t = 0.6, fn = 'shock' } })

-- Lancer (spear / glaive): driving thrusts, a sweeping arc, a leaping impale
local function lancer(holdName, tag)
	W[tag .. '1 Piercing Thrust'] = typed(holdName, 0.55, {
		{ t = 0.00 },
		{ t = 0.12, Root = { 0, 10, 0, 0, -0.1, 0.5 }, Waist = { 0, 40, 0 }, RShoulder = { 10, 0, 15 }, RElbow = { 95, 0, 0 } },
		{ t = 0.24, Root = { 0, -5, 0, 0, -0.2, -1.6 }, Waist = { -6, 20, 0 }, RShoulder = { 70, 0, 5 }, RElbow = { 10, 0, 0 }, RHip = { 55, 0, 0 }, LHip = { -35, 0, 0 } },
		{ t = 0.55, Root = { 0, 0, 0, 0, -0.15, -1.3 }, Waist = { -4, 22, 0 }, RShoulder = { 60, 0, 8 }, RElbow = { 20, 0, 0 }, RHip = { 45, 0, 0 }, LHip = { -28, 0, 0 } },
	}, { { t = 0.22, fn = 'thrust' } })
	W[tag .. '2 Twin Strike'] = typed(holdName, 0.62, {
		{ t = 0.00, Root = { 0, 0, 0, 0, -0.1, -1.0 } },
		{ t = 0.1, Root = { 0, 15, 0, 0, -0.1, 0.2 }, RShoulder = { 15, 0, 15 }, RElbow = { 90, 0, 0 } },
		{ t = 0.2, Root = { 0, -5, 0, 0, -0.15, -1.2 }, RShoulder = { 65, 0, 8 }, RElbow = { 15, 0, 0 } },
		{ t = 0.32, Root = { 0, 15, 0, 0, -0.1, 0.0 }, RShoulder = { 20, 0, 15 }, RElbow = { 85, 0, 0 } },
		{ t = 0.42, Root = { 0, -8, 0, 0, -0.2, -1.6 }, RShoulder = { 72, 0, 5 }, RElbow = { 8, 0, 0 }, RHip = { 50, 0, 0 }, LHip = { -30, 0, 0 } },
		{ t = 0.62, Root = { 0, -5, 0, 0, -0.15, -1.3 }, RShoulder = { 62, 0, 8 }, RElbow = { 18, 0, 0 } },
	}, { { t = 0.19, fn = 'thrust' }, { t = 0.41, fn = 'thrust' } })
	W[tag .. '3 Crescent Arc'] = typed(holdName, 0.75, {
		{ t = 0.00 },
		{ t = 0.16, Root = { 0, -60, 0, 0, -0.2, 0 }, Waist = { 0, 0, 0 }, RShoulder = { 50, 0, 40 } },
		{ t = 0.36, Root = { 0, 110, 0, 0, -0.25, 0 }, Waist = { 0, 50, 0 }, RShoulder = { 85, 0, 30 }, RElbow = { 20, 0, 0 }, LShoulder = { 90, 20, 60 } },
		{ t = 0.75, Root = { 0, 95, 0, 0, -0.15, 0 }, Waist = { 0, 40, 0 }, RShoulder = { 70, 0, 25 }, RElbow = { 30, 0, 0 } },
	}, { { t = 0.3, fn = 'slash' }, { t = 0.32, fn = 'spinring' } })
	W[tag .. '4 Skyfall Impale'] = typed(holdName, 1.0, {
		{ t = 0.00 },
		{ t = 0.15, Root = { 0, 0, 0, 0, -0.5, 0 }, Waist = { -10, 30, 0 }, RHip = { 55, 0, 0 }, LHip = { 45, 0, 0 } },
		{ t = 0.42, Root = { -10, 0, 0, 0, 3.0, -1.0 }, Waist = { 15, 10, 0 }, RShoulder = { 170, 0, 10 }, RElbow = { 20, 0, 0 }, LShoulder = { 175, 0, 30 }, RHip = { 40, 0, 0 }, LHip = { -20, 0, 0 } },
		{ t = 0.58, Root = { 20, 0, 0, 0, -0.6, -2.0 }, Waist = { -35, 20, 0 }, RShoulder = { 30, 0, 10 }, RElbow = { 10, 0, 0 }, LShoulder = { 40, 20, 60 }, Grip = { 10, 20, 160 }, RHip = { 70, 0, 0 }, LHip = { -40, 0, 0 } },
		{ t = 1.0, Root = { 14, 0, 0, 0, -0.5, -1.8 }, Waist = { -28, 20, 0 }, RShoulder = { 32, 0, 10 }, LShoulder = { 40, 20, 60 }, Grip = { 0, 20, 160 }, RHip = { 60, 0, 0 }, LHip = { -34, 0, 0 } },
	}, { { t = 0.3, fn = 'ghost' }, { t = 0.58, fn = 'shock' } })
end
lancer('spear', 'LA')
lancer('glaive', 'LG')

-- Duelist (rapier): fencing lunges, a flicking riposte, a three-jab flurry, a running fleche
W['DU1 Lunge'] = typed('rapier', 0.6, {
	{ t = 0.00 },
	{ t = 0.12, Root = { 0, 0, 0, 0, -0.15, 0.4 }, RShoulder = { 60, 0, 10 }, RElbow = { 60, 0, 0 }, RHip = { 10, 0, 0 } },
	{ t = 0.24, Root = { 0, 0, 0, 0, -0.55, -2.0 }, Waist = { 0, -40, 0 }, RShoulder = { 92, 0, 0 }, RElbow = { 0, 0, 0 }, LShoulder = { 20, 0, -60 }, LElbow = { 20, 0, 0 }, RHip = { 75, 0, 0 }, LHip = { -45, 0, 0 } },
	{ t = 0.6, Root = { 0, 0, 0, 0, -0.45, -1.7 }, Waist = { 0, -38, 0 }, RShoulder = { 88, 0, 2 }, RElbow = { 8, 0, 0 }, LShoulder = { 22, 0, -62 }, LElbow = { 30, 0, 0 }, RHip = { 65, 0, 0 }, LHip = { -38, 0, 0 } },
}, { { t = 0.22, fn = 'thrust' } })
W['DU2 Riposte'] = typed('rapier', 0.5, {
	{ t = 0.00, Root = { 0, 0, 0, 0, -0.3, -1.0 } },
	{ t = 0.12, Root = { 0, 20, 0, 0, -0.1, 0 }, Waist = { 0, -10, 0 }, RShoulder = { 100, 0, 45 }, RElbow = { 30, 0, 0 }, RWrist = { 0, 0, 30 } },
	{ t = 0.22, Root = { 0, -25, 0, 0, -0.15, -0.6 }, Waist = { 0, -50, 0 }, RShoulder = { 85, 0, -30 }, RElbow = { 5, 0, 0 }, RWrist = { 0, 0, -30 } },
	{ t = 0.5, Root = { 0, -15, 0, 0, -0.1, -0.4 }, Waist = { 0, -40, 0 }, RShoulder = { 80, 0, -15 }, RElbow = { 15, 0, 0 }, RWrist = { 0, 0, -10 } },
}, { { t = 0.2, fn = 'slash' } })
W['DU3 Needle Flurry'] = typed('rapier', 0.66, {
	{ t = 0.00 },
	{ t = 0.08, RShoulder = { 70, 0, 15 }, RElbow = { 55, 0, 0 } },
	{ t = 0.15, Root = { 0, 0, 0, 0, -0.2, -0.8 }, RShoulder = { 95, 0, 8 }, RElbow = { 0, 0, 0 }, RHip = { 40, 0, 0 } },
	{ t = 0.24, RShoulder = { 75, 0, -5 }, RElbow = { 55, 0, 0 } },
	{ t = 0.31, Root = { 0, 0, 0, 0, -0.25, -1.1 }, RShoulder = { 100, 0, -6 }, RElbow = { 0, 0, 0 }, RHip = { 50, 0, 0 } },
	{ t = 0.4, RShoulder = { 70, 0, 5 }, RElbow = { 55, 0, 0 } },
	{ t = 0.48, Root = { 0, 0, 0, 0, -0.35, -1.5 }, RShoulder = { 90, 0, 0 }, RElbow = { 0, 0, 0 }, RHip = { 65, 0, 0 }, LHip = { -40, 0, 0 } },
	{ t = 0.66, Root = { 0, 0, 0, 0, -0.3, -1.3 }, RShoulder = { 86, 0, 2 }, RElbow = { 10, 0, 0 }, RHip = { 55, 0, 0 }, LHip = { -32, 0, 0 } },
}, { { t = 0.14, fn = 'thrust' }, { t = 0.3, fn = 'thrust' }, { t = 0.47, fn = 'thrust' } })
W['DU4 Fleche'] = typed('rapier', 0.85, {
	{ t = 0.00 },
	{ t = 0.14, Root = { 0, 0, 0, 0, -0.3, 0.6 }, Waist = { 8, -30, 0 }, RShoulder = { 55, 0, 10 }, RElbow = { 70, 0, 0 }, RHip = { 40, 0, 0 }, LHip = { 30, 0, 0 } },
	{ t = 0.34, Root = { -15, 0, 0, 0, 0.2, -3.6 }, Waist = { -10, -45, 0 }, RShoulder = { 95, 0, 0 }, RElbow = { 0, 0, 0 }, LShoulder = { 10, 0, -40 }, LElbow = { 10, 0, 0 }, RHip = { -30, 0, 0 }, LHip = { 70, 0, 0 } },
	{ t = 0.5, Root = { -5, 0, 0, 0, -0.3, -4.2 }, Waist = { -6, -40, 0 }, RShoulder = { 92, 0, 0 }, RHip = { 60, 0, 0 }, LHip = { -40, 0, 0 } },
	{ t = 0.85, Root = { 0, 0, 0, 0, -0.2, -3.8 }, Waist = { 0, -35, 0 }, RShoulder = { 85, 0, 3 }, RElbow = { 10, 0, 0 }, RHip = { 45, 0, 0 }, LHip = { -30, 0, 0 } },
}, { { t = 0.2, fn = 'ghost' }, { t = 0.34, fn = 'thrust' }, { t = 0.36, fn = 'ghost' } })

-- Twin Tempest (twinblade): the staff spins like a rotor, both ends cut in turn, a cyclone and a thunder vault
W['TT1 Helix Cut'] = typed('twinblade', 0.7, {
	{ t = 0.00 },
	{ t = 0.14, Root = { 0, -35, 0, 0, -0.15, 0 }, Waist = { 0, -20, 0 }, Grip = { -94, -46, 173 } },
	{ t = 0.42, Root = { 0, 40, 0, 0, -0.2, -0.4 }, Waist = { 0, 25, 0 }, RShoulder = { 70, 0, 10 }, RElbow = { 30, 0, 0 }, LShoulder = { 140, -55, 100 }, Grip = { 266, -46, 173 } },
	{ t = 0.7, Root = { 0, 30, 0, 0, -0.1, -0.3 }, Waist = { 0, 18, 0 }, RShoulder = { 55, 0, 8 }, RElbow = { 40, 0, 0 }, Grip = { 266, -46, 173 } },
}, { { t = 0.22, fn = 'slash' }, { t = 0.34, fn = 'slash' } })
W['TT2 Rotor Ascent'] = typed('twinblade', 0.85, {
	{ t = 0.00, Grip = { 266, -46, 173 } },
	{ t = 0.12, Root = { 0, 0, 0, 0, -0.4, 0 }, RShoulder = { 20, 0, 10 }, RElbow = { 70, 0, 0 }, Grip = { 266, -46, 173 }, RHip = { 45, 0, 0 }, LHip = { 40, 0, 0 } },
	{ t = 0.5, Root = { 0, 180, 0, 0, 2.2, 0 }, Waist = { 10, 0, 0 }, RShoulder = { 175, 0, 5 }, RElbow = { 5, 0, 0 }, LShoulder = { 175, 0, -5 }, LElbow = { 5, 0, 0 }, Grip = { 266, -46, 893 } },
	{ t = 0.7, Root = { 0, 340, 0, 0, 0.3, 0 }, RShoulder = { 120, 0, 10 }, LShoulder = { 120, -40, 60 }, Grip = { 266, -46, 1253 } },
	{ t = 0.85, Root = { 0, 360, 0, 0, 0, 0 }, Grip = { 266, -46, 1253 } },
}, { { t = 0.25, fn = 'spinring' }, { t = 0.45, fn = 'spinring' }, { t = 0.7, fn = 'burst' } })
W['TT3 Cyclone'] = typed('twinblade', 0.9, {
	{ t = 0.00, Grip = { -94, -46, 173 } },
	{ t = 0.12, Root = { 0, -40, 0, 0, -0.25, 0 }, Waist = { 0, -25, 0 }, Grip = { -94, -46, 173 } },
	{ t = 0.45, Root = { 0, 330, 0, 0, 0.25, 0 }, RShoulder = { 90, 0, 60 }, RElbow = { 0, 0, 0 }, LShoulder = { 100, -40, 60 }, Grip = { -94, -46, 533 }, RHip = { 20, 0, 0 } },
	{ t = 0.72, Root = { 0, 700, 0, 0, 0.15, 0 }, RShoulder = { 90, 0, 60 }, LShoulder = { 100, -40, 60 }, Grip = { -94, -46, 893 } },
	{ t = 0.9, Root = { 0, 720, 0, 0, 0, 0 }, Grip = { -94, -46, 893 } },
}, { { t = 0.2, fn = 'ghost' }, { t = 0.35, fn = 'spinring' }, { t = 0.6, fn = 'spinring' }, { t = 0.5, fn = 'slash' } })
W['TT4 Thunder Vault'] = typed('twinblade', 1.1, {
	{ t = 0.00 },
	{ t = 0.16, Root = { 0, 0, 0, 0, -0.55, 0 }, Waist = { -14, 0, 0 }, RHip = { 60, 0, 0 }, LHip = { 50, 0, 0 } },
	{ t = 0.42, Root = { -200, 0, 0, 0, 3.2, -0.6 }, Waist = { 10, 0, 0 }, RShoulder = { 170, 0, 15 }, LShoulder = { 170, -30, 30 }, Grip = { 86, -46, 173 }, RHip = { 90, 0, 0 }, LHip = { 90, 0, 0 } },
	{ t = 0.62, Root = { -360, 0, 0, 0, -0.7, -1.0 }, Waist = { -40, 0, 0 }, RShoulder = { 50, 0, 10 }, LShoulder = { 60, -30, 70 }, Grip = { -94, -46, 173 }, RHip = { 75, 0, 0 }, LHip = { -45, 0, 0 } },
	{ t = 1.1, Root = { -360, 0, 0, 0, -0.55, -0.8 }, Waist = { -30, 0, 0 }, RShoulder = { 45, 0, 8 }, LShoulder = { 60, -30, 70 }, RHip = { 60, 0, 0 }, LHip = { -36, 0, 0 } },
}, { { t = 0.3, fn = 'ghost' }, { t = 0.45, fn = 'spinring' }, { t = 0.62, fn = 'shock' } })

-- Starlight Waltz (Celestial Orrery classic): a comet lance, a spinning orbit waltz, a three-star
-- constellation of stabs, and a starfall flip that plunges into the ground. Star effects come from
-- MeshForge_Orrery.lua (comet / starSlash / starburst / starfall events).
-- the classic Orrery is locked in the fist at an angle; a -56 wrist bend (solved in game) lines the blade
-- up with the forearm, so every key inherits it from this stance
S.holds.rapierStar = table.clone(S.holds.rapier); S.holds.rapierStar.RWrist = { -56, 0, 0 }
W['SW1 Comet Lance'] = typed('rapierStar', 0.75, {
	{ t = 0.00 },
	{ t = 0.14, Root = { 0, 0, 0, 0, -0.2, 0.6 }, Waist = { 0, -10, 0 }, RShoulder = { 60, 0, 30 }, RElbow = { 80, 0, 0 }, RHip = { 15, 0, 0 } },
	{ t = 0.30, Root = { 0, 0, 0, 0, -0.6, -2.6 }, Waist = { 0, -45, 0 }, RShoulder = { 94, 0, 0 }, RElbow = { 0, 0, 0 }, LShoulder = { 20, 0, -70 }, LElbow = { 10, 0, 0 }, RHip = { 80, 0, 0 }, LHip = { -50, 0, 0 } },
	{ t = 0.75, Root = { 0, 0, 0, 0, -0.45, -2.2 }, Waist = { 0, -40, 0 }, RShoulder = { 88, 0, 2 }, RElbow = { 8, 0, 0 }, LShoulder = { 22, 0, -66 }, LElbow = { 25, 0, 0 }, RHip = { 65, 0, 0 }, LHip = { -40, 0, 0 } },
}, { { t = 0.12, fn = 'ghost' }, { t = 0.28, fn = 'thrust' }, { t = 0.3, fn = 'comet' } })
W['SW2 Orbit Waltz'] = typed('rapierStar', 0.85, {
	{ t = 0.00 },
	{ t = 0.12, Root = { 0, -40, 0, 0, -0.2, 0 }, Waist = { 0, -20, 0 }, RShoulder = { 90, 0, 70 }, RElbow = { 10, 0, 0 } },
	{ t = 0.45, Root = { 0, 200, 0, 0, 0.5, 0 }, RShoulder = { 90, 0, 85 }, RElbow = { 0, 0, 0 }, LShoulder = { 90, 0, -80 }, LElbow = { 0, 0, 0 }, RHip = { 20, 0, 0 }, LHip = { -10, 0, 0 } },
	{ t = 0.65, Root = { 0, 370, 0, 0, 0.1, 0 }, RShoulder = { 90, 0, 40 }, LShoulder = { 40, 0, -60 } },
	{ t = 0.85, Root = { 0, 360, 0, 0, 0, 0 } },
}, { { t = 0.3, fn = 'spinring' }, { t = 0.45, fn = 'starSlash' }, { t = 0.55, fn = 'slash' } })
W['SW3 Constellation'] = typed('rapierStar', 0.8, {
	{ t = 0.00 },
	{ t = 0.08, RShoulder = { 70, 0, 15 }, RElbow = { 60, 0, 0 } },
	{ t = 0.16, Root = { 0, 0, 0, 0, -0.1, -0.8 }, RShoulder = { 125, 0, 10 }, RElbow = { 0, 0, 0 }, RHip = { 40, 0, 0 } },
	{ t = 0.26, RShoulder = { 70, 0, 0 }, RElbow = { 60, 0, 0 } },
	{ t = 0.34, Root = { 0, 0, 0, 0, -0.25, -1.1 }, RShoulder = { 92, 0, -8 }, RElbow = { 0, 0, 0 }, RHip = { 50, 0, 0 } },
	{ t = 0.44, RShoulder = { 65, 0, 5 }, RElbow = { 60, 0, 0 } },
	{ t = 0.52, Root = { 0, 0, 0, 0, -0.5, -1.6 }, Waist = { 10, -30, 0 }, RShoulder = { 70, 0, 0 }, RElbow = { 0, 0, 0 }, RHip = { 70, 0, 0 }, LHip = { -40, 0, 0 } },
	{ t = 0.80, Root = { 0, 0, 0, 0, -0.4, -1.4 }, Waist = { 6, -28, 0 }, RShoulder = { 75, 0, 2 }, RElbow = { 10, 0, 0 }, RHip = { 60, 0, 0 }, LHip = { -34, 0, 0 } },
}, { { t = 0.15, fn = 'thrust' }, { t = 0.16, fn = 'starburst' }, { t = 0.33, fn = 'thrust' }, { t = 0.34, fn = 'starburst' }, { t = 0.51, fn = 'thrust' }, { t = 0.52, fn = 'starburst' } })
W['SW4 Starfall'] = typed('rapierStar', 1.1, {
	{ t = 0.00 },
	{ t = 0.16, Root = { 0, 0, 0, 0, -0.55, 0 }, Waist = { -12, 0, 0 }, RShoulder = { 40, 0, 10 }, RElbow = { 60, 0, 0 }, RHip = { 55, 0, 0 }, LHip = { 45, 0, 0 } },
	{ t = 0.42, Root = { -200, 0, 0, 0, 3.2, -1.2 }, RShoulder = { 170, 0, 10 }, RElbow = { 10, 0, 0 }, LShoulder = { 150, 0, -20 }, RHip = { 90, 0, 0 }, LHip = { 90, 0, 0 } },
	{ t = 0.62, Root = { -360, 0, 0, 0, -0.6, -1.8 }, Waist = { -40, 0, 0 }, RShoulder = { 20, 0, 5 }, RElbow = { 0, 0, 0 }, LShoulder = { 30, 0, -40 }, RHip = { 75, 0, 0 }, LHip = { -45, 0, 0 } },
	{ t = 1.10, Root = { -360, 0, 0, 0, -0.5, -1.6 }, Waist = { -30, 0, 0 }, RShoulder = { 25, 0, 5 }, RHip = { 60, 0, 0 }, LHip = { -36, 0, 0 } },
}, { { t = 0.3, fn = 'ghost' }, { t = 0.42, fn = 'ghost' }, { t = 0.62, fn = 'starfall' } })

S.m1Sets = {
	['Crimson Dance'] = { 'CD1 Rising Cut', 'CD2 Return Cut', 'CD3 Pirouette', 'CD4 Piercing Bloom' },
	['Titan'] = { 'TI1 Overhead Cleave', 'TI2 Wide Sweep', 'TI3 Upheaval', 'TI4 Cataclysm' },
	['Phantom'] = { 'PH1 Flip Slash', 'PH2 Cartwheel Cut', 'PH3 Shadow Step', 'Vortex Rise' },
	['Reaper'] = { 'RE1 Reaping Sweep', 'RE2 Rising Hook', 'RE3 Death Spiral', 'RE4 Execution' },
	['Lancer'] = { 'LA1 Piercing Thrust', 'LA2 Twin Strike', 'LA3 Crescent Arc', 'LA4 Skyfall Impale' },
	['Lancer (glaive)'] = { 'LG1 Piercing Thrust', 'LG2 Twin Strike', 'LG3 Crescent Arc', 'LG4 Skyfall Impale' },
	['Duelist'] = { 'DU1 Lunge', 'DU2 Riposte', 'DU3 Needle Flurry', 'DU4 Fleche' },
	['Twin Tempest'] = { 'TT1 Helix Cut', 'TT2 Rotor Ascent', 'TT3 Cyclone', 'TT4 Thunder Vault' },
	['Starlight Waltz'] = { 'SW1 Comet Lance', 'SW2 Orbit Waltz', 'SW3 Constellation', 'SW4 Starfall' },
}
S.m1Bases = { ['Crimson Dance'] = STANCE, ['Titan'] = HEAVY, ['Phantom'] = STANCE,
	['Reaper'] = S.holds.scythe, ['Lancer'] = S.holds.spear, ['Lancer (glaive)'] = S.holds.glaive, ['Duelist'] = S.holds.rapier, ['Twin Tempest'] = S.holds.twinblade, ['Starlight Waltz'] = S.holds.rapierStar }
-- designs with a moveset of their own under 'By weapon'
S.m1ByDesign = { ['Celestial Orrery (classic)'] = 'Starlight Waltz' }
S.m1ByType = { katana = 'Crimson Dance', greatsword = 'Titan', scythe = 'Reaper', spear = 'Lancer', glaive = 'Lancer (glaive)', rapier = 'Duelist', twinblade = 'Twin Tempest' }
-- 'By weapon' follows the equipped design's type; greatswords keep their two-handed grip under Titan
function S.m1Resolve(name)
	name = name or S.m1Set
	if name ~= 'By weapon' then return name, S.m1Sets[name], S.m1Bases[name] end
	local MF = G.MeshForge
	local typ = MF and MF.weaponType and MF.weaponType(G.MeshForgeDesign)
	local set = S.m1ByDesign[G.MeshForgeDesign or ''] or (typ and S.m1ByType[typ]) or 'Crimson Dance'
	local base = S.m1Bases[set]
	if typ == 'greatsword' and S.holds.greatsword then base = S.holds.greatsword end
	if typ == 'katana' and S.holds.katana then base = S.holds.katana end
	return set, S.m1Sets[set], base
end
S.m1Order = { 'By weapon', 'Crimson Dance', 'Titan', 'Phantom', 'Reaper', 'Lancer', 'Duelist', 'Twin Tempest', 'Starlight Waltz' }
if not G.MFByWeaponDefaulted then G.MFByWeaponDefaulted = true; S.m1Set = 'By weapon' end
-- coming back after MeshForge_Unload.lua: restore the moveset that was picked before
if G.MFM1SetSaved ~= nil then S.m1Set = G.MFM1SetSaved or nil; G.MFM1SetSaved = nil end

-- ---------- game swing detection ----------
local swingIds = {}
S.gameSwingIds = swingIds -- the stance layer steps aside while any of these play
local db = RS:FindFirstChild('Database') and RS.Database:FindFirstChild('Animations')
if db then
	for _, d in ipairs(db:GetDescendants()) do
		if d:IsA('Animation') and d.AnimationId ~= '' and d.Name:match('^Swing%d$') then swingIds[d.AnimationId] = true end
	end
end

-- ---------- combo driver ----------
local comboIdx, lastStepAt, lastTrackAt, queued = 0, 0, 0, false
local MIN_SCALE = 0.85 -- never squeeze a move below 85% of its authored length (that cut moves short)
local function playStep(_, dur)
	if not S.m1Set then return end
	-- Celestial Orrery orbit: the sword strikes by itself, no body animation
	if S.orreryStrike and S.orreryStrike() then lastStepAt = os.clock() return end
	local _, set, base = S.m1Resolve(S.m1Set)
	if not set then return end
	if os.clock() - lastStepAt > 1.4 then comboIdx = 0 end
	comboIdx = comboIdx % #set + 1
	lastStepAt = os.clock()
	local name = set[comboIdx]
	local sw = S.swings[name]
	local d = math.max(dur or sw.len, sw.len * MIN_SCALE)
	S.play(name, { replace = true, duration = d, base = base })
end
S.m1PlayStep = playStep

-- a step counts as busy until 70% through; requests while busy are queued (one deep) instead of cutting it
local function busy()
	local cur = S.current
	if not (cur and cur.replace) then return false end
	local t = (os.clock() - cur.t0) * (cur.rate or 1)
	return t < cur.sw.len * 0.7, cur
end
local function request(dur)
	local b, cur = busy()
	if not b then playStep(nil, dur) return end
	if queued then return end
	queued = true
	task.spawn(function()
		while true do
			local still = busy()
			if not still or S.current ~= cur then break end
			task.wait()
		end
		queued = false
		if S.m1Set then playStep(nil, dur) end
	end)
end
S.m1Request = request

local function hook(ch)
	if G.MFM1AnimConn then G.MFM1AnimConn:Disconnect(); G.MFM1AnimConn = nil end
	local hum = ch and ch:WaitForChild('Humanoid', 10)
	local an = hum and hum:WaitForChild('Animator', 10)
	if not an then return end
	G.MFM1AnimConn = an.AnimationPlayed:Connect(function(tr)
		local id = tr.Animation and tr.Animation.AnimationId
		if id and swingIds[id] and S.m1Set then
			lastTrackAt = os.clock()
			-- orbiting Orrery: keep the game's swing running (its timing) but invisible on your body
			if S.orreryOrbiting and S.orreryOrbiting() then pcall(function() tr:AdjustWeight(0.001, 0) end) end
			local len = tr.Length
			request((len and len > 0) and (len / math.max(0.1, tr.Speed)) or nil)
		end
	end)
end
if G.MFM1CharConn then G.MFM1CharConn:Disconnect() end
G.MFM1CharConn = lp.CharacterAdded:Connect(function(ch) task.defer(hook, ch) end)
if lp.Character then task.spawn(hook, lp.Character) end

if G.MFM1InputConn then G.MFM1InputConn:Disconnect() end
G.MFM1InputConn = UIS.InputBegan:Connect(function(input, processed)
	if processed or not S.m1Set then return end
	if input.UserInputType ~= Enum.UserInputType.MouseButton1 and input.UserInputType ~= Enum.UserInputType.Touch then return end
	local clickAt = os.clock()
	task.delay(0.15, function()
		if lastTrackAt < clickAt then request(nil) end
	end)
end)

-- demo: the whole combo back to back, each step flowing into the next
function S.m1Demo(setName)
	local name = setName or S.m1Set or 'Crimson Dance'
	local set = S.m1Sets[name]
	task.spawn(function()
		local prev = S.m1Set
		S.m1Set = name
		set = select(2, S.m1Resolve(name)) or set
		comboIdx = 0
		for i = 1, #set do
			playStep(i, nil)
			task.wait(S.swings[set[i]].len * 0.8 / (S.speed or 1))
		end
		task.wait(0.5)
		S.m1Set = prev
	end)
end

print('[MeshForge] M1 replacement ready, game swing tracks known: ' .. (function() local n = 0 for _ in pairs(swingIds) do n += 1 end return n end)())
return S
