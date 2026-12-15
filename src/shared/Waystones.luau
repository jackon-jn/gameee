--!strict
-- Waystone fast-travel rules: timings and the pure refusal check (docs/MVP-SPEC.md, Waystones).
local Waystones = {}

Waystones.ASCENT = 1.8 -- seconds, three stepped rises
Waystones.PAN = 1.6 -- seconds, aerial pan with the cloud wipe
Waystones.DESCENT = 1.8 -- seconds, three stepped drops
Waystones.SHIELD = 3 -- seconds of spawn shield after arrival
Waystones.USE_RANGE = 14 -- studs from an unlocked stone to travel from it
Waystones.COOLDOWN = 8 -- seconds between trips
Waystones.COMBAT_LOCK = 5 -- seconds after damage before a trip is allowed
Waystones.AUTO_RANGE = 40 -- studs: walking this close to a stone unlocks it (the prompt still works too)

export type State = {
	targetId: string,
	targetExists: boolean,
	unlocked: { [string]: boolean },
	atId: string?, -- nearest stone the player has unlocked
	atDistance: number,
	now: number,
	lastTripAt: number,
	lastDamageAt: number,
	alive: boolean,
	travelling: boolean,
	fromMap: boolean?, -- the trip was started from the map: no need to stand at a stone
}

-- Returns why the trip is refused, or nil when allowed.
function Waystones.refusal(state: State): string?
	if not state.alive then
		return "You cannot travel right now"
	end
	if state.travelling then
		return "Already travelling"
	end
	if not state.targetExists then
		return "Unknown waystone"
	end
	if not state.unlocked[state.targetId] then
		return "Not discovered yet"
	end
	local atStone = state.atId ~= nil and state.atDistance <= Waystones.USE_RANGE
	if not atStone and state.fromMap ~= true then
		return "Stand at a waystone"
	end
	if atStone and state.atId == state.targetId then
		return "You are already here"
	end
	if state.now - state.lastTripAt < Waystones.COOLDOWN then
		return "The stone is recharging"
	end
	if state.now - state.lastDamageAt < Waystones.COMBAT_LOCK then
		return "Not while in combat"
	end
	return nil
end

return Waystones
