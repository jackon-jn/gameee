--!strict
-- Every few minutes tells all clients when the sleeping giant stirs (docs/MVP-SPEC.md, Giant).
local GAP_MIN = 180
local GAP_MAX = 360
local LEAD = 2 -- seconds between the attribute write and the stir, so every client moves together
local STIRS = { "Hand", "Head", "Breath" }

local rng = Random.new()

local Giant = {}

function Giant.start()
	while true do
		task.wait(rng:NextNumber(GAP_MIN, GAP_MAX))
		workspace:SetAttribute("GiantStir", STIRS[rng:NextInteger(1, #STIRS)])
		workspace:SetAttribute("GiantStirAt", workspace:GetServerTimeNow() + LEAD)
	end
end

return Giant
