--!strict
-- R6 movement poses built in code: swim, dash, flip, ledge and wall run, plus the shared pose helpers (specs:
-- docs/anims/climb-swim.md, moves.md, parkour.md). Idle, walk, run, jump, fall, landing, crouch and climb are keyframed
-- clips in Shared.MoveAnims. Pure functions of phases, blends and velocities; Client.Systems.CharacterAnims writes them
-- into the Motor6D joints each frame.
-- Every pose is a CFrame in its joint's Part0 space (Torso, or HumanoidRootPart for the Root), about the joint's pivot;
-- AnimSets.toTransform turns it into the joint's Transform. Space: X right, Y up, -Z forward.
local MoveAnims = require(script.Parent.MoveAnims)
local MovementConfig = require(script.Parent.MovementConfig)

local AnimSets = {}

local TAU = 2 * math.pi
local rad = math.rad

-- Studs per stride cycle (two steps) at BaseSpeed 16. The sprint gives the pack's 0.49 s cycle at full sprint speed.
AnimSets.STRIDE = { walk = 10, sprint = 11.3, crouch = 8 }
-- Share of the body lean the legs take back, so the feet stay under the body.
AnimSets.LEG_LEAN_BACK = 0.7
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
	return clamp01((speed / base - 1) / (MovementConfig.SPRINT_MULT - 1))
end

-- Studs per stride cycle; cadence stays the same at any BaseSpeed.
function AnimSets.cycleLength(sprint: number, base: number): number
	return lerp(AnimSets.STRIDE.walk, AnimSets.STRIDE.sprint, sprint) * math.max(base, 1) / 16
end

export type Limbs = {
	LeftHip: CFrame,
	RightHip: CFrame,
	LeftShoulder: CFrame,
	RightShoulder: CFrame,
}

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

-- Dash (Movement's Shift tap, seen as horizontal speed well past a sprint): one kick, MoveAnims.kick. Seconds.
AnimSets.DASH = {
	minOver = 8, -- studs/s past the sprint speed that count as a dash
	kickAt = 0.09, -- the leg is out
	blendIn = 0.05,
	blendOut = 0.2,
}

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

-- Parkour poses (parkour.md); Client.Systems.Parkour moves the body, these only pose it.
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

-- Wall run: the run clip's stride with the body tilted off the wall (feet toward it, head away), not flat on the wall.
AnimSets.WALLRUN = { tilt = 30, lean = 12 }

-- Wall run at stride phase `phase` with the wall on `side` (1 right, -1 left): limbs, lean and roll.
function AnimSets.wallRun(phase: number, side: number): (Limbs, number, number)
	local c = AnimSets.WALLRUN
	local run = MoveAnims.stride("run", phase)
	return {
		LeftHip = run.LeftHip :: CFrame,
		RightHip = run.RightHip :: CFrame,
		LeftShoulder = run.LeftShoulder :: CFrame,
		RightShoulder = run.RightShoulder :: CFrame,
	},
		c.lean,
		-side * c.tilt
end

-- Carried by the sand of a Sun Spear (docs/anims/sunspear.md): upright and calm over a disc of sand while it stands,
-- leaning into its way with trailing legs while it glides. Degrees, studs, seconds.
AnimSets.HOVER = {
	low = 1.3, -- how high the sand holds the body
	lift = 1.9, -- and once the staff is full
	bob = 0.07,
	breath = 3.4, -- seconds of one rise and fall
	lean = 14, -- into the way it glides
	sprint = 8, -- more at a sprint
	knee = 0.25, -- the left leg is drawn up
}

-- Hover at time `t`, gliding `side` (right) and `ahead` (each -1..1, a share of the normal speed), `sprint` 0..1: limbs
-- and body, without the lift.
function AnimSets.hover(t: number, side: number, ahead: number, sprint: number): (Limbs, CFrame)
	local c = AnimSets.HOVER
	local moving = math.min(math.sqrt(side * side + ahead * ahead), 1)
	local still = 1 - moving
	local wave = math.sin(TAU * t / c.breath)
	local late = math.sin(TAU * t / c.breath - 0.9) -- the legs follow the body
	local lean = c.lean + c.sprint * clamp01(sprint)
	local trail, swing = lean * ahead, lean * side
	local function leg(rest: number, more: number, knee: number, sway: number): CFrame
		return CFrame.new(0, knee, 0)
			* CFrame.Angles(rad(rest * still - more * trail + 2.5 * late * sway), 0, rad(-0.7 * swing))
	end
	return {
		LeftHip = leg(14, 0.5, c.knee, 1),
		RightHip = leg(-10, 1.7, 0, -0.7),
		LeftShoulder = CFrame.Angles(rad(-12 - 1.8 * trail + 3 * late), 0, rad(-9)),
		RightShoulder = CFrame.Angles(rad(28 + 14 * still), 0, rad(6)),
	},
		AnimSets.root(3 * still + trail, 0.7 * swing, c.bob * wave)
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
