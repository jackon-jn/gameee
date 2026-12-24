--!strict
-- Checks the parkour rules: the ledge climb height band, the wall-run start gate and height, the ledge path and the slide speed.
local Parkour = require(script.Parent.Parkour)

return function()
	local l, w = Parkour.LEDGE, Parkour.WALL
	assert(Parkour.classify(2) == nil, "waist-high wall: no move (no vault)")
	assert(Parkour.classify(5) == "ledge", "head-high: ledge")
	assert(Parkour.classify(9) == nil, "too tall")
	assert(not Parkour.isKind("vault"), "vault removed")

	assert(not Parkour.canWallRun(20, 0, 0), "no wall run from the ground or a walk-in")
	assert(Parkour.canWallRun(20, 0.2, 0.3), "jumped along the wall: wall run")
	assert(not Parkour.canWallRun(20, 0.9, 0.3), "jumped into the wall: no wall run")
	assert(not Parkour.canWallRun(8, 0, 0.3), "too slow")
	local y = -1.5 -- caught while falling: the run climbs to its height and holds it
	for _ = 1, 60 do
		y += Parkour.wallLift(w.rise - y) / 60
		assert(y <= w.rise + 1e-6, "never above the held height")
	end
	assert(math.abs(y - w.rise) < 0.05, `the wall run holds its height, off by {w.rise - y}`)

	local s = Parkour.SLIDE
	assert(Parkour.slideSpeed(0, 0) > s.from and s.from > 1 and s.to < 1, "a slide bursts ahead, then slows down")
	assert(math.abs(Parkour.slideSpeed(s.duration, 0) - s.to) < 1e-9, "slide: end speed")
	assert(Parkour.slideClock(0) == 1 and Parkour.slideClock(0.4) == 1, "slide: its own time on flat ground and uphill")
	assert(Parkour.slideClock(-0.2) < 1 and Parkour.slideClock(-1) == s.minClock, "slide: longer downhill, but it ends")
	for i = 1, 60 do
		local t = s.duration * i / 60
		assert(Parkour.slideSpeed(t, 0) < Parkour.slideSpeed(t - s.duration / 60, 0), `slide: slows all the way at {i}`)
		assert(Parkour.slideSpeed(t, -0.4) > Parkour.slideSpeed(t, 0), "slide: faster downhill")
		assert(Parkour.slideSpeed(t, 0.4) < Parkour.slideSpeed(t, 0), "slide: slower uphill")
	end

	local up0, in0 = Parkour.ledgePath(0)
	assert(up0 == 0 and in0 == 0, "ledge: hang first")
	local upEnd, inEnd = Parkour.ledgePath(l.hang + l.pull)
	assert(upEnd == 1 and inEnd == 1, "ledge: ends on top")
	local prevUp, prevIn = 0, 0
	for i = 1, 100 do
		local t = (l.hang + l.pull) * i / 100
		local up, inward = Parkour.ledgePath(t)
		assert(up >= prevUp and inward >= prevIn, `ledge: never goes back at {i}`)
		assert(inward <= up + 1e-9, `ledge: up before in at {i}`)
		prevUp, prevIn = up, inward
	end
	assert(not Parkour.ledgeDone(l.hang) and Parkour.ledgeDone(l.hang + l.pull), "ledge: done after the pull")
	for _, k in Parkour.KINDS do
		assert(Parkour.isKind(k), k)
	end
	assert(not Parkour.isKind("fly") and not Parkour.isKind(1), "unknown kinds refused")
end
