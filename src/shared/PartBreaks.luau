--!strict
-- Breaking a boss's arms and legs: numbers and pure rules (docs/MVP-SPEC.md "Part breaks"). Builders name the limb of
-- each body part with `tag`; the server `PartBreaks` system lowers the limb's share on the model's attributes, and the
-- boss loops and clients read it from there. A share is 1 (whole) to 0 (broken); unset means 1.
local Limbs = require(script.Parent.Limbs)

export type Limb = Limbs.Limb
type Numbers = { Arm: number, Leg: number }

local PartBreaks = {}

PartBreaks.ORDER = Limbs.ORDER
PartBreaks.PART_ATTRIBUTE = "Limb" -- on a body part: which limb it belongs to
PartBreaks.BROKE_AT = "PartBrokeAt" -- on the model: server os.clock() of the last break

-- Limb health as a share of the boss's max health. The arms of the golem need fire or a kneel to reach.
PartBreaks.SHARE = { StoneGolem = { Arm = 0.05, Leg = 0.07 } } :: { [string]: Numbers }
PartBreaks.DEFAULT_SHARE = { Arm = 0.15, Leg = 0.2 } :: Numbers

PartBreaks.KNEEL_TIME = 6 -- seconds the golem is down on one knee after a leg breaks (it takes Stagger damage)
PartBreaks.KNEEL_DROP = 12 -- studs its body sinks, which brings the arms into sword reach
PartBreaks.KNEEL_RATE = 24 -- studs per second it sinks and rises
PartBreaks.STUN_TIME = 2.5 -- seconds a mini-boss stands stunned after any break; the swipe it was winding up is lost
PartBreaks.LEAN = math.rad(9) -- how far a mini-boss leans to a broken leg
PartBreaks.BOW = math.rad(22) -- how far it bows while stunned

function PartBreaks.attribute(limb: Limb): string
	return "Part" .. limb
end

function PartBreaks.tag(part: BasePart, group: "Arm" | "Leg", right: boolean)
	part:SetAttribute(PartBreaks.PART_ATTRIBUTE, (if right then "Right" else "Left") .. group)
end

-- The share of a limb's health that is left.
function PartBreaks.read(model: Instance, limb: Limb): number
	local value = model:GetAttribute(PartBreaks.attribute(limb))
	return if type(value) == "number" then value else 1
end

function PartBreaks.broken(model: Instance, limb: Limb): boolean
	return PartBreaks.read(model, limb) <= 0
end

-- True for a body part of an arm that has fallen off: it is hidden and nothing hits it. A broken leg stays on.
function PartBreaks.gone(model: Instance, part: BasePart): boolean
	local limb = part:GetAttribute(PartBreaks.PART_ATTRIBUTE)
	return (limb == "LeftArm" or limb == "RightArm") and PartBreaks.broken(model, limb :: Limb)
end

-- How many of the two arms or legs are broken.
function PartBreaks.count(model: Instance, group: "Arm" | "Leg"): number
	return (if PartBreaks.broken(model, ("Left" .. group) :: Limb) then 1 else 0)
		+ (if PartBreaks.broken(model, ("Right" .. group) :: Limb) then 1 else 0)
end

-- The share left after `amount` damage to a limb of a boss with `maxHealth`.
function PartBreaks.damage(share: number, bossId: string?, limb: Limb, maxHealth: number, amount: number): number
	if not (amount > 0) or not (maxHealth > 0) then -- `not >` also refuses NaN
		return share
	end
	local numbers = PartBreaks.SHARE[bossId or ""] or PartBreaks.DEFAULT_SHARE
	local health = maxHealth * (if limb == "LeftArm" or limb == "RightArm" then numbers.Arm else numbers.Leg)
	return math.max(0, share - amount / health)
end

-- Wolves and knights are one plain box to a weapon, so the limb comes from where the blow lands: `at` is in the
-- creature's own space (feet at y 0, facing -Z). A beast's front legs count as its arms. A standing knight is hit in the
-- legs unless the blow lands high; one leg down it kneels, and its arms come first. A limb already broken passes the blow
-- to the next one.
function PartBreaks.struck(model: Instance, beast: boolean, at: Vector3, height: number): Limb?
	local side, other = "Left", "Right"
	if at.X > 0 then
		side, other = other, side
	end
	local arms = if beast then at.Z < 0 else at.Y > height * 0.45 or PartBreaks.count(model, "Leg") > 0
	local first, second = "Leg", "Arm"
	if arms then
		first, second = second, first
	end
	for _, name in { side .. first, other .. first, side .. second, other .. second } do
		if not PartBreaks.broken(model, name :: Limb) then
			return name :: Limb
		end
	end
	return nil
end

-- Which limb a piece of a knight's look belongs to, from its centre in the look's own space.
function PartBreaks.limbAt(at: Vector3): ("Arm" | "Leg")?
	local out = math.abs(at.X)
	return if out > 3 then "Arm" elseif out > 0.5 and at.Y < 9 then "Leg" else nil
end

-- Walk speed with this many broken legs.
function PartBreaks.speedScale(legs: number): number
	return if legs >= 2 then 0.4 elseif legs == 1 then 0.65 else 1
end

-- A mini-boss's swipe damage with this many broken claws.
function PartBreaks.swipeScale(arms: number): number
	return if arms >= 2 then 0.35 elseif arms == 1 then 0.65 else 1
end

-- The golem's combo with these arms broken: damage multiplier, blows in a row, and how much longer it is tired after.
-- Without the right arm it has no hammer; without the left it cannot push itself up as fast.
function PartBreaks.combo(leftBroken: boolean, rightBroken: boolean, hits: number): (number, number, number)
	local damage = if rightBroken then (if leftBroken then 0.35 else 0.6) else 1
	return damage, if rightBroken then math.min(hits, 2) else hits, if leftBroken then 1.5 else 1
end

-- The golem's stomp needs two good legs.
function PartBreaks.canStomp(legs: number): boolean
	return legs == 0
end

return PartBreaks
