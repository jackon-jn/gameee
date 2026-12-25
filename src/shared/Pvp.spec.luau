--!strict
-- Headless spec for Pvp (`lune run test`).
local CapitalLayout = require(script.Parent.CapitalLayout)
local HubLayout = require(script.Parent.HubLayout)
local Pvp = require(script.Parent.Pvp)
local WorldLayout = require(script.Parent.WorldLayout)

return function()
	local at, radius = HubLayout.ARRIVAL.at, HubLayout.ARRIVAL.radius
	for _, pad in CapitalLayout.SPAWN.pads do
		assert(Pvp.safe(Vector3.new(pad.X, 43, pad.Y)), "every arrival pad is safe")
	end
	assert(not Pvp.safe(Vector3.new(at.X + radius + 1, 43, at.Y)), "past the edge is not")
	assert(not Pvp.safe(Vector3.new(0, 40, 0)), "players can fight on the plaza")
	assert(not Pvp.safe(Vector3.new(at.X, WorldLayout.UNDER_Y, at.Y)), "the Abyss under the hub is not safe")
	local hill = HubLayout.HILL
	assert(Pvp.safe(Vector3.new(hill.at.X, 100, hill.at.Y)), "the first-arrival hill is safe")
	assert(not Pvp.safe(Vector3.new(hill.at.X + hill.radius + 1, 100, hill.at.Y)), "past the hill is not")
	assert(Pvp.SHARE > 0 and Pvp.SHARE < 1, "players hurt players less than monsters do")
end
