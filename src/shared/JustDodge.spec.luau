--!strict
-- Headless spec for JustDodge (`lune run test`).
local Bosses = require(script.Parent.Bosses)
local JustDodge = require(script.Parent.JustDodge)
local MovementConfig = require(script.Parent.MovementConfig)

local DASH = MovementConfig.DASH_SPEED
local SPRINT = 58 -- the fastest boosted sprint

-- A zone of 10 studs round the origin; each row is { seconds before the blow, studs from the origin, speed }.
local function dodged(rows: { { number } }): boolean
	local track = {}
	for _, row in rows do
		local dashing = row[3] >= MovementConfig.DASH_SEEN
		table.insert(track, { at = 10 - row[1], position = Vector3.new(row[2], 0, 0), dashing = dashing })
	end
	return JustDodge.dodged(track, 10, function(p)
		return p.Magnitude <= 10
	end)
end

-- What the server sees of one body, at 60 frames a second. Every part is { from, to, speed }, in seconds of the server's
-- clock: `moves` the speed of the body (a walk in between), `pushes` the pushes on it, `held` when something carries it.
-- `dash` is when a dash must be seen to begin, false for never.
type Part = { number }
type Case = { name: string, moves: { Part }, pushes: { Part }?, held: { Part }?, ping: number?, dash: number | false }
local PUSH = 70 -- the fastest that an ability pushes a player
local CASES: { Case } = {
	{ name = "a dash", moves = { { 1, 1.25, DASH } }, dash = 1 },
	{ name = "a sprint", moves = { { 1, 2, SPRINT } }, dash = false },
	{
		name = "a push whose speed arrives after it is gone",
		pushes = { { 1, 1.3, PUSH } },
		moves = { { 1.34, 1.66, PUSH } },
		dash = false,
	},
	{
		name = "the same with a short push",
		pushes = { { 1, 1.18, PUSH } },
		moves = { { 1.37, 1.56, PUSH } },
		dash = false,
	},
	{
		name = "the same with a ping of 0.3 s",
		pushes = { { 1, 1.3, PUSH } },
		moves = { { 1.65, 1.98, PUSH } },
		ping = 0.3,
		dash = false,
	},
	{
		name = "a push that slides on",
		pushes = { { 1, 1.3, PUSH } },
		moves = { { 1.34, 2.2, PUSH } },
		dash = false,
	},
	{
		name = "two pushes, one after the other",
		pushes = { { 1, 1.3, PUSH }, { 1.35, 1.6, PUSH } },
		moves = { { 1.34, 1.64, PUSH }, { 1.7, 1.95, PUSH } },
		dash = false,
	},
	{
		name = "a dash after a push ran out",
		pushes = { { 1, 1.3, PUSH } },
		moves = { { 1.34, 1.66, PUSH }, { 1.75, 2, DASH } },
		dash = 1.75,
	},
	{
		name = "a dash after a push against a wall",
		pushes = { { 1, 1.3, PUSH } },
		moves = { { 1.75, 2, DASH } },
		dash = 1.75,
	},
	{
		name = "a dash right after a push too slow to look like one",
		pushes = { { 1, 1.2, 40 } },
		moves = { { 1.1, 1.35, DASH } },
		dash = 1.1,
	},
	{
		name = "the speed left after a ride",
		held = { { 1, 1.5, 0 } },
		moves = { { 1, 1.8, DASH } },
		dash = false,
	},
}

-- The highest speed of the parts that run at `now`, or nil.
local function at(parts: { Part }?, now: number): number?
	local most = nil :: number?
	for _, part in parts or {} :: { Part } do
		if now >= part[1] and now < part[2] then
			most = math.max(most or 0, part[3])
		end
	end
	return most
end

local function follows()
	local wrong = {}
	for _, case in CASES do
		local body: JustDodge.Body = { pushed = -math.huge }
		local began: number | false = false
		for frame = 0, 3 * 60 do
			local now = frame / 60
			local speed, push = at(case.moves, now) or 16, at(case.pushes, now) or 0
			local held = at(case.held, now) ~= nil
			if JustDodge.follow(body, now, speed, held, push, case.ping or 0) and not began then
				began = now
			end
		end
		local right = if case.dash and began then math.abs(began - case.dash) < 0.02 else began == case.dash
		if not right then
			table.insert(wrong, `{case.name}: a dash at {began}, not {case.dash}`)
		end
	end
	assert(#wrong == 0, table.concat(wrong, "; "))

	-- Pushed in the middle of a dash: from there on it is the push.
	local body: JustDodge.Body = { pushed = -math.huge }
	assert(JustDodge.follow(body, 1, DASH, false, 0, 0), "dashing")
	assert(not JustDodge.follow(body, 1.02, DASH, false, PUSH, 0), "pushed while it dashes")
	assert(not JustDodge.follow(body, 3, DASH, false, 0, 0), "for as long as it stays fast")
	assert(not JustDodge.follow(body, 3.02, 16, false, 0, 0), "slow is no dash")
	assert(JustDodge.follow(body, 3.04, DASH, false, 0, 0), "and then it can dash again")
end

return function()
	follows()
	assert(dodged({ { 0.25, 2, 16 }, { 0.15, 8, DASH }, { 0.05, 15, DASH }, { 0, 18, 16 } }), "dashed out of the zone")
	assert(dodged({ { 0.2, 9, DASH }, { 0, 14, 16 } }), "one sample of the dash is enough")
	assert(not dodged({ { 0.25, 6, SPRINT }, { 0.1, 9, SPRINT }, { 0, 14, SPRINT } }), "running out is no dash")
	assert(not dodged({ { 0.2, 2, DASH }, { 0, 9, DASH } }), "still in the zone: it was hit")
	assert(not dodged({ { 0.2, 20, DASH }, { 0, 12, DASH } }), "never in the zone")
	assert(not dodged({ { 0.4, 5, DASH }, { 0.2, 14, DASH }, { 0, 16, 16 } }), "left too long before the blow")
	assert(not dodged({ { 0.25, 14, DASH }, { 0.15, 8, 16 }, { 0, 11, 16 } }), "dashed in, then walked out")
	assert(not dodged({ { 0.2, 5, DASH }, { 0.1, 14, DASH } }), "gone as the blow lands (dead, left, shielded)")
	assert(not dodged({}), "no samples")

	-- The sampling starts WINDOW + STEP before the blow, so every windup must be longer.
	local start = JustDodge.WINDOW + JustDodge.STEP
	for id, spec in Bosses.MINI do
		assert(spec.swipeWindup > start, `{id}: the windup is longer than the sampling`)
	end
	local golem = Bosses.GOLEM
	assert(math.min(golem.stompWindup, golem.comboWindup, golem.comboNextWindup) > start, "golem: the same")
	assert(MovementConfig.DASH_SEEN > SPRINT and MovementConfig.DASH_SEEN < DASH, "a sprint is no dash, a dash is one")
end
