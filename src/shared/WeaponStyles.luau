--!strict
-- The weapon recipe trees (Samjogo, Pangu, Dojigiri, Quetzalcoatl, Ruyi Jingu Bang, Gan Jiang and Mo Ye): each
-- weapon's type, tier, combo and effect colours. `moves` are clip names of its type in Shared.StyleClips, one per click; Shared.StyleMoves works out the timing, damage and boxes from them, and
-- Shared.WeaponPowers holds the passives. A Tool with the attribute `Weapon` = an id here fights with that weapon, and
-- `Style` = the same id gives it its effects (Client.WeaponFx).
local WeaponStyles = {}

export type Pattern = "flame" | "bolt" | "wave" | "wind" | "moon" | "shard" | "thread" | "rainbow" | "steel"
export type Style = {
	name: string,
	kind: string, -- weapon type, a key of Shared.StyleClips
	moves: { string },
	reach: number, -- studs from the grip to the tip
	tier: number, -- 1..10
	glow: Color3, -- body of the slash
	deep: Color3, -- its dark end
	pattern: Pattern,
}

local function row(
	name: string,
	kind: string,
	moves: string,
	reach: number,
	tier: number,
	glow: Color3,
	deep: Color3,
	pattern: Pattern
): Style
	return {
		name = name,
		kind = kind,
		moves = string.split(moves, " "),
		reach = reach,
		tier = tier,
		glow = glow,
		deep = deep,
		pattern = pattern,
	}
end

local rgb = Color3.new

WeaponStyles.DATA = {
	talos = row("Talos Shard", "Sword", "down back over", 3.7, 1, rgb(1, 0.45, 0.08), rgb(0.6, 0.12, 0.02), "moon"),
	firebird = row(
		"Firebird Knives",
		"Daggers",
		"right left scissor",
		2.8,
		1,
		rgb(1, 0.72, 0.18),
		rgb(0.95, 0.2, 0.05),
		"flame"
	),
	anansi = row(
		"Anansi Threads",
		"Gauntlets",
		"jab straight hookLeft",
		1.5,
		1,
		rgb(1, 0.7, 0.15),
		rgb(0.55, 0.22, 0.03),
		"thread"
	),
	simurgh = row(
		"Simurgh Saber",
		"Sword",
		"down riseBack lunge",
		4.5,
		2,
		rgb(1, 0.6, 0.15),
		rgb(0.1, 0.45, 0.6),
		"wind"
	),
	butterfly = row(
		"Obsidian Butterfly",
		"Axe",
		"chop reel split",
		4.9,
		2,
		rgb(1, 0.35, 0.72),
		rgb(0.25, 0.03, 0.3),
		"shard"
	),
	maui = row("Sunsnare Hook", "Sword", "back level over", 4.6, 3, rgb(1, 0.78, 0.2), rgb(0.1, 0.5, 0.5), "thread"),
	sickle = row(
		"Seven Gates Sickle",
		"Scythe",
		"reap reapBack harvest",
		4.6,
		3,
		rgb(0.4, 0.7, 1),
		rgb(0.1, 0.12, 0.6),
		"moon"
	),
	pike = row("Pike-Jaw Spear", "Spear", "peck whirl impale", 5.1, 3, rgb(0.3, 0.9, 1), rgb(0.02, 0.25, 0.5), "wave"),
	xibalba = row(
		"Xibalba Edge",
		"Sword",
		"down back stab spin",
		4.5,
		4,
		rgb(0.35, 1, 0.55),
		rgb(0.02, 0.25, 0.2),
		"shard"
	),
	leigong = row(
		"Thunder Duke's Drum",
		"Warhammer",
		"swing golf whirl thunder",
		5.4,
		4,
		rgb(0.5, 0.72, 1),
		rgb(0.2, 0.1, 0.75),
		"bolt"
	),
	barque = row(
		"Night Barque Khopesh",
		"Sword",
		"level riseBack down spinRise",
		4.8,
		5,
		rgb(0.35, 0.7, 1),
		rgb(0.12, 0.05, 0.45),
		"moon"
	),
	ygg = row(
		"World Tree Branch",
		"Staff",
		"bolt arc arcBack volley bloom",
		4.0,
		5,
		rgb(0.5, 1, 0.45),
		rgb(0.05, 0.35, 0.12),
		"wind"
	),
	keris = row(
		"Naga Keris",
		"Daggers",
		"lowRight left fangs cyclone pounce",
		3.4,
		5,
		rgb(0.3, 1, 0.65),
		rgb(0.02, 0.2, 0.4),
		"wave"
	),
	impundulu = row(
		"Lightning Bird Edge",
		"Sword",
		"stab rise cross leap",
		4.9,
		6,
		rgb(0.4, 0.65, 1),
		rgb(0.3, 0.08, 0.8),
		"bolt"
	),
	tengu = row(
		"Tengu Gale",
		"Katana",
		"draw kesa swallow twin whirlwind",
		5.0,
		6,
		rgb(0.45, 1, 0.8),
		rgb(0.05, 0.4, 0.45),
		"wind"
	),
	houyi = row(
		"Nine Suns Bow",
		"Bow",
		"shot quick twin sunshot",
		3.1,
		6,
		rgb(1, 0.55, 0.1),
		rgb(0.8, 0.08, 0.02),
		"flame"
	),
	caladbolg = row(
		"Caladbolg",
		"Sword",
		"down riseBack spin flurry flip",
		5.0,
		7,
		rgb(0.5, 1, 0.6),
		rgb(0.5, 0.2, 1),
		"rainbow"
	),
	volva = row(
		"Seeress's Prophecy",
		"Book",
		"point wave lift wave prophecy",
		1.6,
		7,
		rgb(1, 0.42, 0.12),
		rgb(0.45, 0.05, 0.4),
		"thread"
	),
	bakunawa = row(
		"Bakunawa, Moon Eater",
		"Greatsword",
		"cleave heave tide crush moonfall",
		6.9,
		7,
		rgb(0.5, 0.85, 1),
		rgb(0.05, 0.15, 0.6),
		"wave"
	),
	cave = row(
		"Heaven's Cave Tachi",
		"Sword",
		"rise cross lunge spinRise leap",
		5.3,
		8,
		rgb(1, 0.82, 0.38),
		rgb(0.95, 0.35, 0.1),
		"moon"
	),
	hfist = row(
		"Haetae Guardians",
		"Gauntlets",
		"jab straight hookLeft upper barrage backfist quake",
		1.9,
		8,
		rgb(0.55, 0.88, 1),
		rgb(0.1, 0.25, 0.8),
		"wave"
	),
	surtr = row(
		"Surtr's Twilight",
		"Sword",
		"over cross spin lunge storm flip",
		5.5,
		9,
		rgb(1, 0.36, 0.05),
		rgb(0.6, 0.01, 0.03),
		"flame"
	),
	samjogo = row(
		"Samjogo, Crow of the First Sun",
		"Sword",
		"rise back flurry eclipse skyfall",
		5.6,
		10,
		rgb(1, 0.5, 0.08),
		rgb(0.75, 0.02, 0.05),
		"flame"
	),
	-- the second tree: Pangu
	labrys = row(
		"Labyrinth Labrys",
		"Axe",
		"chop hewBack split",
		4.8,
		2,
		rgb(1, 0.42, 0.16),
		rgb(0.5, 0.08, 0.03),
		"flame"
	),
	arash = row(
		"Arash's Border Bow",
		"Bow",
		"quick shot quick",
		3,
		2,
		rgb(0.35, 0.9, 1),
		rgb(0.08, 0.25, 0.75),
		"wind"
	),
	kama = row(
		"Kamaitachi",
		"Scythe",
		"hook reapBack reap harvest",
		4.4,
		4,
		rgb(0.45, 1, 0.78),
		rgb(0.05, 0.4, 0.42),
		"wind"
	),
	xingtian = row(
		"Xingtian's Defiance",
		"Axe",
		"hew chop hewBack fell",
		4.8,
		5,
		rgb(1, 0.3, 0.08),
		rgb(0.5, 0.02, 0.02),
		"flame"
	),
	baize = row(
		"Bai Ze Codex",
		"Book",
		"lift point wave point prophecy",
		1.6,
		5,
		rgb(0.3, 0.65, 1),
		rgb(0.25, 0.15, 0.7),
		"moon"
	),
	scylla = row(
		"Scylla's Hounds",
		"Daggers",
		"right left scissor fangs rush pounce",
		3.5,
		6,
		rgb(0.35, 1, 0.85),
		rgb(0.02, 0.25, 0.5),
		"wave"
	),
	dagda = row(
		"The Dagda's Club",
		"Warhammer",
		"golf swing whirl golf thunder",
		5.4,
		7,
		rgb(0.5, 1, 0.35),
		rgb(0.05, 0.35, 0.12),
		"wind"
	),
	gae = row(
		"Gae Bulg",
		"Spear",
		"jab whirl peck jab whirl impale",
		5.5,
		8,
		rgb(1, 0.12, 0.25),
		rgb(0.35, 0, 0.12),
		"shard"
	),
	gram = row(
		"Gram, the Reforged",
		"Greatsword",
		"heave cleave crush tide heave moonfall",
		6,
		9,
		rgb(1, 0.62, 0.15),
		rgb(0.1, 0.4, 0.28),
		"shard"
	),
	pangu = row(
		"Pangu, Splitter of Heaven and Earth",
		"Axe",
		"hew hewBack reel split sunder",
		5.7,
		10,
		rgb(0.75, 0.6, 1),
		rgb(0.16, 0.08, 0.5),
		"moon"
	),
	-- the third tree: Dojigiri
	dyrnwyn = row(
		"Copper Sword",
		"Sword",
		"level back over",
		4.2,
		1,
		rgb(1, 0.55, 0.25),
		rgb(0.42, 0.14, 0.04),
		"steel"
	),
	stymph = row("Stymphalian Bow", "Bow", "shot quick twin", 3, 2, rgb(1, 0.72, 0.3), rgb(0.45, 0.2, 0.05), "shard"),
	serket = row(
		"Serket's Stings",
		"Daggers",
		"lowLeft right scissor pounce",
		2.95,
		3,
		rgb(0.78, 0.35, 1),
		rgb(0.2, 0.04, 0.4),
		"shard"
	),
	yuki = row("Steel Katana", "Katana", "draw swallow men", 4.9, 3, rgb(0.55, 0.78, 1), rgb(0.1, 0.2, 0.5), "steel"),
	vasilisa = row(
		"Vasilisa's Lantern",
		"Staff",
		"arc bolt volley arcBack bloom",
		3.8,
		4,
		rgb(0.7, 1, 0.25),
		rgb(0.1, 0.3, 0.08),
		"flame"
	),
	noon = row(
		"Midday Scythe",
		"Scythe",
		"reapBack reap hook reapBack harvest",
		4.3,
		5,
		rgb(1, 0.78, 0.2),
		rgb(0.6, 0.25, 0.03),
		"flame"
	),
	sedna = row(
		"Sedna's Harpoon",
		"Spear",
		"peck jab whirl peck impale",
		5.2,
		6,
		rgb(0.5, 0.95, 1),
		rgb(0.04, 0.18, 0.42),
		"wave"
	),
	destinies = row(
		"Tablet of Destinies",
		"Book",
		"wave point point lift wave prophecy",
		1.6,
		7,
		rgb(1, 0.76, 0.25),
		rgb(0.08, 0.14, 0.5),
		"moon"
	),
	hundred = row(
		"The Hundred-Handed",
		"Gauntlets",
		"straight hookRight jab hookLeft barrage upper barrage quake",
		1.6,
		9,
		rgb(1, 0.55, 0.3),
		rgb(0.4, 0.08, 0.1),
		"flame"
	),
	doji = row(
		"Dojigiri, Oni-Cutter",
		"Katana",
		"draw swallow twin whirlwind beheading",
		5.8,
		10,
		rgb(1, 0.16, 0.2),
		rgb(0.4, 0, 0.06),
		"wind"
	),
	-- the fourth tree: Quetzalcoatl
	dokkae = row(
		"Dokkaebi Club",
		"Warhammer",
		"swing golf thunder",
		4.3,
		1,
		rgb(0.3, 0.6, 1),
		rgb(0.08, 0.1, 0.6),
		"flame"
	),
	carn = row("Carnwennan", "Daggers", "left right fangs", 2.8, 2, rgb(0.62, 0.5, 1), rgb(0.09, 0.05, 0.28), "wind"),
	grendel = row(
		"Grendel's Claws",
		"Gauntlets",
		"hookRight hookLeft backfist upper",
		1.6,
		3,
		rgb(0.55, 1, 0.45),
		rgb(0.03, 0.2, 0.14),
		"wave"
	),
	stag = row(
		"The Wonder Stag",
		"Bow",
		"quick twin quick shot",
		3,
		3,
		rgb(0.65, 0.85, 1),
		rgb(0.2, 0.25, 0.7),
		"shard"
	),
	oakfell = row(
		"Oak-Feller",
		"Axe",
		"hew hewBack chop split fell",
		4.1,
		4,
		rgb(1, 0.8, 0.3),
		rgb(0.5, 0.2, 0.05),
		"shard"
	),
	ankou = row(
		"The Ankou's Harvest",
		"Scythe",
		"reap hook reapBack reap harvest",
		4.4,
		5,
		rgb(0.45, 1, 0.8),
		rgb(0.05, 0.2, 0.35),
		"moon"
	),
	naga = row(
		"Naga Fire",
		"Staff",
		"arc arcBack bolt pirouette volley bloom",
		3.9,
		6,
		rgb(1, 0.3, 0.4),
		rgb(0.35, 0.02, 0.2),
		"flame"
	),
	calibur = row(
		"Excalibur",
		"Sword",
		"lunge back rise flurry spin leap",
		4.8,
		8,
		rgb(1, 0.84, 0.35),
		rgb(0.1, 0.45, 0.9),
		"wave"
	),
	gungnir = row(
		"Gungnir",
		"Spear",
		"peck whirl jab peck whirl impale",
		5.6,
		9,
		rgb(0.5, 0.7, 1),
		rgb(0.08, 0.08, 0.4),
		"wind"
	),
	quetz = row(
		"Quetzalcoatl, Feathered Serpent",
		"Staff",
		"bolt arc arcBack volley pirouette descent",
		4.6,
		10,
		rgb(0.25, 1, 0.65),
		rgb(0.02, 0.25, 0.45),
		"wind"
	),
	-- the fifth tree: the staff of the Monkey King
	kalevi = row(
		"Kalevipoeg's Board",
		"Greatsword",
		"cleave heave crush",
		5.2,
		1,
		rgb(1, 0.8, 0.35),
		rgb(0.45, 0.2, 0.06),
		"shard"
	),
	kappa = row(
		"Kappa's Bargain",
		"Katana",
		"draw kesa swallow",
		4.7,
		2,
		rgb(0.35, 0.95, 0.85),
		rgb(0.03, 0.25, 0.35),
		"wave"
	),
	catsith = row(
		"Cat Sìth",
		"Daggers",
		"scissor lowRight lowLeft pounce",
		2.8,
		3,
		rgb(0.8, 1, 0.3),
		rgb(0.06, 0.04, 0.16),
		"moon"
	),
	nemea = row(
		"Hide of Nemea",
		"Gauntlets",
		"jab straight hookRight hookLeft quake",
		1.6,
		4,
		rgb(1, 0.72, 0.2),
		rgb(0.55, 0.14, 0.03),
		"flame"
	),
	thoth = row(
		"Book of Thoth",
		"Book",
		"wave point lift wave prophecy",
		3,
		5,
		rgb(0.4, 0.75, 1),
		rgb(0.1, 0.12, 0.5),
		"thread"
	),
	rabbit = row(
		"The Moon Rabbit's Mallet",
		"Warhammer",
		"swing golf swing golf whirl thunder",
		4.3,
		6,
		rgb(0.7, 0.85, 1),
		rgb(0.22, 0.24, 0.62),
		"moon"
	),
	kronos = row(
		"Scythe of Cronus",
		"Scythe",
		"hook reap reapBack hook reap harvest",
		4.4,
		7,
		rgb(0.72, 0.58, 1),
		rgb(0.16, 0.06, 0.36),
		"thread"
	),
	durandal = row(
		"Durandal",
		"Greatsword",
		"heave cleave tide cleave crush moonfall",
		5.6,
		8,
		rgb(0.4, 0.62, 1),
		rgb(0.06, 0.12, 0.55),
		"wave"
	),
	omukade = row(
		"Hidesato's Last Arrow",
		"Bow",
		"quick shot quick twin sunshot",
		3,
		9,
		rgb(1, 0.4, 0.12),
		rgb(0.28, 0.03, 0.08),
		"flame"
	),
	wukong = row(
		"Ruyi Jingu Bang",
		"Spear",
		"jab whirl peck jab whirl pillar",
		5.7,
		10,
		rgb(1, 0.66, 0.16),
		rgb(0.6, 0.05, 0.05),
		"flame"
	),
	-- the sixth tree: the two swords that became dragons
	circe = row("Circe's Wand", "Staff", "bolt arc volley", 4.4, 1, rgb(0.95, 0.42, 0.85), rgb(0.3, 0.08, 0.4), "moon"),
	skofnung = row(
		"Skofnung",
		"Greatsword",
		"cleave tide crush",
		5.4,
		2,
		rgb(0.98, 0.62, 0.4),
		rgb(0.3, 0.12, 0.06),
		"shard"
	),
	sibyl = row(
		"The Sibyl's Last Three Books",
		"Book",
		"point wave lift",
		1.6,
		3,
		rgb(1, 0.5, 0.16),
		rgb(0.4, 0.06, 0.08),
		"flame"
	),
	nue = row(
		"Bane of the Nue",
		"Katana",
		"draw kesa swallow men",
		4.9,
		4,
		rgb(1, 0.9, 0.25),
		rgb(0.1, 0.05, 0.22),
		"bolt"
	),
	sampo = row(
		"Hammer of the Sampo",
		"Warhammer",
		"swing golf whirl thunder",
		4.3,
		5,
		rgb(0.35, 1, 0.78),
		rgb(0.05, 0.12, 0.4),
		"moon"
	),
	nuada = row(
		"Nuada's Silver Hand",
		"Gauntlets",
		"jab hookLeft straight upper backfist quake",
		1.6,
		6,
		rgb(0.72, 1, 0.86),
		rgb(0.08, 0.28, 0.3),
		"thread"
	),
	nuhoko = row(
		"Ame-no-nuhoko",
		"Spear",
		"whirl peck jab whirl impale",
		5.8,
		7,
		rgb(0.35, 0.92, 1),
		rgb(0.04, 0.16, 0.5),
		"wave"
	),
	ammit = row(
		"Ammit the Devourer",
		"Scythe",
		"reap hook reapBack reap hook harvest",
		4.4,
		8,
		rgb(0.68, 1, 0.3),
		rgb(0.08, 0.2, 0.06),
		"wind"
	),
	kunpeng = row(
		"Kun and Peng",
		"Greatsword",
		"tide cleave heave tide crush moonfall",
		6,
		9,
		rgb(0.3, 0.62, 1),
		rgb(0.04, 0.08, 0.4),
		"wave"
	),
	moye = row(
		"Gan Jiang and Mo Ye",
		"Daggers",
		"right left scissor fangs cyclone lowRight lowLeft dragons",
		4.2,
		10,
		rgb(0.3, 0.9, 0.78),
		rgb(0.16, 0.08, 0.42),
		"wave"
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

-- Damage a second of a weapon's plain combo.
function WeaponStyles.dps(tier: number): number
	return 28 * 1.13 ^ (tier - 1)
end

-- How loud the effects are: 1 clean (tiers 1-3), 2 (4-6), 3 (7-9), 4 legendary.
function WeaponStyles.band(tier: number): number
	return math.min(math.ceil(tier / 3), 4)
end

return WeaponStyles
