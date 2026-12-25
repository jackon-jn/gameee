--!strict
-- The Golden Repair: a porcelain axe mended with gold. Each hit breaks the head to its shards, gold light pulls them back
-- through the foe, and the fifth blow closes a whole vase round whoever stands near (docs/anims/goldenrepair.md).
-- Seconds are read off the clips: `trail` is where the head is fast, `hit` where it passes in front.
return {
	style = {
		name = "Golden Repair",
		kind = "GoldenRepair",
		class = "Axe",
		moves = {
			"GoldenRepairChip",
			"GoldenRepairFlake",
			"GoldenRepairCrackle",
			"GoldenRepairBreak",
			"GoldenRepairMend",
		},
		reach = 5.7,
		tier = 10,
		glow = Color3.new(1, 0.76, 0.29),
		deep = Color3.new(0.12, 0.25, 0.66),
	},
	powers = {
		passives = {
			{ "leech", "Gold for Every Crack", 0.05 },
			{ "splash", "Flying Shards", 0.3 },
			{ "execute", "Broken Beyond Repair", 0.3, 0.4 },
		} :: { { any } },
		burst = {
			name = "Whole Again",
			text = "Four hits break the axe, and gold calls the shards back through the foe. The fifth builds a painted vase round everyone near and holds them in it, until it bursts and every plate flies home through them",
			every = 5,
			power = 1.4,
			drain = 0,
			storm = { radius = 13, delay = 1.05, blast = 11, held = "still", beats = { 0.35, 0.7 } },
		},
	},
	body = {
		stance = "GoldenRepairStand",
		block = "GoldenRepairGuard",
		moves = {
			GoldenRepairChip = {
				body = "GoldenRepairChip",
				trail = { 0.32, 0.56 },
				hit = 0.43,
				gap = 0.62,
				step = 5,
				power = 0.9,
			},
			GoldenRepairFlake = {
				body = "GoldenRepairFlake",
				trail = { 0.08, 0.36 },
				hit = 0.23,
				gap = 0.6,
				step = 4,
				power = 0.8,
			},
			GoldenRepairCrackle = {
				body = "GoldenRepairCrackle",
				trail = { 0.58, 0.92 },
				hit = 0.74,
				gap = 1.08,
				step = 4,
				power = 1,
				shape = "round",
			},
			GoldenRepairBreak = {
				body = "GoldenRepairBreak",
				trail = { 0.3, 0.56 },
				hit = 0.47,
				gap = 0.86,
				step = 6,
				power = 1.1,
				slam = true,
			},
			GoldenRepairMend = {
				body = "GoldenRepairMend",
				trail = { 0.12, 0.3 },
				hit = 0.28,
				gap = 1.6,
				done = 1.7,
				step = 1,
				power = 1.1,
				slam = true,
			},
		},
	},
	block = { name = "Whole Vessel", through = 0.1, cost = 22, perfect = 0.2, push = 12 },
	guard = {
		outline = { -2.48, 5.74, -0.2, 0.2, -0.13, 0.13, -0.35, 1.3, -1, 2.33, -1.24, 2.38, -1.1, 2.2 },
		deep = { 0.2, 0.13, 0.3, 0.3, 0.3, 0.2 },
	},
	clips = require(script.Clips),
	motion = require(script.Motion),
	turns = require(script.Turns),
}
