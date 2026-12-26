--!strict
-- Headless spec for the server's check on a ride (`lune run test`).
local MountConfig = require(script.Parent.MountConfig)
local MountGuard = require(script.Parent.MountGuard)

local STAG = MountConfig.MOUNTS.Stag
local SHARK = MountConfig.MOUNTS.Shark
local TICK = 0.25

return function()
	local function fresh(): MountGuard.Track
		return MountGuard.begin(STAG, Vector3.zero)
	end
	-- Rides `seconds` at `speed` along x; the first verdict that is not "ok", else "ok".
	local function ride(track: MountGuard.Track, speed: number, seconds: number): MountGuard.Verdict
		local x = track.at.X
		for _ = 1, seconds / TICK do
			x += speed * TICK
			local verdict: MountGuard.Verdict = MountGuard.judge(track, STAG, Vector3.new(x, 0, 0), true, TICK)
			if verdict ~= "ok" then
				return verdict
			end
		end
		return "ok"
	end

	assert(ride(fresh(), STAG.gallop, 600) == "ok", "a gallop is never cheating")

	local stalled = fresh()
	ride(stalled, STAG.gallop, 20)
	assert(ride(stalled, 0, 1.5) == "ok", "a stall")
	local caughtUp = stalled.at + Vector3.new(STAG.gallop * 1.5, 0, 0)
	assert(MountGuard.judge(stalled, STAG, caughtUp, true, TICK) == "ok", "catching up after it is not cheating")

	-- Three studs a frame: put back twice, then the mount is gone, within a few seconds.
	local cheat = fresh()
	assert(ride(cheat, 180, 5) == "back" and cheat.at.X < 200, "too fast is put back")
	assert(ride(cheat, 180, 5) == "back", "and again")
	assert(ride(cheat, 180, 5) == "off", "the third time loses the mount")
	-- Getting off and on again wipes nothing.
	local first = fresh()
	assert(ride(first, 180, 5) == "back", "put back on the first ride")
	local second = MountGuard.begin(STAG, first.at, first)
	assert(ride(second, 180, 5) == "back", "and on the second")
	local third = MountGuard.begin(STAG, second.at, second)
	assert(ride(third, 180, 5) == "off", "the third strike counts all of them")
	assert(MountGuard.begin(STAG, third.at, third).strikes == 0, "a mount that was taken away comes back clean")
	local hopper = fresh()
	assert(MountGuard.judge(hopper, STAG, Vector3.new(100, 0, 0), true, TICK) == "ok", "a leap from what was saved up")
	local after = MountGuard.begin(STAG, hopper.at, hopper)
	assert(MountGuard.judge(after, STAG, Vector3.new(150, 0, 0), true, TICK) == "back", "is not saved up again")
	-- Only a little too fast is caught as well, and an hour ago does not count.
	local sly = fresh()
	assert(ride(sly, STAG.gallop * 1.3, 60) == "back", "a little too fast, for long")
	assert(ride(sly, STAG.gallop, MountGuard.FORGET) == "ok" and ride(sly, 180, 5) == "back", "one strike")
	assert(sly.strikes == 1, "the old one is forgotten")

	assert(MountGuard.judge(fresh(), STAG, Vector3.new(4000, 0, 0), true, TICK) == "moved", "a teleport")
	assert(MountGuard.judge(fresh(), STAG, Vector3.new(0 / 0, 0, 0), true, TICK) == "back", "not a number")
	-- Fast enough to look like a teleport once put back: the strike stands, and the server takes the mount for it.
	local racer = fresh()
	assert(ride(racer, 180, 5) == "back", "put back")
	assert(MountGuard.judge(racer, STAG, racer.at + Vector3.new(180, 0, 0), true, 1) == "moved", "and off again")
	assert(racer.strikes == 1, "known as a cheat")

	local jump = fresh()
	assert(MountGuard.judge(jump, STAG, Vector3.new(5, 7, 0), false, TICK) == "ok", "a jump")
	assert(MountGuard.judge(jump, STAG, Vector3.new(10, 60, 0), false, TICK) == "back", "climbing the air")
	-- Up the steepest ground a mount climbs, and off its crest right after a look.
	local crest, rise = fresh(), STAG.gallop * math.tan(math.acos(MountConfig.STEEP))
	for look = 1, 6 do
		local flown = (look - 1) * TICK
		local at = Vector3.new(STAG.gallop * look * TICK, rise * TICK + rise * flown - 98.1 * flown ^ 2, 0)
		assert(MountGuard.judge(crest, STAG, at, false, TICK) == "ok", "thrown off a steep crest")
	end
	local lift = fresh()
	assert(MountGuard.judge(lift, STAG, Vector3.new(0, 70, 0), true, TICK) == "ok", "a lift carries the mount")
	assert(MountGuard.judge(lift, STAG, Vector3.new(0, -500, 0), false, 3) == "ok", "a long fall")
	assert(MountGuard.judge(lift, STAG, Vector3.new(0, -400, 0), false, 1) == "back", "no flying back up")

	-- At sea.
	local function launch(): MountGuard.Track
		return MountGuard.begin(SHARK, Vector3.zero)
	end
	local diver = launch()
	assert(MountGuard.judge(diver, SHARK, Vector3.new(0, -200, 0), true, 6) == "ok", "a dive")
	assert(MountGuard.judge(diver, SHARK, Vector3.new(0, 0, 0), true, 6) == "ok", "and back up")
	local top = SHARK.jump ^ 2 / (2 * 196.2)
	assert(MountGuard.judge(diver, SHARK, Vector3.new(15, top, 0), false, TICK) == "ok", "a leap")
	assert(MountGuard.judge(diver, SHARK, Vector3.new(30, top * 4, 0), false, TICK) == "back", "climbing the air")
	local beached, verdict = launch(), "ok" :: MountGuard.Verdict
	for look = 1, MountGuard.DRY / TICK + 1 do
		assert(verdict == "ok", "still a leap")
		verdict = MountGuard.judge(beached, SHARK, Vector3.new(SHARK.gallop * look * TICK, 0, 0), false, TICK)
	end
	assert(verdict == "moved", "no riding a shark over land")
	assert(MountGuard.DRY > 2 * SHARK.jump / 196.2, "a whole leap fits")
end
