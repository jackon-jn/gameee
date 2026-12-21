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
	assert(
		AnimSets.SETS.Default.jump == AnimSets.ROBLOX_IDLE and AnimSets.SETS.Default.fall == AnimSets.ROBLOX_IDLE,
		"code poses the jump over the idle clip"
	)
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
	-- Jump: the air pose changes smoothly with vertical speed, never reverses (no stop at the top), left = right.
	local prevAir = AnimSets.airPose(60)
	local airDir: { [string]: number } = {}
	local airTurns: { [string]: number } = {}
	for vy = 59, -120, -1 do
		local pose = AnimSets.airPose(vy)
		for name, a in pose do
			local d = a.x - prevAir[name].x
			assert(math.abs(d) < 3, `air {name} jumps {d} degrees per 1 stud/s`)
			local dir = if d > 1e-6 then 1 elseif d < -1e-6 then -1 else 0
			if dir ~= 0 and airDir[name] and dir ~= airDir[name] then
				airTurns[name] = (airTurns[name] or 0) + 1
			end
			airDir[name] = if dir ~= 0 then dir else airDir[name]
		end
		assert(pose.LeftHip.x == pose.RightHip.x and pose.LeftShoulder.z == -pose.RightShoulder.z, "air: sides match")
		prevAir = pose
	end
	for name, n in airTurns do
		assert(n <= 1, `air {name} turns around {n} times`)
	end
	local up, down = AnimSets.airPose(50), AnimSets.airPose(-50)
	assert(up.LeftKnee.x < -50 and up.LeftShoulder.x > 40, "rising: knees tucked, arms up")
	assert(down.LeftKnee.x > -40 and down.LeftShoulder.z < -25, "falling: legs reach down, arms out")
	assert(AnimSets.ease(0) == 0 and AnimSets.ease(1) == 1 and AnimSets.ease(0.5) == 0.5, "ease")
	-- Landing: the bend starts with no speed, peaks at the given depth after 2/omega s, is back under 10% after
	-- 7/omega s, never goes below 0, and the same landing gives the same curve at any frame rate.
	local lightDepth, lightOmega = AnimSets.landing(50)
	local hardDepth, hardOmega = AnimSets.landing(150)
	assert(hardDepth > lightDepth and hardOmega < lightOmega and hardDepth <= 1, "hard landing is deeper and slower")
	assert(AnimSets.landing(-20) == AnimSets.JUMP.land.minDepth, "a bounce upward gives the smallest bend")
	local x, v, y = 0, 0, AnimSets.landKick(0.8)
	local peakX, peakT, prevKnee = 0, 0, 0
	for i = 1, 120 do
		x, v, y = AnimSets.landStep(x, v, y, lightOmega, 1 / 120)
		assert(x >= 0, "bend never goes below 0")
		local knee = AnimSets.landPose(x).LeftKnee.x
		assert(
			math.abs(knee - prevKnee) < (if i == 1 then 4 else 10),
			`landing knee jumps {knee - prevKnee} at step {i}`
		)
		prevKnee = knee
		if x > peakX then
			peakX, peakT = x, i / 120
		end
		if i == math.ceil(7 / lightOmega * 120) then
			assert(x < 0.1 * 0.8, "bend settles by 7/omega")
		end
	end
	assert(
		math.abs(peakX - 0.8) < 0.01 and math.abs(peakT - 2 / lightOmega) < 0.01,
		"bend peaks at depth after 2/omega"
	)
	local ax, av, ay = AnimSets.landStep(0.2, 1, 0.5, 14, 0.1)
	local bx, bv, by = AnimSets.landStep(0.2, 1, 0.5, 14, 0.05)
	bx, bv, by = AnimSets.landStep(bx, bv, by, 14, 0.05)
	assert(math.abs(ax - bx) < 1e-9 and math.abs(av - bv) < 1e-9 and math.abs(ay - by) < 1e-12, "frame rate free")
	local flat, drop0 = AnimSets.landPose(0)
	local full, dropFull = AnimSets.landPose(1)
	assert(flat.LeftKnee.x == 0 and drop0 == 0, "no bend at 0")
	assert(
		full.LeftHip.x + full.LeftKnee.x + full.LeftAnkle.x == 0 and dropFull > 0.3,
		"full bend: foot flat, body low"
	)
	assert(AnimSets.playRate(1, 16) == nil, "unknown clip: leave Animate's rate")
end
