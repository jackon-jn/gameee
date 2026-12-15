--!strict
-- Headless spec for the boss numbers and rules (`lune run test`).
local Bosses = require(script.Parent.Bosses)

return function()
	local g = Bosses.GOLEM
	assert(g.health > 0 and g.stompDamage > 0 and g.respawn > 0, "golem numbers positive")
	assert(g.height >= 60, "golem is 60+ studs tall")
	assert(g.stompWindup >= 1 and g.stompWindup <= 2, "stomp telegraph about 1.5 s")
	assert(g.stompCooldown > g.stompWindup, "cooldown outlasts the windup")
	assert(g.stompTriggerRange > g.stompRadius, "players are seen before they are in the ring")
	assert(g.shakeRange <= 400, "shake range capped at 400")
	assert(g.lootRadius == 300, "loot radius 300")
	assert(g.item == "GolemCore", "golem drops the core")

	local count = 0
	for _, mini in Bosses.MINI do
		assert(mini.swipeRange <= mini.emergeRange, "swipe reach is inside the wake range")
		assert(mini.swipeCooldown > mini.swipeWindup, "swipe cooldown outlasts the windup")
		assert(mini.giveUpRange > mini.emergeRange, "it keeps chasing beyond the wake range")
		assert(mini.health > 0 and mini.swipeDamage > 0 and mini.respawn > 0 and mini.gold > 0, "numbers positive")
		assert(mini.item == "WardenSigil", "mini-bosses drop the sigil")
		count += 1
	end
	assert(count == 3, "three mini-bosses")

	assert(Bosses.shakeScale(0, 400) == 1, "full shake at the stomp")
	assert(Bosses.shakeScale(400, 400) == 0, "no shake at the range")
	assert(Bosses.shakeScale(900, 400) == 0, "no shake beyond the range")
	assert(Bosses.shakeScale(100, 400) > Bosses.shakeScale(200, 400), "shake falls with distance")

	local c = Vector3.new(0, 10, 0)
	assert(Bosses.inRing(c, Vector3.new(60, 12, 0), 70, 40), "inside the ring")
	assert(Bosses.inRing(c, Vector3.new(70, 10, 0), 70, 40), "exactly on the edge counts")
	assert(not Bosses.inRing(c, Vector3.new(71, 10, 0), 70, 40), "outside the ring")
	assert(not Bosses.inRing(c, Vector3.new(0, 80, 0), 70, 40), "far above the ring")
	assert(Bosses.beyondLeash(c, Vector3.new(300, 0, 0), 260), "beyond the leash")
	assert(not Bosses.beyondLeash(c, Vector3.new(200, 90, 0), 260), "inside the leash")

	local e = Bosses.ELEVATOR
	assert(e.speed > 0 and e.callRange > 0 and e.boardRange > 0 and e.settle >= 0, "elevator numbers positive")
	assert(e.timeoutScale >= 2, "elevator timeout leaves room for a slow ride")
	local t = Bosses.TRAP
	assert(t.useRange > 0 and t.cooldown > t.flash and t.streamTimeout > 0, "trap numbers sane")
end
