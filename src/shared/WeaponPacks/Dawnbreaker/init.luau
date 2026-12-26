--!strict
-- The Dawnbreaker: a snapped greatsword of broken light. Every blow pulls its floating pieces nearer, and the sixth is
-- cut with the whole blade (docs/anims/dawnbreaker.md). Looks and sounds: Client.WeaponPacks.Dawnbreaker.
return {
	style = {
		name = "Dawnbreaker",
		kind = "Dawnbreaker",
		class = "Greatsword",
		moves = {
			"DawnbreakerFall",
			"DawnbreakerRise",
			"DawnbreakerWheel",
			"DawnbreakerReap",
			"DawnbreakerSplit",
			"DawnbreakerWhole",
		},
		reach = 6,
		tier = 10,
		glow = Color3.new(0.3, 0.6, 1),
		deep = Color3.new(0.08, 0.1, 0.38),
	},
	powers = {
		passives = {
			{ "splash", "Daybreak", 0.3 },
			{ "ramp", "Nearer Dawn", 0.05 },
			{ "execute", "Last Dusk", 0.3, 0.5 },
		} :: { { any } },
		burst = {
			name = "First Light",
			text = "Five blows pull the broken light together. The sixth cuts with the whole blade: the cut stays open in the air, holds everyone near it, and the sun rises out of it",
			every = 6,
			power = 1.4,
			drain = 0,
			-- the cut hangs in the air and holds them, cracks twice, then breaks open
			storm = { radius = 14, delay = 1.15, blast = 9, held = "middle", beats = { 0.5, 0.8 } },
		},
	},
	body = {
		stance = "DawnbreakerIdle",
		block = "DawnbreakerBlock",
		-- seconds are read off the speed of the blade's tip (art/dawnbreaker/motion.py prints it)
		moves = {
			DawnbreakerFall = {
				body = "DawnbreakerFall",
				trail = { 0.15, 0.31 },
				hit = 0.23,
				gap = 0.52,
				step = 4,
				power = 1,
			},
			DawnbreakerRise = {
				body = "DawnbreakerRise",
				trail = { 0.25, 0.42 },
				hit = 0.36,
				gap = 0.56,
				step = 4,
				power = 1,
			},
			DawnbreakerWheel = {
				body = "DawnbreakerWheel",
				trail = { 0.3, 0.5 },
				hit = 0.41,
				gap = 0.68,
				step = 5,
				power = 1.1,
			},
			DawnbreakerReap = {
				body = "DawnbreakerReap",
				trail = { 0.28, 0.47 },
				hit = 0.37,
				gap = 0.7,
				step = 8,
				power = 1.1,
			},
			DawnbreakerSplit = {
				body = "DawnbreakerSplit",
				trail = { 0.4, 0.56 },
				hit = 0.5,
				gap = 0.84,
				step = 5,
				power = 1.5,
				slam = true,
			},
			DawnbreakerWhole = {
				body = "DawnbreakerWhole",
				trail = { 0.94, 1.12 },
				hit = 1.04,
				gap = 1.5,
				done = 1.55,
				step = 8,
				power = 0.8,
			},
		},
	},
	block = { name = "Horizon", through = 0.12, cost = 28, perfect = 0.22, push = 10 },
	-- lowest y, highest y, then the left and right edge of six even slices: the same numbers as art/dawnbreaker/clips.json
	guard = { outline = { -1.57, 6.07, -0.4, 0.49, -1.06, 0.59, -0.93, 1.18, -0.78, 1.19, -0.51, 0.79, -0.39, 0.63 } },
	clips = require(script.Clips),
	motion = require(script.Motion),
	turns = require(script.Turns),
}
