--!strict
-- Headless spec for how the villages' peoples react (`lune run test`).
local Races = require(script.Parent.Races)
local Villages = require(script.Parent.Villages)

return function()
	for id, village in Villages :: any do
		if type(village) == "table" and village.race then
			assert(Races.WAYS[village.race], `{id}: no ways for {village.race}`)
		end
	end
	for race, ways in Races.WAYS do
		local seen, delays = {}, {}
		for trait = 1, 6 do
			local reaction, delay = Races.react(race, trait)
			seen[reaction], delays[delay] = true, true
			assert(delay >= 0.3 and delay < 1, "quick, never at once")
		end
		local kinds, times = 0, 0
		for _ in seen do
			kinds += 1
		end
		for _ in delays do
			times += 1
		end
		assert(#ways > 0 and kinds >= 2 and times >= 3, `{race}: six people do not move as one`)
	end
	assert(Races.react("merfolk", 0) == Races.react("humans", 0), "unknown people act as humans")
end
