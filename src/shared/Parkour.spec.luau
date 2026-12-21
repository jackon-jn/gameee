--!strict
-- Checks the parkour rules: height bands for vault and ledge climb, the wall-run start gate, and the ledge path.
local Parkour = require(script.Parent.Parkour)

return function()
	local v, l, w = Parkour.VAULT, Parkour.LEDGE, Parkour.WALL
	assert(Parkour.classify(0.5, true) == nil, "a small step is no vault")
	assert(Parkour.classify(2, true) == "vault", "waist-high wall on the ground: vault")
	assert(Parkour.classify(2, false) == nil, "no vault in the air")
	assert(Parkour.classify(5, true) == "ledge" and Parkour.classify(5, false) == "ledge", "head-high: ledge")
	assert(Parkour.classify(9, false) == nil, "too tall")
	assert(v.maxHeight == l.minHeight, "vault and ledge bands meet")

	assert(not Parkour.canWallRun(20, 0, 0), "no wall run from the ground or a walk-in")
	assert(Parkour.canWallRun(20, 0.2, 0.3), "jumped along the wall: wall run")
	assert(not Parkour.canWallRun(20, 0.9, 0.3), "jumped into the wall: no wall run")
	assert(not Parkour.canWallRun(8, 0, 0.3), "too slow")
	assert(w.lift < 1 and w.minVy < 0, "a wall run still sinks")
	local rise = w.maxStartVy ^ 2 / (2 * 196.2 * (1 - w.lift))
	assert(w.startVy <= w.maxStartVy and rise < 2, `a jump onto the wall climbs only {rise} studs`)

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
