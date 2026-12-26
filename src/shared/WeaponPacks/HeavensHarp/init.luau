--!strict
-- Heaven's Harp: a bow strung like a harp. Every shot is the next harmonic of one string, and the sixth is a chord that
-- stands up as a wall of sound (docs/anims/heavensharp.md). Looks and sounds: Client.WeaponPacks.HeavensHarp.
return {
	style = {
		name = "Heaven's Harp",
		kind = "HeavensHarp",
		class = "Bow",
		moves = { "HeavensHarp1", "HeavensHarp2", "HeavensHarp3", "HeavensHarp4", "HeavensHarp5", "HeavensHarp6" },
		reach = 5,
		tier = 10,
		ranged = true,
		glow = Color3.fromRGB(63, 224, 240),
		deep = Color3.fromRGB(11, 90, 120),
	},
	powers = {
		passives = {
			{ "dot", "Sympathetic String", "Ringing", 0.25, 3 },
			{ "ramp", "Crescendo", 0.05 },
			{ "splash", "Overtone", 0.25 },
		} :: { { any } },
		burst = {
			name = "The Last Chord",
			text = "Five shots climb the scale. The sixth strikes the chord: strings of the great harp stand up round the enemy and hold them while they are plucked, and then the whole sound rolls over them as a wall",
			every = 6,
			power = 2,
			drain = 0,
			-- the strings are plucked three times, then the wall arrives
			storm = { radius = 12, delay = 1.35, blast = 10, held = "still", beats = { 0.4, 0.65, 0.9 } },
		},
	},
	body = {
		stance = "HeavensHarpIdle",
		block = "HeavensHarpBlock",
		-- `hit` is the moment the string is let go, as planned in art/heavensharp/clips.json
		moves = {
			HeavensHarp1 = {
				body = "HeavensHarp1",
				trail = { 0.18, 0.3 },
				shape = "shot",
				shot = { speed = 180 },
				hit = 0.28,
				gap = 0.46,
				step = 0,
				power = 1,
			},
			HeavensHarp2 = {
				body = "HeavensHarp2",
				trail = { 0.2, 0.34 },
				shape = "shot",
				shot = { speed = 210 },
				hit = 0.3,
				gap = 0.52,
				step = 6,
				power = 1.1,
			},
			HeavensHarp3 = {
				body = "HeavensHarp3",
				trail = { 0.4, 0.5 },
				shape = "shot",
				shot = { speed = 180 },
				hit = 0.48,
				more = { { 0.6, 0.7, 0.68 } },
				gap = 0.78,
				step = 2,
				power = 1.2,
			},
			HeavensHarp4 = {
				body = "HeavensHarp4",
				trail = { 0.4, 0.54 },
				shape = "shot",
				shot = { speed = 210 },
				hit = 0.5,
				gap = 0.84,
				step = -4,
				power = 1.2,
			},
			HeavensHarp5 = {
				body = "HeavensHarp5",
				trail = { 0.66, 0.82 },
				shape = "shot",
				hit = 0.78,
				gap = 1.08,
				step = 3,
				power = 1.35,
				slam = true,
			},
			HeavensHarp6 = {
				body = "HeavensHarp6",
				trail = { 1.05, 1.26 },
				shape = "shot",
				hit = 1.22,
				gap = 1.8,
				done = 1.95,
				step = 0,
				power = 0.6,
			},
		},
	},
	block = { name = "Muted Strings", through = 0.15, cost = 22, perfect = 0.26, push = 7 },
	-- lowest y, highest y, then the left and right edge of six even slices of what the right hand wears: the same
	-- numbers as art/heavensharp/clips.json
	guard = { outline = { -0.2, 0.3, -0.2, 0.2, -0.2, 0.2, -0.2, 0.2, -0.2, 0.2, -0.2, 0.2, -0.2, 0.2 } },
	clips = require(script.Clips),
	motion = require(script.Motion),
	turns = require(script.Turns),
}
