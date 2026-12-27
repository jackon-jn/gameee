--!strict
-- The gear slots beside the character: arms and legs (the server's `LimbGear`), head, chest and accessory (`BodyGear`).
-- What is worn comes from player attributes; here are also the words of a slot's card. A worn piece is an entry like
-- any other, with the id `worn:<slot>`; Bag/init.luau shows and clicks it. Contract: docs/MVP-SPEC.md "Limb gear" and
-- "Body gear".
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BodyGear = require(ReplicatedStorage.Shared.BodyGear)
local FishData = require(ReplicatedStorage.Shared.FishData)
local Icons = require(script.Parent.Parent.Parent.Icons)
local InventoryConfig = require(ReplicatedStorage.Shared.InventoryConfig)
local InventoryUIBuilder = require(script.Parent.InventoryUIBuilder)
local Items = require(ReplicatedStorage.Shared.Items)
local LimbGear = require(ReplicatedStorage.Shared.LimbGear)
local Limbs = require(ReplicatedStorage.Shared.Limbs)
local Net = require(ReplicatedStorage.Shared.Net)
local ReputationConfig = require(ReplicatedStorage.Shared.ReputationConfig)
local Theme = require(script.Parent.Parent.Parent.Theme)

local WORN = "worn:"
local ICON = { Arm = "OffHand", Leg = "Legs" }
local HOW = { -- how an empty slot gets filled
	Arm = "Break an enemy's arm, then finish it: it drops a bracer.",
	Leg = "Break an enemy's leg, then finish it: it drops a greave.",
	Head = "Wolves, knights, wardens and the golem sometimes leave a helm.",
	Chest = "Wolves, knights, wardens and the golem sometimes leave armour.",
	Accessory = "Wolves, knights and wardens sometimes leave a charm.",
}

local player = Players.LocalPlayer
local labels: { [string]: string } = {}
for _, slot in InventoryConfig.SLOTS do
	labels[slot.id] = slot.label
end

local LimbSlots = {}

-- Every slot a piece of gear goes on.
LimbSlots.ORDER = {} :: { string }
for _, limb: string in Limbs.ORDER do
	table.insert(LimbSlots.ORDER, limb)
end
for _, slot: string in BodyGear.SLOTS do
	table.insert(LimbSlots.ORDER, slot)
end

local function limbAt(slot: string?): Limbs.Limb?
	return if slot and table.find(Limbs.ORDER, slot :: any) then slot :: Limbs.Limb else nil
end

local function wornLimb(limb: Limbs.Limb): LimbGear.Worn?
	return LimbGear.read(player, limb)
end

local function wornBody(slot: BodyGear.Slot): string?
	return BodyGear.read(player, slot)
end

-- The Items id worn on a slot.
function LimbSlots.worn(slot: string): string?
	local limb: Limbs.Limb? = limbAt(slot)
	if not limb then
		return wornBody(slot :: BodyGear.Slot)
	end
	local worn = wornLimb(limb)
	return if worn then worn.id else nil
end

-- The slot of a `worn:<slot>` entry, nil for a thing in the bag.
function LimbSlots.slotOf(id: string): string?
	return if string.sub(id, 1, #WORN) == WORN then string.sub(id, #WORN + 1) else nil
end

local function fits(id: string, slot: string): boolean
	local limb: Limbs.Limb? = limbAt(slot)
	return if limb then LimbGear.fits(id, limb) else BodyGear.fits(id, slot)
end

-- Asks the server to put a piece on `slot` (the one it goes on best without a slot), or with "" to take it off.
function LimbSlots.wear(id: string, slot: string?)
	local piece = BodyGear.PIECES[id]
	local on = slot or if piece then piece.slot else LimbGear.limbFor(id, wornLimb)
	if limbAt(on) then
		Net.fireServer("LimbGear.Wear", on, id)
	else
		Net.fireServer("BodyGear.Wear", on, id)
	end
end

-- The player attributes a slot is painted from.
function LimbSlots.attributes(slot: string): { string }
	local limb: Limbs.Limb? = limbAt(slot)
	return if limb
		then { LimbGear.attribute(limb), LimbGear.leftAttribute(limb) }
		else { BodyGear.attribute(slot :: BodyGear.Slot) }
end

-- The card's entry for a slot; for an empty one it only says how to fill it.
function LimbSlots.entry(slot: string): InventoryConfig.Entry
	local id = LimbSlots.worn(slot)
	local item = id and (Items :: any)[id]
	return {
		id = WORN .. slot,
		name = if item then item.name else labels[slot],
		kind = if limbAt(slot) then "Armour" else "Gear",
		rarity = if item then item.rarity else "Common",
		count = 1,
		value = 0,
	}
end

-- The Items id behind an entry.
function LimbSlots.itemId(entryId: string): string
	local slot = LimbSlots.slotOf(entryId)
	return slot and LimbSlots.worn(slot) or entryId
end

function LimbSlots.setIcon(image: ImageLabel, id: string): boolean
	local limbPiece, bodyPiece = LimbGear.PIECES[id], BodyGear.PIECES[id]
	if limbPiece then
		Icons.setBag(image, ICON[limbPiece.group])
	elseif bodyPiece then
		Icons.setBag(image, bodyPiece.slot)
	end
	return limbPiece ~= nil or bodyPiece ~= nil
end

local function bodyLines(piece: BodyGear.Piece): { string }
	local lines = {}
	if piece.health then
		table.insert(lines, `+{piece.health} max health`)
	end
	if piece.luck then
		table.insert(lines, `+{math.round((piece.luck - 1) * 100)}% fishing luck`)
	end
	if piece.gold then
		table.insert(lines, `+{math.round(piece.gold * 100)}% gold from enemies`)
	end
	return lines
end

-- What it does and how much is left: `count` pieces of it are in the bag.
function LimbSlots.lines(entry: InventoryConfig.Entry): { string }
	local slot = LimbSlots.slotOf(entry.id)
	local id = LimbSlots.itemId(entry.id)
	local limb: Limbs.Limb? = limbAt(slot)
	if slot and not LimbSlots.worn(slot) then
		return { HOW[if limb then LimbGear.group(limb) else slot] }
	elseif BodyGear.PIECES[id] then
		return bodyLines(BodyGear.PIECES[id])
	end
	local piece = LimbGear.PIECES[id]
	if not piece then
		return {}
	end
	local worn = limb and wornLimb(limb)
	local left = if worn then worn.left else LimbGear.spare(player, id, entry.count)
	local lines = {
		`Takes {math.round(piece.share * 100)}% of the harm to that {string.lower(piece.group)}`,
		if left > 0
			then `Durability {math.ceil(left)}/{piece.durability}`
			else "Worn out: it protects nothing until repaired",
	}
	local base = if worn then LimbGear.repairPrice(worn) else 0
	if base > 0 and not ReputationConfig.shown(player, base) then
		table.insert(lines, "No repairs while you are Wanted") -- why the card has no Repair button
	end
	return lines
end

-- What the repair of this entry's worn piece costs this player, nil when nothing is to repair or they are refused.
function LimbSlots.price(entry: InventoryConfig.Entry): number?
	local limb: Limbs.Limb? = limbAt(LimbSlots.slotOf(entry.id))
	local worn = limb and wornLimb(limb)
	local base = if worn then LimbGear.repairPrice(worn) else 0
	return if base > 0 then ReputationConfig.shown(player, base) else nil
end

-- Defense now, and with the entry worn (or taken off), in percent.
function LimbSlots.defense(entry: InventoryConfig.Entry?): (number, number)
	local now = LimbGear.defense(wornLimb)
	if not entry then
		return now, now
	end
	local limb: Limbs.Limb? = limbAt(LimbSlots.slotOf(entry.id))
	local put: LimbGear.Worn? = nil
	if not limb then
		if not LimbGear.PIECES[entry.id] then
			return now, now
		end
		limb = LimbGear.limbFor(entry.id, wornLimb)
		put = { id = entry.id, left = LimbGear.spare(player, entry.id, entry.count) }
	end
	return now, LimbGear.defense(function(other)
		return if other == limb then put else wornLimb(other)
	end)
end

-- What putting the entry on (or taking it off) adds to max health.
function LimbSlots.health(entry: InventoryConfig.Entry): number
	local piece = BodyGear.PIECES[entry.id]
	local slot = if piece then piece.slot else LimbSlots.slotOf(entry.id)
	if not slot then
		return 0
	end
	local after = BodyGear.total(function(other)
		if other ~= slot then
			return wornBody(other)
		end
		return if piece then entry.id else nil
	end)
	return after.health - BodyGear.total(wornBody).health
end

-- The slot under a point that `id` fits.
function LimbSlots.at(view: InventoryUIBuilder.View, id: string, x: number, y: number): string?
	if not view.parts.slots.Visible then
		return nil
	end
	for _, slot in LimbSlots.ORDER do
		local frame = view.slots[slot].frame
		local from, size = frame.AbsolutePosition, frame.AbsoluteSize
		if fits(id, slot) and x >= from.X and y >= from.Y and x <= from.X + size.X and y <= from.Y + size.Y then
			return slot
		end
	end
	return nil
end

local rarityOf = {}
for _, rarity in FishData.RARITIES do
	rarityOf[rarity.id] = rarity
end

-- Paints the slots: a worn piece's edge takes its rarity's colour, and glows above Common. With `lit`, the ones that
-- item fits turn gold as targets for a drag.
function LimbSlots.paint(view: InventoryUIBuilder.View, lit: string?)
	for _, id in LimbSlots.ORDER do
		local slot, worn = view.slots[id], LimbSlots.worn(id)
		local limb: Limbs.Limb? = limbAt(id)
		local target = lit ~= nil and fits(lit, id)
		Icons.setBag(slot.icon, if limb then ICON[LimbGear.group(limb)] else id)
		slot.icon.ImageTransparency = if worn then 0 else InventoryUIBuilder.EMPTY_SLOT
		slot.label.Text = if worn then (Items :: any)[worn].name else labels[id]
		local rarity = if worn then rarityOf[(Items :: any)[worn].rarity] else nil
		slot.stroke.Color = if target then Theme.GOLD elseif rarity then rarity.color else Theme.EDGE
		slot.stroke.Thickness = if target then 4 else 2
		slot.stroke.Transparency = if target or rarity then 0 else Theme.EDGE_ALPHA
		-- a hurt limb says so on its slot, in words as well as colour
		local status = if limb then Limbs.read(Players.LocalPlayer.Character, limb) else "Normal"
		local broken = status == "Broken"
		slot.label.TextColor3 = if broken then Theme.HEALTH else Theme.TEXT
		if status ~= "Normal" then
			slot.label.Text = `{status} {if limb then string.lower(LimbGear.group(limb)) else ""}`
			if broken and not target then
				slot.stroke.Color, slot.stroke.Thickness = Theme.HEALTH, 3
				slot.stroke.Transparency = 0
			end
		end
		slot.glow.Enabled = rarity ~= nil and rarity.rank > 1
		if rarity then
			slot.glow.Color = rarity.color
		end
		local piece = limb and wornLimb(limb) -- only limb gear wears out
		slot.wear.Visible = piece ~= nil
		if piece then
			local left = piece.left / LimbGear.PIECES[piece.id].durability
			slot.wearFill.Size = UDim2.fromScale(left, 1)
			slot.wear.BackgroundColor3 = if left > 0 then Theme.INK else Theme.WAX
		end
	end
end

return LimbSlots
