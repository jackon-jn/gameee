--!strict
-- Headless spec for ImpactConfig (`lune run test`).
local C = require(script.Parent.ImpactConfig)

-- What the changes { time, value } of one character draw: "P" or "D" for each picture.
local function shown(changes: { { any } }): string
	local out, last = "", -math.huge
	for _, change in changes do
		local answer = C.answer(change[2], change[1] - last, false, true)
		if answer then
			last = change[1]
			out ..= if answer.look == C.LOOKS.Parry then "P" else "D"
		end
	end
	return out
end

return function()
	-- which changes draw something
	assert(shown({ { 0, "parry|1" } }) == "P", "a parry")
	assert(shown({ { 0, 1 }, { 1, 2 } }) == "DD", "every new number is a dodge")
	assert(shown({ { 0, "hurt|1" }, { 1, "blockHit|2" }, { 2, "guardBreak|3" }, { 3, nil } }) == "", "nothing else")
	assert(shown({ { 0, "parry|1" }, { 1, "parry|2" } }) == "PP", "the next parry shows again")
	assert(shown({ { 0, "parry|1" }, { 0.39, "parry|2" }, { 0.41, "parry|3" } }) == "PP", "0.4 s between two")
	assert(shown({ { 0, "parry|1" }, { 0.2, 1 }, { 0.5, 2 } }) == "PD", "the gap is one for both kinds")
	assert(shown({ { 0, "hurt|1" }, { 0.1, "parry|2" } }) == "P", "what drew nothing starts no gap")

	-- how much of it
	for _, value in { "parry|1", 1 } :: { any } do
		local full, others = C.answer(value, 1, false, true), C.answer(value, 1, false, false)
		assert(full and full.rings and full.flash, "one's own: everything")
		assert(others and others.rings and not others.flash, "another player's never flashes the screen")
		local calm = C.answer(value, 1, true, true)
		assert(calm and not calm.rings and not calm.flash, "Reduced Motion: no rings, no flash")
		assert(calm.look.sparks.touch > 0, "Reduced Motion: the sparks stay")
	end

	-- bounds
	assert(C.GAP >= 0.4, "no more than 3 flashes a second")
	assert(C.GAP > C.ATTACKER_WINDOW, "one parry stops its attacker once, however often the blow hits")
	for name, look: C.Look in C.LOOKS :: { [string]: C.Look } do
		assert(look.sparks.touch < look.sparks.full, `{name}: phones draw fewer sparks`)
		assert(look.sparks.full + look.afterimages <= C.STREAKS, `{name}: fits the pool`)
		assert(look.freeze >= 0.04 and look.freeze <= 0.06, `{name}: freeze in 0.04..0.06`)
	end
	assert(C.LOOKS.Dodge.size < C.LOOKS.Parry.size and C.LOOKS.Parry.size <= 1, "the dodge is the smaller one")
	assert(C.SPARK.life[1] <= C.SPARK.life[2], "life range")
	assert(C.RING.from < C.RING.to and C.RING.to + 2 * C.RING.split <= C.CANVAS, "rings fit the canvas")
	assert(C.SPARK.to * 2 + C.SPARK.length <= C.CANVAS, "sparks fit the canvas")
	assert(C.FRINGE.seconds <= 0.05 and C.FRINGE.pixels >= 2 and C.FRINGE.pixels <= 3, "a short, thin colour split")
end
