--!strict
-- Player versus player rules (pure): where nobody can be hurt by a player, and how much of a hit a player takes from one.
local HubLayout = require(script.Parent.HubLayout)
local WorldLayout = require(script.Parent.WorldLayout)

local Pvp = {}

Pvp.SHARE = 0.55 -- damage a player takes from a player, compared to a monster

-- On the arrival ground or the first-arrival hill, so nobody is struck down while appearing. Elsewhere is open to
-- fights. The Starlight Abyss lies under the hub: below half of UNDER_Y counts as outside.
function Pvp.safe(position: Vector3): boolean
	local flat = Vector2.new(position.X, position.Z)
	local arrival, hill = HubLayout.ARRIVAL, HubLayout.HILL
	return position.Y > WorldLayout.UNDER_Y / 2
		and ((flat - arrival.at).Magnitude <= arrival.radius or (flat - hill.at).Magnitude <= hill.radius)
end

return Pvp
