--!strict
-- Headless spec for Waystones.refusal (`lune run test`).
local Waystones = require(script.Parent.Waystones)

local function state(change: { [string]: any }?): Waystones.State
	local s: any = {
		targetId = "b",
		targetExists = true,
		unlocked = { a = true, b = true },
		atId = "a",
		atDistance = 5,
		now = 100,
		lastTripAt = 0,
		lastDamageAt = 0,
		alive = true,
		travelling = false,
	}
	local changes: { [string]: any } = change or {}
	for key, value in changes do
		s[key] = value
	end
	return s
end

local function nowhereMap(): Waystones.State
	local s = state({ fromMap = true })
	s.atId = nil
	return s
end

return function()
	assert(Waystones.refusal(state()) == nil, "base state is allowed")
	assert(Waystones.refusal(state({ alive = false })) == "You cannot travel right now", "dead")
	assert(Waystones.refusal(state({ travelling = true })) == "Already travelling", "travelling")
	assert(Waystones.refusal(state({ targetExists = false })) == "Unknown waystone", "unknown")
	assert(Waystones.refusal(state({ unlocked = { a = true } })) == "Not discovered yet", "locked")
	local nowhere = state()
	nowhere.atId = nil
	assert(Waystones.refusal(nowhere) == "Stand at a waystone", "no stone")
	assert(Waystones.refusal(state({ atDistance = Waystones.USE_RANGE + 0.1 })) == "Stand at a waystone", "too far")
	assert(Waystones.refusal(state({ atDistance = Waystones.USE_RANGE })) == nil, "exactly USE_RANGE is allowed")
	assert(Waystones.refusal(state({ atId = "b" })) == "You are already here", "same stone")
	-- from the map: no stone to stand at, but the other rules still hold
	assert(Waystones.refusal(state({ fromMap = true, atDistance = 900 })) == nil, "map trip from anywhere")
	assert(Waystones.refusal(nowhereMap()) == nil, "map trip with no stone known")
	assert(
		Waystones.refusal(state({ fromMap = true, atId = "b" })) == "You are already here",
		"map trip, standing at target"
	)
	assert(
		Waystones.refusal(state({ fromMap = true, atId = "b", atDistance = 400 })) == nil,
		"far from the target stone"
	)
	assert(
		Waystones.refusal(state({ fromMap = true, atDistance = 900, unlocked = { a = true } })) == "Not discovered yet",
		"map: locked"
	)
	assert(Waystones.refusal(state({ fromMap = true, lastDamageAt = 99 })) == "Not while in combat", "map: combat")
	assert(Waystones.refusal(state({ fromMap = true, lastTripAt = 99 })) == "The stone is recharging", "map: cooldown")
	assert(Waystones.refusal(state({ atDistance = 900 })) == "Stand at a waystone", "plain call keeps the stand rule")
	assert(
		Waystones.refusal(state({ lastTripAt = 100 - Waystones.COOLDOWN + 0.1 })) == "The stone is recharging",
		"cooldown"
	)
	assert(Waystones.refusal(state({ lastTripAt = 100 - Waystones.COOLDOWN })) == nil, "cooldown exactly elapsed")
	assert(
		Waystones.refusal(state({ lastDamageAt = 100 - Waystones.COMBAT_LOCK + 0.1 })) == "Not while in combat",
		"combat"
	)
	assert(Waystones.refusal(state({ lastDamageAt = 100 - Waystones.COMBAT_LOCK })) == nil, "combat exactly elapsed")
end
