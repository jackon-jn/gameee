--!strict
-- Audio mix data (pure): bus gains, per-sound cues (bus, volume, pitch jitter), the ambience duck and the distant one-shot pools.
local AudioMix = {}

export type Cue = { bus: string, volume: number, jitter: number }

-- Gains 0..1. Master multiplies every other bus.
AudioMix.BUSES = {
	Master = 1,
	Sfx = 1,
	Ui = 0.8,
	Ambience = 1,
	Beds = 1,
} :: { [string]: number }

-- Sound name (a key of client Sounds.IDS) -> bus, base volume (an explicit volume at the call site replaces it) and
-- +/- PlaybackSpeed spread. Repeated sounds get a little jitter; bells and loops none. Base volumes level each asset by
-- its RMS measured in Studio (AudioAnalyzer, Volume 1, 2026-12-17), so quiet files get more than 1 and hot ones less.
AudioMix.CUES = {
	Anvil = { bus = "Sfx", volume = 1, jitter = 0.06 },
	AnvilMiss = { bus = "Sfx", volume = 1, jitter = 0.05 },
	Reveal = { bus = "Sfx", volume = 1, jitter = 0 },
	Bell = { bus = "Sfx", volume = 1, jitter = 0 },
	StarFall = { bus = "Sfx", volume = 1, jitter = 0 },
	StarImpact = { bus = "Sfx", volume = 1, jitter = 0.04 },
	ShardTake = { bus = "Sfx", volume = 1, jitter = 0.06 },
	LanternLight = { bus = "Sfx", volume = 0.5, jitter = 0.05 },
	Shutter = { bus = "Ui", volume = 1, jitter = 0 },
	Rumble = { bus = "Sfx", volume = 1, jitter = 0.04 },
	Boing = { bus = "Sfx", volume = 1, jitter = 0.08 },
	Splash = { bus = "Sfx", volume = 1, jitter = 0.06 },
	PenScratch = { bus = "Ui", volume = 1, jitter = 0.06 },
	PageTurn = { bus = "Ui", volume = 1, jitter = 0.05 },
	MapOpen = { bus = "Ui", volume = 0.8, jitter = 0.04 },
	MapClose = { bus = "Ui", volume = 0.8, jitter = 0.04 },
	PaperRustle = { bus = "Ui", volume = 0.6, jitter = 0.1 },
	ChronicleBell = { bus = "Sfx", volume = 1, jitter = 0 },
	UiClick = { bus = "Ui", volume = 0.5, jitter = 0.05 },
	QuestChime = { bus = "Ui", volume = 2.5, jitter = 0 },
	Thunder = { bus = "Sfx", volume = 0.7, jitter = 0.05 },
	Whoosh = { bus = "Sfx", volume = 0.6, jitter = 0.08 },
	BoneBreak = { bus = "Sfx", volume = 0.6, jitter = 0.06 },
	Hit = { bus = "Sfx", volume = 0.35, jitter = 0.07 },
	-- loops: AmbientLoop emitters (Ambience bus) and the global beds (Beds bus)
	FountainLoop = { bus = "Ambience", volume = 0.5, jitter = 0 },
	FireLoop = { bus = "Ambience", volume = 0.6, jitter = 0 },
	CrowdLoop = { bus = "Ambience", volume = 0.35, jitter = 0 },
	BirdsLoop = { bus = "Ambience", volume = 0.4, jitter = 0 },
	WindLoop = { bus = "Beds", volume = 0.8, jitter = 0 },
	RainLoop = { bus = "Beds", volume = 0.35, jitter = 0 }, -- a storm at full; the weather scales it down
	NightLoop = { bus = "Beds", volume = 1, jitter = 0 },
	-- the sky isles, the underworld, the cave and the mine (assets in Soundscape, REALM_BEDS), level with Noctis' bed at RMS 0.013
	HalcyonLoop = { bus = "Beds", volume = 0.2, jitter = 0 },
	EmberLoop = { bus = "Beds", volume = 0.12, jitter = 0 },
	CaveLoop = { bus = "Beds", volume = 0.18, jitter = 0 },
	MineLoop = { bus = "Beds", volume = 0.75, jitter = 0 },
	-- distant one-shots (ONESHOTS)
	Raven = { bus = "Ambience", volume = 0.4, jitter = 0.06 },
	Owl = { bus = "Ambience", volume = 0.4, jitter = 0.05 },
	WindGust = { bus = "Ambience", volume = 0.4, jitter = 0.05 },
	StoneCreak = { bus = "Ambience", volume = 0.4, jitter = 0.06 }, -- RMS 0.085 (the old wood creak was 0.306 at 0.12)
	DistantHowl = { bus = "Ambience", volume = 0.15, jitter = 0.04 },
} :: { [string]: Cue }

-- Big moments (waystone ascent, chronicle bell): ambience dips to `level` (0.5 is about -6 dB) over `attack` seconds, then
-- comes back over `release` seconds.
AudioMix.DUCK = { level = 0.5, attack = 0.3, release = 1.5 }

-- The wind bed plays outdoors everywhere, scaled down by `townScale` inside these zones (WorldLayout.ZONES ids).
AudioMix.WIND = {
	townScale = 0.4,
	townZones = { Hub = true, Castle = true, Millbrook = true, Riverbend = true, Pinehollow = true, Ashford = true },
} :: { townScale: number, townZones: { [string]: boolean } }

-- Distant ambient one-shots: a random pool pick (day or night, by daylight) every minGap..maxGap seconds, in 3D at a random
-- point minDist..maxDist studs from the camera. noRepeat = how many of the latest picks are excluded. range = studs where
-- the linear rolloff reaches silence (the default inverse-square curve makes them inaudible past ~50 studs).
AudioMix.ONESHOTS = {
	day = { "Raven", "WindGust", "StoneCreak" },
	night = { "Owl", "DistantHowl", "WindGust" },
	minGap = 22,
	maxGap = 55,
	minDist = 90,
	maxDist = 220,
	noRepeat = 2,
	volume = 0.8,
	range = 330,
} :: {
	day: { string },
	night: { string },
	minGap: number,
	maxGap: number,
	minDist: number,
	maxDist: number,
	noRepeat: number,
	volume: number,
	range: number,
}

return AudioMix
