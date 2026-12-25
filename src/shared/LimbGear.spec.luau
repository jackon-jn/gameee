--!strict
-- Headless spec for LimbGear (`lune run test`): every piece is an item, protection and wear hold, taking a piece off
-- or carrying it never repairs it.
local Bosses = require(script.Parent.Bosses)
local Items = require(script.Parent.Items)
local LimbGear = require(script.Parent.LimbGear)
local Limbs = require(script.Parent.Limbs)

return function()
	for id, piece in LimbGear.PIECES do
		local item = Items[id]
		assert(item and item.kind == "Armour" and item.sell == 0, `{id} is armour nobody buys`)
		assert(
			id == piece.class .. (if piece.group == "Arm" then "Bracer" else "Greave"),
			`{id} is named for its class`
		)
		assert(piece.share > 0 and piece.share < 1 and piece.durability > 0 and piece.repair > 0, `{id} has numbers`)
	end
	for id, item in Items do
		assert(item.kind ~= "Armour" or LimbGear.PIECES[id], `{id} can be worn`)
	end
	assert(
		LimbGear.fits("IronBracer", "LeftArm") and not LimbGear.fits("IronBracer", "LeftLeg"),
		"bracers are for arms"
	)
	assert(not LimbGear.fits("Splint", "LeftArm"), "only gear is worn")

	local through, left = LimbGear.absorb({ id = "LeatherGreave", left = 60 }, Limbs.HEALTH)
	assert(through == 45 and left == 45, "leather takes a quarter")
	-- gear decides what the weakest swipe does to a sprained limb
	local swipe = math.huge
	for _, mini in Bosses.MINI do
		swipe = math.min(swipe, mini.swipeDamage)
	end
	local _, status = Limbs.damage(Limbs.SPRAIN_HEALTH, "Sprained", swipe)
	assert(status == "Broken", "bare, it breaks")
	local behind = LimbGear.absorb({ id = "IronBracer", left = 120 }, swipe)
	local _, saved = Limbs.damage(Limbs.SPRAIN_HEALTH, "Sprained", behind)
	assert(saved == "Sprained", "a fresh iron bracer saves it")
	through, left = LimbGear.absorb({ id = "LeatherGreave", left = 5 }, 60)
	assert(through == 55 and left == 0, "it takes no more than it has left")
	through, left = LimbGear.absorb({ id = "StoneGreave", left = 0 }, 60)
	assert(through == 60 and left == 0, "worn out, it does nothing")

	local worn: { [string]: LimbGear.Worn } = {}
	local function read(limb: Limbs.Limb): LimbGear.Worn?
		return worn[limb]
	end
	assert(LimbGear.limbFor("IronBracer", read) == "RightArm", "right first")
	worn.RightArm = { id = "StoneBracer", left = 0 }
	assert(LimbGear.limbFor("IronBracer", read) == "LeftArm", "then the empty one")
	worn.LeftArm = { id = "IronBracer", left = 120 }
	assert(LimbGear.limbFor("IronBracer", read) == "RightArm", "then the worn-out one")
	worn.RightArm.left = 200
	assert(LimbGear.limbFor("IronBracer", read) == "LeftArm", "then the weaker one")
	assert(math.abs(LimbGear.defense(read) - (55 + 40) / 4) < 1e-6, "defense is the mean of the four limbs")

	assert(LimbGear.repairPrice({ id = "IronBracer", left = 120 }) == 0, "nothing to repair")
	assert(LimbGear.repairPrice({ id = "IronBracer", left = 119.9 }) == 1, "never free")
	assert(LimbGear.repairPrice({ id = "IronBracer", left = 0 }) == 60, "the full price")

	local got, rest = LimbGear.take("IronBracer", 3, { 10, 50 })
	assert(got == 120 and #rest == 2, "a full one first")
	got, rest = LimbGear.take("IronBracer", 2, { 50, 10 })
	assert(got == 50 and #rest == 1 and rest[1] == 10, "then the best used one")
	got, rest = LimbGear.take("IronBracer", 1, { 50, 10 })
	assert(got == 50 and #rest == 0, "used ones that were lost are forgotten")

	local attributes: { [string]: any } = { GearUsedIronBracer = "10.5,50" }
	local player: any = {
		GetAttribute = function(_, name: string): any
			return attributes[name]
		end,
	}
	assert(LimbGear.spare(player, "IronBracer", 2) == 50, "the client works out the same piece")
	assert(LimbGear.spare(player, "StoneBracer", 1) == 200, "full when none is used")
end
