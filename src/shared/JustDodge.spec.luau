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
		table.insert(track, { at = 10 - row[1], position = Vector3.new(row[2], 0, 0), speed = row[3] })
	end
	return JustDodge.dodged(track, 10, function(p)
		return p.Magnitude <= 10
	end)
end

return function()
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
