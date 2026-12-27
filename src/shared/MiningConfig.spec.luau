--!strict
-- Headless spec for the ore rocks, the trees and the sweet spot (`lune run test`).
local CaveLayout = require(script.Parent.CaveLayout)
local Frontier = require(script.Parent.Frontier)
local GatheringConfig = require(script.Parent.GatheringConfig)
local Items = require(script.Parent.Items)
local MiningConfig = require(script.Parent.MiningConfig)
local WorldLayout = require(script.Parent.WorldLayout)

return function()
	local seen: { [string]: boolean } = {}
	for i, spot in MiningConfig.SPOTS do
		local kind = MiningConfig.KINDS[spot.kind]
		assert(kind, `spot {i}: unknown rock {spot.kind}`)
		assert(kind.tool == "Pickaxe" and kind.size, `spot {i}: {spot.kind} is not a rock`)
		seen[spot.kind] = true
		local from = Vector3.new(spot.at.X, spot.from, spot.at.Y)
		local cave, room = CaveLayout.caveAt(from), CaveLayout.roomAt(from)
		if cave or spot.from > 0 then
			local region = Frontier.regionAt(spot.at.X, spot.at.Y)
			assert(Frontier.isOpen(region, Frontier.CURRENT_WEEK), `spot {i} stands in a locked region`)
		end
		if cave then
			assert(room, `spot {i} is in the rock of {cave.name}`)
			assert(kind.tier == room.level or kind.tier == 2, `spot {i}: {spot.kind} on level {room.level}`)
			assert(kind.glow or room.level == 1, `spot {i} is black in the dark of {cave.name}`)
		elseif spot.from < 0 then
			local mine = WorldLayout.UNDER.amethystMine
			local away = spot.at - mine.c
			assert(math.max(math.abs(away.X), math.abs(away.Y)) < 230, `spot {i} is outside the Hollow`)
			assert(spot.from > mine.floorY and spot.from < mine.ceilY, `spot {i} looks for ground above the roof`)
			assert(kind.glow, `spot {i} is black in the dark of the Hollow`)
		end
		for j = 1, i - 1 do
			local other = MiningConfig.SPOTS[j]
			local apart = Vector3.new(other.at.X, other.from, other.at.Y) - from
			-- the rocks of one yard may stand closer: they are where its art shows them
			local least = if spot.site and spot.site == other.site then 15 else 30
			assert(apart.Magnitude > least, `spots {i} and {j} are too close`)
		end
	end
	local inSites = 0
	for i, spot in MiningConfig.SPOTS do
		if spot.site then
			inSites += 1
			local pad
			for _, p in WorldLayout.PADS do
				pad = if p.id == spot.site then p else pad
			end
			assert(pad and (spot.at - pad.c).Magnitude <= pad.r, `spot {i} lies outside {spot.site}`)
		end
	end
	assert(inSites == 5, "five rocks stand in the special places")
	for model, id in MiningConfig.TREES do
		local kind = MiningConfig.KINDS[id]
		assert(kind and kind.tool == "Axe", `{model}: {id} is not a tree`)
		seen[id] = true
	end
	for id, kind in MiningConfig.KINDS do
		assert(kind.id == id and seen[id], `{id}: stands nowhere`)
		assert(kind.hp > 0 and kind.min >= 1 and kind.max >= kind.min and kind.respawn > 0, `{id}: numbers`)
		assert(table.find(GatheringConfig.TOOLS, kind.tool), `{id}: unknown tool {kind.tool}`)
		assert(GatheringConfig.TIERS[kind.tier], `{id}: unknown tier {kind.tier}`)
		local item = Items[kind.item]
		assert(item and item.sell and item.sell > 0, `{id}: {kind.item} is not an item that sells`)
	end

	assert(MiningConfig.SWING_SLACK < MiningConfig.SWING_TIME / 2, "slack stays small")
	assert(MiningConfig.scale(100, 100) == 1 and MiningConfig.scale(0, 100) == MiningConfig.SHRINK_TO, "scale")
	assert(MiningConfig.paid(10, 100) and not MiningConfig.paid(9, 100), "paid from a tenth of the work")
	assert(MiningConfig.onSpot(Vector3.new(61, 20, -1380)), "a herb never grows in a rock of the open land")
	assert(MiningConfig.onSpot(Vector3.new(-176, 8, -783)), "nor in one of a cave")
	assert(not MiningConfig.onSpot(Vector3.new(-176, -96, -783)), "a rock two levels up is not in the way")

	local node = Vector3.new(10, 0, 10)
	assert(math.abs(MiningConfig.around(node, Vector3.new(20, 5, 10))) < 1e-4, "+X is 0 degrees")
	assert(math.abs(MiningConfig.around(node, Vector3.new(10, 5, 20)) - 90) < 1e-4, "+Z is 90 degrees")
	assert(MiningConfig.isSweet(170, -170) and MiningConfig.isSweet(-170, 170), "the sweet spot wraps round the back")
	assert(MiningConfig.isSweet(0, 29) and not MiningConfig.isSweet(0, 30), "its edge")
	-- the next mark never covers the ground its finder already stands on
	assert(MiningConfig.SWEET.jumpMin > MiningConfig.SWEET.width, "a critical blow makes the player move")
end
