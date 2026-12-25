--!nocheck
-- How Zero Second is held, drawn and put away: `lune run scripts/style_solve ZeroSecond` turns this into Clips.luau. The
-- attacks are real motion (clips.json). The first draw: low, hand at the left hip, dead still while the cut that is yet to
-- come hangs in the air as seven swords; then one snap through all of them.
local SHOULDER, OVER = { 0.5, 0.82, -0.3 }, { -0.35, 0.72, 0.6 } -- hand at the hilt on the back, blade as it leaves
local LOW = { hand = { 0.62, -0.78, 0.2 }, blade = { 0.72, -0.28, 0.6 }, edge = { 0, -1, 0 } }
local DOWN = { 0, -1, 0 }
local function pose(t, hand, blade, edge, left, lean, twist, st)
	return { t = t, hand = hand, blade = blade, edge = edge, left = left, lean = lean, twist = twist, st = st }
end

return {
	idle = { hand = LOW.hand, blade = LOW.blade, edge = LOW.edge, left = { 26, 14, 0 }, st = 24, twist = -16, lean = 6 },
	ending = {
		hand = { 0.8, -0.6, 0.15 },
		blade = { 0.85, -0.25, 0.45 },
		edge = DOWN,
		left = { 24, 18, 0 },
		st = 28,
		twist = -20,
		lean = 6,
	},
	run = { hand = { 0.6, -0.72, 0.35 }, blade = { 0.5, -0.12, 0.85 }, edge = DOWN, left = { 0, 12, 0 }, lean = 6 },
	swing = 8,
	moves = {
		summon = {
			over = 1.5,
			rest = 0.4,
			step = 0,
			quiet = true,
			keys = {
				pose(0.2, { -0.35, -0.7, -0.75 }, { -0.85, -0.18, 0.35 }, DOWN, { 22, 10, 0 }, 20, 34, 32),
				pose(0.92, { -0.42, -0.7, -0.72 }, { -0.88, -0.2, 0.3 }, DOWN, { 26, 8, 0 }, 24, 38, 36),
				pose(0.98, { 0.05, -0.3, -0.98 }, { -0.35, 0.1, -0.95 }, { 0.8, -0.6, 0 }, { 6, 22, 0 }, 14, 8, 36),
				pose(1.06, { 0.9, 0.2, -0.2 }, { 0.9, 0.35, -0.1 }, { 0.3, -0.6, 0.6 }, { -30, 34, 0 }, 6, -34, 36),
				pose(1.28, { 0.92, 0.12, 0 }, { 0.92, 0.2, 0.3 }, { 0, -0.8, 0.5 }, { -32, 34, 0 }, 5, -36, 34),
				pose(1.5, { 0.78, -0.62, 0.15 }, { 0.82, -0.25, 0.5 }, DOWN, { 10, 20, 0 }, 6, -20, 28),
			},
		},
		draw = {
			over = 0.34,
			rest = 0.3,
			step = 0,
			quiet = true,
			keys = {
				pose(0.07, SHOULDER, OVER, { 0, 0, -1 }, { 14, 18, 0 }, 8, 14),
				pose(0.19, { 0.62, 0.3, -0.7 }, { 0.35, 0.75, -0.55 }, { 0.3, -0.6, -0.6 }, { 4, 26, 0 }, 9, -2, 22),
				pose(0.34, { 0.84, -0.5, 0.1 }, { 0.88, -0.22, 0.35 }, DOWN, { 20, 24, 0 }, 7, -22, 28),
			},
		},
		away = {
			over = 0.6,
			rest = 0.3,
			step = 0,
			quiet = true,
			keys = {
				pose(0.12, { 0.86, -0.4, -0.2 }, { 0.95, 0.05, -0.1 }, DOWN, { 10, 20, 0 }, 3, -16, 18),
				pose(0.26, { 0.75, 0.2, -0.6 }, { 0.3, 0.9, -0.2 }, { 0, 0, -1 }, { -4, 18, 0 }, 0, -8, 16),
				pose(0.4, SHOULDER, OVER, { 0, 0, -1 }, { -4, 20, 0 }, 4, 8, 14),
				pose(0.6, SHOULDER, OVER, { 0, 0, -1 }, { 0, 16, 0 }, 7, 8, 12),
			},
		},
	},
}
