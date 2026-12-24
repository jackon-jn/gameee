--!strict
-- Headless spec for the tool tiers and the hourly cap (`lune run test`).
local Forge = require(script.Parent.Forge)
local GatheringConfig = require(script.Parent.GatheringConfig)
local Items = require(script.Parent.Items)
local MiningConfig = require(script.Parent.MiningConfig)

return function()
	-- a tier only asks for goods that a tool of the tier before it can break
	local tierOf: { [string]: number } = {}
	for _, kind in MiningConfig.KINDS do
		tierOf[kind.item] = kind.tier
	end
	local best = Forge.RARITIES[#Forge.RARITIES].value
	for i, tier in GatheringConfig.TIERS do
		local before = GatheringConfig.TIERS[i - 1]
		if not before then
			assert(tier.gold == 0 and next(tier.cost) == nil, "the first tier is free")
			continue
		end
		assert(tier.damage > before.damage and tier.value > before.value, `{tier.name}: better than {before.name}`)
		assert(tier.gold > 0 and tier.value <= best, `{tier.name}: gold and forge value`)
		for item, n in tier.cost do
			assert(Items[item] and n >= 1 and n % 1 == 0, `{tier.name}: {item}`)
			assert((tierOf[item] or math.huge) < i, `{tier.name}: {item} needs the tool it makes`)
		end
	end

	local listed: { [string]: boolean } = {}
	for _, find in GatheringConfig.FINDS do
		assert(Items[find.item] and not listed[find.item] and #find.tip > 0, `find {find.item}`)
		listed[find.item] = true
	end
	for _, kind in MiningConfig.KINDS do
		assert(listed[kind.item], `{kind.item} has no page in Collections`)
	end

	assert(GatheringConfig.tierOf(nil) == 1 and GatheringConfig.tierOf(0 / 0) == 1, "no tier reads as the first")
	assert(GatheringConfig.tierOf(2) == 2 and GatheringConfig.tierOf(99) == #GatheringConfig.TIERS, "tier range")
	assert(GatheringConfig.lost({ IronOre = 12, Timber = 10 }).Timber == 3, "a shatter rounds up")

	local log: { GatheringConfig.Paid } = {}
	assert(GatheringConfig.left(log, 0) == GatheringConfig.MAX_GOLD_AN_HOUR, "a full hour to start with")
	GatheringConfig.pay(log, 0, 100)
	GatheringConfig.pay(log, 30, 100)
	GatheringConfig.pay(log, 70, 50)
	assert(#log == 2, "pay inside a minute is one entry")
	local left, wait = GatheringConfig.left(log, 100)
	assert(left == GatheringConfig.MAX_GOLD_AN_HOUR - 250 and wait == 3500, "spent, and when some comes back")
	assert(GatheringConfig.left(log, 3601) == GatheringConfig.MAX_GOLD_AN_HOUR - 50, "the oldest falls out")

	local over: { GatheringConfig.Paid } = {}
	GatheringConfig.pay(over, 0, 10)
	GatheringConfig.pay(over, 100, GatheringConfig.MAX_GOLD_AN_HOUR)
	left, wait = GatheringConfig.left(over, 200)
	assert(left == -10 and wait == 3500, "past the cap: the wait is until there is room again")
end
