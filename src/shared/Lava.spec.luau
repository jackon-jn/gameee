--!strict
-- Checks the Lava rules: sane numbers, and the box and disc tests on turned parts.
local Lava = require(script.Parent.Lava)

return function()
	assert(Lava.TICK > 0 and Lava.TICK <= 0.5, "TICK must be short enough to catch a step into lava")
	assert(Lava.DAMAGE_SHARE > 0 and 1 / Lava.DAMAGE_SHARE >= 3, "full health must last at least 3 s in lava")
	assert(Lava.BOUNCE_SPEED > 0 and Lava.BOUNCE_GAP >= Lava.TICK, "one hop at most per check")

	-- a 10 x 4 x 2 box turned 90 degrees about Y: its long side runs along world Z
	local box = CFrame.new(100, 10, 0) * CFrame.Angles(0, math.pi / 2, 0)
	local size = Vector3.new(10, 4, 2)
	assert(Lava.inside(box, size, false, Vector3.new(100, 10, 4.5)), "inside along the turned long side")
	assert(not Lava.inside(box, size, false, Vector3.new(104.5, 10, 0)), "outside across the turned short side")
	assert(not Lava.inside(box, size, false, Vector3.new(100, 12.5, 0)), "outside above the box")

	-- a disc of radius 20, 4 high, lying flat (its axis turned up)
	local disc = CFrame.new(0, 0, 0) * CFrame.Angles(0, 0, math.pi / 2)
	local dsize = Vector3.new(4, 40, 40)
	assert(Lava.inside(disc, dsize, true, Vector3.new(14, 1.5, 14)), "inside the disc at r 19.8")
	assert(not Lava.inside(disc, dsize, true, Vector3.new(15, 0, 15)), "outside the disc at r 21.2")
	assert(not Lava.inside(disc, dsize, true, Vector3.new(0, 2.5, 0)), "outside over the disc")
end
