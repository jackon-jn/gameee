--!strict
-- Matte stone looks for walkways, plazas, pads and trims (pure data): the MaterialVariants the world tool makes in
-- MaterialService (CC0 photo maps, tiling, pattern), the part looks built on them, and which old rune part takes which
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
	-- the same setts at a finer scale for the curved kerb bands round the plaza; irregular stones hide segment joins
	Pbr_KerbSetts = {
		base = "Cobblestone",
		color = 108021753614553,
		normal = 113928550148445,
		roughness = 110846374704861,
		studsPerTile = 6,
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
} :: { [string]: Variant }

-- Part.Color multiplies the variant's colour map: these tints keep the stone dry, dark and desaturated.
PBRMaterialRegistry.LOOKS = {
	Flagstone = { material = "Slate", variant = "Pbr_Flagstone", color = rgb(150, 142, 128) },
	Cobble = { material = "Cobblestone", variant = "Pbr_MossCobble", color = rgb(150, 146, 134) },
	Kerb = { material = "Cobblestone", variant = "Pbr_KerbSetts", color = rgb(104, 100, 92) },
	DarkAshlar = { material = "Granite", variant = "Pbr_DarkAshlar", color = rgb(118, 114, 108) },
	InlayGold = { material = "Metal", variant = "Pbr_InlayGold", color = rgb(200, 184, 150) }, -- the map is gold already
	InlayTeal = { material = "Slate", color = rgb(86, 116, 112) }, -- soft carved patina, never lit
	Firelight = { material = "Neon", color = rgb(255, 176, 96) }, -- lantern cores only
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

PBRMaterialRegistry.KERB_INLAY_WIDTH = 0.35 -- studs; the gold line down the middle of each kerb segment

return PBRMaterialRegistry
