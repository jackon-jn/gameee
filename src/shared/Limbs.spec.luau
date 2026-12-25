--!strict
-- Headless spec for the limb injury numbers and rules (`lune run test`).
local Bosses = require(script.Parent.Bosses)
local Items = require(script.Parent.Items)
local Limbs = require(script.Parent.Limbs)
local MovementConfig = require(script.Parent.MovementConfig)
local Rockfall = require(script.Parent.Rockfall)

return function()
	-- stages: a limb with `health` and `status`, the damage, then the health and status it must end with
	local cases: { { any } } = {
		{ 60, "Normal", 20, 40, "Normal", "a light hit" },
		{ 40, "Normal", 10, Limbs.SPRAIN_HEALTH, "Sprained", "half health is a sprain" },
		{ 60, "Normal", 999, Limbs.SPRAIN_HEALTH, "Sprained", "one hit never breaks a whole limb" },
		{ 20, "Sprained", 8, 12, "Sprained", "a sprain holds under a light hit" },
		{ 20, "Sprained", 20, 0, "Broken", "a sprained limb breaks" },
		{ 30, "Sprained", 999, 0, "Broken", "no health is a break, never below 0" },
		{ 0, "Broken", 10, 0, "Broken", "a broken limb takes no more" },
		{ 60, "Splinted", 40, 20, "Splinted", "a splint holds under a light hit" },
		{ 20, "Splinted", 40, 0, "Broken", "a splinted limb can break again" },
		{ 50, "Normal", 0, 50, "Normal", "no damage" },
		{ 50, "Normal", -5, 50, "Normal", "negative damage" },
		{ 50, "Normal", 0 / 0, 50, "Normal", "NaN damage" },
	}
	for _, case in cases do
		local health, status = Limbs.damage(case[1], case[2], case[3])
		assert(health == case[4] and status == case[5], `{case[6]}: got {health} {status}`)
	end

	-- the attacks: one hit never breaks a whole limb and any one breaks a sprained one; a hit of half a limb or more
	-- sprains a whole limb, so the same hit again breaks it
	local hits = {
		assert(Limbs.SOURCES.Stomp.damage, "stomp damage"),
		assert(Limbs.SOURCES.Fall.damage, "fall damage"),
		assert(Limbs.SOURCES.Rockfall.damage, "rockfall damage"),
		Bosses.GOLEM.comboDamage,
	}
	for _, mini in Bosses.MINI do
		table.insert(hits, mini.swipeDamage)
	end
	for _, amount in hits do
		local left, stage = Limbs.damage(Limbs.HEALTH, "Normal", amount)
		assert(stage ~= "Broken", `one hit of {amount} does not break a whole limb`)
		if amount >= Limbs.HEALTH / 2 then
			assert(stage == "Sprained", `{amount} sprains`)
			assert(select(2, Limbs.damage(left, stage, amount)) == "Broken", `{amount} twice breaks`)
		end
		local _, after = Limbs.damage(Limbs.SPRAIN_HEALTH, "Sprained", amount)
		assert(after == "Broken", `{amount} breaks a sprained limb`)
	end

	-- what heals which state; a sprain and a break never heal by themselves
	assert(Limbs.remedy("Broken") == "Splint" and Limbs.remedy("Sprained") == "Bandage", "the item fits the limb")
	assert(Limbs.remedy("Normal") == nil and Limbs.remedy("Splinted") == nil, "nothing to treat")
	assert(Limbs.recovers("Normal") and Limbs.recovers("Splinted"), "a scratch heals by itself")
	assert(not Limbs.recovers("Sprained") and not Limbs.recovers("Broken"), "an injury waits for a treatment")

	-- hard landings: the first sprains a leg, the second breaks the same leg, the third goes to the other one
	assert(Limbs.hardLanding(26, 101), "a long fast fall is hard")
	assert(not Limbs.hardLanding(200, 60), "a slow descent is not")
	assert(not Limbs.hardLanding(2, 300), "nor is a knock")
	assert(not Limbs.hardLanding(0 / 0, 101) and not Limbs.hardLanding(26, 0 / 0), "nor NaN")
	local fall = assert(Limbs.SOURCES.Fall.damage, "fall damage")
	local legs: { [string]: { any } } =
		{ ["Left Leg"] = { Limbs.HEALTH, "Normal" }, ["Right Leg"] = { Limbs.HEALTH, "Normal" } }
	for i, want in { "Sprained", "Broken", "Sprained", "Broken" } do
		local leg = legs[Limbs.landingLeg(legs["Left Leg"][1], legs["Right Leg"][1])]
		leg[1], leg[2] = Limbs.damage(leg[1], leg[2], fall)
		assert(leg[2] == want, `landing {i}: got {leg[2]}`)
	end
	assert(Limbs.landingLeg(60, 30) == "Right Leg", "the sprained leg first")

	-- limb choice
	local root = CFrame.new(10, 5, 10) -- faces -Z, so +X is its right
	assert(Limbs.pick("Leg", root, Vector3.new(20, 0, 10)) == "RightLeg", "the nearer side: right")
	assert(Limbs.pick("Arm", root, Vector3.new(0, 0, 10)) == "LeftArm", "the nearer side: left")
	assert(Limbs.pick("Leg", root, Vector3.new(20, 0, 10), "Left Arm") == "LeftArm", "a known part wins")
	assert(Limbs.pick("Leg", root, Vector3.new(20, 0, 10), "Torso") == "RightLeg", "a part that is no limb is ignored")
	assert(#Limbs.ORDER == 4, "four limbs")
	for _, limb in Limbs.PARTS do
		assert(table.find(Limbs.ORDER, limb), `{limb} is in ORDER`)
	end

	-- the heart
	local function beat(state: { [string]: string }, night: boolean): number
		local character = {
			GetAttribute = function(_, name: string): string?
				return state[name]
			end,
		} :: any
		return Limbs.heartbeat(character, night)
	end
	assert(beat({}, false) == 0 and beat({}, true) == 0, "nothing broken, no heart")
	local leg = { LimbLeftLeg = "Broken" }
	assert(beat(leg, false) == 0 and beat(leg, true) == Limbs.HEART_NIGHT, "one broken leg beats at night")
	assert(beat({ LimbLeftArm = "Broken" }, true) == 0, "one broken arm does not")
	local two = { LimbLeftArm = "Broken", LimbRightLeg = "Broken" }
	assert(beat(two, false) == Limbs.HEART_BROKEN and beat(two, true) == Limbs.HEART_BROKEN, "two broken limbs")
	local healing = { LimbLeftArm = "Sprained", LimbRightArm = "Splinted", LimbLeftLeg = "Splinted" }
	assert(beat(healing, false) == 0 and beat(healing, true) == 0, "sprains and splints never count")

	-- treatment order
	local function treat(state: { [string]: string }, splints: number, bandages: number): string?
		return Limbs.nextTreatment(function(limb)
			return (state[limb] or "Normal") :: any
		end, splints, bandages)
	end
	local hurt = { RightArm = "Broken", LeftLeg = "Broken", RightLeg = "Sprained" }
	assert(treat(hurt, 1, 1) == "LeftLeg", "a broken leg before a broken arm")
	assert(treat(hurt, 0, 1) == "RightLeg", "no splint: the sprain")
	assert(treat(hurt, 1, 0) == "LeftLeg" and treat(hurt, 0, 0) == nil, "nothing left, nothing to do")
	assert(treat({ LeftArm = "Splinted" }, 1, 1) == nil, "a splinted limb needs nothing")
	assert(#Limbs.TREAT_ORDER == #Limbs.ORDER, "every limb can be treated")
	for _, list in { Limbs.DROPS.Golem, Limbs.DROPS.Warden, Limbs.KIT } do
		for id, n in list do
			assert(Items[id] ~= nil and n > 0 and n % 1 == 0, `{id} is an item`)
			assert(Items[id].sell == 0, `{id} cannot be turned back into gold`)
		end
	end

	-- walking
	assert(Limbs.walkMultiplier("Normal", "Sprained") == 1, "a sprain is only a warning")
	assert(Limbs.walkMultiplier("Broken", "Splinted") == Limbs.ONE_LEG_SPEED, "the broken leg decides")
	assert(Limbs.walkMultiplier("Broken", "Broken") == Limbs.TWO_LEG_SPEED, "both legs")
	assert(Limbs.walkMultiplier("Normal", "Splinted") == Limbs.SPLINT_SPEED, "a splint is nearly healed")

	-- Every boss ring, and a falling rock's, stays dodgeable from its centre with both legs broken: one dash, then walking, with the 0.5 s
	-- Bosses.spec keeps for seeing the ring and for the server to see the move.
	local WALK = 16 * Limbs.TWO_LEG_SPEED
	local g = Bosses.GOLEM
	local rings = {
		{ g.stompRadius, g.stompWindup },
		{ g.comboRadius, g.comboWindup },
		{ g.comboRadius, g.comboNextWindup },
		{ Rockfall.RADIUS, Rockfall.WARNING },
	}
	for _, mini in Bosses.MINI do
		table.insert(rings, { mini.swipeRadius, mini.swipeWindup })
	end
	for _, ring in rings do
		local walked = math.max(0, ring[2] - 0.5 - MovementConfig.DASH_TIME) * WALK
		local reach = MovementConfig.DASH_SPEED * MovementConfig.DASH_TIME + walked
		assert(reach >= ring[1], `a ring of {ring[1]} studs in {ring[2]} s catches a player with two broken legs`)
	end

	-- the splint fits in the golem's pause, so splinting or attacking is a real choice
	assert(Limbs.TREAT_TIME < g.recoverTime, "a splint fits in the golem's recovery")
end
