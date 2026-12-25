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
	for _, name in AudioMix.PRELOAD do
		assert(AudioMix.IDS[name] ~= nil, `preload {name} has an id entry`)
	end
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
