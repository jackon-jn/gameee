-- How the Fate Cards are held, called, opened and put away: one style for scripts/style_solve.luau (`lune run
-- scripts/style_solve FateCards`), fields as in scripts/style_design.luau. The attacks, the stance and the block are
-- real motion (clips.json). The book floats over the left palm, the right hand holds the card that is dealt next.
local FACE = { 0, 0.1, -1 } -- the way the face of the card in the hand looks
local BELT = { 0.62, -0.72, 0.3 }

local function pose(t, hand, blade, edge, left, lean, twist, more)
	local key = { t = t, hand = hand, blade = blade, edge = edge, left = left, lean = lean, twist = twist }
	for name, value in more or {} do
		key[name] = value
	end
	return key
end

return {
	idle = {
		hand = { 0.42, -0.5, -0.75 },
		blade = { 0.25, 0.75, -0.65 },
		edge = FACE,
		left = { 66, 6, 0 },
		st = 14,
		twist = 10,
		lean = 0,
	},
	ending = {
		hand = { 0.55, -0.45, -0.7 },
		blade = { 0.35, 0.7, -0.6 },
		edge = FACE,
		left = { 62, 10, 0 },
		st = 20,
		twist = 14,
		lean = 6,
	},
	-- on the run the book stays before the chest and the card is held back like a dart
	run = {
		hand = { 0.6, -0.72, 0.3 },
		blade = { 0.35, -0.35, 0.85 },
		edge = { 0.8, 0, -0.4 },
		left = { 70, 4, 0 },
		lean = 8,
	},
	swing = 5,
	moves = {
		-- the first time: the hand lifts the first card from the ground, both arms open while the deck runs from side to
		-- side, the hands strike together over the book, and the right one throws it open
		summon = {
			over = 1.5,
			rest = 0.5,
			step = 0,
			quiet = true,
			keys = {
				pose(0.2, { 0.2, -0.75, -0.65 }, { 0, 0.5, -0.85 }, FACE, { 40, 6, 0 }, 12, 0, { st = 14 }),
				pose(0.42, { 0.35, 0.35, -0.85 }, { 0.1, 0.95, -0.25 }, FACE, { 62, 14, 0 }, -4, 0, { st = 16 }),
				pose(0.66, { 0.92, 0.05, -0.4 }, { 0.6, 0.6, -0.5 }, FACE, { 24, 74, 0 }, -8, 12, { st = 20 }),
				pose(0.84, { 0.88, 0.12, -0.45 }, { 0.6, 0.65, -0.45 }, FACE, { 26, 70, 0 }, -8, 16, { st = 20 }),
				pose(0.95, { -0.32, -0.1, -0.95 }, { -0.7, 0.3, -0.65 }, FACE, { 76, 0, 0 }, 10, 22, { st = 22 }),
				pose(1.12, { -0.34, -0.12, -0.94 }, { -0.7, 0.3, -0.65 }, FACE, { 76, 0, 0 }, 11, 24, { st = 22 }),
				pose(1.24, { 0.85, 0.35, -0.4 }, { 0.6, 0.8, -0.2 }, FACE, { 76, 8, 0 }, -8, -10, { st = 24 }),
				pose(1.5, { 0.6, -0.3, -0.75 }, { 0.3, 0.75, -0.6 }, FACE, { 70, 8, 0 }, 0, 4, { st = 18 }),
			},
		},
		-- later: the hand sweeps over the book and opens it
		draw = {
			over = 0.36,
			rest = 0.3,
			step = 0,
			quiet = true,
			keys = {
				pose(0.12, { -0.25, -0.25, -0.95 }, { -0.6, 0.4, -0.7 }, FACE, { 60, 4, 0 }, 8, 18, { st = 12 }),
				pose(0.24, { 0.8, 0.05, -0.6 }, { 0.6, 0.7, -0.4 }, FACE, { 72, 10, 0 }, -4, -6, { st = 18 }),
				pose(0.36, { 0.5, -0.45, -0.75 }, { 0.3, 0.75, -0.6 }, FACE, { 68, 8, 0 }, 0, 6, { st = 16 }),
			},
		},
		-- put away: the hand claps the book shut, then the book goes over the shoulder
		away = {
			over = 0.62,
			rest = 0.3,
			step = 0,
			quiet = true,
			keys = {
				pose(0.18, { -0.28, -0.15, -0.95 }, { -0.7, 0.3, -0.65 }, FACE, { 74, 0, 0 }, 8, 20, { st = 12 }),
				pose(0.4, { 0.3, -0.7, -0.6 }, { 0.2, 0.3, -0.9 }, FACE, { 120, 20, 0 }, 2, -14, { st = 10 }),
				pose(0.62, BELT, { 0.4, 0.2, -0.9 }, FACE, { 150, 24, 0 }, 4, -10, { st = 8 }),
			},
		},
	},
}
