-- How the drawn weapons move, turned into clips by scripts/style_solve.luau (docs/anims/soulsword.md, sunspear.md).
-- A clip is a list of keys. Directions are in hip space (x right, y up, -z ahead): `hand` is where the right arm points
-- from its shoulder, `blade` where the sword points, `edge` where it cuts. `left` = pitch, out and roll of the free arm.
-- lean, twist (+ = to the left), roll and `st` (split of the legs, + = left foot ahead) are degrees; `spin` turns and `lift`
-- raises the whole body. A foot that passes the other (st changes sign) while the fighter moves on reads as a step.
-- Only drawing and putting away are made here: the attacks are real sword motion (scripts/retarget.py).

local function clip(more)
	more.keys = more.keys or {}
	return more
end

local OPEN = { 0.72, -0.05, -0.7 } -- the open hand held out to the souls
local SHOULDER, OVER = { 0.5, 0.82, -0.05 }, { -0.35, 0.72, 0.6 } -- the hand at the hilt on the back, the blade as it leaves
local TALL = { 0.55, 0.835, 0 } -- a staff on the back: its head over the right shoulder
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
		-- points ahead of its runner, low at the side: clear of the legs, the ground and the view
		run = { hand = { 0.55, -0.8, -0.25 }, blade = { 0.3, 0.08, -0.95 }, edge = { 0, -1, -0.1 }, left = { 0, 8, 0 } },
		swing = 7,
		moves = {
			-- the first draw: holds out the open hand, leans against the rush of the souls that gather in it, lifts them
			-- while they become a sword, sweeps it down
			summon = clip({
				over = 1.5,
				rest = 0.5,
				step = 0,
				quiet = true,
				keys = {
					pose(0.24, OPEN, { 0.1, 0.99, -0.1 }, { 0, 0, -1 }, { -14, 22, 0 }, 6, 12, { st = 16 }),
					pose(0.5, OPEN, { 0.1, 0.99, -0.1 }, { 0, 0, -1 }, { -22, 30, 0 }, 10, 16, { st = 24 }),
					pose(
						0.74,
						{ 0.66, 0.05, -0.75 },
						{ 0.08, 0.99, -0.1 },
						{ 0, 0, -1 },
						{ -34, 42, 0 },
						2,
						2,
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
			-- every later one: the hand goes over the shoulder and brings it down to the side
			draw = clip({
				over = 0.34,
				rest = 0.3,
				step = 0,
				quiet = true,
				keys = {
					pose(0.08, SHOULDER, OVER, { 0, 0, -1 }, { 10, 16, 0 }, 5, 12),
					pose(0.2, { 0.66, 0.5, -0.6 }, { 0.3, 0.9, -0.3 }, { 0.2, 0, -1 }, { -16, 30, 0 }, 3, -8),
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
			-- put away: the sword comes up beside the head, and the hand takes it over the shoulder
			away = clip({
				over = 0.62,
				rest = 0.3,
				step = 0,
				quiet = true,
				keys = {
					pose(
						0.18,
						{ 0.75, 0.1, -0.65 },
						{ 0.2, 0.95, -0.2 },
						{ 0, 0, -1 },
						{ -8, 18, 0 },
						-2,
						-10,
						{ st = 14 }
					),
					pose(0.36, SHOULDER, OVER, { 0, 0, -1 }, { -4, 20, 0 }, 4, 6, { st = 14 }),
					pose(0.62, SHOULDER, OVER, { 0, 0, -1 }, { 0, 16, 0 }, 7, 8, { st = 12 }),
				},
			}),
		},
	},
	-- the sun spear: a long staff held near its middle, its foot behind the owner
	Staff = {
		idle = {
			hand = { 0.35, -0.75, -0.6 },
			blade = { 0.35, 0.55, -0.75 },
			edge = { 0, -1, -0.3 },
			left = { 20, 14, 0 },
			st = 16,
			twist = -12,
		},
		ending = {
			hand = { 0.6, -0.6, -0.5 },
			blade = { 0.45, 0.45, -0.75 },
			left = { 0, 24, 0 },
			st = 22,
			twist = -16,
		},
		-- carried level at the side, like a spear: the foot stays above the ground and beside the legs
		run = { hand = { 0.55, -0.6, -0.4 }, blade = { 0.1, 0.45, -0.88 }, edge = { 0, -1, -0.1 }, left = { 0, 8, 0 } },
		swing = 7,
		moves = {
			-- the first draw: the open hand calls the sand, lifts it while it becomes a staff, and plants it ahead
			summon = clip({
				over = 1.5,
				rest = 0.5,
				step = 0,
				quiet = true,
				keys = {
					pose(0.24, OPEN, { 0.1, 0.99, -0.1 }, { 0, 0, -1 }, { -14, 22, 0 }, 6, 12, { st = 16 }),
					pose(0.5, OPEN, { 0.1, 0.99, -0.1 }, { 0, 0, -1 }, { -22, 30, 0 }, 9, 14, { st = 22 }),
					pose(
						1.0,
						{ 0.62, 0.45, -0.65 },
						{ 0.1, 0.99, -0.1 },
						{ 0, 0, -1 },
						{ -40, 52, 0 },
						-9,
						-20,
						{ st = 28, lift = 0.35 }
					),
					pose(
						1.22,
						{ 0.62, 0.5, -0.62 },
						{ 0.14, 0.98, -0.12 },
						{ 0, 0, -1 },
						{ -44, 56, 0 },
						-10,
						-22,
						{ st = 28, lift = 0.35 }
					),
					pose(
						1.5,
						{ 0.6, -0.45, -0.68 },
						{ 0.3, 0.8, -0.5 },
						{ 0, -1, -0.3 },
						{ -8, 26, 0 },
						7,
						-6,
						{ st = 24 }
					),
				},
			}),
			-- every later one: off the back over the shoulder and down to the side
			draw = clip({
				over = 0.34,
				rest = 0.3,
				step = 0,
				quiet = true,
				keys = {
					pose(0.08, SHOULDER, TALL, { 0, 0, -1 }, { 10, 16, 0 }, 5, 10),
					pose(0.2, { 0.7, 0.35, -0.65 }, { 0.35, 0.92, -0.15 }, { 0, 0, -1 }, { -10, 24, 0 }, 3, -6),
					pose(
						0.34,
						{ 0.6, -0.5, -0.6 },
						{ 0.4, 0.6, -0.7 },
						{ 0, -1, -0.3 },
						{ -8, 24, 0 },
						3,
						-14,
						{ st = 20 }
					),
				},
			}),
			away = clip({
				over = 0.62,
				rest = 0.3,
				step = 0,
				quiet = true,
				keys = {
					pose(
						0.2,
						{ 0.72, 0.2, -0.7 },
						{ 0.35, 0.92, -0.15 },
						{ 0, 0, -1 },
						{ -6, 18, 0 },
						-2,
						-8,
						{ st = 14 }
					),
					pose(0.4, SHOULDER, TALL, { 0, 0, -1 }, { -4, 20, 0 }, 4, 6, { st = 14 }),
					pose(0.62, SHOULDER, TALL, { 0, 0, -1 }, { 0, 16, 0 }, 6, 8, { st = 12 }),
				},
			}),
		},
	},
}
