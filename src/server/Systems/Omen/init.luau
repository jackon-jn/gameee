--!strict
-- Sets today's omen (workspace attribute "Omen", an OmenConfig id) and moves it on at each UTC midnight; other systems
-- read the scales from here (docs/MVP-SPEC.md, Omen).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local OmenConfig = require(ReplicatedStorage.Shared.OmenConfig)

local Omen = {}

local function current(): OmenConfig.Omen
	return OmenConfig.today(os.time())
end

-- Gold and item multipliers for a mini-boss's payout today.
function Omen.bossScale(bossName: string): { gold: number, item: number }
	if current().boss == bossName then
		return { gold = OmenConfig.GOLD_SCALE, item = OmenConfig.ITEM_SCALE }
	end
	return { gold = 1, item = 1 }
end

-- Scale for the rare-weather gaps today.
function Omen.starGapScale(): number
	return if current().id == "Stars" then OmenConfig.STAR_GAP_SCALE else 1
end

function Omen.start()
	while true do
		workspace:SetAttribute("Omen", current().id)
		task.wait(OmenConfig.untilNext(os.time()) + 1)
	end
end

return Omen
