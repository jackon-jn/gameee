--!strict
-- Kingdom data for the world map (names, crests and mottos; the card on entering a realm shows neither crest nor motto)
-- and the per-realm mood, particles and sound bed. Keyed by the WorldLayout zone id of each realm; a missing zone id
-- simply never matches. Mood numbers are blend targets for client Ambience (colours, haze, multipliers); `clock` holds
-- the hour a client shows inside a realm, while WorldClock still owns the day cycle (night events, spawns).
local ZoneRules = require(script.Parent.ZoneDiscovery)

export type Crest = { image: string, color: Color3, trim: Color3 }
export type Mood = {
	weight: number, -- 0..1: how far the look moves toward the target inside the realm
	tint: Color3,
	atmoColor: Color3,
	decay: Color3,
	saturation: number,
	haze: number,
	density: number,
	brightnessMul: number, -- multiplies the day cycle's brightness (Dawn: 2.6 at 16.8h x 1.35 = the brief's 3.5)
	exposureAdd: number,
	clock: number?, -- Solarian: the sky holds this hour inside the realm (client look only)
	sunShift: Color3?, -- Lighting.ColorShift_Top target, in place of the clock's own (LightingPresetConfig.SUN)
	rays: number?, -- SunRays intensity target
	cover: number?, -- cloud cover
	ambient: Color3?, -- shade colours
	outdoor: Color3?,
	moonScale: number?, -- Noctis: a crimson Blood Moon stands in for the moon, this many times its size
	night: NightMood?, -- blended in from dusk to full night and out again by dawn (Ambience Moods.nightAt)
}
-- The night-only look of a realm (Noctis Starlight): sky and shade colours plus a thinner cloud deck so stars show.
export type NightMood = {
	weight: number,
	tint: Color3,
	atmoColor: Color3,
	decay: Color3,
	ambient: Color3,
	outdoor: Color3,
	saturation: number,
	haze: number,
	density: number,
	brightnessMul: number,
	cover: number,
	cloudDensity: number,
	cloudColor: Color3,
	exposureAdd: number, -- the day's offset does not carry into the night, so the night names its own
}
export type Fx = { texture: string, color: Color3, rate: number, speed: number, size: number, drift: number }
export type Bed = { sound: string, volume: number, dayOnly: boolean } -- sound is a key of client Sounds.IDS
export type Kingdom = {
	id: string,
	name: string,
	motto: string,
	crest: Crest,
	mood: Mood,
	fx: Fx,
	bed: Bed,
}

local function c(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

local SPARK = "rbxasset://textures/particles/sparkles_main.dds"
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"

local Kingdoms = {}

Kingdoms.IDS = { "DawnMeadow", "RealmSolarian", "RealmSylvana", "RealmNoctis", "RealmDraconic" }

Kingdoms.BY_ID = {
	DawnMeadow = {
		id = "DawnMeadow",
		name = "Dawn Meadow",
		motto = "Every road begins in light.",
		crest = { image = "rbxassetid://97118168798916", color = c(236, 190, 96), trim = c(255, 240, 200) },
		mood = {
			weight = 0.6,
			-- the hub and the open meadow: close to the clock palette (Meadow Gold, Ambience/Palettes), which carries the
			-- haze colours; lush, light haze
			tint = c(255, 242, 220),
			saturation = 0.28,
			haze = 1.2,
			density = 0.22,
			brightnessMul = 1.1,
			exposureAdd = 0.05,
		},
		fx = { texture = SPARK, color = c(255, 214, 120), rate = 8, speed = 1, size = 0.3, drift = 0.5 },
		bed = { sound = "BirdsLoop", volume = 0.6, dayOnly = true },
	},
	RealmSolarian = {
		id = "RealmSolarian",
		name = "Solarian Sanctum",
		motto = "What is clean is kept; what is kept is bright.",
		crest = { image = "rbxassetid://128394273577534", color = c(240, 220, 150), trim = c(255, 255, 255) },
		mood = {
			weight = 0.65,
			tint = c(255, 250, 235),
			atmoColor = c(250, 240, 215),
			decay = c(255, 235, 190),
			saturation = -0.02,
			haze = 1.2,
			density = 0.24,
			brightnessMul = 1.3,
			exposureAdd = 0.15,
			clock = 16.9, -- eternal late afternoon
			rays = 0.45,
		},
		fx = { texture = SPARK, color = c(255, 246, 215), rate = 10, speed = 1.2, size = 0.28, drift = 0.8 },
		bed = { sound = "FountainLoop", volume = 0.2, dayOnly = false },
	},
	RealmSylvana = {
		id = "RealmSylvana",
		name = "Sylvana Concordat",
		motto = "We are the grove, and the grove remembers.",
		crest = { image = "rbxassetid://96957955332701", color = c(94, 180, 120), trim = c(220, 245, 190) },
		mood = {
			weight = 0.65,
			tint = c(200, 255, 205),
			atmoColor = c(130, 205, 150),
			decay = c(80, 170, 110),
			saturation = 0.13,
			haze = 2.1,
			density = 0.37,
			brightnessMul = 0.77,
			exposureAdd = 0,
			cover = 0.46,
		},
		fx = { texture = SPARK, color = c(190, 245, 140), rate = 20, speed = 0.8, size = 0.35, drift = 0.6 },
		bed = { sound = "BirdsLoop", volume = 0.65, dayOnly = true },
	},
	RealmNoctis = {
		id = "RealmNoctis",
		name = "Noctis Dominion",
		motto = "The dark keeps what the day forgets.",
		crest = { image = "rbxassetid://81001197979051", color = c(150, 90, 200), trim = c(235, 150, 170) },
		mood = {
			weight = 0.9, -- dark at every hour, like cold moonlight
			tint = c(236, 214, 246),
			atmoColor = c(128, 108, 160),
			decay = c(76, 71, 116),
			ambient = c(74, 80, 120),
			outdoor = c(96, 102, 146),
			saturation = -0.19,
			haze = 2.5,
			density = 0.42,
			brightnessMul = 0.3,
			exposureAdd = 0.17,
			cover = 0.82,
			moonScale = 2.2,
			sunShift = c(4, 6, 26), -- cold light on dark stone at every hour
			night = {
				weight = 0.9,
				tint = c(196, 204, 255),
				atmoColor = c(49, 47, 81),
				decay = c(76, 71, 116),
				ambient = c(175, 162, 241),
				outdoor = c(176, 164, 242),
				saturation = 0,
				haze = 1.4,
				density = 0.3,
				brightnessMul = 1.3,
				cover = 0.2,
				cloudDensity = 0.35,
				cloudColor = c(52, 50, 90),
				exposureAdd = 0.72,
			},
		},
		fx = { texture = SPARK, color = c(160, 150, 240), rate = 14, speed = 0.7, size = 0.3, drift = 0.3 },
		bed = { sound = "NoctisWindLoop", volume = 0.3, dayOnly = false },
	},
	RealmDraconic = {
		id = "RealmDraconic",
		name = "Draconic Hegemony",
		motto = "Forged in ash, ruled by flame.",
		crest = { image = "rbxassetid://132909828919485", color = c(214, 92, 44), trim = c(255, 200, 120) },
		mood = {
			weight = 0.7,
			tint = c(255, 196, 150),
			atmoColor = c(131, 56, 31),
			decay = c(66, 28, 18),
			saturation = -0.01,
			haze = 3.2,
			density = 0.5,
			brightnessMul = 0.45,
			exposureAdd = 0,
			cover = 0.95,
		},
		fx = { texture = SMOKE, color = c(120, 100, 90), rate = 40, speed = 4, size = 0.6, drift = -3 },
		bed = { sound = "FireLoop", volume = 0.3, dayOnly = false },
	},
} :: { [string]: Kingdom }

-- Second line of the banner for realms whose zone is named after a place inside the kingdom.
Kingdoms.PLACE = { RealmDraconic = "Ashfall Caldera" } :: { [string]: string }

local realmZones: { any }? = nil
local source: any = nil

-- The id of the realm whose zone box holds `position`, or nil. Zones whose id is not a kingdom are skipped, so a small
-- sub-zone listed first (a village inside a realm) never hides the realm around it.
function Kingdoms.realmAt(zones: { any }, position: Vector3): string?
	if source ~= zones then
		source = zones
		local list: { any } = {}
		for _, zone in zones do
			if Kingdoms.BY_ID[zone.id] then
				table.insert(list, zone)
			end
		end
		realmZones = list
	end
	local zone = ZoneRules.zoneAt(realmZones :: { any }, position)
	return if zone then zone.id else nil
end

return Kingdoms
