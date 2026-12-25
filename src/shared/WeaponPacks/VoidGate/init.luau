--!strict
-- The Void Gate: a scythe whose blade takes doors. It swings into one hole in space and comes out of another behind the
-- enemy; the sixth blow opens doors all round (docs/anims/voidgate.md). Seconds are read off the clips: `trail` is where
-- the blade is fast, `hit` where it passes in front.
return {
	style = {
		name = "Void Gate",
		kind = "VoidGate",
		class = "Scythe",
		moves = {
			"VoidGateReap",
			"VoidGateReturn",
			"VoidGateHook",
			"VoidGateWheel",
			"VoidGateGallows",
			"VoidGateDoors",
		},
		reach = 5.9,
		tier = 10,
		glow = Color3.new(0.25, 0.9, 0.85),
		deep = Color3.new(0.05, 0.06, 0.2),
	},
	powers = {
		passives = {
			{ "splash", "Second Door", 0.3 },
			{ "execute", "Last Door", 0.3, 0.4 },
			{ "haste", "Short Way", 0.05, 3 },
		} :: { { any } },
		burst = {
			name = "All Doors",
			text = "Five hits open the eye of the scythe. The sixth opens doors all round your enemy and holds them there, and the blade comes out of every one",
			every = 6,
			power = 1.6,
			drain = 0,
			storm = { radius = 13, delay = 1.1, blast = 10, held = "still", beats = { 0.45, 0.65, 0.85 } },
		},
	},
	body = {
		stance = "VoidGateStand",
		block = "VoidGateGuard",
		moves = {
			VoidGateReap = {
				body = "VoidGateReap",
				trail = { 0.22, 0.46 },
				hit = 0.36,
				gap = 0.64,
				step = 4,
				power = 0.9,
			},
			VoidGateReturn = {
				body = "VoidGateReturn",
				trail = { 0.26, 0.46 },
				hit = 0.37,
				gap = 0.56,
				step = 3,
				power = 0.8,
			},
			VoidGateHook = {
				body = "VoidGateHook",
				trail = { 0.32, 0.52 },
				hit = 0.42,
				gap = 0.74,
				step = 4,
				power = 1,
			},
			VoidGateWheel = {
				body = "VoidGateWheel",
				trail = { 0.28, 0.54 },
				hit = 0.42,
				gap = 0.68,
				step = 4,
				power = 0.9,
				shape = "round",
			},
			VoidGateGallows = {
				body = "VoidGateGallows",
				trail = { 0.48, 0.68 },
				hit = 0.6,
				gap = 0.98,
				step = 6,
				power = 1.2,
				slam = true,
			},
			VoidGateDoors = {
				body = "VoidGateDoors",
				trail = { 0.04, 0.36 },
				hit = 0.22,
				gap = 2,
				done = 2.1,
				step = 2,
				power = 0.5,
				shape = "round",
			},
		},
	},
	block = { name = "Closed Eye", through = 0.12, cost = 22, perfect = 0.22, push = 8 },
	guard = {
		outline = { -3.2, 5.9, -0.86, 0.22, -0.13, 0.13, -0.13, 0.13, -0.91, 2.84, -1.18, 2.84, -1.19, 2.44 },
		deep = { 0.2, 0.15, 0.15, 0.2, 0.42, 0.2 },
	},
	clips = require(script.Clips),
	motion = require(script.Motion),
	turns = require(script.Turns),
}
