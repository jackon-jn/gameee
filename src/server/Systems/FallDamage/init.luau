--!strict
-- Fall damage: the server follows each character's height and takes health when it lands after a long drop. The client
-- sends nothing. No damage in the hub, on water, while surfing, seated or carried (PlatformStand); a ForceField protects.
-- ponytail: trusts the replicated position, as all movement here does; Server Authority would be the real fix.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local BodyConfig = require(ReplicatedStorage.Shared.BodyConfig)
local SurfConfig = require(ReplicatedStorage.Shared.SurfConfig)

local FALLING = -20 -- studs/s; faster down than this is a fall
local GROUND_RAY = 8

type Fall = { char: Model, top: number, speed: number }

local FallDamage = {}

local falls: { [Player]: Fall } = {}
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude

local function onSolidGround(char: Model, root: BasePart): boolean
	params.FilterDescendantsInstances = { char }
	local hit = workspace:Raycast(root.Position, Vector3.new(0, -GROUND_RAY, 0), params)
	return hit ~= nil and hit.Material ~= Enum.Material.Water
end

local function step(player: Player)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if
		not char
		or not hum
		or hum.Health <= 0
		or hum.Sit
		or hum.PlatformStand
		or player:GetAttribute("Surfing")
		or not root
		or not root:IsA("BasePart")
	then
		falls[player] = nil
		return
	end
	local y, vy = root.Position.Y, root.AssemblyLinearVelocity.Y
	local fall = falls[player]
	if vy < FALLING then
		if not fall or fall.char ~= char then
			-- The height already lost before the fall was fast enough to count.
			falls[player] = { char = char, top = y + vy ^ 2 / (2 * BodyConfig.GRAVITY), speed = -vy }
		else
			fall.speed = math.max(fall.speed, -vy)
		end
		return
	end
	if not fall then
		return
	end
	falls[player] = nil
	if fall.char ~= char or not onSolidGround(char, root) or SurfConfig.inHub(root.Position) then
		return
	end
	local damage = BodyConfig.fallDamage(BodyConfig.fallDrop(fall.top - y, fall.speed))
	if damage > 0 then
		hum:TakeDamage(damage)
	end
end

function FallDamage.start()
	Players.PlayerRemoving:Connect(function(player)
		falls[player] = nil
	end)
	RunService.Heartbeat:Connect(function()
		for _, player in Players:GetPlayers() do
			step(player)
		end
	end)
end

return FallDamage
