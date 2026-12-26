--!strict
-- How each weapon type blocks (poses: `block` in scripts/style_design.luau, effects: client WeaponFx.Blocks, spec:
-- docs/anims/block.md). A block raised just before the blow lands is a parry: no damage, and the attacker is thrown back.
local WeaponPacks = require(script.Parent.WeaponPacks)
local WeaponStyles = require(script.Parent.WeaponStyles)

export type Block = {
	name: string, -- on the block button
	through: number, -- share of the damage a blocked hit still does
	cost: number, -- guard spent on it (Weapons.GUARD.full = 100)
	perfect: number, -- seconds after raising it in which a hit is parried
	push: number, -- studs/s a blocked attacker is pushed back; a parry pushes by PARRY_PUSH
}

local WeaponBlocks = {}

WeaponBlocks.PARRY_PUSH = 45

local function block(name: string, through: number, cost: number, perfect: number, push: number): Block
	return { name = name, through = through, cost = cost, perfect = perfect, push = push }
end

WeaponBlocks.DATA = {
	Sword = block("Kingsguard", 0.15, 25, 0.25, 6),
	Staff = block("Hourglass Ward", 0.1, 25, 0.2, 14),
} :: { [string]: Block }
for id, pack in WeaponPacks do
	WeaponBlocks.DATA[id] = pack.block
end

-- The weapon type of a weapon.
function WeaponBlocks.kind(weapon: string): string
	local style = WeaponStyles.DATA[weapon]
	return if style then style.kind else weapon
end

-- nil for bare hands: they block by Weapons.GUARD alone.
function WeaponBlocks.of(weapon: string): Block?
	return WeaponBlocks.DATA[WeaponBlocks.kind(weapon)]
end

return WeaponBlocks
