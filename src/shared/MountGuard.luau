--!strict
-- How the server judges a ride (docs/MVP-SPEC.md "Mount"). A rider's client moves the mount, so the server compares
-- where the rider is with what the mount's row can do. Pure: the Mount server feeds it positions and acts on the verdict.
-- shortcut: gliding level at a jump's height is not caught, add an air-time limit if anyone does it.
local MountConfig = require(script.Parent.MountConfig)
local SurfConfig = require(script.Parent.SurfConfig)

local MountGuard = {}

MountGuard.SLACK = 1.15 -- times the gallop
MountGuard.SPARE = 2 -- seconds of gallop saved up at most, so catching up after a network stall is not cheating
MountGuard.AFTER = 0.5 -- seconds of it left after being put back
MountGuard.RISE = 8 -- studs over a clean jump: a slope's bump, a short lift
MountGuard.STRIKES = 3 -- the mount is taken away at this many
MountGuard.FORGET = 30 -- seconds in order that clear them
local GRAVITY = 196.2

export type Track = {
	at: Vector3, -- where the rider last was in order
	footing: number, -- height of the last footing, or lower after a fall
	spare: number, -- studs that may still be covered
	strikes: number,
	calm: number, -- seconds since the last strike
}
-- "back" = put the rider back to `at`; "off" = take the mount away; "moved" = a teleport, which only ends the ride.
export type Verdict = "ok" | "back" | "off" | "moved"

function MountGuard.begin(row: MountConfig.Mount, at: Vector3): Track
	return { at = at, footing = at.Y, spare = row.gallop * MountGuard.SPARE, strikes = 0, calm = 0 }
end

-- `footed`: something carries the mount here (ground or a lift). `dt`: seconds since the last call.
function MountGuard.judge(track: Track, row: MountConfig.Mount, at: Vector3, footed: boolean, dt: number): Verdict
	local flat = Vector3.new(at.X - track.at.X, 0, at.Z - track.at.Z).Magnitude
	local spare = math.min(track.spare + row.gallop * MountGuard.SLACK * dt, row.gallop * MountGuard.SPARE)
	if flat > math.max(SurfConfig.TELEPORT_JUMP, spare) then
		return "moved"
	end
	local footing = if footed then at.Y else math.min(track.footing, at.Y)
	local ceiling = footing + row.jump ^ 2 / (2 * GRAVITY) + MountGuard.RISE
	if flat <= spare and at.Y <= ceiling then
		track.at = at
		track.footing = footing
		track.spare = spare - flat
		track.calm += dt
		if track.calm >= MountGuard.FORGET then
			track.strikes = 0
		end
		return "ok"
	end
	track.strikes += 1
	track.calm = 0
	track.spare = row.gallop * MountGuard.AFTER
	return if track.strikes >= MountGuard.STRIKES then "off" else "back"
end

return MountGuard
