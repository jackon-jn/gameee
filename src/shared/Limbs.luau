--!strict
-- Limb injuries: names, numbers and the pure rules (docs/MVP-SPEC.md "Limb injuries"). The server `Limbs` system holds
-- each player's state and applies these; clients read the result from character attributes (`Limbs.attribute`).
export type Limb = "LeftArm" | "RightArm" | "LeftLeg" | "RightLeg"
export type Status = "Normal" | "Sprained" | "Broken" | "Splinted"

local Limbs = {}

Limbs.ORDER = { "LeftArm", "RightArm", "LeftLeg", "RightLeg" } :: { Limb }
-- R6 body part name -> limb.
Limbs.PARTS = {
	["Left Arm"] = "LeftArm",
	["Right Arm"] = "RightArm",
	["Left Leg"] = "LeftLeg",
	["Right Leg"] = "RightLeg",
} :: { [string]: Limb }

Limbs.HEALTH = 60 -- per limb; half or less is Sprained, 0 is Broken
Limbs.RECOVER_DELAY = 10 -- seconds without a limb hit before an unbroken limb recovers
Limbs.RECOVER_RATE = 6 -- limb health per second

Limbs.TREAT_TIME = 2 -- seconds standing still to put a splint on
Limbs.TREAT_MOVE = 2 -- studs the player may drift before it is interrupted
Limbs.SPLINT_TIME = 60 -- seconds from splinted to healed
Limbs.STARTER_SPLINTS = 2 -- free per session
Limbs.TREAT_ORDER = { "LeftLeg", "RightLeg", "RightArm", "LeftArm" } :: { Limb } -- what slows you down most first
Limbs.HELP_PROMPT = "SplintPrompt" -- the ProximityPrompt on a hurt player's root
Limbs.HELP_RANGE = 8 -- studs from a hurt player to splint them
Limbs.HELP_SLACK = 0.5 -- seconds a hold may measure short on the server because of lag

-- What one boss leaves for every player it pays, on top of its gold and trophy (item id -> count).
Limbs.DROPS = {
	Golem = { Splint = 2, Bandage = 1 },
	Warden = { Splint = 1, Bandage = 1 },
} :: { [string]: { [string]: number } }
-- The first-aid kit the apothecary sells.
Limbs.KIT = { Splint = 1, Bandage = 1 } :: { [string]: number }
Limbs.KIT_PRICE = 60 -- gold
Limbs.KIT_HOLD = 0.5 -- seconds the Buy prompt is held, so a stray tap never spends gold
Limbs.SHOP_RANGE = 12 -- studs
Limbs.HUB_HEAL_TIME = 20 -- seconds in the hub until every limb is healed

-- A landing at least this fast after at least this drop hurts a leg. 100 studs/s is a fall of about 25 studs.
Limbs.HARD_LANDING_SPEED = 100 -- studs/s
Limbs.HARD_LANDING_DROP = 20 -- studs; a knock that only spikes the speed is not a fall

Limbs.ONE_LEG_SPEED = 0.7
Limbs.TWO_LEG_SPEED = 0.5
Limbs.SPLINT_SPEED = 0.9
Limbs.LEG_JUMP = 0.6 -- jump multiplier with a broken leg
Limbs.ARM_DAMAGE = 0.7 -- weapon damage multiplier with a broken right arm
Limbs.ARM_COOLDOWN = 2 -- potion and food cooldown multiplier with a broken left arm
Limbs.REDRAW_TIME = 2 -- seconds before a weapon knocked out of the hand can be drawn again

-- What each attack does to a limb. `damage` replaces the HP damage. An attack that is not listed never injures.
Limbs.SOURCES = {
	Stomp = { group = "Leg", damage = Limbs.HEALTH, label = "The golem's stomp" },
	Combo = { group = "Arm", label = "The golem's hammer" },
	Swipe = { group = "Arm", label = "A claw swipe" },
	Bite = { group = "Leg", label = "A wolf's bite" },
	Blade = { group = "Arm", label = "A knight's blade" },
	Fall = { group = "Leg", damage = Limbs.HEALTH / 2, label = "A hard landing" }, -- one sprains, two break
} :: { [string]: { group: "Arm" | "Leg", damage: number?, label: string } }

-- What a broken right arm does to the damage of the weapon in it.
function Limbs.weaponMultiplier(character: Instance?): number
	return if Limbs.read(character, "RightArm") == "Broken" then Limbs.ARM_DAMAGE else 1
end

-- The character attribute that holds a limb's Status (unset means Normal).
function Limbs.attribute(limb: Limb): string
	return "Limb" .. limb
end

-- Reads a limb's status from a character.
function Limbs.read(character: Instance?, limb: Limb): Status
	local value = if character then character:GetAttribute(Limbs.attribute(limb)) else nil
	return if value == "Sprained" or value == "Broken" or value == "Splinted" then value else "Normal"
end

-- The limb a hit lands on: the body part if one is known, else the attack's group on the side nearer to `from`.
function Limbs.pick(group: "Arm" | "Leg", root: CFrame, from: Vector3, partName: string?): Limb
	local known: Limb? = if partName then Limbs.PARTS[partName] else nil
	if known then
		return known
	end
	local right = root.RightVector:Dot(from - root.Position) > 0
	if group == "Leg" then
		return if right then "RightLeg" else "LeftLeg"
	end
	return if right then "RightArm" else "LeftArm"
end

function Limbs.hardLanding(drop: number, speed: number): boolean
	return speed >= Limbs.HARD_LANDING_SPEED and drop >= Limbs.HARD_LANDING_DROP
end

-- The body part a hard landing hurts: the unbroken leg that is already worse off, so a second landing breaks the sprain.
function Limbs.landingLeg(left: number, right: number): string
	return if left > 0 and (left <= right or right <= 0) then "Left Leg" else "Right Leg"
end

-- A limb after `amount` damage. A broken limb takes no more; a splint holds until the limb breaks again.
function Limbs.damage(health: number, status: Status, amount: number): (number, Status)
	if status == "Broken" or not (amount > 0) then -- `not >` also refuses NaN
		return health, status
	end
	local left = math.max(0, health - amount)
	if left == 0 then
		return 0, "Broken"
	elseif status == "Splinted" then
		return left, status
	end
	return left, Limbs.stage(left)
end

-- The status of an unbroken, unsplinted limb with this much health.
function Limbs.stage(health: number): Status
	return if health <= Limbs.HEALTH / 2 then "Sprained" else "Normal"
end

-- The limb to treat next: the worst broken one if there is a splint, else the worst sprained one if there is a bandage.
function Limbs.nextTreatment(read: (Limb) -> Status, splints: number, bandages: number): Limb?
	for _, need in { { "Broken", splints }, { "Sprained", bandages } } :: { { any } } do
		if need[2] > 0 then
			for _, limb: Limb in Limbs.TREAT_ORDER do
				if read(limb) == need[1] then
					return limb
				end
			end
		end
	end
	return nil
end

-- True while a leg is broken: a boss felled like this earns the comeback card.
function Limbs.onOneLeg(character: Instance?): boolean
	return Limbs.read(character, "LeftLeg") == "Broken" or Limbs.read(character, "RightLeg") == "Broken"
end

-- Walk speed multiplier for the two legs. The dash is never slowed: it is how a hurt player leaves a boss ring.
function Limbs.walkMultiplier(left: Status, right: Status): number
	local broken = (if left == "Broken" then 1 else 0) + (if right == "Broken" then 1 else 0)
	if broken > 0 then
		return if broken == 2 then Limbs.TWO_LEG_SPEED else Limbs.ONE_LEG_SPEED
	end
	return if left == "Splinted" or right == "Splinted" then Limbs.SPLINT_SPEED else 1
end

return Limbs
