--!strict
-- Checks the things at each village's meeting spot: three per village, short and visible, a new one each day.
local MeetingThings = require(script.Parent.MeetingThings)
local Villages = require(script.Parent.Villages)

return function()
	for id in Villages do
		local things = MeetingThings.BY_VILLAGE[id]
		assert(things and #things == 3, `{id} has three things`)
		for _, thing in things do
			assert(#thing.line <= 80 and #thing.pieces > 0, `{thing.name} is short and can be seen`)
		end
	end
	assert(MeetingThings.index(0, 3) == 1 and MeetingThings.index(1200, 3) == 2, "a new thing each day")
	assert(MeetingThings.index(3600, 3) == 1, "and round again")
end
