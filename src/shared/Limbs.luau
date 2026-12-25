--!strict
-- Limb injuries: names, numbers and the pure rules (docs/MVP-SPEC.md "Limb injuries"). The server `Limbs` system holds
-- each player's state and applies these; clients read the result from character attributes (`Limbs.attribute`).
export type Limb = "LeftArm" | "RightArm" | "LeftLeg" | "RightLeg"
export type Status = "Normal" | "Sprained" | "Broken" | "Splinted"
export type Remedy = "Splint" | "Bandage" -- item ids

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
Limbs.SPRAIN_HEALTH = 20 -- what a limb that becomes Sprained is left with; less than any full boss blow or hard landing
Limbs.RECOVER_DELAY = 10 -- seconds without a limb hit before a Normal or Splinted limb recovers, or a sprain beside a fire heals
Limbs.RECOVER_RATE = 6 -- limb health per second

Limbs.TREAT_TIME = 2 -- seconds standing still to put a splint on
Limbs.TREAT_MOVE = 2 -- studs the player may drift before it is interrupted
Limbs.SPLINT_TIME = 60 -- seconds from splinted to healed
Limbs.FIRE_SPLINT_TIME = 20 -- the same beside a campfire (Shared.Crafting)
Limbs.STARTER_SPLINTS = 2 -- free per session
Limbs.TREAT_ORDER = { "LeftLeg", "RightLeg", "RightArm", "LeftArm" } :: { Limb } -- what slows you down most first
Limbs.HELP_PROMPT = "SplintPrompt" -- the ProximityPrompt on a hurt player's root
Limbs.HELP_RANGE = 8 -- studs from a hurt player to treat them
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
Limbs.ARM_DAMAGE = 0.7 -- weapon, pickaxe and axe damage multiplier with a broken right arm
Limbs.ARM_COOLDOWN = 2 -- potion and food cooldown multiplier with a broken left arm
Limbs.REDRAW_TIME = 2 -- seconds before a weapon knocked out of the hand can be drawn again

-- What clients show, looks and sound only.
Limbs.WRAP_TIME = 60 -- seconds a linen wrap stays on a limb after it is treated
Limbs.BLOOD_EVERY = 6 -- studs walked with a broken limb between two blood marks
Limbs.BLOOD_TIME = 10 -- seconds a blood mark lasts
Limbs.HEART_BROKEN = 0.35 -- how hard the heart beats with two broken limbs; a boss at your side is 1
Limbs.HEART_NIGHT = 0.25 -- and with one broken leg at night

-- What each attack does to a limb. `damage` replaces the HP damage. An attack that is not listed never injures.
Limbs.SOURCES = {
	Stomp = { group = "Leg", damage = Limbs.HEALTH, label = "The golem's stomp" },
	Combo = { group = "Arm", label = "The golem's hammer" },
	Swipe = { group = "Arm", label = "A claw swipe" },
	Bite = { group = "Leg", label = "A wolf's bite" },
	Blade = { group = "Arm", label = "A knight's blade" },
	Fall = { group = "Leg", damage = Limbs.HEALTH / 2, label = "A hard landing" }, -- the first sprains, the second breaks
	Rockfall = { group = "Leg", damage = Limbs.HEALTH / 2, label = "A falling rock" },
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

-- The body part a hard landing or a falling rock hurts: the unbroken leg that is already worse off, so a second one
-- breaks the sprain.
function Limbs.landingLeg(left: number, right: number): string
	return if left > 0 and (left <= right or right <= 0) then "Left Leg" else "Right Leg"
end

-- A limb after `amount` damage. One hit on a Normal limb at most sprains it, however hard it is. A broken limb takes no
-- more; a splint holds until the limb breaks again.
function Limbs.damage(health: number, status: Status, amount: number): (number, Status)
	if status == "Broken" or not (amount > 0) then -- `not >` also refuses NaN
		return health, status
	end
	local left = math.max(0, health - amount)
	if status == "Normal" and left <= Limbs.HEALTH / 2 then
		return Limbs.SPRAIN_HEALTH, "Sprained"
	end
	return left, if left == 0 then "Broken" else status
end

-- What heals a limb in this state, for the player themselves and for a friend.
function Limbs.remedy(status: Status): Remedy?
	return if status == "Broken" then "Splint" elseif status == "Sprained" then "Bandage" else nil
end

-- Lost health comes back by itself, but a sprain or a break waits for a treatment.
function Limbs.recovers(status: Status): boolean
	return status == "Normal" or status == "Splinted"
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

-- How hard the player's own injuries make the heart beat, 0 (silent) to 1.
function Limbs.heartbeat(character: Instance?, night: boolean): number
	local broken = 0
	for _, limb: Limb in Limbs.ORDER do
		broken += if Limbs.read(character, limb) == "Broken" then 1 else 0
	end
	if broken >= 2 then
		return Limbs.HEART_BROKEN
	end
	return if night and Limbs.onOneLeg(character) then Limbs.HEART_NIGHT else 0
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
