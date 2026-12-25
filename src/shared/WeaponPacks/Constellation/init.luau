--!strict
-- Constellation, a spear of the night sky: every thrust leaves a star, links join them, and the last blow wakes them as a
-- bull made of stars that charges through the enemy (docs/anims/constellation.md). Seconds are read off the clips:
-- `trail` is where the point is fast, `hit` where it passes in front.
return {
	style = {
		name = "Constellation",
		kind = "Constellation",
		class = "Spear",
		moves = {
			"ConstellationStab",
			"ConstellationLunge",
			"ConstellationSweep",
			"ConstellationOverhand",
			"ConstellationComet",
			"ConstellationTaurus",
		},
		reach = 6.2,
		tier = 10,
		glow = Color3.fromRGB(255, 226, 150),
		deep = Color3.fromRGB(38, 52, 140),
	},
	powers = {
		passives = {
			{ "ramp", "Star by Star", 0.04 },
			{ "splash", "Linked Stars", 0.25 },
			{ "dot", "Skyburn", "Skyburn", 0.18, 3 },
		} :: { { any } },
		burst = {
			name = "Taurus Wakes",
			text = "Five blows hang five stars in the air. The sixth joins them to a bull made of night sky that gallops through your enemy",
			every = 6,
			power = 1.3,
			drain = 0,
			storm = { radius = 12, delay = 1.25, blast = 9, held = "middle" },
		},
	},
	body = {
		stance = "ConstellationIdle",
		block = "ConstellationBlock",
		moves = {
			ConstellationStab = {
				body = "ConstellationStab",
				trail = { 0.1, 0.27 },
				hit = 0.2,
				gap = 0.4,
				step = 4,
				power = 0.85,
			},
			ConstellationLunge = {
				body = "ConstellationLunge",
				trail = { 0.2, 0.37 },
				hit = 0.31,
				gap = 0.54,
				step = 6,
				power = 1,
			},
			ConstellationSweep = {
				body = "ConstellationSweep",
				trail = { 0.12, 0.33 },
				hit = 0.26,
				gap = 0.52,
				step = 3,
				power = 0.95,
				shape = "round",
			},
			ConstellationOverhand = {
				body = "ConstellationOverhand",
				trail = { 0.2, 0.38 },
				hit = 0.33,
				gap = 0.56,
				step = 4,
				power = 1,
			},
			ConstellationComet = {
				body = "ConstellationComet",
				trail = { 0.08, 0.54 },
				hit = 0.5,
				gap = 0.76,
				step = 8,
				power = 1.25,
			},
			ConstellationTaurus = {
				body = "ConstellationTaurus",
				trail = { 0.48, 0.64 },
				hit = 0.61,
				gap = 1.1,
				done = 1.3,
				step = 5,
				power = 1.4,
				slam = true,
			},
		},
	},
	block = { name = "Seven Stars", through = 0.1, cost = 23, perfect = 0.22, push = 8 },
	guard = {
		outline = { -3.62, 5.55, -0.5, 0.5, -0.1, 0.1, -0.12, 0.12, -0.2, 0.2, -1.32, 1.24, -1.2, 1.1 },
		deep = { 0.4, 0.1, 0.12, 0.15, 0.31, 0.15 },
	},
	clips = require(script.Clips),
	motion = require(script.Motion),
	turns = require(script.Turns),
}
