--!strict
-- Headless spec for BodyGear (`lune run test`): every piece is an item, the totals add up, an enemy never leaves a
-- piece the player owns, and a charm pays its exact share in whole gold.
local BodyGear = require(script.Parent.BodyGear)
local Items = require(script.Parent.Items)
local LimbGear = require(script.Parent.LimbGear)

return function()
	for id, piece in BodyGear.PIECES do
		local item = Items[id]
		assert(item and item.kind == "Gear" and item.sell == 0, `{id} is gear nobody buys`)
		assert(not LimbGear.PIECES[id], `{id} is not limb gear too`)
		assert(table.find(BodyGear.SLOTS, piece.slot), `{id} has a slot`)
		assert(
			(piece.slot == "Accessory") == (piece.health == nil),
			`{id}: armour adds health, a charm does not touch combat`
		)
		assert((piece.health or piece.gold or piece.luck) ~= nil, `{id} does something`)
	end
	for id, item in Items do
		assert(item.kind ~= "Gear" or BodyGear.PIECES[id], `{id} can be worn`)
	end
	assert(BodyGear.fits("IronHelm", "Head") and not BodyGear.fits("IronHelm", "Chest"), "a helm is for the head")
	assert(not BodyGear.fits("Splint", "Head") and not BodyGear.fits("IronHelm", "LeftArm"), "only gear, only its slot")

	local none = BodyGear.total(function()
		return nil
	end)
	assert(none.health == 0 and none.luck == 1 and none.gold == 0, "nothing worn changes nothing")
	local best = { Head = "StoneHelm", Chest = "StoneCuirass", Accessory = "CoinCharm" }
	local all = BodyGear.total(function(slot)
		return best[slot]
	end)
	assert(all.health == 45 and all.gold == 0.05 and all.luck == 1, "the best set adds 45 health")

	local owned: { [string]: boolean } = {}
	local function owns(id: string): boolean
		return owned[id] == true
	end
	for class: BodyGear.Class, chance in BodyGear.CHANCE do
		assert(BodyGear.drop(class, owns, chance, 0) == nil, `{class}: a roll at the chance misses`)
		for _ = 1, 20 do
			local id = BodyGear.drop(class, owns, 0, 0.999)
			if not id then
				break
			end
			assert(BodyGear.PIECES[id].class == class and not owned[id], `{class} leaves a new piece of its class`)
			owned[id] = true
		end
		assert(BodyGear.drop(class, owns, 0, 0) == nil, `{class}: nothing left to drop`)
	end
	for id in BodyGear.PIECES do
		assert(owned[id], `{id} can be found`)
	end

	local sum, carry = 0, 0
	for _ = 1, 100 do
		local paid
		paid, carry = BodyGear.bonus(15, 0.05, carry)
		assert(paid % 1 == 0 and carry >= 0 and carry < 1, "whole gold, a fraction carried")
		sum += paid
	end
	assert(sum == 75, `5% of 1500 is 75, not {sum}`)
	assert(BodyGear.bonus(200, 0, 0) == 0, "no charm, no gold")
end
