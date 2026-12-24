--!strict
-- Mana rules (docs/MVP-SPEC.md "Mana"). One number says it all: the server time at which a player's mana is full again.
-- It refills by itself, so nothing has to tick and every client can draw the bar from the player attribute alone.
local Mana = {}

Mana.MAX = 100
Mana.REGEN = 5 -- a second
Mana.ATTRIBUTE = "ManaFullAt" -- on the Player, written by the server only; nil = never spent, so full

local ROUNDING = 0.001 -- server time is a large number: spending exactly what is left must not fail on its last digits

-- How much there is at server time `now`.
function Mana.left(fullAt: number?, now: number): number
	return math.clamp(Mana.MAX - Mana.REGEN * ((fullAt or now) - now), 0, Mana.MAX)
end

-- The new full time after spending `cost`, or nil when there is not enough (or the cost is no sane number).
function Mana.spend(fullAt: number?, now: number, cost: number): number?
	if not (cost >= 0 and cost <= Mana.left(fullAt, now) + ROUNDING) then
		return nil
	end
	return math.max(fullAt or now, now) + cost / Mana.REGEN
end

-- How much `player` has right now, on the server or on any client.
function Mana.of(player: Player): number
	return Mana.left(player:GetAttribute(Mana.ATTRIBUTE) :: number?, workspace:GetServerTimeNow())
end

return Mana
