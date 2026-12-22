--!strict
-- How each weapon type blocks (poses: `block` in scripts/style_design.luau, effects: client WeaponFx.Blocks, spec:
-- docs/anims/block.md). A block raised just before the blow lands is a parry: no damage, and the attacker is thrown back.
local WeaponStyles = require(script.Parent.WeaponStyles)

export type Block = {
	name: string, -- on the block button
	through: number, -- share of the damage a blocked hit still does
	cost: number, -- guard spent on it (Weapons.GUARD.full = 100)
	perfect: number, -- seconds after raising it in which a hit is parried
	push: number, -- studs/s a blocked attacker is pushed back; a parry pushes by PARRY_PUSH
	style: string?, -- how the weapon is held, when it is more than a pose: "whirl" (spins), "plant" (stands on
	-- the floor) or "brace" (the left hand holds the flat of the blade)
}

local WeaponBlocks = {}

WeaponBlocks.PARRY_PUSH = 45

local function block(name: string, through: number, cost: number, perfect: number, push: number, style: string?): Block
	return { name = name, through = through, cost = cost, perfect = perfect, push = push, style = style }
end

WeaponBlocks.DATA = {
	Sword = block("Parry", 0.2, 25, 0.25, 0),
	Katana = block("Deflect", 0.2, 25, 0.35, 0), -- the widest parry
	Daggers = block("Cross Guard", 0.25, 20, 0.25, 0),
	Gauntlets = block("Iron Guard", 0.15, 22, 0.2, 0),
	Axe = block("Haft Shove", 0.2, 25, 0.2, 30),
	Scythe = block("Reaper's Hook", 0.2, 25, 0.2, 18),
	Spear = block("Whirling Guard", 0.15, 22, 0.2, 0, "whirl"),
	Warhammer = block("Stand Fast", 0.05, 30, 0.15, 35, "plant"),
	Greatsword = block("Bulwark", 0.05, 20, 0.15, 0, "brace"), -- the toughest wall
	Staff = block("Ward", 0.15, 25, 0.2, 0),
	Book = block("Page Ward", 0.25, 22, 0.2, 0),
	Bow = block("Wind Guard", 0.4, 25, 0.2, 0), -- not made to be hit
} :: { [string]: Block }

-- The weapon type of a weapon (base weapons are named after theirs).
function WeaponBlocks.kind(weapon: string): string
	local style = WeaponStyles.DATA[weapon]
	return if style then style.kind else weapon
end

-- nil for bare hands: they block by Weapons.GUARD alone.
function WeaponBlocks.of(weapon: string): Block?
	return WeaponBlocks.DATA[WeaponBlocks.kind(weapon)]
end

return WeaponBlocks
