--!strict
-- Hub safe zone: characters run at 24 studs/s while inside the hub square (bounds from HubLayout), 16 outside,
-- plus the speed share of their bloodline's passive.
-- The server sets WalkSpeed and the Humanoid attribute BaseSpeed (the client Movement system multiplies it when sprinting); no remotes, nothing for the client to send.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Bloodlines = require(ReplicatedStorage.Shared.Bloodlines)
local H = require(ReplicatedStorage.Shared.HubLayout)
local WorldLayout = require(ReplicatedStorage.Shared.WorldLayout)

local HUB_SPEED = 24
local OUTSIDE_SPEED = 16
local CHECK_GAP = 0.25 -- seconds between checks

local HubSafeZone = {}

-- True inside the hub square, above ground.
function HubSafeZone.inHub(pos: Vector3): boolean
	-- The Starlight Abyss lies under part of the hub square: below half of UNDER_Y counts as underground.
	return math.abs(pos.X) <= H.HALF and math.abs(pos.Z) <= H.HALF and pos.Y > WorldLayout.UNDER_Y / 2
end

local function speedAt(pos: Vector3): number
	return if HubSafeZone.inHub(pos) then HUB_SPEED else OUTSIDE_SPEED
end

function HubSafeZone.start()
	while true do
		for _, player in Players:GetPlayers() do
			local char = player.Character
			local root = char and char:FindFirstChild("HumanoidRootPart")
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			if root and hum and root:IsA("BasePart") then
				local line = Bloodlines.get(player:GetAttribute("Bloodline")) -- the server's own attribute
				local speed = speedAt(root.Position) * (1 + if line then line.speed else 0)
				if hum:GetAttribute("BaseSpeed") ~= speed then
					hum:SetAttribute("BaseSpeed", speed)
				end
				if hum.WalkSpeed ~= speed then
					hum.WalkSpeed = speed
				end
			end
		end
		task.wait(CHECK_GAP)
	end
end

return HubSafeZone
