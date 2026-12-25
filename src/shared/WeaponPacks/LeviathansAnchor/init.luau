--!strict
-- Leviathan's Anchor: a ship's anchor on a hilt, joined by a chain, that brings the sea along in every swing. The third
-- blow is thrown and drags everyone back; the fifth lets the beast out (docs/anims/leviathansanchor.md). Seconds are read
-- off the clips: `trail` is where the head is fast, `hit` where it passes in front.
return {
	style = {
		name = "Leviathan's Anchor",
		kind = "LeviathansAnchor",
		class = "Greatsword",
		moves = {
			"LeviathansAnchorHeave",
			"LeviathansAnchorSweep",
			"LeviathansAnchorCast",
			"LeviathansAnchorMaelstrom",
			"LeviathansAnchorBreach",
		},
		reach = 6.6,
		tier = 10,
		pull = 60,
		glow = Color3.fromRGB(150, 226, 232),
		deep = Color3.fromRGB(10, 74, 102),
	},
	powers = {
		passives = {
			{ "splash", "Ground Swell", 0.3 },
			{ "dot", "Drowning", "Drowning", 0.25, 3 },
			{ "ramp", "Rising Tide", 0.06 },
		} :: { { any } },
		burst = {
			name = "The Beast Below",
			text = "Four hits raise the tide. The fifth lets the anchor down: a wave rises beside you with the leviathan in it, and both come down on everyone it holds",
			every = 5,
			power = 1.7,
			drain = 0,
			storm = { radius = 14, delay = 1.3, blast = 10, held = "middle", beats = { 0.35, 0.8 } },
		},
	},
	body = {
		stance = "LeviathansAnchorIdle",
		block = "LeviathansAnchorBlock",
		moves = {
			LeviathansAnchorHeave = {
				body = "LeviathansAnchorHeave",
				trail = { 0.18, 0.36 },
				hit = 0.27,
				gap = 0.6,
				step = 4,
				power = 0.9,
			},
			LeviathansAnchorSweep = {
				body = "LeviathansAnchorSweep",
				trail = { 0.3, 0.68 },
				hit = 0.47,
				gap = 0.82,
				step = 5,
				power = 1,
			},
			LeviathansAnchorCast = { -- the anchor leaves the hilt: the blow reaches as far as the chain
				body = "LeviathansAnchorCast",
				trail = { 0.28, 0.56 },
				hit = 0.52,
				gap = 1.02,
				step = 2,
				power = 1.1,
				box = { 5, 7, 20, 10 },
			},
			LeviathansAnchorMaelstrom = {
				body = "LeviathansAnchorMaelstrom",
				trail = { 0.15, 0.8 },
				hit = 0.42,
				gap = 0.96,
				step = 3,
				power = 1.2,
				shape = "round",
			},
			LeviathansAnchorBreach = {
				body = "LeviathansAnchorBreach",
				trail = { 0.6, 0.86 },
				hit = 0.8,
				gap = 1.4,
				done = 1.5,
				step = 4,
				power = 1.4,
				slam = true,
			},
		},
	},
	block = { name = "Breakwater", through = 0.06, cost = 22, perfect = 0.16, push = 8 },
	guard = {
		outline = { -2.63, 6.62, -0.6, 0.6, -0.33, 0.34, -1.6, 1.6, -1.78, 1.78, -1.84, 1.83, -1.29, 1.29 },
		deep = { 0.24, 0.3, 0.47, 0.17, 0.32, 0.28 },
	},
	clips = require(script.Clips),
	motion = require(script.Motion),
	turns = require(script.Turns),
}
