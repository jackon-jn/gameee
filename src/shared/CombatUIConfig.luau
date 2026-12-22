--!strict
-- Combat HUD layout data (pure): slot list, hotbar size, sizes for desktop and touch, metres per stud.
local CombatUIConfig = {}

export type Slot = { id: string, key: string, kind: string }

-- Kinds: "attack", "move", "item", "ability", "ultimate".
CombatUIConfig.SLOTS = {
	{ id = "Attack", key = "LMB", kind = "attack" },
	{ id = "Dash", key = "Shift", kind = "move" },
	{ id = "Quick", key = "Z", kind = "item" },
	{ id = "Ability1", key = "E", kind = "ability" },
	{ id = "Ability2", key = "R", kind = "ability" },
	{ id = "Ability3", key = "F", kind = "ability" },
	{ id = "Ability4", key = "C", kind = "ability" },
	{ id = "Ultimate", key = "Q", kind = "ultimate" },
} :: { Slot }

-- The parchment hotbar at the bottom centre (client Hotbar): up to `slots` slots on keys 1 to 9, its bottom edge
-- `bottom` px above the screen's (clear of the key-hint line; on touch, of the touch row), the vitals above it.
CombatUIConfig.HOTBAR = { slots = 9, slot = 52, touchSlot = 42, gap = 6, bottom = 24, touchBottom = 82 }
CombatUIConfig.METRES_PER_STUD = 0.28
CombatUIConfig.STAMINA_HIDE_DELAY = 3 -- seconds a full stamina bar stays before it fades

-- Pixel sizes at scale 1; the touch layout multiplies every size and offset by SCALE.touch.
CombatUIConfig.SIZES = {
	attack = 80,
	ability = 44,
	ultimate = 64,
	small = 34, -- Dash and Quick item
	menu = 40,
	vitalsWidth = 340,
	vitalsHeight = 60, -- text row 16, health bar 22, stamina bar 16, two gaps of 3
} :: { [string]: number }

CombatUIConfig.SCALE = { desktop = 1, touch = 0.72 }

-- Slot centre relative to the Attack centre at scale 1 (+x right, +y down): abilities on an arc, the ultimate
-- outside it, Dash and Quick on a row under the arc.
CombatUIConfig.OFFSETS = {
	Attack = { x = 0, y = 0 },
	Ability1 = { x = -92, y = 0 },
	Ability2 = { x = -80, y = -46 },
	Ability3 = { x = -46, y = -80 },
	Ability4 = { x = 0, y = -92 },
	Ultimate = { x = -113, y = -113 },
	Dash = { x = -72, y = 36 },
	Quick = { x = -122, y = 36 },
} :: { [string]: { x: number, y: number } }

-- Touch hotbar slot size for a screen `width` px wide: the centred bar must end left of the skill cluster, whose
-- lowest-left slot (Quick) hangs level with it on the right edge. Full size on most phones, smaller on narrow ones
-- (a 667 px iPhone 7 gets 36 px), never under 28.
function CombatUIConfig.touchSlot(width: number): number
	local bar = CombatUIConfig.HOTBAR
	local sizes, quick = CombatUIConfig.SIZES, CombatUIConfig.OFFSETS.Quick
	-- the cluster's Attack centre sits 8 px plus half its size in from the right edge (CombatHud anchorX)
	local reserve = 8 + (sizes.attack / 2 - quick.x + sizes.small / 2) * CombatUIConfig.SCALE.touch
	local room = width - 2 * (reserve + bar.gap) - (bar.slots - 1) * bar.gap
	return math.clamp(math.floor(room / bar.slots), 28, bar.touchSlot)
end

return CombatUIConfig
