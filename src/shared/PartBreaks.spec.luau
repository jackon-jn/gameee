--!strict
-- Headless spec for the part-break numbers and rules (`lune run test`).
local Bosses = require(script.Parent.Bosses)
local PartBreaks = require(script.Parent.PartBreaks)

return function()
	local golem = Bosses.GOLEM.health
	local leg = golem * PartBreaks.SHARE.StoneGolem.Leg
	assert(PartBreaks.damage(1, "StoneGolem", "LeftLeg", golem, leg / 2) == 0.5, "half a leg's health leaves half")
	assert(PartBreaks.damage(0.1, "StoneGolem", "LeftLeg", golem, golem) == 0, "never below 0")
	assert(PartBreaks.damage(0.5, "StoneGolem", "LeftLeg", golem, 0 / 0) == 0.5, "NaN damage")
	assert(PartBreaks.damage(0.5, "StoneGolem", "LeftLeg", golem, -5) == 0.5, "negative damage")
	assert(PartBreaks.damage(0.5, "StoneGolem", "LeftLeg", 0, 5) == 0.5, "no max health")
	assert(PartBreaks.damage(1, nil, "RightArm", 1000, 75) == 0.5, "a boss without its own numbers uses the default")

	-- every limb can be broken before the boss dies, or breaking one would change nothing in the fight
	for id, numbers in PartBreaks.SHARE do
		assert(2 * (numbers.Arm + numbers.Leg) < 0.5, `{id}: limbs hold too much of its health`)
	end
	local base = PartBreaks.DEFAULT_SHARE
	assert(2 * (base.Arm + base.Leg) < 1, "default limbs hold too much health")

	-- a break always helps the players: slower and weaker, never the other way
	for n = 1, 2 do
		assert(PartBreaks.speedScale(n) < PartBreaks.speedScale(n - 1), "each broken leg slows it")
		assert(PartBreaks.swipeScale(n) < PartBreaks.swipeScale(n - 1), "each broken claw weakens it")
		assert(not PartBreaks.canStomp(n), "no stomp on a broken leg")
	end
	assert(PartBreaks.canStomp(0), "a whole golem stomps")
	local hits = Bosses.GOLEM.comboHits
	local damage, blows, tired = PartBreaks.combo(false, false, hits)
	assert(damage == 1 and blows == hits and tired == 1, "a whole golem is unchanged")
	damage, blows, tired = PartBreaks.combo(true, true, hits)
	assert(damage < 1 and blows < hits and tired > 1, "both arms gone weakens every part of the combo")

	-- a stun is longer than any windup, so the lost swipe is a real opening
	for id, mini in Bosses.MINI do
		assert(PartBreaks.STUN_TIME > mini.swipeWindup, `{id}: the stun is shorter than its windup`)
	end

	-- where a blow on a wolf or a knight lands
	local broken: { [string]: number } = {}
	local model: any = {
		GetAttribute = function(_, name: string)
			return broken[name]
		end,
	}
	local function struck(beast: boolean, x: number, y: number, z: number, height: number): string?
		return PartBreaks.struck(model, beast, { X = x, Y = y, Z = z } :: any, height)
	end
	assert(struck(false, 2, 3, -4, 22) == "RightLeg", "a sword reaches a standing knight's leg")
	assert(struck(false, -2, 15, -4, 22) == "LeftArm", "a high bolt reaches its arm")
	assert(struck(true, -2, 3, -4, 4) == "LeftArm", "a wolf's front leg")
	assert(struck(true, 2, 3, 4, 4) == "RightLeg", "a wolf's hind leg")
	broken.PartRightLeg = 0
	assert(struck(false, 2, 3, -4, 22) == "RightArm", "a kneeling knight's arm is in sword reach")
	broken.PartRightArm, broken.PartLeftArm = 0, 0
	assert(struck(false, 2, 3, -4, 22) == "LeftLeg", "a broken limb passes the blow on")
	broken.PartLeftLeg = 0
	assert(struck(false, 2, 3, -4, 22) == nil, "nothing left to break")
end
