--!strict
-- Headless spec for the ecosystem numbers (`lune run test`).
local Eco = require(script.Parent.Ecosystem)
local WorldLayout = require(script.Parent.WorldLayout)

return function()
	local total = 0
	for id, s in Eco.SPECIES do
		assert(s.id == id and s.groups > 0 and s.size > 0, `{id}: groups and size positive`)
		assert(s.walk > 0 and s.run > 0 and s.run >= s.walk, `{id}: speeds positive, run at least walk`)
		assert(s.graze[1] <= s.graze[2] and s.radius >= 0 and s.height > 0, `{id}: ranges sane`)
		assert(Eco.LOOK[id] and #Eco.LOOK[id] >= 4, `{id}: has a part-built look`)
		total += s.groups * s.size
	end
	for _, at in Eco.SKIRMISH do
		total += at.pairs * 2
	end
	assert(total >= 60 and total <= 100, `about 90 creatures in all, got {total}`)

	local stag, wolf = Eco.SPECIES.Stag, Eco.SPECIES.Wolf
	assert(stag.fleeRadius and wolf.sight and wolf.sight > stag.fleeRadius, "a wolf charges before the stag bolts")
	assert(stag.herdRun and stag.herdRun >= stag.fleeRadius, "the herd runs with the first stag")
	assert(stag.run > wolf.walk and wolf.run > stag.run - 1, "wolves gain on a fleeing stag, but only just")
	assert(
		wolf.chaseMax and wolf.catchRadius and wolf.chaseMax * (wolf.run - stag.run) < wolf.sight + 8,
		"a chase is mostly lost"
	)
	assert(wolf.rest and wolf.rest[1] > 0 and wolf.rest[1] <= wolf.rest[2], "wolves rest after a chase")
	local shared = false
	for gi = 1, wolf.groups do
		shared = shared or table.find(stag.zones, wolf.zones[(gi - 1) % #wolf.zones + 1]) ~= nil
	end
	assert(shared and wolf.stalk and wolf.stalk > wolf.radius, "one pack hunts near a stag herd, not on top of it")
	assert(wolf.enemy and Eco.SPECIES.Knight.enemy and not stag.enemy, "wolves and knights are Enemy, stags are not")
	assert(Eco.SPECIES.Knight.step and Eco.SPECIES.Knight.step <= Eco.LEG, "patrol steps stay within one leg")
	assert(Eco.SPECIES.Knight.lateral and Eco.SPECIES.Knight.lateral < 0.5, "knights stay on the road")
	assert(Eco.SPECIES.Wolf.minOrigin >= WorldLayout.DAWN_MEADOW_R, "wolves live outside the safe meadow")
	assert(Eco.SPECIES.Stag.minOrigin > 550, "stags stay out of the hub square")

	assert(#Eco.PATROL_ROADS == Eco.SPECIES.Knight.groups, "one patrol road per patrol")
	for _, i in Eco.PATROL_ROADS do
		assert(WorldLayout.ROADS[i], `patrol road {i} exists`)
	end
	for _, id in Eco.SPECIES.Warhorse.villages :: { string } do
		assert((WorldLayout.POI :: { [string]: Vector2 })[id], `village {id} exists`)
	end
	for _, sk in Eco.SKIRMISH do
		assert(Eco.FACTION_COLOR[sk.a] and Eco.FACTION_COLOR[sk.b] and sk.a ~= sk.b, "two factions")
		assert(sk.gap > 2 and sk.spread > sk.gap, "pairs stand apart")
		assert(sk.at.Magnitude > 600, "a skirmish is outside the hub")
	end
	local drake = Eco.SPECIES.Drake
	assert(drake.altitude and drake.omega and drake.omega[1] > 0 and drake.omega[1] <= drake.omega[2], "drake circle")
	assert(Eco.TICK > 0 and Eco.LEG > 0 and Eco.RENDER_R > Eco.LEG, "tick numbers positive")
end
