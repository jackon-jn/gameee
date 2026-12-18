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
end
