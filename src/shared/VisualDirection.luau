--!strict
-- Visual direction and frame budget numbers (pure data): lighting scales, colour grade, culling and the three quality tiers.
local VisualDirection = {}

-- PBR: full sky lighting (docs: MaterialVariant / PBR textures), with the flat Ambient fill cut to make room for it.
VisualDirection.ENV_DIFFUSE = 1 -- Lighting.EnvironmentDiffuseScale: shade picks up the sky's colour, not a flat grey
VisualDirection.ENV_SPECULAR = 1 -- Lighting.EnvironmentSpecularScale: wet stone, metal and leaves catch the sky
VisualDirection.AMBIENT_SCALE = 1 -- palette Ambient / OutdoorAmbient scale (0.7 left golden-hour shade near black)
VisualDirection.SHADOW_SOFTNESS = 0.18 -- Lighting.ShadowSoftness: crisp low-sun shadows ground the ruins
VisualDirection.BLOOM = { intensity = 0.5, size = 32, threshold = 1.6 } -- soft dreamy glow on sun-lit clouds and flames
VisualDirection.GRADE_SATURATION = -0.12 -- base ColorCorrection saturation (replaces Moods.BASE_SATURATION)
VisualDirection.GRADE_CONTRAST = 0.05 -- added to the palette contrast (0.18 crushed low-sun shadows to black)
VisualDirection.AMBIENT_FLOOR = Color3.fromRGB(52, 60, 66) -- Ambient / OutdoorAmbient never go below this: teal-slate, readable shade
VisualDirection.GRASS_LENGTH = 0.85 -- Terrain.GrassLength: tall, swaying meadow grass
VisualDirection.WIND = Vector3.new(9, 0, 5) -- workspace.GlobalWind: terrain grass, clouds and wind-drag particles sway with it
VisualDirection.CULL_DISTANCE = 350 -- studs from the camera: god-rays and valley mist beyond this are switched off

-- Render budget for decoration (tools/world/visual_pass.luau and the kit builders). Docs target: under 1,000 draw
-- calls and 1M triangles in view; mobile: about 500 draw calls, shadows off. Small or ground-cover parts add shadow
-- draw calls but no visible shadow.
VisualDirection.SHADOW_MIN_SIZE = 4 -- studs: decoration whose largest side is under this casts no shadow
VisualDirection.NO_SHADOW_GROUPS = { "FoliageClusters" } -- ferns, grass and flower patches: no shadows at all

-- Weathered world colours (tools/world/visual_pass.luau). Rust-orange canopies become tarnished ochre and olive-gold;
-- the toy-red and toy-blue roofs become weathered terracotta and slate.
VisualDirection.AMBER_FOLIAGE = {
	Color3.fromRGB(176, 136, 60),
	Color3.fromRGB(150, 122, 54),
	Color3.fromRGB(190, 150, 70),
	Color3.fromRGB(132, 114, 52),
}
VisualDirection.AMBER_SHADE = 0.72 -- "LeafDark" parts take the same tone this much darker
VisualDirection.ROOF_TERRACOTTA = Color3.fromRGB(124, 76, 60) -- plain clay tiles
VisualDirection.ROOF_SLATE = Color3.fromRGB(132, 138, 150) -- replaces plastic roofs (with the Aev_SlateRoof variant)
VisualDirection.ROOF_TILE_TINT = Color3.fromRGB(206, 210, 206) -- multiplies the textured tile variants a little down

-- Photo textures for the nature kit (tools/world/visual_pass.luau): plain LeafyGrass canopies read as brown rock and
-- plain Wood trunks as smooth cones. Keyed by kit part name (art/README.md suffix); the tint multiplies the photo, so
-- tones stay light. One tone per tree, picked by position.
export type FoliageLook = { variant: string, tones: { Color3 } }
VisualDirection.FOLIAGE_TEXTURE = {
	Leaf = { variant = "Aev_LeafCanopy", tones = { Color3.fromRGB(206, 204, 150), Color3.fromRGB(190, 196, 138) } },
	LeafDark = { variant = "Aev_LeafCanopy", tones = { Color3.fromRGB(150, 156, 112), Color3.fromRGB(138, 146, 104) } },
	LeafAutumn = {
		variant = "Aev_GoldenLeaf",
		tones = { Color3.fromRGB(214, 184, 130), Color3.fromRGB(222, 196, 140), Color3.fromRGB(200, 170, 124) },
	},
	Pine = { variant = "Aev_LeafCanopy", tones = { Color3.fromRGB(128, 148, 118), Color3.fromRGB(118, 138, 112) } },
	Ivy = { variant = "Aev_LeafCanopy", tones = { Color3.fromRGB(160, 170, 112) } },
	Bark = { variant = "Aev_OakBark", tones = { Color3.fromRGB(166, 146, 128), Color3.fromRGB(150, 134, 120) } },
} :: { [string]: FoliageLook }
VisualDirection.LEAF_VARIANTS_MATTE = { "Aev_LeafCanopy", "Aev_GoldenLeaf" } -- their metalness map made pale glossy patches

export type Tier = { godRays: string, mist: boolean, dof: boolean, motes: number }

-- godRays: "all" | "half" (every second one) | "none"; motes scales the Ambience mote rate.
VisualDirection.TIERS = {
	Ultra = { godRays = "all", mist = true, dof = true, motes = 1 },
	Balanced = { godRays = "half", mist = true, dof = false, motes = 0.5 },
	Performance = { godRays = "none", mist = false, dof = false, motes = 0 },
} :: { [string]: Tier }
VisualDirection.TIER_ORDER = { "Ultra", "Balanced", "Performance" } -- best first

VisualDirection.STEP_DOWN_FRAME = 1 / 45 -- mean frame time above this for STEP_DOWN_SECONDS drops a tier
VisualDirection.STEP_DOWN_SECONDS = 3
VisualDirection.STEP_UP_FRAME = 1 / 58 -- mean frame time below this for STEP_UP_SECONDS raises a tier
VisualDirection.STEP_UP_SECONDS = 15

return VisualDirection
