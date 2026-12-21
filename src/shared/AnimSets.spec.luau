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
	assert(AnimSets.idFor(nil, "run") == run, "no set uses Default")
	assert(AnimSets.idFor("NoSuchClass", "run") == run, "unknown set falls back to Default")
	assert(AnimSets.idFor("Default", "sit") == nil, "slot not listed keeps Roblox's default")
	assert(AnimSets.playRate(run, AnimSets.CLIP_SPEED[run]) == 1, "rate 1 at the clip's own speed")
	assert(AnimSets.playRate(run, 0) == 0 and AnimSets.playRate(run, -5) == 0, "standing still or bad speed: rate 0")
	-- Run pose: smooth (small change per step), no pauses (each swing turns around only twice per cycle), loops, and
	-- the right side is the left side half a cycle later.
	local STEPS = 240
	local prev = AnimSets.runPose(0)
	local turns: { [string]: number } = {}
	local lastDir: { [string]: number } = {}
	local lo: { [string]: number } = {}
	local hi: { [string]: number } = {}
	for i = 1, STEPS do
		local phase = i / STEPS
		local pose = AnimSets.runPose(phase)
		local half = AnimSets.runPose(phase + 0.5)
		for name, a in pose do
			local d = a.x - prev[name].x
			assert(math.abs(d) < 3, `{name} jumps {d} degrees in one step`)
			local dir = if d > 1e-6 then 1 elseif d < -1e-6 then -1 else 0
			if dir ~= 0 and lastDir[name] and dir ~= lastDir[name] then
				turns[name] = (turns[name] or 0) + 1
			end
			lastDir[name] = if dir ~= 0 then dir else lastDir[name]
			lo[name] = math.min(lo[name] or math.huge, a.x)
			hi[name] = math.max(hi[name] or -math.huge, a.x)
			local mirror = name:gsub("^Left", "R_"):gsub("^Right", "Left"):gsub("^R_", "Right")
			assert(math.abs(half[mirror].x - a.x) < 1e-6, `{name} matches {mirror} half a cycle later`)
		end
		prev = pose
	end
	for _, name in { "LeftHip", "LeftKnee", "LeftShoulder", "LeftElbow", "LeftAnkle" } do
		assert((turns[name] or 0) <= 2, `{name} turns around {turns[name]} times per cycle (stall)`)
	end
	local a0 = AnimSets.runPose(0)
	local a1 = AnimSets.runPose(1)
	assert(math.abs(a0.LeftKnee.x - a1.LeftKnee.x) < 1e-6, "cycle loops")
	assert(lo.LeftShoulder < -55 and hi.LeftShoulder > 20, "arm swings well forward and behind the body")
	assert(lo.LeftElbow > 70 and hi.LeftElbow < 100, "elbow stays bent near 90")
	assert(lo.LeftHip < -30 and hi.LeftHip > 40, "long stride")
	assert(lo.LeftKnee < -100, "rear heel kicks up")
	local fwdPose = AnimSets.runPose(0.25)
	assert(fwdPose.LeftHip.x > 40 and fwdPose.LeftShoulder.x < -55, "left leg forward with the left arm back")
	assert(fwdPose.RightShoulder.x > 20, "and the right arm forward")
	assert(AnimSets.playRate(1, 16) == nil, "unknown clip: leave Animate's rate")
end
