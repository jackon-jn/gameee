--!strict
-- The four arm and leg slots beside the character: what is worn on them (player attributes from the server's
-- `LimbGear`), how worn it is, and the words of its card. A worn piece is an entry like any other, with the id
-- `worn:<limb>`; Bag/init.luau shows and clicks it. Contract: docs/MVP-SPEC.md "Limb gear".
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Icons = require(script.Parent.Parent.Parent.Icons)
local InventoryConfig = require(ReplicatedStorage.Shared.InventoryConfig)
local InventoryUIBuilder = require(script.Parent.InventoryUIBuilder)
local Items = require(ReplicatedStorage.Shared.Items)
local LimbGear = require(ReplicatedStorage.Shared.LimbGear)
local Limbs = require(ReplicatedStorage.Shared.Limbs)
local Theme = require(script.Parent.Parent.Parent.Theme)

local WORN = "worn:"
local ICON = { Arm = "OffHand", Leg = "Legs" }

local player = Players.LocalPlayer
local labels: { [string]: string } = {}
for _, slot in InventoryConfig.SLOTS do
	labels[slot.id] = slot.label
end

local LimbSlots = {}

function LimbSlots.read(limb: Limbs.Limb): LimbGear.Worn?
	return LimbGear.read(player, limb)
end

-- The limb of a `worn:<limb>` entry, nil for a thing in the bag.
function LimbSlots.limbOf(id: string): Limbs.Limb?
	return if string.sub(id, 1, #WORN) == WORN then string.sub(id, #WORN + 1) :: Limbs.Limb else nil
end

-- The card's entry for a slot; for an empty one it only says how to fill it.
function LimbSlots.entry(limb: Limbs.Limb): InventoryConfig.Entry
	local worn = LimbSlots.read(limb)
	local item = worn and (Items :: any)[worn.id]
	return {
		id = WORN .. limb,
		name = if item then item.name else labels[limb],
		kind = "Armour",
		rarity = if item then item.rarity else "Common",
		count = 1,
		value = 0,
	}
end

-- The Items id behind an entry.
function LimbSlots.itemId(entryId: string): string
	local limb: Limbs.Limb? = LimbSlots.limbOf(entryId)
	local worn = limb and LimbSlots.read(limb)
	return if worn then worn.id else entryId
end

function LimbSlots.setIcon(image: ImageLabel, id: string): boolean
	local piece = LimbGear.PIECES[id]
	if piece then
		Icons.setBag(image, ICON[piece.group])
	end
	return piece ~= nil
end

-- What it does and how much is left: `count` pieces of it are in the bag.
function LimbSlots.lines(entry: InventoryConfig.Entry): { string }
	local limb: Limbs.Limb? = LimbSlots.limbOf(entry.id)
	local worn = if limb
		then LimbSlots.read(limb)
		elseif LimbGear.PIECES[entry.id] then {
			id = entry.id,
			left = LimbGear.spare(player, entry.id, entry.count),
		}
		else nil
	if not worn then
		if not limb then
			return {}
		end
		local arm = LimbGear.group(limb) == "Arm"
		return {
			if arm
				then "Break an enemy's arm, then finish it: it drops a bracer."
				else "Break an enemy's leg, then finish it: it drops a greave.",
		}
	end
	local piece = LimbGear.PIECES[worn.id]
	local lines = {
		`Takes {math.round(piece.share * 100)}% of the harm to that {string.lower(piece.group)}`,
		`Durability {math.ceil(worn.left)}/{piece.durability}`,
	}
	if worn.left <= 0 then
		lines[2] = "Worn out: it protects nothing until repaired"
	end
	return lines
end

-- Gold to repair the worn piece of this entry, nil when there is nothing to repair.
function LimbSlots.price(entry: InventoryConfig.Entry): number?
	local limb: Limbs.Limb? = LimbSlots.limbOf(entry.id)
	local worn = limb and LimbSlots.read(limb)
	local price = if worn then LimbGear.repairPrice(worn) else 0
	return if price > 0 then price else nil
end

-- Defense now, and with the entry worn (or taken off), in percent.
function LimbSlots.defense(entry: InventoryConfig.Entry?): (number, number)
	local now = LimbGear.defense(LimbSlots.read)
	if not entry then
		return now, now
	end
	local limb: Limbs.Limb? = LimbSlots.limbOf(entry.id)
	local put: LimbGear.Worn? = nil
	if not limb then
		if not LimbGear.PIECES[entry.id] then
			return now, now
		end
		limb = LimbGear.limbFor(entry.id, LimbSlots.read)
		put = { id = entry.id, left = LimbGear.spare(player, entry.id, entry.count) }
	end
	return now, LimbGear.defense(function(other)
		return if other == limb then put else LimbSlots.read(other)
	end)
end

-- The slot under a point that `id` fits.
function LimbSlots.at(view: InventoryUIBuilder.View, id: string, x: number, y: number): Limbs.Limb?
	if not view.parts.slots.Visible then
		return nil
	end
	for _, limb: Limbs.Limb in Limbs.ORDER do
		local frame = view.slots[limb].frame
		local from, size = frame.AbsolutePosition, frame.AbsoluteSize
		if
			LimbGear.fits(id, limb)
			and x >= from.X
			and y >= from.Y
			and x <= from.X + size.X
			and y <= from.Y + size.Y
		then
			return limb
		end
	end
	return nil
end

-- Paints the slots; with `lit`, the ones that item fits glow as targets for a drag.
function LimbSlots.paint(view: InventoryUIBuilder.View, lit: string?)
	for _, limb: Limbs.Limb in Limbs.ORDER do
		local slot, worn = view.slots[limb], LimbSlots.read(limb)
		local target = lit ~= nil and LimbGear.fits(lit, limb)
		Icons.setBag(slot.icon, ICON[LimbGear.group(limb)])
		slot.icon.ImageTransparency = if worn then 0 else InventoryUIBuilder.EMPTY_SLOT
		slot.label.Text = if worn then (Items :: any)[worn.id].name else labels[limb]
		slot.stroke.Color = if target then Theme.GOLD else Theme.TAN
		slot.stroke.Thickness = if target then 4 else 2
		slot.wear.Visible = worn ~= nil
		if worn then
			local left = worn.left / LimbGear.PIECES[worn.id].durability
			slot.wearFill.Size = UDim2.fromScale(left, 1)
			slot.wear.BackgroundColor3 = if left > 0 then Theme.INK else Theme.WAX
		end
	end
end

return LimbSlots
