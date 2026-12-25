--!strict
-- Hub speed: characters run at 24 studs/s while inside the hub square, 16 outside, plus the speed share of their
-- bloodline's passive (where players may fight is Shared.Pvp, not this square). The server sets WalkSpeed, times the
-- Humanoid attribute SpeedShare (slows and boosts, Combat.Pace; applied at once when it changes), and the attribute
-- BaseSpeed (the client Movement system does the same sum when sprinting); no remotes, nothing for the client to send.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Bloodlines = require(ReplicatedStorage.Shared.Bloodlines)
local MovementConfig = require(ReplicatedStorage.Shared.MovementConfig)
local SurfConfig = require(ReplicatedStorage.Shared.SurfConfig)

local HUB_SPEED = 24
local OUTSIDE_SPEED = 16
local CHECK_GAP = 0.25 -- seconds between checks

local HubSafeZone = {}

local hooked: { [Humanoid]: true } = setmetatable({}, { __mode = "k" }) :: any

-- True inside the hub square, above ground.
function HubSafeZone.inHub(pos: Vector3): boolean
	return SurfConfig.inHub(pos)
end

local function apply(player: Player, hum: Humanoid, root: BasePart)
	local line = Bloodlines.get(player:GetAttribute("Bloodline")) -- the server's own attribute
	local boost = player:GetAttribute("AdminSpeed") -- set by server DevTools for an admin only
	local base = (if HubSafeZone.inHub(root.Position) then HUB_SPEED else OUTSIDE_SPEED)
		* (1 + if line then line.speed else 0)
		* (if type(boost) == "number" then boost else 1)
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
				apply(player, hum, root)
				if not hooked[hum] then
					hooked[hum] = true
					hum:GetAttributeChangedSignal("SpeedShare"):Connect(function()
						apply(player, hum, root)
					end)
				end
			end
		end
		task.wait(CHECK_GAP)
	end
end

return HubSafeZone
