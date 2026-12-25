--!strict
-- Arrivals server: players take the arrival pads (tag ArrivalPad) in turn, so a wave of joins or respawns spreads out
-- instead of stacking on one pad (docs/spec/HUB.md, "Royal capital pilot").
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")

local Arrivals = {}

local turn = 0

local function nextPad(player: Player)
	local pads = CollectionService:GetTagged("ArrivalPad")
	if #pads > 0 then
		turn = turn % #pads + 1
		player.RespawnLocation = pads[turn] :: SpawnLocation
	end
end

local function onPlayer(player: Player)
	nextPad(player)
	player.CharacterAdded:Connect(function()
		nextPad(player) -- for the respawn after this one
	end)
end

function Arrivals.start()
	Players.PlayerAdded:Connect(onPlayer)
	for _, player in Players:GetPlayers() do
		onPlayer(player)
	end
end

return Arrivals
