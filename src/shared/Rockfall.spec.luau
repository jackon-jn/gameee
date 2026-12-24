--!strict
-- Headless spec for falling rocks (`lune run test`). That one can be dodged with two broken legs is in Limbs.spec.
local GatheringConfig = require(script.Parent.GatheringConfig)
local MiningConfig = require(script.Parent.MiningConfig)
local Rockfall = require(script.Parent.Rockfall)

return function()
	local vein = assert(MiningConfig.KINDS[Rockfall.VEIN], "the vein is a kind")
	assert(vein.size, "and a rock, not a tree")

	-- mined with any tool that can, plain or critical, a vein loosens exactly one rock, and never with its last blow
	for tier = vein.tier, #GatheringConfig.TIERS do
		for _, times in { 1, MiningConfig.SWEET.multiplier } do
			local blow, health, rocks = GatheringConfig.TIERS[tier].damage * times, vein.hp, 0
			while health > 0 do
				local after = math.max(0, health - blow)
				if Rockfall.loosens(health, after, vein.hp) then
					rocks += 1
					assert(after > 0, `tier {tier}: the vein still stands when the rock comes loose`)
				end
				health = after
			end
			assert(rocks == 1, `tier {tier} x{times}: one rock, got {rocks}`)
		end
	end
	assert(not Rockfall.loosens(0, vein.hp, vein.hp), "a vein that comes back loosens nothing")

	local spot = Vector3.new(10, -400, 10)
	assert(Rockfall.hits(spot, spot + Vector3.new(0, 3, 0)), "right under it")
	assert(Rockfall.hits(spot, spot + Vector3.new(Rockfall.RADIUS, 3, 0)), "on the ring")
	assert(not Rockfall.hits(spot, spot + Vector3.new(Rockfall.RADIUS + 0.1, 3, 0)), "one step out")
	assert(not Rockfall.hits(spot, spot + Vector3.new(4, 3, 4)), "the ring is round")
	assert(not Rockfall.hits(spot, spot + Vector3.new(0, 30, 0)), "a level above")
end
