--!strict
-- The Bag's numbers and its pure list rules (docs/MVP-SPEC.md "Hotbar and Bag"): tabs, sorting, pages, equipment
-- slots, camera framing and timing. Checked by InventoryConfig.spec.luau; the client Bag system reads it.
local InventoryConfig = {}

-- One thing in the bag: `id` is an Items id, or "tool:<name>" for a held or stowed tool (kind "Weapon").
export type Entry = { id: string, name: string, kind: string, rarity: string, count: number }
export type Tab = { id: string, kinds: { [string]: boolean }?, weight: number }
export type Slot = { id: string, label: string, side: number, row: number, open: boolean }

-- `weight`: share of the tab row, by label length.
InventoryConfig.TABS = {
	{ id = "All", kinds = nil, weight = 0.14 },
	{ id = "Equipment", kinds = { Weapon = true, Blade = true }, weight = 0.28 },
	{ id = "Consumables", kinds = { Potion = true, Food = true, Remedy = true }, weight = 0.32 },
	{ id = "Materials", kinds = { Material = true, Trophy = true }, weight = 0.26 },
} :: { Tab }

InventoryConfig.SORTS = { "Type", "Name", "Rarity" }
InventoryConfig.KIND_ORDER =
	{ Weapon = 1, Potion = 2, Food = 3, Remedy = 4, Material = 5, Blade = 6, Trophy = 7 } :: { [string]: number }
InventoryConfig.KIND_NAME = {
	Weapon = "Weapon",
	Potion = "Potion",
	Food = "Food",
	Remedy = "First aid",
	Material = "Material",
	Blade = "Forged blade",
	Trophy = "Trophy",
} :: { [string]: string }

-- Around the character: side -1 is left of them, 1 right. Only an `open` slot works; the rest show a lock.
InventoryConfig.SLOTS = {
	{ id = "Head", label = "Head", side = -1, row = 1, open = false },
	{ id = "Chest", label = "Chest", side = -1, row = 2, open = false },
	{ id = "Legs", label = "Legs", side = -1, row = 3, open = false },
	{ id = "MainHand", label = "Main hand", side = 1, row = 1, open = true },
	{ id = "OffHand", label = "Off hand", side = 1, row = 2, open = false },
	{ id = "Accessory", label = "Accessory", side = 1, row = 3, open = false },
} :: { Slot }

InventoryConfig.GRID = {
	columns = 6,
	rows = 4,
	shortRows = 3, -- on a screen shorter than SHORT_SCREEN
	gap = 5,
	cellShare = 0.07, -- of the screen height
	cellMin = 44, -- a finger
	cellMax = 72,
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

-- The entries a tab shows, sorted. Rarity sorts the best first; ties fall back to type, then name.
function InventoryConfig.list(entries: { Entry }, tab: Tab, sortBy: string, rarityRank: { [string]: number }): { Entry }
	local shown: { Entry } = {}
	for _, entry in entries do
		if tab.kinds == nil or tab.kinds[entry.kind] then
			table.insert(shown, entry)
		end
	end
	table.sort(shown, function(a, b)
		local ra, rb = rarityRank[a.rarity] or 0, rarityRank[b.rarity] or 0
		if sortBy == "Rarity" and ra ~= rb then
			return ra > rb
		end
		local ka, kb = InventoryConfig.KIND_ORDER[a.kind] or 99, InventoryConfig.KIND_ORDER[b.kind] or 99
		if sortBy ~= "Name" and ka ~= kb then
			return ka < kb
		end
		return if a.name ~= b.name then a.name < b.name else a.id < b.id
	end)
	return shown
end

function InventoryConfig.pages(count: number, perPage: number): number
	return math.max(1, math.ceil(count / perPage))
end

-- How far the camera slides to its right so the character stands at `fraction` (0 left edge, 1 right) of the view.
function InventoryConfig.sideShift(fraction: number, distance: number, fov: number, aspect: number): number
	return (1 - 2 * fraction) * distance * math.tan(math.rad(fov / 2)) * aspect
end

return InventoryConfig
