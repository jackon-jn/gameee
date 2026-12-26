-- How the Dawnbreaker is held, called, drawn and put away: one style for scripts/style_solve.luau (`lune run
-- scripts/style_solve Dawnbreaker`), fields as in scripts/style_design.luau. The attacks, the stance and the block are
-- real motion (clips.json).
local OPEN = { 0.55, 0.1, -0.85 } -- the open hand held out to the broken light
local SHOULDER, OVER = { 0.5, 0.82, -0.05 }, { -0.35, 0.72, 0.6 } -- the hand at the hilt on the back, the blade as it leaves
local REST = { 0.12, 0.72, 0.68 } -- leaning back over the shoulder
local FLAT = { 0, 0, -1 }

local function pose(t, hand, blade, edge, left, lean, twist, more)
	local key = { t = t, hand = hand, blade = blade, edge = edge, left = left, lean = lean, twist = twist }
	for name, value in more or {} do
		key[name] = value
	end
	return key
end

return {
	idle = {
		hand = { 0.12, -0.42, -0.9 },
		blade = REST,
		edge = FLAT,
		left = { 58, -22, 0 },
		st = 20,
		twist = -16,
		lean = 3,
	},
	ending = {
		hand = { 0.4, -0.6, -0.7 },
		blade = { 0.3, 0.55, -0.6 },
		edge = FLAT,
		left = { 40, -10, 0 },
		st = 26,
		twist = -20,
		lean = 5,
	},
	-- on the run it stays over the shoulder: clear of the legs and the ground
	run = { hand = { 0.3, -0.45, -0.85 }, blade = { 0.2, 0.75, 0.62 }, edge = FLAT, left = { 0, 8, 0 } },
	swing = 7,
	moves = {
		-- the first time: a hand held out, the light gathers in it, both arms lift the finished sword to the sky, and
		-- its weight falls on the shoulder
		summon = {
			over = 1.5,
			rest = 0.5,
			step = 0,
			quiet = true,
			keys = {
				pose(0.24, OPEN, { 0.05, 0.99, -0.1 }, FLAT, { -20, 18, 0 }, 5, 14, { st = 18 }),
				pose(0.55, OPEN, { 0.05, 0.99, -0.1 }, FLAT, { -28, 26, 0 }, 10, 20, { st = 28 }),
				pose(0.78, { 0.5, 0.2, -0.85 }, { 0.05, 0.99, -0.1 }, FLAT, { 20, 20, 0 }, 4, 6, { st = 28 }),
				pose(
					1,
					{ 0.4, 0.72, -0.6 },
					{ 0.08, 0.99, 0.02 },
					FLAT,
					{ 120, 4, 0 },
					-9,
					-14,
					{ st = 30, lift = 0.25 }
				),
				pose(
					1.2,
					{ 0.4, 0.75, -0.55 },
					{ 0.1, 0.98, 0.1 },
					FLAT,
					{ 124, 4, 0 },
					-10,
					-16,
					{ st = 30, lift = 0.25 }
				),
				pose(1.36, { 0.3, 0, -0.95 }, { 0.12, 0.86, 0.45 }, FLAT, { 84, -14, 0 }, 3, -14, { st = 26 }),
				pose(1.5, { 0.12, -0.42, -0.9 }, REST, FLAT, { 58, -22, 0 }, 7, -14, { st = 24 }),
			},
		},
		-- later: the hand goes over the shoulder and lifts it off the back in one pull
		draw = {
			over = 0.34,
			rest = 0.3,
			step = 0,
			quiet = true,
			keys = {
				pose(0.08, SHOULDER, OVER, FLAT, { 10, 16, 0 }, 6, 12),
				pose(0.2, { 0.5, 0.55, -0.7 }, { 0.15, 0.97, 0.1 }, FLAT, { 60, 4, 0 }, 4, -6, { st = 14 }),
				pose(0.34, { 0.12, -0.42, -0.9 }, REST, FLAT, { 58, -22, 0 }, 7, -14, { st = 24 }),
			},
		},
		-- put away: lifted off the shoulder, and laid on the back
		away = {
			over = 0.62,
			rest = 0.3,
			step = 0,
			quiet = true,
			keys = {
				pose(0.2, { 0.5, 0.35, -0.8 }, { 0.12, 0.97, 0.1 }, FLAT, { 30, 10, 0 }, -3, -8, { st = 14 }),
				pose(0.38, SHOULDER, OVER, FLAT, { -4, 20, 0 }, 4, 6, { st = 14 }),
				pose(0.62, SHOULDER, OVER, FLAT, { 0, 16, 0 }, 7, 8, { st = 12 }),
			},
		},
	},
}
