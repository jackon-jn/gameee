--!strict
-- Hub safe zone: characters run at 24 studs/s while inside the hub square (bounds from HubLayout), 16 outside.
-- The server sets WalkSpeed; no remotes, nothing for the client to send.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local H = require(ReplicatedStorage.Shared.HubLayout)

local HUB_SPEED = 24
local OUTSIDE_SPEED = 16
local CHECK_GAP = 0.25 -- seconds between checks

local HubSafeZone = {}

local function speedAt(pos: Vector3): number
	return if math.abs(pos.X) <= H.HALF and math.abs(pos.Z) <= H.HALF then HUB_SPEED else OUTSIDE_SPEED
end

function HubSafeZone.start()
	while true do
		for _, player in Players:GetPlayers() do
			local char = player.Character
			local root = char and char:FindFirstChild("HumanoidRootPart")
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			if root and hum and root:IsA("BasePart") then
				local speed = speedAt(root.Position)
				if hum.WalkSpeed ~= speed then
					hum.WalkSpeed = speed
				end
			end
		end
		task.wait(CHECK_GAP)
	end
end

return HubSafeZone
