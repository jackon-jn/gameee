--!strict
-- Region moods for Ambience: each zone id tints the current look (colour, haze, saturation) toward a regional mood.
-- Zone ids come from WorldLayout.ZONES; the mood is a blend target, so the day cycle still shows through.
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Kingdoms = require(ReplicatedStorage.Shared.Kingdoms)
local LightingPresetConfig = require(ReplicatedStorage.Shared.LightingPresetConfig)
local VisualDirection = require(ReplicatedStorage.Shared.VisualDirection)
local Palettes = require(script.Parent.Palettes)

export type Mood = { weight: number, look: { [string]: any }, night: { weight: number, look: { [string]: any } }? }

local function c(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

local Moods = {}

Moods.BASE_SATURATION = VisualDirection.GRADE_SATURATION -- muted golden hour (numbers in VisualDirection)
Moods.BASE_HAZE = 0.25 -- extra haze everywhere for depth

Moods.BY_ZONE = {
	-- The golden sandstone plateau (#238). Not a zone box: Ambience fades it in by PlateauLayout.weight. The day's final
	-- numbers (haze and saturation lose the base added later); nothing of its own at night.
	Plateau = {
		weight = 1,
		look = {
			tint = c(255, 238, 206),
			brightness = 3,
			exposure = 0,
			density = 0.2,
			haze = 1.8 - Moods.BASE_HAZE,
			saturation = 0.2 - Moods.BASE_SATURATION,
			cover = 0.25,
		},
		night = { weight = 0, look = {} },
	},
	-- A roaming mini-boss's lair. Not a zone box: Ambience fades it in by distance to each WorldLayout.MINIBOSSES home,
	-- so a new player reads ash-red haze and drained colour well before the boss wakes (emergeRange 60).
	Lair = {
		weight = 0.75,
		look = {
			tint = c(240, 206, 198),
			atmoColor = c(110, 84, 80),
			decay = c(84, 46, 50),
			glare = 0.3,
			saturation = -0.3,
			haze = 3,
			density = 0.42,
			cover = 0.85,
			cloudColor = c(128, 104, 100),
			brightnessMul = 0.85,
		},
		-- at night the day's ash-red fog would glow twice as bright as the horror night round it, so it turns dark rust
		night = {
			weight = 0.75,
			look = { atmoColor = c(56, 40, 42), decay = c(44, 26, 30), cloudColor = c(60, 46, 46) },
		},
	},
	-- The swamp trail. Not a zone box: Ambience fades it in by LandmarkLayout.swampMist. Cool, wet, green air low over the
	-- tarn; the night is the common blue night, only mistier and a little greener.
	Swamp = {
		weight = 0.7,
		look = {
			tint = c(222, 244, 236),
			atmoColor = c(150, 186, 178),
			decay = c(92, 132, 128),
			glare = 0.1,
			saturation = -0.06,
			haze = 2.4,
			density = 0.38,
			cover = 0.65,
			brightnessMul = 0.92,
		},
		night = {
			weight = 0.6,
			look = { atmoColor = c(104, 144, 170), decay = c(72, 110, 138), haze = 2.1, density = 0.32 },
		},
	},
	-- The Golden Vale: warm gold air with a little more haze low down. Not a zone box, as the zone has the home meadow's
	-- mood: Ambience fades it in by LandmarkLayout.air, and keeps it out of a new player's first view. By day only.
	Vale = {
		weight = 0.6,
		look = {
			tint = c(255, 234, 196),
			atmoColor = c(240, 206, 148),
			decay = c(232, 176, 108),
			glare = 0.4,
			saturation = 0.28,
			haze = 2.4,
			density = 0.27,
			cloudColor = c(255, 236, 206),
		},
		night = { weight = 0, look = {} },
	},
	-- Mirror Tarn: cool, clear air, so the far shore stands sharp over the water. As the vale: by LandmarkLayout.air, and
	-- by day only; it gives way to the swamp's mist on the west shore.
	Tarn = {
		weight = 0.7,
		look = {
			tint = c(236, 246, 255),
			atmoColor = c(170, 204, 224),
			decay = c(104, 164, 206),
			saturation = 0.24,
			haze = 0.6,
			density = 0.16,
			cover = 0.42,
			cloudColor = c(255, 255, 255),
			brightnessMul = 1.05,
		},
		night = { weight = 0, look = {} },
	},
	-- The south and east coasts. Not a zone box: Ambience fades it in toward the coast. A clear, bright sky with
	-- white cumulus over a turquoise sea (owner's surfing reference, 2026-12-21). By day only: it fades out at night.
	Sea = {
		weight = 0.8,
		look = {
			tint = c(244, 251, 255),
			atmoColor = c(210, 234, 248), -- pale blue near haze, so the horizon melts into the sky
			decay = c(178, 216, 240),
			glare = 0.45, -- a bright sun halo over open water
			saturation = 0.04, -- on top of BASE_SATURATION, which mutes the golden hour elsewhere
			haze = 0.8, -- pastel (Fable Gate 1: the sky read too saturated); much more whitens the whole sky
			density = 0.22,
			cover = 0.5, -- big separate cumulus with blue between; higher cover merges them into a sheet
			cloudDensity = 0.85,
			cloudColor = c(255, 255, 255),
			brightnessMul = 1.15,
			rays = 0.09,
		},
		night = { weight = 0, look = {} },
	},
	-- Crimson Mire: crimson sky (Decay, the far hue) over teal ground fog (Color, the near hue); Decay needs Glare > 0
	CrimsonMire = {
		weight = 0.7,
		look = {
			tint = c(255, 214, 206),
			atmoColor = c(58, 80, 80),
			decay = c(152, 48, 45),
			glare = 0.5,
			saturation = 0,
			haze = 2.6,
			density = 0.4,
			cover = 0.7,
			cloudColor = c(148, 72, 64),
		},
	},
	-- Catacombs entrance (surface pad in the Wilds): blue-violet mist
	Catacombs = {
		weight = 0.6,
		look = {
			tint = c(200, 204, 240),
			atmoColor = c(56, 62, 98),
			decay = c(38, 40, 70),
			saturation = -0.08,
			haze = 2.2,
			density = 0.46,
		},
	},
	-- Ashfall Caldera: lava-orange near haze, dark basalt-red distance
	Cinderhold = {
		weight = 0.65,
		look = {
			tint = c(255, 200, 158),
			atmoColor = c(173, 90, 48),
			decay = c(91, 38, 23),
			glare = 0.4,
			saturation = -0.04,
			haze = 2.6,
			density = 0.46,
			cover = 0.75,
			cloudColor = c(110, 52, 32),
			brightnessMul = 0.41, -- as dark as the Draconic realm round it
		},
	},
	-- Sylvana: golden
	WorldTree = {
		weight = 0.55,
		look = {
			tint = c(255, 238, 246), -- pale rose air with a lavender edge, under a tree in blossom
			atmoColor = c(232, 206, 226),
			decay = c(196, 166, 224),
			saturation = 0.05,
			-- thinner than the day mist (Gate 2, 2026-12-19): thicker haze here hid the tree's crown from its own waystone
			haze = 1.2,
			density = 0.2,
			brightnessMul = 0.73, -- as dim as the Sylvana realm round it
		},
	},
	TempleRuins = {
		weight = 0.35,
		look = {
			tint = c(250, 235, 185),
			atmoColor = c(225, 205, 150),
			decay = c(200, 160, 90),
			saturation = 0,
			haze = 1.8,
			density = 0.32,
		},
	},
	-- Starlight Abyss: deep starlit blue
	StarlightAbyss = {
		weight = 0.8,
		look = {
			tint = c(160, 185, 255),
			atmoColor = c(30, 50, 110),
			decay = c(20, 30, 80),
			saturation = -0.1,
			haze = 2.4,
			density = 0.5,
			brightness = 0.7,
		},
	},
	AmethystMine = {
		weight = 0.6,
		look = {
			tint = c(210, 180, 255),
			atmoColor = c(70, 50, 120),
			decay = c(50, 30, 90),
			saturation = -0.05,
			haze = 2,
			density = 0.45,
		},
	},
} :: { [string]: Mood }
Moods.BY_ZONE.SeedkeeperLedge = Moods.BY_ZONE.WorldTree -- the vine ledge on the trunk keeps the tree's look

-- Each kingdom's mood (shared/Kingdoms.luau). The multiplier and exposure offset ride on the day cycle's own brightness
-- (a realm's `clock` is held by Ambience before the palette is read), so a realm is a tint on the hour it shows.
for id, kingdom in Kingdoms.BY_ID do
	local m = kingdom.mood
	local n = m.night
	Moods.BY_ZONE[id] = {
		weight = m.weight,
		look = {
			tint = m.tint,
			atmoColor = m.atmoColor,
			decay = m.decay,
			saturation = m.saturation,
			haze = m.haze,
			density = m.density,
			brightnessMul = m.brightnessMul,
			exposureAdd = m.exposureAdd,
			rays = m.rays,
			cover = m.cover,
			ambient = m.ambient,
			outdoor = m.outdoor,
		},
		night = n and {
			weight = n.weight,
			look = {
				tint = n.tint,
				atmoColor = n.atmoColor,
				decay = n.decay,
				ambient = n.ambient,
				outdoor = n.outdoor,
				saturation = n.saturation,
				haze = n.haze,
				density = n.density,
				brightnessMul = n.brightnessMul,
				cover = n.cover,
				cloudDensity = n.cloudDensity,
				cloudColor = n.cloudColor,
				exposureAdd = n.exposureAdd,
			},
		},
	}
end

-- `brightnessMul` and `cover` are set for daylight: a mood without a night look keeps the common night's own
for _, mood: Mood in Moods.BY_ZONE :: { [string]: Mood } do
	if mood.look.brightnessMul and not mood.night then
		local look = table.clone(mood.look)
		look.brightnessMul, look.cover = nil, nil
		mood.night = { weight = mood.weight, look = look }
	end
end

-- 0 by day, 1 at full night, ramping with the palette keys (dusk 18.5 -> 19.5, dawn 4.5 -> 6).
function Moods.nightAt(clock: number): number
	if clock >= 19.5 or clock <= 4.5 then
		return 1
	elseif clock > 18.5 then
		return clock - 18.5
	elseif clock < 6 then
		return (6 - clock) / 1.5
	end
	return 0
end

-- The look `look` becomes under the full weather `id` (a key of Palettes.OVERLAYS).
function Moods.weather(look: Palettes.Look, id: string, clock: number): Palettes.Look
	-- fog and snow are pale: they darken as the night floor rises, or its exposure makes their dusk lighter than their noon
	local pale = id == "Fog" or id == "Snow"
	local night = if pale then LightingPresetConfig.nightFloorShare(clock) else Moods.nightAt(clock)
	local goal = Palettes.overlayTarget(look, Palettes.OVERLAYS[id], night)
	if id == "Storm" then -- outside the bright day a storm is the rain's dark blue, so the lightning is the bright moment
		goal = Palettes.lerp(goal, Moods.weather(look, "Rain", clock), LightingPresetConfig.stormShare(clock))
	end
	return goal
end

-- `look` with the mood's overrides applied (the blend target).
local function target(look: Palettes.Look, over: { [string]: any }): Palettes.Look
	local out: any = table.clone(look)
	for key, value in over do
		if key == "brightnessMul" then
			out.brightness = look.brightness * value
		elseif key == "exposureAdd" then
			out.exposure = look.exposure + value
		else
			out[key] = value
		end
	end
	return out :: Palettes.Look
end

-- The look blended toward the mood of `zoneId` by `amount` (0..1) of the mood's weight; unknown zones leave it as is.
function Moods.apply(look: Palettes.Look, zoneId: string?, amount: number): Palettes.Look
	local mood = if zoneId then Moods.BY_ZONE[zoneId] else nil
	if not mood or amount <= 0 then
		return look
	end
	local goal, weight = target(look, mood.look), mood.weight
	local night = mood.night
	local n = if night then Moods.nightAt(Lighting.ClockTime) else 0
	if night and n > 0 then
		goal = Palettes.lerp(goal, target(look, night.look), n)
		weight += (night.weight - weight) * n
	end
	return Palettes.lerp(look, goal, weight * amount)
end

-- The royal capital's noon and rain by `capital` (0..1), and its wet dusk and lantern-lit night by `town` (0..1;
-- villages share them).
-- The night goes after the rain: rain after dark keeps the night's light, not the grey daylight of a wet noon. A storm
-- (`storm`, 0..1) then darkens that night a step.
function Moods.capital(
	look: Palettes.Look,
	clock: number,
	capital: number,
	town: number,
	rain: number,
	storm: number
): Palettes.Look
	local looks = LightingPresetConfig.CAPITAL
	look = Palettes.lerp(look, target(look, looks.day), capital * LightingPresetConfig.noonShare(clock))
	look = Palettes.lerp(look, target(look, looks.rain), capital * rain * LightingPresetConfig.noonShare(clock))
	local wet = math.min(1, rain + storm) -- a dusk storm is no lighter than the dusk rain
	look = Palettes.lerp(look, target(look, looks.dusk), town * wet * LightingPresetConfig.duskShare(clock))
	local night = town * Moods.nightAt(clock)
	look = Palettes.lerp(look, target(look, looks.night), night)
	return Palettes.lerp(look, target(look, LightingPresetConfig.STORM_TOWN_NIGHT), night * storm)
end

-- The eclipse look at `weight` (0..1); its numbers are final, so call this after every other grade is added.
function Moods.eclipse(look: Palettes.Look, weight: number): Palettes.Look
	return Palettes.lerp(look, target(look, LightingPresetConfig.ECLIPSE), weight)
end

return Moods
