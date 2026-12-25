--!strict
-- The Clockwork Titan: a gold machine for a hammer. Every hit winds its gears up, and the fifth blow lets the whole
-- machine loose (docs/anims/clockworktitan.md). Seconds are read off the clips: `trail` is where the head is fast,
-- `hit` where it passes in front.
return {
	style = {
		name = "Clockwork Titan",
		kind = "ClockworkTitan",
		class = "Warhammer",
		moves = {
			"ClockworkTitanSide",
			"ClockworkTitanRam",
			"ClockworkTitanWheel",
			"ClockworkTitanLift",
			"ClockworkTitanFall",
		},
		reach = 5.4,
		tier = 10,
		pull = 24,
		glow = Color3.fromRGB(255, 190, 70),
		deep = Color3.fromRGB(58, 107, 255),
	},
	powers = {
		passives = {
			{ "haste", "Overdrive", 0.04 },
			{ "splash", "Shrapnel", 0.3 },
			{ "leech", "Perpetual Motion", 0.06 },
		} :: { { any } },
		burst = {
			name = "Titan Press",
			text = "Four hits wind the machine up. The fifth plants it: two great gears rise and grind everyone near into the middle, then the rocket fires and drives the hammer home",
			every = 5,
			power = 1.7,
			drain = 0,
			storm = { radius = 15, delay = 1.2, blast = 12, held = "middle", beats = { 0.35, 0.6, 0.85 } },
		},
	},
	body = {
		stance = "ClockworkTitanIdle",
		block = "ClockworkTitanBlock",
		moves = {
			ClockworkTitanSide = {
				body = "ClockworkTitanSide",
				trail = { 0.42, 0.68 },
				hit = 0.55,
				gap = 0.84,
				step = 5,
				power = 1,
			},
			ClockworkTitanRam = {
				body = "ClockworkTitanRam",
				trail = { 0.2, 0.36 },
				hit = 0.29,
				gap = 0.6,
				step = 8,
				power = 0.9,
			},
			ClockworkTitanWheel = {
				body = "ClockworkTitanWheel",
				trail = { 0.28, 0.82 },
				hit = 0.72,
				gap = 1,
				step = 4,
				power = 1.2,
				shape = "round",
			},
			ClockworkTitanLift = {
				body = "ClockworkTitanLift",
				trail = { 0.24, 0.44 },
				hit = 0.32,
				gap = 0.74,
				step = 5,
				power = 1.1,
			},
			ClockworkTitanFall = {
				body = "ClockworkTitanFall",
				trail = { 0.62, 0.85 },
				hit = 0.82,
				gap = 1.5,
				step = 6,
				power = 1.4,
				slam = true,
			},
		},
	},
	block = { name = "Deadlock", through = 0.05, cost = 24, perfect = 0.18, push = 7 },
	guard = {
		outline = { -2.66, 5.02, -0.3, 0.3, -0.2, 0.2, -0.2, 0.2, -1.6, 2.1, -2.7, 2, -1, 2.4 },
		deep = { 0.3, 0.2, 0.2, 0.7, 0.82, 0.8 },
	},
	clips = require(script.Clips),
	motion = require(script.Motion),
	turns = require(script.Turns),
}
