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
