-- How Heaven's Harp is held, called, drawn and put away: one style for scripts/style_solve.luau (`lune run
-- scripts/style_solve HeavensHarp`), fields as in scripts/style_design.luau. The attacks, the stance and the block are
-- real motion (clips.json). The bow is in the left hand; the right one wears only the plectrum, so `hand` is the hand
-- that plucks.
local EDGE = { 0, -0.6, -0.8 }
local POINT = { 0, 0.3, -0.95 } -- the plectrum goes on where the arm ends

local function pose(t, hand, left, lean, twist, more)
	local key = { t = t, hand = hand, blade = POINT, edge = EDGE, left = left, lean = lean, twist = twist }
	for name, value in more or {} do
		key[name] = value
	end
	return key
end

return {
	idle = {
		hand = { 0.42, -0.8, -0.35 },
		blade = POINT,
		edge = EDGE,
		left = { 38, 14, 0 },
		st = 20,
		twist = -16,
		lean = 5,
	},
	ending = {
		hand = { 0.5, -0.7, -0.4 },
		blade = POINT,
		edge = EDGE,
		left = { 42, 16, 0 },
		st = 26,
		twist = -20,
		lean = 8,
	},
	-- on the run the bow trails low at the left hip and the free hand swings back
	run = { hand = { 0.6, -0.72, 0.3 }, blade = { 0.2, -0.2, -0.95 }, edge = EDGE, left = { 16, 30, 0 }, lean = 10 },
	swing = 12,
	moves = {
		-- the first time: the left hand rises to an empty place, the right one plucks a string that is not there yet, once,
		-- twice, and strokes down over all of them as the harp stands whole; then the bow swings down to its side
		summon = {
			over = 1.5,
			rest = 0.5,
			step = 0,
			quiet = true,
			keys = {
				pose(0.2, { 0.35, -0.3, -0.88 }, { 74, 6, 0 }, 4, -12, { st = 12 }),
				pose(0.34, { 0.75, 0.05, 0.2 }, { 88, 8, 0 }, -2, -26, { st = 18 }),
				pose(0.52, { 0.1, 0.1, -1 }, { 92, 8, 0 }, 2, -16, { st = 18 }),
				pose(0.66, { 0.85, 0.2, 0.15 }, { 96, 10, 0 }, -4, -34, { st = 22 }),
				pose(0.86, { 0.05, 0.75, -0.7 }, { 100, 10, 0 }, -8, -16, { st = 24, lift = 0.12 }),
				pose(1.1, { 0.35, -0.6, -0.75 }, { 100, 14, 0 }, 6, -26, { st = 26 }),
				pose(1.24, { 0.85, -0.35, 0.2 }, { 84, 34, 0 }, -6, -36, { st = 28, lift = 0.15 }),
				pose(1.5, { 0.5, -0.72, -0.35 }, { 42, 18, 0 }, 5, -18, { st = 24 }),
			},
		},
		-- later: the left hand tears the bow from the back over the hip, the right one plucks it once
		draw = {
			over = 0.36,
			rest = 0.3,
			step = 0,
			quiet = true,
			keys = {
				pose(0.09, { 0.45, -0.7, -0.5 }, { -24, 30, 0 }, 10, 14, { st = 10 }),
				pose(0.22, { 0.2, -0.1, -0.95 }, { 62, 36, 0 }, 4, -14, { st = 20 }),
				pose(0.36, { 0.8, -0.25, 0.05 }, { 66, 12, 0 }, 4, -30, { st = 24 }),
			},
		},
		-- put away: the hand lies flat on the strings to still them, then the bow goes over the hip onto the back
		away = {
			over = 0.62,
			rest = 0.3,
			step = 0,
			quiet = true,
			keys = {
				pose(0.2, { 0.05, -0.25, -0.95 }, { 58, 6, 0 }, 4, -8, { st = 14 }),
				pose(0.42, { 0.45, -0.75, -0.4 }, { -16, 34, 0 }, 7, 10, { st = 10 }),
				pose(0.62, { 0.4, -0.85, -0.2 }, { -24, 28, 0 }, 9, 12, { st = 8 }),
			},
		},
	},
}
