--!strict
-- The Magma Heart: a volcano in an axe. The stone skin cracks and heats with each hit, and the sixth blow splits the
-- ground (docs/anims/magmaheart.md). Seconds are read off the clips: `trail` is where the head is fast, `hit` where it
-- passes in front.
return {
	style = {
		name = "Magma Heart",
		kind = "MagmaHeart",
		class = "Axe",
		moves = {
			"MagmaHeartHew",
			"MagmaHeartReap",
			"MagmaHeartRise",
			"MagmaHeartSplit",
			"MagmaHeartWheel",
			"MagmaHeartErupt",
		},
		reach = 5.5,
		tier = 10,
		glow = Color3.new(1, 0.45, 0.1),
		deep = Color3.new(0.45, 0.07, 0.02),
	},
	powers = {
		passives = {
			{ "ramp", "Running Hot", 0.06 },
			{ "dot", "Cinder Veins", "Molten", 0.3, 3 },
			{ "splash", "Lava Spatter", 0.3 },
		} :: { { any } },
		burst = {
			name = "Heart of the Mountain",
			text = "Five hits crack the stone skin open. The sixth splits the ground: whoever stands on it is held fast in the cracks until the lava shoots up",
			every = 6,
			power = 1.4,
			drain = 0,
			storm = { radius = 13, delay = 1.25, blast = 12, held = "still", beats = { 0.35, 0.8 } },
		},
	},
	body = {
		stance = "MagmaHeartStand",
		block = "MagmaHeartGuard",
		moves = {
			MagmaHeartHew = {
				body = "MagmaHeartHew",
				trail = { 0.3, 0.55 },
				hit = 0.42,
				gap = 0.68,
				step = 5,
				power = 0.9,
			},
			MagmaHeartReap = {
				body = "MagmaHeartReap",
				trail = { 0.24, 0.62 },
				hit = 0.4,
				gap = 0.76,
				step = 3,
				power = 0.8,
			},
			MagmaHeartRise = {
				body = "MagmaHeartRise",
				trail = { 0.22, 0.5 },
				hit = 0.37,
				gap = 0.72,
				step = 4,
				power = 0.8,
			},
			MagmaHeartSplit = {
				body = "MagmaHeartSplit",
				trail = { 0.38, 0.62 },
				hit = 0.55,
				gap = 0.86,
				step = 5,
				power = 1.1,
				slam = true,
			},
			MagmaHeartWheel = {
				body = "MagmaHeartWheel",
				trail = { 0.26, 0.62 },
				hit = 0.43,
				gap = 0.9,
				step = 4,
				power = 0.9,
				shape = "round",
			},
			MagmaHeartErupt = {
				body = "MagmaHeartErupt",
				trail = { 0.5, 0.68 },
				hit = 0.64,
				gap = 1.3,
				done = 1.4,
				step = 7,
				power = 1.2,
				slam = true,
			},
		},
	},
	block = { name = "Basalt", through = 0.1, cost = 22, perfect = 0.2, push = 12 },
	guard = {
		outline = { -2.22, 5.49, -0.23, 0.23, -0.23, 0.23, -0.3, 0.3, -0.9, 2.15, -0.9, 2.28, -0.3, 1.9 },
		deep = { 0.23, 0.23, 0.3, 0.35, 0.33, 0.2 },
	},
	clips = require(script.Clips),
	motion = require(script.Motion),
	turns = require(script.Turns),
}
