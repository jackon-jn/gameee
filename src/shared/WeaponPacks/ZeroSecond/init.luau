--!strict
-- Zero Second: a katana that cuts in stopped time. A cut hangs in the air first and lands when time moves on again; the
-- sixth blow stops everything, leaves ten cuts hanging and lets all ten land at once (docs/anims/zerosecond.md). Looks
-- and sounds: Client.WeaponPacks.ZeroSecond.
return {
	style = {
		name = "Zero Second",
		kind = "ZeroSecond",
		class = "Katana",
		moves = { "ZeroSecond1", "ZeroSecond2", "ZeroSecond3", "ZeroSecond4", "ZeroSecond5", "ZeroSecond6" },
		reach = 6.1,
		tier = 10,
		glow = Color3.fromRGB(150, 235, 255),
		deep = Color3.fromRGB(16, 30, 66),
	},
	powers = {
		passives = {
			{ "dot", "Owed Wounds", "Late Cut", 0.2, 2 },
			{ "haste", "Between Two Ticks", 0.04, 2.5 },
			{ "execute", "Out of Time", 0.3, 0.2 },
		} :: { { any } },
		burst = {
			name = "Zero",
			text = "Five blows borrow time. The sixth stops it: you vanish, the enemy stands frozen, ten cuts hang around them, and when your blade clicks home all ten land",
			every = 6,
			power = 1.5,
			drain = 0,
			-- silence while the cuts are placed, then nine beats and the last blow within a third of a second
			storm = {
				radius = 11,
				delay = 1.45,
				blast = 8,
				held = "still",
				beats = { 1.13, 1.165, 1.2, 1.235, 1.27, 1.305, 1.34, 1.375, 1.41 },
			},
		},
	},
	body = {
		stance = "ZeroSecondIdle",
		block = "ZeroSecondBlock",
		-- seconds are read off the speed of the blade's tip, which scripts/retarget.py prints
		moves = {
			ZeroSecond1 = { body = "ZeroSecond1", trail = { 0.1, 0.32 }, hit = 0.2, gap = 0.3, step = 3, power = 1 },
			ZeroSecond2 = { body = "ZeroSecond2", trail = { 0.1, 0.36 }, hit = 0.26, gap = 0.46, step = 3, power = 1 },
			ZeroSecond3 = { body = "ZeroSecond3", trail = { 0.14, 0.3 }, hit = 0.22, gap = 0.5, step = 7, power = 1.15 },
			ZeroSecond4 = {
				body = "ZeroSecond4",
				trail = { 0.14, 0.42 },
				hit = 0.22,
				more = { { 0.31, 0.42, 0.36 } },
				gap = 0.62,
				step = 4,
				power = 1.25,
			},
			ZeroSecond5 = {
				body = "ZeroSecond5",
				trail = { 0.18, 0.45 },
				hit = 0.28,
				gap = 0.66,
				step = 6,
				power = 1.25,
			},
			ZeroSecond6 = {
				body = "ZeroSecond6",
				trail = { 0.13, 0.36 },
				hit = 0.22,
				gap = 2.05,
				done = 2.15,
				step = 3,
				power = 0.6,
			},
		},
	},
	block = { name = "Held Breath", through = 0.15, cost = 23, perfect = 0.26, push = 6 },
	-- lowest y, highest y, then the left and right edge of six even slices: the same numbers as art/zerosecond/clips.json
	guard = { outline = { -2.24, 6.2, -0.2, 0.2, -0.3, 0.4, -0.6, 0.7, -0.4, 0.22, -0.31, 0.13, -0.5, -0.02 } },
	clips = require(script.Clips),
	motion = require(script.Motion),
	turns = require(script.Turns),
}
