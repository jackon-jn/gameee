--!strict
-- Hard landings (docs/MVP-SPEC.md "Limb injuries"): the server follows each character's fall and reports a landing that
-- is hard enough to hurt a leg. The client sends nothing. Never touches HP. Safe: the hub, the arrival hill, water,
-- surfing, seats, being carried, a glide or a second jump before the ground, and any teleport.
-- ponytail: trusts the replicated position, as all movement here does; Server Authority would be the real fix.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Limbs = require(ReplicatedStorage.Shared.Limbs)
local Pvp = require(ReplicatedStorage.Shared.Pvp)
local HubSafeZone = require(script.Parent.Parent.HubSafeZone)

local FALLING = 20 -- studs/s; faster down than this is a fall
local FEET = 5 -- studs below the root where a landing finds ground (3 to the soles, the rest for lag)
local WATER = 12 -- studs above and below the root to look for a water surface
local TELEPORT_SLACK = 5 -- studs a character may move in one step beyond twice what its speed explains
local TELEPORT_QUIET = 0.5 -- seconds; after a teleport the client still reports its old falling speed for a moment

type Track = { character: Model, at: Vector3, speed: number, quietUntil: number, top: number?, fastest: number }

local tracks: { [Player]: Track } = {}
local solid = RaycastParams.new()
solid.FilterType = Enum.RaycastFilterType.Exclude
solid.RespectCanCollide = true
local water = RaycastParams.new()
water.FilterType = Enum.RaycastFilterType.Include
water.FilterDescendantsInstances = { workspace.Terrain }

local Falls = {}

local function onSolidGround(character: Model, at: Vector3): boolean
	solid.FilterDescendantsInstances = { character }
	local ground = workspace:Spherecast(at, 1, Vector3.new(0, -FEET, 0), solid)
	if not ground or ground.Material == Enum.Material.Water then
		return false
	end
	local up = Vector3.new(0, WATER, 0)
	local surface = workspace:Raycast(at + up, -2 * up, water)
	return not surface or surface.Material ~= Enum.Material.Water
end

-- True on the step in which this player lands hard.
local function step(player: Player, dt: number): boolean
	local character = player.Character
	local hum = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if
		not character
		or not hum
		or not root
		or not root:IsA("BasePart")
		or hum.Health <= 0
		or hum.Sit
		or hum.PlatformStand
		or player:GetAttribute("Surfing")
		or player:GetAttribute("Riding")
		or character:GetAttribute("Ragdolled")
	then
		tracks[player] = nil
		return false
	end
	local at, velocity, now = root.Position, root.AssemblyLinearVelocity, os.clock()
	local track = tracks[player]
	if not track or track.character ~= character then
		tracks[player] =
			{ character = character, at = at, speed = velocity.Magnitude, quietUntil = 0, top = nil, fastest = 0 }
		return false
	end
	local explained = 2 * math.max(track.speed, velocity.Magnitude) * dt + TELEPORT_SLACK
	if (at - track.at).Magnitude > explained then
		track.quietUntil = now + TELEPORT_QUIET
	end
	track.at, track.speed = at, velocity.Magnitude
	if now < track.quietUntil then
		track.top = nil
		return false
	end
	local down = -velocity.Y
	if down > FALLING then
		if not track.top then
			-- plus the height already lost before the fall was fast enough to count
			track.top, track.fastest = at.Y + down ^ 2 / (2 * workspace.Gravity), 0
		end
		track.fastest = math.max(track.fastest, down)
		return false
	end
	local top = track.top
	track.top = nil
	return top ~= nil
		and Limbs.hardLanding(top - at.Y, track.fastest)
		and not HubSafeZone.inHub(at)
		and not Pvp.safe(at) -- the first-arrival hill
		and onSolidGround(character, at)
end

function Falls.start(landed: (player: Player) -> ())
	Players.PlayerRemoving:Connect(function(player)
		tracks[player] = nil
	end)
	RunService.Heartbeat:Connect(function(dt)
		for _, player in Players:GetPlayers() do
			if step(player, dt) then
				task.defer(landed, player) -- after every other landing rule: a fall that kills injures nothing
			end
		end
	end)
end

return Falls
