--!strict
-- Headless spec for the boss phase data and rules (`lune run test`).
local BossPhases = require(script.Parent.BossPhases)
local Bosses = require(script.Parent.Bosses)

return function()
	for id, list in BossPhases.LIST do
		assert(#list >= 2, `{id}: the last phase is one of its own, not the first turn of the fight`)
		assert(id == "StoneGolem" or Bosses.MINI[id] ~= nil, `{id} is a boss`)
		local last = 1
		for i, cue in list do
			assert(cue.at > 0 and cue.at < last, `{id} phase {i + 1}: thresholds fall from 1 toward 0`)
			last = cue.at
			assert(cue.frame >= 0 and cue.frame <= 3, `{id}: framing at most 3 s`)
			assert(cue.tintStrength >= 0 and cue.tintStrength <= 0.6, `{id}: the tint never hides the fight`)
			assert(#cue.stinger > 0 and #cue.vfx > 0, `{id}: stinger and vfx named`)
		end
	end
	for id in Bosses.MINI do
		assert(BossPhases.LIST[id] ~= nil, `{id} has its phase data`)
	end

	assert(BossPhases.phaseAt("StoneGolem", 1) == 1, "full health: phase 1")
	assert(BossPhases.phaseAt("StoneGolem", 0.5) == 2, "at the threshold: phase 2")
	assert(BossPhases.phaseAt("StoneGolem", 0.3) == 2, "below it: still phase 2")
	assert(BossPhases.phaseAt("StoneGolem", 0.1) == 3, "nearly down: the last phase")
	assert(BossPhases.phaseAt("Nobody", 0.1) == 1, "unknown boss: phase 1")
	assert(BossPhases.cue("StoneGolem", 1) == nil, "phase 1 has no cue")
	assert(BossPhases.cue("StoneGolem", 2) ~= nil, "phase 2 has one")
	assert(BossPhases.cue("StoneGolem", 4) == nil, "nothing comes after the last phase")

	local t = BossPhases.TELEGRAPH
	assert(t.minDelay > 0 and t.maxDelay > t.minDelay and t.minRadius > 0 and t.maxRadius > t.minRadius, "limits")
	local r, d = BossPhases.clampTelegraph(1000, 99)
	assert(r == t.maxRadius and d == t.maxDelay, "too big: clamped")
	r, d = BossPhases.clampTelegraph(0 / 0, 1)
	assert(r == nil and d == nil, "NaN refused")
	r, d = BossPhases.clampTelegraph(math.huge, 1)
	assert(r == nil and d == nil, "inf refused")
	assert(BossPhases.PRESENT_RANGE > 0 and BossPhases.FRAME_PUSH > 0 and BossPhases.FRAME_PUSH < 10, "camera sane")
end
