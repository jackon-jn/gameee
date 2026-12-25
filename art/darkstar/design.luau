-- The poses of the Dark Star that are not converted by motion.py: how it is carried, later draws, putting it away, and the
-- first draw, whose body follows a real clip key by key (Kimodo k11_04, a sledgehammer heaved overhead and down).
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

return {
	idle = { hand = HAND, blade = CARRY, edge = EDGE, left = { 30, 6, 0 }, st = 20, twist = -10, lean = 6 },
	run = { hand = HAND, blade = CARRY, edge = EDGE, left = { 10, 8, 0 }, lean = 11 },
	swing = 3,
	moves = {
		-- crouch, heave it overhead while the head is built round the hole, smash it to the ground, heave it on the shoulder.
		-- Hand, back, hips and height are those of k11_04; where the hammer points is aimed by hand.
		summon = {
			over = 1.5,
			rest = 0.4,
			step = 0,
			quiet = true,
			keys = {
				pose(
					0.14,
					{ 0.79, -0.61, -0.11 },
					{ 0.6, 0.57, -0.56 },
					{ -0.41, -0.38, -0.83 },
					{ 62, -30, 0 },
					24,
					-50,
					{ st = 26, lift = -0.2 }
				),
				pose(
					0.42,
					{ 0.36, 0.87, 0.32 },
					{ 0.1, 0.97, 0.2 },
					{ 0, 0.2, -0.98 },
					{ 137, -30, 0 },
					0,
					-38,
					{ st = 16, lift = 0.05 }
				),
				pose(
					0.82,
					{ 0.05, 0.91, -0.41 },
					{ 0.05, 0.99, 0.1 },
					{ 0, 0.1, -0.99 },
					{ 147, -30, 0 },
					-8,
					-24,
					{ st = 16, lift = 0.08 }
				),
				pose(
					0.95,
					{ 0.1, 0.4, -0.9 },
					{ 0.05, 0.55, -0.83 },
					{ 0, -0.83, -0.55 },
					{ 111, -30, 0 },
					15,
					-13,
					{ st = 26, lift = -0.05 }
				),
				pose(
					1.07,
					{ 0.2, -0.6, -0.78 },
					{ 0.05, -0.28, -0.96 },
					{ 0, -0.96, 0.28 },
					{ 84, -30, 0 },
					36,
					-12,
					{ st = 34, lift = -0.42 }
				),
				pose(
					1.2,
					{ 0.2, -0.56, -0.8 },
					{ 0.05, -0.23, -0.97 },
					{ 0, -0.97, 0.23 },
					{ 86, -30, 0 },
					32,
					-12,
					{ st = 34, lift = -0.37 }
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
