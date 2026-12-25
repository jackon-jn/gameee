-- The poses of the Leviathan's Anchor that are not converted by motion.py: how it is carried, later draws, putting it away, and the
-- first draw, whose body follows a real clip key by key (Kimodo a19_03 and a7_03, pulling a heavy rope while leaning back).
-- `lune run scripts/style_solve LeviathansAnchor` turns them into src/shared/WeaponPacks/LeviathansAnchor/Clips.luau. The attacks, the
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
		-- low over the pool with the chain in both hands, one haul that does not free it, a second that does; the anchor flies
		-- up onto its hilt, its weight carries the arms back over the head, and it falls on the shoulder.
		-- Lean, twist and hand height are those of a19_03 (its two pulls); where the hilt points is aimed by hand at the chain.
		summon = {
			over = 1.5,
			rest = 0.4,
			step = 0,
			quiet = true,
			keys = {
				pose(
					0.14,
					{ 0.4, -0.55, -0.8 },
					{ 0, -0.3, -0.95 },
					{ 0, -0.95, 0.3 },
					{ 78, -30, 0 },
					22,
					12,
					{ st = 26, lift = -0.3 }
				),
				pose(
					0.36,
					{ 0.45, -0.15, -0.72 },
					{ 0, -0.22, -0.97 },
					{ 0, -0.97, 0.22 },
					{ 74, -30, 0 },
					-18,
					2,
					{ st = 30, lift = -0.25 }
				),
				pose(
					0.56,
					{ 0.4, -0.4, -0.85 },
					{ 0, -0.27, -0.96 },
					{ 0, -0.96, 0.27 },
					{ 80, -30, 0 },
					10,
					14,
					{ st = 28, lift = -0.28 }
				),
				pose(
					0.84,
					{ 0.45, 0.1, -0.65 },
					{ 0, 0.05, -1 },
					{ 0, -1, -0.05 },
					{ 80, -30, 0 },
					-26,
					-6,
					{ st = 34, lift = -0.3 }
				),
				pose(
					1.0,
					{ 0.25, 0.85, -0.3 },
					{ 0.05, 0.86, -0.5 },
					{ 0, -0.5, -0.86 },
					{ 140, -30, 0 },
					-10,
					-8,
					{ st = 22, lift = 0 }
				),
				pose(
					1.16,
					{ 0.25, 0.85, 0.1 },
					{ 0.15, 0.93, 0.33 },
					{ 0, 0.33, -0.93 },
					{ 145, -30, 0 },
					-15,
					-20,
					{ st = 26, lift = -0.12 }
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
