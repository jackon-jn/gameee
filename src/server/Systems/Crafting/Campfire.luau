--!strict
-- Builds one campfire from parts on the ground (docs/MVP-SPEC.md "Crafting and campfire"). Nothing on it collides,
-- touches or answers a raycast. The flame is the map fires' cel flame (Shared.VisualDirection.FIRE).
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Crafting = require(ReplicatedStorage.Shared.Crafting)
local GlowConfig = require(ReplicatedStorage.Shared.GlowConfig)
local VisualDirection = require(ReplicatedStorage.Shared.VisualDirection)

local FIRE = VisualDirection.FIRE
local SCALE = FIRE.CAMPFIRE / FIRE.REF_SIZE
local STONES = 7
local STONE = Color3.fromRGB(96, 92, 88)
local BARK = Color3.fromRGB(82, 58, 40)
local WHITE, BLACK = Color3.new(1, 1, 1), Color3.new()

local Campfire = {}

local function piece(
	model: Model,
	name: string,
	size: Vector3,
	at: CFrame,
	color: Color3,
	material: Enum.Material
): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.CFrame = at
	part.Color = color
	part.Material = material
	part.Anchored = true
	part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = false, false, false, false
	part.Parent = model
	return part
end

local function curve(values: { number }, scale: number): NumberSequence
	local points = {}
	for i, v in values do
		table.insert(points, NumberSequenceKeypoint.new((i - 1) / (#values - 1), v * scale))
	end
	return NumberSequence.new(points)
end

local function emitter(at: Attachment, layer: VisualDirection.FireLayer, texture: string, color: ColorSequence)
	local e = Instance.new("ParticleEmitter")
	e.Texture = texture
	e.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid8x8
	e.FlipbookMode = Enum.ParticleFlipbookMode.Loop
	e.FlipbookFramerate = NumberRange.new(24)
	e.FlipbookStartRandom = true
	e.Rate = layer.rate
	e.Lifetime = NumberRange.new(layer.life[1], layer.life[2])
	e.Speed = NumberRange.new(layer.speed[1] * SCALE, layer.speed[2] * SCALE)
	e.Size = curve(layer.size, SCALE)
	e.Transparency = curve(layer.alpha, 1)
	e.LightEmission = layer.emission
	e.LightInfluence = 0
	e.Brightness = layer.brightness
	e.ZOffset = layer.zOffset
	e.Color = color
	e.Rotation = NumberRange.new(-12, 12)
	e.SpreadAngle = Vector2.new(layer.spread, layer.spread)
	e.Acceleration = Vector3.new(0, FIRE.RISE * SCALE, 0)
	e.Parent = at
	return e
end

local function shades(lighter: number, darker: number): ColorSequence
	return ColorSequence.new({
		ColorSequenceKeypoint.new(0, GlowConfig.FLAME:Lerp(WHITE, lighter)),
		ColorSequenceKeypoint.new(0.5, GlowConfig.FLAME),
		ColorSequenceKeypoint.new(1, GlowConfig.FLAME:Lerp(BLACK, darker)),
	})
end

-- The model's pivot is `ground`. The caller parents it: the client reads tagged parts once, when they arrive.
function Campfire.build(ground: Vector3): Model
	local model = Instance.new("Model")
	model.Name = "Campfire"
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	local base = CFrame.new(ground)
	for i = 1, STONES do
		local turn = base * CFrame.Angles(0, i / STONES * 2 * math.pi, 0)
		local size = Vector3.new(0.9, 0.7 + i % 3 * 0.15, 0.7)
		piece(model, "Stone", size, turn * CFrame.new(0, 0.2, -1.5), STONE, Enum.Material.Slate)
	end
	for i = 1, 3 do
		local turn = base * CFrame.Angles(0, i / 3 * 2 * math.pi, 0)
		local log = turn * CFrame.new(0, 0.55, -0.55) * CFrame.Angles(math.rad(-32), 0, 0)
		piece(model, "Log", Vector3.new(0.4, 0.4, 2), log, BARK, Enum.Material.Wood)
	end

	local heart = piece(model, "Heart", Vector3.one, base * CFrame.new(0, 0.8, 0), GlowConfig.FLAME, Enum.Material.Neon)
	heart.Shape = Enum.PartType.Ball
	heart.Transparency = GlowConfig.FLAME_CORE.transparency
	model.PrimaryPart = heart
	heart.PivotOffset = CFrame.new(0, -0.8, 0)

	local at = Instance.new("Attachment")
	at.Name = "Hearth"
	emitter(at, FIRE.core, FIRE.FLAME_TEXTURE, shades(0.7, 0.2))
	emitter(at, FIRE.flame, FIRE.FLAME_TEXTURE, shades(0.35, 0.55))
	local smoke = emitter(at, FIRE.smoke, FIRE.SMOKE_TEXTURE, ColorSequence.new(FIRE.SMOKE_COLOR))
	smoke.LightInfluence = 1 -- lit by the scene: grey by day, dark at night
	smoke.Rotation = NumberRange.new(0, 360)
	smoke.RotSpeed = NumberRange.new(-FIRE.SMOKE_SPIN, FIRE.SMOKE_SPIN)
	smoke.Drag = FIRE.SMOKE_DRAG
	smoke.WindAffectsDrag = true
	smoke.Acceleration = Vector3.new(0, FIRE.SMOKE_RISE * SCALE, 0)
	at.Parent = heart

	local light = Instance.new("PointLight")
	light.Color = GlowConfig.FLAME
	light.Brightness = 1.6
	light.Range = 22
	light.Shadows = false
	light.Parent = heart
	CollectionService:AddTag(light, "TorchFlicker")
	heart:SetAttribute("Loop", "FireLoop")
	CollectionService:AddTag(heart, "AmbientLoop")
	CollectionService:AddTag(model, Crafting.FIRE_TAG)
	return model
end

return Campfire
