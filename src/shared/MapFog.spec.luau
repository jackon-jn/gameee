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

	-- A saved map survives a change of the world's size: a walk from the hub to the south beach and one far corner.
	assert(HALF * 2 % CELL == 0, "the cells fill the world exactly, so the grid lies round its middle")
	local N = MapFog.N
	local walked = blank
	for z = 0, 3800, 200 do
		walked = MapFog.reveal(walked, 300, z)
	end
	walked = MapFog.reveal(walked, -HALF, -HALF)
	-- the explored cells as world points, for a map of any size
	local function places(s: string): string
		local side = math.sqrt(#s)
		local list = {}
		for i = 1, #s do
			if string.byte(s, i) == 49 then
				local x = ((i - 1) % side + 0.5 - side / 2) * CELL
				local z = ((i - 1) // side + 0.5 - side / 2) * CELL
				table.insert(list, `{x},{z}`)
			end
		end
		return table.concat(list, " ")
	end
	assert(MapFog.fit(walked) == walked, "a map of this size is left alone")
	local bigger = MapFog.fit(walked, N * 2) :: string
	assert(#bigger == (N * 2) ^ 2 and places(bigger) == places(walked), "a bigger world keeps every explored cell")
	assert(MapFog.fit(bigger) == walked, "and a server of the old size reads it back unchanged")
	local odd = MapFog.fit(one, N + 1) :: string
	assert(select(2, string.gsub(odd, "1", "")) == 4, "half a cell off: all four cells it touches are explored")
	for _, broken in { "", "01", "012", "0x10", 7, true, {} } :: { any } do
		assert(MapFog.fit(broken) == nil, "what is no map is refused")
	end
	assert(MapFog.fit(nil) == nil, "a new player has none")
end
