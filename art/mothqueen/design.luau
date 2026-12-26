-- How the Moth Queen's daggers are held, called, drawn and put away: one style for scripts/style_solve.luau (`lune run
-- scripts/style_solve MothQueen`), fields as in scripts/style_design.luau. The attacks, the stance and the block are
-- real motion (clips.json). The left dagger follows the left arm.
local DOWN = { 0, -0.6, -0.8 } -- the way the cutting edge looks while the point is ahead
local BELT, PULLED = { 0.62, -0.72, 0.3 }, { 0.75, -0.55, 0.35 } -- the hand behind the hip, the blade as it leaves the back
local LOW = { 0.42, -0.72, -0.55 }
local POINT = { 0.25, 0.35, -0.9 }

local function pose(t, hand, blade, edge, left, lean, twist, more)
	local key = { t = t, hand = hand, blade = blade, edge = edge, left = left, lean = lean, twist = twist }
	for name, value in more or {} do
		key[name] = value
	end
	return key
end

return {
	idle = { hand = LOW, blade = POINT, edge = DOWN, left = { 34, 20, 0 }, st = 22, twist = -14, lean = 8 },
	ending = {
		hand = { 0.45, -0.6, -0.65 },
		blade = POINT,
		edge = DOWN,
		left = { 30, 26, 0 },
		st = 28,
		twist = -20,
		lean = 12,
	},
	-- on the run both points trail low behind the hips, like folded wings
	run = {
		hand = { 0.72, -0.66, 0.22 },
		blade = { 0.62, -0.2, 0.76 },
		edge = { 0.5, -0.8, 0.1 },
		left = { -24, 34, 0 },
		lean = 10,
	},
	swing = 9,
	moves = {
		-- the first time: both hands held out open and low, the moths rise and settle in them, the arms cross as the
		-- blades form, and then open wide with the wings
		summon = {
			over = 1.5,
			rest = 0.5,
			step = 0,
			quiet = true,
			keys = {
				pose(0.22, { 0.4, -0.35, -0.85 }, { 0.2, 0.6, -0.78 }, DOWN, { 62, 12, 0 }, 6, 0, { st = 14 }),
				pose(
					0.55,
					{ 0.4, -0.12, -0.92 },
					{ 0.15, 0.75, -0.65 },
					DOWN,
					{ 78, 12, 0 },
					2,
					0,
					{ st = 16, lift = 0.15 }
				),
				pose(
					0.9,
					{ -0.1, 0.05, -1 },
					{ -0.35, 0.9, -0.25 },
					{ 0, 0.2, -1 },
					{ 86, -26, 0 },
					14,
					0,
					{ st = 22 }
				),
				pose(
					1.04,
					{ -0.1, 0.05, -1 },
					{ -0.35, 0.9, -0.25 },
					{ 0, 0.2, -1 },
					{ 86, -26, 0 },
					16,
					0,
					{ st = 24 }
				),
				pose(
					1.2,
					{ 0.95, 0.22, -0.2 },
					{ 0.8, 0.6, -0.1 },
					{ 0, 0, -1 },
					{ 14, 100, 0 },
					-12,
					0,
					{ st = 26, lift = 0.35 }
				),
				pose(
					1.36,
					{ 0.92, 0.12, -0.3 },
					{ 0.8, 0.58, -0.2 },
					{ 0, 0, -1 },
					{ 16, 92, 0 },
					-9,
					0,
					{ st = 26, lift = 0.2 }
				),
				pose(1.5, { 0.7, -0.45, -0.55 }, { 0.5, 0.4, -0.75 }, DOWN, { 34, 44, 0 }, 4, -8, { st = 24 }),
			},
		},
		-- later: both hands go behind the hips and rip the daggers out to the sides
		draw = {
			over = 0.34,
			rest = 0.3,
			step = 0,
			quiet = true,
			keys = {
				pose(0.08, BELT, PULLED, DOWN, { -22, 30, 0 }, 12, 0, { st = 8 }),
				pose(0.2, { 0.92, -0.2, -0.3 }, { 0.85, 0.1, -0.5 }, DOWN, { 22, 76, 0 }, 4, 0, { st = 20 }),
				pose(0.34, { 0.55, -0.62, -0.55 }, { 0.35, 0.35, -0.85 }, DOWN, { 34, 30, 0 }, 10, -10, { st = 24 }),
			},
		},
		-- put away: a small flourish outward, then both go behind the hips onto the back
		away = {
			over = 0.62,
			rest = 0.3,
			step = 0,
			quiet = true,
			keys = {
				pose(0.2, { 0.85, -0.35, -0.4 }, { 0.75, 0.3, -0.55 }, DOWN, { 24, 60, 0 }, 0, 0, { st = 14 }),
				pose(0.4, BELT, PULLED, DOWN, { -18, 30, 0 }, 8, 0, { st = 10 }),
				pose(0.62, BELT, PULLED, DOWN, { -22, 28, 0 }, 9, 0, { st = 8 }),
			},
		},
	},
}
