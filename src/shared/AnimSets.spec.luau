--!strict
-- Checks the animation set table, the slot lookup with its Default fallback, and the speed-matched playback rate.
local AnimSets = require(script.Parent.AnimSets)

local SLOTS =
	{ run = true, walk = true, idle = true, jump = true, fall = true, climb = true, swim = true, swimidle = true }

return function()
	assert(AnimSets.SETS[AnimSets.DEFAULT], "Default set exists")
	for name, set in AnimSets.SETS do
		for slot, id in set do
			assert(SLOTS[slot], `{name}: unknown Animate slot {slot}`)
			assert(id > 0 and id % 1 == 0, `{name}.{slot}: id is a positive integer`)
		end
	end
	for id, speed in AnimSets.CLIP_SPEED do
		assert(speed > 0, `clip {id}: speed is positive`)
	end
	local run = AnimSets.SETS.Default.run
	assert(AnimSets.CLIP_SPEED[run], "Default run has a clip speed")
	for id, yaw in AnimSets.ROOT_YAW do
		assert(AnimSets.CLIP_SPEED[id] and math.abs(yaw) < 45, `ROOT_YAW {id} is a known clip, under 45 degrees`)
	end
	assert(AnimSets.idFor(nil, "run") == run, "no set uses Default")
	assert(AnimSets.idFor("NoSuchClass", "run") == run, "unknown set falls back to Default")
	assert(AnimSets.idFor("Default", "sit") == nil, "slot not listed keeps Roblox's default")
	assert(AnimSets.playRate(run, AnimSets.CLIP_SPEED[run]) == 1, "rate 1 at the clip's own speed")
	assert(AnimSets.playRate(run, 0) == 0 and AnimSets.playRate(run, -5) == 0, "standing still or bad speed: rate 0")
	local fwd, fwdElbow = AnimSets.runArm(35)
	local back, backElbow = AnimSets.runArm(-11.5)
	assert(fwd > 20 and back < -55, "arm swings well forward with the opposite knee and behind the body")
	assert(fwdElbow > backElbow and backElbow > 60 and fwdElbow < 100, "elbow stays bent, opens going back")
	local hipBack = AnimSets.runLeg(-7, -17)
	local hipFwd, knee = AnimSets.runLeg(34, -88)
	assert(hipBack < -25 and hipFwd > 45, "long stride: thigh well behind and well in front")
	assert(knee < -100, "rear heel kicks up")
	assert(AnimSets.playRate(1, 16) == nil, "unknown clip: leave Animate's rate")
end
