--!strict
-- Combat HUD layout data (pure): slot list, hotbar, vitals and menu sizes, sizes for desktop and touch, metres per stud.
local CombatUIConfig = {}

export type Slot = { id: string, key: string, pad: string, kind: string }

-- Kinds: "attack", "move", "item", "ability", "swap". `key` and `pad` are the letters shown on keyboard and gamepad; an ability
-- is bound to Enum.KeyCode[key] and Enum.KeyCode["Button" .. pad].
CombatUIConfig.SLOTS = {
	{ id = "Attack", key = "LMB", pad = "R2", kind = "attack" },
	{ id = "Dash", key = "Shift", pad = "B", kind = "move" },
	{ id = "Quick", key = "Z", pad = "D-pad", kind = "item" },
	{ id = "Ability1", key = "Q", pad = "L1", kind = "ability" },
	{ id = "Ability2", key = "E", pad = "R1", kind = "ability" },
	{ id = "Ability3", key = "R", pad = "Y", kind = "ability" },
	{ id = "Ability4", key = "Q", pad = "L1", kind = "ability" }, -- the second set, on the same keys after a swap
	{ id = "Ability5", key = "E", pad = "R1", kind = "ability" },
	{ id = "Ability6", key = "R", pad = "Y", kind = "ability" },
	{ id = "Swap", key = "V", pad = "L3", kind = "swap" },
} :: { Slot }

-- The hotbar at the bottom centre (client Hotbar): `slots` slots on keys 1 to 6, its bottom edge `bottom` px above the
-- screen's (on touch, clear of the touch row), the vitals above it.
CombatUIConfig.HOTBAR = { slots = 6, slot = 48, touchSlot = 44, gap = 8, bottom = 16, touchBottom = 82 }
-- The vitals (CombatHud Vitals): a row of text, the health line, then the stamina and the mana line, `gap` px apart.
CombatUIConfig.VITALS = { width = 328, touchWidth = 262, text = 16, health = 8, line = 5, gap = 4, tall = 46 }
-- The card of the chosen passive (CombatHud Passive), left of the hotbar. On touch it is `short` until it is tapped.
CombatUIConfig.PASSIVE = { width = 268, tall = 96, short = 46 }
-- The system menu's buttons (CombatHud Menu): under the minimap, or in a row along the top on touch.
CombatUIConfig.MENU = { size = 32, touchSize = 44, gap = 6 }
CombatUIConfig.METRES_PER_STUD = 0.28

-- Pixel sizes at scale 1; the touch layout multiplies every size and offset by SCALE.touch.
CombatUIConfig.SIZES = {
	attack = 80,
	ability = 54,
	small = 34, -- Dash, Quick item and Swap, and the set that waits (mouse or gamepad)
	skill = 48, -- a skill medallion, with a mouse or gamepad
} :: { [string]: number }

CombatUIConfig.SCALE = { desktop = 1, touch = 0.72 }

-- Slot centre relative to the Attack centre at scale 1 (+x right, +y down): Q E R on an arc from the
-- left to the top (both sets share it) and Swap after them, Dash and Quick on a row under it.
CombatUIConfig.OFFSETS = {
	Attack = { x = 0, y = 0 },
	Ability1 = { x = -116, y = -20 },
	Ability2 = { x = -92, y = -73 },
	Ability3 = { x = -46, y = -109 },
	Ability4 = { x = -116, y = -20 },
	Ability5 = { x = -92, y = -73 },
	Ability6 = { x = -46, y = -109 },
	Swap = { x = 11, y = -100 },
	Dash = { x = -72, y = 36 },
	Quick = { x = -122, y = 36 },
} :: { [string]: { x: number, y: number } }

-- Touch hotbar slot size for a screen `width` px wide: the centred bar must end left of the skill cluster, whose
-- leftmost slot is Ability1. Full size on most phones, smaller on narrow ones, never under 28.
function CombatUIConfig.touchSlot(width: number): number
	local bar = CombatUIConfig.HOTBAR
	local sizes, left = CombatUIConfig.SIZES, CombatUIConfig.OFFSETS.Ability1
	-- the cluster's Attack centre sits 8 px plus half its size in from the right edge (CombatHud anchorX)
	local reserve = 8 + (sizes.attack / 2 - left.x + sizes.ability / 2) * CombatUIConfig.SCALE.touch
	local room = width - 2 * (reserve + bar.gap) - (bar.slots - 1) * bar.gap
	return math.clamp(math.floor(room / bar.slots), 28, bar.touchSlot)
end

-- The desktop hotbar on a screen `width` px wide: the scale that fits it on a narrow window, and half its width.
function CombatUIConfig.bottomRow(width: number): { scale: number, half: number }
	local bar = CombatUIConfig.HOTBAR
	local full = bar.slots * bar.slot + (bar.slots - 1) * bar.gap
	local scale = math.clamp((width - 16) / full, 0.5, 1)
	return { scale = scale, half = full / 2 * scale }
end

-- Pixels from the bottom edge to the free space above the hotbar and the vitals.
function CombatUIConfig.stackTop(touch: boolean): number
	local bar = CombatUIConfig.HOTBAR
	local top = if touch then bar.touchBottom + bar.touchSlot else bar.bottom + bar.slot
	return top + bar.gap + CombatUIConfig.VITALS.tall + bar.gap
end

return CombatUIConfig
