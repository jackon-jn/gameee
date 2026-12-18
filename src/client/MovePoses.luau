--!strict
-- Key poses for the body, played by BodyPose: the sword stance, the five M1 hits, and the movement moves (dash,
-- jump, air jump, landing). Numbers are explained at the top of BodyPose. Times are seconds (30 fps frame / 30).

local BodyPose = require(script.Parent.BodyPose)

type Clip = BodyPose.Clip

local MovePoses: { [string]: Clip } = {}

-- Sword clips are written as targets (see BodyPose): where the right fist holds the grip, where the blade points,
-- where the left wrist and both ankles go, plus the hips (Root) and chest (Waist). IK bends the elbows and knees, the
-- feet stay planted, and a spline carries the motion through each key. Each hit has a wind-up, a fast strike that
-- crosses the front at the hit frame (SwordCombo.HIT_AT), a follow-through past it, and ends where the next hit starts.
local FOOT_L = { -0.6, 0, -0.85, 30 }
local FOOT_R = { 0.75, 0, 0.65, -35 }
local STEP_L = { -0.6, 0, -1.15, 30 } -- front foot after a step in
local DEFAULTS: { [string]: { number } } = {
	FootL = FOOT_L,
	FootR = FOOT_R,
	HandL = { -1.05, -0.6, -0.3 },
	ElbowR = { 0.8, -1, 0.4 },
	ElbowL = { -0.8, -1, 0.4 },
}

local function sword(length: number, keys: { { [string]: any } }, loop: boolean?): Clip
	local out = {}
	for _, spec in keys do
		local pose: BodyPose.Pose = table.clone(DEFAULTS)
		for name, value in spec do
			if name ~= "t" then
				pose[name] = value
			end
		end
		table.insert(out, { t = spec.t, pose = pose })
	end
	assert(out[#out].t == length, "last key at the clip length")
	return { keys = out, spline = true, steadyHead = true, loop = loop, fadeIn = 0.06, fadeOut = 0.2 }
end

local STANCE: { [string]: { number } } = {
	Root = { -8, -18, 0, 0.05, -0.42, 0 },
	Waist = { -4, -12, 0 },
	HandR = { 0.7, -0.1, -0.95 },
	Blade = { 12, 30, 180 },
}
local function stance(t: number, changes: { [string]: { number } }?): { [string]: any }
	local key: { [string]: any } = { t = t }
	for name, value in STANCE do
		key[name] = value
	end
	if changes then
		for name, value in changes do
			key[name] = value
		end
	end
	return key
end

-- Sword drawn, standing still: knees bent, left foot forward, body turned a little right, blade up in front.
MovePoses.SwordStance = sword(1.6, {
	stance(0),
	stance(0.8, {
		Root = { -9, -18, 0, 0.05, -0.47, 0 },
		HandR = { 0.7, -0.13, -0.95 },
		Blade = { 12, 27, 180 },
		HandL = { -1.05, -0.63, -0.28 },
	}),
	stance(1.6),
}, true)
MovePoses.SwordStance.fadeIn = 0.15

-- Sword drawn, moving: the sword hand trails low behind the right hip; the default run keeps the legs and left arm.
MovePoses.SwordRun = {
	loop = true,
	fadeIn = 0.15,
	fadeOut = 0.15,
	steadyHead = true,
	keys = {
		{ t = 0, pose = { HandR = { 1.15, -0.55, 0.45 }, Blade = { -150, -30, -90 }, ElbowR = { 0.6, -1, 0.8 } } },
		{ t = 1, pose = { HandR = { 1.15, -0.55, 0.45 }, Blade = { -150, -30, -90 }, ElbowR = { 0.6, -1, 0.8 } } },
	},
}

-- Hit 1: wind back to the right, step in, a flat cut from right to left across the chest.
MovePoses.Swing1 = sword(0.55, {
	stance(0),
	{
		t = 0.05,
		Root = { -10, -38, 0, 0.15, -0.45, 0.15 },
		Waist = { -2, -22, 0 },
		HandR = { 1.35, 0.3, 0.35 },
		Blade = { -120, 6, 90 },
		HandL = { -0.7, 0.1, -1.0 },
	},
	{
		t = 0.11,
		Root = { -14, 8, 0, 0, -0.5, -0.25 },
		Waist = { 0, 12, 0 },
		HandR = { 0.35, 0.25, -1.6 },
		Blade = { 0, 2, 90 },
		HandL = { -1.1, -0.2, -0.2 },
		FootL = STEP_L,
	},
	{
		t = 0.18,
		Root = { -16, 38, 0, -0.1, -0.52, -0.35 },
		Waist = { 2, 26, 0 },
		HandR = { -1.0, 0.15, -1.0 },
		Blade = { 95, -4, 90 },
		HandL = { -1.0, -0.3, 0.45 },
		FootL = STEP_L,
	},
	{
		t = 0.32,
		Root = { -14, 34, 0, -0.08, -0.5, -0.3 },
		Waist = { 0, 22, 0 },
		HandR = { -0.85, -0.15, -0.95 },
		Blade = { 80, -22, 60 },
		HandL = { -1.0, -0.4, 0.3 },
		FootL = STEP_L,
	},
	{
		t = 0.55,
		Root = { -15, 36, 0, -0.1, -0.52, -0.3 },
		Waist = { 0, 24, 0 },
		HandR = { -0.75, -0.45, -0.95 },
		Blade = { 75, -40, -60 },
		HandL = { -1.0, -0.45, 0.25 },
		FootL = STEP_L,
	},
})

-- Hit 2: from low left, a rising backhand up across the front to high right.
MovePoses.Swing2 = sword(0.58, {
	{ t = 0 },
	{
		t = 0.06,
		Root = { -18, 44, 0, -0.12, -0.58, -0.3 },
		Waist = { 2, 28, 0 },
		HandR = { -0.95, -0.6, -0.7 },
		Blade = { 105, -42, -60 },
		HandL = { -0.9, -0.5, 0.35 },
		FootL = STEP_L,
	},
	{
		t = 0.12,
		Root = { -12, -2, 0, 0.05, -0.48, -0.35 },
		Waist = { -6, -10, 0 },
		HandR = { 0.35, 0.45, -1.55 },
		Blade = { -5, 22, -60 },
		HandL = { -0.8, 0.1, -0.9 },
		FootL = STEP_L,
	},
	{
		t = 0.2,
		Root = { -6, -32, 0, 0.12, -0.4, -0.25 },
		Waist = { -10, -20, 0 },
		HandR = { 1.15, 1.45, -0.55 },
		Blade = { -85, 55, -60 },
		HandL = { -0.7, 0.0, -1.0 },
		FootL = STEP_L,
	},
	{
		t = 0.34,
		Root = { -6, -30, 0, 0.1, -0.4, -0.2 },
		Waist = { -10, -18, 0 },
		HandR = { 1.05, 1.6, -0.35 },
		Blade = { -75, 70, -120 },
		HandL = { -0.8, -0.2, -0.8 },
		FootL = STEP_L,
	},
	{
		t = 0.58,
		Root = { -6, -28, 0, 0.1, -0.4, -0.2 },
		Waist = { -10, -18, 0 },
		HandR = { 1.0, 1.65, -0.25 },
		Blade = { -60, 80, -180 },
		HandL = { -0.85, -0.25, -0.7 },
		FootL = STEP_L,
	},
})

-- Hit 3: a quick diagonal from high right down to low left.
MovePoses.Swing3 = sword(0.4, {
	{ t = 0 },
	{
		t = 0.04,
		Root = { -4, -34, 0, 0.12, -0.38, -0.15 },
		Waist = { -14, -22, 0 },
		HandR = { 1.1, 1.9, 0.05 },
		Blade = { -70, 100, -180 },
		HandL = { -0.8, -0.1, -0.9 },
		FootL = STEP_L,
	},
	{
		t = 0.09,
		Root = { -18, 6, 0, 0, -0.55, -0.4 },
		Waist = { 4, 12, 0 },
		HandR = { 0.25, 0.5, -1.55 },
		Blade = { 15, -8, -180 },
		HandL = { -1.05, -0.3, 0.0 },
		FootL = STEP_L,
	},
	{
		t = 0.15,
		Root = { -24, 28, 0, -0.1, -0.65, -0.4 },
		Waist = { 6, 20, 0 },
		HandR = { -0.75, -0.5, -1.05 },
		Blade = { 60, -55, -180 },
		HandL = { -1.0, -0.4, 0.45 },
		FootL = STEP_L,
	},
	{
		t = 0.25,
		Root = { -22, 26, 0, -0.1, -0.6, -0.4 },
		Waist = { 5, 18, 0 },
		HandR = { -0.65, -0.4, -0.95 },
		Blade = { 55, -48, -180 },
		HandL = { -1.0, -0.4, 0.45 },
		FootL = STEP_L,
	},
	{
		t = 0.4,
		Root = { -12, 0, 0, 0, -0.48, -0.3 },
		Waist = { -8, -6, 0 },
		HandR = { 0.45, 1.25, -0.35 },
		Blade = { 5, 105, -180 },
		HandL = { -0.9, -0.2, -0.6 },
		FootL = STEP_L,
	},
})

-- Hit 4: blade raised over the head, chest arched back, then a heavy chop down and across to the left.
MovePoses.Swing4 = sword(0.48, {
	{ t = 0 },
	{
		t = 0.08,
		Root = { -2, -22, 0, 0.12, -0.32, 0.05 },
		Waist = { -16, -14, 0 },
		HandR = { 0.6, 2.05, 0.2 },
		Blade = { -5, 140, -180 },
		ElbowR = { 1, 0.4, 0.2 },
		HandL = { -0.6, 0.4, -1.0 },
	},
	{
		t = 0.16,
		Root = { -28, 14, 0, 0, -0.72, -0.45 },
		Waist = { 10, 14, 0 },
		HandR = { 0.15, 0.25, -1.6 },
		Blade = { 22, -25, -180 },
		HandL = { -1.05, -0.4, 0.2 },
		FootL = { -0.6, 0, -1.35, 30 },
	},
	{
		t = 0.24,
		Root = { -32, 28, 0, -0.1, -0.8, -0.5 },
		Waist = { 10, 20, 0 },
		HandR = { -0.6, -0.9, -1.0 },
		Blade = { 48, -70, -180 },
		HandL = { -1.0, -0.4, 0.5 },
		FootL = { -0.6, 0, -1.35, 30 },
	},
	{
		t = 0.48,
		Root = { -20, -28, 0, 0.1, -0.62, -0.2 },
		Waist = { 0, -16, 0 },
		HandR = { 1.1, -0.65, -0.55 },
		Blade = { -35, -55, -360 },
		HandL = { -0.7, -0.2, -0.9 },
		FootL = { -0.6, 0, -1.35, 30 },
	},
})

-- Hit 5, the finisher: coil low to the right, then a rising cut that carries the whole body up past the head.
MovePoses.Swing5 = sword(0.8, {
	{ t = 0 },
	{
		t = 0.15,
		Root = { -24, -50, 0, 0.2, -0.85, 0.15 },
		Waist = { 4, -26, 0 },
		HandR = { 1.3, -1.0, 0.35 },
		Blade = { -130, -38, -360 },
		HandL = { -0.4, 0.25, -1.2 },
		FootL = { -0.75, 0, -1.3, 30 },
		FootR = { 0.85, 0, 0.8, -40 },
	},
	{
		t = 0.27,
		Root = { -6, 2, 0, 0, -0.35, -0.45 },
		Waist = { -10, 4, 0 },
		HandR = { 0.3, 0.6, -1.6 },
		Blade = { -5, 25, -360 },
		HandL = { -1.1, -0.2, 0.1 },
		FootL = { -0.75, 0, -1.3, 30 },
		FootR = { 0.85, 0, 0.8, -40 },
	},
	{
		t = 0.36,
		Root = { 4, 24, 0, -0.05, -0.05, -0.45 },
		Waist = { -16, 14, 0 },
		HandR = { -0.35, 2.1, -0.55 },
		Blade = { 35, 105, -360 },
		HandL = { -1.2, 0.1, 0.4 },
		FootL = { -0.75, 0, -1.3, 30 },
		FootR = { 0.85, 0, 0.8, -40 },
	},
	{
		t = 0.5,
		Root = { 0, 22, 0, -0.05, -0.15, -0.4 },
		Waist = { -14, 14, 0 },
		HandR = { -0.3, 2.0, -0.45 },
		Blade = { 30, 108, -360 },
		HandL = { -1.2, 0.0, 0.4 },
		FootL = { -0.75, 0, -1.3, 30 },
		FootR = { 0.85, 0, 0.8, -40 },
	},
	stance(0.8, { Blade = { 12, 30, -180 } }),
})

-- Each hit starts from the pose the hit before it ends on, so a chain flows without a snap.
for _, pair in { { "Swing2", "Swing1" }, { "Swing3", "Swing2" }, { "Swing4", "Swing3" }, { "Swing5", "Swing4" } } do
	local clip, before = MovePoses[pair[1]], MovePoses[pair[2]]
	clip.keys[1].pose = before.keys[#before.keys].pose
end

-- Dash: a one-frame tuck, then the body near flat, head first, sword up and back, legs straight behind.
MovePoses.Dash = {
	fadeIn = 0.02,
	fadeOut = 0.12,
	keys = {
		{
			t = 0,
			pose = {
				Root = { -25, 0, 0 },
				Neck = { 10, 0, 0 },
				RA = { 60, 0, 10, 0 },
				LA = { 40, 0, -10, 0 },
				RL = { 50, 0, 0, 0 },
				LL = { 60, 0, 0, 0 },
			},
		},
		{
			t = 0.06,
			pose = {
				Root = { -66, 0, 0, 0, -0.3, 0 },
				Neck = { 50, 0, 0 },
				RA = { -40, 0, 20, 180 },
				LA = { -50, 0, -25, 0 },
				RL = { -8, 0, 6, 0 },
				LL = { 4, 0, -6, 0 },
			},
		},
		{
			t = 0.3,
			pose = {
				Root = { -64, 0, 0, 0, -0.3, 0 },
				Neck = { 48, 0, 0 },
				RA = { -45, 0, 22, 180 },
				LA = { -55, 0, -28, 0 },
				RL = { -10, 0, 8, 0 },
				LL = { 2, 0, -8, 0 },
			},
		},
	},
}

-- Air jump: legs trail straight down, the blade comes up vertical, then swings flat to the right at the top.
MovePoses.DoubleJump = {
	fadeIn = 0.02,
	fadeOut = 0.15,
	keys = {
		{
			t = 0,
			pose = {
				Root = { -15, 0, 0 },
				RA = { 20, 0, 15, 0 },
				LA = { 20, 0, -20, 0 },
				RL = { 30, 0, 0, 0 },
				LL = { 45, 0, 0, 0 },
			},
		},
		{
			t = 0.1,
			pose = {
				Root = { 4, 0, 0 },
				Neck = { -8, 0, 0 },
				RA = { 95, 0, 10, 0 },
				LA = { 10, 0, -35, 0 },
				RL = { -6, 0, 5, 0 },
				LL = { 4, 0, -5, 0 },
			},
		},
		{
			t = 0.28,
			pose = {
				Root = { 0, -10, 0 },
				Neck = { -4, 8, 0 },
				RA = { 80, -75, 10, -90 },
				LA = { 10, 0, -40, 0 },
				RL = { -8, 0, 6, 0 },
				LL = { 2, 0, -6, 0 },
			},
		},
		{
			t = 0.4,
			ease = "smooth",
			pose = {
				Root = { 0, -10, 0 },
				Neck = { -4, 8, 0 },
				RA = { 75, -75, 10, -90 },
				LA = { 10, 0, -40, 0 },
				RL = { -8, 0, 6, 0 },
				LL = { 2, 0, -6, 0 },
			},
		},
	},
}

-- Ground jump: a quick crouch, then the body stretches up with the legs trailing.
MovePoses.JumpLaunch = {
	fadeIn = 0.02,
	fadeOut = 0.15,
	keys = {
		{
			t = 0,
			pose = {
				Root = { -22, 0, 0, 0, -0.7, 0 },
				Neck = { 12, 0, 0 },
				RA = { -20, 0, 12, 0 },
				LA = { -20, 0, -12, 0 },
				RL = { 35, 0, 0, 0 },
				LL = { 45, 0, 0, 0 },
			},
		},
		{
			t = 0.12,
			pose = {
				Root = { 4, 0, 0 },
				Neck = { -6, 0, 0 },
				RA = { 30, 0, 18, 0 },
				LA = { 25, 0, -18, 0 },
				RL = { -8, 0, 4, 0 },
				LL = { 6, 0, -4, 0 },
			},
		},
		{
			t = 0.3,
			ease = "smooth",
			pose = {
				Root = { 2, 0, 0 },
				RA = { 20, 0, 15, 0 },
				LA = { 18, 0, -15, 0 },
				RL = { -5, 0, 3, 0 },
				LL = { 4, 0, -3, 0 },
			},
		},
	},
}

-- Landing from a high fall: drop into a crouch, sword low to the right, then stand.
MovePoses.LandRoll = {
	fadeIn = 0.02,
	fadeOut = 0.15,
	keys = {
		{
			t = 0,
			pose = {
				Root = { -30, -10, 0, 0, -1.1, 0 },
				Neck = { 20, 8, 0 },
				RA = { 20, -30, 30, -90 },
				LA = { 30, 0, -30, 0 },
				RL = { -20, 0, 12, 0 },
				LL = { 55, 0, -10, 0 },
			},
		},
		{
			t = 0.25,
			pose = {
				Root = { -26, -10, 0, 0, -0.95, 0 },
				Neck = { 18, 8, 0 },
				RA = { 18, -30, 28, -90 },
				LA = { 28, 0, -28, 0 },
				RL = { -18, 0, 12, 0 },
				LL = { 50, 0, -10, 0 },
			},
		},
		{
			t = 0.4,
			ease = "smooth",
			pose = {
				Root = { -8, 0, 0, 0, -0.2, 0 },
				Neck = { 4, 0, 0 },
				RA = { 8, 0, 15, 0 },
				LA = { 8, 0, -10, 0 },
				RL = { -4, 0, 4, 0 },
				LL = { 8, 0, -4, 0 },
			},
		},
	},
}

-- On the ground the chest does most of the turning and leaning: half the Root pitch and roll and 60% of its yaw move
-- to the Waist, so the hips and feet stay square while the upper body twists into each cut (R6 has no waist and keeps
-- only the Root part).
local function chestLeads(clip: Clip)
	for _, key in clip.keys do
		local r = key.pose.Root
		if r and key.pose.Waist == nil then
			local pitch, yaw, roll = r[1] or 0, r[2] or 0, r[3] or 0
			key.pose.Waist = { pitch * 0.5, yaw * 0.6, roll * 0.5 }
			key.pose.Root = { pitch * 0.5, yaw * 0.4, roll * 0.5, r[4] or 0, r[5] or 0, r[6] or 0 }
		end
	end
end
chestLeads(MovePoses.LandRoll)

return MovePoses
