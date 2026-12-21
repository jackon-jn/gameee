--!strict
-- Checks that every floor material finds sounds of every kind and that loudness follows speed.
local StepSounds = require(script.Parent.StepSounds)

return function()
	local kinds: { [string]: StepSounds.Kind } =
		{ step = StepSounds.step, land = StepSounds.land, jump = StepSounds.jump }
	for name, kind in kinds do
		for _, material in { "Grass", "Slate", "Marble", "Wood", "Sand", "Ice", "Ground", "Metal", "Cardboard" } do
			assert(#StepSounds.ids(kind, material) > 0, `{name} has a sound on {material}`)
		end
		assert(#kind.sounds.Bass > 0, `{name} has a bass layer`)
	end
	assert(
		StepSounds.set("Grass") == "Grass" and StepSounds.set("Cardboard") == "Concrete",
		"unknown floors sound like concrete"
	)
	assert(StepSounds.pace(0) == 0 and StepSounds.pace(16) == 1, "loudness follows speed")
	assert(StepSounds.pace(99) == StepSounds.pace(32), "and is capped")
end
