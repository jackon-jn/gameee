--!strict
-- R6 movement poses built in code (specs: docs/anims/walk-sprint.md, jump-land.md, climb-swim.md). Pure functions
-- of phases, blends and velocities; Client.Systems.CharacterAnims writes them into the Motor6D joints each frame.
-- Every pose is a CFrame in its joint's Part0 space (Torso, or HumanoidRootPart for the Root), about the joint's pivot;
-- AnimSets.toTransform turns it into the joint's Transform. Space: X right, Y up, -Z forward.
local MovementConfig = require(script.Parent.MovementConfig)

local AnimSets = {}

local TAU = 2 * math.pi
local rad = math.rad

-- Walk and sprint ends of the blend. Degrees and studs. Each limb follows one sine wave of the phase (one cycle = two
-- steps); the right side is the left side half a cycle later, and each arm swings with the opposite leg.
AnimSets.WALK = {
	cycleLength = 10, -- studs per cycle at BaseSpeed 16 (0.63 s per cycle at 16 studs/s)
	leg = { center = -4, swing = 36 }, -- +32 forward, -40 back (the back foot kicks up, seen from behind)
	arm = { center = 0, swing = 26 },
	armOut = 8, -- arms held out from the body
	armFlare = 4, -- extra outward swing at both ends of the arm swing
	twist = 6, -- torso yaw with the stride: the shoulder of the forward arm leads
	sway = 5, -- body roll toward the standing leg
	lean = 3,
	leanRock = 0, -- extra lean (degrees) with each step: most with the legs apart, least as they pass
	bob = 0.05,
	armSlide = 0.1, -- studs each arm slides forward and back with its swing, on top of the turn at the shoulder
	armGap = 0, -- studs each arm stands off the side of the torso
	legSlide = 0.05, -- studs each leg slides forward and back with its swing
	legReach = 0.05, -- studs the forward leg lifts and the back leg stretches down (push-off)
}
AnimSets.SPRINT = {
	cycleLength = 13, -- studs per cycle at BaseSpeed 16 (0.56 s per cycle at the 23.2 studs/s sprint)
	leg = { center = -12, swing = 62 }, -- +50 forward, -74 back (big back kick, seen from behind)
	arm = { center = 5, swing = 55 }, -- +60 forward, -50 back, hands stay below the shoulders
	armOut = 3,
	armFlare = 1,
	twist = 8,
	sway = 8,
	lean = 24, -- rocks 20 to 28 with each step: the chest drives low toward the ground (user, 2026-12-21)
	leanRock = 4,
	bob = 0.15, -- two bounces per cycle, lowest when the legs pass each other
	armSlide = 0.6, -- the whole arm travels in front of the body, then behind it, apart from the shoulder
	armGap = 0.15,
	legSlide = 0.3,
	legReach = 0.3, -- the back leg stretches down and back: it pushes off the ground
	mult = MovementConfig.SPRINT_MULT, -- sprint speed / BaseSpeed, so the real sprint gets the full sprint pose
}
-- Share of the body lean the legs take back, so the feet stay under the body.
AnimSets.LEG_LEAN_BACK = 0.7
-- Strafing: legs swing toward the move direction, with this share of the swing when moving straight sideways.
AnimSets.SIDE_SWING = 0.6
-- Arms keep at least this share of their swing when strafing (they swing front-back only).
AnimSets.ARM_MIN = 0.35

-- Standing still: slow breathing. The chest rises, the arms drift out and a little forward, the body rocks gently.
AnimSets.IDLE = {
	period = 3.4, -- seconds per breath
	rise = 0.04, -- studs the body rises on the in-breath
	armOut = 4, -- arms rest this far out from the body
	armBreath = 3, -- extra outward drift on the in-breath
	armSwing = 2, -- forward drift on the in-breath
	rock = 1, -- degrees of slow side rock (one rock per two breaths)
	stance = 2, -- degrees each leg turns out, feet a little apart
}

-- In the air: one leg leading, set by which leg was forward at take-off. Standing jumps raise that knee high and spread
-- the arms near level for balance; running jumps pull the legs in under the body and keep the arms front and back.
-- The body stays near upright in the air; the big forward dip comes on landing.
-- Each pair is { standing, running } at the top of the jump and while falling. Degrees.
AnimSets.AIR = {
	lead = { rise = { 45, 22 }, fall = { 35, 28 } }, -- leading leg forward
	trail = { rise = { -8, -10 }, fall = { -4, -14 } }, -- other leg back
	legOut = 4,
	armOut = { rise = { 70, 16 }, fall = { 78, 24 } },
	leadArm = { 10, 50 }, -- arm opposite the leading leg, forward
	trailArm = { 10, -35 },
	lean = { rise = { 0, 4 }, fall = { 2, 10 } },
	fallSpeed = 40, -- studs/s of vertical speed across which rise turns into fall (centred on 0)
}
-- Landing: a short dip forward, arms thrown out, legs split; strength 0..1 from the fall speed, eased by a spring.
AnimSets.LAND = {
	minSpeed = 12, -- studs/s falling below which a touchdown shows no landing
	fullSpeed = 50, -- studs/s falling for a full landing
	omega = 7, -- spring rate; peak about 0.14 s after touchdown, gone after about 0.6 s
	lean = { 12, 38 }, -- { standing, running }
	armOut = { 30, 14 },
	armForward = 20,
	split = { 14, 30 },
}

-- Tilt into turns and strafes, and tip on start and stop. Degrees per stud/s^2 and per stud/s.
AnimSets.TILT = {
	accelLean = 0.08,
	accelRoll = 0.08,
	strafeRoll = 6, -- degrees of roll at BaseSpeed sideways
	maxLeanExtra = 8,
	maxRoll = 12,
}
-- Head follows the camera within these limits; past fadeFrom degrees of yaw (camera in front) it eases back ahead.
AnimSets.HEAD = { yaw = 70, pitch = 40, fadeFrom = 120, fadeTo = 150 }

local function lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end

local function clamp01(x: number): number
	return math.clamp(x, 0, 1)
end

-- Critically damped spring, exact step: moves x toward target; v is x's rate of change.
function AnimSets.spring(x: number, v: number, target: number, omega: number, dt: number): (number, number)
	local delta = x - target
	local decay = math.exp(-omega * dt)
	local tmp = (v + omega * delta) * dt
	return target + (delta + tmp) * decay, (v - omega * tmp) * decay
end

-- 0 at BaseSpeed or slower, 1 at full sprint speed.
function AnimSets.sprintWeight(speed: number, base: number): number
	if base <= 0 then
		return 0
	end
	return clamp01((speed / base - 1) / (AnimSets.SPRINT.mult - 1))
end

-- Studs per stride cycle; cadence stays the same at any BaseSpeed.
function AnimSets.cycleLength(sprint: number, base: number): number
	return lerp(AnimSets.WALK.cycleLength, AnimSets.SPRINT.cycleLength, sprint) * math.max(base, 1) / 16
end

-- Axis a leg swings about so the foot moves toward dir (unit, horizontal, Torso space). Forward gives +X.
function AnimSets.legAxis(dir: Vector3): Vector3
	return Vector3.new(-dir.Z, 0, dir.X)
end

export type Limbs = {
	LeftHip: CFrame,
	RightHip: CFrame,
	LeftShoulder: CFrame,
	RightShoulder: CFrame,
}

-- Arm and leg poses at phase (0..1) and sprint blend (0..1), moving along dir (unit, horizontal, Torso space).
function AnimSets.limbs(phase: number, sprint: number, dir: Vector3): Limbs
	local w, s = AnimSets.WALK, AnimSets.SPRINT
	local wave = math.sin(TAU * phase)
	local forward = -dir.Z
	local legScale = lerp(AnimSets.SIDE_SWING, 1, math.abs(forward))
	local legCenter, legSwing = lerp(w.leg.center, s.leg.center, sprint), lerp(w.leg.swing, s.leg.swing, sprint)
	local armCenter, armSwing = lerp(w.arm.center, s.arm.center, sprint), lerp(w.arm.swing, s.arm.swing, sprint)
	local armScale = (if forward < 0 then -1 else 1) * math.max(math.abs(forward), AnimSets.ARM_MIN)
	local out = rad(lerp(w.armOut, s.armOut, sprint))
	local flare = rad(lerp(w.armFlare, s.armFlare, sprint)) * (0.5 - 0.5 * math.cos(2 * TAU * phase))
	-- Legs undo the torso twist so the feet keep pointing along the move direction.
	local back = CFrame.Angles(0, rad(-AnimSets.twist(phase, sprint)), 0)
		* CFrame.Angles(rad(AnimSets.LEG_LEAN_BACK * lerp(w.lean, s.lean, sprint)), 0, 0)
	local axis = AnimSets.legAxis(dir)

	local armSlide, armGap = lerp(w.armSlide, s.armSlide, sprint), lerp(w.armGap, s.armGap, sprint)
	local legSlide, legReach = lerp(w.legSlide, s.legSlide, sprint), lerp(w.legReach, s.legReach, sprint)
	-- Limbs also move apart from their joints: arms and legs slide along the move with their swing, the arms stand off
	-- the torso, the forward leg lifts and the back leg stretches down, so the swings read bigger than R6 joints allow.
	local function leg(side: number): CFrame
		local forwardness = wave * side -- 1 with this leg fully forward, -1 fully back
		local slide = dir * (legSlide * forwardness * legScale) + Vector3.new(0, legReach * forwardness, 0)
		return CFrame.new(slide)
			* back
			* CFrame.fromAxisAngle(axis, rad((legCenter + legSwing * wave * side) * legScale))
	end
	local function arm(side: number, abduct: number): CFrame
		local forwardness = -wave * side * armScale -- 1 with this arm fully forward
		local offset = Vector3.new(armGap * math.sign(abduct), 0, -armSlide * forwardness)
		return CFrame.new(offset) * CFrame.Angles(rad((armCenter - armSwing * wave * side) * armScale), 0, abduct)
	end
	return {
		LeftHip = leg(1),
		RightHip = leg(-1),
		LeftShoulder = arm(1, -(out + flare)),
		RightShoulder = arm(-1, out + flare),
	}
end

-- Idle pose at time t (seconds): limbs, body rise (studs, >= 0) and body roll (degrees). Smooth and looping.
function AnimSets.idle(t: number): (Limbs, number, number)
	local c = AnimSets.IDLE
	local breath = 0.5 - 0.5 * math.cos(TAU * t / c.period) -- 0 out, 1 in
	local out = rad(c.armOut + c.armBreath * breath)
	local fwd = rad(c.armSwing * breath)
	local stance = rad(c.stance)
	return {
		LeftHip = CFrame.Angles(0, 0, -stance),
		RightHip = CFrame.Angles(0, 0, stance),
		LeftShoulder = CFrame.Angles(fwd, 0, -out),
		RightShoulder = CFrame.Angles(fwd, 0, out),
	},
		c.rise * breath,
		c.rock * math.sin(TAU * t / (2 * c.period))
end

-- Air pose from vertical speed vy (studs/s, > 0 = rising), run 0..1 (horizontal speed share) and lead (1 = left leg
-- forward, -1 = right): limbs and body lean (degrees forward).
function AnimSets.air(vy: number, run: number, lead: number): (Limbs, number)
	local c = AnimSets.AIR
	local f = clamp01(0.5 - vy / c.fallSpeed)
	local function pick(p: { rise: { number }, fall: { number } }): number
		return lerp(lerp(p.rise[1], p.rise[2], run), lerp(p.fall[1], p.fall[2], run), f)
	end
	local lean = pick(c.lean)
	local back = CFrame.Angles(rad(AnimSets.LEG_LEAN_BACK * lean), 0, 0)
	local leadLeg, trailLeg = pick(c.lead), pick(c.trail)
	local out = rad(pick(c.armOut))
	local leadArm, trailArm = lerp(c.leadArm[1], c.leadArm[2], run), lerp(c.trailArm[1], c.trailArm[2], run)
	local legOut = rad(c.legOut)
	local left = lead > 0
	return {
		LeftHip = back * CFrame.Angles(rad(if left then leadLeg else trailLeg), 0, -legOut),
		RightHip = back * CFrame.Angles(rad(if left then trailLeg else leadLeg), 0, legOut),
		LeftShoulder = CFrame.Angles(rad(if left then trailArm else leadArm), 0, -out),
		RightShoulder = CFrame.Angles(rad(if left then leadArm else trailArm), 0, out),
	},
		lean
end

-- Landing strength (0..1) for a touchdown at fall speed (studs/s, > 0 = down).
function AnimSets.landStrength(fallSpeed: number): number
	local c = AnimSets.LAND
	if fallSpeed < c.minSpeed then
		return 0
	end
	return clamp01(0.3 + 0.7 * (fallSpeed - c.minSpeed) / (c.fullSpeed - c.minSpeed))
end

-- Landing offsets at strength k (0..1, the spring's value): limb rotations to put in front of the current pose, and
-- extra body lean (degrees forward). The leading leg reaches forward, the other back, so the feet stay apart.
function AnimSets.land(k: number, run: number, lead: number): (Limbs, number)
	local c = AnimSets.LAND
	local lean = lerp(c.lean[1], c.lean[2], run) * k
	local out = rad(lerp(c.armOut[1], c.armOut[2], run) * k)
	local fwd = rad(c.armForward * k)
	local split = lerp(c.split[1], c.split[2], run) * k
	local back = AnimSets.LEG_LEAN_BACK * lean
	local left = lead > 0
	return {
		LeftHip = CFrame.Angles(rad(back + (if left then split else -split)), 0, 0),
		RightHip = CFrame.Angles(rad(back + (if left then -split else split)), 0, 0),
		LeftShoulder = CFrame.Angles(fwd, 0, -out),
		RightShoulder = CFrame.Angles(fwd, 0, out),
	},
		lean
end

-- Torso yaw (degrees, > 0 = left) at phase: the shoulder of the forward arm leads.
function AnimSets.twist(phase: number, sprint: number): number
	return lerp(AnimSets.WALK.twist, AnimSets.SPRINT.twist, sprint) * math.sin(TAU * phase)
end

-- Body roll (degrees, > 0 = right) at phase: toward the standing leg, once per step.
function AnimSets.sway(phase: number, sprint: number): number
	return lerp(AnimSets.WALK.sway, AnimSets.SPRINT.sway, sprint) * math.cos(TAU * phase)
end

-- Bounce height (studs, <= 0) at phase: lowest twice per cycle, when the legs pass each other.
function AnimSets.bob(phase: number, sprint: number): number
	local amp = lerp(AnimSets.WALK.bob, AnimSets.SPRINT.bob, sprint)
	return -amp * (0.5 + 0.5 * math.cos(2 * TAU * phase))
end

-- Body lean (degrees forward) from moving, before the start/stop tip.
function AnimSets.baseLean(move: number, sprint: number): number
	return move * lerp(AnimSets.WALK.lean, AnimSets.SPRINT.lean, sprint)
end

-- Lean change (degrees) with the stride: most with the legs apart, least as they pass (two rocks per cycle).
function AnimSets.leanRock(phase: number, sprint: number): number
	return -lerp(AnimSets.WALK.leanRock, AnimSets.SPRINT.leanRock, sprint) * math.cos(2 * TAU * phase)
end

-- Extra lean and roll targets (degrees) from root-local acceleration and sideways speed. Roll > 0 tips right.
function AnimSets.tilt(accelForward: number, accelRight: number, velRight: number, base: number): (number, number)
	local t = AnimSets.TILT
	local lean = math.clamp(accelForward * t.accelLean, -t.maxLeanExtra, t.maxLeanExtra)
	local side = if base > 0 then velRight / base else 0
	local roll = math.clamp(accelRight * t.accelRoll + side * t.strafeRoll, -t.maxRoll, t.maxRoll)
	return lean, roll
end

-- Climbing a ladder or truss (facing it): hands reach high in turn, one arm near straight up while the other comes
-- down to about head height, both a little out from the body; the leg under the low hand steps up. The body rocks a
-- little toward the high hand. One cycle = two hand moves, driven by the height climbed. Degrees and studs.
AnimSets.CLIMB = {
	cycle = 4, -- studs climbed per full cycle
	arm = 140, -- mean arm angle up from hanging
	armSwing = 30, -- each arm swings this far above and below the mean
	armOut = 35,
	leg = 18, -- mean leg angle forward, toward the ladder
	legSwing = 28,
	legOut = 4,
	lean = 4, -- body toward the ladder
	roll = 4,
	bob = 0.08,
	look = 15, -- head looks up
}

-- Climbing pose at a cycle phase: limbs, Root pose, Neck pose.
function AnimSets.climb(phase: number): (Limbs, CFrame, CFrame)
	local c = AnimSets.CLIMB
	local w = math.sin(TAU * phase)
	local out, legOut = rad(c.armOut), rad(c.legOut)
	local root = AnimSets.root(c.lean, c.roll * w, c.bob * math.abs(w))
	return {
		LeftShoulder = CFrame.Angles(rad(c.arm + c.armSwing * w), 0, -out),
		RightShoulder = CFrame.Angles(rad(c.arm - c.armSwing * w), 0, out),
		LeftHip = CFrame.Angles(rad(c.leg - c.legSwing * w), 0, -legOut),
		RightHip = CFrame.Angles(rad(c.leg + c.legSwing * w), 0, legOut),
	},
		root,
		AnimSets.neck(root, 0, c.look)
end

-- Swimming. Still in the water: treading, body near upright, arms out to the sides sculling front and back, legs
-- kicking in turn. Moving: the Humanoid itself turns the HumanoidRootPart so its up points along the swim (level for a
-- flat swim, head down for a dive), so the pose only does the arms: a wide breaststroke that reaches together past
-- the head, sweeps out to the sides and comes back; the legs flutter twice per stroke. Degrees, seconds.
AnimSets.SWIM = {
	treadPeriod = 1.4,
	strokePeriod = 1.1,
	tread = { lean = 8, armOut = 62, armSwing = 28, leg = 22 },
	stroke = { reach = 170, spread = 90, outReach = 6, outSpread = 92, kick = 20, legOut = 6 },
	speedFull = 10, -- studs/s for the full stroke
}

-- Swimming pose: stroke phase and swim blend (0 treading, 1 full stroke).
function AnimSets.swim(phase: number, k: number): (Limbs, CFrame, CFrame)
	local c = AnimSets.SWIM
	local t, st = c.tread, c.stroke
	local a = math.sin(TAU * phase)
	local open = 0.5 - 0.5 * math.cos(TAU * phase) -- 0 reach, 1 spread
	local kick = math.sin(2 * TAU * phase)
	local strokeFwd = lerp(st.reach, st.spread, open)
	local fwd = lerp(t.armSwing * a, strokeFwd, k) -- treading arms scull in turn, the stroke moves both together
	local rightFwd = lerp(-t.armSwing * a, strokeFwd, k)
	local out = rad(lerp(t.armOut, lerp(st.outReach, st.outSpread, open), k))
	local leg = lerp(t.leg * a, st.kick * kick, k)
	local legOut = rad(st.legOut * k)
	local root = AnimSets.root(t.lean * (1 - k), 0, 0)
	return {
		LeftShoulder = CFrame.Angles(rad(fwd), 0, -out),
		RightShoulder = CFrame.Angles(rad(rightFwd), 0, out),
		LeftHip = CFrame.Angles(rad(leg), 0, -legOut),
		RightHip = CFrame.Angles(rad(-leg), 0, legOut),
	},
		root,
		AnimSets.neck(root, 0, 0)
end

-- Dash (Movement's Shift tap, seen as horizontal speed well past a sprint): a low burst with the body thrown forward,
-- both arms swept back and out, the legs held apart in a long stride. Degrees.
AnimSets.DASH = {
	minOver = 8, -- studs/s past the sprint speed that count as a dash
	lean = 34,
	arm = -55, -- both arms back
	armOut = 22,
	lead = 38, -- leading leg forward
	trail = -48,
	legOut = 3,
	blendIn = 0.06,
	blendOut = 0.2, -- seconds
}

-- Dash pose for the leading leg (1 = left): limbs and body lean (degrees forward).
function AnimSets.dash(lead: number): (Limbs, number)
	local c = AnimSets.DASH
	local back = CFrame.Angles(rad(AnimSets.LEG_LEAN_BACK * c.lean), 0, 0)
	local left = lead > 0
	local out, legOut = rad(c.armOut), rad(c.legOut)
	return {
		LeftHip = back * CFrame.Angles(rad(if left then c.lead else c.trail), 0, -legOut),
		RightHip = back * CFrame.Angles(rad(if left then c.trail else c.lead), 0, legOut),
		LeftShoulder = CFrame.Angles(rad(c.arm), 0, -out),
		RightShoulder = CFrame.Angles(rad(c.arm), 0, out),
	},
		c.lean
end

-- Double jump (seen as a sudden rise in mid-air): one forward somersault in a tuck. The spin eases in and out; the
-- tuck opens at both ends so the flip joins the air pose before and after it. Degrees, seconds.
AnimSets.FLIP = {
	duration = 0.5,
	minKick = 25, -- studs/s of upward speed gained in one frame; the speed after it must be upward by as much
	minAir = 0.1, -- seconds off the ground before a rise counts as a double jump
	legs = 95, -- legs come up in front of the body
	arms = 70, -- arms reach forward around the knees
	armOut = 18,
	edge = 0.15, -- share of the flip at each end that fades the tuck in and out
}

local function smooth(x: number): number
	x = clamp01(x)
	return x * x * (3 - 2 * x)
end

-- Flip at progress t (0..1): tuck limbs, the tuck's weight, and the spin (Root offset about the body's center).
function AnimSets.flip(t: number): (Limbs, number, CFrame)
	local c = AnimSets.FLIP
	t = clamp01(t)
	local weight = smooth(t / c.edge) * smooth((1 - t) / c.edge)
	local legs, arms, out = rad(c.legs), rad(c.arms), rad(c.armOut)
	return {
		LeftHip = CFrame.Angles(legs, 0, 0),
		RightHip = CFrame.Angles(legs, 0, 0),
		LeftShoulder = CFrame.Angles(arms, 0, -out),
		RightShoulder = CFrame.Angles(arms, 0, out),
	},
		weight,
		CFrame.Angles(-TAU * smooth(t), 0, 0)
end

-- Roll on a hard landing (roll.md): touching down from a long fall while moving turns into one forward roll over the
-- shoulder instead of the stiff landing. Tucked into a ball, the body drops toward the floor and turns once.
-- Degrees, studs, seconds.
AnimSets.ROLL = {
	duration = 0.55,
	minFall = 72, -- studs/s of fall speed at touchdown
	minSpeed = 6, -- studs/s of ground speed; a straight drop lands normally
	legs = 100,
	arms = 80,
	armOut = 12,
	drop = 1.6, -- how far the body's middle sinks at mid-roll (the ball rolls on the floor)
	edge = 0.12,
}

-- Roll at progress t (0..1): tuck limbs, the tuck's weight, and the Root offset (drop and one forward turn).
function AnimSets.roll(t: number): (Limbs, number, CFrame)
	local c = AnimSets.ROLL
	t = clamp01(t)
	local weight = smooth(t / c.edge) * smooth((1 - t) / c.edge)
	local legs, arms, out = rad(c.legs), rad(c.arms), rad(c.armOut)
	return {
		LeftHip = CFrame.Angles(legs, 0, 0),
		RightHip = CFrame.Angles(legs, 0, 0),
		LeftShoulder = CFrame.Angles(arms, 0, -out),
		RightShoulder = CFrame.Angles(arms, 0, out),
	},
		weight,
		CFrame.new(0, -c.drop * math.sin(math.pi * t), 0) * CFrame.Angles(-TAU * smooth(t), 0, 0)
end

-- Parkour poses (parkour.md); Client.Systems.Parkour moves the body, these only pose it.
-- Vault: a speed vault over the left hand. The left hand plants on the top, the right arm swings out for balance,
-- the knees come up and pass to the right side while the body tips over the planted hand. Degrees.
AnimSets.VAULT = {
	legs = 75,
	legSide = 25, -- feet swing out to the right
	plant = 65, -- left arm reaches forward and down to the top
	armOut = 70, -- right arm out to the side
	roll = -25, -- top of the body tips left, over the planted hand
	lean = 12,
	edgeIn = 0.15,
	edgeOut = 0.3,
}

-- Vault at progress t (0..1): limbs, weight, lean and roll.
function AnimSets.vault(t: number): (Limbs, number, number, number)
	local c = AnimSets.VAULT
	t = clamp01(t)
	local w = smooth(t / c.edgeIn) * smooth((1 - t) / c.edgeOut)
	local legs = CFrame.Angles(rad(c.legs), 0, rad(c.legSide))
	return {
		LeftHip = legs,
		RightHip = legs,
		LeftShoulder = CFrame.Angles(rad(c.plant), 0, 0),
		RightShoulder = CFrame.Angles(rad(20), 0, rad(c.armOut)),
	},
		w,
		c.lean,
		c.roll
end

-- Ledge climb: hang with both arms straight up on the edge, then pull up: the arms sweep down to push beside the
-- hips, the right knee comes up onto the top, the chest leans over the edge. Degrees.
AnimSets.LEDGE = {
	armsUp = 172,
	armsPush = -5,
	armOut = 10,
	hangLegs = 12,
	knee = 85, -- the right knee comes up onto the top mid-pull
	lean = 28, -- the chest goes over the edge
}

-- Ledge pose from the path (up, inward), both 0..1 as Shared.Parkour.ledgePath gives them: limbs, weight, lean.
function AnimSets.ledge(up: number, inward: number): (Limbs, number, number)
	local c = AnimSets.LEDGE
	up, inward = clamp01(up), clamp01(inward)
	local arms = rad(lerp(c.armsUp, c.armsPush, smooth(up)))
	local out = rad(c.armOut)
	local step = math.sin(math.pi * clamp01(up * 1.2)) -- the knee rises and settles again on the top
	return {
		LeftHip = CFrame.Angles(rad(c.hangLegs + 20 * step), 0, 0),
		RightHip = CFrame.Angles(rad(c.hangLegs + (c.knee - c.hangLegs) * step), 0, 0),
		LeftShoulder = CFrame.Angles(arms, 0, -out),
		RightShoulder = CFrame.Angles(arms, 0, out),
	},
		1 - smooth((inward - 0.7) / 0.3),
		c.lean * math.sin(math.pi * up * 0.5 + math.pi * 0.5 * inward)
end

-- Wall run: the sprint stride with the body tilted off the wall (feet toward it, head away), not flat on the wall.
AnimSets.WALLRUN = { tilt = 30, lean = 12 }

-- Wall run at stride phase `phase` with the wall on `side` (1 right, -1 left): limbs, lean and roll.
function AnimSets.wallRun(phase: number, side: number): (Limbs, number, number)
	local c = AnimSets.WALLRUN
	return AnimSets.limbs(phase, 1, Vector3.new(0, 0, -1)), c.lean, -side * c.tilt
end

-- Glide (Movement's third jump press, seen as a vertical speed held steady in the air: a slow fall or a windstream
-- lift): the body near level, arms spread wide like wings and swept a little back, legs together behind, a slow wing
-- sway. Degrees, seconds.
AnimSets.GLIDE = {
	sustain = 0.2, -- seconds of a held vertical speed in the air before the pose starts (gravity never holds it)
	lean = 62,
	armOut = 82,
	armBack = -12,
	legs = -8,
	sway = 6, -- body roll
	period = 2.4,
	blendIn = 0.25,
	blendOut = 0.2,
}

-- Glide pose at time t (seconds): limbs, body lean (degrees forward) and roll (degrees).
function AnimSets.glide(t: number): (Limbs, number, number)
	local c = AnimSets.GLIDE
	local wave = math.sin(TAU * t / c.period)
	local back = CFrame.Angles(rad(AnimSets.LEG_LEAN_BACK * c.lean + c.legs), 0, 0)
	local out = rad(c.armOut)
	local flap = rad(3 * wave)
	return {
		LeftHip = back * CFrame.Angles(0, 0, rad(-2)),
		RightHip = back * CFrame.Angles(0, 0, rad(2)),
		LeftShoulder = CFrame.Angles(rad(c.armBack), 0, -out - flap),
		RightShoulder = CFrame.Angles(rad(c.armBack), 0, out - flap),
	},
		c.lean,
		c.sway * wave
end

-- Crouch (C): the body drops and leans forward, legs apart front and back. Moving, the legs swing in short low steps.
-- R6 legs cannot bend, so each leg slides up into the hip by as much as it would sink below the floor: the feet stay
-- on the ground at every angle. Degrees and studs.
AnimSets.CROUCH = {
	drop = 0.8, -- body lowered
	lean = 18,
	stance = 52, -- each leg's angle from straight down when still (2 * cos(52) = 2 - 0.77: the feet just touch)
	swing = 40, -- legs swing about the stance angle while moving
	arms = 25, -- arms forward, ready
	armOut = 12,
	armSwing = 18,
	cycleLength = 6, -- studs per cycle
	blendIn = 0.15,
	blendOut = 0.2,
}

-- Lift (studs, >= 0) a straight R6 leg (2 studs) at angle deg from down needs so its foot stays on a floor drop
-- studs higher than the standing height.
function AnimSets.footLift(deg: number, drop: number): number
	return math.max(0, drop - (2 - 2 * math.cos(rad(deg))))
end

-- Crouch pose at a stride phase and move blend (0 still, 1 walking): limbs, body lean (degrees), drop (studs).
function AnimSets.crouch(phase: number, move: number): (Limbs, number, number)
	local c = AnimSets.CROUCH
	local wave = math.sin(TAU * phase) * clamp01(move)
	local still = 1 - clamp01(move)
	local back = AnimSets.LEG_LEAN_BACK * c.lean
	local function leg(side: number): CFrame
		local a = c.stance * side * still + c.swing * wave * side
		return CFrame.new(0, AnimSets.footLift(a, c.drop), 0) * CFrame.Angles(rad(back + a), 0, 0)
	end
	local out = rad(c.armOut)
	return {
		LeftHip = leg(1),
		RightHip = leg(-1),
		LeftShoulder = CFrame.Angles(rad(c.arms - c.armSwing * wave), 0, -out),
		RightShoulder = CFrame.Angles(rad(c.arms + c.armSwing * wave), 0, out),
	},
		c.lean,
		-c.drop
end

-- Feet on steps and slopes: a standing leg over higher ground slides up into the hip (a lower one hangs down a little)
-- so the foot meets the ground under it. Studs.
AnimSets.FEET = { up = 1.2, down = 0.5, omega = 18 }

-- Leg lift (studs) for ground rise studs above the floor under the body.
function AnimSets.feetLift(rise: number): number
	return math.clamp(rise, -AnimSets.FEET.down, AnimSets.FEET.up)
end

-- Root pose in HumanoidRootPart space: lean forward, roll right and twist left (degrees) about hip level, plus the
-- bounce.
function AnimSets.root(lean: number, roll: number, bob: number, twist: number?): CFrame
	local pivot = CFrame.new(0, -1, 0)
	local turn = CFrame.Angles(0, rad(twist or 0), 0)
	return CFrame.new(0, bob, 0) * pivot * CFrame.Angles(rad(-lean), 0, rad(-roll)) * turn * pivot:Inverse()
end

-- Head target (degrees, yaw > 0 = left, pitch > 0 = up) from a look vector in HumanoidRootPart space.
function AnimSets.look(dir: Vector3): (number, number)
	local h = AnimSets.HEAD
	local flat = math.sqrt(dir.X * dir.X + dir.Z * dir.Z)
	if flat < 1e-4 then
		return 0, 0
	end
	local yaw = math.deg(math.atan2(-dir.X, -dir.Z))
	local pitch = math.deg(math.atan2(dir.Y, flat))
	local fade = clamp01((h.fadeTo - math.abs(yaw)) / (h.fadeTo - h.fadeFrom))
	return math.clamp(yaw, -h.yaw, h.yaw) * fade, math.clamp(pitch, -h.pitch, h.pitch) * fade
end

-- Neck pose in Torso space: undoes the Root's turn so the head stays level, then turns to yaw/pitch (degrees).
function AnimSets.neck(root: CFrame, yaw: number, pitch: number): CFrame
	return root.Rotation:Inverse() * CFrame.Angles(0, rad(yaw), 0) * CFrame.Angles(rad(pitch), 0, 0)
end

-- A pose about the joint's pivot in Part0 space, as the joint's Transform (for any C0 rotation).
function AnimSets.toTransform(c0: CFrame, pose: CFrame): CFrame
	local r = c0.Rotation
	return r:Inverse() * pose * r
end

return AnimSets
