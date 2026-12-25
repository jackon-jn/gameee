--!strict
-- The Fate Cards: a fortune teller's book that floats over the left hand. Every blow throws one of its five golden cards,
-- every card that finds somebody turns one face up, and the sixth blow lays a card as high as a house on the target
-- (docs/anims/fatecards.md).
return {
	style = {
		name = "Fate Cards",
		kind = "FateCards",
		class = "Book",
		moves = { "FateCards1", "FateCards2", "FateCards3", "FateCards4", "FateCards5", "FateCards6" },
		reach = 1.1,
		tier = 10,
		glow = Color3.fromRGB(255, 196, 92),
		deep = Color3.fromRGB(24, 20, 58),
		ranged = true,
	},
	powers = {
		passives = {
			{ "splash", "Crossed Fates", 0.25 },
			{ "execute", "The Tower", 0.3, 0.5 },
			{ "haste", "Quick Shuffle", 0.05, 3 },
		} :: { { any } },
		burst = {
			name = "The Last Card",
			text = "Five hits turn five cards face up. The sixth deals the last one: everyone it is laid for is rooted, and a card as high as a house falls on them",
			every = 6,
			power = 1.95,
			drain = 0,
			storm = { radius = 10, delay = 1.1, blast = 8, held = "still" },
		},
	},
	body = {
		stance = "FateCardsIdle",
		block = "FateCardsBlock",
		moves = {
			FateCards1 = { body = "FateCardsFlick", trail = { 0.22, 0.5 }, hit = 0.42, gap = 0.52, step = 0, power = 1 },
			FateCards2 = {
				body = "FateCardsBackhand",
				trail = { 0.18, 0.4 },
				hit = 0.3,
				gap = 0.46,
				step = 0,
				power = 1,
			},
			FateCards3 = {
				body = "FateCardsOverhand",
				trail = { 0.24, 0.5 },
				hit = 0.4,
				gap = 0.66,
				step = 0,
				power = 1.25,
				shape = "thrust",
			},
			FateCards4 = { body = "FateCardsHook", trail = { 0.14, 0.4 }, hit = 0.33, gap = 0.48, step = 0, power = 1 },
			FateCards5 = {
				body = "FateCardsLeap",
				trail = { 0.3, 0.65 },
				hit = 0.5,
				gap = 0.84,
				step = 0,
				power = 1.35,
				slam = true,
			},
			FateCards6 = {
				body = "FateCardsLast",
				trail = { 0.1, 0.62 },
				hit = 0.32,
				gap = 1.85,
				done = 1.9,
				step = 0,
				power = 0.7,
				shape = "thrust",
			},
		},
	},
	block = { name = "Pick a Card", through = 0.15, cost = 22, perfect = 0.26, push = 6 },
	guard = {
		outline = { -0.15, 1.12, -0.36, 0.36, -0.36, 0.36, -0.36, 0.36, -0.36, 0.36, -0.36, 0.36, -0.36, 0.36 },
	},
	clips = require(script.Clips),
	motion = require(script.Motion),
	turns = require(script.Turns),
}
