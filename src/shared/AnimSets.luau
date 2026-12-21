--!strict
-- Character animation sets: set name -> Animate slot -> animation asset id. "Default" is the light, normal human set;
-- a class can get its own set later and only list the slots it changes. Move specs: docs/anims/<move>.md.
local AnimSets = {}

AnimSets.DEFAULT = "Default"

-- Slot names are the StringValue children of the default R15 Animate script (run, walk, idle, jump, fall, climb, swim,
-- swimidle). A slot left out keeps Roblox's default animation.
AnimSets.SETS = {
	Default = {
		run = 133852943925131,
	},
} :: { [string]: { [string]: number } }

-- Ground speed (studs/s) at which a looping clip plays at speed 1. The client sets the playback rate to
-- groundSpeed / this, so the stride cadence follows how fast the character really moves.
AnimSets.CLIP_SPEED = {
	[133852943925131] = 22, -- Default run: one stride cycle is 0.83 s, so 0.75 s per cycle at WalkSpeed 24
} :: { [number]: number }

-- Constant body turn (degrees, Root joint yaw averaged over a cycle) that a clip holds the whole time. The client takes
-- it out so the run looks the same from both sides; the clip's small twist around that average stays.
AnimSets.ROOT_YAW = {
	[133852943925131] = -17.8, -- Default run: chest turned about 18 degrees to the right for the whole run
} :: { [number]: number }

-- Run arms, driven in code from the opposite hip so each arm swings with the other leg (left arm forward with the
-- right knee). Degrees. hipMean is the run clip's mean hip pitch; the arm reaches about 22 forward and 65 back, so
-- the hand ends behind the body (side-view reference: classic running silhouette). The elbow stays bent near 90.
AnimSets.RUN_ARMS = {
	hipMean = 13.7,
	gain = 1.85,
	center = -18,
	elbow = 90,
	elbowGain = 0.2,
	outward = 4,
}

-- Run legs: the clip's stride is short (thigh only 7 back), so the hip swing is widened around the clip's mean to
-- about 31 back and 51 forward, and the knee fold is deepened so the rear heel kicks up.
AnimSets.RUN_LEGS = {
	center = 10,
	gain = 2.0,
	kneeGain = 1.25,
}

-- Hip pitch and knee bend (degrees) for a leg, from the clip's own hip and knee pitch.
function AnimSets.runLeg(hipPitch: number, kneePitch: number): (number, number)
	local l = AnimSets.RUN_LEGS
	return l.center + l.gain * (hipPitch - AnimSets.RUN_ARMS.hipMean), kneePitch * l.kneeGain
end

-- Shoulder pitch and elbow bend (degrees, + = forward) for an arm, from the opposite hip's pitch in degrees.
function AnimSets.runArm(oppositeHipPitch: number): (number, number)
	local a = AnimSets.RUN_ARMS
	local shoulder = a.center + a.gain * (oppositeHipPitch - a.hipMean)
	return shoulder, a.elbow + a.elbowGain * shoulder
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
