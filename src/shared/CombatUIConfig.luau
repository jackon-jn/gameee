--!strict
-- Combat HUD layout data (pure): slot list, hotbar size, sizes for desktop and touch, metres per stud.
local CombatUIConfig = {}

export type Slot = { id: string, key: string, pad: string, kind: string }

-- Kinds: "attack", "move", "item", "ability". `key` and `pad` are the letters shown on keyboard and gamepad; an ability
-- is bound to Enum.KeyCode[key] and Enum.KeyCode["Button" .. pad].
CombatUIConfig.SLOTS = {
	{ id = "Attack", key = "LMB", pad = "R2", kind = "attack" },
	{ id = "Dash", key = "Shift", pad = "B", kind = "move" },
	{ id = "Quick", key = "Z", pad = "D-pad", kind = "item" },
	{ id = "Ability1", key = "Q", pad = "L1", kind = "ability" },
	{ id = "Ability2", key = "E", pad = "R1", kind = "ability" },
	{ id = "Ability3", key = "R", pad = "Y", kind = "ability" },
	{ id = "Ability4", key = "F", pad = "L3", kind = "ability" },
} :: { Slot }

-- The parchment hotbar at the bottom centre (client Hotbar): up to `slots` slots on keys 1 to 9 and 0, its bottom edge
-- `bottom` px above the screen's (clear of the key-hint line; on touch, of the touch row), the vitals above it.
CombatUIConfig.HOTBAR = { slots = 10, slot = 52, touchSlot = 42, gap = 6, bottom = 24, touchBottom = 82 }
CombatUIConfig.METRES_PER_STUD = 0.28
CombatUIConfig.BAR_HIDE_DELAY = 3 -- seconds a full stamina or mana bar stays before it fades

-- Pixel sizes at scale 1; the touch layout multiplies every size and offset by SCALE.touch.
CombatUIConfig.SIZES = {
	attack = 80,
	ability = 54,
	small = 34, -- Dash and Quick item
	menu = 40,
	vitalsWidth = 340,
	vitalsHeight = 79, -- text row 16, health bar 22, stamina and mana bars 16, three gaps of 3
} :: { [string]: number }

CombatUIConfig.SCALE = { desktop = 1, touch = 0.72 }

-- Slot centre relative to the Attack centre at scale 1 (+x right, +y down): Q E R F on an arc from
-- the left to the top, Dash and Quick on a row under it.
CombatUIConfig.OFFSETS = {
	Attack = { x = 0, y = 0 },
	Ability1 = { x = -116, y = -20 },
	Ability2 = { x = -92, y = -73 },
	Ability3 = { x = -46, y = -109 },
	Ability4 = { x = 11, y = -117 },
	Dash = { x = -72, y = 36 },
	Quick = { x = -122, y = 36 },
} :: { [string]: { x: number, y: number } }

-- Touch hotbar slot size for a screen `width` px wide: the centred bar must end left of the skill cluster, whose
-- leftmost slot is Ability1. Full size on wide phones, smaller on narrow ones, never under 28.
function CombatUIConfig.touchSlot(width: number): number
	local bar = CombatUIConfig.HOTBAR
	local sizes, left = CombatUIConfig.SIZES, CombatUIConfig.OFFSETS.Ability1
	-- the cluster's Attack centre sits 8 px plus half its size in from the right edge (CombatHud anchorX)
	local reserve = 8 + (sizes.attack / 2 - left.x + sizes.ability / 2) * CombatUIConfig.SCALE.touch
	local room = width - 2 * (reserve + bar.gap) - (bar.slots - 1) * bar.gap
	return math.clamp(math.floor(room / bar.slots), 28, bar.touchSlot)
end

return CombatUIConfig
