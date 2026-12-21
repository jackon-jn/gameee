--!nocheck
-- Weapon key targets (specs: docs/anims/<weapon>.md). Hip space: x right, y up, -z forward, studs from the Torso
-- centre; the right shoulder pivot is at (1, 0.5, 0) and the hand reaches about 1.6 studs from it. `hand` is the
-- right grip point, `blade` the direction the blade or shaft points from it, `left` the left arm {pitch, out, roll},
-- `arm` sets the right arm angles directly instead of solving. Run `lune run scripts/weapon_solve` after a change.
local HOLD = { t = 0, hold = true }

return {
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
					{ t = 0.07, hand = { 1.8, 1.5, -0.2 }, blade = { 0.35, 0.55, 0.75 }, lean = -4, twist = -22, st = 12, left = { 45, 12, 0 } },
					{ t = 0.11, hand = { 0.95, 0.5, -1.6 }, blade = { -0.55, -0.25, -0.8 }, lean = 8, twist = 10, st = 22, left = { -20, 28, 0 } },
					{ t = 0.19, hand = { 0.3, -0.5, -1.25 }, blade = { -0.75, -0.6, -0.25 }, lean = 11, twist = 26, st = 24, left = { -38, 34, 0 } },
					{ t = 0.3, hand = { 0.9, -0.8, -0.9 }, blade = { -0.3, -0.6, -0.7 }, lean = 6, twist = 14, st = 18, left = { -15, 20, 0 } },
					{ t = 0.46, hold = true },
				},
			},
			{ -- 2 rising, low left to high right
				trail = { 0.07, 0.21 },
				keys = {
					HOLD,
					{ t = 0.07, hand = { 0.35, -0.6, -1.05 }, blade = { -0.6, -0.7, -0.35 }, lean = 9, twist = 24, st = 18, left = { -30, 30, 0 } },
					{ t = 0.12, hand = { 1.2, 0.3, -1.6 }, blade = { 0.4, 0.55, -0.75 }, lean = 4, twist = -5, st = 22, left = { 25, 20, 0 } },
					{ t = 0.2, hand = { 1.85, 1.4, -0.6 }, blade = { 0.55, 0.75, 0.35 }, lean = -3, twist = -22, st = 20, left = { 42, 24, 0 } },
					{ t = 0.32, hand = { 1.7, 0.2, -0.9 }, blade = { 0.3, 0.3, -0.9 }, lean = 0, twist = -10, st = 14, left = { 15, 15, 0 } },
					{ t = 0.5, hold = true },
				},
			},
			{ -- 3 flat sweep right to left at chest height
				trail = { 0.05, 0.17 },
				keys = {
					HOLD,
					{ t = 0.05, hand = { 1.9, 0.35, -0.4 }, blade = { 0.95, 0.1, 0.3 }, lean = 2, twist = -35, st = 14, left = { 50, 26, 0 } },
					{ t = 0.09, hand = { 1.0, 0.45, -1.6 }, blade = { 0.1, 0.0, -1 }, lean = 7, twist = 0, st = 22, left = { -8, 34, 0 } },
					{ t = 0.16, hand = { 0.25, 0.4, -1.3 }, blade = { -0.95, 0.05, -0.3 }, lean = 9, twist = 34, st = 24, left = { -42, 40, 0 } },
					{ t = 0.26, hand = { 0.6, -0.4, -1.05 }, blade = { -0.6, -0.4, -0.7 }, lean = 6, twist = 20, st = 18, left = { -20, 25, 0 } },
					{ t = 0.37, hold = true },
				},
			},
			{ -- 4 thrust
				trail = { 0.11, 0.21 },
				keys = {
					HOLD,
					{ t = 0.09, hand = { 1.5, 0.25, 0.6 }, blade = { 0.05, 0.05, -1 }, lean = -2, twist = -30, st = 18, left = { 60, 10, -20 } },
					{ t = 0.16, hand = { 0.9, 0.4, -1.95 }, blade = { -0.05, 0.0, -1 }, lean = 14, twist = 18, st = 30, left = { -35, 25, 0 } },
					{ t = 0.27, hand = { 0.95, 0.35, -1.85 }, blade = { 0, 0.02, -1 }, lean = 13, twist = 16, st = 30, left = { -35, 25, 0 } },
					{ t = 0.45, hold = true },
				},
			},
			{ -- 5 finisher: overhead cleave from behind the head
				trail = { 0.19, 0.34 },
				keys = {
					HOLD,
					{ t = 0.12, hand = { 1.3, 1.9, 0.3 }, blade = { 0.05, 0.4, 0.9 }, lean = -10, twist = -10, st = 16, left = { 160, 5, 0 } },
					{ t = 0.2, hand = { 1.1, 2.0, -0.6 }, blade = { 0, 0.95, -0.3 }, lean = -6, twist = 0, st = 20, left = { 168, 2, 0 } },
					{ t = 0.27, hand = { 0.9, 0.2, -1.8 }, blade = { -0.05, -0.35, -0.95 }, lean = 22, twist = 5, st = 34, left = { 80, -8, 0 } },
					{ t = 0.36, hand = { 0.9, -0.6, -1.4 }, blade = { 0, -0.85, -0.5 }, lean = 24, twist = 5, st = 34, left = { 40, 10, 0 } },
					{ t = 0.46, hand = { 0.95, -0.6, -1.35 }, blade = { 0, -0.85, -0.5 }, lean = 20, twist = 4, st = 30, left = { 30, 12, 0 } },
					{ t = 0.62, hold = true },
				},
			},
		},
		skill = { -- E dash-slash: draw back low, dash, wide slash on arrival
			trail = { 0.28, 0.46 },
			keys = {
				HOLD,
				{ t = 0.15, hand = { 1.3, -0.4, 0.9 }, blade = { 0.3, -0.4, 0.85 }, lean = 12, twist = -35, st = 26, left = { 45, 10, 0 } },
				{ t = 0.2, hand = { 1.3, -0.35, 0.9 }, blade = { 0.3, -0.4, 0.85 }, lean = 18, twist = -35, st = 28, left = { 40, 12, 0 } },
				{ t = 0.32, hand = { 1.9, 0.3, -0.3 }, blade = { 0.95, 0.05, 0.2 }, lean = 14, twist = -30, st = 26, left = { 50, 20, 0 } },
				{ t = 0.4, hand = { 0.3, 0.35, -1.3 }, blade = { -0.95, 0, -0.25 }, lean = 10, twist = 35, st = 30, left = { -40, 40, 0 } },
				{ t = 0.52, hand = { 0.5, -0.5, -1.05 }, blade = { -0.7, -0.5, -0.5 }, lean = 8, twist = 24, st = 24, left = { -20, 24, 0 } },
				{ t = 0.7, hold = true },
			},
		},
	},
}
