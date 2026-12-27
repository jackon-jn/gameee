--!strict
-- Fall damage: the server follows each character's height and takes health when it lands after a long drop. The client
-- sends nothing. No damage in the hub, on safe ground (Pvp.safe), on water, while surfing, seated or carried
-- (PlatformStand); a ForceField protects.
-- ponytail: trusts the replicated position, as all movement here does; Server Authority would be the real fix.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local BodyConfig = require(ReplicatedStorage.Shared.BodyConfig)
local Pvp = require(ReplicatedStorage.Shared.Pvp)
local SurfConfig = require(ReplicatedStorage.Shared.SurfConfig)

local FALLING = -20 -- studs/s; faster down than this is a fall
local FEET = 5 -- studs below the root where a landing finds ground (3 to the soles, the rest for a jump on landing)
local TELEPORT_QUIET = 0.5 -- seconds
local WATER = 12 -- studs above and below the root to look for a water surface

type Fall = { char: Model, top: number, speed: number }

local FallDamage = {}

local quietUntil: { [Player]: number } = {} -- after a server teleport
local falls: { [Player]: Fall } = {}
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.RespectCanCollide = true
local waterParams = RaycastParams.new()
waterParams.FilterType = Enum.RaycastFilterType.Include
waterParams.FilterDescendantsInstances = { workspace.Terrain }

local function onSolidGround(char: Model, root: BasePart): boolean
	params.FilterDescendantsInstances = { char }
	local hit = workspace:Spherecast(root.Position, 1, Vector3.new(0, -FEET, 0), params)
	if hit == nil or hit.Material == Enum.Material.Water then
		return false
	end
	local up = Vector3.new(0, WATER, 0)
	local water = workspace:Raycast(root.Position + up, -2 * up, waterParams)
	return water == nil or water.Material ~= Enum.Material.Water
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
		or char:GetAttribute("Ragdolled")
		or char:GetAttribute("Diving")
		or os.clock() < (quietUntil[player] or 0)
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
	if
		fall.char ~= char
		or not onSolidGround(char, root)
		or SurfConfig.inHub(root.Position)
		or Pvp.safe(root.Position)
	then
		return
	end
	local damage = BodyConfig.fallDamage(BodyConfig.fallDrop(fall.top - y, fall.speed))
	if damage > 0 then
		hum:TakeDamage(damage)
	end
end

-- Ends the current fall without damage (a teleport by the server). The owning client still reports its old falling
-- speed for a moment, so new falls wait too.
function FallDamage.forget(player: Player)
	falls[player] = nil
	quietUntil[player] = os.clock() + TELEPORT_QUIET
end

function FallDamage.start()
	Players.PlayerRemoving:Connect(function(player)
		falls[player] = nil
		quietUntil[player] = nil
	end)
	RunService.Heartbeat:Connect(function()
		for _, player in Players:GetPlayers() do
			step(player)
		end
	end)
end

return FallDamage
