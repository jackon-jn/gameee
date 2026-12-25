--!strict
-- The Bag's numbers and its pure list rules (docs/MVP-SPEC.md "Hotbar and Bag"): tabs, sorting, stat previews,
-- equipment slots, camera framing and timing. Checked by InventoryConfig.spec.luau; the client Bag system reads it.
local InventoryConfig = {}

-- One thing in the bag: `id` is an Items id, "tool:<name>" for a held or stowed tool (kind "Weapon") or "fish:<id>".
-- `value` is what the whole stack sells for.
export type Entry = { id: string, name: string, kind: string, rarity: string, count: number, value: number }
-- What using or equipping something does to a stat: `delta` ("+40", "-7%") for the stats bar, `after` alone for a phone's.
export type Change = { delta: string, after: string, gain: boolean }
export type Tab = { id: string, kinds: { [string]: boolean }?, weight: number }
export type Slot = { id: string, label: string, side: number, row: number, shortRow: number?, open: boolean }

-- `weight`: share of the tab row, by label length; the narrowest is still a thumb (44 px) wide on a small phone.
InventoryConfig.TABS = {
	{ id = "All", kinds = nil, weight = 0.17 },
	{ id = "Equipment", kinds = { Weapon = true, Armour = true, Gear = true, Blade = true }, weight = 0.27 },
	{ id = "Consumables", kinds = { Potion = true, Food = true, Remedy = true }, weight = 0.31 },
	{ id = "Materials", kinds = { Material = true, Fish = true, Trophy = true }, weight = 0.25 },
} :: { Tab }

InventoryConfig.SORTS = { "Type", "Rarity", "Quantity", "Value" }
InventoryConfig.KIND_ORDER = {
	Weapon = 1,
	Gear = 2,
	Armour = 3,
	Potion = 4,
	Food = 5,
	Remedy = 6,
	Material = 7,
	Fish = 8,
	Blade = 9,
	Trophy = 10,
} :: { [string]: number }
InventoryConfig.KIND_NAME = {
	Weapon = "Weapon",
	Gear = "Equipment",
	Armour = "Limb gear",
	Potion = "Potion",
	Food = "Food",
	Remedy = "First aid",
	Material = "Material",
	Fish = "Fish",
	Blade = "Forged blade",
	Trophy = "Trophy",
} :: { [string]: string }

-- Around the character: side -1 is left of them, 1 right. The character faces the player, so their right arm and leg
-- are on the left. Only an `open` slot works; the rest show a lock, and a short screen leaves them out and puts
-- `shortRow` in the gap.
InventoryConfig.SLOTS = {
	{ id = "Head", label = "Head", side = -1, row = 1, open = true },
	{ id = "Chest", label = "Chest", side = -1, row = 2, open = true },
	{ id = "RightArm", label = "Right arm", side = -1, row = 3, open = true },
	{ id = "RightLeg", label = "Right leg", side = -1, row = 4, open = true },
	{ id = "MainHand", label = "Main hand", side = 1, row = 1, open = true },
	{ id = "OffHand", label = "Off hand", side = 1, row = 2, open = false },
	{ id = "LeftArm", label = "Left arm", side = 1, row = 3, open = true },
	{ id = "LeftLeg", label = "Left leg", side = 1, row = 4, open = true },
	{ id = "Accessory", label = "Accessory", side = 1, row = 5, shortRow = 2, open = true },
} :: { Slot }

InventoryConfig.GRID = {
	columns = 6,
	rows = 5, -- in view at most; the rest scrolls
	gap = 5,
	cellShare = 0.076, -- of the screen height
	cellMin = 44, -- a finger: every cell of the short layout
	cellWide = 50, -- the smallest on a bigger screen
	cellMax = 80,
}
InventoryConfig.SHORT_SCREEN = 520 -- px of height: phones get the short layout below this
InventoryConfig.NARROW_SCREEN = 700 -- px of width: and below this

InventoryConfig.CAMERA = {
	distance = 9.5, -- studs in front of the character
	fov = 50,
	lift = 0.2, -- studs above the root part
	turnRate = 10, -- 1/s, how fast the character turns to the camera
	dofFar = 0.6,
	dofRadius = 9,
}

-- Seconds. The camera leads, the slots follow, the panel lands last; closing runs everything back together.
InventoryConfig.TIME = {
	camera = 0.55,
	slotsDelay = 0.2,
	slotStagger = 0.04,
	pop = 0.25,
	panelDelay = 0.25,
	panel = 0.45,
	cellStagger = 0.012,
	close = 0.35,
}

-- The entries a tab shows, sorted. Rarity, Quantity and Value sort the most first; ties fall back to
-- type, then name.
function InventoryConfig.list(entries: { Entry }, tab: Tab, sortBy: string, rarityRank: { [string]: number }): { Entry }
	local shown: { Entry } = {}
	for _, entry in entries do
		if tab.kinds == nil or tab.kinds[entry.kind] then
			table.insert(shown, entry)
		end
	end
	table.sort(shown, function(a, b)
		local ma, mb = 0, 0
		if sortBy == "Rarity" then
			ma, mb = rarityRank[a.rarity] or 0, rarityRank[b.rarity] or 0
		elseif sortBy == "Quantity" then
			ma, mb = a.count, b.count
		elseif sortBy == "Value" then
			ma, mb = a.value, b.value
		end
		if ma ~= mb then
			return ma > mb
		end
		local ka, kb = InventoryConfig.KIND_ORDER[a.kind] or 99, InventoryConfig.KIND_ORDER[b.kind] or 99
		if ka ~= kb then
			return ka < kb
		end
		return if a.name ~= b.name then a.name < b.name else a.id < b.id
	end)
	return shown
end

-- "+25%" for speed and "+40" for health, or nil when nothing would change.
local function change(from: number, to: number, percent: boolean): Change?
	from, to = math.round(from), math.round(to)
	if from == to then
		return nil
	end
	local by = if percent then math.round((to / math.max(1, from) - 1) * 100) else to - from
	local sign = if by > 0 then "+" else ""
	return { delta = `{sign}{by}{if percent then "%" else ""}`, after = tostring(to), gain = to > from }
end

-- What a Consumables effect would do to the stats. `speed` already has the running buff (`buff`, 1 for none) in it,
-- and a new buff replaces that one.
function InventoryConfig.preview(
	effect: { heal: number?, speed: number? },
	now: { health: number, maxHealth: number, speed: number, buff: number }
): { [string]: Change }
	local changes: { [string]: Change } = {}
	if effect.heal then
		changes.Health = change(now.health, math.min(now.maxHealth, now.health + effect.heal), false) :: any
	end
	if effect.speed then
		changes.Speed = change(now.speed, now.speed / now.buff * effect.speed, true) :: any
	end
	return changes
end

-- How far the camera slides to its right so the character stands at `fraction` (0 left edge, 1 right) of the view.
function InventoryConfig.sideShift(fraction: number, distance: number, fov: number, aspect: number): number
	return (1 - 2 * fraction) * distance * math.tan(math.rad(fov / 2)) * aspect
end

return InventoryConfig
