--!strict
-- Headless spec for ImpactConfig (`lune run test`).
local C = require(script.Parent.ImpactConfig)

return function()
	for _, stop in { C.PARRY_STOP, C.DODGE_STOP } do
		assert(stop >= 0.04 and stop <= 0.06, "hit-stop in 0.04..0.06")
	end
	assert(C.GAP >= 0.4, "no more than 3 flashes a second")
	assert(C.STREAKS.touch < C.STREAKS.full, "phones draw fewer streaks")
	assert(C.AFTERIMAGE.count <= C.STREAKS.touch, "the dodge reuses the streak pool")
	assert(C.STREAK.life[1] <= C.STREAK.life[2], "life range")
	assert(C.RING.from < C.RING.to and C.RING.to + 2 * C.RING.split <= C.CANVAS, "rings fit the canvas")
	assert(C.STREAK.to * 2 + C.STREAK.length <= C.CANVAS, "streaks fit the canvas")
end
