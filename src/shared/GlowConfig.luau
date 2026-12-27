--!strict
-- Restrained glow palette (pure data): what may glow, in which tone. Real flames glow day and night; windows and
-- lamps are dark glass by day and warm amber at night (client Ambience, NightGlow tag); magic flora glows dimly.
-- Read by client Waystones/Beams and by tools/world/visual_pass.luau (which writes the place).
local GlowConfig = {}

local function c(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

-- Daytime look of a NightGlow window or lamp: unlit dark glass, so nothing glows in the sun.
GlowConfig.DAY_GLASS = { material = "Glass", color = c(52, 46, 40) } -- material: an Enum.Material name

-- Night tones (GlowColor attribute). Deeper amber than the old pale yellow (255, 196, 110), so bloom stays small.
GlowConfig.NIGHT_WINDOW = c(232, 160, 88)
GlowConfig.NIGHT_LAMP = c(240, 168, 92)

GlowConfig.FLAME = c(255, 150, 64) -- brazier, campfire and hearth flames (always Neon)
-- the flame's Neon core sits half-transparent and small inside its bowl, so the Fire and embers carry the flame
GlowConfig.FLAME_CORE = { transparency = 0.45, maxSize = 2 }
GlowConfig.SPIRIT_FLORA = c(78, 160, 138) -- spirit-lantern flora: a dim teal glow, not mint neon
GlowConfig.LANTERN_GILL = c(190, 140, 80) -- the gills under the Lantern Caps' giant mushrooms, by night: dim amber
GlowConfig.FAIRY_PETAL = c(92, 150, 176) -- fairy-ring petals
GlowConfig.RIFT_CRYSTAL = c(104, 90, 150) -- the eastern rift silhouette, a teaser in the mist

-- World Tree crowns: a tree in blossom, by height: sky blue at the lowest (A), then lavender (C, E, B), pink at the top
-- (D), which is also the lightest, so the far silhouette keeps its volume. MapBuilder/WorldTreeBloom gives them to the
-- crowns in the place (near colour and FarGlow); Ambience/Skyline draws its far copy from A, E and D.
GlowConfig.CROWN_TONES = {
	WtCrownA = c(128, 170, 230),
	WtCrownB = c(246, 158, 212),
	WtCrownC = c(184, 160, 240),
	WtCrownD = c(255, 176, 218),
	WtCrownE = c(214, 164, 242),
} :: { [string]: Color3 }

-- Light over undiscovered waystones: a thin pale-gold shaft, faint from afar.
GlowConfig.WAYSTONE_BEAM = {
	color = c(255, 224, 170),
	width = 5, -- studs, up close; its edges are soft, so about half of it reads as light
	widthPerStud = 0.006, -- and this much per stud of distance past that (18 wide at 3,000)
	-- at its brightest point; as solid Neon 0.78 drew six bright streaks across the golden-hour sky, this fades out
	farTransparency = 0.82,
	fadeFrom = 400, -- studs: fully at farTransparency beyond this
	fadeTo = 60, -- studs: invisible within this
}

-- Personal loot pillars (client Loot): thin and half-clear, toned by what the drop is.
GlowConfig.LOOT = {
	gold = c(236, 190, 96),
	uncommon = c(112, 196, 146),
	rare = c(156, 124, 226),
	width = 1.6,
	height = 26,
	transparency = 0.55,
}

-- The world-event beacon (client WorldEvent): a soft flame-toned shaft of light over its site, seen across the map,
-- fading out as the camera comes close so it never fills the screen; there a ring on the ground shows the arena's edge.
GlowConfig.EVENT_BEACON = {
	color = c(255, 150, 64),
	width = 12, -- studs, up close; its edges are soft, so about half of it reads as light
	widthPerStud = 0.02, -- and this much per stud of distance past that (30 wide at 1,500, 60 at 3,000)
	height = 1400,
	farTransparency = 0.4,
	fadeFrom = 900, -- studs: fully at farTransparency beyond this
	fadeTo = 250, -- studs: invisible within this
	ringSeen = 250, -- studs: the ring is at farTransparency too within this
	ringGone = 400, -- studs: and invisible beyond this
}

return GlowConfig
