--!strict
-- Headless spec for Mutations (`lune run test`).
local Mutations = require(script.Parent.Mutations)

return function()
	local zero = function()
		return 0
	end
	local high = function()
		return 0.99
	end
	assert(Mutations.roll(zero, {}) == nil, "no conditions, no mutation")
	assert(Mutations.roll(zero, { "Night" }) == "Moonlit", "night alone gives Moonlit")
	assert(Mutations.roll(zero, { "Night", "Storm" }) == "Storm-touched", "the rarer condition rolls first")
	assert(Mutations.roll(high, { "Night", "Storm", "Starfall" }) == nil, "failed rolls give nothing")
	assert(Mutations.roll(zero, { "Unknown" }) == nil, "unknown conditions are ignored")

	local seen: { [string]: boolean } = {}
	for _, m in Mutations.LIST do
		assert(not seen[m.id], `mutation {m.id} is listed once`)
		seen[m.id] = true
		assert(m.chance > 0 and m.chance < 1, `{m.id} chance is a probability`)
		assert(Mutations.get(m.id) == m, `get finds {m.id}`)
	end
end
