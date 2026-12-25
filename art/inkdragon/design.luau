--!nocheck
-- How Inkdragon is held, drawn and put away: `lune run scripts/style_solve Inkdragon` turns this into Clips.luau. The
-- attacks are real motion (clips.json). The first draw is a painter's: dip low, then one long pull up and out.
local function clip(more)
	more.keys = more.keys or {}
	return more
end
local SHOULDER, OVER = { 0.5, 0.82, -0.05 }, { -0.35, 0.72, 0.6 } -- hand at the hilt on the back, blade as it leaves
local LOW = { hand = { 0.6, -0.8, 0.05 }, blade = { 0.62, -0.24, -0.75 }, edge = { 0, -1, -0.3 } }
local function pose(t, hand, blade, edge, left, lean, twist, more)
	local key = { t = t, hand = hand, blade = blade, edge = edge, left = left, lean = lean, twist = twist }
	for name, value in more or {} do
		key[name] = value
	end
	return key
end

return {
	idle = { hand = LOW.hand, blade = LOW.blade, edge = LOW.edge, left = { -10, 16, 0 }, st = 20, twist = -18 },
	ending = {
		hand = { 0.86, -0.5, 0.05 },
		blade = { 0.85, -0.2, -0.5 },
		left = { -28, 24, 0 },
		st = 28,
		twist = -26,
		lean = 5,
	},
	run = { hand = { 0.6, -0.72, 0.3 }, blade = { 0.55, -0.05, 0.85 }, edge = { 0, -1, 0 }, left = { 0, 10, 0 } },
	swing = 7,
	moves = {
		summon = clip({
			over = 1.5,
			rest = 0.4,
			step = 0,
			quiet = true,
			keys = {
				pose(0.2, { 0.1, -0.7, -0.7 }, { -0.7, -0.12, -0.7 }, { 0, -1, 0 }, { 24, 22, 0 }, 16, 26, { st = 26 }),
				pose(
					0.5,
					{ 0, -0.74, -0.7 },
					{ -0.75, -0.14, -0.65 },
					{ 0, -1, 0 },
					{ 30, 26, 0 },
					20,
					32,
					{ st = 30 }
				),
				pose(0.8, { 0.35, -0.2, -0.9 }, { -0.35, 0.3, -0.9 }, { 0.4, -1, 0 }, { 6, 30, 0 }, 10, 8, { st = 30 }),
				pose(
					1.04,
					{ 0.75, 0.4, -0.5 },
					{ 0.5, 0.7, -0.5 },
					{ 0.5, -0.4, 0 },
					{ -28, 42, 0 },
					-4,
					-22,
					{ st = 30 }
				),
				pose(
					1.22,
					{ 0.88, 0.42, -0.1 },
					{ 0.8, 0.6, 0 },
					{ 0.5, -0.6, 0 },
					{ -36, 48, 0 },
					-7,
					-34,
					{ st = 30 }
				),
				pose(1.5, { 0.86, -0.45, 0 }, { 0.82, -0.2, -0.5 }, { 0, -1, 0 }, { -20, 26, 0 }, 7, -22, { st = 26 }),
			},
		}),
		draw = clip({
			over = 0.36,
			rest = 0.3,
			step = 0,
			quiet = true,
			keys = {
				pose(0.08, SHOULDER, OVER, { 0, 0, -1 }, { 14, 18, 0 }, 8, 14),
				pose(
					0.2,
					{ 0.5, 0.35, -0.8 },
					{ 0, 0.75, -0.7 },
					{ 0.3, -0.6, -0.6 },
					{ -10, 30, 0 },
					8,
					2,
					{ st = 20 }
				),
				pose(0.36, { 0.86, -0.4, 0 }, { 0.85, -0.2, -0.45 }, { 0, -1, 0 }, { -26, 30, 0 }, 6, -24, { st = 26 }),
			},
		}),
		away = clip({ -- one flick to the side throws the ink off, then over the shoulder
			over = 0.66,
			rest = 0.3,
			step = 0,
			quiet = true,
			keys = {
				pose(
					0.14,
					{ 0.9, -0.35, -0.2 },
					{ 0.95, -0.25, -0.2 },
					{ 0, -1, 0 },
					{ -12, 22, 0 },
					4,
					-20,
					{ st = 18 }
				),
				pose(0.28, { 0.75, 0.2, -0.6 }, { 0.3, 0.9, -0.2 }, { 0, 0, -1 }, { -8, 18, 0 }, 0, -8, { st = 16 }),
				pose(0.44, SHOULDER, OVER, { 0, 0, -1 }, { -4, 20, 0 }, 4, 8, { st = 14 }),
				pose(0.66, SHOULDER, OVER, { 0, 0, -1 }, { 0, 16, 0 }, 7, 8, { st = 12 }),
			},
		}),
	},
}
