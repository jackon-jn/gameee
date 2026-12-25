--!strict
-- Headless spec for the townsfolk data (`lune run test`).
local Journal = require(script.Parent.Journal)
local Townsfolk = require(script.Parent.Townsfolk)

return function()
	local sides: { [string]: boolean } = {}
	for _, side in Journal.SIDE do
		sides[side.id] = true
		assert(Townsfolk.BY_ID[side.id] ~= nil, `side request {side.id} has a person who gives it`)
	end
	for _, person in Townsfolk.PEOPLE do
		assert(sides[person.id], `{person.id} gives a Journal.SIDE request`)
		assert(person.name ~= "" and person.title ~= "", `{person.id} has a name and title`)
		for _, key in { "offer", "waiting", "ready", "thanks" } do
			local line = (person.lines :: any)[key]
			assert(type(line) == "string" and #line > 0 and #line <= 160, `{person.id}.{key} is a short line`)
		end
	end
	for id, person in Townsfolk.PASSERSBY do
		assert(person.id == id and Townsfolk.BY_ID[id] == nil, `{id} is one person`)
		assert(#person.chat > 0, `{id} has something to say`)
		for _, line in person.chat do
			assert(#line > 0 and #line <= 80, `{id} speaks short lines`)
		end
	end
	assert(Townsfolk.fill("{n} of {goal}, {gold} gold", 2.6, 3, 150) == "2 of 3, 150 gold", "fill")
	assert(Townsfolk.SERVER_RANGE > Townsfolk.TALK_RANGE, "server range has slack")
end
