--!strict
-- Checks the R6 code poses: cadence, root tilt, head limits, the spring, swim, dash, flip and parkour, and that
-- toTransform puts a limb where the pose says for real R6 joints. The keyframed clips: MoveAnims.spec.
local AnimSets = require(script.Parent.AnimSets)

local UP = Vector3.new(0, 1, 0)
local DOWN = Vector3.new(0, -1, 0)

local function near(a: number, b: number, eps: number?): boolean
	return math.abs(a - b) <= (eps or 1e-6)
end

-- Degrees a limb hanging down points forward (+) or back (-) in Torso space.
local function pitchOf(pose: CFrame): number
	local v = pose:VectorToWorldSpace(DOWN)
	return math.deg(math.atan2(-v.Z, -v.Y))
end

local function angleBetween(a: CFrame, b: CFrame): number
	local _, angle = (a:Inverse() * b):ToAxisAngle()
	return math.deg(math.abs(angle))
end

return function()
	-- Sprint weight and cadence.
	assert(AnimSets.sprintWeight(16, 16) == 0 and AnimSets.sprintWeight(26, 16) == 1, "sprint weight ends")
	assert(AnimSets.sprintWeight(5, 0) == 0, "no base speed: no sprint")
	assert(near(AnimSets.cycleLength(0, 24), 15), "cadence scales with BaseSpeed")

	-- Root: tips the way its angles say, about the hips.
	local rootRight = AnimSets.root(0, 10, 0)
	assert(rootRight:VectorToWorldSpace(Vector3.yAxis).X > 0.1, "positive roll tips the body right")
	local rootFwd = AnimSets.root(15, 0, 0)
	assert(rootFwd:VectorToWorldSpace(Vector3.yAxis).Z < -0.2, "positive lean tips the body forward")
	assert(rootFwd:PointToWorldSpace(Vector3.new(0, -1, 0)):FuzzyEq(Vector3.new(0, -1, 0), 1e-6), "lean pivots at hips")

	-- Head: limits, fade when the camera looks at the face, and the neck cancels the body's tilt.
	local yaw, pitch = AnimSets.look(Vector3.new(-1, 1, -0.1).Unit)
	assert(near(yaw, AnimSets.HEAD.yaw) and near(pitch, AnimSets.HEAD.pitch), "head look clamps")
	local backYaw = AnimSets.look(Vector3.new(0.01, 0, 1).Unit)
	assert(near(backYaw, 0, 1e-3), "camera in front: head faces ahead")
	local tilted = AnimSets.root(12, -8, 0)
	local head = tilted.Rotation * AnimSets.neck(tilted, 20, 10)
	assert(angleBetween(head, CFrame.Angles(0, math.rad(20), 0) * CFrame.Angles(math.rad(10), 0, 0)) < 1e-3, "head")

	-- Spring: reaches the target without overshoot, and its speed comes back to 0.
	local x, v, peak = 0, 0, 0
	for _ = 1, 600 do
		x, v = AnimSets.spring(x, v, 1, 10, 1 / 60)
		peak = math.max(peak, x)
	end
	assert(near(x, 1, 1e-4) and near(v, 0, 1e-3) and peak <= 1 + 1e-9, "spring settles without overshoot")
	-- Two half steps land where one full step does (exact solution, frame-rate independent).
	local x1, v1 = AnimSets.spring(0, 0, 1, 10, 0.1)
	local xa, va = AnimSets.spring(0, 0, 1, 10, 0.05)
	local x2, v2 = AnimSets.spring(xa, va, 1, 10, 0.05)
	assert(near(x1, x2, 1e-9) and near(v1, v2, 1e-9), "spring is frame-rate independent")

	-- toTransform with the real R6 Right Hip and Left Shoulder C0: the limb points where the pose says.
	local hipC0 = CFrame.new(1, -1, 0, 0, 0, 1, 0, 1, 0, -1, 0, 0)
	local hipC1 = CFrame.new(0.5, 1, 0, 0, 0, 1, 0, 1, 0, -1, 0, 0)
	local pose = CFrame.Angles(math.rad(40), 0, 0)
	local legCf = hipC0 * AnimSets.toTransform(hipC0, pose) * hipC1:Inverse()
	local dirWorld = legCf:VectorToWorldSpace(DOWN)
	assert(dirWorld:FuzzyEq(pose:VectorToWorldSpace(DOWN), 1e-5), "hip transform follows the pose")
	local pivot = hipC0 * AnimSets.toTransform(hipC0, pose) * hipC1:Inverse() * hipC1.Position
	assert(pivot:FuzzyEq(Vector3.new(1, -1, 0), 1e-5), "leg turns about the hip")
	local shC0 = CFrame.new(-1, 0.5, 0, 0, 0, -1, 0, 1, 0, 1, 0, 0)
	local shPose = CFrame.Angles(math.rad(-30), 0, math.rad(-5))
	local armDir = (shC0 * AnimSets.toTransform(shC0, shPose) * shC0:Inverse()):VectorToWorldSpace(DOWN)
	assert(armDir:FuzzyEq(shPose:VectorToWorldSpace(DOWN), 1e-5), "shoulder transform follows the pose")

	-- The stroke reaches past the head and opens wide; treading keeps the arms out; both loop smoothly, any blend.
	local reach = AnimSets.swim(0, 1)
	local spread = AnimSets.swim(0.5, 1)
	assert(reach.LeftShoulder:VectorToWorldSpace(DOWN).Y > 0.9, "stroke reaches past the head")
	assert(spread.LeftShoulder:VectorToWorldSpace(DOWN).X < -0.9, "stroke opens wide")
	for _, k in { 0, 0.5, 1 } do
		local prevSwim: AnimSets.Limbs? = nil
		for i = 0, 240 do
			local sw, root = AnimSets.swim(i / 240, k)
			if k == 0 then
				assert(sw.LeftShoulder:VectorToWorldSpace(DOWN).X < -0.6, "treading arms out")
				local tip = math.deg(math.acos(math.clamp(root:VectorToWorldSpace(UP).Y, -1, 1)))
				assert(tip < 12, "treading body near upright")
			end
			if prevSwim then
				assert(angleBetween(prevSwim.LeftShoulder, sw.LeftShoulder) < 4, "swim arms smooth")
				assert(angleBetween(prevSwim.LeftHip, sw.LeftHip) < 4, "swim legs smooth")
			end
			prevSwim = sw
		end
	end

	-- Flip: no tuck and no turn at both ends, one full forward turn, fully tucked mid-air, no sudden jumps.
	do
		local f = AnimSets.FLIP
		local _, w0, s0 = AnimSets.flip(0)
		local _, w1, s1 = AnimSets.flip(1)
		local tuck, wMid, sMid = AnimSets.flip(0.5)
		assert(w0 == 0 and w1 == 0 and near(wMid, 1), "flip: tuck fades at the ends")
		assert(angleBetween(s0, CFrame.identity) < 1e-3 and angleBetween(s1, CFrame.identity) < 1e-3, "flip: full turn")
		assert(near(angleBetween(sMid, CFrame.identity), 180, 1e-3), "flip: half turn mid-air")
		local _, _, quarter = AnimSets.flip(0.3)
		assert(quarter.LookVector.Y < 0, "flip: forward, the face turns down first")
		assert(pitchOf(tuck.LeftHip) > 60 and pitchOf(tuck.LeftShoulder) > 50, "flip: tucked")
		local FLIP_STEPS = 120
		local prev = select(3, AnimSets.flip(0))
		for i = 1, FLIP_STEPS do
			local _, _, sp = AnimSets.flip(i / FLIP_STEPS)
			assert(angleBetween(prev, sp) <= 1.5 * 360 / FLIP_STEPS + 1e-3, `flip: smooth at {i}`)
			prev = sp
		end
		assert(f.duration > 0.3 and f.duration < 0.6, "flip: duration")
	end

	-- Parkour poses: ledge goes from arms up to arms down and lets go once the body is on top; the wall-run tilt puts the feet toward the wall.
	do
		local hang, hw = AnimSets.ledge(0, 0)
		local top, tw = AnimSets.ledge(1, 1)
		assert(math.abs(pitchOf(hang.LeftShoulder)) > 150, "ledge: arms up while hanging")
		assert(math.abs(pitchOf(top.LeftShoulder)) < 20, "ledge: arms down on top")
		assert(hw == 1 and tw == 0, "ledge: full while hanging, gone on top")
		local mid = AnimSets.ledge(0.45, 0)
		assert(pitchOf(mid.RightHip) > 60, "ledge: knee up mid-pull")
		local _, _, rightRoll = AnimSets.wallRun(0, 1)
		local _, _, leftRoll = AnimSets.wallRun(0, -1)
		assert(rightRoll < 0 and leftRoll > 0 and near(rightRoll, -leftRoll), "wall run: tilt off the wall, mirrored")
		local feet = AnimSets.root(0, rightRoll, 0):PointToWorldSpace(Vector3.new(0, -3, 0))
		assert(feet.X > 0.5, "wall run: feet swing toward a wall on the right")
	end

	-- Hover: leans into its way with the legs behind, and never jumps.
	do
		local _, calm = AnimSets.hover(0, 0, 0, 0)
		local fast, ahead = AnimSets.hover(0, 0, 1, 1)
		local _, back = AnimSets.hover(0, 0, -1, 0)
		local _, right = AnimSets.hover(0, 1, 0, 0)
		assert(calm.UpVector.Y > 0.99, "hover: upright at rest")
		assert(
			ahead.UpVector.Z < -0.3 and back.UpVector.Z > 0.2 and right.UpVector.X > 0.1,
			"hover: leans into its way"
		)
		assert(pitchOf(fast.RightHip) < -20 and pitchOf(fast.LeftHip) < 0, "hover: the legs trail")
		local was, wasBody
		for i = 0, 240 do
			local go = math.sin(i / 38)
			local limbs, body = AnimSets.hover(i / 60, go * 0.6, go, math.max(go, 0))
			if was then
				assert(angleBetween(wasBody, body) < 3, `hover: body smooth at {i}`)
				for joint, limb in limbs :: any do
					assert(angleBetween(was[joint], limb) < 3, `hover: {joint} smooth at {i}`)
				end
			end
			was, wasBody = limbs :: any, body
		end
	end

	-- Feet on steps: a leg reaches up at most FEET.up and down at most FEET.down.
	assert(AnimSets.feetLift(5) == AnimSets.FEET.up and AnimSets.feetLift(-5) == -AnimSets.FEET.down, "feet: clamp")
	assert(AnimSets.feetLift(0.4) == 0.4, "feet: follows a small step")
end
