-- The fighting styles: one per weapon type, turned into clips by scripts/style_solve.luau (docs/anims/styles.md).
-- tempo = seconds of wind-up, blow and recovery. A cut swings the blade from `from` to `to` degrees (0 = straight
-- ahead, + = to the right or, with a tilt, up) on a plane tilted `tilt` degrees. `spin`, `lift` and `flip` move the whole
-- body; `ending` is the pose a fighter settles into when the player stops clicking (a click cuts it short); `step` is how far the blow carries the fighter; `power` scales its damage; `slow` stretches its timing.

local function cut(tilt, from, to, more)
	local s = { kind = "slash", tilt = tilt, from = from, to = to }
	for k, v in more or {} do
		s[k] = v
	end
	return s
end

local function stab(more)
	local s = { kind = "thrust" }
	for k, v in more or {} do
		s[k] = v
	end
	return s
end

local function poses(list, more)
	local s = { kind = "pose", poses = list }
	for k, v in more or {} do
		s[k] = v
	end
	return s
end

local function move(strokes, more)
	local m = { strokes = strokes }
	for k, v in more or {} do
		m[k] = v
	end
	return m
end

-- An archer's shot: side on, the string hand drawn back level with the cheek, then flung open.
local function draw(more)
	return poses({
		{ hand = { 0.35, 0.02, 0.35 }, left = { -0.12, 0.04, -1 }, leftEdge = { 0, 0.9, -0.3 }, twist = -62, lean = 2 },
		{ hand = { 0.6, 0.02, 0.6 }, left = { -0.1, 0.06, -1 }, leftEdge = { 0, 0.9, -0.3 }, twist = -66, lean = -3 },
		{ hand = { 0.85, -0.25, 0.7 }, left = { -0.14, 0.12, -1 }, leftEdge = { 0, 0.9, -0.3 }, twist = -58, lean = 0 },
	}, more)
end

-- The cuts every bladed style shares; each style picks and re-times what suits it.
local down = cut(38, 125, -105) -- high right to low left
local back = cut(-24, -118, 108) -- high left to low right
local level = cut(6, 128, -118)
local rise = cut(-52, 118, -112) -- low right to high left
local riseBack = cut(52, -118, 108) -- low left to high right
local over = cut(88, 150, -58)

local ROUND = { shape = "round", power = 1.2, step = 4 }
local function round(more)
	local out = table.clone(ROUND)
	for k, v in more do
		out[k] = v
	end
	return out
end

return {
	Sword = {
		tempo = { 0.1, 0.17, 0.26 },
		block = {
			hand = { 0.55, 0.3, -0.8 },
			blade = { -0.8, 0.6, -0.15 },
			edge = { 0, 0, -1 },
			left = { 20, 24, 0 },
			st = 20,
			twist = -10,
		},
		idle = {
			hand = { 0.55, -0.85, -0.2 },
			blade = { 0.35, 0.22, -0.91 },
			left = { 6, 14, 0 },
			st = 14,
			twist = -14,
		},
		-- the blade flicked out to the side, the free arm back
		ending = {
			hand = { 0.85, -0.45, -0.1 },
			blade = { 0.82, -0.1, -0.55 },
			left = { -28, 24, 0 },
			st = 26,
			twist = -26,
			lean = 4,
		},
		run = { hand = { 0.4, -0.9, 0.25 }, blade = { 0.5, 0.12, 0.86 }, left = { 0, 8, 0 } },
		swing = 10,
		moves = {
			down = move({ down }),
			back = move({ back }),
			level = move({ level }, { step = 3 }),
			rise = move({ rise }),
			riseBack = move({ riseBack }),
			over = move({ over }, { power = 1.2, slow = 1.15 }),
			stab = move({ stab() }, { shape = "thrust", step = 4 }),
			lunge = move({ stab({ st = 44, body = 1.2 }) }, { shape = "thrust", step = 9, power = 1.3, slow = 1.2 }),
			cross = move({ down, cut(-38, -125, 105) }, { power = 1.25, step = 4 }),
			spin = move({ cut(4, 118, 40, { time = 2.1, body = 0.6 }) }, round({ spin = 360 })),
			spinRise = move({ cut(-40, 115, -110, { time = 1.7, body = 0.7 }) }, round({ spin = 360, lift = 1.6 })),
			flurry = move(
				{ stab({ time = 0.55 }), stab({ time = 0.55, height = 0.2 }), stab({ time = 0.6, height = -0.25 }) },
				{ shape = "thrust", power = 1.2, step = 3 }
			),
			leap = move(
				{ cut(86, 155, -62, { time = 1.5, st = 40 }) },
				{ lift = 3.4, step = 8, power = 1.45, slow = 1.5, slam = true, shape = "round" }
			),
			flip = move(
				{ cut(84, 150, -65, { time = 2.1, st = 40 }) },
				{ lift = 4, flip = 360, step = 9, power = 1.55, slow = 1.6, slam = true, shape = "round" }
			),
			storm = move({
				cut(35, 125, -110, { time = 0.75 }),
				cut(-30, -120, 110, { time = 0.75 }),
				cut(-55, 118, -112, { time = 0.75 }),
				cut(8, -122, 118, { time = 0.75 }),
			}, { power = 1.35, step = 5 }),
			-- the black sun: three cuts, each faster, that wind into a full turn
			eclipse = move({
				cut(30, 125, -112, { time = 0.7 }),
				cut(-8, -122, 118, { time = 0.7 }),
				cut(2, 124, -118, { time = 1.4, body = 0.8 }),
			}, round({ spin = 720, lift = 1.8, power = 1.5, step = 5, slow = 1.15 })),
			-- the last blow of the best sword: up into the air, a hanging moment, and the sky comes down
			skyfall = move({
				cut(-70, 118, -128, { time = 0.9, st = 30 }),
				cut(87, 158, -68, { time = 1.3, wait = 5.2, st = 48 }),
			}, { lift = 6, flip = 360, step = 9, power = 2, slow = 1.35, slam = true, shape = "round" }),
			-- no attack: a tier 10 sword taken up for the first time. Gathered low, raised to the sky, brought down.
			summon = move({
				poses({
					{ hand = { 0.5, -0.8, -0.45 }, blade = { 0.55, -0.35, -0.75 }, lean = 12, twist = -26 },
					{ hand = { 0.12, 0.98, -0.25 }, blade = { 0, 1, -0.06 }, lean = -9, twist = -6 },
					{ hand = { 0.12, 0.98, -0.25 }, blade = { 0, 1, -0.06 }, lean = -9, twist = -6 },
					{ hand = { 0.85, -0.45, -0.3 }, blade = { 0.8, -0.12, -0.6 }, lean = 6, twist = -26 },
				}, { wait = 4.2, time = 6.2, st = 24 }),
			}),
		},
	},

	Daggers = {
		tempo = { 0.06, 0.12, 0.17 },
		block = {
			hand = { -0.35, 0.05, -0.95 },
			blade = { -0.5, 0.8, -0.3 },
			leftHand = { 0.35, 0.05, -0.95 },
			leftBlade = { 0.5, 0.8, -0.3 },
			st = 22,
			lean = 8,
		},
		guard = true,
		idle = {
			hand = { 0.2, -0.55, -0.8 },
			blade = { -0.5, 0.45, -0.75 },
			leftHand = { -0.2, -0.7, -0.7 },
			st = 18,
			lean = 10,
			twist = -10,
		},
		-- low, both blades drawn back like fangs
		ending = {
			hand = { 0.85, -0.45, 0.25 },
			blade = { 0.4, 0.2, -0.9 },
			leftHand = { -0.85, -0.45, 0.25 },
			st = 40,
			lean = 20,
		},
		run = { hand = { 0.45, -0.85, 0.5 }, blade = { 0.35, 0.1, 0.93 }, left = { -35, 14, 0 }, lean = 8 },
		swing = 12,
		moves = {
			right = move({ cut(20, 105, -90) }, { step = 3 }),
			left = move({ cut(20, 105, -90, { side = -1 }) }, { step = 3 }),
			lowRight = move({ cut(-45, 105, -95) }, { step = 3 }),
			lowLeft = move({ cut(-45, 105, -95, { side = -1 }) }, { step = 3 }),
			scissor = move({ cut(28, 118, -75, { both = true, time = 1.2 }) }, { power = 1.3, step = 5, slow = 1.2 }),
			fangs = move({ stab({ time = 0.9 }), stab({ side = -1, time = 0.9 }) }, { shape = "thrust", step = 4 }),
			rush = move({
				stab({ time = 0.75 }),
				stab({ side = -1, time = 0.75 }),
				stab({ time = 0.75, height = 0.2 }),
				stab({ side = -1, time = 0.75, height = -0.2 }),
			}, { shape = "thrust", power = 1.15, step = 5 }),
			cyclone = move(
				{ cut(6, 112, 60, { both = true, time = 2.9, body = 0.5 }) },
				round({ spin = 720, lift = 1.4, step = 6 })
			),
			pounce = move(
				{ cut(82, 145, -60, { both = true, time = 2.3, st = 42 }) },
				{ lift = 3.2, flip = 360, step = 10, power = 1.5, slow = 1.7, slam = true, shape = "round" }
			),
			-- both blades sweep in from the sides and cross, as two jaws close
			dragons = move(
				{ cut(12, 150, -80, { both = true, time = 2, st = 44, body = 1.2 }) },
				{ lift = 1.6, step = 9, power = 2, slow = 1.7, shape = "round" }
			),
			-- no attack: a tier 10 pair taken up for the first time. Crossed before the chest, then thrown wide open.
			summon = move({
				poses({
					{
						hand = { -0.25, -0.35, -0.85 },
						blade = { -0.55, 0.8, -0.2 },
						leftHand = { 0.25, -0.35, -0.85 },
						lean = 12,
					},
					{
						hand = { -0.2, 0.05, -0.95 },
						blade = { -0.5, 0.85, -0.1 },
						leftHand = { 0.2, 0.05, -0.95 },
						lean = -4,
					},
					{
						hand = { -0.2, 0.05, -0.95 },
						blade = { -0.5, 0.85, -0.1 },
						leftHand = { 0.2, 0.05, -0.95 },
						lean = -4,
					},
					{
						hand = { 0.9, -0.3, -0.25 },
						blade = { 0.75, 0.2, -0.6 },
						leftHand = { -0.9, -0.3, -0.25 },
						lean = 8,
						st = 30,
					},
				}, { wait = 4.2, time = 6.2, st = 20 }),
			}),
		},
	},

	Gauntlets = {
		tempo = { 0.07, 0.11, 0.18 },
		block = {
			hand = { -0.35, 0.25, -0.9 },
			blade = { 0, 1, -0.2 },
			leftHand = { 0.35, 0.25, -0.9 },
			leftBlade = { 0, 1, -0.2 },
			st = 26,
			lean = 10,
		},
		guard = true,
		idle = {
			hand = { 0.05, -0.2, -0.95 },
			blade = { 0, 0.4, -0.9 },
			leftHand = { 0.1, 0.05, -1 },
			st = 24,
			lean = 6,
			twist = -22,
		},
		-- one fist out, one at the hip
		ending = {
			hand = { 0.55, -0.75, 0.45 },
			blade = { 0, 0.3, -0.95 },
			leftHand = { -0.05, 0, -1 },
			st = 38,
			twist = -40,
		},
		run = { hand = { 0.3, -0.6, -0.6 }, blade = { 0, 0.4, -0.9 }, leftHand = { -0.3, -0.6, -0.6 }, lean = 8 },
		swing = 14,
		moves = {
			jab = move({ stab({ side = -1, body = 0.7 }) }, { shape = "thrust", step = 2.5 }),
			straight = move({ stab({ body = 1.2 }) }, { shape = "thrust", step = 3.5 }),
			hookRight = move({ cut(8, 100, -72, { body = 1.4 }) }, { step = 3 }),
			hookLeft = move({ cut(8, 100, -72, { side = -1, body = 1.4 }) }, { step = 3 }),
			upper = move(
				{ cut(-82, 62, -118, { body = 1.2, time = 1.3 }) },
				{ step = 3, power = 1.25, lift = 1.2, slow = 1.2 }
			),
			barrage = move({
				stab({ time = 0.7 }),
				stab({ side = -1, time = 0.7 }),
				stab({ time = 0.7, height = 0.15 }),
				stab({ side = -1, time = 0.7, height = -0.15 }),
				stab({ time = 0.9 }),
			}, { shape = "thrust", power = 1.25, step = 4 }),
			backfist = move({ cut(4, 104, -60, { time = 1.7 }) }, round({ spin = 360 })),
			quake = move(
				{ cut(86, 150, -70, { both = true, time = 1.6, st = 44 }) },
				{ lift = 3.6, step = 7, power = 1.6, slow = 1.9, slam = true, shape = "round" }
			),
		},
	},

	Axe = {
		tempo = { 0.16, 0.18, 0.3 },
		block = {
			hand = { 0, -0.05, -1 },
			blade = { -0.95, 0.25, 0 },
			leftHand = { 0.05, -0.05, -1 },
			st = 28,
			lean = 8,
		},
		idle = { hand = { 0.55, -0.85, 0 }, blade = { 0.35, 0.35, -0.87 }, left = { 10, 16, 0 }, st = 20, twist = -16 },
		-- laid over the shoulder
		ending = {
			hand = { 0.35, -0.3, -0.75 },
			blade = { 0.3, 0.7, 0.65 },
			left = { -10, 26, 0 },
			st = 22,
			twist = 12,
		},
		run = { hand = { 0.45, -0.75, -0.3 }, blade = { 0.3, 0.75, 0.55 }, left = { 0, 10, 0 } },
		swing = 8,
		moves = {
			chop = move({ cut(68, 140, -75) }, { step = 3 }),
			hew = move({ cut(12, 132, -108, { body = 1.2 }) }, { step = 3 }),
			hewBack = move({ cut(-14, -120, 115, { body = 1.2 }) }, { step = 3 }),
			split = move({ cut(89, 160, -72, { st = 36 }) }, { power = 1.3, slow = 1.2, slam = true }),
			reel = move({ cut(8, 118, 50, { time = 2, body = 0.6 }) }, round({ spin = 360, step = 5 })),
			fell = move(
				{ cut(80, 155, -68, { time = 1.6, st = 42 }) },
				{ lift = 3, step = 7, power = 1.5, slow = 1.3, slam = true, shape = "round" }
			),
			-- the last blow of the best axe: one cut across, then the blow that parted the sky from the ground
			sunder = move({
				cut(-70, 118, -128, { time = 0.9, st = 30 }),
				cut(89, 160, -72, { time = 1.4, wait = 5.2, st = 46 }),
			}, { lift = 6, flip = 360, step = 8, power = 2, slow = 1.35, slam = true, shape = "round" }),
			-- no attack: a tier 10 axe taken up for the first time. Gathered low, raised to the sky, brought down.
			summon = move({
				poses({
					{ hand = { 0.5, -0.8, -0.45 }, blade = { 0.55, -0.35, -0.75 }, lean = 12, twist = -26 },
					{ hand = { 0.12, 0.98, -0.25 }, blade = { 0, 1, -0.06 }, lean = -9, twist = -6 },
					{ hand = { 0.12, 0.98, -0.25 }, blade = { 0, 1, -0.06 }, lean = -9, twist = -6 },
					{ hand = { 0.85, -0.45, -0.3 }, blade = { 0.8, -0.12, -0.6 }, lean = 6, twist = -26 },
				}, { wait = 4.2, time = 6.2, st = 24 }),
			}),
		},
	},

	Scythe = {
		tempo = { 0.17, 0.22, 0.28 },
		block = { hand = { 0, -0.3, -0.9 }, blade = { -0.35, 0.9, -0.2 }, edge = { 0, 0, -1 }, st = 26, twist = 16 },
		twoHand = -1.3,
		idle = { hand = { -0.1, -0.55, -0.85 }, blade = { 0.6, 0.75, -0.25 }, st = 14, twist = -14 },
		-- held out level, the crescent hanging behind the reaper
		ending = { hand = { 0.4, -0.45, -0.7 }, blade = { 0.85, 0.35, 0.4 }, st = 30, twist = -30, lean = 8 },
		run = { hand = { 0.0, -0.7, -0.7 }, blade = { 0.75, 0.45, 0.45 }, lean = 6 },
		swing = 0,
		moves = {
			reap = move({ cut(-6, 130, -120, { body = 1.2 }) }, { step = 3 }),
			reapBack = move({ cut(-12, -120, 122, { body = 1.2 }) }, { step = 3 }),
			hook = move({ cut(72, 145, -70) }, { power = 1.15 }),
			harvest = move({ cut(-4, 122, 60, { time = 1.9, body = 0.6 }) }, round({ spin = 360, power = 1.35 })),
		},
	},

	Spear = {
		tempo = { 0.11, 0.13, 0.22 },
		block = { hand = { -0.4, 0.2, -0.9 }, blade = { 0.95, 0.2, 0 }, left = { -20, 34, 0 }, st = 24, twist = -8 },
		twoHand = -1.4,
		idle = { hand = { 0.15, -0.8, -0.55 }, blade = { -0.2, 0.18, -0.96 }, st = 26, twist = -28, lean = 4 },
		-- planted upright
		ending = { hand = { 0.35, -0.35, -0.85 }, blade = { 0.05, 1, 0 }, st = 12, twist = -16 },
		run = { hand = { 0.3, -0.85, -0.3 }, blade = { -0.35, 0.3, -0.9 }, lean = 6 },
		swing = 0,
		moves = {
			jab = move({ stab({ body = 0.9 }) }, { shape = "thrust", step = 3 }),
			peck = move(
				{ stab({ time = 0.8 }), stab({ time = 0.8, height = 0.25 }) },
				{ shape = "thrust", step = 4, power = 1.1 }
			),
			whirl = move({ cut(-8, 112, 30, { time = 2, body = 0.7 }) }, round({ spin = 360 })),
			impale = move({ stab({ st = 46, body = 1.25, time = 1.2 }) }, {
				shape = "thrust",
				step = 9,
				power = 1.45,
				slow = 1.3,
			}),
			-- the staff grows to the sky and comes down like a tower
			pillar = move(
				{ cut(86, 166, -58, { time = 1.6, st = 42 }) },
				{ lift = 4.5, step = 6, power = 2, slow = 1.7, slam = true, shape = "round" }
			),
			-- no attack: a tier 10 spear taken up for the first time. Raised overhead, then its foot is set down hard.
			summon = move({
				poses({
					{ hand = { 0.4, -0.6, -0.6 }, blade = { 0.1, 0.95, -0.3 }, lean = 10, twist = -20 },
					{ hand = { 0.4, 0.8, -0.5 }, blade = { 0.03, 1, -0.05 }, lean = -8, twist = -8 },
					{ hand = { 0.4, 0.8, -0.5 }, blade = { 0.03, 1, -0.05 }, lean = -8, twist = -8 },
					{ hand = { 0.45, -0.3, -0.8 }, blade = { 0.05, 1, 0 }, lean = 6, twist = -18, st = 24 },
				}, { wait = 4.2, time = 6.2, st = 14 }),
			}),
		},
	},

	Warhammer = {
		tempo = { 0.24, 0.2, 0.36 },
		block = { hand = { -0.25, -0.25, -1 }, blade = { 0, -1, 0 }, st = 34, lean = 6 },
		twoHand = -1.2,
		idle = { hand = { 0.1, -0.85, -0.45 }, blade = { 0.55, 0.5, -0.67 }, st = 22, twist = -14, lean = 4 },
		-- the head rests on the ground in front
		ending = { hand = { 0, -0.65, -0.75 }, blade = { 0.1, -0.75, -0.65 }, st = 30, lean = 14 },
		run = { hand = { 0.1, -0.6, -0.8 }, blade = { 0.6, 0.6, 0.5 }, lean = 8 },
		swing = 0,
		moves = {
			swing = move({ cut(6, 125, -112, { body = 1.3 }) }, { step = 3 }),
			golf = move({ cut(-64, 122, -122, { body = 1.2 }) }, { step = 3, power = 1.1 }),
			whirl = move({ cut(4, 118, 60, { time = 2.1, body = 0.6 }) }, round({ spin = 360, step = 5 })),
			thunder = move(
				{ cut(88, 160, -66, { time = 1.5, st = 44 }) },
				{ lift = 3.6, step = 7, power = 1.6, slow = 1.3, slam = true, shape = "round" }
			),
		},
	},

	-- A caster: the staff in one hand aims, the open hand throws; nothing touches the enemy.
	Staff = {
		tempo = { 0.13, 0.16, 0.28 },
		block = { hand = { -0.35, 0, -1 }, blade = { 0, 1, 0 }, leftHand = { 0.2, 0.1, -1 }, st = 18, lean = -3 },
		idle = { hand = { 0.6, -0.55, -0.5 }, blade = { 0.05, 1, -0.08 }, left = { 14, 14, 0 }, st = 10, twist = -10 },
		ending = { hand = { 0.75, -0.2, -0.55 }, blade = { 0.1, 1, 0 }, left = { 62, 18, 0 }, st = 16, twist = -20 },
		run = { hand = { 0.5, -0.8, -0.3 }, blade = { 0.1, 0.55, -0.8 }, left = { 0, 10, 0 }, lean = 6 },
		swing = 8,
		moves = {
			bolt = move({ stab({ height = 0.1 }) }, { shape = "shot", step = 0.8 }),
			arc = move({ cut(24, 118, -70) }, { shape = "shot", step = 0.5 }),
			arcBack = move({ cut(30, -105, 80) }, { shape = "shot", step = 0.5 }),
			volley = move(
				{ stab({ time = 0.8 }), stab({ time = 0.8, height = 0.2 }), stab({ time = 0.9, height = 0.1 }) },
				{ shape = "shot", step = 0, power = 1.25 }
			),
			pirouette = move(
				{ cut(6, 118, 20, { time = 2, body = 0.6 }) },
				{ shape = "shot", spin = 360, step = -2, power = 1.2 }
			),
			bloom = move(
				{ cut(86, 150, 12, { time = 1.7, st = 20 }) },
				{ shape = "shot", lift = 3, step = 0, power = 1.8, slow = 1.6 }
			),
			-- the staff goes up to the sky and calls the serpent down with it
			descent = move(
				{ cut(88, 172, -34, { time = 1.4, st = 30 }) },
				{ shape = "shot", lift = 5, step = 0, power = 2, slow = 1.7, slam = true }
			),
			-- no attack: a tier 10 staff taken up for the first time. Held up to the sky, then set down at the side.
			summon = move({
				poses({
					{ hand = { 0.55, -0.7, -0.5 }, blade = { 0.15, 0.9, -0.4 }, lean = 10, twist = -18 },
					{ hand = { 0.45, 0.85, -0.45 }, blade = { 0.05, 1, -0.05 }, lean = -8, twist = -8 },
					{ hand = { 0.45, 0.85, -0.45 }, blade = { 0.05, 1, -0.05 }, lean = -8, twist = -8 },
					{ hand = { 0.75, -0.3, -0.55 }, blade = { 0.12, 1, -0.05 }, lean = 4, twist = -20 },
				}, { wait = 4.2, time = 6.2, st = 14 }),
			}),
		},
	},

	Katana = {
		tempo = { 0.11, 0.11, 0.28 },
		block = {
			hand = { 0.6, 1.65, -0.75 },
			blade = { -0.95, 0.12, -0.2 },
			edge = { 0, 0, -1 },
			st = 26,
			twist = 8,
			lean = 4,
		},
		twoHand = -0.45,
		-- at the left hip as if in its scabbard: every combo starts as a draw
		idle = { hand = { -0.45, -0.8, -0.4 }, blade = { -0.4, 0, 0.91 }, st = -24, lean = 8, twist = 24 },
		-- the flick that cleans the blade, before it goes back to the hip
		ending = { hand = { 0.8, -0.5, -0.35 }, blade = { 0.78, -0.15, -0.6 }, st = 26, twist = -18 },
		run = { hand = { -0.45, -0.8, -0.4 }, blade = { -0.4, 0.05, 0.91 }, lean = 12, twist = 10 },
		swing = 0,
		moves = {
			draw = move({ cut(-14, -128, 112) }, { step = 5 }),
			kesa = move({ cut(48, 132, -108) }, { step = 3 }),
			swallow = move({ cut(-50, 118, -115) }, { step = 3 }),
			men = move({ cut(89, 150, -48) }, { step = 4, power = 1.15 }),
			twin = move({ cut(40, 128, -108), cut(-32, -122, 112) }, { step = 5, power = 1.25 }),
			whirlwind = move(
				{ cut(3, 122, -100, { time = 2.1, body = 0.7 }) },
				round({ spin = 360, lift = 1.5, step = 9, power = 1.5, slow = 1.3 })
			),
			-- the last blow of the best katana: back to the hip, a breath, and one cut that takes the head
			beheading = move({
				cut(-8, -134, 128, { time = 1.05, wait = 6.2, st = 34, body = 1.2 }),
			}, { step = 11, power = 2, slow = 1.35, shape = "round" }),
			-- no attack: a tier 10 katana taken up for the first time. It waits low at the hip, whirls up into
			-- one fast draw (1.35 s in), and a second cut comes down with the landing.
			summon = move({
				cut(-8, -134, 128, { time = 1.7, wait = 11.6, st = 40, body = 1.2 }),
				cut(48, 132, -108, { time = 1.5, st = 40, body = 1.1 }),
			}, { spin = 360, lift = 2.4 }),
		},
	},

	Bow = {
		tempo = { 0.2, 0.12, 0.24 },
		block = {
			hand = { -0.3, 0, -1 },
			blade = { 0, 0, -1 },
			leftHand = { 0.45, 0.05, -0.95 },
			leftEdge = { 0.7, 0.7, -0.3 },
			st = 20,
			twist = 12,
		},
		guard = true,
		idle = {
			hand = { 0.35, -0.9, -0.3 },
			blade = { 0, -0.2, -1 },
			leftHand = { -0.45, -0.75, -0.5 },
			st = 14,
			twist = -14,
		},
		-- the bow stays up, the string hand open behind
		ending = {
			hand = { 0.9, -0.1, 0.5 },
			blade = { 0, -0.2, -1 },
			leftHand = { -0.14, 0.02, -1 },
			st = 22,
			twist = -52,
		},
		run = { hand = { 0.35, -0.9, 0.1 }, blade = { 0, -0.2, -1 }, leftHand = { -0.6, -0.55, -0.5 }, lean = 6 },
		swing = 12,
		moves = {
			shot = move({ draw() }, { shape = "shot", step = -0.5 }),
			quick = move({ draw({ wait = 0.5 }) }, { shape = "shot", step = 0, power = 0.9 }),
			twin = move({ draw({ wait = 0.8 }), draw({ wait = 1.1 }) }, { shape = "shot", step = 0, power = 1.1 }),
			sunshot = move(
				{ draw({ wait = 1.2, time = 1.4 }) },
				{ shape = "shot", lift = 3.4, step = -6, spin = 360, power = 1.8, slow = 1.5 }
			),
		},
	},

	Book = {
		tempo = { 0.13, 0.16, 0.26 },
		block = { hand = { -0.2, 0.1, -1 }, blade = { 0, 0, -1 }, left = { 10, 26, 0 }, st = 18, lean = -4 },
		float = true,
		idle = { hand = { 0.4, -0.85, -0.35 }, blade = { 0, 0, -1 }, left = { 10, 12, 0 }, st = 10 },
		-- palm out over the page
		ending = { hand = { 0.35, -0.15, -0.9 }, blade = { 0, 0, -1 }, left = { -18, 24, 0 }, st = 14, twist = 10 },
		run = { hand = { 0.4, -0.9, 0.15 }, blade = { 0, 0, -1 }, left = { 0, 8, 0 }, lean = 5 },
		swing = 12,
		moves = {
			point = move({ stab({ height = 0.05 }) }, { shape = "shot", step = 0.5 }),
			wave = move({ cut(20, 105, -80) }, { shape = "shot", step = 0.5 }),
			lift = move({ cut(-80, 60, -110, { side = -1 }) }, { shape = "shot", step = 0.5 }),
			prophecy = move(
				{ cut(85, 140, -40, { both = true, time = 1.6 }) },
				{ shape = "shot", lift = 2.2, spin = 360, step = 0, power = 1.8, slow = 1.7 }
			),
		},
	},

	Greatsword = {
		tempo = { 0.24, 0.2, 0.36 },
		block = {
			hand = { 0.1, -0.55, -0.85 },
			blade = { -0.55, 0.83, 0 },
			edge = { -0.83, -0.55, 0 },
			st = 32,
			lean = 10,
		},
		twoHand = -0.6,
		idle = { hand = { 0.3, -0.85, -0.3 }, blade = { 0.6, -0.42, 0.65 }, st = 26, lean = 8, twist = -20 }, -- the tip rests on the ground: Shared.WeaponGuard lifts it to touch
		-- up on the shoulder
		ending = { hand = { 0.2, -0.3, -0.85 }, blade = { 0.35, 0.65, 0.65 }, st = 24, twist = 10, lean = -4 },
		-- one hand behind, the blade along the ground (Shared.WeaponGuard.trail lays it there), the left arm runs free
		drag = true,
		run = { hand = { 0.5, -0.75, 0.45 }, blade = { 0.2, -0.2, 0.95 }, left = { 0, 10, 0 }, lean = 16, twist = -14 },
		swing = 0,
		moves = {
			cleave = move({ cut(40, 135, -112, { body = 1.25, st = 34 }) }, { step = 4 }),
			heave = move({ cut(46, -125, 112, { body = 1.2, st = 32 }) }, { step = 3 }),
			crush = move({ cut(88, 160, -66, { body = 1.2, st = 40 }) }, { step = 4, power = 1.25, slam = true }),
			tide = move({ cut(2, 120, 50, { time = 2.2, body = 0.6 }) }, round({ spin = 360, step = 5 })),
			moonfall = move(
				{ cut(84, 158, -70, { time = 2, st = 48 }) },
				{ lift = 4.4, flip = 360, step = 10, power = 1.7, slow = 1.35, slam = true, shape = "round" }
			),
		},
	},
}
