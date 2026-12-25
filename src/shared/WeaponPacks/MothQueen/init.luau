--!strict
-- The Moth Queen: two moth-wing daggers. Every cut leaves wing dust, moths come to feed on it, and the sixth blow calls
-- their queen (docs/anims/mothqueen.md). Looks and sounds: Client.WeaponPacks.MothQueen.
return {
	style = {
		name = "Moth Queen",
		kind = "MothQueen",
		class = "Daggers",
		moves = { "MothQueen1", "MothQueen2", "MothQueen3", "MothQueen4", "MothQueen5", "MothQueen6" },
		reach = 4,
		tier = 10,
		glow = Color3.fromRGB(150, 165, 255),
		deep = Color3.fromRGB(52, 40, 120),
	},
	powers = {
		passives = {
			{ "dot", "Drawn to Dust", "Wing Dust", 0.25, 3 },
			{ "haste", "Dusk Flight", 0.05, 3 },
			{ "splash", "Hungry Swarm", 0.25 },
		} :: { { any } },
		burst = {
			name = "The Queen Unfolds",
			text = "Five blows cover the enemy in wing dust. The sixth lights it: moths settle on them until nothing else is left to see, their queen folds her wings around them, and you dive through her",
			every = 6,
			power = 2,
			drain = 0,
			-- the stab lights the dust, the swarm bites four times, and the dive tears the cocoon open
			storm = { radius = 12, delay = 1.3, blast = 8, held = "still", beats = { 0.45, 0.65, 0.85, 1.05 } },
		},
	},
	body = {
		stance = "MothQueenIdle",
		block = "MothQueenBlock",
		-- seconds are read off the speed of the blade's tip, which scripts/retarget.py prints
		moves = {
			MothQueen1 = { body = "MothQueen1", trail = { 0.08, 0.28 }, hit = 0.2, gap = 0.28, step = 3, power = 1.2 },
			MothQueen2 = {
				body = "MothQueen2",
				trail = { 0.06, 0.22 },
				hit = 0.15,
				more = { { 0.36, 0.6, 0.5 } },
				gap = 0.6,
				step = 3,
				power = 1.2,
			},
			MothQueen3 = {
				body = "MothQueen3",
				trail = { 0.08, 0.17 },
				hit = 0.13,
				more = { { 0.4, 0.51, 0.46 } },
				gap = 0.66,
				step = 3,
				power = 1.3,
				shape = "round",
			},
			MothQueen4 = { body = "MothQueen4", trail = { 0.31, 0.46 }, hit = 0.4, gap = 0.6, step = 4, power = 1.3 },
			MothQueen5 = {
				body = "MothQueen5",
				trail = { 0.08, 0.24 },
				hit = 0.17,
				gap = 0.6,
				step = 8,
				power = 1.45,
				shape = "thrust",
			},
			MothQueen6 = {
				body = "MothQueen6",
				trail = { 0.12, 0.3 },
				hit = 0.25,
				gap = 2,
				done = 2.1,
				step = 4,
				power = 0.45,
				shape = "thrust",
			},
		},
	},
	block = { name = "Folded Wings", through = 0.15, cost = 22, perfect = 0.26, push = 6 },
	-- lowest y, highest y, then the left and right edge of six even slices: the same numbers as art/mothqueen/clips.json
	guard = { outline = { -1.42, 3.02, -0.16, 0.17, -0.16, 0.16, -0.82, 0.5, -0.96, 0.21, -0.31, 0.32, -0.04, 0.58 } },
	clips = require(script.Clips),
	motion = require(script.Motion),
	turns = require(script.Turns),
}
