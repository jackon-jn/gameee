--!strict
-- Headless spec for AudioMix (`lune run test`).
local AudioMix = require(script.Parent.AudioMix)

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
	local function music(over: { [string]: boolean }): string?
		local state: any = {
			boss = false,
			tavern = false,
			underground = false,
			eclipse = false,
			arriving = false,
			noctis = false,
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
	assert(music({ noctis = true }) == "MusicNoctis", "Noctis")
	assert(music({ eclipse = true, capital = true }) == "MusicEclipse", "eclipse over region")
	assert(music({ boss = true, eclipse = true, tavern = true }) == "MusicBoss", "boss over everything")
	assert(music({ tavern = true, capital = true }) == nil, "the tavern band is the music")
	assert(music({ underground = true }) == nil, "caves have their own beds")
	assert(AudioMix.MUSIC_FADE > 0 and AudioMix.BOSS_RANGE > 0, "fade and boss range")
	assert(not AudioMix.within(580, 550, 60, false), "outside stays outside")
	assert(AudioMix.within(580, 550, 60, true), "a step over the edge does not leave")
	assert(not AudioMix.within(620, 550, 60, true), "past the margin leaves")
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
end
