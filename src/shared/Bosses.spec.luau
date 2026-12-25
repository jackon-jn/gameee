--!strict
-- Headless spec for the boss numbers and rules (`lune run test`).
local Bosses = require(script.Parent.Bosses)
local WorldLayout = require(script.Parent.WorldLayout)

return function()
	local g = Bosses.GOLEM
	assert(g.health > 0 and g.stompDamage > 0 and g.comboDamage > 0 and g.respawn > 0, "golem numbers positive")
	assert(g.height >= 60, "golem is 60+ studs tall")
	assert(g.stompWindup >= 1 and g.stompWindup <= 2, "stomp telegraph 1 to 2 s")
	assert(g.comboWindup >= 1 and g.comboNextWindup >= 0.75, "combo hits telegraph long enough to dodge")
	-- dodge: from the ring's centre a player outside the hub (WalkSpeed 16, HubSafeZone) clears it before the hit, with
	-- 0.5 s to spare: about 0.25 s until the server sees the move (measured in Studio) and 0.25 s to react
	local WALK = 16
	for _, ring in
		{ { g.stompRadius, g.stompWindup }, { g.comboRadius, g.comboWindup }, { g.comboRadius, g.comboNextWindup } }
	do
		assert(ring[1] / WALK + 0.5 <= ring[2], `a ring of {ring[1]} studs needs more than {ring[2]} s to dodge`)
	end
	assert(g.comboMaxDy > 0 and g.comboMaxDy < g.stompMaxDy, "the hammer reaches less high than the stomp")
	assert(g.comboHits >= 1 and g.strikeHold > 0 and g.recoverTime > 0, "combo numbers sane")
	assert(
		g.aggroRange > g.attackRange and g.giveUpRange > g.aggroRange,
		"it sees before it strikes, chases past sight"
	)
	assert(g.leash > g.giveUpRange and g.calmTime > 0 and g.loseSightTime > 0, "leash numbers sane")
	assert(g.chaseSpeed >= WorldLayout.GOLEM.speed, "it chases at least at its walk speed")
	assert(g.stepDip > 0 and g.stepDip < 1 and g.turnRate > 0 and g.stepPeriod > 0, "gait numbers sane")
	assert(g.posPeriod >= 1, "GolemPos at most once per second")
	assert(g.senseInterval > 0 and g.probePeriod > 0 and g.groundCheck > 0 and g.detourHold > 0, "periods positive")
	assert(g.probeRadius > 0 and g.probeDistance > g.probeRadius, "probe reaches past its own radius")
	assert(g.restRange > g.giveUpRange and g.restRange > g.shakeRange, "full rate for everyone it can fight or shake")
	local stride = WorldLayout.GOLEM.speed * g.restStep
	assert(stride < g.waypointRadius and stride < g.probeDistance / 4, "a resting step skips no waypoint and no wall")
	assert(g.eyeShare > g.probeShare and g.eyeShare <= 1, "eye above the probe")
	assert(g.staggerCooldown > g.staggerTime and g.staggerDamage > 0 and g.staggerWindow > 0, "stagger numbers sane")
	assert(g.staggerDamageScale >= 1, "staggered it takes at least normal damage")
	assert(g.shakeRange <= 400, "shake range capped at 400")
	assert(g.item == "GolemCore", "golem drops the core")

	-- no ring reaches the meadow from the nearest spot the golem may stand
	assert(g.attackRange < g.meadowMargin, "players it may chase stand outside the meadow")
	assert(#g.detourAngles > 0, "at least one detour")
	assert(g.stompRadius <= g.meadowMargin, "stomp ring stays out of the meadow")
	assert(g.comboReach + g.comboRadius <= g.meadowMargin, "combo ring stays out of the meadow")
	local loop = {}
	for _, p in WorldLayout.GOLEM.circuit do
		table.insert(loop, Vector3.new(p.X, 0, p.Y))
	end
	local _, nearest = Bosses.closestLeg(loop, Vector3.new(0, 0, 0))
	assert(nearest >= WorldLayout.DAWN_MEADOW_R + g.meadowMargin, "the circuit keeps out of the meadow and its margin")

	local square = { Vector3.new(0, 0, 0), Vector3.new(100, 0, 0), Vector3.new(100, 0, 100), Vector3.new(0, 0, 100) }
	local leg, d = Bosses.closestLeg(square, Vector3.new(50, 7, -20))
	assert(leg == 1 and math.abs(d - 20) < 1e-6, "nearest leg is the first side")
	leg, d = Bosses.closestLeg(square, Vector3.new(-10, 0, 50))
	assert(leg == 4 and math.abs(d - 10) < 1e-6, "the closing leg counts")
	local c1 = Bosses.comboCenter(Vector3.new(0, 5, 0), Vector3.new(100, 0, 0), 45)
	assert(math.abs(c1.X - 45) < 1e-6 and c1.Z == 0 and c1.Y == 5, "combo ring clamped to reach")
	local c2 = Bosses.comboCenter(Vector3.new(0, 5, 0), Vector3.new(0, 0, 30), 45)
	assert(c2.X == 0 and math.abs(c2.Z - 30) < 1e-6, "combo ring on a near target")
	local o1 = Bosses.outsideRadius(Vector3.new(300, 9, 400), 1000)
	assert(math.abs(o1.X - 600) < 1e-6 and math.abs(o1.Z - 800) < 1e-6 and o1.Y == 9, "pushed out radially")
	local o2 = Bosses.outsideRadius(Vector3.new(2000, 0, 0), 1000)
	assert(o2.X == 2000, "outside stays put")
	assert(Bosses.outsideRadius(Vector3.new(0, 0, 0), 1000).X == 1000, "the centre goes somewhere outside")

	local count = 0
	for _, mini in Bosses.MINI do
		assert(mini.swipeRange <= mini.emergeRange, "swipe reach is inside the wake range")
		assert(mini.swipeCooldown > mini.swipeWindup, "swipe cooldown outlasts the windup")
		assert(mini.giveUpRange > mini.emergeRange, "it keeps chasing beyond the wake range")
		assert(mini.emergeRange / Bosses.SLEEP_POLL >= 100, "nobody runs past it between two looks")
		assert(mini.health > 0 and mini.swipeDamage > 0 and mini.respawn > 0 and mini.gold > 0, "numbers positive")
		assert(mini.item == "WardenSigil", "mini-bosses drop the sigil")
		count += 1
	end
	assert(count == 3, "three mini-bosses")

	assert(Bosses.healthAfter(0, 100, false, true) == 0, "a boss felled in its sleep stays down")
	assert(Bosses.healthAfter(0, 100, true, true) == 0, "and so does one felled awake")
	assert(Bosses.healthAfter(40, 100, true, true) == 40, "a fight wears it down")
	assert(Bosses.healthAfter(40, 100, false, true) == 100, "its wounds close in its sleep")
	assert(Bosses.healthAfter(0, 100, false, false) == 100, "by day nobody fells a night-only boss in its sleep")
	assert(Bosses.healthAfter(0, 100, true, false) == 100, "nor on its way home")

	assert(Bosses.away(100, 0) == 60 and Bosses.away(100, 0.5) == 100, "a boss returns around its respawn time")
	assert(Bosses.away(100, 0.999) < 140, "and at most two fifths later")

	assert(Bosses.shakeScale(0, 400) == 1, "full shake at the stomp")
	assert(Bosses.shakeScale(400, 400) == 0, "no shake at the range")
	assert(Bosses.shakeScale(900, 400) == 0, "no shake beyond the range")
	assert(Bosses.shakeScale(100, 400) > Bosses.shakeScale(200, 400), "shake falls with distance")

	local c = Vector3.new(0, 10, 0)
	assert(Bosses.inRing(c, Vector3.new(60, 12, 0), 70, 40), "inside the ring")
	assert(Bosses.inRing(c, Vector3.new(70, 10, 0), 70, 40), "exactly on the edge counts")
	assert(not Bosses.inRing(c, Vector3.new(71, 10, 0), 70, 40), "outside the ring")
	assert(not Bosses.inRing(c, Vector3.new(0, 80, 0), 70, 40), "far above the ring")
	assert(Bosses.inRing(c, Vector3.new(9, 29.5, 0), 17, 24), "a player up a steep slope is within a warden's swipe")
	assert(Bosses.beyondLeash(c, Vector3.new(300, 0, 0), 260), "beyond the leash")
	assert(not Bosses.beyondLeash(c, Vector3.new(200, 90, 0), 260), "inside the leash")

	-- danger tiers (1..3 skulls) and exactly one night-only mini-boss (open-world pass, 2026-12-21)
	assert(g.danger >= 1 and g.danger <= 3, "golem danger 1..3")
	local night = 0
	for id, m in Bosses.MINI do
		assert(m.danger >= 1 and m.danger <= 3, `{id} danger 1..3`)
		night += if m.nightOnly then 1 else 0
	end
	assert(night == 1, "exactly one mini-boss wakes only at night")

	local e = Bosses.ELEVATOR
	assert(e.speed > 0 and e.callRange > 0 and e.boardRange > 0 and e.settle >= 0, "elevator numbers positive")
	assert(e.timeoutScale >= 2, "elevator timeout leaves room for a slow ride")
	local t = Bosses.TRAP
	assert(t.useRange > 0 and t.cooldown > t.flash and t.streamTimeout > 0, "trap numbers sane")
end
