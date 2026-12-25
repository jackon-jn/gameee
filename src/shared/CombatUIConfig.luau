--!strict
-- Combat HUD layout data (pure): slot list, hotbar, vitals and menu sizes, sizes for desktop and touch, metres per stud.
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

-- The hotbar at the bottom centre (client Hotbar): `slots` slots on keys 1 to 6, its bottom edge `bottom` px above the
-- screen's (on touch, clear of the touch row), the vitals above it.
CombatUIConfig.HOTBAR = { slots = 6, slot = 48, touchSlot = 44, gap = 8, bottom = 16, touchBottom = 82 }
-- The vitals (CombatHud Vitals): a row of text, the health line, then the stamina and the mana line, `gap` px apart.
CombatUIConfig.VITALS = { width = 328, touchWidth = 262, text = 16, health = 8, line = 5, gap = 4, tall = 46 }
-- The system menu's buttons (CombatHud Menu): under the minimap, or in a row along the top on touch.
CombatUIConfig.MENU = { size = 32, touchSize = 44, gap = 6 }
CombatUIConfig.METRES_PER_STUD = 0.28

-- Pixel sizes: a skill medallion with a mouse or gamepad, and a skill button under a thumb (44 or more).
CombatUIConfig.SIZES = { skill = 48, touch = 46 }

-- Touch: Q E R F stand on an arc round Roblox's jump button, counted from its left side (0 degrees) up and over it. The
-- first one is high enough to clear the touch row under it.
CombatUIConfig.ARC = { radius = 121, first = 25.5, step = 26 }

-- The jump button, as Roblox places it: 70 px on screens whose short side is 500 or less, 120 px otherwise; `right` and
-- `bottom` are its centre's distance from those screen edges.
function CombatUIConfig.jump(big: boolean): { size: number, right: number, bottom: number }
	return if big then { size = 120, right = 110, bottom = 150 } else { size = 70, right = 60, bottom = 55 }
end

-- The centre of the arc's place `i` (1 is Q), from the right and bottom screen edges.
function CombatUIConfig.arc(i: number, big: boolean): { right: number, bottom: number }
	local jump, arc = CombatUIConfig.jump(big), CombatUIConfig.ARC
	local angle = math.rad(arc.first + (i - 1) * arc.step)
	return { right = jump.right + arc.radius * math.cos(angle), bottom = jump.bottom + arc.radius * math.sin(angle) }
end

-- How far the arc reaches in from the right screen edge.
function CombatUIConfig.touchReach(big: boolean): number
	return math.ceil(CombatUIConfig.arc(1, big).right + CombatUIConfig.SIZES.touch / 2)
end

-- Touch hotbar slot size on a phone `width` px wide: the bar must fit left of the skill arc. Where it does not fit
-- centred it slides left (client Hotbar). Full size on phones, never under 28.
function CombatUIConfig.touchSlot(width: number): number
	local bar = CombatUIConfig.HOTBAR
	local room = width - CombatUIConfig.touchReach(false) - 2 * bar.gap - (bar.slots - 1) * bar.gap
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
