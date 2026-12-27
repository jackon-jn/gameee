--!strict
-- Headless spec for the ecosystem numbers (`lune run test`).
local Eco = require(script.Parent.Ecosystem)
local Limbs = require(script.Parent.Limbs)
local PartBreaks = require(script.Parent.PartBreaks)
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
	for i in WorldLayout.ROADS do
		assert(table.find(Eco.PATROL_ROADS, i), `a patrol walks road {i}`)
	end
	assert(#Eco.PATROL_ROADS == #WorldLayout.ROADS, "every patrol road exists")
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
	-- fighting back: every Enemy species can, its blow can be stepped out of, and a sprint outruns it
	for id, s in Eco.SPECIES :: { [string]: Eco.Species } do
		local a = s.attack
		assert((a ~= nil) == s.enemy, `{id}: exactly the Enemy species fight back`)
		if a then
			local source = assert(Limbs.SOURCES[a.source], `{id}: the blow has a limb source`)
			assert(source.damage == nil, `{id}: the limb takes the blow's own damage`)
			assert(a.damage > 0 and a.damage <= 25, `{id}: at least four blows to kill a player`)
			local _, after = Limbs.damage(Limbs.SPRAIN_HEALTH, "Sprained", a.damage)
			assert(after ~= "Broken", `{id}: one blow never breaks, not even a sprained limb`)
			assert(a.windup * 16 > a.range * (1 - Eco.START), `{id}: a walking player can step out of the blow`)
			assert(a.windup >= Eco.TICK * 2 and a.cooldown > Eco.FOLLOW, `{id}: a readable windup and a pause`)
			assert(a.run < 23, `{id}: a sprinting player gets away`)
		end
	end
	assert(Eco.LEASH + Eco.LEG < 200 and Eco.CALM > PartBreaks.STUN_TIME, "a stunned creature stays angry")
	local o = Vector3.zero
	assert(Eco.strikes(o, 0, Vector3.new(0, 3, -7), 8, 8), "in front (yaw 0 faces -Z)")
	assert(not Eco.strikes(o, 0, Vector3.new(0, 3, 7), 8, 8), "behind")
	assert(Eco.strikes(o, math.pi / 2, Vector3.new(-7, 3, 0), 8, 8), "yaw 90 degrees faces -X")
	assert(not Eco.strikes(o, 0, Vector3.new(0, 3, -9), 8, 8), "out of range")
	assert(not Eco.strikes(o, 0, Vector3.new(0, 20, -7), 8, 8), "far above")
	assert(Eco.strikes(o, 0, Vector3.new(0, 3, 1), 8, 8), "on top of it counts")
	-- sky flyers
	local A = Eco.AMBIENT
	assert(A.skyRange > 0 and A.skyMax >= 1, "sky range and cap positive")
	local parts = 0
	for i, f in A.flyers do
		assert(f.kind == "wyvern" or f.kind == "eagle" or f.kind == "raven", `flyer {i}: valid kind`)
		assert(f.radius > 0 and f.span > 0, `flyer {i}: radius and span positive`)
		assert(f.altitude >= 150 and f.altitude <= 2500, `flyer {i}: altitude 150-2500`)
		assert(math.abs(f.omega) > 0 and math.abs(f.omega) <= 0.5, `flyer {i}: omega 0 < |w| <= 0.5`)
		assert(f.count >= 1 and f.count <= 12, `flyer {i}: count 1-12`)
		assert(math.abs(f.centre.X) <= 3700 and math.abs(f.centre.Y) <= 3700, `flyer {i}: centre inside the map`)
		assert(f.time == nil or f.time == "day" or f.time == "night", `flyer {i}: time nil, day or night`)
		parts += f.count * (if f.kind == "raven" then 3 else 5)
	end
	assert(parts <= 150, `flyer parts at most 150, got {parts}`)
end
