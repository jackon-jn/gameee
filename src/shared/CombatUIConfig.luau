--!strict
-- Combat HUD layout data (pure): slot list, hotbar, vitals and menu sizes, sizes for desktop and touch, metres per stud.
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

-- The hotbar at the bottom centre (client Hotbar): `slots` slots on keys 1 to 6, its bottom edge `bottom` px above the
-- screen's (on touch, clear of the touch row), the vitals above it.
CombatUIConfig.HOTBAR = { slots = 6, slot = 48, touchSlot = 44, gap = 8, bottom = 16, touchBottom = 82 }
-- The vitals (CombatHud Vitals): a row of text, the health line, then the stamina and the mana line, `gap` px apart.
CombatUIConfig.VITALS = { width = 328, touchWidth = 262, text = 16, health = 8, line = 5, gap = 4, tall = 46 }
-- The system menu's buttons (CombatHud Menu): under the minimap, or in a row along the top on touch.
CombatUIConfig.MENU = { size = 32, touchSize = 44, gap = 6 }
CombatUIConfig.METRES_PER_STUD = 0.28

-- Pixel sizes at scale 1; the touch layout multiplies every size and offset by SCALE.touch.
CombatUIConfig.SIZES = {
	attack = 80,
	ability = 44,
	ultimate = 64,
	small = 34, -- Dash and Quick item
	skill = 48, -- a skill medallion, with a mouse or gamepad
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
-- lowest-left slot (Quick) hangs level with it on the right edge. Full size on most phones, smaller on narrow
-- ones, never under 28.
function CombatUIConfig.touchSlot(width: number): number
	local bar = CombatUIConfig.HOTBAR
	local sizes, quick = CombatUIConfig.SIZES, CombatUIConfig.OFFSETS.Quick
	-- the cluster's Attack centre sits 8 px plus half its size in from the right edge (CombatHud anchorX)
	local reserve = 8 + (sizes.attack / 2 - quick.x + sizes.small / 2) * CombatUIConfig.SCALE.touch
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
