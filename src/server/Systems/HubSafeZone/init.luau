--!strict
-- Hub safe zone: characters run at 24 studs/s while inside the hub square (Shared.Pvp.safe, where players also cannot
-- hurt each other), 16 outside. The server sets WalkSpeed, times the Humanoid attribute SpeedShare (slows and boosts,
-- Combat.Pace; applied at once when it changes), and the attribute BaseSpeed (the client Movement system does the same
-- sum when sprinting); no remotes, nothing for the client to send.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MovementConfig = require(ReplicatedStorage.Shared.MovementConfig)
local Pvp = require(ReplicatedStorage.Shared.Pvp)

local HUB_SPEED = 24
local OUTSIDE_SPEED = 16
local CHECK_GAP = 0.25 -- seconds between checks

local HubSafeZone = {}

local hooked: { [Humanoid]: true } = setmetatable({}, { __mode = "k" }) :: any

local function apply(hum: Humanoid, root: BasePart)
	local base = if Pvp.safe(root.Position) then HUB_SPEED else OUTSIDE_SPEED
	if hum:GetAttribute("BaseSpeed") ~= base then
		hum:SetAttribute("BaseSpeed", base)
	end
	local speed = base * MovementConfig.speedShare(hum:GetAttribute("SpeedShare"))
	if hum.WalkSpeed ~= speed then
		hum.WalkSpeed = speed
	end
end

function HubSafeZone.start()
	while true do
		for _, player in Players:GetPlayers() do
			local char = player.Character
			local root = char and char:FindFirstChild("HumanoidRootPart")
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			if root and hum and root:IsA("BasePart") then
				apply(hum, root)
				if not hooked[hum] then
					hooked[hum] = true
					hum:GetAttributeChangedSignal("SpeedShare"):Connect(function()
						apply(hum, root)
					end)
				end
			end
		end
		task.wait(CHECK_GAP)
	end
end

return HubSafeZone
