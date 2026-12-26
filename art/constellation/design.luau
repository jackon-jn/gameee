-- The poses of Constellation that are not converted by motion.py: how it is carried, later draws, putting it away, and
-- the first draw, whose body follows a real clip key by key (Kimodo t37_02, a spear lifted to the sky and lowered).
-- `lune run scripts/style_solve Constellation` turns them into src/shared/WeaponPacks/Constellation/Clips.luau. The
-- attacks, the stance and the block are real motion (clips.json). Directions are in hip space: x right, y up, -z forward.
local function pose(t, hand, blade, edge, left, lean, twist, more)
	local key = { t = t, hand = hand, blade = blade, edge = edge, left = left, lean = lean, twist = twist }
	for name, value in more or {} do
		key[name] = value
	end
	return key
end

local HAND, LEVEL, EDGE = { 0.6, -0.77, -0.22 }, { -0.12, 0.2, -0.97 }, { -0.7, -0.7, -0.06 } -- as in the stance
local SHOULDER, TALL = { 0.5, 0.82, -0.05 }, { 0.55, 0.835, 0 } -- where the back holds it

return {
	idle = { hand = HAND, blade = LEVEL, edge = EDGE, left = { 51, -30, 0 }, st = 27, twist = -16 },
	run = { hand = { 0.6, -0.76, 0.2 }, blade = { -0.1, 0.1, -0.99 }, edge = EDGE, left = { 0, 10, 0 }, lean = 9 },
	swing = 6,
	moves = {
		-- the spear comes up from the side until it points at the sky, waits there while the stars answer, and is lowered
		-- into the guard. Hand, back, legs and height are those of t37_02; where the spear points is aimed by hand.
		summon = {
			over = 1.5,
			rest = 0.4,
			step = 0,
			quiet = true,
			keys = {
				pose(
					0.16,
					{ 0.58, -0.8, 0.14 },
					{ 0.3, 0.35, -0.89 },
					EDGE,
					{ 80, -25, 0 },
					8,
					-18,
					{ st = 20, lift = -0.06 }
				),
				pose(
					0.42,
					{ 0.62, -0.3, -0.72 },
					{ 0.2, 0.86, -0.47 },
					{ -0.7, -0.3, -0.6 },
					{ 86, -36, 0 },
					5,
					8,
					{ st = 24, lift = 0.05 }
				),
				pose(
					0.66,
					{ 0.2, 0.6, -0.78 },
					{ 0.08, 0.99, -0.12 },
					{ -0.6, 0, -0.8 },
					{ 80, -38, 0 },
					-2,
					17,
					{ st = 16, lift = 0.07 }
				),
				pose(
					0.98,
					{ 0.16, 0.78, -0.6 },
					{ 0.05, 0.99, -0.05 },
					{ -0.6, 0, -0.8 },
					{ 78, -24, 0 },
					-5,
					12,
					{ st = 14, lift = 0.08 }
				),
				pose(
					1.2,
					{ 0.62, 0.03, -0.78 },
					{ 0.02, 0.62, -0.78 },
					{ -0.7, -0.5, -0.5 },
					{ 92, -20, 0 },
					12,
					-4,
					{ st = 22, lift = -0.09 }
				),
				pose(1.5, HAND, LEVEL, EDGE, { 60, -28, 0 }, 3, -15, { st = 27, lift = -0.06 }),
			},
		},
		draw = {
			over = 0.4,
			rest = 0.3,
			step = 0,
			quiet = true,
			keys = {
				pose(0.09, SHOULDER, TALL, { 0, 0, -1 }, { 14, 10, 0 }, 5, 10),
				pose(
					0.24,
					{ 0.62, 0.3, -0.72 },
					{ 0.1, 0.72, -0.69 },
					{ -0.5, -0.5, -0.7 },
					{ 36, -8, 0 },
					9,
					-4,
					{ st = 24, lift = -0.1 }
				),
				pose(0.4, HAND, LEVEL, EDGE, { 51, -26, 0 }, 3, -16, { st = 27 }),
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
					{ 0.6, 0.35, -0.7 },
					{ 0.15, 0.95, -0.2 },
					{ -0.3, -0.2, -0.93 },
					{ 10, 6, 0 },
					-2,
					-8,
					{ st = 16 }
				),
				pose(0.4, SHOULDER, TALL, { 0, 0, -1 }, { -4, 20, 0 }, 4, 6, { st = 14 }),
				pose(0.62, SHOULDER, TALL, { 0, 0, -1 }, { 0, 16, 0 }, 6, 8, { st = 12 }),
			},
		},
	},
}
