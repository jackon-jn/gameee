-- How the soul sword moves, turned into clips by scripts/style_solve.luau (docs/anims/soulsword.md).
-- A clip is a list of keys. Directions are in hip space (x right, y up, -z ahead): `hand` is where the right arm points
-- from its shoulder, `blade` where the sword points, `edge` where it cuts. `left` = pitch, out and roll of the free arm.
-- lean, twist (+ = to the left), roll and `st` (split of the legs, + = left foot ahead) are degrees; `spin` turns and `lift`
-- raises the whole body. A foot that passes the other (st changes sign) while the fighter moves on reads as a step.

local rad = math.rad

local function smooth(x)
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

-- Hand, blade and edge at `theta` degrees on a plane tilted `tilt` degrees (0 = ahead, + = right or, tilted, up).
local function on(tilt, handAt, theta, way)
	local cx, cy = math.cos(rad(tilt)), math.sin(rad(tilt))
	local function dir(a)
		local s, c = math.sin(rad(a)), math.cos(rad(a))
		return { cx * s, cy * s - 0.1 * c, -c }
	end
	return dir(math.clamp(handAt * 0.74, -100, 100)), dir(theta), dir(theta + 90 * way)
end

local BODY = { "lean", "twist", "roll", "st", "spin", "lift" }

-- A cut from `a` to `b` degrees between the times t0 and t1. The hips and the chest lead, the hand follows, the blade
-- comes last and whips through; it is fastest at about 60% of the way. `from` and `to` are the body's poses.
local function sweep(keys, t0, t1, tilt, a, b, from, to)
	local way = if b > a then 1 else -1
	for i = 0, 7 do
		local x = i / 7
		local late, mid, early = smooth(x ^ 1.35), smooth((x + 0.05) ^ 1.1), smooth((x + 0.14) / 1.14)
		local key = { t = t0 + (t1 - t0) * x, left = {} }
		key.hand, key.blade, key.edge = on(tilt, a + (b - a) * mid, a + (b - a) * late, way)
		for _, name in BODY do
			local p, q = from[name] or 0, to[name] or 0
			key[name] = p + (q - p) * early
		end
		for c = 1, 3 do
			key.left[c] = from.left[c] + (to.left[c] - from.left[c]) * early
		end
		table.insert(keys, key)
	end
end

local function clip(more)
	more.keys = more.keys or {}
	return more
end

-- 1: from the right shoulder down to the left hip, the right foot steps through.
local fall = clip({ windows = { { 0.13, 0.31 } }, over = 0.31, rest = 0.26, step = 3.5 })
sweep(
	fall.keys,
	0.12,
	0.33,
	42,
	132,
	-122,
	{ lean = -5, twist = -34, roll = 5, st = 24, left = { 62, 22, 0 } },
	{ lean = 13, twist = 32, roll = -5, st = -28, left = { -42, 40, 0 } }
)

-- 2: the blade turns over low on the left and comes back up through the middle; the left foot passes.
local rise = clip({ windows = { { 0.12, 0.28 } }, over = 0.28, rest = 0.24, step = 3.5 })
sweep(
	rise.keys,
	0.1,
	0.3,
	38,
	-130,
	118,
	{ lean = 12, twist = 36, roll = -4, st = -24, left = { 34, 14, 0 } },
	{ lean = -6, twist = -30, roll = 5, st = 26, left = { -36, 52, 0 } }
)

-- 3: a full turn on the ball of the foot, the blade level and trailing the shoulders.
local turn = clip({ windows = { { 0.16, 0.42 } }, over = 0.42, rest = 0.24, step = 4.5, shape = "round", power = 1.1 })
sweep(
	turn.keys,
	0.1,
	0.46,
	7,
	128,
	-92,
	{ lean = 2, twist = -26, st = 26, left = { 30, 60, 0 } },
	{ lean = 7, twist = 26, st = -24, spin = 360, left = { -30, 58, 0 } }
)
for _, key in turn.keys do -- up on the toes in the middle of the turn
	key.lift = 0.45 * math.sin(math.pi * (key.t - 0.1) / 0.36)
end

-- 4: coiled behind the hip, then the whole body goes long behind the point.
local pierce = clip({
	windows = { { 0.17, 0.3 } },
	over = 0.32,
	rest = 0.3,
	step = 6.5,
	shape = "thrust",
	power = 1.15,
	keys = {
		{
			t = 0.09,
			hand = { 0.6, -0.55, 0.3 },
			blade = { -0.12, 0.12, -1 },
			edge = { 0, -1, 0 },
			left = { 78, 6, 0 },
			lean = -4,
			twist = -38,
			st = 18,
		},
		{
			t = 0.15,
			hand = { 0.62, -0.42, 0.42 },
			blade = { -0.1, 0.08, -1 },
			edge = { 0, -1, 0 },
			left = { 84, 4, 0 },
			lean = -2,
			twist = -42,
			st = 12,
		},
		{
			t = 0.2,
			hand = { 0.25, -0.25, -0.75 },
			blade = { -0.03, 0.03, -1 },
			edge = { 0, -1, 0 },
			left = { 20, 24, 0 },
			lean = 9,
			twist = 4,
			st = -28,
		},
		{
			t = 0.24,
			hand = { -0.1, -0.04, -1 },
			blade = { 0, 0.03, -1 },
			edge = { 0, -1, 0 },
			left = { -38, 34, 0 },
			lean = 16,
			twist = 30,
			st = -44,
		},
		{
			t = 0.33,
			hand = { -0.12, -0.02, -1 },
			blade = { 0, 0.05, -1 },
			edge = { 0, -1, 0 },
			left = { -46, 40, 0 },
			lean = 17,
			twist = 33,
			st = -46,
		},
	},
})

-- 5: the blade swings back and up as the body rises, hangs for a moment, and falls with all its weight.
local reap = clip({
	windows = { { 0.44, 0.62 } },
	over = 0.66,
	rest = 0.36,
	step = 7,
	shape = "round",
	power = 1.93,
	slam = true,
	keys = {
		{
			t = 0.12,
			hand = { 0.75, -0.6, 0.35 },
			blade = { 0.45, -0.25, 0.85 },
			edge = { 0.2, 1, 0 },
			left = { 58, 14, 0 },
			lean = 10,
			twist = -30,
			st = -20,
		},
		{
			t = 0.24,
			hand = { 0.8, 0.35, 0.25 },
			blade = { 0.55, 0.5, 0.67 },
			edge = { 0.2, 0.6, -0.7 },
			left = { 92, 18, 0 },
			lean = -4,
			twist = -40,
			st = 10,
			lift = 0.7,
		},
	},
})
sweep(
	reap.keys,
	0.4,
	0.64,
	74,
	146,
	-66,
	{ lean = -14, twist = -30, roll = 4, st = 34, lift = 2.1, left = { 112, 26, 0 } },
	{ lean = 26, twist = 24, roll = -4, st = -48, left = { -56, 46, 0 } }
)
table.insert(reap.keys, table.clone(reap.keys[#reap.keys])) -- the weight stays down a moment
reap.keys[#reap.keys].t = 0.86

local CHEST = { -0.72, -0.18, -0.66 } -- the right palm on the heart
local LOW = { hand = { 0.5, -0.9, -0.05 }, blade = { 0.4, -0.34, -0.85 }, edge = { 0, -1, -0.3 } }

local function pose(t, hand, blade, edge, left, lean, twist, more)
	local key = { t = t, hand = hand, blade = blade, edge = edge, left = left, lean = lean, twist = twist }
	for name, value in more or {} do
		key[name] = value
	end
	return key
end

return {
	Sword = {
		-- the guard: hilt before the right ribs, clear of a walking leg, the point over the left shoulder, the free palm
		-- behind the blade
		block = {
			hand = { 0.06, -0.52, -0.85 },
			blade = { -0.74, 0.66, -0.14 },
			edge = { -0.3, -0.4, -0.85 },
			left = { 84, -12, 0 },
			st = 24,
			twist = -8,
			lean = 5,
		},
		-- low and outside, a duelist who has time
		idle = {
			hand = LOW.hand,
			blade = LOW.blade,
			edge = LOW.edge,
			left = { -6, 13, 0 },
			st = 16,
			twist = -12,
		},
		ending = {
			hand = { 0.86, -0.5, -0.1 },
			blade = { 0.78, -0.22, -0.58 },
			left = { -24, 26, 0 },
			st = 26,
			twist = -22,
			lean = 3,
		},
		-- trails behind its runner, clear of the legs and the ground
		run = { hand = { 0.55, -0.8, 0.3 }, blade = { 0.42, -0.02, 0.9 }, edge = { 0.2, -1, 0 }, left = { 0, 8, 0 } },
		swing = 7,
		moves = {
			fall = fall,
			rise = rise,
			turn = turn,
			pierce = pierce,
			reap = reap,
			-- the first draw: bows over the heart, pulls the soul out, lifts it while it becomes a sword, sweeps it down
			summon = clip({
				over = 1.5,
				rest = 0.5,
				step = 0,
				quiet = true,
				keys = {
					pose(0.26, CHEST, { -0.4, 0.9, -0.2 }, { 0, 0, -1 }, { 14, 16, 0 }, 14, 16, { st = 10 }),
					pose(0.46, CHEST, { -0.4, 0.9, -0.2 }, { 0, 0, -1 }, { 6, 22, 0 }, 17, 20, { st = 14 }),
					pose(
						0.74,
						{ 0.1, 0.02, -1 },
						{ -0.25, 0.95, -0.2 },
						{ 0, 0, -1 },
						{ -32, 40, 0 },
						-3,
						-8,
						{ st = 24 }
					),
					pose(
						1.0,
						{ 0.62, 0.5, -0.6 },
						{ 0.12, 1, -0.05 },
						{ 0, 0, -1 },
						{ -46, 58, 0 },
						-11,
						-26,
						{ st = 30, lift = 0.35 }
					),
					pose(
						1.24,
						{ 0.66, 0.56, -0.5 },
						{ 0.2, 0.98, 0.05 },
						{ 0.2, 0, -1 },
						{ -50, 62, 0 },
						-12,
						-30,
						{ st = 30, lift = 0.35 }
					),
					pose(
						1.38,
						{ 0.8, 0.1, -0.6 },
						{ 0.75, 0.2, -0.6 },
						{ 0.3, -1, 0 },
						{ -20, 40, 0 },
						6,
						-8,
						{ st = 28 }
					),
					pose(
						1.5,
						{ 0.85, -0.5, -0.1 },
						{ 0.8, -0.3, -0.5 },
						{ 0, -1, 0 },
						{ -14, 26, 0 },
						9,
						-4,
						{ st = 24 }
					),
				},
			}),
			-- every later one: heart, then straight out to the side
			draw = clip({
				over = 0.34,
				rest = 0.3,
				step = 0,
				quiet = true,
				keys = {
					pose(0.07, CHEST, { -0.3, 0.9, -0.3 }, { 0, 0, -1 }, { 6, 18, 0 }, 7, 16),
					pose(0.18, { 0.5, 0, -0.85 }, { 0.1, 0.95, -0.3 }, { 0, 0, -1 }, { -20, 34, 0 }, 0, -10),
					pose(
						0.34,
						{ 0.86, -0.45, -0.1 },
						{ 0.8, -0.25, -0.5 },
						{ 0, -1, 0 },
						{ -20, 28, 0 },
						3,
						-18,
						{ st = 22 }
					),
				},
			}),
			-- put away: the sword comes up before the chest and goes home
			away = clip({
				over = 0.62,
				rest = 0.3,
				step = 0,
				quiet = true,
				keys = {
					pose(
						0.22,
						{ 0.35, -0.15, -0.9 },
						{ -0.3, 0.92, -0.2 },
						{ 0, 0, -1 },
						{ -8, 18, 0 },
						-2,
						-6,
						{ st = 14 }
					),
					pose(
						0.44,
						{ 0.2, -0.12, -0.95 },
						{ -0.35, 0.9, -0.2 },
						{ 0, 0, -1 },
						{ -8, 20, 0 },
						0,
						0,
						{ st = 14 }
					),
					pose(0.62, CHEST, { -0.4, 0.9, -0.2 }, { 0, 0, -1 }, { 0, 16, 0 }, 9, 14, { st = 12 }),
				},
			}),
		},
	},
}
