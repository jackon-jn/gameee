--!strict
-- Players new to the story: they have finished no chapter yet (ReaderRank, MemoryBook). Bosses never appear close to
-- them (WorldEvent, RoamingBoss).
local Players = game:GetService("Players")

local Newcomers = {}

-- True while one of them stands within `radius` studs of `at`, measured flat. Those `except` answers true for don't
-- count: they came for the boss.
function Newcomers.near(at: Vector3, radius: number, except: ((Player) -> boolean)?): boolean
	for _, player in Players:GetPlayers() do
		local rank = player:GetAttribute("ReaderRank")
		local character = player.Character
		if character and (type(rank) ~= "number" or rank <= 1) then
			local p = character:GetPivot().Position
			local close = Vector2.new(p.X - at.X, p.Z - at.Z).Magnitude <= radius
			if close and not (except and except(player)) then
				return true
			end
		end
	end
	return false
end

return Newcomers
