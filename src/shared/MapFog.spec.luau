--!strict
-- Headless spec for MapFog (`lune run test`).
local MapFog = require(script.Parent.MapFog)
local WorldLayout = require(script.Parent.WorldLayout)

local CELL, HALF = MapFog.CELL, WorldLayout.HALF

return function()
	local blank = MapFog.blank()
	assert(MapFog.valid(blank) and not MapFog.near(blank, 0, 0), "a blank map is near nothing")

	-- Uncover the one cell that starts at the world's middle.
	local one = MapFog.reveal(blank, CELL / 2, CELL / 2, 1)
	assert(MapFog.near(one, CELL / 2, CELL / 2), "the found cell itself is near")
	assert(MapFog.near(one, -CELL / 2, CELL * 1.5), "a touching cell is near, corners included")
	assert(not MapFog.near(one, CELL * 2.5, CELL / 2), "two cells away is not near")

	local corner = MapFog.reveal(blank, HALF - CELL / 2, HALF - CELL / 2, 1)
	assert(MapFog.near(corner, HALF - 1, HALF - 1), "the last cell of the map works")
	assert(not MapFog.near(corner, -HALF, HALF - 1), "a row does not wrap round to the other side")
end
