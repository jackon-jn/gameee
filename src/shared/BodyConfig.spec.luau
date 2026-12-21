--!strict
-- Checks the fall tiers and damage: jumps never hurt, long falls do, teleports and glides do not count.
local BodyConfig = require(script.Parent.BodyConfig)

return function()
	local B = BodyConfig
	assert(B.fallTier(4) == "none" and B.fallTier(4.1) == "small" and B.fallTier(15.1) == "large", "tiers")
	-- A jump plus a double jump rises about 13.3 studs.
	assert(B.fallDamage(13.3) == 0 and B.fallDamage(15) == 0, "a double jump never hurts")
	assert(B.fallDamage(24) == 30 and B.fallDamage(70.7) >= 100, "damage grows with the drop")

	local speed = math.sqrt(2 * B.GRAVITY * 40)
	assert(math.abs(B.fallDrop(40, speed) - 40) < 1e-6, "a free fall counts in full")
	assert(B.fallDrop(500, 5) < 1, "a teleport or a lift down is no fall")
	assert(B.fallDrop(-3, 50) == 0, "never negative")

	assert(B.fallShake(100) == 1 and B.fallShake(16) > B.fallShake(10), "shake grows and is capped")
	assert(B.fallShake(3) == 0, "no shake for a small step")
end
