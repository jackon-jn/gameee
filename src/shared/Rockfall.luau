--!strict
-- Falling rocks in the deep mines (docs/MVP-SPEC.md "Falling rocks"): the numbers and the two rules. Pure: the server
-- decides with it and the client draws with it. What a rock does to a leg is Limbs.SOURCES.Rockfall.
local Rockfall = {}

Rockfall.VEIN = "Starglass" -- the MiningConfig kind whose blows shake the roof
Rockfall.AT = 0.5 -- of the vein's health: the blow that brings it down to this loosens one rock
Rockfall.NEAR = 24 -- studs from the vein in which the nearest player is the one under the rock
Rockfall.WARNING = 2 -- seconds between the first dust and the landing
Rockfall.RADIUS = 5 -- studs around the landing that get hurt, drawn as the ring
Rockfall.TALL = 8 -- studs above or below the landing that still count, so another level is safe
Rockfall.FLOOR = 12 -- studs below a player to look for ground
Rockfall.ROOF = 120 -- studs above a player to look for a roof: no roof, no rock
Rockfall.HEAR = 150 -- studs: who is told about it

-- Whether a blow that took the vein from `before` to `after` is the one that loosens the rock.
function Rockfall.loosens(before: number, after: number, max: number): boolean
	local line = max * Rockfall.AT
	return before > line and after <= line
end

-- Whether somebody whose middle is at `at` is under a rock that lands on `spot`.
function Rockfall.hits(spot: Vector3, at: Vector3): boolean
	local x, z = at.X - spot.X, at.Z - spot.Z
	return x * x + z * z <= Rockfall.RADIUS ^ 2 and math.abs(at.Y - spot.Y) <= Rockfall.TALL
end

return Rockfall
