--!strict
-- Headless spec for the ore rocks (`lune run test`).
local Frontier = require(script.Parent.Frontier)
local Items = require(script.Parent.Items)
local MiningConfig = require(script.Parent.MiningConfig)
local WorldLayout = require(script.Parent.WorldLayout)

local MAX_GOLD_AN_HOUR = 1500 -- solo and endless, like fishing

return function()
	local perHour = 0
	local seen: { [string]: boolean } = {}
	for i, spot in MiningConfig.SPOTS do
		local kind = MiningConfig.KINDS[spot.kind]
		assert(kind, `spot {i}: unknown rock {spot.kind}`)
		seen[spot.kind] = true
		local item = Items[kind.item]
		assert(item and item.sell, `{kind.id}: {kind.item} is not an item that sells`)
		perHour += (kind.min + kind.max) / 2 * item.sell * 3600 / kind.respawn
		if spot.from > 0 then
			local region = Frontier.regionAt(spot.at.X, spot.at.Y)
			assert(Frontier.isOpen(region, Frontier.CURRENT_WEEK), `spot {i} stands in a locked region`)
		else
			local mine = WorldLayout.UNDER.amethystMine
			local away = spot.at - mine.c
			assert(math.max(math.abs(away.X), math.abs(away.Y)) < 230, `spot {i} is outside the Hollow`)
			assert(spot.from > mine.floorY and spot.from < mine.ceilY, `spot {i} looks for ground above the roof`)
		end
		for j = 1, i - 1 do
			assert((MiningConfig.SPOTS[j].at - spot.at).Magnitude > 30, `spots {i} and {j} are too close`)
		end
	end
	for id, kind in MiningConfig.KINDS do
		assert(kind.id == id and seen[id], `{id}: no spot`)
		assert(kind.hp > 0 and kind.min >= 1 and kind.max >= kind.min, `{id}: numbers`)
	end
	-- even a player who is at every rock the moment it returns
	assert(perHour <= MAX_GOLD_AN_HOUR, `mining pays up to {perHour} gold an hour`)
	assert(MiningConfig.SWING_SLACK < MiningConfig.SWING_TIME / 2, "slack stays small")
	assert(MiningConfig.SERVER_RANGE > MiningConfig.RANGE, "the server forgives a little")
	assert(MiningConfig.scale(100, 100) == 1 and MiningConfig.scale(0, 100) == MiningConfig.SHRINK_TO, "scale")
	assert(MiningConfig.paid(10, 100) and not MiningConfig.paid(9, 100), "paid from a tenth of the work")
end
