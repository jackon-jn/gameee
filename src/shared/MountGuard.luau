--!strict
-- How the server judges a ride (docs/MVP-SPEC.md "Mount"). A rider's client moves the mount, so the server compares
-- where the rider is with what the mount's row can do. Pure: the Mount server feeds it positions and acts on the verdict.
-- shortcut: gliding level at a jump's height is not caught, add an air-time limit if anyone does it.
local MountConfig = require(script.Parent.MountConfig)
local SurfConfig = require(script.Parent.SurfConfig)

local MountGuard = {}

MountGuard.LOOK = 0.25 -- seconds between the server's looks at a rider
MountGuard.SLACK = 1.15 -- times the gallop
MountGuard.SPARE = 2 -- seconds of gallop saved up at most, so catching up after a network stall is not cheating
MountGuard.AFTER = 0.5 -- seconds of it left after being put back
MountGuard.RISE = 8 -- studs over the highest honest flight: a bump, a short lift
MountGuard.STRIKES = 3 -- the mount is taken away at this many
MountGuard.DRY = 2 -- seconds a sea mount may be out of the water: its highest leap takes less than one
MountGuard.FORGET = 30 -- seconds of riding in order that clear them
local GRAVITY = 196.2

export type Track = {
	at: Vector3, -- where the rider last was in order
	footing: number, -- height of the last footing, or lower after a fall
	spare: number, -- studs that may still be covered
	strikes: number,
	calm: number, -- seconds since the last strike
	dry: number, -- seconds since the last footing
}
-- "back" = put the rider back to `at`; "off" = take the mount away; "moved" = a teleport, or a sea mount
-- on land, which only ends the ride.
export type Verdict = "ok" | "back" | "off" | "moved"

-- `last`: the rider's ride before this one. Getting off and on wipes no strike, unless the mount was taken for them.
function MountGuard.begin(row: MountConfig.Mount, at: Vector3, last: Track?): Track
	local track = { at = at, footing = at.Y, spare = row.gallop * MountGuard.SPARE, strikes = 0, calm = 0, dry = 0 }
	if last and last.strikes < MountGuard.STRIKES then
		track.spare, track.strikes, track.calm = last.spare, last.strikes, last.calm
	end
	return track
end

-- Studs a mount can get over its last footing. On land: up the steepest ground until the next look, then off its crest
-- at that speed, or at a jump's if that is more. At sea: a leap.
local function reach(row: MountConfig.Mount): number
	local steepest = math.sqrt(1 - MountConfig.STEEP ^ 2) / MountConfig.STEEP
	local launch = if row.kind == "Water" then row.jump else math.max(row.jump, row.gallop * steepest)
	return launch * MountGuard.LOOK + launch ^ 2 / (2 * GRAVITY) + MountGuard.RISE
end

-- `footed`: something carries the mount here (ground or a lift, water for a sea mount). `dt`: seconds since the last call.
function MountGuard.judge(track: Track, row: MountConfig.Mount, at: Vector3, footed: boolean, dt: number): Verdict
	local flat = Vector3.new(at.X - track.at.X, 0, at.Z - track.at.Z).Magnitude
	local spare = math.min(track.spare + row.gallop * MountGuard.SLACK * dt, row.gallop * MountGuard.SPARE)
	if flat > math.max(SurfConfig.TELEPORT_JUMP, spare) then
		return "moved"
	end
	track.dry = if footed then 0 else track.dry + dt
	if row.kind == "Water" and track.dry > MountGuard.DRY then
		return "moved"
	end
	local footing = if footed then at.Y else math.min(track.footing, at.Y)
	if flat <= spare and at.Y <= footing + reach(row) then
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
