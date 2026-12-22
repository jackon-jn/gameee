--!strict
-- Player versus player rules (pure): where nobody can be hurt by a player, and how much of a hit a player takes from one.
local HubLayout = require(script.Parent.HubLayout)
local WorldLayout = require(script.Parent.WorldLayout)

local Pvp = {}

Pvp.SHARE = 0.55 -- damage a player takes from a player, compared to a monster

-- Inside the hub square. The Starlight Abyss lies under part of it: below half of UNDER_Y counts as outside.
function Pvp.safe(position: Vector3): boolean
	return math.abs(position.X) <= HubLayout.HALF
		and math.abs(position.Z) <= HubLayout.HALF
		and position.Y > WorldLayout.UNDER_Y / 2
end

return Pvp
