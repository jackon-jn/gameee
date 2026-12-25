-- The poses of the Golden Repair that no source clip has: how it is held, the first draw, later draws, putting it away.
-- `lune run scripts/style_solve GoldenRepair` turns them into src/shared/WeaponPacks/GoldenRepair/Clips.luau. The
-- attacks, the stance and the block are real motion (clips.json). Directions are in hip space: x right, y up, -z forward.
local function pose(t, hand, blade, edge, left, lean, twist, more)
	local key = { t = t, hand = hand, blade = blade, edge = edge, left = left, lean = lean, twist = twist }
	for name, value in more or {} do
		key[name] = value
	end
	return key
end

local HAND = { 0.23, -0.42, -0.9 } -- before the right side of the chest
local CARRY = { 0.1, 0.84, 0.53 } -- over the right shoulder, the head above and behind it
local EDGE = { 0.99, -0.12, 0 } -- to the side: from behind one sees the painted face
-- where the back holds it: the hand behind the right shoulder, the haft across the back
local BEHIND, SLUNG, ACROSS = { 0.15, 0.72, 0.68 }, { 0.545, 0.839, 0 }, { -0.839, 0.545, 0 }
-- half way between the back and the hand
local OVER, RISEN, TURNED = { 0.5, 0.75, -0.45 }, { 0.35, 0.93, 0.1 }, { -0.1, 0.14, -0.98 }

return {
	idle = { hand = HAND, blade = CARRY, edge = EDGE, left = { 12, 16, 0 }, st = 16, twist = -8, lean = 5 },
	run = { hand = HAND, blade = CARRY, edge = EDGE, left = { 0, 10, 0 }, lean = 10 },
	swing = 3,
	moves = {
		-- the axe is lifted, thrown down and breaks on the ground; the broken haft rises, held up while gold mends the
		-- head, and the whole axe goes to the shoulder
		summon = {
			over = 1.5,
			rest = 0.4,
			step = 0,
			quiet = true,
			keys = {
				pose(
					0.16,
					{ 0.4, 0.62, -0.68 },
					{ 0, 0.98, 0.2 },
					{ 0, 0.2, -0.98 },
					{ 112, -8, 0 },
					-12,
					-10,
					{ st = 26 }
				),
				pose(
					0.34,
					{ 0.35, -0.75, -0.6 },
					{ 0.1, -0.5, -0.86 },
					{ 0, -0.86, 0.5 },
					{ 74, -14, 0 },
					34,
					0,
					{ st = 32, lift = -0.35 }
				),
				pose(
					0.56,
					{ 0.35, -0.72, -0.62 },
					{ 0.1, -0.42, -0.9 },
					{ 0, -0.9, 0.42 },
					{ 78, -14, 0 },
					36,
					4,
					{ st = 34, lift = -0.4 }
				),
				pose(
					0.92,
					{ 0.4, 0.05, -0.9 },
					{ 0.12, 0.98, -0.14 },
					{ 0.9, -0.1, -0.42 },
					{ 84, -14, 0 },
					-4,
					-8,
					{ st = 28 }
				),
				pose(
					1.26,
					{ 0.4, 0.16, -0.88 },
					{ 0.14, 0.99, -0.06 },
					{ 0.96, -0.13, -0.25 },
					{ 88, -14, 0 },
					-7,
					-10,
					{ st = 28 }
				),
				pose(1.5, HAND, CARRY, EDGE, { 12, 16, 0 }, 6, -8, { st = 24, lift = -0.1 }),
			},
		},
		draw = {
			over = 0.4,
			rest = 0.3,
			step = 0,
			quiet = true,
			keys = {
				pose(0.07, BEHIND, SLUNG, ACROSS, { 14, 16, 0 }, 14, 6),
				pose(0.2, OVER, RISEN, TURNED, { -14, 24, 0 }, -10, -8, { st = 20 }),
				pose(0.4, HAND, CARRY, EDGE, { 12, 18, 0 }, 9, -10, { st = 22 }),
			},
		},
		away = {
			over = 0.62,
			rest = 0.3,
			step = 0,
			quiet = true,
			keys = {
				pose(0.22, OVER, RISEN, TURNED, { -12, 22, 0 }, -8, -8, { st = 16 }),
				pose(0.46, BEHIND, SLUNG, ACROSS, { 10, 18, 0 }, 16, 6, { st = 14 }),
				pose(0.62, BEHIND, SLUNG, ACROSS, { 0, 16, 0 }, 10, 6, { st = 12 }),
			},
		},
	},
}
