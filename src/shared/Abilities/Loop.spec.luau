--!strict
-- A run that meets itself closes; what lies inside is found; a straight run never closes.
local Loop = require(script.Parent.Loop)

local function p(x: number, z: number): Vector3
	return Vector3.new(x, 0, z)
end

return function()
	local run = { p(-9, 0), p(0, 0), p(10, 0), p(20, 0), p(20, 10), p(20, 20), p(10, 20), p(0, 20), p(0, 10), p(0, 1) }
	local loop = Loop.closed(run, 2, 3)
	assert(loop, "a square run closes")
	assert(Loop.inside(loop, p(10, 10)), "the middle is inside")
	assert(not Loop.inside(loop, p(30, 10)), "beside it is outside")
	assert(not Loop.inside(loop, p(-6, 0)), "the tail is outside")
	local middle, around = Loop.measure(loop)
	assert((middle - p(10, 10)).Magnitude < 4, "the middle of the loop")
	assert(around > 70 and around < 90, `about 80 around, not {around}`)
	assert(not Loop.closed({ p(0, 0), p(5, 0), p(10, 0), p(15, 0), p(20, 0) }, 2, 3), "a straight run stays open")
	assert(math.abs(Loop.near(p(0, 0), p(10, 0), p(5, 4)) - 4) < 0.01, "distance to a stretch")
	assert(math.abs(Loop.near(p(0, 0), p(0, 0), p(3, 4)) - 5) < 0.01, "distance to a point")
end
