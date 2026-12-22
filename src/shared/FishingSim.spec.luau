--!strict
-- Headless spec for the reeling minigame (`lune run test`): it is fair, always ends and replays exactly.
local FishData = require(script.Parent.FishData)
local FishingSim = require(script.Parent.FishingSim)

-- A player who sees the fish `lag` ticks late and holds while it is ahead of where the bar is heading.
local function play(params: FishingSim.Params, seed: number, lag: number): ({ number }, FishingSim.State)
	local state = FishingSim.new(params, seed)
	local flips, seen, held = {}, {}, false
	while state.result == nil do
		table.insert(seen, state.fish)
		local fish = seen[math.max(1, #seen - lag)]
		local want = fish > state.bar + params.bar // 2 + state.velocity * 8
		if want ~= held then
			held = want
			table.insert(flips, state.tick + 1)
		end
		FishingSim.step(state, held)
	end
	return flips, state
end

return function()
	local last = 2
	for _, rarity in FishData.RARITIES do
		local params = FishingSim.PARAMS[rarity.id]
		assert(params, `{rarity.id} has a game`)
		for key, value in params :: any do
			assert(value % 1 == 0 and value > 0, `{rarity.id}.{key} is a whole number`)
		end
		local won, idle, ticks = 0, 0, 0
		for seed = 1, 300 do
			local flips, state = play(params, seed * 7919, 7)
			assert(FishingSim.validFlips(flips), "a real game is a valid list")
			local result, length = FishingSim.replay(params, seed * 7919, flips)
			assert(result == state.result and length == state.tick, "the replay matches the game")
			won += if result == "Won" then 1 else 0
			ticks += length
			idle += if FishingSim.replay(params, seed * 7919, {}) == "Won" then 1 else 0
		end
		local rate = won / 300
		print(`  {rarity.id}: won {won}/300, idle {idle}/300, {string.format("%.1f", ticks / 300 / 30)} s`)
		assert(idle <= 15, `{rarity.id}: doing nothing rarely lands it`)
		assert(rate <= last + 0.05, `{rarity.id}: no easier than the one before`)
		last = rate
	end
	assert(last > 0.25, "a steady player can land a Mythic")

	assert(FishingSim.validFlips({}), "never touching the button is allowed")
	assert(not FishingSim.validFlips(nil), "not a list")
	assert(not FishingSim.validFlips({ 5, 5 }), "must rise")
	assert(not FishingSim.validFlips({ 1.5 }), "whole ticks")
	assert(not FishingSim.validFlips({ 0 / 0 }), "not NaN")
	assert(not FishingSim.validFlips({ FishingSim.MAX_TICKS + 1 }), "inside the game")
	assert(not FishingSim.validFlips({ a = 3 } :: any), "no named keys")
end
