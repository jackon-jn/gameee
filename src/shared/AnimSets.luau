--!strict
-- Character animation sets: set name -> Animate slot -> animation asset id. "Default" is the light, normal human set;
-- a class can get its own set later and only list the slots it changes. Move specs: docs/anims/<move>.md.
local AnimSets = {}

AnimSets.DEFAULT = "Default"

-- Slot names are the StringValue children of the default R15 Animate script (run, walk, idle, jump, fall, climb, swim,
-- swimidle). A slot left out keeps Roblox's default animation.
-- Jump and fall play Roblox's default idle clip underneath: the code poses the whole jump (airPose), and the default
-- fall clip (arms up, knees bent) would otherwise show through while the code blends back to the ground.
AnimSets.ROBLOX_IDLE = 507766388
AnimSets.SETS = {
	Default = {
		run = 133852943925131,
		jump = AnimSets.ROBLOX_IDLE,
		fall = AnimSets.ROBLOX_IDLE,
	},
} :: { [string]: { [string]: number } }

-- Ground speed (studs/s) at which a looping clip plays at speed 1. The client sets the playback rate to
-- groundSpeed / this, so the stride cadence follows how fast the character really moves.
AnimSets.CLIP_SPEED = {
	[133852943925131] = 22, -- Default run: one stride cycle is 0.83 s, so 0.75 s per cycle at WalkSpeed 24
} :: { [number]: number }

-- The run pose, built in code as one smooth cycle so no joint ever stops or jerks: every joint follows a sine wave
-- of the stride phase (0..1, one full cycle = two steps), and the right side is the left side half a cycle later, so
-- both sides match. Degrees and studs. Ranges come from the approved run (side-view reference: classic running
-- silhouette): thigh about 37 back and 47 forward, rear heel kicks up, arm about 22 forward and 64 back with the
-- elbow near 90, head level.
AnimSets.RUN = {
	cycleLength = 18, -- studs travelled per cycle: 0.75 s per cycle at WalkSpeed 24
	hip = { center = 5, swing = 42 },
	-- Knee fold peaks just after the thigh passes under the body going forward (lead 0.2 = 0.05 cycle after);
	-- sharp > 1 keeps the knee near straight for longer while the foot is on the ground.
	knee = { straight = 8, fold = 97, lead = 0.2, sharp = 2 },
	ankle = { center = 0, swing = 12 },
	shoulder = { center = -21, swing = 43 },
	elbow = { bend = 90, open = 0.2 },
	outward = 4,
	lean = { root = -2, waist = -6 },
	twist = { pelvis = 6, chest = 10 }, -- hips turn with the front leg, chest turns back against them
	bob = 0.06, -- body rises and drops twice per cycle, lowest when the legs pass each other
}

export type Angles = { x: number, y: number, z: number }

local TAU = 2 * math.pi

local function leg(pose: { [string]: Angles }, side: string, phase: number, out: number)
	local r = AnimSets.RUN
	local swing = math.sin(TAU * phase)
	local fold = (0.5 + 0.5 * math.sin(TAU * (phase + r.knee.lead))) ^ r.knee.sharp
	pose[side .. "Hip"] = { x = r.hip.center + r.hip.swing * swing, y = 0, z = 0 }
	pose[side .. "Knee"] = { x = -(r.knee.straight + r.knee.fold * fold), y = 0, z = 0 }
	pose[side .. "Ankle"] = { x = r.ankle.center + r.ankle.swing * swing, y = 0, z = 0 }
	-- This side's arm swings with the other leg: forward while this leg is back.
	local shoulder = r.shoulder.center - r.shoulder.swing * swing
	pose[side .. "Shoulder"] = { x = shoulder, y = 0, z = r.outward * out }
	pose[side .. "Elbow"] = { x = r.elbow.bend + r.elbow.open * shoulder, y = 0, z = 0 }
	pose[side .. "Wrist"] = { x = 0, y = 0, z = 0 }
end

-- Joint angles (degrees, x = pitch with + forward for hips, shoulders and ankles, - = bent for knees, + = bent for
-- elbows; y = yaw) at a stride phase, and the body's height offset in studs. Left leg is forward at phase 0.25.
function AnimSets.runPose(phase: number): ({ [string]: Angles }, number)
	local r = AnimSets.RUN
	local pose: { [string]: Angles } = {}
	leg(pose, "Left", phase, -1)
	leg(pose, "Right", phase + 0.5, 1)
	local twist = math.sin(TAU * phase)
	pose.Root = { x = r.lean.root, y = -r.twist.pelvis * twist, z = 0 }
	pose.Waist = { x = r.lean.waist, y = r.twist.chest * twist, z = 0 }
	return pose, -r.bob * math.cos(2 * TAU * phase)
end

-- The jump, posed in code like the run. In the air the pose follows vertical speed: rise (going up fast), apex (top),
-- fall (coming down fast). Speed goes through tanh, so the pose changes smoothly and never stops at the top. Left and
-- right are mirror images. On landing the knees bend to take the hit and come back up. Degrees and studs.
type Key = { hip: number, knee: number, ankle: number, shoulder: number, elbow: number, out: number, lean: number }
AnimSets.JUMP = {
	speed = 40, -- vertical speed (studs/s) that counts as "fast": the default jump leaves the ground at 50
	blend = 0.15, -- seconds to blend from the ground pose into the air pose, so the legs never snap
	blendOut = 0.25, -- seconds to blend back to the ground pose after touch-down
	rise = { hip = 32, knee = -62, ankle = -22, shoulder = 55, elbow = 55, out = 8, lean = -5 } :: Key,
	apex = { hip = 34, knee = -72, ankle = -15, shoulder = 45, elbow = 45, out = 18, lean = -3 } :: Key,
	fall = { hip = 14, knee = -24, ankle = 6, shoulder = 28, elbow = 28, out = 32, lean = 0 } :: Key,
	-- Landing: a touch-down kicks a "bend" spring that starts from rest, rises fast (the hit) and settles back by
	-- itself without wobbling; a bounce kicks it again instead of starting over, so the legs never jump.
	land = {
		hip = 42, -- thigh forward at a full bend (1); knee bends twice that, ankle the same, so the foot stays flat
		lean = -10,
		shoulder = 18,
		lightSpeed = 50, -- downward speed of a normal jump at touch-down: bend minDepth, spring lightOmega
		hardSpeed = 120, -- downward speed for a full bend and the slow spring hardOmega
		minDepth = 0.35,
		lightOmega = 20, -- spring rate (1/s): peak after 2/omega s (0.1 s), back under 10% after 7/omega s (0.35 s)
		hardOmega = 14, -- peak 0.14 s, settled 0.5 s after a long fall
		settle = 0.15, -- seconds in the air before a landing kicks with full strength (a tiny bounce barely kicks)
	},
	legLength = 1.93, -- thigh + shin of the default R15 character, to lower the body as the knees bend
}

-- Smoothstep: 0..1 to 0..1, slow at both ends, so a blend starts and ends without a jolt.
function AnimSets.ease(x: number): number
	local t = math.clamp(x, 0, 1)
	return t * t * (3 - 2 * t)
end

local function curve(s: number, a: number, b: number, c: number): number
	-- The smooth curve through rise (s = 1), apex (s = 0) and fall (s = -1).
	return b + s * (a - c) / 2 + s * s * ((a + c) / 2 - b)
end

-- Air pose at a vertical speed (studs/s, + = up). Same joint names and units as runPose.
function AnimSets.airPose(vy: number): { [string]: Angles }
	local jmp = AnimSets.JUMP
	local s = math.tanh(vy / jmp.speed)
	local r, a, f = jmp.rise, jmp.apex, jmp.fall
	local function v(key: string): number
		return curve(s, (r :: any)[key], (a :: any)[key], (f :: any)[key])
	end
	local pose: { [string]: Angles } = {}
	for _, side in { "Left", "Right" } do
		local out = if side == "Left" then -1 else 1
		local shoulder = v("shoulder")
		pose[side .. "Hip"] = { x = v("hip"), y = 0, z = 0 }
		pose[side .. "Knee"] = { x = v("knee"), y = 0, z = 0 }
		pose[side .. "Ankle"] = { x = v("ankle"), y = 0, z = 0 }
		pose[side .. "Shoulder"] = { x = shoulder, y = 0, z = v("out") * out }
		pose[side .. "Elbow"] = { x = v("elbow"), y = 0, z = 0 }
		pose[side .. "Wrist"] = { x = 0, y = 0, z = 0 }
	end
	pose.Root = { x = 0, y = 0, z = 0 }
	pose.Waist = { x = v("lean"), y = 0, z = 0 }
	return pose
end

-- Landing bend peak (0..1) and spring rate from the downward speed at touch-down (studs/s, + = down).
function AnimSets.landing(downSpeed: number): (number, number)
	local l = AnimSets.JUMP.land
	local k = math.clamp((downSpeed - l.lightSpeed) / (l.hardSpeed - l.lightSpeed), 0, 1)
	return l.minDepth + (1 - l.minDepth) * k, l.lightOmega + (l.hardOmega - l.lightOmega) * k
end

-- What to add to the spring's push (y) at touch-down so the bend, from rest, peaks at depth: the peak is 2/e^2 of it.
function AnimSets.landKick(depth: number): number
	return depth * math.exp(2) / 2
end

-- Moves the bend spring on by dt seconds: x = bend, v = its speed, y = the push from the landing, which fades at the
-- same rate omega. Exact solution (triple pole at -omega), so any frame rate gives the same smooth curve: the bend
-- starts with zero speed, peaks, and returns to 0 without going below it.
function AnimSets.landStep(x: number, v: number, y: number, omega: number, dt: number): (number, number, number)
	local decay = math.exp(-omega * dt)
	local b = v + omega * x
	local c = omega * omega * y / 2
	local nx = (x + b * dt + c * dt * dt) * decay
	local nv = (b + 2 * c * dt) * decay - omega * nx
	return nx, nv, y * decay
end

-- Landing bend as degrees added to the ground pose, and how far the body drops (studs), for a bend of 0..1.
function AnimSets.landPose(bend: number): ({ [string]: Angles }, number)
	local l = AnimSets.JUMP.land
	local b = math.clamp(bend, 0, 1)
	local hip = l.hip * b
	local pose: { [string]: Angles } = {}
	for _, side in { "Left", "Right" } do
		pose[side .. "Hip"] = { x = hip, y = 0, z = 0 }
		pose[side .. "Knee"] = { x = -2 * hip, y = 0, z = 0 }
		pose[side .. "Ankle"] = { x = hip, y = 0, z = 0 }
		pose[side .. "Shoulder"] = { x = l.shoulder * b, y = 0, z = 0 }
	end
	pose.Waist = { x = l.lean * b, y = 0, z = 0 }
	return pose, AnimSets.JUMP.legLength * (1 - math.cos(math.rad(hip)))
end

-- The id for one slot: the named set's own entry, else the Default set's, else nil (keep Roblox's default).
function AnimSets.idFor(setName: string?, slot: string): number?
	local set = setName and AnimSets.SETS[setName]
	return (set and set[slot]) or AnimSets.SETS[AnimSets.DEFAULT][slot]
end

-- Playback rate for a clip at a ground speed, or nil when the clip has no CLIP_SPEED (leave Animate's rate).
function AnimSets.playRate(id: number, groundSpeed: number): number?
	local clipSpeed = AnimSets.CLIP_SPEED[id]
	return clipSpeed and math.max(groundSpeed, 0) / clipSpeed
end

return AnimSets
