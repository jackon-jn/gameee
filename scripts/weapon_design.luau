--!nocheck
-- Weapon key targets (specs: docs/anims/<weapon>.md). Hip space: x right, y up, -z forward, studs from the Torso
-- centre; the right shoulder pivot is at (1, 0.5, 0) and the hand reaches about 1.6 studs from it. `hand` is the
-- right grip point, `blade` the direction the blade or shaft points from it, `left` the left arm {pitch, out, roll},
-- `arm` sets the right arm angles directly instead of solving. Run `lune run scripts/weapon_solve` after a change.
local HOLD = { t = 0, hold = true }

local DESIGN = {
	Sword = {
		hold = {
			idle = { hand = { 1.55, -0.85, -0.5 }, blade = { 0.25, -0.35, -0.9 }, left = { 4, 8, 0 }, st = 8 },
			run = { hand = { 1.6, -0.6, 0.55 }, blade = { 0.2, -0.45, 0.85 }, left = { 0, 8, 0 } },
			swing = 10,
			leftFree = true,
		},
		combo = {
			{ -- 1 diagonal down, high right to low left
				trail = { 0.06, 0.2 },
				keys = {
					HOLD,
					{
						t = 0.07,
						hand = { 1.8, 1.5, -0.2 },
						blade = { 0.35, 0.55, 0.75 },
						lean = -4,
						twist = -22,
						st = 12,
						left = { 45, 12, 0 },
					},
					{
						t = 0.11,
						hand = { 0.95, 0.5, -1.6 },
						blade = { -0.55, -0.25, -0.8 },
						lean = 8,
						twist = 10,
						st = 22,
						left = { -20, 28, 0 },
					},
					{
						t = 0.19,
						hand = { 0.3, -0.5, -1.25 },
						blade = { -0.75, -0.6, -0.25 },
						lean = 11,
						twist = 26,
						st = 24,
						left = { -38, 34, 0 },
					},
					{
						t = 0.3,
						hand = { 0.9, -0.8, -0.9 },
						blade = { -0.3, -0.6, -0.7 },
						lean = 6,
						twist = 14,
						st = 18,
						left = { -15, 20, 0 },
					},
					{ t = 0.46, hold = true },
				},
			},
			{ -- 2 rising, low left to high right
				trail = { 0.07, 0.21 },
				keys = {
					HOLD,
					{
						t = 0.07,
						hand = { 0.35, -0.6, -1.05 },
						blade = { -0.6, -0.7, -0.35 },
						lean = 9,
						twist = 24,
						st = 18,
						left = { -30, 30, 0 },
					},
					{
						t = 0.12,
						hand = { 1.2, 0.3, -1.6 },
						blade = { 0.4, 0.55, -0.75 },
						lean = 4,
						twist = -5,
						st = 22,
						left = { 25, 20, 0 },
					},
					{
						t = 0.2,
						hand = { 1.85, 1.4, -0.6 },
						blade = { 0.55, 0.75, 0.35 },
						lean = -3,
						twist = -22,
						st = 20,
						left = { 42, 24, 0 },
					},
					{
						t = 0.32,
						hand = { 1.7, 0.2, -0.9 },
						blade = { 0.3, 0.3, -0.9 },
						lean = 0,
						twist = -10,
						st = 14,
						left = { 15, 15, 0 },
					},
					{ t = 0.5, hold = true },
				},
			},
			{ -- 3 flat sweep right to left at chest height
				trail = { 0.05, 0.17 },
				keys = {
					HOLD,
					{
						t = 0.05,
						hand = { 1.9, 0.35, -0.4 },
						blade = { 0.95, 0.1, 0.3 },
						lean = 2,
						twist = -35,
						st = 14,
						left = { 50, 26, 0 },
					},
					{
						t = 0.09,
						hand = { 1.0, 0.45, -1.6 },
						blade = { 0.1, 0.0, -1 },
						lean = 7,
						twist = 0,
						st = 22,
						left = { -8, 34, 0 },
					},
					{
						t = 0.16,
						hand = { 0.25, 0.4, -1.3 },
						blade = { -0.95, 0.05, -0.3 },
						lean = 9,
						twist = 34,
						st = 24,
						left = { -42, 40, 0 },
					},
					{
						t = 0.26,
						hand = { 0.6, -0.4, -1.05 },
						blade = { -0.6, -0.4, -0.7 },
						lean = 6,
						twist = 20,
						st = 18,
						left = { -20, 25, 0 },
					},
					{ t = 0.37, hold = true },
				},
			},
			{ -- 4 thrust
				trail = { 0.11, 0.21 },
				keys = {
					HOLD,
					{
						t = 0.09,
						hand = { 1.5, 0.25, 0.6 },
						blade = { 0.05, 0.05, -1 },
						lean = -2,
						twist = -30,
						st = 18,
						left = { 60, 10, -20 },
					},
					{
						t = 0.16,
						hand = { 0.9, 0.4, -1.95 },
						blade = { -0.05, 0.0, -1 },
						lean = 14,
						twist = 18,
						st = 30,
						left = { -35, 25, 0 },
					},
					{
						t = 0.27,
						hand = { 0.95, 0.35, -1.85 },
						blade = { 0, 0.02, -1 },
						lean = 13,
						twist = 16,
						st = 30,
						left = { -35, 25, 0 },
					},
					{ t = 0.45, hold = true },
				},
			},
			{ -- 5 finisher: overhead cleave from behind the head
				trail = { 0.19, 0.34 },
				keys = {
					HOLD,
					{
						t = 0.12,
						hand = { 1.3, 1.9, 0.3 },
						blade = { 0.05, 0.4, 0.9 },
						lean = -10,
						twist = -10,
						st = 16,
						left = { 160, 5, 0 },
					},
					{
						t = 0.2,
						hand = { 1.1, 2.0, -0.6 },
						blade = { 0, 0.95, -0.3 },
						lean = -6,
						twist = 0,
						st = 20,
						left = { 168, 2, 0 },
					},
					{
						t = 0.27,
						hand = { 0.9, 0.2, -1.8 },
						blade = { -0.05, -0.35, -0.95 },
						lean = 22,
						twist = 5,
						st = 34,
						left = { 80, -8, 0 },
					},
					{
						t = 0.36,
						hand = { 0.9, -0.6, -1.4 },
						blade = { 0, -0.85, -0.5 },
						lean = 24,
						twist = 5,
						st = 34,
						left = { 40, 10, 0 },
					},
					{
						t = 0.46,
						hand = { 0.95, -0.6, -1.35 },
						blade = { 0, -0.85, -0.5 },
						lean = 20,
						twist = 4,
						st = 30,
						left = { 30, 12, 0 },
					},
					{ t = 0.62, hold = true },
				},
			},
		},
		skill = { -- E dash-slash: draw back low, dash, wide slash on arrival
			trail = { 0.28, 0.46 },
			keys = {
				HOLD,
				{
					t = 0.15,
					hand = { 1.3, -0.4, 0.9 },
					blade = { 0.3, -0.4, 0.85 },
					lean = 12,
					twist = -35,
					st = 26,
					left = { 45, 10, 0 },
				},
				{
					t = 0.2,
					hand = { 1.3, -0.35, 0.9 },
					blade = { 0.3, -0.4, 0.85 },
					lean = 18,
					twist = -35,
					st = 28,
					left = { 40, 12, 0 },
				},
				{
					t = 0.32,
					hand = { 1.9, 0.3, -0.3 },
					blade = { 0.95, 0.05, 0.2 },
					lean = 14,
					twist = -30,
					st = 26,
					left = { 50, 20, 0 },
				},
				{
					t = 0.4,
					hand = { 0.3, 0.35, -1.3 },
					blade = { -0.95, 0, -0.25 },
					lean = 10,
					twist = 35,
					st = 30,
					left = { -40, 40, 0 },
				},
				{
					t = 0.52,
					hand = { 0.5, -0.5, -1.05 },
					blade = { -0.7, -0.5, -0.5 },
					lean = 8,
					twist = 24,
					st = 24,
					left = { -20, 24, 0 },
				},
				{ t = 0.7, hold = true },
			},
		},
	},

	-- Staff: two hands on the shaft (left hand 1 stud toward the head); `blade` is the way the head points.
	Staff = {
		hold = {
			idle = { hand = { 0.4, -0.5, -1.0 }, blade = { -0.45, 0.8, -0.35 }, st = 8 },
			run = { hand = { 0.9, -0.6, -0.6 }, blade = { -0.6, 0.5, -0.6 } },
			swing = 0,
			twoHand = 1.0,
		},
		combo = {
			{ -- 1 overhead strike, head comes down in front
				trail = { 0.07, 0.22 },
				keys = {
					HOLD,
					{
						t = 0.08,
						hand = { 0.9, 1.2, -0.6 },
						blade = { -0.2, 0.7, 0.65 },
						lean = -4,
						twist = -12,
						st = 12,
					},
					{
						t = 0.14,
						hand = { 0.4, -0.1, -1.4 },
						blade = { -0.1, -0.3, -0.95 },
						lean = 10,
						twist = 6,
						st = 22,
					},
					{
						t = 0.24,
						hand = { 0.3, -0.4, -1.2 },
						blade = { -0.2, -0.6, -0.75 },
						lean = 9,
						twist = 8,
						st = 20,
					},
					{ t = 0.44, hold = true },
				},
			},
			{ -- 2 sweep left to right with the head
				trail = { 0.07, 0.22 },
				keys = {
					HOLD,
					{
						t = 0.07,
						hand = { 0.1, 0.0, -1.3 },
						blade = { -0.95, 0.1, -0.3 },
						lean = 4,
						twist = 28,
						st = 14,
					},
					{ t = 0.14, hand = { 0.8, 0.0, -1.3 }, blade = { 0.5, 0.1, -0.85 }, lean = 6, twist = -6, st = 20 },
					{ t = 0.22, hand = { 1.3, 0.0, -0.9 }, blade = { 0.95, 0.0, 0.1 }, lean = 5, twist = -28, st = 18 },
					{ t = 0.44, hold = true },
				},
			},
			{ -- 3 rising sweep from low in front
				trail = { 0.07, 0.21 },
				keys = {
					HOLD,
					{
						t = 0.07,
						hand = { 0.6, -0.7, -1.0 },
						blade = { -0.1, -0.8, -0.6 },
						lean = 10,
						twist = 10,
						st = 18,
					},
					{ t = 0.13, hand = { 0.6, 0.8, -1.2 }, blade = { 0.0, 0.8, -0.6 }, lean = 0, twist = -4, st = 20 },
					{ t = 0.22, hand = { 0.7, 1.2, -0.8 }, blade = { 0.0, 0.95, 0.2 }, lean = -4, twist = -8, st = 16 },
					{ t = 0.44, hold = true },
				},
			},
			{ -- 4 plant: lift the staff upright, thump the butt down, light pulses all round
				trail = { 0.1, 0.24 },
				keys = {
					HOLD,
					{ t = 0.12, hand = { 0.6, 1.0, -0.8 }, blade = { 0.0, 1.0, -0.1 }, lean = -6, twist = 0, st = 12 },
					{
						t = 0.22,
						hand = { 0.5, -0.4, -1.2 },
						blade = { 0.0, 1.0, -0.15 },
						lean = 10,
						twist = 0,
						st = 26,
					},
					{ t = 0.4, hand = { 0.5, -0.4, -1.2 }, blade = { 0.0, 1.0, -0.15 }, lean = 8, twist = 0, st = 24 },
					{ t = 0.62, hold = true },
				},
			},
		},
		skill = { -- E light orb: draw the staff back, thrust the head forward, the orb leaves it
			trail = { 0.26, 0.42 },
			keys = {
				HOLD,
				{ t = 0.22, hand = { 1.3, 0.3, 0.4 }, blade = { 0.2, 0.6, 0.75 }, lean = -4, twist = -30, st = 14 },
				{ t = 0.3, hand = { 0.7, 0.5, -1.4 }, blade = { 0.0, 0.3, -0.95 }, lean = 10, twist = 10, st = 24 },
				{ t = 0.46, hand = { 0.7, 0.45, -1.4 }, blade = { 0.0, 0.3, -0.95 }, lean = 8, twist = 8, st = 22 },
				{ t = 0.7, hold = true },
			},
		},
	},
	-- Spear: one hand, the left arm balances; `blade` is the way the tip points.
	Spear = {
		hold = {
			idle = { hand = { 1.4, -0.6, -0.6 }, blade = { -0.1, 0.35, -0.93 }, left = { 10, 10, 0 }, st = 10 },
			run = { hand = { 1.6, -0.6, 0.3 }, blade = { 0.1, -0.2, 0.97 }, left = { 0, 8, 0 } },
			swing = 8,
			leftFree = true,
		},
		combo = {
			{ -- 1 quick jab
				trail = { 0.07, 0.17 },
				keys = {
					HOLD,
					{
						t = 0.06,
						hand = { 1.4, -0.1, 0.5 },
						blade = { 0.0, 0.05, -1 },
						lean = 0,
						twist = -20,
						st = 14,
						left = { 40, 12, 0 },
					},
					{
						t = 0.12,
						hand = { 1.0, 0.1, -1.5 },
						blade = { -0.05, 0.0, -1 },
						lean = 10,
						twist = 14,
						st = 24,
						left = { -25, 20, 0 },
					},
					{
						t = 0.22,
						hand = { 1.1, 0.0, -1.3 },
						blade = { -0.05, 0.05, -1 },
						lean = 8,
						twist = 10,
						st = 22,
						left = { -15, 15, 0 },
					},
					{ t = 0.42, hold = true },
				},
			},
			{ -- 2 high jab from the other shoulder turn
				trail = { 0.07, 0.17 },
				keys = {
					HOLD,
					{
						t = 0.06,
						hand = { 1.5, 0.3, 0.4 },
						blade = { 0.0, 0.15, -1 },
						lean = -2,
						twist = -28,
						st = 14,
						left = { 55, 15, 0 },
					},
					{
						t = 0.12,
						hand = { 0.9, 0.5, -1.5 },
						blade = { -0.05, 0.1, -1 },
						lean = 8,
						twist = 18,
						st = 26,
						left = { -30, 22, 0 },
					},
					{
						t = 0.22,
						hand = { 1.0, 0.4, -1.35 },
						blade = { -0.05, 0.1, -1 },
						lean = 7,
						twist = 14,
						st = 22,
						left = { -20, 18, 0 },
					},
					{ t = 0.42, hold = true },
				},
			},
			{ -- 3 wide sweep right to left
				trail = { 0.08, 0.24 },
				keys = {
					HOLD,
					{
						t = 0.08,
						hand = { 1.8, 0.2, -0.3 },
						blade = { 0.9, 0.1, -0.4 },
						lean = 2,
						twist = -35,
						st = 14,
						left = { 50, 25, 0 },
					},
					{
						t = 0.16,
						hand = { 0.6, 0.2, -1.4 },
						blade = { -0.3, 0.0, -0.95 },
						lean = 7,
						twist = 5,
						st = 22,
						left = { -10, 35, 0 },
					},
					{
						t = 0.25,
						hand = { 0.1, 0.1, -1.2 },
						blade = { -0.95, 0.0, -0.2 },
						lean = 8,
						twist = 32,
						st = 22,
						left = { -40, 40, 0 },
					},
					{ t = 0.48, hold = true },
				},
			},
			{ -- 4 finisher: long stepping thrust
				trail = { 0.13, 0.26 },
				keys = {
					HOLD,
					{
						t = 0.12,
						hand = { 1.5, 0.4, 0.8 },
						blade = { 0.0, 0.1, -1 },
						lean = -4,
						twist = -35,
						st = 14,
						left = { 70, 10, -20 },
					},
					{
						t = 0.2,
						hand = { 0.9, 0.4, -1.9 },
						blade = { 0.0, 0.0, -1 },
						lean = 16,
						twist = 20,
						st = 34,
						left = { -40, 25, 0 },
					},
					{
						t = 0.34,
						hand = { 0.95, 0.35, -1.8 },
						blade = { 0.0, 0.02, -1 },
						lean = 15,
						twist = 18,
						st = 32,
						left = { -40, 25, 0 },
					},
					{ t = 0.6, hold = true },
				},
			},
		},
		skill = { -- E lunge: coil back, shoot forward with the tip leading
			trail = { 0.3, 0.52 },
			keys = {
				HOLD,
				{
					t = 0.22,
					hand = { 1.5, 0.3, 0.9 },
					blade = { 0.0, 0.1, -1 },
					lean = 6,
					twist = -40,
					st = 20,
					left = { 70, 12, -20 },
				},
				{
					t = 0.3,
					hand = { 1.5, 0.3, 0.9 },
					blade = { 0.0, 0.1, -1 },
					lean = 10,
					twist = -40,
					st = 22,
					left = { 70, 12, -20 },
				},
				{
					t = 0.38,
					hand = { 0.9, 0.4, -1.9 },
					blade = { 0.0, 0.0, -1 },
					lean = 20,
					twist = 22,
					st = 34,
					left = { -45, 25, 0 },
				},
				{
					t = 0.56,
					hand = { 0.95, 0.35, -1.8 },
					blade = { 0.0, 0.02, -1 },
					lean = 16,
					twist = 18,
					st = 30,
					left = { -40, 25, 0 },
				},
				{ t = 0.88, hold = true },
			},
		},
	},
	-- Greatsword: two hands, the left on the pommel side (0.5 studs back along the blade).
	Greatsword = {
		hold = {
			idle = { hand = { 0.25, -0.5, -1.0 }, blade = { 0.3, -0.6, -0.75 }, st = 12 },
			run = { hand = { 0.5, -0.4, -0.9 }, blade = { 0.4, 0.6, 0.7 } },
			swing = 0,
			twoHand = -0.5,
		},
		combo = {
			{ -- 1 heavy diagonal from high right
				trail = { 0.24, 0.42 },
				keys = {
					HOLD,
					{ t = 0.2, hand = { 0.9, 1.2, -0.3 }, blade = { 0.4, 0.6, 0.7 }, lean = -4, twist = -30, st = 14 },
					{
						t = 0.32,
						hand = { 0.2, 0.0, -1.4 },
						blade = { -0.4, -0.4, -0.8 },
						lean = 14,
						twist = 15,
						st = 28,
					},
					{
						t = 0.46,
						hand = { 0.1, -0.6, -1.1 },
						blade = { -0.6, -0.7, -0.3 },
						lean = 14,
						twist = 22,
						st = 28,
					},
					{ t = 0.74, hold = true },
				},
			},
			{ -- 2 rising backhand from low left
				trail = { 0.24, 0.42 },
				keys = {
					HOLD,
					{
						t = 0.2,
						hand = { 0.1, -0.6, -1.1 },
						blade = { -0.7, -0.6, -0.4 },
						lean = 12,
						twist = 26,
						st = 22,
					},
					{ t = 0.32, hand = { 0.6, 0.4, -1.4 }, blade = { 0.6, 0.4, -0.7 }, lean = 4, twist = -10, st = 26 },
					{ t = 0.46, hand = { 0.8, 1.1, -0.8 }, blade = { 0.6, 0.7, 0.4 }, lean = -4, twist = -24, st = 22 },
					{ t = 0.78, hold = true },
				},
			},
			{ -- 3 flat sweep right to left
				trail = { 0.22, 0.4 },
				keys = {
					HOLD,
					{ t = 0.18, hand = { 0.8, 0.2, -1.0 }, blade = { 0.95, 0.1, 0.3 }, lean = 2, twist = -40, st = 16 },
					{ t = 0.3, hand = { 0.3, 0.2, -1.4 }, blade = { 0.0, 0.0, -1 }, lean = 8, twist = 0, st = 26 },
					{
						t = 0.42,
						hand = { 0.0, 0.1, -1.2 },
						blade = { -0.95, 0.0, -0.3 },
						lean = 9,
						twist = 40,
						st = 26,
					},
					{ t = 0.8, hold = true },
				},
			},
			{ -- 4 finisher: overhead cleave into the ground
				trail = { 0.38, 0.56 },
				keys = {
					HOLD,
					{ t = 0.3, hand = { 0.6, 1.6, -0.4 }, blade = { 0.0, 0.6, 0.8 }, lean = -10, twist = -6, st = 16 },
					{ t = 0.38, hand = { 0.6, 1.6, -0.5 }, blade = { 0.0, 0.7, 0.7 }, lean = -8, twist = -6, st = 18 },
					{
						t = 0.48,
						hand = { 0.3, -0.2, -1.5 },
						blade = { 0.0, -0.6, -0.8 },
						lean = 26,
						twist = 4,
						st = 34,
					},
					{
						t = 0.64,
						hand = { 0.3, -0.2, -1.5 },
						blade = { 0.0, -0.6, -0.8 },
						lean = 24,
						twist = 4,
						st = 32,
					},
					{ t = 0.95, hold = true },
				},
			},
		},
		skill = { -- E ground slam: blade high overhead, then straight down into the floor
			trail = { 0.4, 0.58 },
			keys = {
				HOLD,
				{ t = 0.32, hand = { 0.6, 1.7, -0.3 }, blade = { 0.0, 0.5, 0.85 }, lean = -12, twist = 0, st = 14 },
				{ t = 0.42, hand = { 0.6, 1.7, -0.4 }, blade = { 0.0, 0.6, 0.8 }, lean = -10, twist = 0, st = 16 },
				{ t = 0.52, hand = { 0.3, -0.3, -1.5 }, blade = { 0.0, -0.85, -0.5 }, lean = 30, twist = 0, st = 30 },
				{ t = 0.85, hand = { 0.3, -0.3, -1.5 }, blade = { 0.0, -0.85, -0.5 }, lean = 28, twist = 0, st = 30 },
				{ t = 1.2, hold = true },
			},
		},
	},
	-- Fists: arm angles set directly ({pitch, out, roll, wrist}); both arms guard, the stride swings them.
	Fists = {
		hold = {
			idle = { arm = { 50, -15, 0, 0 }, left = { 55, -15, 0 }, st = 10, twist = -8 },
			run = { arm = { -5, 6, 0, 0 }, left = { -5, 6, 0 } },
			swing = 35,
			leftFree = false,
		},
		combo = {
			{ -- 1 left jab
				trail = { 0.03, 0.12 },
				keys = {
					HOLD,
					{ t = 0.07, arm = { 45, -12, 0, 0 }, left = { 95, -12, 0 }, lean = 4, twist = -18, st = 14 },
					{ t = 0.13, arm = { 45, -12, 0, 0 }, left = { 92, -12, 0 }, lean = 4, twist = -16, st = 14 },
					{ t = 0.28, hold = true },
				},
			},
			{ -- 2 right cross
				trail = { 0.03, 0.12 },
				keys = {
					HOLD,
					{ t = 0.07, arm = { 95, -14, 0, 0 }, left = { 45, -12, 0 }, lean = 6, twist = 22, st = 16 },
					{ t = 0.13, arm = { 92, -14, 0, 0 }, left = { 45, -12, 0 }, lean = 6, twist = 20, st = 16 },
					{ t = 0.28, hold = true },
				},
			},
			{ -- 3 left hook
				trail = { 0.02, 0.13 },
				keys = {
					HOLD,
					{ t = 0.03, arm = { 50, -15, 0, 0 }, left = { 80, 35, 0 }, lean = 3, twist = 12, st = 12 },
					{ t = 0.07, arm = { 45, -12, 0, 0 }, left = { 90, -25, 0 }, lean = 6, twist = -26, st = 14 },
					{ t = 0.14, arm = { 45, -12, 0, 0 }, left = { 85, -30, 0 }, lean = 6, twist = -28, st = 14 },
					{ t = 0.3, hold = true },
				},
			},
			{ -- 4 right uppercut
				trail = { 0.04, 0.15 },
				keys = {
					HOLD,
					{ t = 0.04, arm = { 20, -10, 0, 0 }, left = { 55, -15, 0 }, lean = 10, twist = 10, st = 10 },
					{ t = 0.08, arm = { 150, -15, 0, 0 }, left = { 45, -12, 0 }, lean = -6, twist = 16, st = 14 },
					{ t = 0.17, arm = { 142, -10, 0, 0 }, left = { 45, -12, 0 }, lean = -5, twist = 14, st = 14 },
					{ t = 0.33, hold = true },
				},
			},
			{ -- 5 finisher: both palms drive forward
				trail = { 0.12, 0.26 },
				keys = {
					HOLD,
					{ t = 0.1, arm = { 15, 18, 0, 0 }, left = { 15, 18, 0 }, lean = -4, twist = 0, st = 12 },
					{ t = 0.18, arm = { 95, -8, 0, 0 }, left = { 95, -8, 0 }, lean = 14, twist = 0, st = 28 },
					{ t = 0.3, arm = { 93, -8, 0, 0 }, left = { 93, -8, 0 }, lean = 13, twist = 0, st = 26 },
					{ t = 0.5, hold = true },
				},
			},
		},
		skill = nil, -- filled below: the rush is a row of alternating blows
	},
	-- Book: the tome floats by the right shoulder (Combat moves it); the hands cast.
	Book = {
		hold = {
			idle = { arm = { 15, 12, 0, 0 }, left = { 4, 8, 0 }, st = 6 },
			run = { arm = { -20, 8, 0, 0 }, left = { 0, 8, 0 } },
			swing = 15,
			leftFree = true,
			float = true,
		},
		combo = {
			{ -- 1 right palm sends a page
				trail = { 0.08, 0.2 },
				keys = {
					HOLD,
					{ t = 0.07, arm = { 60, 12, 0, 0 }, left = { 10, 10, 0 }, lean = 0, twist = -8, st = 10 },
					{ t = 0.14, arm = { 90, -4, 0, 0 }, left = { -10, 12, 0 }, lean = 4, twist = 10, st = 14 },
					{ t = 0.36, hold = true },
				},
			},
			{ -- 2 left palm
				trail = { 0.08, 0.2 },
				keys = {
					HOLD,
					{ t = 0.07, arm = { 25, 12, 0, 0 }, left = { 60, 12, 0 }, lean = 0, twist = 8, st = 10 },
					{ t = 0.14, arm = { 10, 14, 0, 0 }, left = { 90, -4, 0 }, lean = 4, twist = -12, st = 14 },
					{ t = 0.36, hold = true },
				},
			},
			{ -- 3 right hand sweeps across
				trail = { 0.08, 0.2 },
				keys = {
					HOLD,
					{ t = 0.07, arm = { 85, 40, 0, 0 }, left = { 10, 10, 0 }, lean = 0, twist = -14, st = 10 },
					{ t = 0.14, arm = { 90, -20, 0, 0 }, left = { -5, 12, 0 }, lean = 4, twist = 14, st = 14 },
					{ t = 0.36, hold = true },
				},
			},
			{ -- 4 both hands rise, then push a page storm forward
				trail = { 0.12, 0.28 },
				keys = {
					HOLD,
					{ t = 0.1, arm = { 150, 10, 0, 0 }, left = { 150, 10, 0 }, lean = -6, twist = 0, st = 10 },
					{ t = 0.2, arm = { 95, -5, 0, 0 }, left = { 95, -5, 0 }, lean = 8, twist = 0, st = 18 },
					{ t = 0.5, hold = true },
				},
			},
		},
		skill = { -- E page storm: right hand forward, pages pour out of the open tome
			keys = {
				HOLD,
				{ t = 0.18, arm = { 100, 0, 0, 0 }, left = { 60, 20, 0 }, lean = 2, twist = 6, st = 12 },
				{ t = 0.5, arm = { 96, -4, 0, 0 }, left = { 55, 22, 0 }, lean = 4, twist = 10, st = 14 },
				{ t = 0.85, arm = { 100, 2, 0, 0 }, left = { 60, 20, 0 }, lean = 3, twist = 4, st = 14 },
				{ t = 1.15, hold = true },
			},
		},
	},
}

-- Fists E rush: six blows (windup 0.12, then one every 0.7 / 6 s), alternating hands, then a two-palm push.
local rush = { HOLD }
for i = 0, 5 do
	local t = 0.12 + i * 0.7 / 6
	local right = i % 2 == 0
	local out = if right
		then { arm = { 95, -12, 0, 0 }, left = { 40, -10, 0 } }
		else { arm = { 40, -10, 0, 0 }, left = { 95, -12, 0 } }
	table.insert(rush, { t = t, arm = out.arm, left = out.left, lean = 8, twist = if right then 16 else -16, st = 18 })
	table.insert(rush, { t = t + 0.06, arm = { 55, -12, 0, 0 }, left = { 55, -12, 0 }, lean = 7, twist = 0, st = 18 })
end
table.insert(rush, { t = 0.78, arm = { 15, 18, 0, 0 }, left = { 15, 18, 0 }, lean = -2, twist = 0, st = 14 })
table.insert(rush, { t = 0.85, arm = { 95, -8, 0, 0 }, left = { 95, -8, 0 }, lean = 14, twist = 0, st = 28 })
table.insert(rush, { t = 0.97, arm = { 93, -8, 0, 0 }, left = { 93, -8, 0 }, lean = 13, twist = 0, st = 26 })
table.insert(rush, { t = 1.17, hold = true })
DESIGN.Fists.skill = { trail = { 0.1, 0.96 }, keys = rush }

return DESIGN
