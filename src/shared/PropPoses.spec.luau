--!strict
-- Checks the heart and the hand on their real rigs: every bone exists, order of motion, no jumps, back to rest.
local PropPoses = require(script.Parent.PropPoses)
local Quadruped = require(script.Parent.Quadruped)
local rigs = (script :: any).Parent.Parent.client.AbilityFx.Creatures
local HEART = (require :: any)(rigs.heart)
local HAND = (require :: any)(rigs.hand)

local STEP = 1 / 240

local function smooth(bones: any, pose: (number) -> PropPoses.Pose, last: number, most: number)
	local before = Quadruped.place(bones, pose(0))
	for i = 1, math.floor(last / STEP) do
		local now = Quadruped.place(bones, pose(i * STEP))
		for name, frame in now do
			local jump = (frame.Position - before[name].Position).Magnitude
			assert(jump < most, `{name} jumps {jump} studs at {i * STEP} s`)
		end
		before = now
	end
end

local function peak(pose: (number) -> number): number
	local best, at = -math.huge, 0
	for i = 0, 120 do
		local value = pose(i * STEP)
		if value > best then
			best, at = value, i * STEP
		end
	end
	return at
end

return function()
	for rig, pose in { [HEART] = PropPoses.heart(0.1, 0), [HAND] = PropPoses.hand(0.1) } :: { [any]: PropPoses.Pose } do
		local names = {}
		for _, bone in rig.bones do
			names[bone.name] = true
		end
		for name in pose do
			assert(names[name], `no bone called {name}`)
		end
	end

	-- the heart: small chambers before the big ones, at rest again before the fastest next beat (0.35 s)
	local small = peak(function(t)
		return -PropPoses.heart(t, 0).AtriumL.Position.Y
	end)
	local big = peak(function(t)
		return PropPoses.heart(t, 0).Apex.Position.Y
	end)
	assert(small < big, "the small chambers must squeeze first")
	assert(PropPoses.BEAT < 0.35, "a beat must end before the fastest next one")
	for name, frame in PropPoses.heart(PropPoses.BEAT, 0) do
		assert((frame.Position - PropPoses.heart(9, 0)[name].Position).Magnitude < 1e-4, `{name} is not at rest`)
	end
	smooth(HEART.bones, function(t)
		return PropPoses.heart(t, t)
	end, 1, 0.1)

	-- the hand: the palm comes forward before the fingertips do; it is flat and spread while it presses
	local function straightAt(name: string): number
		for i = 0, 240 do
			local x = PropPoses.hand(i * STEP)[name]:ToOrientation()
			if x <= 0 then
				return i * STEP
			end
		end
		return math.huge
	end
	assert(straightAt("Palm") < straightAt("Middle1"), "the palm leads the knuckles")
	assert(straightAt("Middle1") < straightAt("Middle3"), "the knuckles lead the tips")
	smooth(HAND.bones, PropPoses.hand, 1.1, 0.4)
	local open = Quadruped.place(HAND.bones, PropPoses.hand(0.4))
	local shut = Quadruped.place(HAND.bones, PropPoses.hand(0))
	assert(
		(open.Index3.Position - open.Little3.Position).Magnitude
			> (shut.Index3.Position - shut.Little3.Position).Magnitude + 0.3,
		"the fingers spread on contact"
	)
	assert(PropPoses.reach(0) > 4 and PropPoses.reach(PropPoses.PRESS) <= 0.01, "the hand lands")
	assert(PropPoses.reach(1.1) > 1, "the hand leaves")
end
