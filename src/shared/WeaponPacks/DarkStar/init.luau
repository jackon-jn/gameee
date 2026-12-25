--!strict
-- The Dark Star: a black hole caught in a hammer. Everything falls towards the head, and the fifth blow lets the hole
-- out (docs/anims/darkstar.md). Seconds are read off the clips: `trail` is where the head is fast, `hit` where it passes
-- in front.
return {
	style = {
		name = "Dark Star",
		kind = "DarkStar",
		class = "Warhammer",
		moves = {
			"DarkStarScoop",
			"DarkStarSide",
			"DarkStarRound",
			"DarkStarLeap",
			"DarkStarCollapse",
		},
		reach = 5.3,
		tier = 10,
		pull = 30,
		glow = Color3.fromRGB(255, 190, 70),
		deep = Color3.fromRGB(120, 30, 190),
	},
	powers = {
		passives = {
			{ "splash", "Tidal Force", 0.3 },
			{ "ramp", "Accretion", 0.06 },
			{ "execute", "Event Horizon", 0.3, 0.25 },
		} :: { { any } },
		burst = {
			name = "Stellar Collapse",
			text = "Four hits feed the hole in the head. The fifth lets it out: it drags everyone near into its middle, shrinks to a single star and explodes",
			every = 5,
			power = 1.7,
			drain = 0,
			storm = { radius = 16, delay = 1.45, blast = 12, held = "middle", beats = { 0.35, 0.7, 1.05 } },
		},
	},
	body = {
		stance = "DarkStarIdle",
		block = "DarkStarBlock",
		moves = {
			DarkStarScoop = {
				body = "DarkStarScoop",
				trail = { 0.2, 0.42 },
				hit = 0.27,
				gap = 0.6,
				step = 4,
				power = 0.9,
			},
			DarkStarSide = {
				body = "DarkStarSide",
				trail = { 0.42, 0.64 },
				hit = 0.58,
				gap = 0.84,
				step = 5,
				power = 1,
			},
			DarkStarRound = {
				body = "DarkStarRound",
				trail = { 0.5, 0.84 },
				hit = 0.71,
				gap = 1,
				step = 4,
				power = 1.1,
				shape = "round",
			},
			DarkStarLeap = {
				body = "DarkStarLeap",
				trail = { 0.43, 0.57 },
				hit = 0.54,
				gap = 0.86,
				step = 7,
				power = 1.3,
				slam = true,
			},
			DarkStarCollapse = {
				body = "DarkStarCollapse",
				trail = { 0.86, 1.02 },
				hit = 0.99,
				gap = 1.5,
				done = 1.6,
				step = 4,
				power = 1.4,
				slam = true,
			},
		},
	},
	block = { name = "Event Horizon", through = 0.05, cost = 24, perfect = 0.18, push = 6 },
	guard = {
		outline = { -2.64, 5.21, -0.19, 0.32, -0.19, 0.19, -0.19, 0.19, -1.3, 2.1, -2.2, 2.18, -1.5, 2 },
		deep = { 0.28, 0.19, 0.19, 0.93, 0.93, 0.5 },
	},
	clips = require(script.Clips),
	motion = require(script.Motion),
	turns = require(script.Turns),
}
