-- The poses of the Magma Heart that no source clip has: how it is held, the first draw, later draws, putting it away.
-- `lune run scripts/style_solve MagmaHeart` turns them into src/shared/WeaponPacks/MagmaHeart/Clips.luau. The attacks,
-- the stance and the block are real motion (clips.json). Directions are in hip space: x right, y up, -z forward.
local function pose(t, hand, blade, edge, left, lean, twist, more)
	local key = { t = t, hand = hand, blade = blade, edge = edge, left = left, lean = lean, twist = twist }
	for name, value in more or {} do
		key[name] = value
	end
	return key
end

local CARRY = { 0.36, 0.8, -0.48 } -- upright before the right shoulder, the head in sight of both cameras
local EDGE = { 0.85, -0.5, -0.2 } -- to the side: from behind one sees the wide face and its veins
local SHOULDER, TALL = { 0.5, 0.82, -0.05 }, { 0.55, 0.835, 0 } -- where the back holds it

return {
	idle = {
		hand = { 0.12, -0.12, -1 },
		blade = CARRY,
		edge = EDGE,
		left = { 12, 16, 0 },
		st = 16,
		twist = -8,
		lean = 5,
	},
	run = { hand = { 0.12, -0.12, -1 }, blade = CARRY, edge = EDGE, left = { 0, 10, 0 }, lean = 10 },
	swing = 3,
	moves = {
		-- both arms go down to the ground, tear the lump of rock out of it, and heave it onto the shoulder
		summon = {
			over = 1.5,
			rest = 0.4,
			step = 0,
			quiet = true,
			keys = {
				pose(
					0.26,
					{ 0.35, -0.75, -0.6 },
					{ 0.1, -0.5, -0.86 },
					{ 0, -0.86, 0.5 },
					{ 74, -14, 0 },
					34,
					0,
					{ st = 30, lift = -0.35 }
				),
				pose(
					0.62,
					{ 0.35, -0.72, -0.62 },
					{ 0.1, -0.42, -0.9 },
					{ 0, -0.9, 0.42 },
					{ 78, -14, 0 },
					38,
					8,
					{ st = 34, lift = -0.42 }
				),
				pose(
					0.88,
					{ 0.4, 0.35, -0.85 },
					{ 0, 0.94, -0.34 },
					{ 0, -0.34, -0.94 },
					{ 106, -12, 0 },
					-8,
					-6,
					{ st = 34, lift = 0 }
				),
				pose(
					1.1,
					{ 0.4, 0.62, -0.68 },
					{ 0, 1, -0.05 },
					{ 0, -0.05, -1 },
					{ 112, -8, 0 },
					-14,
					-14,
					{ st = 34, lift = 0.1 }
				),
				pose(1.5, { 0.12, -0.12, -1 }, CARRY, EDGE, { 12, 16, 0 }, 6, -8, { st = 24, lift = -0.1 }),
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
					0.23,
					{ 0.45, 0.6, -0.65 },
					{ 0.1, 0.96, 0.25 },
					{ 0, 0.25, -0.96 },
					{ -10, 24, 0 },
					-4,
					-6,
					{ st = 18 }
				),
				pose(0.4, { 0.12, -0.12, -1 }, CARRY, EDGE, { 12, 18, 0 }, 9, -10, { st = 22 }),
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
					{ 0.45, 0.6, -0.65 },
					{ 0.1, 0.96, 0.25 },
					{ 0, 0.25, -0.96 },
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
