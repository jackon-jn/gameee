--!strict
-- Players new to the story: they have finished no chapter yet (ReaderRank, MemoryBook). Bosses never appear close to
-- them (WorldEvent, RoamingBoss).
local Players = game:GetService("Players")

local Newcomers = {}

-- True while one of them stands within `radius` studs of `at`, measured flat.
function Newcomers.near(at: Vector3, radius: number): boolean
	for _, player in Players:GetPlayers() do
		local rank = player:GetAttribute("ReaderRank")
		local character = player.Character
		if character and (type(rank) ~= "number" or rank <= 1) then
			local p = character:GetPivot().Position
			if Vector2.new(p.X - at.X, p.Z - at.Z).Magnitude <= radius then
				return true
			end
		end
	end
	return false
end

return Newcomers
