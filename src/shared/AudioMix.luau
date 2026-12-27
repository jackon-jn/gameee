--!strict
-- Audio mix data (pure): bus gains, per-sound cues (bus, volume, pitch jitter), the ambience duck and the distant one-shot pools.
local CloudAtmosphereConfig = require(script.Parent.CloudAtmosphereConfig)
local ShotRules = require(script.Parent.ShotRules)
local WorldLayout = require(script.Parent.WorldLayout)
local ZoneDiscovery = require(script.Parent.ZoneDiscovery)

local AudioMix = {}

export type Cue = { bus: string, volume: number, jitter: number }

-- Asset ids ("rbxassetid://..."), each proven in Studio (IsReady, TimeLength) but for the last ten (marked below), whose
-- lengths are only listed. A name with an empty id plays nothing.
AudioMix.IDS = {
	Anvil = "rbxassetid://9113133597", -- ProSoundEffects "Anvil Hits Ringing Metal Clinks Blacksmith 6", 0.75 s
	AnvilMiss = "rbxassetid://9125362690", -- ProSoundEffects "Anvil Hits Ringing Metal Clinks Some Muted 3", 1.09 s
	Reveal = "rbxassetid://9125646918", -- ProSoundEffects "Magic Whooshes Pass Bys Metallic Shimmering", 1.82 s
	TowerBell = "rbxassetid://9118150178", -- the capital bell: a long resonating church bell
	Bell = "rbxassetid://9113804189", -- one church bell stroke, about 8 s
	StarFall = "rbxassetid://9125647212", -- ProSoundEffects "Magic Whooshes Pass Bys Metallic Shimmering", 2.94 s
	StarImpact = "rbxassetid://9118617342", -- ProSoundEffects "Rock Impact Large Hit Scrape 1"
	ShardTake = "rbxassetid://9119447936", -- crystal
	LanternLight = "rbxassetid://9117988736", -- ProSoundEffects, the fire ignite take
	Shutter = "rbxassetid://17208312548", -- Roblox "Roblox GUI - Camera Shutter", 0.53 s
	Rumble = "rbxassetid://9113223222", -- ProSoundEffects "Avalanche Rumble 15"
	Boing = "rbxassetid://9113863528", -- ProSoundEffects "Comic Tube Bounce 2"
	Splash = "rbxassetid://9120585252", -- ProSoundEffects "Water Splash Big Water Splash Dive In 1"
	PenScratch = "rbxassetid://117783733322993", -- scripts/sfx_engine.py ui_pen_scratch_myth_3, 0.65 s
	PageTurn = "rbxassetid://70390414161353", -- scripts/sfx_engine.py ui_page_turn_myth_1, 0.57 s
	MapOpen = "rbxassetid://9125723595", -- ProSoundEffects "Paper Packet Handling Unfolding Crumpled She (SFX)", 1.84 s
	MapClose = "rbxassetid://9125723912", -- ProSoundEffects, same series, 0.76 s
	BoneBreak = "rbxassetid://9113542363", -- ProSoundEffects "Bone Cracks 10 (SFX)", 0.59 s
	HorseBlow = "rbxassetid://9113630346", -- ProSoundEffects "Bull Breaths 13 (SFX)", 2.40 s: two long breaths
	HorseSnort = "rbxassetid://9113630351", -- ProSoundEffects "Bull Breaths 15 (SFX)", 1.08 s
	PaperRustle = "rbxassetid://9125723588", -- ProSoundEffects, same series, 0.47 s
	ChronicleBell = "rbxassetid://105544841300756", -- scripts/sfx_engine.py chronicler_bell_myth_2, 4.45 s
	-- looping ambience (Soundscape)
	FountainLoop = "rbxassetid://9120557693", -- fountain
	FireLoop = "rbxassetid://9112780462", -- fireplace
	CrowdLoop = "rbxassetid://9112766543", -- market
	BirdsLoop = "rbxassetid://9116970949", -- morning birds
	WindLoop = "rbxassetid://9113286969", -- ProSoundEffects "Barstow Wind Light Blustery Low Howl 2"
	NightLoop = "rbxassetid://9112764891", -- night crickets
	PlateauWindLoop = "rbxassetid://9114057128", -- ProSoundEffects "Desert Wind Whistley Light Gusts 2 (SFX)", 92 s
	-- interface, feel and weather cues
	UiClick = "rbxassetid://15675032796", -- Roblox "Roblox_UI_Small_Click", 0.13 s
	QuestChime = "rbxassetid://1840525342", -- harp chord
	Thunder = "rbxassetid://9120017047", -- ProSoundEffects "Thunder Distant Boom Thud Rapid Hits 5"
	Whoosh = "rbxassetid://15675028888", -- Roblox "Roblox_UI_Whoosh_02", 0.49 s
	Hit = "rbxassetid://9113484620", -- ProSoundEffects "Body Hit 4"
	-- distant ambient one-shots (Soundscape)
	Raven = "rbxassetid://9118065645", -- ProSoundEffects "Raven 2"
	Owl = "rbxassetid://9117181540", -- ProSoundEffects "Owl Hooting Reverberant Several 1"
	WindGust = "rbxassetid://9120697985", -- ProSoundEffects "Whoosh By Howling Wind Light Rumbling 4"
	StoneCreak = "rbxassetid://9113807062", -- ProSoundEffects "Cinder Block Slide On Stone Surface Course 2 (SFX)", 4.71 s
	DistantHowl = "rbxassetid://9120790529", -- ProSoundEffects "Wolf Howl Two Versions 1 (SFX)", 3.51 s
	-- weather and realm beds (Soundscape)
	RainLoop = "rbxassetid://9112794090", -- the downpour of a storm
	DrizzleLoop = "rbxassetid://9112852668", -- ProSoundEffects "Rain Continuous Drizzle 1", 36 s
	BlizzardLoop = "rbxassetid://9113287001", -- ProSoundEffects "Barstow Wind Light Blustery Low Howl 3", 27 s
	HalcyonLoop = "rbxassetid://9125603749", -- ProSoundEffects "Heavenly Presence Eerie Melodic Tones Mystic", 71.1 s, RMS 0.063
	EmberLoop = "rbxassetid://9112823199", -- ProSoundEffects "Lava Rumble 2", 53.7 s, RMS 0.106
	CaveLoop = "rbxassetid://9112795463", -- ProSoundEffects "Hollow Rumble 1 (SFX)", 106.3 s, RMS 0.071
	MineLoop = "rbxassetid://9120832471", -- ProSoundEffects "Wood Creaks 4", 52.5 s, RMS 0.017
	ForgeLoop = "rbxassetid://9113447191", -- forge
	WindmillLoop = "rbxassetid://9120930651", -- ProSoundEffects "Wood Movement Slow 1", 11 s
	TavernLoop = "rbxassetid://80194136724318", -- tavern and bards
	StreamLoop = "rbxassetid://9120606601", -- stream
	CoastLoop = "rbxassetid://9125394114", -- coast; fades, so two players cross-fade
	WaterfallLoop = "rbxassetid://9116496581", -- waterfall
	WaystoneHum = "rbxassetid://9126203855", -- waystone hum
	NoctisWindLoop = "rbxassetid://9114625552", -- Noctis wind
	SnowWindLoop = "rbxassetid://9113203961", -- snow wind
	MusicDay = "rbxassetid://138946861322309", -- capital by day
	MusicNight = "rbxassetid://121043273864795", -- capital by night
	MusicForest = "rbxassetid://91529000620312", -- forest and meadow
	MusicBoss = "rbxassetid://1836964211", -- boss
	MusicEclipse = "rbxassetid://1844859347", -- eclipse
	MusicNoctis = "rbxassetid://1846795485", -- Noctis
	-- not yet proven in Studio
	MusicPinehollow = "rbxassetid://122111551898581", -- forest elves
	MusicAshford = "rbxassetid://9038843249", -- dwarf smiths
	MusicRiverbend = "rbxassetid://1837155359", -- river beastfolk
	MusicMillbrook = "rbxassetid://1837524028", -- farmers
	MusicDraconic = "rbxassetid://1835286723", -- APM "Foreboding Volcano", listed 244 s
	MusicSolarian = "rbxassetid://9039655402", -- APM "Temple of the Sun (a)", listed 185 s
	FarHammer = "rbxassetid://9113445644", -- ProSoundEffects "Blacksmith Anvil Hammer Hits 9 (SFX)", listed 2 s
	Gulls = "rbxassetid://9118858259",
	LeafRustle = "rbxassetid://9114518577",
	DripLoop = "rbxassetid://9120607665", -- water dripping in a tunnel
} :: { [string]: string }

-- Gains 0..1. Master multiplies every other bus.
AudioMix.BUSES = {
	Master = 1,
	Sfx = 1,
	Ui = 0.8,
	Ambience = 1,
	Beds = 1,
	Music = 1,
} :: { [string]: number }

-- Sound name (a key of IDS) -> bus, base volume (an explicit volume at the call site replaces it) and
-- +/- PlaybackSpeed spread. Repeated sounds get a little jitter; bells and loops none. Base volumes level each asset by
-- its RMS measured in Studio (AudioAnalyzer, Volume 1, 2026-12-17), so quiet files get more than 1 and hot ones less.
AudioMix.CUES = {
	Anvil = { bus = "Sfx", volume = 1, jitter = 0.06 },
	AnvilMiss = { bus = "Sfx", volume = 1, jitter = 0.05 },
	Reveal = { bus = "Sfx", volume = 1, jitter = 0 },
	Bell = { bus = "Sfx", volume = 1, jitter = 0 },
	TowerBell = { bus = "Sfx", volume = 1, jitter = 0 },
	StarFall = { bus = "Sfx", volume = 1, jitter = 0 },
	StarImpact = { bus = "Sfx", volume = 0.64, jitter = 0.04 },
	ShardTake = { bus = "Sfx", volume = 1, jitter = 0.06 },
	LanternLight = { bus = "Sfx", volume = 0.19, jitter = 0.05 },
	Shutter = { bus = "Ui", volume = 1, jitter = 0 },
	Rumble = { bus = "Sfx", volume = 3, jitter = 0.04 },
	Boing = { bus = "Sfx", volume = 2.7, jitter = 0.08 },
	Splash = { bus = "Sfx", volume = 1.57, jitter = 0.06 },
	PenScratch = { bus = "Ui", volume = 1, jitter = 0.06 },
	PageTurn = { bus = "Ui", volume = 1, jitter = 0.05 },
	MapOpen = { bus = "Ui", volume = 0.8, jitter = 0.04 },
	MapClose = { bus = "Ui", volume = 0.8, jitter = 0.04 },
	PaperRustle = { bus = "Ui", volume = 0.6, jitter = 0.1 },
	ChronicleBell = { bus = "Sfx", volume = 1, jitter = 0 },
	UiClick = { bus = "Ui", volume = 0.5, jitter = 0.05 },
	QuestChime = { bus = "Ui", volume = 2.5, jitter = 0 },
	Thunder = { bus = "Sfx", volume = 3, jitter = 0.05 },
	Whoosh = { bus = "Sfx", volume = 0.6, jitter = 0.08 },
	HorseBlow = { bus = "Sfx", volume = 2, jitter = 0.05 },
	HorseSnort = { bus = "Sfx", volume = 2.5, jitter = 0.08 },
	BoneBreak = { bus = "Sfx", volume = 0.6, jitter = 0.06 },
	Hit = { bus = "Sfx", volume = 1.24, jitter = 0.07 },
	-- loops: AmbientLoop emitters (Ambience bus) and the global beds (Beds bus)
	FountainLoop = { bus = "Ambience", volume = 0.2, jitter = 0 },
	FireLoop = { bus = "Ambience", volume = 2, jitter = 0 },
	CrowdLoop = { bus = "Ambience", volume = 1, jitter = 0 },
	BirdsLoop = { bus = "Ambience", volume = 0.7, jitter = 0 },
	WindLoop = { bus = "Beds", volume = 1.3, jitter = 0 },
	RainLoop = { bus = "Beds", volume = 0.35, jitter = 0 }, -- a storm at full; the weather scales it down
	DrizzleLoop = { bus = "Beds", volume = 0.6, jitter = 0 }, -- quiet take: about half a storm's RMS
	BlizzardLoop = { bus = "Beds", volume = 0.4, jitter = 0 },
	NightLoop = { bus = "Beds", volume = 1, jitter = 0 },
	PlateauWindLoop = { bus = "Beds", volume = 0.6, jitter = 0 },
	-- the sky isles, the underworld, the cave and the mine (IDS), level with Noctis' bed at RMS 0.013
	HalcyonLoop = { bus = "Beds", volume = 0.2, jitter = 0 },
	EmberLoop = { bus = "Beds", volume = 0.12, jitter = 0 },
	CaveLoop = { bus = "Beds", volume = 0.18, jitter = 0 },
	MineLoop = { bus = "Beds", volume = 0.75, jitter = 0 },
	ForgeLoop = { bus = "Ambience", volume = 0.4, jitter = 0 },
	WindmillLoop = { bus = "Ambience", volume = 0.4, jitter = 0 },
	StreamLoop = { bus = "Ambience", volume = 0.4, jitter = 0 },
	CoastLoop = { bus = "Ambience", volume = 0.5, jitter = 0 },
	WaterfallLoop = { bus = "Ambience", volume = 0.18, jitter = 0 },
	WaystoneHum = { bus = "Ambience", volume = 0.25, jitter = 0 },
	NoctisWindLoop = { bus = "Beds", volume = 0.3, jitter = 0 },
	SnowWindLoop = { bus = "Beds", volume = 0.4, jitter = 0 },
	-- music (MUSIC): at most one track, cross-faded; the tavern is a place, so it is a loop on the Music bus
	-- day, night and forest volumes differ to even out the recordings (measured RMS 0.09, 0.06, 0.18): each lands near
	-- 0.013, about level with the beds heard together. Computed, not measured; the owner's ear decides.
	TavernLoop = { bus = "Music", volume = 0.15, jitter = 0 },
	MusicDay = { bus = "Music", volume = 0.15, jitter = 0 },
	MusicNight = { bus = "Music", volume = 0.22, jitter = 0 },
	MusicForest = { bus = "Music", volume = 0.075, jitter = 0 },
	MusicNoctis = { bus = "Music", volume = 0.35, jitter = 0 },
	MusicPinehollow = { bus = "Music", volume = 0.12, jitter = 0 },
	MusicAshford = { bus = "Music", volume = 0.14, jitter = 0 },
	MusicRiverbend = { bus = "Music", volume = 0.12, jitter = 0 },
	MusicMillbrook = { bus = "Music", volume = 0.12, jitter = 0 },
	MusicDraconic = { bus = "Music", volume = 0.12, jitter = 0 }, -- this one and the next: recording not measured
	MusicSolarian = { bus = "Music", volume = 0.12, jitter = 0 },
	FarHammer = { bus = "Ambience", volume = 0.3, jitter = 0.06 }, -- as quiet as the gulls; the forge's own is Anvil
	Gulls = { bus = "Ambience", volume = 0.3, jitter = 0.08 },
	LeafRustle = { bus = "Ambience", volume = 0.5, jitter = 0.1 },
	MusicEclipse = { bus = "Music", volume = 0.45, jitter = 0 },
	MusicBoss = { bus = "Music", volume = 0.5, jitter = 0 },
	-- distant one-shots (ONESHOTS)
	Raven = { bus = "Ambience", volume = 0.93, jitter = 0.06 },
	Owl = { bus = "Ambience", volume = 0.73, jitter = 0.05 },
	WindGust = { bus = "Ambience", volume = 0.37, jitter = 0.05 },
	StoneCreak = { bus = "Ambience", volume = 0.4, jitter = 0.06 }, -- RMS 0.085 (the old wood creak was 0.306 at 0.12)
	DistantHowl = { bus = "Ambience", volume = 0.15, jitter = 0.04 },
} :: { [string]: Cue }

-- Background music: track -> least seconds of ambience alone before it plays again; the rest is that to twice that.
-- 0 loops without a gap.
AudioMix.MUSIC = {
	MusicDay = 60,
	MusicNight = 60,
	MusicForest = 60,
	MusicNoctis = 60,
	MusicPinehollow = 60,
	MusicAshford = 60,
	MusicRiverbend = 60,
	MusicMillbrook = 60,
	MusicDraconic = 60,
	MusicSolarian = 60,
	MusicEclipse = 5,
	MusicBoss = 0,
} :: { [string]: number }
AudioMix.MUSIC_FADE = 4 -- seconds of a plain cross-fade
AudioMix.MUSIC_STEP_BACK = 0.6 -- share of its volume a track keeps in a storm or an eclipse, so the sky is heard

-- The volume share of `track` under this sky; the boss theme never steps back.
function AudioMix.musicStepBack(track: string, weather: any, eclipse: boolean): number
	local heavy = weather == "Storm" or eclipse
	return if heavy and track ~= "MusicBoss" then AudioMix.MUSIC_STEP_BACK else 1
end
AudioMix.BOSS_RANGE = 150 -- studs from the camera within which a living boss brings its theme
-- extra studs the capital or a boss keeps hold once inside, so walking along an edge does not restart tracks. A boss's
-- is this wide for a zoomed-out camera: its entrance starts with the player up to 130 studs away, and the camera then
-- goes back to as far as 128 studs (Roblox's zoom limit) behind them.
AudioMix.LEAVE_MARGIN = { capital = 60, boss = 120 }
function AudioMix.within(distance: number, range: number, margin: number, was: boolean): boolean
	return distance <= range + (if was then margin else 0)
end

-- True when the clock passed one of `marks` (ClockTime hours) since `last`. A jump of an hour or more (a realm's fixed
-- clock, the debug clock) is not a passing.
function AudioMix.clockPassed(last: number, now: number, marks: { number }): boolean
	local moved = (now - last) % 24
	if moved <= 0 or moved >= 1 then
		return false
	end
	for _, mark in marks do
		local ahead = (mark - last) % 24
		if ahead > 0 and ahead <= moved then
			return true
		end
	end
	return false
end

-- What the client knows about the moment, and the one track (a key of MUSIC) that fits it; nil is no background music.
export type MusicState = {
	boss: boolean,
	tavern: boolean,
	underground: boolean,
	eclipse: boolean,
	arriving: boolean, -- first arrival on the hill
	region: Region, -- AudioMix.REGIONS row of where the camera is
	capital: boolean,
	night: boolean,
}

function AudioMix.musicFor(state: MusicState): string?
	if state.boss then
		return "MusicBoss"
	end
	if state.tavern or state.underground then
		return nil
	end
	if state.eclipse then
		return "MusicEclipse"
	end
	if state.arriving then
		return "MusicDay"
	end
	if state.region.silent then
		return nil
	end
	if state.region.music then
		return state.region.music
	end
	if state.capital then
		return if state.night then "MusicNight" else "MusicDay"
	end
	return "MusicForest"
end

-- Which track sounds now and how fast it fades: a boss hushes the music first, and a special place lets its bed be
-- heard before its own music. Times are seconds.
AudioMix.BOSS = {
	fadeOut = 0.5, -- the music playing goes
	quiet = 0.9, -- silence before the boss theme with no entrance shot
	shotQuiet = 1.7, -- ...and at most this while the shot runs (the player's BossShot attribute)
	fadeIn = 0.5,
	endFade = 1, -- the boss theme goes after the fight
	after = 2, -- silence
	returnFade = 6, -- the region's track comes back
	duck = 0.35, -- share of the ambience left in the silence
}
AudioMix.CHANGE = {
	village = { out = 6, into = 6, delay = 0 },
	special = { out = 1, into = 4, delay = 10 }, -- the card plays over the bed alone
	other = { out = 4, into = 4, delay = 0 },
}
AudioMix.REVISIT = 20 -- seconds: a place left and entered again within these has no delay, a track carries on

export type Director = {
	phase: "explore" | "hush" | "fight" | "after",
	since: number,
	shot: boolean, -- an entrance shot was running at the last call
	region: string?, -- REGIONS key last stood in
	track: string?, -- the exploring track last asked for
	holdUntil: number,
	left: { [string]: number }, -- region -> when it was last left
	fadeIn: number,
	fadeOut: number,
}

function AudioMix.newDirector(): Director
	local fade = AudioMix.MUSIC_FADE
	return {
		phase = "explore",
		since = 0,
		shot = false,
		track = nil,
		holdUntil = 0,
		left = {},
		fadeIn = fade,
		fadeOut = fade,
	}
end

-- The track to sound at `now` (nil is none); `d.fadeIn` / `d.fadeOut` say how fast. `region` is the REGIONS key of the
-- place, `wanted` its track, `boss` an awake boss nearby, `shot` its entrance shot.
function AudioMix.direct(
	d: Director,
	now: number,
	region: string,
	wanted: string?,
	boss: boolean,
	shot: boolean
): string?
	local b = AudioMix.BOSS
	-- a shot that starts after its boss came near gets the whole silence too; only its start counts, so a BossShot that is
	-- never cleared cannot hush the fight again
	local shotStarts = shot and not d.shot
	d.shot = shot
	if boss and (shotStarts or d.phase == "explore" or d.phase == "after") then
		d.phase, d.since, d.fadeOut = "hush", now, b.fadeOut
	end
	if d.phase == "hush" then
		if not boss then
			d.phase, d.fadeIn = "explore", AudioMix.MUSIC_FADE
		elseif now - d.since >= b.fadeOut + (if shot then b.shotQuiet else b.quiet) then
			d.phase, d.fadeIn = "fight", b.fadeIn
		else
			return nil
		end
	end
	if d.phase == "fight" then
		if boss then
			return "MusicBoss"
		end
		d.phase, d.since, d.fadeOut = "after", now, b.endFade
	end
	if d.phase == "after" then
		if now - d.since < b.endFade + b.after then
			return nil
		end
		d.phase, d.region, d.track, d.holdUntil = "explore", region, wanted, 0
		d.fadeIn, d.fadeOut = b.returnFade, AudioMix.MUSIC_FADE
	end
	if region ~= d.region or wanted ~= d.track then
		-- only arriving somewhere holds the music back: a new track where one already stands (an eclipse, nightfall) fades
		local arrived = region ~= d.region
		local change = AudioMix.CHANGE[arrived and AudioMix.REGIONS[region].kind or "other"]
		if arrived then
			if d.region then
				d.left[d.region] = now
			end
			local leftAt = d.left[region]
			d.holdUntil = if leftAt and now - leftAt < AudioMix.REVISIT then 0 else now + change.delay
		end
		d.region, d.track, d.fadeIn, d.fadeOut = region, wanted, change.into, change.out
	end
	return if now >= d.holdUntil then wanted else nil
end

-- Beds and music by place (client Soundscape). Keys are WorldLayout zone ids, plus SkyIsle and the
-- WorldLayout.PLACES that sound unlike the land round them (AudioMix.heardAt); a zone with no row of its own takes its
-- kingdom's, else Wilds' (Sea past the play square). `beds`: 2D loops (keys of IDS) with `high` a muffle in
-- dB and `echo` a cave's reverb. `music` nil takes the capital / wild rules, `silent` is none. `shots`: its own distant
-- one-shots.
export type Layer = {
	sound: string,
	volume: number,
	speed: number?,
	high: number?,
	echo: boolean?,
	dayOnly: boolean?,
}
export type Region = { beds: { Layer }, music: string?, silent: boolean?, kind: string?, shots: { string }? }

local function layer(sound: string, volume: number, speed: number?, high: number?): Layer
	return { sound = sound, volume = volume, speed = speed, high = high }
end
local function day(sound: string, volume: number): Layer
	return { sound = sound, volume = volume, dayOnly = true }
end
local function echo(sound: string, volume: number, speed: number?, high: number?): Layer
	return { sound = sound, volume = volume, speed = speed, high = high, echo = true }
end

local VOLCANO = { layer("WindLoop", 0.25, 0.6, -12), layer("EmberLoop", 0.3) }
local CAVE = { echo("DripLoop", 0.12) } -- on top of the cave's own bed (Soundscape REALM_BEDS)
local ISLAND: Region = { beds = { layer("CoastLoop", 0.1) }, shots = { "Gulls" } }
local STRAND: Region = { beds = { layer("WindLoop", 0.18) }, shots = { "Gulls" } }
-- slower than Soundscape's own SnowWindLoop over the snow ground, so the two are not one sound twice
local SNOW: Region = { beds = { layer("SnowWindLoop", 0.2, 0.8) } }

AudioMix.REGIONS = {
	Wilds = { beds = { day("BirdsLoop", 0.2) } },
	Hub = { beds = { day("BirdsLoop", 0.2) } },
	Sea = ISLAND, -- open water past the play square
	DawnMeadow = { beds = { day("BirdsLoop", 0.6) }, music = "MusicForest" },
	RealmSolarian = { beds = { layer("FountainLoop", 0.2) }, music = "MusicSolarian" },
	RealmSylvana = { beds = { day("BirdsLoop", 0.65) }, music = "MusicForest" },
	RealmNoctis = { beds = { layer("NoctisWindLoop", 0.3) }, music = "MusicNoctis" },
	RealmDraconic = { beds = VOLCANO, music = "MusicDraconic" },

	Millbrook = { -- farmers: wind in the wheat, the windmill
		beds = { layer("WindLoop", 0.3, 1.25, -10), layer("WindmillLoop", 0.08), day("BirdsLoop", 0.25) },
		music = "MusicMillbrook",
		kind = "village",
	},
	Riverbend = { -- river beastfolk
		beds = { layer("StreamLoop", 0.2) },
		music = "MusicRiverbend",
		kind = "village",
		shots = { "Gulls" },
	},
	Pinehollow = { -- forest elves: birds and leaves
		beds = { day("BirdsLoop", 0.4), layer("WindLoop", 0.18, 1.35, -6) },
		music = "MusicPinehollow",
		kind = "village",
		shots = { "LeafRustle" },
	},
	Ashford = { -- dwarf smiths: the forge and a hammer far off
		beds = { layer("ForgeLoop", 0.1, 1, -6), layer("WindLoop", 0.15, 0.8) },
		music = "MusicAshford",
		kind = "village",
		shots = { "FarHammer" },
	},

	-- wild sites that are no open meadow; the others take Wilds' bed on purpose (the spec lists them)
	SunkenNave = { beds = { layer("WindLoop", 0.25, 0.8), echo("DripLoop", 0.06) } },
	AshenOssuary = { beds = { layer("WindLoop", 0.3, 0.7, -8) } },
	HollowrootGate = { beds = { day("BirdsLoop", 0.1), echo("CaveLoop", 0.1, 0.8, -8) } },
	MosswaterBridge = { beds = { layer("StreamLoop", 0.15), day("BirdsLoop", 0.2) } },

	Castle = { beds = { day("BirdsLoop", 0.2), layer("WindLoop", 0.15, 1.1) }, music = "MusicDay", kind = "special" },
	Solarian = { beds = { layer("FountainLoop", 0.2) }, music = "MusicSolarian", kind = "special" },
	Noctis = { beds = { layer("NoctisWindLoop", 0.35) }, music = "MusicNoctis", kind = "special" },
	Cinderhold = { beds = VOLCANO, music = "MusicDraconic", kind = "special" },
	WorldTree = {
		beds = { day("BirdsLoop", 0.5), layer("WindLoop", 0.2, 0.8) },
		music = "MusicForest",
		kind = "special",
	},
	HilltopShrine = {
		beds = { layer("WindLoop", 0.3, 1.15), layer("WaystoneHum", 0.12, 0.7) },
		music = "MusicForest",
		kind = "special",
	},
	TempleRuins = { beds = { day("BirdsLoop", 0.25), echo("DripLoop", 0.08) }, silent = true, kind = "special" },
	Catacombs = {
		beds = { echo("CaveLoop", 0.2, 0.8, -8), echo("DripLoop", 0.12, 1, -8) },
		silent = true,
		kind = "special",
	},
	CrystalMineGate = {
		beds = { echo("MineLoop", 0.25, 1, -6), layer("WindLoop", 0.15) },
		silent = true,
		kind = "special",
	},
	-- the choir pad is Soundscape's HalcyonLoop; this adds a thin high wind
	HalcyonIsles = { beds = { layer("SnowWindLoop", 0.12, 1.4) }, silent = true, kind = "special" },
	-- underground realms: a low drone and drips with echo (the Embermaw's lava is Soundscape's EmberLoop)
	Embermaw = { beds = { echo("CaveLoop", 0.25, 0.7, -8), echo("DripLoop", 0.15) }, silent = true, kind = "special" },
	StarlightAbyss = { beds = { echo("CaveLoop", 0.1, 0.5, -10) }, silent = true, kind = "special" },
	AmethystMine = {
		beds = { echo("CaveLoop", 0.2, 0.9, -6), echo("DripLoop", 0.1) },
		silent = true,
		kind = "special",
	},
	CrimsonMire = {
		beds = { echo("CaveLoop", 0.25, 0.65, -10), echo("DripLoop", 0.12, 0.85) },
		silent = true,
		kind = "special",
	},
	-- the delve halls: the same rumble at four pitches, so each hall is known by ear
	RootHollow = { beds = { echo("CaveLoop", 0.15, 0.85, -8), echo("DripLoop", 0.1) }, silent = true, kind = "special" },
	NoctisCrypt = {
		beds = { echo("CaveLoop", 0.15, 0.6, -10), echo("NoctisWindLoop", 0.12, 0.8, -8) },
		silent = true,
		kind = "special",
	},
	SunVault = { beds = { echo("CaveLoop", 0.12, 1.1, -6) }, silent = true, kind = "special" },
	DragonForge = {
		beds = { echo("CaveLoop", 0.2, 0.7, -8), echo("EmberLoop", 0.2) },
		silent = true,
		kind = "special",
	},
	-- the pool lies in the Castle's zone and the bank in the kingdom's: one sound for both (the fall itself is
	-- Soundscape's WaterfallLoop)
	GreatWaterfall = { beds = { layer("StreamLoop", 0.15) }, music = "MusicSolarian" },
	SnowCamp = SNOW,
	SnowHeights = SNOW,
	WyvernRoost = SNOW, -- a nest on the same white ridge
	HarbourReach = STRAND, -- a harbour the sea left: wind and gulls, no surf
	WhisperdeepCave = { beds = CAVE, silent = true },
	SableveinMine = { beds = CAVE, silent = true },

	MossmouthStrand = STRAND,
	LanternSands = STRAND,
	SylvanStrand = STRAND,
	StormwatchLight = { beds = { layer("WindLoop", 0.35, 1.2) }, shots = { "Gulls" } },
	Gullstone = ISLAND,
	QuillStacks = ISLAND,
	Driftwood = ISLAND,
	Inkwell = ISLAND,
	Farshore = ISLAND,
	Inkdeep = { beds = { layer("CoastLoop", 0.08, 0.7, -12), layer("CaveLoop", 0.1, 0.6) }, silent = true },
	SkyIsle = { beds = { layer("SnowWindLoop", 0.15, 1.3), day("BirdsLoop", 0.2) }, silent = true },
} :: { [string]: Region }

-- The floating islands off the east coast have no zone of their own.
local SKY_ISLE, SKY_ISLE_RADIUS = Vector3.new(3800, 980, -801), 300

-- The zone a camera hears: the place its name card would name if that has a row of its own in REGIONS, else the zone.
function AudioMix.heardAt(position: Vector3): WorldLayout.Zone?
	local place = ShotRules.placeAt(WorldLayout.ZONES, WorldLayout.PLACES, position)
	return if place and AudioMix.REGIONS[place.id] then place else ZoneDiscovery.zoneAt(WorldLayout.ZONES, position)
end

-- The REGIONS key for a camera position: the sky isle, the zone's own row, its kingdom's, the open
-- sea, else Wilds.
function AudioMix.regionKey(zoneId: string?, realm: string?, position: Vector3): string
	if (position - SKY_ISLE).Magnitude < SKY_ISLE_RADIUS then
		return "SkyIsle"
	end
	if zoneId and AudioMix.REGIONS[zoneId] then
		return zoneId
	end
	if realm and AudioMix.REGIONS[realm] then
		return realm
	end
	local out = math.max(math.abs(position.X), math.abs(position.Z)) > WorldLayout.PLAY_HALF
	return if zoneId == nil and out then "Sea" else "Wilds"
end

-- How much of a region is heard at height `y` outside every zone: the land up to the clouds, the surf and the gulls fully
-- to 200 studs and not at all from 600, where the zones of the islands end.
function AudioMix.heightShare(key: string, y: number): number
	return if key == "Sea" then math.clamp((600 - y) / 400, 0, 1) else CloudAtmosphereConfig.groundShare(y)
end

-- The region's own one-shots sound more often and nearer than the world's (ONESHOTS).
AudioMix.REGION_SHOTS = { minGap = 8, maxGap = 24, minDist = 30, maxDist = 110, volume = 0.6, range = 220 }

-- A waterfall and the sea have one source each that follows the camera (client Soundscape): silent past `range` studs,
-- the sea's `inset` studs past the play square.
AudioMix.SHORE = { range = 220, inset = 60 }

-- The point of the square of half-width `edge` nearest to (x, z): the coast runs all round the map.
function AudioMix.coastPoint(x: number, z: number, edge: number): (number, number)
	local cx, cz = math.clamp(x, -edge, edge), math.clamp(z, -edge, edge)
	if edge - math.abs(cx) < edge - math.abs(cz) then
		cx = if cx < 0 then -edge else edge
	else
		cz = if cz < 0 then -edge else edge
	end
	return cx, cz
end

-- Big moments (waystone ascent, chronicle bell): ambience dips to `level` (0.5 is about -6 dB) over `attack` seconds, then
-- comes back over `release` seconds.
AudioMix.DUCK = { level = 0.5, attack = 0.3, release = 1.5 }

-- The wind bed plays outdoors everywhere, scaled down by `townScale` inside these zones (WorldLayout.ZONES ids).
AudioMix.WIND = {
	townScale = 0.4,
	-- the waterfall's box starts inside the Castle zone: the same wind on both sides of the water gate
	townZones = {
		Hub = true,
		Castle = true,
		GreatWaterfall = true,
		Millbrook = true,
		Riverbend = true,
		Pinehollow = true,
		Ashford = true,
	},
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

-- A name from `pool`, never one of the last `noRepeat` picks. `recent` is the caller's history, newest first.
function AudioMix.pick(pool: { string }, recent: { string }): string
	local choices = {}
	for _, name in pool do
		if not table.find(recent, name) then
			table.insert(choices, name)
		end
	end
	if #choices == 0 then
		choices = pool -- a pool this small repeats; math.random(0) is an error
	end
	local name = choices[math.random(#choices)]
	table.insert(recent, 1, name)
	recent[AudioMix.ONESHOTS.noRepeat + 1] = nil
	return name
end

-- One-shots playing at once: `max`, or `touch` on a phone or tablet. `fallback` seconds is when Debris destroys a one-shot
-- that never fired Ended; it is longer than the longest tail (a bell rings 12 s).
AudioMix.VOICES = { max = 24, touch = 16, fallback = 15 }

-- Sounds a player hears in the first minute and often: loaded at start so the first play is not silent.
AudioMix.PRELOAD = { "UiClick", "PageTurn", "Hit", "Whoosh", "Splash", "Anvil", "QuestChime", "Bell" }

-- A new one-shot on `bus` when `buses` (oldest first) are running and `max` is the cap. Returns (start, evictIndex):
-- not full -> start; full -> an Ambience sound is not started, anything else stops the oldest Ambience one-shot, else the oldest.
function AudioMix.voiceAction(buses: { string }, bus: string, max: number): (boolean, number?)
	if #buses < max then
		return true, nil
	end
	if bus == "Ambience" then
		return false, nil
	end
	return true, table.find(buses, "Ambience") or 1
end

-- Reverb and muffling of everything 3D, by place. wet = reverb level in dB (-80 is none), decay = seconds, low/mid/high =
-- equalizer gains in dB (0 is flat). Open is the neutral preset: the effects are bypassed.
export type Space = { wet: number, decay: number, low: number, mid: number, high: number }
AudioMix.SPACES = {
	Open = { wet = -80, decay = 1, low = 0, mid = 0, high = 0 },
	Plaza = { wet = -30, decay = 1.6, low = 0, mid = 0, high = 0 },
	Cave = { wet = -12, decay = 3.5, low = 2, mid = 0, high = -2 },
	Water = { wet = -26, decay = 1.2, low = 0, mid = -6, high = -30 },
} :: { [string]: Space }
AudioMix.SPACE_BLEND = 1 -- seconds to move between two spaces

-- The space for the camera: water wins over cave, cave over plaza.
function AudioMix.spaceName(underwater: boolean, cave: boolean, plaza: boolean): string
	return if underwater then "Water" elseif cave then "Cave" elseif plaza then "Plaza" else "Open"
end

-- The new recordings are not as loud as the ones they replaced: old level / new level (RMS, computed, not heard).
-- CUES above already hold the matched volume; this is only for a volume a caller passes to Sounds.play.
AudioMix.GAIN = {
	StarImpact = 0.64,
	LanternLight = 0.38,
	Rumble = 12,
	Boing = 2.7,
	Splash = 1.57,
	WindLoop = 1.6,
	Thunder = 4.3,
	Hit = 3.5,
	Raven = 2.3,
	Owl = 1.8,
	WindGust = 0.93,
} :: { [string]: number }

-- The volume Sounds.play uses before the bus: a caller's own number is corrected by GAIN, the cue's is already matched.
function AudioMix.playVolume(name: string, volume: number?): number
	if volume then
		return math.min(3, volume * (AudioMix.GAIN[name] or 1)) -- 3 is AudioPlayer.Volume's ceiling
	end
	local cue = AudioMix.CUES[name]
	return if cue then cue.volume else 1
end

return AudioMix
