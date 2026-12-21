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
