--!strict
-- Headless spec for Looks (`lune run test`).
local Looks = require(script.Parent.Looks)

return function()
	assert(#Looks.KINDS == 14, "14 kinds")
	assert(Looks.valid(Looks.DEFAULT), "the default look exists")
	for _, kind in Looks.KINDS do
		local seen: { [string]: boolean } = {}
		local options = Looks.LISTS[kind]
		for index, entry in options do
			assert(not seen[entry.id], `{kind} ids are unique`)
			assert(entry.id ~= "" or (index == 1 and (kind == "first" or kind == "last")), `{kind} has a blank id`)
			assert(type(entry.name) == "string", `{kind} {entry.id} has a name`)
			seen[entry.id] = true
		end
		local bad = table.clone(Looks.DEFAULT) :: any
		bad[kind] = "Nope"
		assert(not Looks.valid(bad), `an unknown {kind} is refused`)
		bad[kind] = 5
		assert(not Looks.valid(bad), `a number {kind} is refused`)
		bad[kind] = nil
		assert(not Looks.valid(bad), `a missing {kind} is refused`)
	end
	assert(not Looks.valid(nil) and not Looks.valid("Sand") and not Looks.valid(5), "only a table is a look")

	-- Fails until every image is uploaded and its id is in ART (Looks.luau).
	for _, kind in { "eyes", "mouth", "mark", "shirt", "trousers" } do
		for _, entry in Looks.LISTS[kind] do
			if kind ~= "mark" or entry.id ~= "None" then
				assert(string.match(entry.image or "", "^rbxassetid://%d+$"), `{kind} {entry.id} needs an image id`)
			end
		end
	end

	local fixed =
		Looks.clean({ skin = "Ebony", eyes = "Nope", mouth = 5, first = "Wren", last = "Runewell", extra = 1 })
	assert(fixed.skin == "Ebony" and fixed.first == "Wren" and fixed.last == "Runewell", "good kinds are kept")
	assert(fixed.eyes == "Calm" and fixed.mouth == "Level" and fixed.hair == "Messy", "bad and missing become defaults")
	assert((fixed :: any).extra == nil and Looks.valid(fixed), "extra keys are dropped")
	assert(Looks.valid(Looks.clean(nil)) and Looks.valid(Looks.clean("x")), "junk becomes the default look")
	assert(Looks.clean(Looks.DEFAULT) ~= Looks.DEFAULT, "a copy")

	assert(Looks.fullName(Looks.DEFAULT) == "", "no name chosen")
	assert(Looks.fullName(Looks.clean({ first = "Wren" })) == "", "half a name is none")
	assert(Looks.fullName(Looks.clean({ first = "Wren", last = "Runewell" })) == "Wren Runewell", "first and last")
	assert(#Looks.LISTS.first == 25 and #Looks.LISTS.last == 25, "24 names and the blank")
end
