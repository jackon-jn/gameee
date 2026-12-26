--!strict
-- The drawn weapons: each one's type, tier, combo and effect colours. `moves` are clip names of its type in
-- Shared.StyleClips, one per click; Shared.StyleMoves works out the timing, damage and boxes from them, and
-- Shared.WeaponPowers holds the passives. A Tool with the attribute `Weapon` = an id here fights with that weapon, and
-- `Style` = the same id gives it its effects (Client.WeaponFx).
local WeaponPacks = require(script.Parent.WeaponPacks)

local WeaponStyles = {}

export type Style = {
	name: string,
	kind: string, -- weapon type, a key of Shared.StyleClips; a weapon of Shared.WeaponPacks is a type of its own
	class: string?, -- and there: what it is called in the game ("Greatsword")
	moves: { string },
	reach: number, -- studs from the grip to the tip
	tier: number, -- 1..10
	glow: Color3, -- body of the slash
	deep: Color3, -- its dark end
	ranged: boolean?, -- its blows throw shots (Shared.Shots)
	pull: number?, -- studs/s: every blow before the last drags what it hits toward the wielder
}

local function row(
	name: string,
	kind: string,
	moves: string,
	reach: number,
	tier: number,
	glow: Color3,
	deep: Color3,
	ranged: boolean?
): Style
	return {
		name = name,
		kind = kind,
		moves = string.split(moves, " "),
		reach = reach,
		tier = tier,
		glow = glow,
		deep = deep,
		ranged = ranged,
	}
end

local rgb = Color3.new

WeaponStyles.DATA = {
	-- A hollow blade that fills with the souls it cuts out of its foes (docs/anims/soulsword.md)
	SoulSword = row(
		"Soul Sword",
		"Sword",
		"rise turn leap slide flip drain",
		5.75,
		10,
		rgb(0.42, 0.95, 0.85),
		rgb(0.03, 0.26, 0.36)
	),
	-- A gold sun split by an hourglass; the sand it counts is the desert's (docs/anims/sunspear.md)
	SunSpear = row(
		"Sun Spear",
		"Staff",
		"sweep back twirl thrust wheel slam",
		4.9,
		10,
		rgb(1, 0.78, 0.32),
		rgb(0.72, 0.36, 0.07),
		true
	),
} :: { [string]: Style }

for id, pack in WeaponPacks do
	WeaponStyles.DATA[id] = pack.style
end

-- Ids from the lowest tier up to the highest.
WeaponStyles.ORDER = {}
for id in WeaponStyles.DATA do
	table.insert(WeaponStyles.ORDER, id)
end
table.sort(WeaponStyles.ORDER, function(a: string, b: string): boolean
	local ta, tb = WeaponStyles.DATA[a].tier, WeaponStyles.DATA[b].tier
	return if ta == tb then a < b else ta < tb
end)

-- Damage a second of a weapon's plain combo.
function WeaponStyles.dps(tier: number): number
	return 28 * 1.13 ^ (tier - 1)
end

-- How loud the effects are: 1 clean (tiers 1-3), 2 (4-6), 3 (7-9), 4 legendary.
function WeaponStyles.band(tier: number): number
	return math.min(math.ceil(tier / 3), 4)
end

return WeaponStyles
