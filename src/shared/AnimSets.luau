--!strict
-- Character animation sets: set name -> Animate slot -> animation asset id. "Default" is the light, normal human set;
-- a class can get its own set later and only list the slots it changes. Move specs: docs/anims/<move>.md.
local AnimSets = {}

AnimSets.DEFAULT = "Default"

-- Slot names are the StringValue children of the default R15 Animate script (run, walk, idle, jump, fall, climb, swim,
-- swimidle). A slot left out keeps Roblox's default animation.
AnimSets.SETS = {
	Default = {
		run = 124472170109130,
	},
} :: { [string]: { [string]: number } }

-- The id for one slot: the named set's own entry, else the Default set's, else nil (keep Roblox's default).
function AnimSets.idFor(setName: string?, slot: string): number?
	local set = setName and AnimSets.SETS[setName]
	return (set and set[slot]) or AnimSets.SETS[AnimSets.DEFAULT][slot]
end

return AnimSets
