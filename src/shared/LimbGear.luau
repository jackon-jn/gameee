--!strict
-- Gear for one arm or leg: numbers and pure rules (docs/MVP-SPEC.md "Limb gear"). A piece takes a share of the damage
-- done to the limb it is on, never of the health damage, until its durability runs out. Items holds the names; the
-- server system `LimbGear` holds who wears what.
local Limbs = require(script.Parent.Limbs)

export type Limb = Limbs.Limb
export type Group = "Arm" | "Leg"
export type Class = "Leather" | "Iron" | "Stone"
-- `share` of limb damage it takes; `durability` is how much it can take in all; `repair` is the gold from 0 to full.
export type Piece = { group: Group, class: Class, share: number, durability: number, repair: number }
export type Worn = { id: string, left: number }

local LimbGear = {}

LimbGear.STOCK = 2 -- enemies stop dropping a piece while this many are in the bag
LimbGear.LOOT_RADIUS = 60 -- studs from a fallen wolf or knight; bosses pay who fought them (BossCredit)

LimbGear.PIECES = {
	LeatherBracer = { group = "Arm", class = "Leather", share = 0.25, durability = 60, repair = 20 },
	LeatherGreave = { group = "Leg", class = "Leather", share = 0.25, durability = 60, repair = 20 },
	IronBracer = { group = "Arm", class = "Iron", share = 0.4, durability = 120, repair = 60 },
	IronGreave = { group = "Leg", class = "Iron", share = 0.4, durability = 120, repair = 60 },
	StoneBracer = { group = "Arm", class = "Stone", share = 0.55, durability = 200, repair = 120 },
	StoneGreave = { group = "Leg", class = "Stone", share = 0.55, durability = 200, repair = 120 },
} :: { [string]: Piece }

-- The player attributes the client reads: the piece on a limb, the durability it has left, and the durabilities of the
-- pieces of an item in the bag that are not full, as "10,50".
function LimbGear.attribute(limb: Limb): string
	return "Gear" .. limb
end

function LimbGear.leftAttribute(limb: Limb): string
	return "GearLeft" .. limb
end

function LimbGear.usedAttribute(id: string): string
	return "GearUsed" .. id
end

function LimbGear.group(limb: Limb): Group
	return if limb == "LeftArm" or limb == "RightArm" then "Arm" else "Leg"
end

function LimbGear.fits(id: string, limb: Limb): boolean
	local piece = LimbGear.PIECES[id]
	return piece ~= nil and piece.group == LimbGear.group(limb)
end

-- What `player` wears on a limb, from the attributes.
function LimbGear.read(player: Instance, limb: Limb): Worn?
	local id, left = player:GetAttribute(LimbGear.attribute(limb)), player:GetAttribute(LimbGear.leftAttribute(limb))
	return if type(id) == "string"
			and LimbGear.PIECES[id]
			and type(left) == "number"
		then { id = id, left = left }
		else nil
end

-- Limb damage `amount` on a limb wearing `worn`: what still reaches the limb, and the durability left.
function LimbGear.absorb(worn: Worn, amount: number): (number, number)
	local taken = math.clamp(amount * LimbGear.PIECES[worn.id].share, 0, worn.left)
	return amount - taken, worn.left - taken
end

-- The share of limb damage a piece takes now: 0 once it is worn out.
function LimbGear.protection(worn: Worn?): number
	return if worn and worn.left > 0 then LimbGear.PIECES[worn.id].share else 0
end

-- The limb a piece goes on when none is named: the one of its two that is protected least, right first.
function LimbGear.limbFor(id: string, read: (Limb) -> Worn?): Limb
	local group = LimbGear.PIECES[id].group
	local right: Limb = if group == "Arm" then "RightArm" else "RightLeg"
	local left: Limb = if group == "Arm" then "LeftArm" else "LeftLeg"
	local onRight, onLeft = read(right), read(left)
	if not onRight or not onLeft then
		return if onRight then left else right
	end
	return if LimbGear.protection(onLeft) < LimbGear.protection(onRight) then left else right
end

-- Whole gold to make a worn piece full again; 0 when it is.
function LimbGear.repairPrice(worn: Worn): number
	local piece = LimbGear.PIECES[worn.id]
	return math.ceil(piece.repair * (1 - math.clamp(worn.left / piece.durability, 0, 1)))
end

-- Limb protection over the whole body, in percent, for the stats sheet.
function LimbGear.defense(read: (Limb) -> Worn?): number
	local sum = 0
	for _, limb: Limb in Limbs.ORDER do
		sum += LimbGear.protection(read(limb))
	end
	return sum / #Limbs.ORDER * 100
end

-- `count` pieces of an item in the bag, of which `used` (durabilities) are not full. Takes the best one: its
-- durability, and `used` without it.
function LimbGear.take(id: string, count: number, used: { number }): (number, { number })
	local rest = table.clone(used)
	table.sort(rest)
	while #rest > count do -- used pieces that were dropped and lost
		table.remove(rest, 1)
	end
	if count > #rest then
		return LimbGear.PIECES[id].durability, rest
	end
	return table.remove(rest) or LimbGear.PIECES[id].durability, rest
end

-- The durability of the piece of `id` that would be put on next, from the attributes.
function LimbGear.spare(player: Instance, id: string, count: number): number
	local used = {}
	local text = player:GetAttribute(LimbGear.usedAttribute(id))
	for _, left in string.split(if type(text) == "string" then text else "", ",") do
		table.insert(used, tonumber(left) or nil :: any)
	end
	return (LimbGear.take(id, count, used))
end

return LimbGear
