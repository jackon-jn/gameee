--!strict
-- Headless spec for AudioMix (`lune run test`).
local AudioMix = require(script.Parent.AudioMix)
local Kingdoms = require(script.Parent.Kingdoms)
local OpenWorld = require(script.Parent.OpenWorld)
local ShotRules = require(script.Parent.ShotRules)
local WorldLayout = require(script.Parent.WorldLayout)

return function()
	for name, gain in AudioMix.BUSES do
		assert(gain >= 0 and gain <= 1, `bus {name} gain in 0..1`)
	end
	assert(AudioMix.BUSES.Master ~= nil, "Master bus exists")
	for name, cue in AudioMix.CUES do
		assert(AudioMix.BUSES[cue.bus] ~= nil, `cue {name} bus exists`)
		assert(cue.jitter >= 0 and cue.jitter <= 0.15, `cue {name} jitter in 0..0.15`)
		assert(cue.volume > 0 and cue.volume <= 3, `cue {name} volume in 0..3`)
	end
	local d = AudioMix.DUCK
	assert(d.level > 0 and d.level < 1, "duck level dips but never silences")
	assert(d.attack > 0 and d.release > 0, "duck times positive")
	local o = AudioMix.ONESHOTS
	assert(o.minGap > 0 and o.minGap <= o.maxGap, "one-shot gaps ordered")
	assert(o.minDist > 0 and o.minDist <= o.maxDist, "one-shot distances ordered")
	assert(o.volume > 0 and o.volume <= 1, "one-shot volume")
	assert(o.range > o.maxDist, "one-shots stay audible out to maxDist")
	for _, pool in { o.day, o.night } do
		assert(o.noRepeat >= 0 and o.noRepeat < #pool, "noRepeat is below the pool size")
		for _, name in pool do
			assert(AudioMix.CUES[name] ~= nil, `one-shot {name} has a cue`)
		end
	end
	local recent: { string } = {}
	for _ = 1, 4 do
		assert(AudioMix.pick({ "Gulls" }, recent) == "Gulls", "a pool of one keeps sounding")
	end
	for _ = 1, 20 do
		local last, before = recent[1], recent[2]
		local name = AudioMix.pick(o.day, recent)
		assert(name ~= last and name ~= before, "never one of the last two while the pool has others")
	end
	assert(AudioMix.WIND.townScale >= 0 and AudioMix.WIND.townScale <= 1, "wind town scale")
	for name in AudioMix.CUES do
		assert(AudioMix.IDS[name] ~= nil, `cue {name} has an id entry`)
	end
	for name, id in AudioMix.IDS do
		assert(id == "" or string.match(id, "^rbxassetid://%d+$") ~= nil, `id {name} is empty or an asset id`)
	end
	-- two names on one recording sound the same; no pair is meant to share one today
	local owner: { [string]: string } = {}
	for name, id in AudioMix.IDS do
		if id ~= "" then
			assert(owner[id] == nil, `{name} and {owner[id]} share {id}`)
			owner[id] = name
		end
	end
	for _, name in AudioMix.PRELOAD do
		assert(AudioMix.IDS[name] ~= nil, `preload {name} has an id entry`)
	end
	for name, gain in AudioMix.GAIN do
		assert(AudioMix.IDS[name] ~= nil and AudioMix.CUES[name] ~= nil and gain > 0, `gain {name}`)
		assert(AudioMix.playVolume(name) == AudioMix.CUES[name].volume, `{name}: the matched cue is not gained twice`)
	end
	assert(AudioMix.playVolume("Hit", 0.4) == 0.4 * AudioMix.GAIN.Hit, "a caller's volume is corrected")
	assert(AudioMix.playVolume("Hit", 1) == 3, "capped at AudioPlayer's ceiling")
	assert(AudioMix.playVolume("Anvil", 0.5) == 0.5, "no gain, no change")
	assert(AudioMix.BUSES.Music ~= nil, "Music bus exists")
	local v = AudioMix.VOICES
	assert(v.touch > 0 and v.touch <= v.max, "touch cap is not above the cap")
	assert(v.fallback > 12, "fallback outlasts a 12 s tail")
	local start, evict = AudioMix.voiceAction({ "Sfx" }, "Sfx", 2)
	assert(start and evict == nil, "not full: start, evict nothing")
	start, evict = AudioMix.voiceAction({ "Sfx", "Ambience" }, "Ambience", 2)
	assert(not start and evict == nil, "full: an Ambience sound is not started")
	start, evict = AudioMix.voiceAction({ "Sfx", "Ambience", "Ambience" }, "Ui", 3)
	assert(start and evict == 2, "full: the oldest Ambience one-shot goes")
	start, evict = AudioMix.voiceAction({ "Sfx", "Ui" }, "Sfx", 2)
	assert(start and evict == 1, "full without Ambience: the oldest goes")
	for name, gap in AudioMix.MUSIC do
		assert(gap >= 0, `music {name} gap`)
		assert(AudioMix.CUES[name].bus == "Music", `music {name} is on the Music bus`)
	end
	local function music(over: { [string]: any }): string?
		local state: any = {
			boss = false,
			tavern = false,
			underground = false,
			eclipse = false,
			arriving = false,
			region = AudioMix.REGIONS.Wilds,
			capital = false,
			night = false,
		}
		for key, value in over do
			state[key] = value
		end
		return AudioMix.musicFor(state)
	end
	assert(music({}) == "MusicForest", "the wild")
	assert(music({ night = true }) == "MusicForest", "the wild has one theme")
	assert(music({ capital = true }) == "MusicDay", "capital by day")
	assert(music({ capital = true, night = true }) == "MusicNight", "capital by night")
	assert(music({ arriving = true, night = true }) == "MusicDay", "first arrival hears the day theme")
	assert(music({ region = AudioMix.REGIONS.Noctis }) == "MusicNoctis", "Noctis")
	assert(music({ region = AudioMix.REGIONS.Millbrook }) == "MusicMillbrook", "a village has its own theme")
	assert(music({ region = AudioMix.REGIONS.Catacombs }) == nil, "a silent place")
	assert(music({ eclipse = true, capital = true }) == "MusicEclipse", "eclipse over region")
	assert(music({ boss = true, eclipse = true, tavern = true }) == "MusicBoss", "boss over everything")
	assert(music({ tavern = true, capital = true }) == nil, "the tavern band is the music")
	assert(music({ underground = true }) == nil, "caves have their own beds")
	assert(AudioMix.MUSIC_FADE > 0 and AudioMix.BOSS_RANGE > 0, "fade and boss range")
	assert(not AudioMix.within(580, 550, 60, false), "outside stays outside")
	assert(AudioMix.within(580, 550, 60, true), "a step over the edge does not leave")
	assert(not AudioMix.within(620, 550, 60, true), "past the margin leaves")
	-- an entrance starts with the player at most 130 studs off, and the camera zooms out up to 128 behind them
	assert(
		AudioMix.within(130 + 128, AudioMix.BOSS_RANGE, AudioMix.LEAVE_MARGIN.boss, true),
		"the theme started by an entrance shot plays on when the camera comes back"
	)
	assert(AudioMix.clockPassed(11.99, 12.02, { 12, 0 }), "noon")
	assert(AudioMix.clockPassed(23.99, 0.01, { 12, 0 }), "midnight wraps")
	assert(not AudioMix.clockPassed(12.02, 12.05, { 12, 0 }), "once a passing")
	assert(not AudioMix.clockPassed(10, 16.9, { 12, 0 }), "a jumped clock rings nothing")
	assert(AudioMix.musicStepBack("MusicForest", "Storm", false) < 1, "exploring music steps back in a storm")
	assert(AudioMix.musicStepBack("MusicEclipse", nil, true) < 1, "and in an eclipse")
	assert(AudioMix.musicStepBack("MusicBoss", "Storm", true) == 1, "the boss theme does not")
	assert(AudioMix.musicStepBack("MusicDay", "Rain", false) == 1, "rain alone changes nothing")
	assert(AudioMix.SPACES.Open.wet <= -70, "Open has no audible reverb")
	for _, name in { "Open", "Plaza", "Cave", "Water" } do
		assert(AudioMix.SPACES[name] ~= nil, "space exists")
	end
	assert(AudioMix.SPACE_BLEND > 0, "blend time positive")
	assert(AudioMix.spaceName(true, true, true) == "Water", "water wins")
	assert(AudioMix.spaceName(false, true, true) == "Cave", "cave over plaza")
	assert(AudioMix.spaceName(false, false, true) == "Plaza", "plaza")
	assert(AudioMix.spaceName(false, false, false) == "Open", "open by default")

	-- every zone has a bed of its own, its kingdom's, or is open meadow on purpose; every village and kingdom has a track
	local meadow = {
		Wilds = true,
		MistfallHollow = true,
		WellHouse = true,
		Sunwatch = true,
		FrontierWatch = true,
		LanternCaps = true,
		BarrowCamp = true,
		PilgrimsRest = true,
	}
	for _, zone in WorldLayout.ZONES do
		local centre = (zone.min + zone.max) / 2
		local at = Vector3.new(centre.X, 50, centre.Z)
		local key = AudioMix.regionKey(zone.id, Kingdoms.realmAt(WorldLayout.ZONES, at), at)
		assert((key == "Wilds") == (meadow[zone.id] == true), `zone {zone.id} sounds like {key}`)
		assert(#AudioMix.REGIONS[key].beds > 0, `zone {zone.id} has a bed`)
	end
	local function keyAt(at: Vector3): string
		local heard = AudioMix.heardAt(at)
		return AudioMix.regionKey(heard and heard.id, Kingdoms.realmAt(WorldLayout.ZONES, at), at)
	end
	local function named(at: Vector3): string?
		local place = ShotRules.placeAt(WorldLayout.ZONES, WorldLayout.PLACES, at)
		return place and place.id
	end
	-- the same for the places with only a card: these sound like open country on purpose (the plateau has its wind by
	-- position); the delve halls have beds of their own, not the meadow over them
	local open = {
		TwinEnclave = true,
		MirrorTarn = true,
		LotusShore = true,
		GreatRibs = true,
		ChainedCrystal = true,
		MossHead = true,
		MistfallRavine = true,
		SunderGorge = true,
		Hollowmere = true,
		GoldenVale = true,
		SunscarPlateau = true,
	}
	for _, place in WorldLayout.PLACES do
		local at = (place.min + place.max) / 2
		if named(at) ~= place.id then
			at = place.min:Lerp(place.max, 0.2) -- a zone stands in its middle
		end
		assert(named(at) == place.id, `{place.id} has ground of its own`)
		local key = keyAt(at)
		assert((key == "Wilds") == (open[place.id] == true), `place {place.id} sounds like {key}`)
		if OpenWorld.DELVES[place.id] then
			assert(key == place.id and AudioMix.REGIONS[key].silent, `the hall {place.id} sounds like {key}`)
		end
	end
	assert(keyAt(Vector3.new(3800, 990, -801)) == "SkyIsle", "the card over the sky isle keeps its bed")
	local pool = WorldLayout.FALLS[1].heard :: Vector2
	assert(keyAt(Vector3.new(pool.X, 20, pool.Y)) == "GreatWaterfall", "the pool under the water gate")
	assert(keyAt(Vector3.new(1981, 30, -2570)) == "GreatWaterfall", "and the bank to see it from: one bed, one music")
	assert(keyAt(Vector3.new(0, 400, -3006)) == "SunkenNave", "a zone in the snow keeps its own bed")
	assert(AudioMix.regionKey("NewZone", "RealmSylvana", Vector3.zero) == "RealmSylvana", "unknown: the kingdom's")
	assert(AudioMix.regionKey("NewZone", nil, Vector3.zero) == "Wilds", "unknown in the wild")
	assert(AudioMix.regionKey(nil, nil, Vector3.new(3800, 990, -801)) == "SkyIsle", "the sky isle")
	assert(AudioMix.regionKey(nil, nil, Vector3.new(-7000, 200, -7000)) == "Sea", "no land birds on open water")
	assert(AudioMix.regionKey(nil, nil, Vector3.new(0, 3000, 0)) == "Wilds", "high over the land")
	local themes: { [string]: boolean } = {}
	for _, id in { "Millbrook", "Riverbend", "Pinehollow", "Ashford" } do
		local region = AudioMix.REGIONS[id]
		assert(region.kind == "village", `{id} is a village`)
		local theme = assert(region.music, `{id} has a track`)
		assert(not themes[theme], `{id} shares a track`)
		themes[theme] = true
	end
	for id in Kingdoms.BY_ID do
		assert(AudioMix.REGIONS[id].music, `kingdom {id} has a track`)
	end
	for _, id in { "RealmDraconic", "RealmSolarian" } do
		local theme = AudioMix.REGIONS[id].music
		assert(theme ~= "MusicDay" and theme ~= "MusicNight", `{id} does not borrow the capital's track`)
	end
	for key, region in AudioMix.REGIONS do
		if region.music then
			assert(AudioMix.MUSIC[region.music] ~= nil, `{key} music is a track`)
		end
		for _, layer in region.beds do
			assert(AudioMix.IDS[layer.sound], `{key} bed {layer.sound} has an id`)
			assert(layer.volume > 0 and layer.volume <= 1, `{key} bed volume`)
		end
		for _, name in region.shots or ({} :: { string }) do
			assert(AudioMix.CUES[name], `{key} one-shot {name} has a cue`)
		end
	end
	for name in AudioMix.MUSIC do
		assert(AudioMix.CUES[name].bus == "Music", `{name} is on the Music bus`)
	end

	-- every id has its row in the credits (the headless runner can read the file; Studio skips this)
	local readFile = (getfenv() :: any).readFile
	if readFile then
		local credits = readFile("docs/CREDITS.md")
		for name, id in AudioMix.IDS do
			local number = string.match(id, "%d+")
			assert(not number or string.find(credits, `| {number} |`, 1, true), `{name} {id} has no CREDITS row`)
		end
	end

	-- the boss: silence, its theme, silence, the region's theme again
	local dir = AudioMix.newDirector()
	local function step(now: number, boss: boolean, shot: boolean): string?
		return AudioMix.direct(dir, now, "Wilds", "MusicForest", boss, shot)
	end
	assert(step(0, false, false) == "MusicForest", "exploring")
	assert(step(10, true, false) == nil and dir.phase == "hush" and dir.fadeOut == 0.5, "silence first")
	assert(AudioMix.BOSS.quiet >= 0.8 and AudioMix.BOSS.quiet <= 1.2, "the silence is heard, and not taken for a fault")
	assert(step(11.3, true, false) == nil, "0.5 s fade and 0.9 s quiet")
	assert(step(11.5, true, false) == "MusicBoss" and dir.fadeIn == 0.5, "then the theme")
	assert(step(20, false, false) == nil and (dir.phase :: string) == "after", "fight over")
	assert(step(22.9, false, false) == nil, "quiet after")
	assert(step(23, false, false) == "MusicForest" and dir.fadeIn == 6, "the region returns")
	assert(step(30, true, true) == nil, "a shot")
	assert(step(31.5, true, true) == nil, "quiet while it runs")
	assert(step(32.3, true, true) == "MusicBoss", "at most 1.7 s")
	dir = AudioMix.newDirector()
	step(0, true, true)
	assert(step(1.5, true, false) == "MusicBoss", "the shot ended")
	dir = AudioMix.newDirector()
	step(0, true, false)
	assert(step(0.3, false, false) == "MusicForest", "left before the theme began")

	-- an entrance shot that starts later brings the silence back, once: a stuck attribute never does it again
	dir = AudioMix.newDirector()
	step(0, true, false)
	assert(step(1.5, true, false) == "MusicBoss", "the theme began before the shot")
	assert(step(20, true, true) == nil and dir.phase == "hush" and dir.fadeOut == 0.5, "the shot starts in the fight")
	assert(dir.since == 20, "its silence counts from there")
	assert(step(22.1, true, true) == nil, "quiet while it runs")
	assert(step(22.3, true, true) == "MusicBoss" and dir.fadeIn == 0.5, "then the theme again")
	for now = 23, 60 do
		assert(step(now, true, true) == "MusicBoss", "a stuck attribute changes nothing")
	end
	assert(step(61, true, false) == "MusicBoss", "nor does its end")
	assert(step(70, true, true) == nil, "a second shot (a mini-boss rises)")
	dir = AudioMix.newDirector()
	step(0, true, false)
	assert(step(1.2, true, true) == nil, "the shot starts in the first silence")
	assert(step(3.3, true, true) == nil, "which begins again, so the theme does not cut into the shot")
	assert(step(3.5, true, true) == "MusicBoss", "then the theme")

	-- places: a special one waits for its card, a village does not, a border stepped back over waits for nothing
	dir = AudioMix.newDirector()
	local function go(now: number, region: string, track: string?): string?
		return AudioMix.direct(dir, now, region, track, false, false)
	end
	assert(go(0, "Wilds", "MusicForest") == "MusicForest", "the wild")
	assert(go(1, "Millbrook", "MusicMillbrook") == "MusicMillbrook", "village")
	assert(dir.fadeIn == 6 and dir.fadeOut == 6, "a village's slow cross-fade")
	assert(go(50, "Castle", "MusicDay") == nil and dir.fadeOut == 1, "the bed alone")
	assert(go(59.9, "Castle", "MusicDay") == nil, "still the card")
	assert(go(60, "Castle", "MusicDay") == "MusicDay", "its music")
	assert(go(65, "Millbrook", "MusicMillbrook") == "MusicMillbrook", "back to the village")
	assert(go(70, "Castle", "MusicDay") == "MusicDay", "back within 20 s: no wait")
	-- the capital's track plays on into the castle, so only the place says that somebody arrived
	assert(go(80, "Hub", "MusicDay") == "MusicDay", "out into the capital")
	assert(go(200, "Castle", "MusicDay") == nil and dir.fadeOut == 1, "the same track goes quiet for a special place")
	assert(go(210, "Castle", "MusicDay") == "MusicDay", "and comes back")
	-- a new track where one already stands is no arrival
	assert(go(300, "Castle", "MusicEclipse") == "MusicEclipse" and dir.fadeOut == 4, "an eclipse begins")
	assert(go(400, "Castle", "MusicDay") == "MusicDay" and dir.fadeOut == 4, "and ends")

	-- outside every zone the land is heard up to the clouds, the sea only from low over it
	assert(AudioMix.heightShare("Sea", 0) == 1, "surf on the water")
	assert(AudioMix.heightShare("Sea", 400) == 0.5, "fainter on the way up")
	assert(AudioMix.heightShare("Sea", 1000) == 0 and AudioMix.heightShare("Sea", 4500) == 0, "none high above")
	assert(AudioMix.heightShare("Wilds", 1000) == 1, "the land")
	assert(AudioMix.heightShare("Wilds", 5500) == 0, "nothing over the clouds")

	-- the coast is the nearest edge, from inside or outside
	local x, z = AudioMix.coastPoint(3000, 100, 3760)
	assert(x == 3760 and z == 100, "east")
	x, z = AudioMix.coastPoint(-10, -4000, 3760)
	assert(x == -10 and z == -3760, "north, from the sea")
end
