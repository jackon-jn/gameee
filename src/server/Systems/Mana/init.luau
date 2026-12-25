--!strict
-- Mana on the server (docs/MVP-SPEC.md "Mana"). A skill calls trySpend after its own checks and before its effect; there is
-- no remote, so a client can neither spend nor fill it. Not saved: everyone joins with a full bar.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Rules = require(ReplicatedStorage.Shared.Mana)

local Mana = {}

-- Takes `cost` from the player and returns true, or changes nothing and returns false when there is not enough.
function Mana.trySpend(player: Player, cost: number): boolean
	local fullAt = player:GetAttribute(Rules.ATTRIBUTE) :: number?
	local after = Rules.spend(fullAt, workspace:GetServerTimeNow(), cost)
	if after then
		player:SetAttribute(Rules.ATTRIBUTE, after)
	end
	return after ~= nil
end

return Mana
