--!strict
-- Inkdragon, a katana of living ink: every cut is a brush stroke that stays in the air, and the last one lets them all
-- run together into a dragon (design, timings, sources: docs/anims/inkdragon.md). Looks: Client.WeaponPacks.Inkdragon.
return {
	style = {
		name = "Inkdragon",
		kind = "Inkdragon",
		class = "Katana",
		moves = { "Inkdragon1", "Inkdragon2", "Inkdragon3", "Inkdragon4", "Inkdragon5", "Inkdragon6" },
		reach = 5.75,
		tier = 10,
		glow = Color3.new(0.66, 1, 0.24),
		deep = Color3.new(0.03, 0.07, 0.05),
	},
	powers = {
		passives = {
			{ "ramp", "Stroke on Stroke", 0.03 },
			{ "dot", "Wet Ink", "Ink Rot", 0.15, 3 },
			{ "haste", "Loose Wrist", 0.02, 2.5 },
		} :: { { any } },
		burst = {
			name = "The Ink Awakens",
			text = "Five strokes stay in the air. The sixth lets them run together into an ink dragon that rushes through everyone near your enemy",
			every = 6,
			power = 1.15,
			drain = 0,
			storm = { radius = 11, delay = 1.25, blast = 9, held = "still" },
		},
	},
	body = {
		stance = "InkdragonIdle",
		block = "InkdragonGuard",
		moves = {
			Inkdragon1 = {
				body = "InkdragonRise",
				trail = { 0.17, 0.32 },
				hit = 0.23,
				gap = 0.36,
				step = 3,
				power = 0.9,
			},
			Inkdragon2 = {
				body = "InkdragonFlat",
				trail = { 0.17, 0.32 },
				hit = 0.24,
				gap = 0.38,
				step = 4,
				power = 0.9,
			},
			Inkdragon3 = {
				body = "InkdragonFall",
				trail = { 0.36, 0.53 },
				hit = 0.48,
				gap = 0.66,
				step = 5,
				power = 1.1,
			},
			Inkdragon4 = {
				body = "InkdragonSpin",
				trail = { 0.06, 0.34 },
				hit = 0.3,
				gap = 0.5,
				step = 3,
				power = 1,
				shape = "round",
			},
			Inkdragon5 = {
				body = "InkdragonDash",
				trail = { 0.22, 0.42 },
				hit = 0.31,
				gap = 0.6,
				step = 9,
				power = 1.1,
			},
			Inkdragon6 = {
				body = "InkdragonSweep",
				trail = { 0.31, 0.5 },
				hit = 0.39,
				gap = 0.78,
				done = 0.95,
				step = 4,
				power = 1.4,
				slam = true,
			},
		},
	},
	block = { name = "Wet Stroke", through = 0.15, cost = 25, perfect = 0.25, push = 6 },
	guard = {
		outline = { -1.6, 5.72, -0.15, 0.15, -1.12, 0.86, -0.35, 0.86, -0.52, 0.29, -0.7, 0.14, -0.69, -0.05 },
	},
	clips = require(script.Clips),
	motion = require(script.Motion),
	turns = require(script.Turns),
}
