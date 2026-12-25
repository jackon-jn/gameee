--!strict
-- The Glass Rose: two daggers of rose-coloured glass on thorned stems. Every stab leaves a glass rose in the wound, and
-- the seventh blow makes them all bloom and break at once (docs/anims/glassrose.md). Looks and sounds:
-- Client.WeaponPacks.GlassRose.
return {
	style = {
		name = "Glass Rose",
		kind = "GlassRose",
		class = "Daggers",
		moves = {
			"GlassRose1",
			"GlassRose2",
			"GlassRose3",
			"GlassRose4",
			"GlassRose5",
			"GlassRose6",
			"GlassRose7",
		},
		reach = 4,
		tier = 10,
		glow = Color3.fromRGB(255, 128, 160),
		deep = Color3.fromRGB(94, 9, 42),
	},
	powers = {
		passives = {
			{ "dot", "Rooted Thorn", "Glass Roses", 0.25, 3 },
			{ "ramp", "Every Rose Cuts", 0.05, 5 },
			{ "haste", "Quick Bloom", 0.05, 3 },
		} :: { { any } },
		burst = {
			name = "Full Bloom",
			text = "Six blows plant glass roses in the enemy. The seventh drives both daggers into the ground: stems race out, bind everyone near, bloom into one great rose around them, and all of it breaks at once",
			every = 7,
			power = 2,
			drain = 0,
			-- the daggers are in the ground at 0.45, the thorns bite three times, and the arms rip the rose apart
			storm = { radius = 12, delay = 1.25, blast = 8, held = "still", beats = { 0.62, 0.8, 1 } },
		},
	},
	body = {
		stance = "GlassRoseIdle",
		block = "GlassRoseBlock",
		-- seconds are read off the way of both hands in Motion.luau
		moves = {
			-- a jab of the left hand
			GlassRose1 = {
				body = "GlassRose1",
				left = true,
				trail = { 0.08, 0.24 },
				hit = 0.18,
				gap = 0.3,
				step = 3,
				power = 1.1,
				shape = "thrust",
			},
			-- the right one crosses it
			GlassRose2 = {
				body = "GlassRose2",
				trail = { 0.1, 0.27 },
				hit = 0.22,
				gap = 0.36,
				step = 3,
				power = 1.15,
				shape = "thrust",
			},
			-- from a deep crouch: up under the ribs, then a low sweep outward
			GlassRose3 = {
				body = "GlassRose3",
				trail = { 0.08, 0.26 },
				hit = 0.19,
				more = { { 0.42, 0.6, 0.52 } },
				gap = 0.62,
				step = 3,
				power = 1.2,
				shape = "thrust",
			},
			-- three stabs while walking forward: left, right, left
			GlassRose4 = {
				body = "GlassRose4",
				left = true,
				trail = { 0.08, 0.21 },
				hit = 0.17,
				more = { { 0.36, 0.5, 0.45 }, { 0.6, 0.73, 0.69, -1 } },
				gap = 0.72,
				step = 5,
				power = 1.25,
				shape = "thrust",
			},
			-- both arms crossed, then ripped open
			GlassRose5 = {
				body = "GlassRose5",
				trail = { 0.12, 0.27 },
				hit = 0.21,
				gap = 0.42,
				step = 4,
				power = 1.3,
			},
			-- the whole body behind one long stab
			GlassRose6 = {
				body = "GlassRose6",
				trail = { 0.12, 0.38 },
				hit = 0.3,
				gap = 0.58,
				step = 9,
				power = 1.55,
				shape = "thrust",
			},
			-- a leap, both daggers into the ground, and the arms rip up what grew
			GlassRose7 = {
				body = "GlassRose7",
				trail = { 0.28, 0.44 },
				hit = 0.4,
				gap = 1.85,
				done = 1.9,
				step = 4,
				power = 0.45,
			},
		},
	},
	block = { name = "Rose Window", through = 0.15, cost = 22, perfect = 0.26, push = 6 },
	-- lowest y, highest y, then the left and right edge of six even slices: the same numbers as art/glassrose/clips.json
	guard = { outline = { -0.71, 2.4, -0.3, 0.11, -0.3, 0.4, -0.4, 0.48, -0.26, 0.22, -0.11, 0.18, 0.01, 0.12 } },
	clips = require(script.Clips),
	motion = require(script.Motion),
	turns = require(script.Turns),
}
