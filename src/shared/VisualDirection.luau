--!strict
-- Visual direction and frame budget numbers (pure data): lighting scales, colour grade, culling and the three quality tiers.
local VisualDirection = {}

VisualDirection.ENV_DIFFUSE = 0.35 -- Lighting.EnvironmentDiffuseScale: less flat sky fill, more contrast in shade
VisualDirection.ENV_SPECULAR = 0.65 -- Lighting.EnvironmentSpecularScale
VisualDirection.GRADE_SATURATION = -0.12 -- base ColorCorrection saturation (replaces Moods.BASE_SATURATION)
VisualDirection.GRADE_CONTRAST = 0.18 -- added to the palette contrast
VisualDirection.AMBIENT_FLOOR = Color3.fromRGB(34, 36, 46) -- Ambient / OutdoorAmbient never go below this: canopy undersides stay readable
VisualDirection.GRASS_LENGTH = 0.85 -- Terrain.GrassLength: tall, swaying meadow grass
VisualDirection.CULL_DISTANCE = 350 -- studs from the camera: god-rays and valley mist beyond this are switched off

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
