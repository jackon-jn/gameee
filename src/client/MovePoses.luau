--!strict
-- Key poses for the body, played by BodyPose: the sword stance, the five M1 hits, and the movement moves (dash,
-- jump, air jump, landing). Numbers are explained at the top of BodyPose. Times are seconds (30 fps frame / 30).

local BodyPose = require(script.Parent.BodyPose)

type Clip = BodyPose.Clip

-- Fencing stance shared by the hits: left leg forward, right leg back, a slight crouch.
local LEGS_RL = { -18, 0, 8, 0 }
local LEGS_LL = { 28, 0, -8, 0 }

local MovePoses: { [string]: Clip } = {}

-- Sword drawn, standing still: low crouch, chest turned a little right, blade out at the right hip, tip up.
MovePoses.SwordStance = {
	loop = true,
	fadeIn = 0.15,
	fadeOut = 0.15,
	keys = {
		{
			t = 0,
			pose = {
				Root = { -14, -22, 0, 0, -0.35, 0 },
				Neck = { 6, 20, 0 },
				RA = { 8, 0, 22, -90 },
				LA = { 12, 0, -14, 0 },
				RL = LEGS_RL,
				LL = LEGS_LL,
			},
		},
		{
			t = 0.63,
			ease = "smooth",
			pose = {
				Root = { -16, -22, 0, 0, -0.45, 0 },
				Neck = { 8, 20, 0 },
				RA = { 10, 0, 24, -90 },
				LA = { 14, 0, -16, 0 },
				RL = LEGS_RL,
				LL = LEGS_LL,
			},
		},
		{
			t = 1.26,
			ease = "smooth",
			pose = {
				Root = { -14, -22, 0, 0, -0.35, 0 },
				Neck = { 6, 20, 0 },
				RA = { 8, 0, 22, -90 },
				LA = { 12, 0, -14, 0 },
				RL = LEGS_RL,
				LL = LEGS_LL,
			},
		},
	},
}

-- Sword drawn, moving: only the arms, so the default run keeps the legs.
MovePoses.SwordRun = {
	loop = true,
	fadeIn = 0.15,
	fadeOut = 0.15,
	keys = {
		{ t = 0, pose = { RA = { -25, 0, 18, -150 }, LA = { 20, 0, -10, 0 } } },
		{ t = 1, pose = { RA = { -25, 0, 18, -150 }, LA = { 20, 0, -10, 0 } } },
	},
}

-- Hit 1: wound to the left, the torso snaps right and the blade whips flat across at hip height.
MovePoses.Swing1 = {
	fadeIn = 0.03,
	fadeOut = 0.12,
	keys = {
		{
			t = 0,
			pose = {
				Root = { -12, 30, 0, 0, -0.4, 0 },
				Neck = { 0, -20, 0 },
				RA = { 45, 95, 0, -90 },
				LA = { 20, 0, -20, 0 },
				RL = LEGS_RL,
				LL = LEGS_LL,
			},
		},
		{
			t = 0.1,
			pose = {
				Root = { -14, -38, 0, 0, -0.5, -0.4 },
				Neck = { 4, 30, 0 },
				RA = { 70, -85, 0, -90 },
				LA = { 10, 0, -35, 0 },
				RL = LEGS_RL,
				LL = LEGS_LL,
			},
		},
		{
			t = 0.22,
			pose = {
				Root = { -18, -46, 0, 0, -0.55, -0.5 },
				Neck = { 6, 36, 0 },
				RA = { 55, -110, 8, -100 },
				LA = { 8, 0, -40, 0 },
				RL = LEGS_RL,
				LL = LEGS_LL,
			},
		},
		{
			t = 0.5,
			ease = "smooth",
			pose = {
				Root = { -16, -40, 0, 0, -0.5, -0.4 },
				Neck = { 6, 32, 0 },
				RA = { 50, -100, 8, -100 },
				LA = { 10, 0, -35, 0 },
				RL = LEGS_RL,
				LL = LEGS_LL,
			},
		},
	},
}

-- Hit 2: from low right, rising up and over to high left.
MovePoses.Swing2 = {
	fadeIn = 0.03,
	fadeOut = 0.12,
	keys = {
		{
			t = 0,
			pose = {
				Root = { -16, -40, 0, 0, -0.5, -0.4 },
				Neck = { 6, 32, 0 },
				RA = { 15, -70, 25, -90 },
				LA = { 10, 0, -30, 0 },
				RL = LEGS_RL,
				LL = LEGS_LL,
			},
		},
		{
			t = 0.1,
			pose = {
				Root = { -4, 25, -6, 0, -0.3, -0.5 },
				Neck = { -6, -20, 0 },
				RA = { 150, 45, -10, -90 },
				LA = { 0, 0, -45, 0 },
				RL = LEGS_RL,
				LL = LEGS_LL,
			},
		},
		{
			t = 0.24,
			pose = {
				Root = { -20, 35, -4, 0, -0.55, -0.6 },
				Neck = { 6, -26, 0 },
				RA = { 120, 70, -15, -60 },
				LA = { 0, 0, -40, 0 },
				RL = LEGS_RL,
				LL = LEGS_LL,
			},
		},
		{
			t = 0.55,
			ease = "smooth",
			pose = {
				Root = { -16, 30, 0, 0, -0.5, -0.5 },
				Neck = { 6, -24, 0 },
				RA = { 110, 60, -10, -60 },
				LA = { 5, 0, -35, 0 },
				RL = LEGS_RL,
				LL = LEGS_LL,
			},
		},
	},
}

-- Hit 3: a short quick flick, low across the legs from right to upper left.
MovePoses.Swing3 = {
	fadeIn = 0.03,
	fadeOut = 0.1,
	keys = {
		{
			t = 0,
			pose = {
				Root = { -18, -20, 0, 0, -0.6, -0.4 },
				Neck = { 6, 16, 0 },
				RA = { 5, -75, 20, -120 },
				LA = { 10, 0, -30, 0 },
				RL = LEGS_RL,
				LL = LEGS_LL,
			},
		},
		{
			t = 0.08,
			pose = {
				Root = { -22, 28, 0, 0, -0.7, -0.6 },
				Neck = { 8, -22, 0 },
				RA = { 75, 70, -10, -70 },
				LA = { 10, 0, -40, 0 },
				RL = LEGS_RL,
				LL = LEGS_LL,
			},
		},
		{
			t = 0.38,
			ease = "smooth",
			pose = {
				Root = { -20, 24, 0, 0, -0.65, -0.6 },
				Neck = { 8, -20, 0 },
				RA = { 80, 65, -10, -60 },
				LA = { 10, 0, -35, 0 },
				RL = LEGS_RL,
				LL = LEGS_LL,
			},
		},
	},
}

-- Hit 4: arm overhead, torso tilts back, then a big slash down and across to the left.
MovePoses.Swing4 = {
	fadeIn = 0.04,
	fadeOut = 0.12,
	keys = {
		{
			t = 0,
			pose = {
				Root = { 8, -15, 0, 0, -0.2, 0 },
				Neck = { -12, 10, 0 },
				RA = { 175, -10, 10, -90 },
				LA = { 30, 0, -30, 0 },
				RL = LEGS_RL,
				LL = LEGS_LL,
			},
		},
		{
			t = 0.07,
			pose = {
				Root = { 10, -20, 0, 0, -0.15, 0 },
				Neck = { -15, 12, 0 },
				RA = { 185, -20, 15, -90 },
				LA = { 35, 0, -35, 0 },
				RL = LEGS_RL,
				LL = LEGS_LL,
			},
		},
		{
			t = 0.17,
			pose = {
				Root = { -26, 30, 0, 0, -0.6, -0.6 },
				Neck = { 10, -24, 0 },
				RA = { 40, 80, -20, -90 },
				LA = { 0, 0, -45, 0 },
				RL = LEGS_RL,
				LL = LEGS_LL,
			},
		},
		{
			t = 0.46,
			ease = "smooth",
			pose = {
				Root = { -22, 26, 0, 0, -0.55, -0.5 },
				Neck = { 8, -22, 0 },
				RA = { 45, 75, -15, -90 },
				LA = { 5, 0, -40, 0 },
				RL = LEGS_RL,
				LL = LEGS_LL,
			},
		},
	},
}

-- Hit 5, the finisher: from low right a full vertical slash up past the head, then a deep crouch with the blade low.
MovePoses.Swing5 = {
	fadeIn = 0.04,
	fadeOut = 0.2,
	keys = {
		{
			t = 0,
			pose = {
				Root = { -20, -25, 0, 0, -0.6, 0 },
				Neck = { 8, 20, 0 },
				RA = { -35, -30, 20, 0 },
				LA = { 20, 0, -20, 0 },
				RL = LEGS_RL,
				LL = LEGS_LL,
			},
		},
		{
			t = 0.12,
			pose = {
				Root = { 6, 0, 0, 0, 0, -0.8 },
				Neck = { -10, 0, 0 },
				RA = { 175, 15, 0, 0 },
				LA = { 60, 0, -40, 0 },
				RL = { -5, 0, 6, 0 },
				LL = { 10, 0, -6, 0 },
			},
		},
		{
			t = 0.26,
			pose = {
				Root = { -38, 10, 0, 0, -0.85, -1.4 },
				Neck = { 30, -8, 0 },
				RA = { 75, 35, 0, 180 },
				LA = { 20, 0, -50, 0 },
				RL = { -35, 0, 10, 0 },
				LL = { 55, 0, -10, 0 },
			},
		},
		{
			t = 0.75,
			ease = "smooth",
			pose = {
				Root = { -36, 10, 0, 0, -0.8, -1.4 },
				Neck = { 28, -8, 0 },
				RA = { 72, 32, 0, 180 },
				LA = { 20, 0, -45, 0 },
				RL = { -32, 0, 10, 0 },
				LL = { 52, 0, -10, 0 },
			},
		},
	},
}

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
for _, name in { "SwordStance", "Swing1", "Swing2", "Swing3", "Swing4", "Swing5", "LandRoll" } do
	chestLeads(MovePoses[name])
end

return MovePoses
