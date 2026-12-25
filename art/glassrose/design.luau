-- How the Glass Rose's daggers are held, called, drawn and put away: one style for scripts/style_solve.luau (`lune run
-- scripts/style_solve GlassRose`), fields as in scripts/style_design.luau. The attacks, the stance and the block are
-- real motion (clips.json). The left dagger follows the left arm.
local DOWN = { 0, -0.6, -0.8 } -- the way the cutting edge looks while the point is ahead
local BELT, PULLED = { 0.62, -0.72, 0.3 }, { 0.75, -0.55, 0.35 } -- the hand behind the hip, the blade as it leaves the back
local GUARD = { 0.7, -0.5, -0.5 }
local POINT = { 0.1, 0.35, -0.93 }

local function pose(t, hand, blade, edge, left, lean, twist, more)
	local key = { t = t, hand = hand, blade = blade, edge = edge, left = left, lean = lean, twist = twist }
	for name, value in more or {} do
		key[name] = value
	end
	return key
end

return {
	idle = { hand = GUARD, blade = POINT, edge = DOWN, left = { 10, 24, 0 }, st = 26, twist = -16, lean = 12 },
	ending = { hand = GUARD, blade = POINT, edge = DOWN, left = { 14, 28, 0 }, st = 30, twist = -20, lean = 14 },
	-- on the run the right point leads low and the left one trails behind the hip
	run = {
		hand = { 0.6, -0.76, 0.1 },
		blade = { 0.35, -0.12, -0.9 },
		edge = DOWN,
		left = { -30, 24, 0 },
		lean = 13,
	},
	swing = 9,
	moves = {
		-- the first time: the palms rise with the stems, both hands reach up to the two open roses, crush them and rip
		-- the daggers down and apart
		summon = {
			over = 1.5,
			rest = 0.5,
			step = 0,
			quiet = true,
			keys = {
				pose(0.12, { 0.6, -0.78, -0.2 }, { 0.3, 0.3, -0.9 }, DOWN, { 10, 30, 0 }, 14, 0, { st = 18 }),
				pose(0.5, { 0.92, -0.05, -0.4 }, { 0.3, 0.85, -0.42 }, DOWN, { 24, 82, 0 }, -4, 0, { st = 14 }),
				pose(0.72, { 0.55, 0.72, -0.42 }, { 0.1, 0.96, -0.2 }, DOWN, { 128, 34, 0 }, -9, 0, { st = 12 }),
				pose(0.88, { 0.5, 0.78, -0.36 }, { 0.1, 0.97, -0.15 }, DOWN, { 134, 30, 0 }, -11, 0, { st = 12 }),
				pose(1.04, { -0.2, -0.3, -0.93 }, { -0.5, 0.45, -0.7 }, DOWN, { 58, -26, 0 }, 20, 0, { st = 28 }),
				pose(1.14, { -0.2, -0.34, -0.92 }, { -0.5, 0.42, -0.72 }, DOWN, { 56, -28, 0 }, 22, 0, { st = 30 }),
				pose(1.26, { 0.93, -0.3, -0.1 }, { 0.75, 0.2, -0.62 }, DOWN, { 8, 76, 0 }, 6, -10, { st = 32 }),
				pose(1.5, GUARD, POINT, DOWN, { 14, 34, 0 }, 13, -16, { st = 28 }),
			},
		},
		-- later: both hands come together before the chest, where the glass closes, and part again
		draw = {
			over = 0.36,
			rest = 0.3,
			step = 0,
			quiet = true,
			keys = {
				pose(0.08, BELT, PULLED, DOWN, { -20, 30, 0 }, 8, 0, { st = 10 }),
				pose(0.2, { 0.1, -0.35, -0.93 }, { -0.3, 0.6, -0.74 }, DOWN, { 56, -14, 0 }, 16, 0, { st = 24 }),
				pose(0.36, { 0.85, -0.35, -0.4 }, { 0.4, 0.3, -0.86 }, DOWN, { 14, 48, 0 }, 11, -12, { st = 28 }),
			},
		},
		-- put away: a short turn of the wrists outward, then both go behind the hips onto the back
		away = {
			over = 0.6,
			rest = 0.3,
			step = 0,
			quiet = true,
			keys = {
				pose(0.18, { 0.8, -0.5, -0.35 }, { 0.7, 0.35, -0.6 }, DOWN, { 18, 52, 0 }, 2, 0, { st = 16 }),
				pose(0.4, BELT, PULLED, DOWN, { -18, 30, 0 }, 9, 0, { st = 10 }),
				pose(0.6, BELT, PULLED, DOWN, { -22, 28, 0 }, 9, 0, { st = 8 }),
			},
		},
	},
}
