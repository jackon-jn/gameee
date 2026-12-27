--!strict
-- Matte stone looks for walkways, plazas, pads and trims (pure data): the MaterialVariants the world tool makes in
-- MaterialService (CC0 photo maps or our own painted ones, tiling, pattern), the part looks built on them, and which old rune part takes which
-- look. Change a value here, then run tools/world/matte_stone.luau again in Studio to retune the place. MapBuilder
-- (Kit, aev_materials) and the kit assemblers read their stone, rune and lantern looks from here too. No requires, so
-- the Edit tools can require a parentless clone of it.

local PBRMaterialRegistry = {}

export type Variant = {
	base: string, -- Enum.Material name
	color: number, -- asset ids of the 1K maps (see docs/CREDITS.md)
	normal: number,
	roughness: number,
	metalness: number?,
	studsPerTile: number,
	organic: boolean, -- MaterialPattern.Organic breaks up visible repeats
}

export type Look = { material: string, variant: string?, color: Color3 }

local rgb = Color3.fromRGB

PBRMaterialRegistry.VARIANTS = {
	-- old_stone_wall (Poly Haven): large uneven weathered flagstones for plazas, decks and floor discs.
	-- slate_floor read navy and glossy on the plaza, so it is not used for paving.
	Pbr_Flagstone = {
		base = "Slate",
		color = 97577627536516,
		normal = 82371523070214,
		roughness = 99579758647893,
		studsPerTile = 32,
		organic = true,
	},
	-- mossy_cobblestone (Poly Haven): avenues, moss in the joints
	Pbr_MossCobble = {
		base = "Cobblestone",
		color = 108021753614553,
		normal = 113928550148445,
		roughness = 110846374704861,
		studsPerTile = 12,
		organic = true,
	},
	-- volcanic_rock_tiles (Poly Haven): dark ashlar for pads, obelisks and pedestals
	Pbr_DarkAshlar = {
		base = "Granite",
		color = 129547534199174,
		normal = 137867533860738,
		roughness = 136690108245499,
		studsPerTile = 8,
		organic = false,
	},
	-- Metal008 (ambientCG): tarnished gold for thin carved inlays
	Pbr_InlayGold = {
		base = "Metal",
		color = 131278226288083,
		normal = 76483148891860,
		roughness = 88216091235062,
		metalness = 81284347483655,
		studsPerTile = 4,
		organic = true,
	},
	-- Royal capital set, painted by tools/pbr/paint_materials.py (our own drawings). The maps carry their own colour, so
	-- the looks below tint them close to white.
	-- walls between the beams
	Cap_CreamPlaster = {
		base = "Plaster",
		color = 78741658602664,
		normal = 130036925030509,
		roughness = 109799726080154,
		studsPerTile = 16,
		organic = true,
	},
	-- half-timber beams and door frames; the grain runs along the part's Y
	Cap_DarkTimber = {
		base = "Wood",
		color = 128197402848163,
		normal = 131767150335675,
		roughness = 73515527893811,
		studsPerTile = 6,
		organic = false,
	},
	-- slate-blue tiles for the castle, towers and halls; courses fall along Z
	Cap_SlateRoof = {
		base = "RoofShingles",
		color = 77218919198663,
		normal = 113250668302893,
		roughness = 83700285383128,
		studsPerTile = 8,
		organic = false,
	},
	-- terracotta tiles for houses and shops
	Cap_TerracottaRoof = {
		base = "ClayRoofTiles",
		color = 130112826175118,
		normal = 87914131464236,
		roughness = 91527787300501,
		studsPerTile = 8,
		organic = false,
	},
	-- dressed stone for castle walls, plinths and corner stones
	Cap_CastleAshlar = {
		base = "Limestone",
		color = 118007603291601,
		normal = 109033034815914,
		roughness = 93721460362088,
		studsPerTile = 12,
		organic = false,
	},
	-- the plaza and the shop streets
	Cap_PlazaPaving = {
		base = "Pavement",
		color = 123484161214005,
		normal = 82758251306146,
		roughness = 97501394104465,
		studsPerTile = 16,
		organic = false,
	},
	-- bridges, decks and indoor floors
	Cap_WoodPlanks = {
		base = "WoodPlanks",
		color = 126069250787285,
		normal = 127980768775596,
		roughness = 138291600797651,
		studsPerTile = 7,
		organic = false,
	},
	-- cliff rock with moss
	Cap_MossyCliff = {
		base = "Rock",
		color = 89831144939851,
		normal = 108553622063554,
		roughness = 112138916651554,
		studsPerTile = 20,
		organic = true,
	},
} :: { [string]: Variant }

-- Part.Color multiplies the variant's colour map: these tints keep the stone dry, dark and desaturated.
PBRMaterialRegistry.LOOKS = {
	Flagstone = { material = "Slate", variant = "Pbr_Flagstone", color = rgb(150, 142, 128) },
	Cobble = { material = "Cobblestone", variant = "Pbr_MossCobble", color = rgb(150, 146, 134) },
	-- the plaza's two bands and the spawn pads: warm dressed stone (dark setts under a dark tint read as black holes)
	Kerb = { material = "Limestone", variant = "Cap_CastleAshlar", color = rgb(206, 198, 182) },
	DarkAshlar = { material = "Granite", variant = "Pbr_DarkAshlar", color = rgb(118, 114, 108) },
	InlayGold = { material = "Metal", variant = "Pbr_InlayGold", color = rgb(200, 184, 150) }, -- the map is gold already
	InlayTeal = { material = "Slate", color = rgb(86, 116, 112) }, -- soft carved patina, never lit
	Firelight = { material = "Neon", color = rgb(255, 176, 96) }, -- lantern cores only
	-- Royal capital set: painted in the maps, so the tint only pulls the two palest ones off white at noon
	CreamPlaster = { material = "Plaster", variant = "Cap_CreamPlaster", color = rgb(244, 240, 232) },
	DarkTimber = { material = "Wood", variant = "Cap_DarkTimber", color = rgb(255, 255, 255) },
	SlateRoof = { material = "RoofShingles", variant = "Cap_SlateRoof", color = rgb(255, 255, 255) },
	TerracottaRoof = { material = "ClayRoofTiles", variant = "Cap_TerracottaRoof", color = rgb(255, 255, 255) },
	CastleAshlar = { material = "Limestone", variant = "Cap_CastleAshlar", color = rgb(255, 255, 255) },
	PlazaPaving = { material = "Pavement", variant = "Cap_PlazaPaving", color = rgb(222, 220, 216) },
	WoodPlanks = { material = "WoodPlanks", variant = "Cap_WoodPlanks", color = rgb(255, 255, 255) },
	MossyCliff = { material = "Rock", variant = "Cap_MossyCliff", color = rgb(255, 255, 255) },
} :: { [string]: Look }

-- The only looks allowed to glow: real flame sources, never floors or trims.
PBRMaterialRegistry.EMISSIVE = { Firelight = true } :: { [string]: boolean }

-- Old cyan rune-texture parts (variant Aev_RuneStone) by part name -> look; any other name takes RUNE_DEFAULT.
PBRMaterialRegistry.RUNE_PARTS = {
	RuneRing = "Kerb", -- the two bands round the plaza; each also gets a thin gold inlay line
	PadRune = "DarkAshlar",
	StageRune = "DarkAshlar",
	LobbyCore = "DarkAshlar",
	PhotoPlaza = "DarkAshlar",
	PhotoDock = "DarkAshlar",
	PedestalTop = "DarkAshlar",
	Obelisk = "DarkAshlar",
	WindShrine = "DarkAshlar",
	DeckRune = "Flagstone",
	LobbyRune = "Flagstone",
	TestFloor = "Flagstone",
	StableRunes = "Flagstone",
	RuneMark = "InlayGold",
	DoorSigil = "InlayGold",
	Rune = "InlayTeal", -- rune details on shop and yard meshes
} :: { [string]: string }
PBRMaterialRegistry.RUNE_DEFAULT = "DarkAshlar"

-- PbrMaps gives the terrain its photo maps with SetBaseMaterialOverride, and every part of these materials that names no
-- variant wears them too: tiles of 14 to 28 studs, black streaks on a pale wall. What a builder leaves plain takes this
-- stone of the same material instead (MapBuilder Kit.stone); `lift` lightens its colour by what the darker map takes away.
-- Sandstone has no stone of its own yet.
PBRMaterialRegistry.PLAIN_STONE = {
	Limestone = { variant = "Cap_CastleAshlar", lift = 1.2 },
	Rock = { variant = "Cap_MossyCliff", lift = 1.4 },
	Slate = { variant = "Pbr_Flagstone", lift = 1.6 },
	Basalt = { variant = "Aev_VolcanicBasalt", lift = 1.2 },
	Cobblestone = { variant = "Pbr_MossCobble", lift = 1.2 },
} :: { [string]: { variant: string, lift: number } }

PBRMaterialRegistry.KERB_INLAY_WIDTH = 0.35 -- studs; the gold line down the middle of each kerb segment

return PBRMaterialRegistry
