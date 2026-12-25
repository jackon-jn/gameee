-- The poses of the Void Gate that no source clip has: how it is held, the first draw, later draws, putting it away.
-- `lune run scripts/style_solve VoidGate` turns them into src/shared/WeaponPacks/VoidGate/Clips.luau. The attacks, the
-- stance and the block are real motion (clips.json). Directions are in hip space: x right, y up, -z forward.
local function pose(t, hand, blade, edge, left, lean, twist, more)
	local key = { t = t, hand = hand, blade = blade, edge = edge, left = left, lean = lean, twist = twist }
	for name, value in more or {} do
		key[name] = value
	end
	return key
end

-- the stance's own hold: the haft on the right shoulder, the head behind it, the crescent hanging out to the right
local HAND, CARRY, EDGE = { 0.06, -0.19, -0.98 }, { 0.43, 0.56, 0.71 }, { 0.8, 0.12, -0.58 }
local HAFT = { 50, -30, 0 } -- the left hand reaches across the body to the haft
-- where the back holds it: the hand behind the right shoulder, the haft across the back
local BEHIND, SLUNG, ACROSS = { 0.15, 0.72, 0.68 }, { 0.545, 0.839, 0 }, { -0.839, 0.545, 0 }
-- the scythe pulled up and out of a door at the shoulder
local PULLED = pose(
	0.2,
	{ 0.62, 0.66, -0.42 },
	{ 0.42, 0.88, 0.22 },
	{ 0.55, -0.05, -0.83 },
	{ -10, 24, 0 },
	-8,
	-14,
	{ st = 20 }
)

local function at(t, key)
	local copy = table.clone(key)
	copy.t = t
	return copy
end

return {
	idle = { hand = HAND, blade = CARRY, edge = EDGE, left = HAFT, st = 22, twist = -30, lean = 4 },
	run = { hand = HAND, blade = CARRY, edge = EDGE, left = { 20, 4, 0 }, twist = -12, lean = 10 },
	swing = 3,
	moves = {
		-- the free hand draws a seam in the air at the side, both arms open while the scythe flies from door to door,
		-- the right hand goes up, is pulled down by the weight it catches, and lays it on the shoulder
		summon = {
			over = 1.5,
			rest = 0.4,
			step = 0,
			quiet = true,
			keys = {
				pose(
					0.2,
					{ 0.75, -0.3, -0.6 },
					{ 0.1, 0.99, -0.1 },
					{ 0.7, 0, -0.7 },
					{ 70, 20, 0 },
					8,
					18,
					{ st = 20 }
				),
				pose(
					0.5,
					{ 0.9, 0.05, -0.4 },
					{ 0.1, 0.99, -0.1 },
					{ 0.7, 0, -0.7 },
					{ 40, 60, 0 },
					4,
					-24,
					{ st = 28 }
				),
				pose(
					0.88,
					{ 0.55, 0.75, -0.38 },
					{ 0.15, 0.98, -0.1 },
					{ 0.7, -0.1, -0.7 },
					{ 14, 46, 0 },
					-10,
					-20,
					{ st = 30, lift = 0.1 }
				),
				pose(
					1.12,
					{ 0.5, 0.1, -0.86 },
					{ 0.3, 0.93, 0.2 },
					{ 0.75, 0, -0.66 },
					{ 34, 6, 0 },
					14,
					-22,
					{ st = 34, lift = -0.35 }
				),
				pose(1.5, HAND, CARRY, EDGE, HAFT, 5, -32, { st = 24, lift = -0.05 }),
			},
		},
		draw = {
			over = 0.4,
			rest = 0.3,
			step = 0,
			quiet = true,
			keys = {
				pose(0.07, BEHIND, SLUNG, ACROSS, { 14, 16, 0 }, 14, 6),
				PULLED,
				pose(0.4, HAND, CARRY, EDGE, HAFT, 8, -30, { st = 24 }),
			},
		},
		away = {
			over = 0.62,
			rest = 0.3,
			step = 0,
			quiet = true,
			keys = {
				at(0.22, PULLED),
				pose(0.46, BEHIND, SLUNG, ACROSS, { 10, 18, 0 }, 16, 6, { st = 14 }),
				pose(0.62, BEHIND, SLUNG, ACROSS, { 0, 16, 0 }, 10, 6, { st = 12 }),
			},
		},
	},
}
