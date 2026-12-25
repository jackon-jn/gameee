--!strict
-- What a player's name is worth in town: the score for good deeds and the bounty for bad ones (docs/MVP-SPEC.md
-- "Reputation"). Pure: only the server changes either number; the client shows them.
local ReputationConfig = {}

ReputationConfig.MIN = -100
ReputationConfig.MAX = 500
ReputationConfig.HERO_AT = 100 -- score from which guards salute and townsfolk greet by title
ReputationConfig.SHADY_AT = -20 -- score at or below which townsfolk keep their distance

ReputationConfig.HIT_BOUNTY = 25 -- gold on the player's head for one blow against a townsperson or a guard
ReputationConfig.HIT_SCORE = -5
ReputationConfig.HIT_EVERY = 1 -- seconds: blows closer together count as one
ReputationConfig.WANTED_AT = 50 -- bounty from which guards give chase; below it they only warn
ReputationConfig.MAX_BOUNTY = 500
ReputationConfig.FORGET_AFTER = 180 -- seconds without a blow after which a bounty below WANTED_AT is dropped

ReputationConfig.RESCUE_SCORE = 10
ReputationConfig.RESCUE_GOLD = 40
ReputationConfig.RESCUE_COOLDOWN = 180 -- seconds between two paid rescues by one player

export type Standing = "Wanted" | "Shady" | "Neutral" | "Hero"

function ReputationConfig.standing(score: number, bounty: number): Standing
	if bounty >= ReputationConfig.WANTED_AT then
		return "Wanted"
	elseif score >= ReputationConfig.HERO_AT then
		return "Hero"
	elseif score <= ReputationConfig.SHADY_AT then
		return "Shady"
	end
	return "Neutral"
end

-- Score and bounty after one blow against a townsperson.
function ReputationConfig.afterHit(score: number, bounty: number): (number, number)
	return math.max(ReputationConfig.MIN, score + ReputationConfig.HIT_SCORE),
		math.min(ReputationConfig.MAX_BOUNTY, bounty + ReputationConfig.HIT_BOUNTY)
end

function ReputationConfig.afterRescue(score: number): number
	return math.min(ReputationConfig.MAX, score + ReputationConfig.RESCUE_SCORE)
end

-- What an arrest takes: the bounty, or all the gold there is. Items are never taken.
function ReputationConfig.fine(bounty: number, gold: number): number
	return math.max(0, math.min(bounty, math.floor(gold)))
end

-- A saved number made safe to use: a whole number inside its limits, 0 when it is not a number.
function ReputationConfig.clean(value: any, min: number, max: number): number
	if type(value) ~= "number" or value ~= value then
		return 0
	end
	return math.clamp(math.floor(value), min, max)
end

-- What a fine that cannot be paid leaves behind (docs/MVP-SPEC.md "Reputation").
ReputationConfig.MAX_DEBT = 500
ReputationConfig.WORK_RESCUE = 50 -- off the debt for a traveller led home
ReputationConfig.WORK_BOARD = 25 -- off the debt for a request handed in

-- The one way a debt is read: a whole number from 0 to MAX_DEBT; anything broken or missing is 0.
function ReputationConfig.debt(value: any): number
	return math.floor(ReputationConfig.clean(value, 0, ReputationConfig.MAX_DEBT))
end

-- An arrest: the gold paid now, and the debt after it (what could not be paid comes on top).
function ReputationConfig.settle(bounty: number, gold: number, debt: number): (number, number)
	local paid = ReputationConfig.fine(bounty, gold)
	return paid, ReputationConfig.debt(ReputationConfig.debt(debt) + math.max(0, bounty - paid))
end

-- The debt after `amount` of work.
function ReputationConfig.worked(debt: number, amount: number): number
	return ReputationConfig.debt(ReputationConfig.debt(debt) - amount)
end

-- What `base` gold costs at this standing and debt, nil when the seller will not deal. `race` is the seller's
-- (humans when nil); a healer turns nobody away.
function ReputationConfig.price(
	base: number,
	standing: Standing,
	debt: number,
	race: string?,
	healer: boolean?
): number?
	local rate = 1
	if standing == "Wanted" then
		if not healer then
			return nil
		end
	elseif standing == "Hero" then
		rate = 0.9
	elseif standing == "Shady" then
		if race == "dwarves" and not healer then
			return nil
		end
		rate = if race == "beastfolk" then 1.3 else 1.15
	end
	if ReputationConfig.debt(debt) > 0 then
		rate *= 1.25
	end
	return math.max(1, math.floor(base * rate + 0.5))
end

-- The same for a player, from the attributes the server publishes: the button and the bill are one number.
function ReputationConfig.shown(player: Instance, base: number, race: string?, healer: boolean?): number?
	local function number(name: string): number
		local value = player:GetAttribute(name)
		return if type(value) == "number" then value else 0
	end
	local standing: Standing = ReputationConfig.standing(number("Reputation"), number("Bounty")) :: any
	return ReputationConfig.price(base, standing, number("Debt"), race, healer)
end

return ReputationConfig
