--!strict
-- Player versus player rules (pure): where nobody can be hurt by a player, and how much of a hit a player takes from one.
local HubLayout = require(script.Parent.HubLayout)
local WorldLayout = require(script.Parent.WorldLayout)

local Pvp = {}

Pvp.SHARE = 0.55 -- damage a player takes from a player, compared to a monster

-- On the arrival ground, so nobody is struck down while appearing. The rest of the hub is open to fights. The Starlight
-- Abyss lies under it: below half of UNDER_Y counts as outside.
function Pvp.safe(position: Vector3): boolean
	local arrival = HubLayout.ARRIVAL
	return (Vector2.new(position.X, position.Z) - arrival.at).Magnitude <= arrival.radius
		and position.Y > WorldLayout.UNDER_Y / 2
end

return Pvp
