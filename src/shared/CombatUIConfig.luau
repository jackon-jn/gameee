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

-- The bottom centre: with a mouse or gamepad one line of `slots` `slot` px places (Q E R F and two potions, CombatHud),
-- `bottom` px above the screen edge; on touch Tools and the two potions, `touchBottom` px up, clear of the touch row, and
-- the vitals lie along the bottom edge (with a mouse or gamepad they stand above the line). The tools on keys 1 to 6 (client Hotbar) show only when wanted, `tool` px on a PC.
CombatUIConfig.HOTBAR = { slots = 6, slot = 64, tool = 40, touchSlot = 44, gap = 8, bottom = 16, touchBottom = 82 }
-- The vitals (CombatHud Vitals): a row of text, the health line, the stamina and the mana line, then the row of what is
-- on you (buffs, debuffs, hurt limbs), `gap` px apart.
CombatUIConfig.VITALS =
	{ width = 328, touchWidth = 220, touchBottom = 8, text = 16, health = 8, line = 5, chips = 16, gap = 4, tall = 66 }
-- The system menu's buttons (CombatHud Menu): under the minimap, or in a row along the top on touch.
CombatUIConfig.MENU = { size = 32, touchSize = 44, gap = 6 }
CombatUIConfig.METRES_PER_STUD = 0.28

-- Pixel sizes: a skill medallion with a mouse or gamepad, and a skill button under a thumb (44 or more).
CombatUIConfig.SIZES = { skill = 48, touch = 46 }

-- Touch: Q E R F stand on an arc round Roblox's jump button, counted from its left side (0 degrees) up and over it. The
-- first one is high enough to clear the touch row under it.
CombatUIConfig.ARC = { radius = 130, first = 24.5, step = 26 }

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

-- The tool bar's slot size and slots per row in `room` px: one row of all six, or two rows of three where that row would
-- take a slot under the touch size.
function CombatUIConfig.barFit(room: number, most: number): (number, number)
	local bar = CombatUIConfig.HOTBAR
	local function fit(across: number): number
		return math.floor((room - (across - 1) * bar.gap) / across)
	end
	local across = if fit(bar.slots) < bar.touchSlot then bar.slots // 2 else bar.slots
	return math.clamp(fit(across), bar.touchSlot, most), across
end

-- The touch tool bar on a screen `width` px wide: it must fit left of the skill arc. Where it does not fit centred it
-- slides left (client Hotbar).
function CombatUIConfig.touchSlot(width: number): (number, number)
	local bar = CombatUIConfig.HOTBAR
	return CombatUIConfig.barFit(width - CombatUIConfig.touchReach(false) - 2 * bar.gap, bar.touchSlot)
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
	if touch then
		return bar.touchBottom + CombatUIConfig.SIZES.touch + bar.gap
	end
	return bar.bottom + bar.slot + bar.gap + CombatUIConfig.VITALS.tall + bar.gap
end

-- The touch vitals' centre from the left edge of a screen `width` px wide: the middle, or left of it where the movement
-- row (up to three 56 px buttons, 64 apart, left of the jump button) would reach into them.
function CombatUIConfig.vitalsCentre(width: number, big: boolean): number
	local jumpLeft = if big then 170 else 95 -- as Theme.touchRowPosition
	local row = jumpLeft + 10 + 2 * 64 + 56
	return math.min(width / 2, width - row - CombatUIConfig.HOTBAR.gap - CombatUIConfig.VITALS.touchWidth / 2)
end

-- Where hints, story lines and chips stand: above the tool bar's row, which opens at `stackTop` (client Hotbar).
function CombatUIConfig.lineTop(touch: boolean): number
	local bar = CombatUIConfig.HOTBAR
	return CombatUIConfig.stackTop(touch) + (if touch then bar.touchSlot else bar.tool) + bar.gap
end

-- How far right of and under the middle of a touch screen the tracked spot's marker may stand (client BeaconMark): its
-- words, `half` px to each side of it and `foot` px under it, keep off the skill arc and the potions.
function CombatUIConfig.beaconLimit(view: Vector2, half: number, foot: number): Vector2
	local reach = CombatUIConfig.touchReach(math.min(view.X, view.Y) > 500)
	return Vector2.new(view.X / 2 - reach - half, view.Y / 2 - CombatUIConfig.stackTop(true) - foot)
end

-- The width of a centred parchment line with a mouse or gamepad, at most `most`: clear of the skill cluster (`reach` px
-- on each side) and of the minimap column (`column` px on the right, and the same on the left to stay centred). A window
-- too narrow for that keeps a readable line and lets it cover.
function CombatUIConfig.lineWidth(screen: number, reach: number, column: number, most: number): number
	return math.max(math.min(most, screen - 2 * math.max(reach, column)), math.min(260, screen * 0.92))
end

return CombatUIConfig
