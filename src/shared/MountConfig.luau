--!strict
-- The rune stag as a mount: speeds, distances and the seat (docs/MVP-SPEC.md "Mount"). Pure: the server decides with
-- it and the client rides and draws with it.
local MountConfig = {}

MountConfig.TROT = 30 -- studs a second (a runner outside the hub does 16 to 26)
MountConfig.GALLOP = 52 -- a little under sword surfing (SurfConfig.SPEED), which cannot be used in the hub
MountConfig.ACCEL = 40 -- studs a second, each second
MountConfig.TURN_RATE = 2.6 -- radians a second at a trot
MountConfig.GALLOP_TURN = 0.6 -- share of that turn rate at a full gallop
MountConfig.JUMP_SPEED = 54 -- upward studs a second: clears about 7 studs under normal gravity, over a player's own jump
MountConfig.STEEP = 0.55 -- ground whose normal points up less than this is a wall
MountConfig.SEAT_HEIGHT = 5.2 -- studs from the ground to the rider's root (client seats the legs on the back)
MountConfig.FOV_ADD = 8 -- at a full gallop
MountConfig.STREAK_FROM = 0.85 -- share of the gallop speed at which wind streaks show

MountConfig.CALL_COOLDOWN = 3 -- seconds between calls
MountConfig.CALL_AHEAD = 8 -- studs beside the caller where the stag appears
MountConfig.WAIT_TIME = 60 -- seconds a called stag waits before it leaves
MountConfig.LEASH = 120 -- studs from its caller at which it leaves
MountConfig.RIDE_RANGE = 10 -- studs: the Ride prompt's reach
MountConfig.SERVER_RANGE = 16 -- what the server accepts (prompt reach + slack)
MountConfig.DRAW_RANGE = 350 -- studs from the camera within which other riders' stags are drawn

function MountConfig.topSpeed(gallop: boolean): number
	return if gallop then MountConfig.GALLOP else MountConfig.TROT
end

-- Speed after `dt` seconds toward `target`, never past it. Stopping is twice as quick as speeding up.
function MountConfig.nextSpeed(speed: number, target: number, dt: number): number
	if speed < target then
		return math.min(target, speed + MountConfig.ACCEL * dt)
	end
	return math.max(target, speed - MountConfig.ACCEL * 2 * dt)
end

-- How far the stag can turn in `dt` seconds: less the faster it goes.
function MountConfig.maxTurn(speed: number, dt: number): number
	local share = math.clamp(speed / MountConfig.GALLOP, 0, 1)
	return MountConfig.TURN_RATE * (1 - (1 - MountConfig.GALLOP_TURN) * share) * dt
end

return MountConfig
