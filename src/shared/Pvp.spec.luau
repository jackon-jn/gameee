--!strict
-- Headless spec for Pvp (`lune run test`).
local HubLayout = require(script.Parent.HubLayout)
local Pvp = require(script.Parent.Pvp)
local WorldLayout = require(script.Parent.WorldLayout)

return function()
	local edge = HubLayout.HALF
	assert(Pvp.safe(Vector3.new(0, 40, 0)), "the plaza is safe")
	assert(Pvp.safe(Vector3.new(edge, 0, -edge)), "the corner of the hub is safe")
	assert(not Pvp.safe(Vector3.new(edge + 1, 0, 0)), "past the east edge is not")
	assert(not Pvp.safe(Vector3.new(0, 0, -edge - 1)), "past the north edge is not")
	assert(not Pvp.safe(Vector3.new(0, WorldLayout.UNDER_Y, 0)), "the Abyss under the hub is not")
	assert(Pvp.SHARE > 0 and Pvp.SHARE < 1, "players hurt players less than monsters do")
end
