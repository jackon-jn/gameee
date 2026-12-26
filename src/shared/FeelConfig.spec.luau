--!strict
-- Headless spec for FeelConfig (`lune run test`).
local FeelConfig = require(script.Parent.FeelConfig)

return function()
	local C = FeelConfig
	for _, name in { "small", "medium", "large" } do
		local tier = C.TIERS[name]
		assert(tier, `tier {name} exists`)
		assert(tier.trauma > 0 and tier.trauma <= 1, `{name} trauma in 0..1`)
		assert(tier.hitstop >= 0 and tier.hitstop <= 0.07, `{name} hitstop in 0..0.07`)
	end
	assert(C.TIERS.small.trauma < C.TIERS.medium.trauma and C.TIERS.medium.trauma < C.TIERS.large.trauma, "tiers grow")
	assert(C.TIERS[C.BOSS_HIT_TIER] and C.TIERS[C.BOSS_DEATH_TIER], "boss tiers exist")
	assert(C.SHAKE.maxOffset > 0 and C.SHAKE.maxRollDeg >= 0 and C.SHAKE.decay > 0 and C.SHAKE.frequency > 0, "shake")
	assert(C.SCALE >= 0 and C.SCALE <= 1, "scale in 0..1")
	assert(C.HIT_RADIUS > 0 and C.BOSS_DEATH_RADIUS > 0, "radii")
end
