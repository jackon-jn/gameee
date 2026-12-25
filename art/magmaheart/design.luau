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
-- where the back holds it: the hand behind the right shoulder, the haft across the back
local BEHIND, SLUNG, ACROSS = { 0.15, 0.72, 0.68 }, { 0.545, 0.839, 0 }, { -0.839, 0.545, 0 }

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
				pose(0.07, BEHIND, SLUNG, ACROSS, { 14, 16, 0 }, 14, 6),
				pose(
					0.2,
					{ 0.5, 0.75, -0.45 },
					{ 0.35, 0.93, 0.1 },
					{ -0.1, 0.14, -0.98 },
					{ -14, 24, 0 },
					-10,
					-8,
					{ st = 20 }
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
					0.22,
					{ 0.5, 0.75, -0.45 },
					{ 0.35, 0.93, 0.1 },
					{ -0.1, 0.14, -0.98 },
					{ -12, 22, 0 },
					-8,
					-8,
					{ st = 16 }
				),
				pose(0.46, BEHIND, SLUNG, ACROSS, { 10, 18, 0 }, 16, 6, { st = 14 }),
				pose(0.62, BEHIND, SLUNG, ACROSS, { 0, 16, 0 }, 10, 6, { st = 12 }),
			},
		},
	},
}
