-- How the Demon Hands are worn at rest and on the run, called, drawn and put away: one style for
-- scripts/style_solve.luau, fields as in scripts/style_design.luau. The punches, the stance and the block are real
-- motion (clips.json). A gauntlet lies along its arm, so the blade always points where the hand goes (fix.py).
local EDGE = { 0, 0.5, -0.85 }

local function pose(t, hand, left, lean, twist, more)
	local key = { t = t, hand = hand, blade = hand, edge = EDGE, left = left, lean = lean, twist = twist }
	for name, value in more or {} do
		key[name] = value
	end
	return key
end

local GUARD, LOW, WIDE = { 0.12, -0.16, -0.98 }, { 0.4, -0.86, -0.3 }, { 0.9, -0.3, -0.1 }

return {
	idle = { hand = GUARD, blade = GUARD, edge = EDGE, left = { 84, -4, 0 }, st = 22, twist = -16, lean = 10 },
	ending = { hand = GUARD, blade = GUARD, edge = EDGE, left = { 78, 0, 0 }, st = 26, twist = -20, lean = 13 },
	-- on the run both fists trail low and wide, like a charging bull's shoulders
	run = { hand = { 0.56, -0.7, 0.44 }, blade = { 0.56, -0.7, 0.44 }, edge = EDGE, left = { -30, 32, 0 }, lean = 16 },
	swing = 7,
	moves = {
		-- the first time: the wielder sinks and drives both open hands down; the demon arms tear out of the ground and
		-- close round the fists; both arms are pulled in crosswise and flung open
		summon = {
			over = 1.5,
			rest = 0.45,
			step = 0,
			quiet = true,
			keys = {
				pose(0.2, { 0.35, 0.5, -0.75 }, { 125, 18, 0 }, -8, 0, { st = 14, lift = 0.1 }),
				pose(0.36, LOW, { 26, 22, 0 }, 26, 0, { st = 34, lift = -0.35 }),
				pose(0.6, LOW, { 24, 24, 0 }, 24, 0, { st = 36, lift = -0.4 }),
				pose(0.78, { 0.3, -0.35, -0.9 }, { 68, 16, 0 }, 8, 0, { st = 30, lift = -0.15 }),
				pose(1.0, { 0.26, -0.22, -0.94 }, { 76, 14, 0 }, 4, 0, { st = 28, lift = -0.1 }),
				pose(1.14, { -0.5, 0.12, -0.84 }, { 92, -30, 0 }, 16, 0, { st = 28, lift = -0.25 }),
				pose(1.3, WIDE, { 18, 74, 0 }, -12, 0, { st = 34, lift = -0.05 }),
				pose(1.5, { 0.86, -0.46, -0.16 }, { 22, 66, 0 }, -8, 0, { st = 34, lift = -0.1 }),
			},
		},
		-- later: the arms cross and strike down into the guard
		draw = {
			over = 0.36,
			rest = 0.3,
			step = 0,
			quiet = true,
			keys = {
				pose(0.12, { -0.45, 0.2, -0.86 }, { 100, -26, 0 }, 4, 0, { st = 16 }),
				pose(0.24, { 0.72, -0.5, -0.45 }, { 40, 46, 0 }, 14, 0, { st = 28, lift = -0.15 }),
				pose(0.36, GUARD, { 80, 0, 0 }, 12, -14, { st = 26, lift = -0.05 }),
			},
		},
		-- the gauntlets go over the shoulders to the back
		away = {
			over = 0.62,
			rest = 0.3,
			step = 0,
			quiet = true,
			keys = {
				pose(0.2, { 0.5, 0.1, -0.86 }, { 95, 26, 0 }, 2, 0, { st = 12 }),
				pose(0.42, { 0.42, 0.86, 0.25 }, { 190, 22, 0 }, -4, 0, { st = 8 }),
				pose(0.62, { 0.5, 0.75, 0.4 }, { 200, 24, 0 }, 0, 0, { st = 8 }),
			},
		},
	},
}
