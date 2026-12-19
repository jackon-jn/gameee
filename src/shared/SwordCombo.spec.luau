--!strict
-- Headless spec for SwordCombo (`lune run test`).
local SwordCombo = require(script.Parent.SwordCombo)

return function()
	assert(#SwordCombo.DAMAGE == SwordCombo.HITS, "one damage value per hit")
	assert(#SwordCombo.GAPS == SwordCombo.HITS - 1, "one gap between each pair of hits")
	assert(#SwordCombo.HIT_AT == SwordCombo.HITS, "one hit time per hit")

	-- Clicking exactly on each gap walks 1..HITS, then the end lag, then starts again at 1.
	local state = SwordCombo.newState()
	local now = 0
	assert(SwordCombo.next(state, now, 0) == 1, "first click is hit 1")
	for hit = 2, SwordCombo.HITS do
		assert(SwordCombo.next(state, now + SwordCombo.GAPS[hit - 1] - 0.01, 0) == nil, `hit {hit} too early`)
		now += SwordCombo.GAPS[hit - 1] + 1e-9 -- float sums drift
		assert(SwordCombo.next(state, now, 0) == hit, `hit {hit} on time`)
	end
	assert(SwordCombo.next(state, now + SwordCombo.END_LAG - 0.01, 0) == nil, "end lag blocks")
	assert(SwordCombo.next(state, now + SwordCombo.END_LAG, 0) == 1, "after the end lag the combo restarts")

	-- A pause longer than RESET mid-combo goes back to hit 1.
	local paused = SwordCombo.newState()
	SwordCombo.next(paused, 0, 0)
	assert(SwordCombo.next(paused, SwordCombo.RESET + 0.01, 0) == 1, "pause resets to hit 1")

	-- Slack lets the server accept a click slightly early.
	local slack = SwordCombo.newState()
	SwordCombo.next(slack, 0, 0)
	assert(SwordCombo.next(slack, SwordCombo.GAPS[1] - 0.05, 0.1) == 2, "slack accepts an early click")
end
