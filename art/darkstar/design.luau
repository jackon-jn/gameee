-- The poses of the Dark Star that no source clip has: how it is carried, the first draw, later draws, putting it away.
-- `lune run scripts/style_solve DarkStar` turns them into src/shared/WeaponPacks/DarkStar/Clips.luau. The attacks, the
-- stance and the block are real motion (clips.json). Directions are in hip space: x right, y up, -z forward.
local function pose(t, hand, blade, edge, left, lean, twist, more)
	local key = { t = t, hand = hand, blade = blade, edge = edge, left = left, lean = lean, twist = twist }
	for name, value in more or {} do
		key[name] = value
	end
	return key
end

local HAND = { 0.3, -0.1, -0.95 }
local CARRY = { 0.3, 0.62, 0.72 } -- over the right shoulder, as in the stance
local EDGE = { 0.1, 0.72, -0.68 }
local SHOULDER, TALL = { 0.5, 0.82, -0.05 }, { 0.55, 0.835, 0 } -- where the back holds it
local SKY, UP, FRONT = { 0.42, 0.8, -0.42 }, { 0.06, 0.99, -0.08 }, { 0, -0.08, -0.99 }

return {
	idle = { hand = HAND, blade = CARRY, edge = EDGE, left = { 30, 6, 0 }, st = 20, twist = -10, lean = 6 },
	run = { hand = HAND, blade = CARRY, edge = EDGE, left = { 10, 8, 0 }, lean = 11 },
	swing = 3,
	moves = {
		-- one arm holds the empty shaft to the sky while the head gathers round the hole; then its weight arrives, it
		-- drops to the ground in front, and both knees give way before it is heaved onto the shoulder
		summon = {
			over = 1.5,
			rest = 0.4,
			step = 0,
			quiet = true,
			keys = {
				pose(0.24, SKY, UP, FRONT, { 30, 44, 0 }, -8, -6, { st = 14, lift = 0.05 }),
				pose(
					0.86,
					{ 0.4, 0.88, -0.26 },
					{ 0.04, 1, 0.02 },
					{ 0, 0.02, -1 },
					{ 44, 62, 0 },
					-14,
					-12,
					{ st = 18, lift = 0.12 }
				),
				pose(
					1.08,
					{ 0.35, -0.42, -0.84 },
					{ 0.05, -0.28, -0.96 },
					{ 0, -0.96, 0.28 },
					{ 62, -2, 0 },
					30,
					4,
					{ st = 34, lift = -0.4 }
				),
				pose(
					1.2,
					{ 0.35, -0.4, -0.85 },
					{ 0.05, -0.24, -0.97 },
					{ 0, -0.97, 0.24 },
					{ 62, -2, 0 },
					27,
					4,
					{ st = 34, lift = -0.36 }
				),
				pose(1.5, HAND, CARRY, EDGE, { 30, 8, 0 }, 7, -10, { st = 24, lift = -0.1 }),
			},
		},
		draw = {
			over = 0.4,
			rest = 0.3,
			step = 0,
			quiet = true,
			keys = {
				pose(0.09, SHOULDER, TALL, { 0, 0, -1 }, { 10, 16, 0 }, 5, 10),
				pose(
					0.24,
					{ 0.5, 0.45, -0.74 },
					{ 0.2, 0.94, -0.26 },
					{ 0, -0.26, -0.96 },
					{ 20, 30, 0 },
					10,
					-4,
					{ st = 24, lift = -0.12 }
				),
				pose(0.4, HAND, CARRY, EDGE, { 30, 10, 0 }, 9, -12, { st = 24 }),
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
					{ 0.5, 0.55, -0.66 },
					{ 0.2, 0.97, 0.1 },
					{ 0, 0.1, -0.99 },
					{ -6, 18, 0 },
					-2,
					-8,
					{ st = 14 }
				),
				pose(0.4, SHOULDER, TALL, { 0, 0, -1 }, { -4, 20, 0 }, 4, 6, { st = 14 }),
				pose(0.62, SHOULDER, TALL, { 0, 0, -1 }, { 0, 16, 0 }, 6, 8, { st = 12 }),
			},
		},
	},
}
