--!strict
-- Gear for the head, the chest and one charm: numbers and pure rules (docs/MVP-SPEC.md "Body gear"). A piece never
-- wears out, so one of each is enough. Items holds the names; the server system `BodyGear` holds who wears what.
local LimbGear = require(script.Parent.LimbGear)

export type Slot = "Head" | "Chest" | "Accessory"
export type Class = LimbGear.Class
-- `health` is added to max health; `luck` multiplies the fishing luck; `gold` is a share on top of won gold.
export type Piece = { slot: Slot, class: Class, health: number?, luck: number?, gold: number? }

local BodyGear = {}

BodyGear.SLOTS = { "Head", "Chest", "Accessory" } :: { Slot }

BodyGear.PIECES = {
	LeatherCap = { slot = "Head", class = "Leather", health = 5 },
	LeatherVest = { slot = "Chest", class = "Leather", health = 10 },
	IronHelm = { slot = "Head", class = "Iron", health = 10 },
	IronCuirass = { slot = "Chest", class = "Iron", health = 20 },
	StoneHelm = { slot = "Head", class = "Stone", health = 15 },
	StoneCuirass = { slot = "Chest", class = "Stone", health = 30 },
	AnglerCharm = { slot = "Accessory", class = "Leather", luck = 1.1 },
	CoinCharm = { slot = "Accessory", class = "Iron", gold = 0.05 },
} :: { [string]: Piece }

-- The chance that a fallen enemy of a class leaves a piece the player does not own yet.
BodyGear.CHANCE = { Leather = 0.12, Iron = 0.35, Stone = 0.5 } :: { [Class]: number }

-- The player attribute with what the worn pieces add to max health; Bloodline sets the humanoid from it.
BodyGear.HEALTH_ATTRIBUTE = "BodyGearHealth"

-- The player attribute that holds the Items id worn on a slot.
function BodyGear.attribute(slot: Slot): string
	return "Gear" .. slot
end

-- What `player` wears on a slot, from the attributes.
function BodyGear.read(player: Instance, slot: Slot): string?
	local id = player:GetAttribute(BodyGear.attribute(slot))
	return if type(id) == "string" and BodyGear.PIECES[id] then id else nil
end

function BodyGear.fits(id: string, slot: string): boolean
	local piece = BodyGear.PIECES[id]
	return piece ~= nil and piece.slot == slot
end

-- Everything the worn pieces add up to: max health, fishing luck (1 = none) and the share of extra gold.
function BodyGear.total(read: (Slot) -> string?): { health: number, luck: number, gold: number }
	local sum = { health = 0, luck = 1, gold = 0 }
	for _, slot: Slot in BodyGear.SLOTS do
		local id = read(slot)
		local piece = id and BodyGear.PIECES[id]
		if piece then
			sum.health += piece.health or 0
			sum.luck *= piece.luck or 1
			sum.gold += piece.gold or 0
		end
	end
	return sum
end

-- The piece a fallen enemy of `class` leaves, or nil: one the player does not own. `roll` and `which` are 0 to 1.
function BodyGear.drop(class: Class, owns: (id: string) -> boolean, roll: number, which: number): string?
	if roll >= BodyGear.CHANCE[class] then
		return nil
	end
	local open: { string } = {}
	for id, piece in BodyGear.PIECES do
		if piece.class == class and not owns(id) then
			table.insert(open, id)
		end
	end
	table.sort(open)
	return open[math.min(#open, math.floor(which * #open) + 1)]
end

-- The whole gold a charm adds to `amount` won, and the fraction to carry to the next time, so small wins count too.
function BodyGear.bonus(amount: number, share: number, carry: number): (number, number)
	local extra = amount * share + carry
	local paid = math.floor(extra + 1e-6)
	return paid, math.max(0, extra - paid)
end

return BodyGear
