--!strict
-- Kingdom data for the zone banner, the world map labels and the per-realm mood, particles and sound bed. Keyed by the
-- WorldLayout zone id of each realm; a missing zone id simply never matches. Mood numbers are blend targets for client
-- Ambience (colours, haze, multipliers), never ClockTime: WorldClock owns the day cycle.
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
	moonScale: number?, -- Noctis: the moon grows by this factor (Blood Moon), with the red tint doing the rest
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
			tint = c(255, 226, 170),
			-- tarnished gold near, ashy blue at the horizon: the sun rim-lights, the distance stays cold
			atmoColor = c(214, 186, 140),
			decay = c(120, 128, 148),
			saturation = 0.02,
			haze = 1.8,
			density = 0.32,
			brightnessMul = 1.2,
			exposureAdd = 0.05,
		},
		fx = { texture = SPARK, color = c(255, 226, 150), rate = 8, speed = 1, size = 0.3, drift = 0.5 },
		bed = { sound = "BirdsLoop", volume = 0.25, dayOnly = true },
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
			saturation = 0.1,
			haze = 2,
			density = 0.36,
			brightnessMul = 0.95,
			exposureAdd = 0,
		},
		fx = { texture = SPARK, color = c(190, 245, 140), rate = 20, speed = 0.8, size = 0.35, drift = 0.6 },
		bed = { sound = "BirdsLoop", volume = 0.35, dayOnly = true },
	},
	RealmNoctis = {
		id = "RealmNoctis",
		name = "Noctis Dominion",
		motto = "The dark keeps what the day forgets.",
		crest = { image = "rbxassetid://81001197979051", color = c(150, 90, 200), trim = c(235, 150, 170) },
		mood = {
			weight = 0.75,
			tint = c(255, 175, 190),
			atmoColor = c(120, 60, 100),
			decay = c(90, 30, 60),
			saturation = -0.08,
			haze = 2.3,
			density = 0.42,
			brightnessMul = 0.8,
			exposureAdd = 0.05,
			moonScale = 2.2,
		},
		fx = { texture = SPARK, color = c(210, 120, 160), rate = 14, speed = 0.7, size = 0.3, drift = 0.3 },
		bed = { sound = "CrowdLoop", volume = 0.12, dayOnly = false },
	},
	RealmDraconic = {
		id = "RealmDraconic",
		name = "Draconic Hegemony",
		motto = "Forged in ash, ruled by flame.",
		crest = { image = "rbxassetid://132909828919485", color = c(214, 92, 44), trim = c(255, 200, 120) },
		mood = {
			weight = 0.7,
			tint = c(255, 190, 140),
			atmoColor = c(200, 110, 60),
			decay = c(190, 70, 30),
			saturation = -0.05,
			haze = 2.6,
			density = 0.46,
			brightnessMul = 0.9,
			exposureAdd = 0,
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
