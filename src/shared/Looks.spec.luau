--!strict
-- Headless spec for Looks (`lune run test`).
local Looks = require(script.Parent.Looks)

return function()
	assert(Looks.valid(Looks.DEFAULT), "the default look exists")
	for _, kind in Looks.KINDS do
		local seen: { [string]: boolean } = {}
		for _, entry in (Looks :: any)[kind] do
			assert(entry.id ~= "" and not seen[entry.id], `{kind} ids are unique`)
			seen[entry.id] = true
		end
		local bad = table.clone(Looks.DEFAULT) :: any
		bad[kind] = "Nope"
		assert(not Looks.valid(bad), `an unknown {kind} is refused`)
		bad[kind] = nil
		assert(not Looks.valid(bad), `a missing {kind} is refused`)
	end
	assert(not Looks.valid(nil) and not Looks.valid("Sand"), "only a table is a look")
end
