--!strict
-- Visual direction and frame budget numbers (pure data): lighting scales, colour grade, culling and the three quality tiers.
local VisualDirection = {}

-- PBR: full sky lighting (docs: MaterialVariant / PBR textures), with the flat Ambient fill cut to make room for it.
VisualDirection.ENV_DIFFUSE = 1 -- Lighting.EnvironmentDiffuseScale: shade picks up the sky's colour, not a flat grey
VisualDirection.ENV_SPECULAR = 1 -- Lighting.EnvironmentSpecularScale: wet stone, metal and leaves catch the sky
VisualDirection.AMBIENT_SCALE = 1 -- palette Ambient / OutdoorAmbient scale (0.7 left golden-hour shade near black)
VisualDirection.SHADOW_SOFTNESS = 0.4 -- Lighting.ShadowSoftness: soft low-sun shadows on the meadow
VisualDirection.GRASS = Color3.fromRGB(128, 158, 70) -- terrain grass; the place's own paint glows neon
VisualDirection.DEFAULT_GRASS_SLOT = 2 -- the terrain material slot the map's Grass voxels sit in
-- The eclipse: far towers sink toward (30, 10, 16) and grass in the red light reads toward (120, 44, 9) on screen. These
-- are the haze and paint that aim there, not the screen colours themselves.
VisualDirection.ECLIPSE_HAZE = Color3.fromRGB(48, 8, 12) -- Atmosphere.Color
VisualDirection.ECLIPSE_DECAY = Color3.fromRGB(40, 4, 8) -- Atmosphere.Decay
VisualDirection.ECLIPSE_GRASS = Color3.fromRGB(164, 112, 42) -- terrain grass while the eclipse is up
VisualDirection.HAZE_START = 180 -- Atmosphere.StartDistance: the haze begins past this many studs, so near grass stays vivid
VisualDirection.BLOOM = { intensity = 0.35, size = 32, threshold = 1.6 } -- soft dreamy glow on sun-lit clouds and flames
VisualDirection.GRADE_SATURATION = -0.12 -- base ColorCorrection saturation (replaces Moods.BASE_SATURATION)
VisualDirection.GRADE_CONTRAST = 0.05 -- added to the palette contrast (0.18 crushed low-sun shadows to black)
VisualDirection.AMBIENT_FLOOR = Color3.fromRGB(52, 60, 66) -- Ambient / OutdoorAmbient never go below this: teal-slate, readable shade
VisualDirection.WET_NIGHT_FLOOR = Color3.fromRGB(90, 100, 118) -- the floor on a night of rain, storm or fog (phones went black)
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

export type Tier = {
	godRays: string,
	mist: boolean,
	dof: boolean,
	motes: number,
	weather: number,
	sway: number,
	fogRings: number,
	flatWater: boolean, -- no waves and half the reflection
	painted: boolean, -- the painted cloud panels round the horizon
	cull: number?, -- studs: small scenery under CULL_TAGS fades out past this; nil keeps it all
	blades: string, -- terrain grass blades (Terrain.Decoration): "all" | "pc" (not on a touch device) | "none"
	farTrees: string, -- trees under FarCullPlants hide past TREE_CULL: "all" | "touch" (a touch device) | "none"
}

-- godRays: "all" | "half" (every second one) | "none"; motes scales the Ambience mote rate; weather scales
-- rain, snow, splashes and realm particles; sway is how many foliage parts WindSway moves per step;
-- fogRings is how many of VolumetricConfig.RINGS are drawn.
VisualDirection.TIERS = {
	Ultra = {
		godRays = "all",
		mist = true,
		dof = true,
		motes = 1,
		weather = 1,
		sway = 600,
		fogRings = 3,
		flatWater = false,
		painted = true,
		blades = "all",
		farTrees = "none",
	},
	Balanced = {
		godRays = "half",
		mist = true,
		dof = false,
		motes = 0.5,
		weather = 0.6,
		sway = 350,
		fogRings = 2,
		flatWater = false,
		painted = true,
		cull = 400,
		blades = "pc",
		farTrees = "touch",
	},
	Performance = {
		godRays = "none",
		mist = false,
		dof = false,
		motes = 0,
		weather = 0.28,
		sway = 150,
		fogRings = 0,
		flatWater = true,
		painted = false,
		cull = 250,
		blades = "none",
		farTrees = "all",
	},
} :: { [string]: Tier }
VisualDirection.TIER_ORDER = { "Ultra", "Balanced", "Performance" } -- best first

-- Whether this device draws the grass blades: they are some 255k triangles from the arrival hill, and a phone has 500k.
function VisualDirection.blades(tier: Tier, touch: boolean): boolean
	return tier.blades == "all" or (tier.blades == "pc" and not touch)
end
-- The distance past which this device hides plant-folder trees; nil keeps them.
function VisualDirection.treeCull(tier: Tier, touch: boolean): number?
	local hide = tier.farTrees == "all" or (tier.farTrees == "touch" and touch)
	return if hide then VisualDirection.TREE_CULL else nil
end

VisualDirection.TIER_NAMES = { Ultra = "High", Balanced = "Balanced", Performance = "Low" } -- as the player reads them

VisualDirection.CULL_TAGS = { "FarCullPlants", "FarCull" } -- CollectionService tags whose small models may hide
VisualDirection.CULL_SIZE = 20 -- studs: a model with a part larger than this (a tree, a house) is never hidden
VisualDirection.CULL_FADE = 60 -- studs past the tier's `cull` over which a model fades out
VisualDirection.TREE_CULL = 440 -- studs: where a tree starts to fade, so it is gone at 500
-- Loose trim under a TRIM_TAG root (the whole map): single parts, filed by 64-stud cell, fade like small scenery.
VisualDirection.TRIM_TAG = "FarCullMap"
VisualDirection.TRIM_SIZE = 10 -- studs: a part with any side this long or longer (a wall, a roof) is never hidden
VisualDirection.TRIM_CELL = 64 -- studs

-- Whether a loose part may fade with distance; `glow` is Neon or glass (lamps and windows stay lit from afar).
function VisualDirection.isTrim(largestSide: number, transparency: number, glow: boolean): boolean
	return largestSide < VisualDirection.TRIM_SIZE and transparency < 0.01 and not glow
end

-- How faded (0..1, in tenths so a standing camera writes nothing) something `distance` away is when fading starts at
-- `start`; 0 when the tier does not cull.
function VisualDirection.fade(distance: number, start: number?): number
	if not start then
		return 0
	end
	return math.floor(math.clamp((distance - start) / VisualDirection.CULL_FADE, 0, 1) * 10) / 10
end

VisualDirection.STEP_DOWN_FRAME = 1 / 45 -- mean frame time above this for STEP_DOWN_SECONDS drops a tier
VisualDirection.STEP_DOWN_SECONDS = 3
VisualDirection.STEP_UP_FRAME = 1 / 58 -- mean frame time below this for STEP_UP_SECONDS raises a tier
VisualDirection.STEP_UP_SECONDS = 15

-- Cel flame fire (tools/world MapBuilder/Hearth): braziers, hearths and campfires burn with the game's own cel flipbook
-- sheets (the Fireball's flame_loop and smoke_toon, 8x8) in three layers: a bright core, the flame body and soft
-- smoke, in place of the legacy Fire instance. Sizes are studs for a fire of size REF_SIZE (the old Fire.Size) and
-- scale with it. Rates stay far under the docs' mobile cap of 100 particles a second per emitter; flipbooks loop at 24
-- fps (cap 30). Smoke takes the scene's light (LightInfluence 1), so it greys out at night instead of glowing.
export type FireLayer = {
	size: { number },
	life: { number },
	speed: { number },
	rate: number,
	emission: number,
	brightness: number,
	alpha: { number },
	zOffset: number,
	spread: number, -- SpreadAngle, degrees
}
VisualDirection.FIRE = {
	REF_SIZE = 8,
	FLAME_TEXTURE = "rbxassetid://120009833177187", -- (group) flame_loop.png, the same sheet FireballFx uses
	SMOKE_TEXTURE = "rbxassetid://71717179825273", -- (group) smoke_toon.png
	core = {
		size = { 1.6, 2.3, 0.6 },
		life = { 0.35, 0.55 },
		speed = { 1, 2 },
		rate = 14,
		emission = 0.8,
		brightness = 3,
		alpha = { 0.1, 0.1, 1 },
		zOffset = 0.6,
		spread = 6,
	} :: FireLayer,
	flame = {
		size = { 2.6, 4, 1.1 },
		life = { 0.55, 0.9 },
		speed = { 1.5, 3 },
		rate = 16,
		emission = 0.55,
		brightness = 2.5,
		alpha = { 0.2, 0.12, 1 },
		zOffset = 0.3,
		spread = 10,
	} :: FireLayer,
	smoke = {
		size = { 1.2, 2.8, 3.8 },
		life = { 1.6, 2.6 },
		speed = { 2, 3.5 },
		rate = 4,
		emission = 0,
		brightness = 1,
		alpha = { 0.62, 0.74, 1 },
		zOffset = -0.4,
		spread = 14,
	} :: FireLayer,
	SMOKE_COLOR = Color3.fromRGB(70, 62, 58),
	RISE = 5, -- studs/s^2 of upward pull on the flame layers
	SMOKE_RISE = 1.5, -- the smoke's own, slower pull
	SMOKE_DRAG = 0.6,
	SMOKE_SPIN = 30, -- degrees a second, either way
	CAMPFIRE = 5, -- a road or waystone campfire's flame, as a Fire size
}

-- Two-layer light (Ice Guy's falloff trick, Roblox has no falloff curve): each flame or lantern PointLight becomes a
-- short, brighter core, and a FillLight sibling spills wide and dim with no shadow. Multipliers on the light's own
-- Brightness and Range (Range is capped at 60, the PointLight maximum).
VisualDirection.FILL_LIGHT = {
	CORE_RANGE = 0.6,
	CORE_BRIGHTNESS = 1.3,
	FILL_RANGE = 1.4,
	FILL_BRIGHTNESS = 0.3,
	MAX_RANGE = 60,
}

-- Pocket hall dressing (MapBuilder/Hearth.hall): a carved screen across the middle with a sconce on its door side. FLAME
-- is the hall braziers' cel flame as a Fire size (their Neon balls are 1.8 studs).
VisualDirection.HALL =
	{ SCREEN_W = 18, SCREEN_H = 10, SCREEN_T = 1.6, SCONCE_RANGE = 20, SCONCE_BRIGHTNESS = 1.2, FLAME = 4 }

return VisualDirection
