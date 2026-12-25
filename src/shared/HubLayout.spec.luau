--!strict
-- Headless spec for the arrival shot (`lune run test`): the tilt worked out for the tower's top puts it in the frame.
local HubLayout = require(script.Parent.HubLayout)

return function()
	local shot = HubLayout.REVEAL
	local half = math.tan(math.rad(shot.fov / 2))
	for _, case in { { 985, 5179 }, { 985, 1620 }, { 600, 900 } } do
		local forward, rise = case[1], case[2]
		local tilt = HubLayout.revealTilt(forward, rise, shot.fov, shot.air)
		-- where the point lands: 1 is the top edge, -1 the bottom one
		local y = math.tan(math.atan2(rise, forward) - math.rad(tilt)) / half
		assert(math.abs((1 - y) / 2 - shot.air) < 1e-6, `the top of {rise} up shows {(1 - y) / 2} below the edge`)
		assert(tilt > shot.low, "beat 2 comes down")
	end
end
