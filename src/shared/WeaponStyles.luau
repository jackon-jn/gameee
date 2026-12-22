--!strict
-- The first weapon recipe tree (Samjogo) as looks only: each weapon's effect colours, tier and pattern, and which
-- finished move set it borrows. `moves` is a name in Shared.Weapons; damage and timing are always that move set's.
-- A Tool (or, for bare hands, the character) with the attribute `Style` = an id here gets its effects (Client.WeaponFx).
local WeaponStyles = {}

export type Pattern = "flame" | "bolt" | "wave" | "wind" | "moon" | "shard" | "thread" | "rainbow"
export type Style = {
	name: string,
	kind: string, -- the weapon type it will be once its model is in the game
	moves: string,
	tier: number, -- 1..10
	glow: Color3, -- body of the slash
	deep: Color3, -- its dark end
	pattern: Pattern,
}

local function row(
	name: string,
	kind: string,
	moves: string,
	tier: number,
	glow: Color3,
	deep: Color3,
	pattern: Pattern
): Style
	return { name = name, kind = kind, moves = moves, tier = tier, glow = glow, deep = deep, pattern = pattern }
end

local rgb = Color3.new

WeaponStyles.DATA = {
	talos = row("Talos Shard", "Sword", "Sword", 1, rgb(1, 0.45, 0.08), rgb(0.6, 0.12, 0.02), "moon"),
	firebird = row("Firebird Knives", "Daggers", "Sword", 1, rgb(1, 0.72, 0.18), rgb(0.95, 0.2, 0.05), "flame"),
	anansi = row("Anansi Threads", "Gauntlets", "Fists", 1, rgb(1, 0.7, 0.15), rgb(0.55, 0.22, 0.03), "thread"),
	simurgh = row("Simurgh Saber", "Sword", "Sword", 2, rgb(1, 0.6, 0.15), rgb(0.1, 0.45, 0.6), "wind"),
	butterfly = row("Obsidian Butterfly", "Axe", "Greatsword", 2, rgb(1, 0.35, 0.72), rgb(0.25, 0.03, 0.3), "shard"),
	maui = row("Sunsnare Hook", "Sword", "Sword", 3, rgb(1, 0.78, 0.2), rgb(0.1, 0.5, 0.5), "thread"),
	sickle = row("Seven Gates Sickle", "Scythe", "Greatsword", 3, rgb(0.4, 0.7, 1), rgb(0.1, 0.12, 0.6), "moon"),
	pike = row("Pike-Jaw Spear", "Spear", "Spear", 3, rgb(0.3, 0.9, 1), rgb(0.02, 0.25, 0.5), "wave"),
	xibalba = row("Xibalba Edge", "Sword", "Sword", 4, rgb(0.35, 1, 0.55), rgb(0.02, 0.25, 0.2), "shard"),
	leigong = row("Thunder Duke's Drum", "Warhammer", "Greatsword", 4, rgb(0.5, 0.72, 1), rgb(0.2, 0.1, 0.75), "bolt"),
	barque = row("Night Barque Khopesh", "Sword", "Sword", 5, rgb(0.35, 0.7, 1), rgb(0.12, 0.05, 0.45), "moon"),
	ygg = row("World Tree Branch", "Staff", "Staff", 5, rgb(0.5, 1, 0.45), rgb(0.05, 0.35, 0.12), "wind"),
	keris = row("Naga Keris", "Daggers", "Sword", 5, rgb(0.3, 1, 0.65), rgb(0.02, 0.2, 0.4), "wave"),
	impundulu = row("Lightning Bird Edge", "Sword", "Sword", 6, rgb(0.4, 0.65, 1), rgb(0.3, 0.08, 0.8), "bolt"),
	tengu = row("Tengu Gale", "Katana", "Sword", 6, rgb(0.45, 1, 0.8), rgb(0.05, 0.4, 0.45), "wind"),
	houyi = row("Nine Suns Bow", "Bow", "Spear", 6, rgb(1, 0.55, 0.1), rgb(0.8, 0.08, 0.02), "flame"),
	caladbolg = row("Caladbolg", "Sword", "Sword", 7, rgb(0.5, 1, 0.6), rgb(0.5, 0.2, 1), "rainbow"),
	volva = row("Seeress's Prophecy", "Book", "Book", 7, rgb(1, 0.42, 0.12), rgb(0.45, 0.05, 0.4), "thread"),
	bakunawa = row(
		"Bakunawa, Moon Eater",
		"Greatsword",
		"Greatsword",
		7,
		rgb(0.5, 0.85, 1),
		rgb(0.05, 0.15, 0.6),
		"wave"
	),
	cave = row("Heaven's Cave Tachi", "Sword", "Sword", 8, rgb(1, 0.82, 0.38), rgb(0.95, 0.35, 0.1), "moon"),
	hfist = row("Haetae Guardians", "Gauntlets", "Fists", 8, rgb(0.55, 0.88, 1), rgb(0.1, 0.25, 0.8), "wave"),
	surtr = row("Surtr's Twilight", "Sword", "Sword", 9, rgb(1, 0.36, 0.05), rgb(0.6, 0.01, 0.03), "flame"),
	samjogo = row(
		"Samjogo, Crow of the First Sun",
		"Sword",
		"Sword",
		10,
		rgb(1, 0.5, 0.08),
		rgb(0.75, 0.02, 0.05),
		"flame"
	),
} :: { [string]: Style }

-- Ids from the first ingredients up to the legendary.
WeaponStyles.ORDER = {}
for id in WeaponStyles.DATA do
	table.insert(WeaponStyles.ORDER, id)
end
table.sort(WeaponStyles.ORDER, function(a: string, b: string): boolean
	local ta, tb = WeaponStyles.DATA[a].tier, WeaponStyles.DATA[b].tier
	return if ta == tb then a < b else ta < tb
end)

-- How loud the effects are: 1 clean (tiers 1-3), 2 (4-6), 3 (7-9), 4 legendary.
function WeaponStyles.band(tier: number): number
	return math.min(math.ceil(tier / 3), 4)
end

return WeaponStyles
