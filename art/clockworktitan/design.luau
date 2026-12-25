-- How the Clockwork Titan is carried, drawn and put away: `lune run scripts/style_solve ClockworkTitan` turns it into
-- Shared.WeaponPacks.ClockworkTitan.Clips. Directions are in hip space: x right, y up, -z ahead.
-- The keys of the first draw were read from a real motion (docs/anims/clockworktitan.md), key by key.
local function pose(t, hand, blade, edge, left, lean, twist, more)
	local key = { t = t, hand = hand, blade = blade, edge = edge, left = left, lean = lean, twist = twist }
	for name, value in more or {} do
		key[name] = value
	end
	return key
end

local HAND, CARRY, EDGE = { 0.34, -0.2, -0.92 }, { 0.42, 0.72, 0.55 }, { 0.12, 0.56, -0.82 }
local SHOULDER, TALL, AHEAD = { 0.5, 0.82, -0.05 }, { 0.5, 0.866, 0 }, { 0, 0, -1 }

return {
	idle = { hand = HAND, blade = CARRY, edge = EDGE, left = { 34, 4, 0 }, st = 22, twist = -12, lean = 5 },
	run = { hand = HAND, blade = CARRY, edge = EDGE, left = { 12, 8, 0 }, lean = 11 },
	swing = 3,
	moves = {
		-- Upright before the body while the gears lock round it, over the shoulder, and down on the ground at 1.42 s.
		summon = {
			over = 1.5,
			rest = 0.4,
			step = 0,
			quiet = true,
			keys = {
				pose(
					0.15,
					{ 0.09, -0.75, -0.65 },
					{ -0.18, 0.98, 0.04 },
					{ -0.86, -0.18, 0.48 },
					{ 21, -70, 26 },
					-3,
					-3,
					{ st = -1, lift = 0.05, roll = 2 }
				),
				pose(
					0.25,
					{ 0.11, -0.74, -0.67 },
					{ -0.21, 0.97, 0.15 },
					{ -0.77, -0.26, 0.58 },
					{ 17, -69, 36 },
					-4,
					-1,
					{ st = -1, lift = 0.04, roll = -0 }
				),
				pose(
					0.34,
					{ 0.14, -0.69, -0.71 },
					{ -0.12, 0.96, 0.26 },
					{ -0.82, -0.24, 0.51 },
					{ 22, -67, 32 },
					-6,
					-4,
					{ st = -2, lift = 0.03, roll = -2 }
				),
				pose(
					0.44,
					{ 0.23, -0.65, -0.73 },
					{ -0.02, 0.93, 0.37 },
					{ -0.94, -0.14, 0.31 },
					{ 27, -67, 23 },
					-10,
					-11,
					{ st = -4, lift = 0.01, roll = -2 }
				),
				pose(
					0.54,
					{ 0.45, -0.64, -0.62 },
					{ -0.16, 0.93, 0.33 },
					{ -0.99, -0.16, -0.04 },
					{ 28, -69, 9 },
					-14,
					-19,
					{ st = -6, lift = -0.03, roll = -1 }
				),
				pose(
					0.63,
					{ 0.60, -0.42, -0.68 },
					{ -0.28, 0.94, 0.21 },
					{ -0.95, -0.24, -0.19 },
					{ 35, -63, 10 },
					-14,
					-19,
					{ st = -6, lift = -0.03, roll = 0 }
				),
				pose(
					0.73,
					{ 0.59, 0.08, -0.80 },
					{ -0.51, 0.84, 0.19 },
					{ -0.81, -0.39, -0.43 },
					{ 67, -32, 19 },
					-14,
					-14,
					{ st = -5, lift = 0.01, roll = 1 }
				),
				pose(
					0.83,
					{ 0.68, 0.61, -0.41 },
					{ -0.65, 0.74, 0.18 },
					{ -0.52, -0.26, -0.81 },
					{ 113, 18, 48 },
					-12,
					-10,
					{ st = -4, lift = 0.06, roll = 1 }
				),
				pose(
					0.92,
					{ 0.71, 0.68, -0.17 },
					{ -0.51, 0.86, 0.06 },
					{ -0.38, -0.16, -0.91 },
					{ 122, 43, 72 },
					-8,
					-4,
					{ st = -1, lift = 0.09, roll = 2 }
				),
				pose(
					1.02,
					{ 0.42, -0.41, -0.81 },
					{ -0.95, 0.30, 0.11 },
					{ -0.28, -0.95, 0.16 },
					{ 69, -7, -4 },
					2,
					2,
					{ st = 1, lift = 0.08, roll = 1 }
				),
				pose(
					1.11,
					{ 0.90, -0.42, -0.04 },
					{ -0.78, -0.34, -0.52 },
					{ -0.31, -0.51, 0.80 },
					{ 31, 47, 14 },
					12,
					-2,
					{ st = -0, lift = 0.04, roll = 1 }
				),
				pose(
					1.21,
					{ 0.89, 0.01, 0.46 },
					{ 0.16, -0.88, -0.44 },
					{ -0.57, -0.45, 0.69 },
					{ -50, 51, -25 },
					30,
					-7,
					{ st = -2, lift = -0.17, roll = -0 }
				),
				pose(
					1.31,
					{ 0.69, -0.12, 0.71 },
					{ 0.55, -0.65, -0.53 },
					{ -0.62, -0.74, 0.27 },
					{ -36, 32, -10 },
					44,
					-12,
					{ st = -2, lift = -0.54, roll = -5 }
				),
				pose(
					1.42,
					{ 0.56, -0.65, 0.52 },
					{ 0.22, -0.61, -0.76 },
					{ -0.93, -0.37, 0.03 },
					{ 15, 24, 3 },
					43,
					-9,
					{ st = -0, lift = -0.66, roll = -6 }
				),
				pose(
					1.50,
					{ 0.56, -0.65, 0.52 },
					{ 0.22, -0.61, -0.76 },
					{ -0.93, -0.37, 0.03 },
					{ 15, 24, 3 },
					43,
					-9,
					{ st = -0, lift = -0.66, roll = -6 }
				),
			},
		},
		-- Off the back in one heavy arc, caught low with a dip of the knees, then the shoulder.
		draw = {
			over = 0.4,
			rest = 0.3,
			step = 0,
			quiet = true,
			keys = {
				pose(0.1, SHOULDER, TALL, AHEAD, { 8, 18, 0 }, 4, 14),
				pose(
					0.25,
					{ 0.42, 0.3, -0.85 },
					{ 0.3, 0.88, -0.36 },
					{ 0.1, -0.4, -0.91 },
					{ 30, 24, 0 },
					13,
					-4,
					{ st = 26, lift = -0.18 }
				),
				pose(0.4, HAND, CARRY, EDGE, { 34, 6, 0 }, 7, -12, { st = 24, lift = -0.04 }),
			},
		},
		away = {
			over = 0.62,
			rest = 0.3,
			step = 0,
			quiet = true,
			keys = {
				pose(
					0.2,
					{ 0.46, 0.5, -0.73 },
					{ 0.26, 0.96, 0.08 },
					{ 0, 0.08, -1 },
					{ -8, 16, 0 },
					-3,
					-6,
					{ st = 16 }
				),
				pose(0.42, SHOULDER, TALL, AHEAD, { -6, 20, 0 }, 5, 8, { st = 14 }),
				pose(0.62, SHOULDER, TALL, AHEAD, { 0, 16, 0 }, 6, 10, { st = 12 }),
			},
		},
	},
}
