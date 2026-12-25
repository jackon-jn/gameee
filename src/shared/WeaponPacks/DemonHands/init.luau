--!strict
-- Demon Hands: two big demon arms stand behind the wielder's shoulders and repeat every punch; a full combo ends in a
-- storm of a hundred fists. Parts of a weapon pack: Shared.WeaponPacks, docs/WEAPON-PACKS.md; the design:
-- docs/anims/demonhands.md.

return {
	style = {
		name = "Demon Hands",
		kind = "DemonHands",
		class = "Gauntlets",
		moves = { "DemonHands1", "DemonHands2", "DemonHands3", "DemonHands4", "DemonHands5", "DemonHands6" },
		reach = 7,
		tier = 10,
		glow = Color3.fromRGB(232, 38, 63),
		deep = Color3.fromRGB(58, 8, 22),
	},
	powers = {
		passives = {
			{ "ramp", "Echoing Fists", 0.04, 5 },
			{ "splash", "Second Pair of Hands", 0.3 },
			{ "leech", "Demon's Share", 0.05 },
		} :: { { any } },
		burst = {
			name = "Storm of a Hundred Fists",
			text = "A demon hand holds the target while a hundred fists fall on it",
			every = 6,
			power = 2,
			drain = 0,
			storm = {
				radius = 12,
				delay = 1.3, -- the time until the giant fist
				blast = 8,
				held = "still", -- the hand that bursts from the ground keeps hold of them
				beats = { 0.4, 0.57, 0.72, 0.9 }, -- where the wielder's own four punches fall
			},
		},
	},
	body = {
		stance = "DemonHandsIdle",
		block = "DemonHandsBlock",
		-- seconds are read off the way of both fists, which art/demonhands/fix.py prints
		moves = {
			DemonHands1 = {
				body = "DemonHands1",
				left = true,
				trail = { 0.09, 0.2 },
				hit = 0.16,
				gap = 0.3,
				step = 3,
				power = 1,
				shape = "thrust",
			},
			DemonHands2 = {
				body = "DemonHands2",
				trail = { 0.08, 0.22 },
				hit = 0.16,
				gap = 0.36,
				step = 3,
				power = 1,
				shape = "thrust",
			},
			DemonHands3 = {
				body = "DemonHands3",
				trail = { 0.18, 0.36 },
				hit = 0.3,
				gap = 0.62,
				step = 7,
				power = 1.1,
				shape = "round",
			},
			DemonHands4 = {
				body = "DemonHands4",
				left = true,
				trail = { 0.12, 0.3 },
				hit = 0.23,
				gap = 0.42,
				step = 3,
				power = 1,
			},
			DemonHands5 = {
				body = "DemonHands5",
				trail = { 0.4, 0.56 },
				hit = 0.52,
				gap = 0.86,
				step = 6,
				power = 1.2,
				slam = true,
			},
			DemonHands6 = {
				body = "DemonHands6",
				trail = { 0.08, 0.2 },
				hit = 0.15,
				gap = 1.95,
				done = 2.05,
				step = 3,
				power = 0.45,
				shape = "thrust",
			},
		},
	},
	block = { name = "Demon Gate", through = 0.12, cost = 24, perfect = 0.26, push = 9 },
	guard = {
		-- only the fist itself: a worn thing cannot be turned away from its own arm
		outline = { 0.3, 0.6, -0.08, 0.08, -0.08, 0.08, -0.08, 0.08, -0.08, 0.08, -0.08, 0.08, -0.08, 0.08 },
	},
	clips = require(script.Clips),
	motion = require(script.Motion),
	turns = require(script.Turns),
}
