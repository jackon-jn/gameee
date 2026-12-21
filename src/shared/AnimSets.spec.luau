--!strict
-- Checks the R6 movement poses: ranges, left/right symmetry, smooth loop, strafe axis, tilt limits, head limits, the
-- spring, jump and landing, climb and swim, and that toTransform puts a limb where the pose says for real R6 joints.
local AnimSets = require(script.Parent.AnimSets)

local FORWARD = Vector3.new(0, 0, -1)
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
	-- Ranges at the walk and sprint ends (forward move): legs and arms reach the spec's front and back angles. Legs get
	-- 4 degrees of slack: they turn back against the torso twist, which shortens their swing seen from the side.
	local STEPS = 240
	for _, case in
		{ { sprint = 0, leg = { 32, -40 }, arm = { 26, -26 } }, { sprint = 1, leg = { 50, -74 }, arm = { 60, -50 } } }
	do
		local legHi, legLo, armHi, armLo = -999, 999, -999, 999
		for i = 0, STEPS - 1 do
			local p = AnimSets.limbs(i / STEPS, case.sprint, FORWARD)
			local back = AnimSets.LEG_LEAN_BACK * AnimSets.baseLean(1, case.sprint)
			local legPitch = pitchOf(p.LeftHip) - back
			legHi, legLo = math.max(legHi, legPitch), math.min(legLo, legPitch)
			local armPitch = pitchOf(p.LeftShoulder)
			armHi, armLo = math.max(armHi, armPitch), math.min(armLo, armPitch)
		end
		assert(near(legHi, case.leg[1], 4) and near(legLo, case.leg[2], 4), `sprint {case.sprint}: leg range`)
		assert(near(armHi, case.arm[1], 0.5) and near(armLo, case.arm[2], 0.5), `sprint {case.sprint}: arm range`)
	end

	-- Symmetry: the right side is the left side half a cycle later; each arm moves against its own leg.
	for i = 0, 19 do
		local phase = i / 20
		local a = AnimSets.limbs(phase, 0.6, FORWARD)
		local b = AnimSets.limbs((phase + 0.5) % 1, 0.6, FORWARD)
		assert(near(pitchOf(a.LeftHip), pitchOf(b.RightHip), 1e-4), "legs mirror half a cycle apart")
		assert(near(pitchOf(a.LeftShoulder), pitchOf(b.RightShoulder), 1e-4), "arms mirror half a cycle apart")
	end
	local q = AnimSets.limbs(0.25, 0, FORWARD)
	assert(pitchOf(q.LeftHip) > 0 and pitchOf(q.LeftShoulder) < 0, "left leg forward while left arm is back")

	-- Smooth and looping: no joint moves more than 3 degrees per step at 240 steps, and phase 1 equals phase 0.
	for _, sprint in { 0, 0.5, 1 } do
		local prev = AnimSets.limbs(0, sprint, FORWARD)
		for i = 1, STEPS do
			local p = AnimSets.limbs(i / STEPS, sprint, FORWARD)
			for name, cf in p :: any do
				assert(angleBetween((prev :: any)[name], cf) <= 3, `{name} jumps at sprint {sprint}, step {i}`)
			end
			prev = p
		end
		local first, last = AnimSets.limbs(0, sprint, FORWARD), AnimSets.limbs(1, sprint, FORWARD)
		assert(angleBetween(first.LeftHip, last.LeftHip) < 1e-3, "cycle loops")
	end

	-- Bounce: two lows per cycle at the leg crossings, never above rest.
	assert(near(AnimSets.bob(0, 1), -AnimSets.SPRINT.bob) and near(AnimSets.bob(0.5, 1), -AnimSets.SPRINT.bob), "low")
	assert(near(AnimSets.bob(0.25, 1), 0), "high at full stride")

	-- Sprint lean rocks 20 to 28 degrees: most with the legs apart, least as they pass; the real sprint gets it all.
	assert(near(AnimSets.baseLean(1, 1) + AnimSets.leanRock(0.25, 1), 28), "most lean with the legs apart")
	assert(near(AnimSets.baseLean(1, 1) + AnimSets.leanRock(0, 1), 20), "least lean as the legs pass")

	-- Limbs move apart from their joints at a sprint: the forward arm slides ahead of the shoulder and the back arm
	-- behind it, arms stand off the torso, the forward leg lifts and the back leg stretches down (push-off).
	local apart = AnimSets.limbs(0.25, 1, FORWARD) -- left leg forward, left arm back
	assert(apart.RightShoulder.Position.Z < -0.5 and apart.LeftShoulder.Position.Z > 0.5, "arms slide front and back")
	assert(apart.RightShoulder.Position.X > 0.1 and apart.LeftShoulder.Position.X < -0.1, "arms stand off the torso")
	assert(apart.LeftHip.Position.Z < -0.2 and apart.LeftHip.Position.Y > 0.2, "forward leg reaches and lifts")
	assert(apart.RightHip.Position.Z > 0.2 and apart.RightHip.Position.Y < -0.2, "back leg pushes down and back")
	local passing = AnimSets.limbs(0, 1, FORWARD)
	assert(passing.LeftHip.Position.Magnitude < 1e-6, "legs back at the hips as they pass")
	assert(near(AnimSets.leanRock(0.3, 0), 0), "walk lean does not rock")
	assert(near(AnimSets.sprintWeight(24 * AnimSets.SPRINT.mult, 24), 1), "real sprint speed is the full sprint pose")

	-- Strafe: moving right, legs swing sideways (foot goes toward +X), not forward.
	assert(AnimSets.legAxis(FORWARD):FuzzyEq(Vector3.new(1, 0, 0), 1e-6), "forward swings about +X")
	local right = AnimSets.limbs(0.25, 0, Vector3.new(1, 0, 0))
	local foot = right.LeftHip:VectorToWorldSpace(DOWN)
	assert(foot.X > 0.15 and math.abs(foot.Z) < 0.05, "strafe right: left foot swings right")
	local backPose = AnimSets.limbs(0.25, 0, Vector3.new(0, 0, 1))
	assert(backPose.LeftHip:VectorToWorldSpace(DOWN).Z > 0.1, "walking back: lead foot swings back")

	-- Idle: loops over two breaths, moves slowly, arms and feet stay out from the body, mirrored left and right.
	local period = AnimSets.IDLE.period
	local i0, rise0, rock0 = AnimSets.idle(0)
	local i2, rise2, rock2 = AnimSets.idle(2 * period)
	assert(angleBetween(i0.LeftShoulder, i2.LeftShoulder) < 1e-3 and near(rise0, rise2) and near(rock0, rock2), "loop")
	local prevIdle = i0
	for i = 1, 200 do
		local p, rise = AnimSets.idle(i * period / 100)
		assert(rise >= 0 and rise <= AnimSets.IDLE.rise + 1e-9, "idle rise stays in range")
		for name, cf in p :: any do
			assert(angleBetween((prevIdle :: any)[name], cf) <= 0.5, `idle {name} moves too fast`)
		end
		local l, r = p.LeftShoulder:VectorToWorldSpace(DOWN), p.RightShoulder:VectorToWorldSpace(DOWN)
		assert(l.X < 0 and r.X > 0 and near(l.X, -r.X, 1e-6), "idle arms out and mirrored")
		assert(p.LeftHip:VectorToWorldSpace(DOWN).X < 0, "idle left foot out")
		prevIdle = p
	end

	-- Sprint weight and cadence.
	assert(AnimSets.sprintWeight(16, 16) == 0 and AnimSets.sprintWeight(26, 16) == 1, "sprint weight ends")
	assert(AnimSets.sprintWeight(5, 0) == 0, "no base speed: no sprint")
	assert(near(AnimSets.cycleLength(0, 24), 15), "cadence scales with BaseSpeed")

	-- Tilt: clamped, rolls toward the strafe side and into the turn, tips forward when speeding up.
	local lean, roll = AnimSets.tilt(1000, 1000, 1000, 16)
	assert(lean == AnimSets.TILT.maxLeanExtra and roll == AnimSets.TILT.maxRoll, "tilt clamps")
	local _, strafeRoll = AnimSets.tilt(0, 0, 16, 16)
	assert(near(strafeRoll, AnimSets.TILT.strafeRoll), "strafe right rolls right")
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

	-- Air: the leading leg is in front, arms out and mirrored, smooth from rising to falling.
	for _, lead in { 1, -1 } do
		for _, run in { 0, 1 } do
			local prev: AnimSets.Limbs? = nil
			for vy = 50, -60, -1 do
				local a, airLean = AnimSets.air(vy, run, lead)
				local ll, rl = pitchOf(a.LeftHip), pitchOf(a.RightHip)
				assert(if lead > 0 then ll > rl else rl > ll, "leading leg in front")
				local lx = a.LeftShoulder:VectorToWorldSpace(DOWN).X
				local rx = a.RightShoulder:VectorToWorldSpace(DOWN).X
				assert(lx < 0 and rx > 0, "air arms out")
				assert(airLean >= -1e-9 and airLean <= 25, "air lean range")
				if prev then
					assert(angleBetween(prev.LeftShoulder, a.LeftShoulder) < 2, "air arms smooth")
					assert(angleBetween(prev.LeftHip, a.LeftHip) < 2, "air legs smooth")
				end
				prev = a
			end
		end
	end
	-- Standing jumps spread the arms more than running ones; a falling running body tips forward a little.
	local stand = AnimSets.air(-30, 0, 1)
	local runA, runLean = AnimSets.air(-30, 1, 1)
	assert(-stand.LeftShoulder:VectorToWorldSpace(DOWN).X > -runA.LeftShoulder:VectorToWorldSpace(DOWN).X, "arms")
	assert(runLean > 5 and runLean < 20, "running fall leans forward a little")
	local standUp = AnimSets.air(10, 0, 1)
	local runUp = AnimSets.air(10, 1, 1)
	assert(pitchOf(standUp.LeftHip) > pitchOf(runUp.LeftHip) + 10, "standing jump raises the knee higher")

	-- Landing: none for a step down, strength grows with fall speed, zero strength is the rest pose.
	assert(AnimSets.landStrength(5) == 0, "no landing for small drops")
	assert(AnimSets.landStrength(30) < AnimSets.landStrength(60) and AnimSets.landStrength(60) == 1, "land scale")
	local rest, restLean = AnimSets.land(0, 1, 1)
	assert(angleBetween(rest.LeftHip, CFrame.new()) < 1e-6 and restLean == 0, "land at 0 is rest")
	local hard, hardLean = AnimSets.land(1, 1, -1)
	assert(hardLean > 20 and pitchOf(hard.RightHip) > pitchOf(hard.LeftHip), "hard landing dips, lead leg ahead")

	-- Climbing: hands at or above the shoulders, taking turns; the leg under the low hand is the high one; smooth loop.
	local UP = Vector3.new(0, 1, 0)
	local prevClimb: AnimSets.Limbs? = nil
	local highLeft, highRight = false, false
	for i = 0, 240 do
		local c = AnimSets.climb(i / 240)
		local l, r = c.LeftShoulder:VectorToWorldSpace(DOWN), c.RightShoulder:VectorToWorldSpace(DOWN)
		assert(l:Dot(UP) > 0.1 and r:Dot(UP) > 0.1, "climb hands at or above the shoulders")
		assert(l.X < 0 and r.X > 0, "climb arms out")
		highLeft = highLeft or l.Y > r.Y + 0.2
		highRight = highRight or r.Y > l.Y + 0.2
		if l.Y > r.Y + 0.2 then
			assert(pitchOf(c.RightHip) > pitchOf(c.LeftHip), "leg under the low hand steps up")
		end
		if prevClimb then
			assert(angleBetween(prevClimb.LeftShoulder, c.LeftShoulder) < 3, "climb arms smooth")
			assert(angleBetween(prevClimb.RightHip, c.RightHip) < 3, "climb legs smooth")
		end
		prevClimb = c
	end
	assert(highLeft and highRight, "climb hands take turns")
	assert(angleBetween(AnimSets.climb(0).LeftShoulder, AnimSets.climb(1).LeftShoulder) < 1e-6, "climb loops")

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

	-- Dash: both arms swept back, legs apart with the lead leg in front, a deep lean; mirrored for the other lead.
	do
		local p, dashLean = AnimSets.dash(1)
		local m = AnimSets.dash(-1)
		assert(dashLean == AnimSets.DASH.lean and dashLean >= 30, "dash: deep lean")
		assert(pitchOf(p.LeftShoulder) < -40 and pitchOf(p.RightShoulder) < -40, "dash: arms back")
		assert(pitchOf(p.LeftHip) > pitchOf(p.RightHip) + 60, "dash: lead leg in front")
		assert(near(pitchOf(p.LeftHip), pitchOf(m.RightHip)), "dash: mirror")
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

	-- Roll: like the flip, plus the body sinks toward the floor mid-roll and comes back up.
	do
		local r = AnimSets.ROLL
		local _, w0, s0 = AnimSets.roll(0)
		local _, w1, s1 = AnimSets.roll(1)
		local tuck, wMid, sMid = AnimSets.roll(0.5)
		assert(w0 == 0 and w1 == 0 and near(wMid, 1), "roll: tuck fades at the ends")
		assert(s0.Position.Magnitude < 1e-6 and s1.Position.Magnitude < 1e-6, "roll: no drop at the ends")
		assert(angleBetween(s0, CFrame.identity) < 1e-3 and angleBetween(s1, CFrame.identity) < 1e-3, "roll: full turn")
		assert(near(sMid.Position.Y, -r.drop, 1e-6), "roll: lowest mid-roll")
		assert(select(3, AnimSets.roll(0.3)).LookVector.Y < 0, "roll: forward")
		assert(pitchOf(tuck.LeftHip) > 60 and pitchOf(tuck.LeftShoulder) > 50, "roll: tucked")
		local ROLL_STEPS = 120
		local prev = select(3, AnimSets.roll(0))
		for i = 1, ROLL_STEPS do
			local _, _, sp = AnimSets.roll(i / ROLL_STEPS)
			assert(angleBetween(prev, sp) <= 1.5 * 360 / ROLL_STEPS + 1e-3, `roll: smooth at {i}`)
			assert((sp.Position - prev.Position).Magnitude < 0.1, `roll: drop smooth at {i}`)
			prev = sp
		end
		assert(r.minFall > AnimSets.LAND.fullSpeed, "roll: only falls harder than a full landing")
	end

	-- Parkour poses: vault fades at both ends with the left hand planted forward; ledge goes from arms up to arms down
	-- and lets go once the body is on top; the wall-run tilt puts the feet toward the wall.
	do
		local _, w0 = AnimSets.vault(0)
		local _, w1 = AnimSets.vault(1)
		local vault, wMid, vaultLean, vaultRoll = AnimSets.vault(0.4)
		assert(w0 == 0 and w1 == 0 and wMid > 0.9, "vault: fades at the ends")
		assert(
			pitchOf(vault.LeftShoulder) > 45 and vaultLean > 0 and vaultRoll < 0,
			"vault: hand planted, tipped over it"
		)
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

	-- Glide: arms spread wide, body near level, a slow loop.
	do
		local g = AnimSets.GLIDE
		local p, glideLean = AnimSets.glide(0)
		local later = AnimSets.glide(g.period)
		local _, _, out = p.RightShoulder:ToEulerAnglesXYZ()
		assert(math.deg(out) > 75, "glide: arms out")
		assert(glideLean > 50, "glide: near level")
		assert(angleBetween(p.LeftShoulder, later.LeftShoulder) < 1e-3, "glide: loops")
	end

	-- Crouch: body drops and leans; a straight leg slides up into the hip by as much as it would sink.
	do
		local c = AnimSets.CROUCH
		local p, crouchLean, drop = AnimSets.crouch(0, 0)
		assert(drop < -0.5 and crouchLean > 10, "crouch: low and leaning")
		assert(near(AnimSets.footLift(0, c.drop), c.drop), "crouch: straight leg lifts the full drop")
		for a = 0, 60, 5 do
			local footDrop = 2 * math.cos(math.rad(a)) - AnimSets.footLift(a, c.drop)
			assert(footDrop <= 2 - c.drop + 1e-6, `crouch: foot below the floor at {a}`)
			assert(AnimSets.footLift(a, c.drop) >= 0, "crouch: lift never pushes down")
		end
		assert(pitchOf(p.LeftHip) > 20 and pitchOf(p.RightHip) < 0, "crouch: one leg forward, one back when still")
		local w1 = AnimSets.crouch(0.25, 1)
		local w2 = AnimSets.crouch(0.75, 1)
		assert(near(pitchOf(w1.LeftHip), pitchOf(w2.RightHip), 1e-4), "crouch walk: symmetric")
	end

	-- Feet on steps: a leg reaches up at most FEET.up and down at most FEET.down.
	assert(AnimSets.feetLift(5) == AnimSets.FEET.up and AnimSets.feetLift(-5) == -AnimSets.FEET.down, "feet: clamp")
	assert(AnimSets.feetLift(0.4) == 0.4, "feet: follows a small step")
end
