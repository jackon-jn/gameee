--!strict
-- Headless spec for the mount's numbers (`lune run test`).
local MountConfig = require(script.Parent.MountConfig)
local SurfConfig = require(script.Parent.SurfConfig)

return function()
	assert(MountConfig.TROT < MountConfig.GALLOP, "a gallop is faster than a trot")
	assert(MountConfig.GALLOP < SurfConfig.SPEED, "sword surfing stays the fastest way over open land")
	assert(MountConfig.SERVER_RANGE > MountConfig.RIDE_RANGE, "the server forgives a little")
	assert(MountConfig.CALL_AHEAD < MountConfig.RIDE_RANGE, "a called stag is within reach of its prompt")
	local speed = 0
	for _ = 1, 600 do
		speed = MountConfig.nextSpeed(speed, MountConfig.topSpeed(true), 1 / 60)
	end
	assert(speed == MountConfig.GALLOP, "reaches the gallop and stays there")
	assert(MountConfig.nextSpeed(speed, 0, 10) == 0, "stops at zero, not below")
	assert(MountConfig.maxTurn(MountConfig.GALLOP, 1) < MountConfig.maxTurn(0, 1), "turns wider at speed")
	assert(MountConfig.maxTurn(MountConfig.GALLOP * 3, 1) > 0, "always turns a little")
end
