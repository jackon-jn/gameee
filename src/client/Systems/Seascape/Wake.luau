--!strict
-- Foam wake for Seascape: a flat trail of round white foam behind every surfer and sea mount on terrain water near the
-- camera. Swimmers get none (the round discs read as white circles coming off the body). Client-only visuals; nothing is sent to the server.
local Players = game:GetService("Players")

local MountConfig = require(game:GetService("ReplicatedStorage").Shared.MountConfig)
local VisualDirection = require(game:GetService("ReplicatedStorage").Shared.VisualDirection)

local Wake = {}

local RANGE = 300 -- studs from the camera; farther swimmers get no wake
local MIN_SPEED = 3 -- studs/s across the water before foam shows
local FOAM_PER_SPEED = 3.2 -- foam particles per second per stud/s of speed
local SPRAY_PER_SPEED = 1.6
local SURFACE_PROBE = 4 -- the surface is looked for this far above and below the root
local FOAM_TEXTURE = "rbxasset://textures/whiteCircle.png" -- built-in round white disc: bubbles, not smoke

type Wake = { attachment: Attachment, foam: ParticleEmitter, spray: ParticleEmitter }
local wakes: { [BasePart]: Wake } = setmetatable({}, { __mode = "k" }) :: any

local probe = RaycastParams.new()
probe.FilterType = Enum.RaycastFilterType.Include
probe.FilterDescendantsInstances = { workspace.Terrain }
probe.IgnoreWater = false

local function build(root: BasePart): Wake
	local attachment = Instance.new("Attachment")
	attachment.Name = "SeaWake"

	-- Flat foam: barely rising particles turned perpendicular to their velocity lie on the water and stay behind.
	local foam = Instance.new("ParticleEmitter")
	foam.Texture = FOAM_TEXTURE
	foam.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
	foam.EmissionDirection = Enum.NormalId.Top
	foam.Speed = NumberRange.new(0.05)
	foam.Lifetime = NumberRange.new(1.6, 2.6)
	foam.Rotation = NumberRange.new(0, 360)
	foam.RotSpeed = NumberRange.new(-20, 20)
	foam.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.8, 0.4), -- small and many: fewer, larger discs read as coins (seen in Studio)
		NumberSequenceKeypoint.new(0.35, 1.8, 0.6),
		NumberSequenceKeypoint.new(1, 2.6, 0.8),
	})
	foam.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.5, 0.15),
		NumberSequenceKeypoint.new(1, 1),
	})
	foam.LightEmission = 0.2
	foam.LightInfluence = 1 -- lit by the sky: unlit foam is a row of glowing discs at night
	foam.Color = ColorSequence.new(Color3.fromRGB(255, 255, 255))
	foam.Rate = 0
	foam.Parent = attachment

	-- Spray: small droplets thrown up and falling back.
	local spray = Instance.new("ParticleEmitter")
	spray.EmissionDirection = Enum.NormalId.Top
	spray.SpreadAngle = Vector2.new(35, 35)
	spray.Speed = NumberRange.new(5, 10)
	spray.Acceleration = Vector3.new(0, -40, 0)
	spray.Lifetime = NumberRange.new(0.35, 0.7)
	spray.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.7), NumberSequenceKeypoint.new(1, 0.2) })
	spray.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 1) })
	spray.LightEmission = 0.5
	spray.LightInfluence = 1
	spray.Color = ColorSequence.new(Color3.fromRGB(235, 250, 255))
	spray.Rate = 0
	spray.Parent = attachment

	attachment.Parent = root
	return { attachment = attachment, foam = foam, spray = spray }
end

-- One scan (Seascape calls it at 15 Hz): find every root near the camera at a water surface and set its foam rate.
function Wake.update(cameraPosition: Vector3)
	local tier = VisualDirection.TIERS[Players.LocalPlayer:GetAttribute("QualityTier") :: string]
		or VisualDirection.TIERS.Ultra
	local scale = 0.4 + 0.6 * tier.motes -- Performance keeps a thinner wake
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if not (root and root:IsA("BasePart")) then
			continue
		end
		local wake = wakes[root]
		local speed = 0
		local surface: Vector3? = nil
		local afloat = player:GetAttribute("Surfing") ~= nil or MountConfig.ridden(player) == "Water"
		if afloat and (root.Position - cameraPosition).Magnitude < RANGE then
			local hit = workspace:Raycast(
				root.Position + Vector3.new(0, SURFACE_PROBE, 0),
				Vector3.new(0, -2 * SURFACE_PROBE, 0),
				probe
			)
			if hit and hit.Material == Enum.Material.Water then
				local v = root.AssemblyLinearVelocity
				speed = Vector2.new(v.X, v.Z).Magnitude
				surface = hit.Position
			end
		end
		if surface and speed >= MIN_SPEED then
			wake = wake or build(root)
			wakes[root] = wake
			wake.attachment.WorldCFrame = CFrame.new(surface + Vector3.new(0, 0.15, 0))
			wake.foam.Rate = speed * FOAM_PER_SPEED * scale
			-- a surfer's board throws its own bow spray (Surf/Board)
			wake.spray.Rate = if player:GetAttribute("Surfing") == "Page" then 0 else speed * SPRAY_PER_SPEED * scale
		elseif wake then
			wake.foam.Rate = 0
			wake.spray.Rate = 0
		end
	end
end

return Wake
