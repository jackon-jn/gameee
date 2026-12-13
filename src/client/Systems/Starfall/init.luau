--!strict
-- Shows falling stars (beam, streak, impact) and star shards (glow), and the "holding a shard" chip (docs/MVP-SPEC.md, Starfall).
local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Net = require(ReplicatedStorage.Shared.Net)
local Banners = require(script.Parent.Banners)
local Sounds = require(script.Parent.Parent.Sounds)
local Theme = require(script.Parent.Parent.Theme)

local VIOLET = Color3.fromRGB(196, 170, 255)
local BEAM_HEIGHT = 400
local SKY_OFFSET = Vector3.new(160, 320, 90) -- where the streak starts, relative to the landing
local SHAKE_RANGE = 60
local SHAKE_SECONDS = 0.3
local SHAKE_SIZE = 0.6

local player = Players.LocalPlayer

local function effectPart(position: Vector3, size: Vector3): Part
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Size = size
	part.Position = position
	return part
end

local function shake(position: Vector3)
	local camera = workspace.CurrentCamera
	if not camera or (camera.CFrame.Position - position).Magnitude > SHAKE_RANGE then
		return
	end
	local started = os.clock()
	local rng = Random.new()
	RunService:BindToRenderStep("StarfallShake", Enum.RenderPriority.Camera.Value + 1, function()
		local left = 1 - (os.clock() - started) / SHAKE_SECONDS
		if left <= 0 then
			RunService:UnbindFromRenderStep("StarfallShake")
			return
		end
		local cam = workspace.CurrentCamera
		if cam then
			cam.CFrame *= CFrame.new(
				rng:NextNumber(-1, 1) * SHAKE_SIZE * left,
				rng:NextNumber(-1, 1) * SHAKE_SIZE * left,
				0
			)
		end
	end)
end

local function impact(position: Vector3)
	local spot = effectPart(position + Vector3.new(0, 2, 0), Vector3.one)
	spot.Transparency = 1
	local light = Instance.new("PointLight")
	light.Color = VIOLET
	light.Range = 50
	light.Brightness = 10
	light.Parent = spot
	local burst = Instance.new("ParticleEmitter")
	burst.Color = ColorSequence.new(VIOLET)
	burst.LightEmission = 1
	burst.Size = NumberSequence.new(1.2, 0)
	burst.Lifetime = NumberRange.new(0.6, 1.2)
	burst.Speed = NumberRange.new(15, 35)
	burst.SpreadAngle = Vector2.new(180, 180)
	burst.Rate = 0
	burst.Parent = spot
	spot.Parent = workspace
	burst:Emit(45)
	TweenService:Create(light, TweenInfo.new(0.9), { Brightness = 0 }):Play()
	Debris:AddItem(spot, 2)
	Sounds.play("StarImpact", position)
	shake(position)
end

local function onFall(position: Vector3, landsAt: number, label: string)
	if typeof(position) ~= "Vector3" or type(landsAt) ~= "number" or type(label) ~= "string" then
		return
	end
	local wait = math.max(0.1, landsAt - workspace:GetServerTimeNow())
	Banners.toast("A star is falling", label, VIOLET, true)

	local beam = effectPart(position + Vector3.new(0, BEAM_HEIGHT / 2, 0), Vector3.new(BEAM_HEIGHT, 4, 4))
	beam.CFrame = CFrame.new(beam.Position) * CFrame.Angles(0, 0, math.pi / 2) -- cylinder axis is X; stand it up
	beam.Shape = Enum.PartType.Cylinder
	beam.Material = Enum.Material.SmoothPlastic
	beam.Color = VIOLET
	beam.Transparency = 0.6
	local glow = Instance.new("PointLight")
	glow.Color = VIOLET
	glow.Range = 40
	glow.Brightness = 3
	glow.Parent = beam
	beam.Parent = workspace
	Debris:AddItem(beam, wait)

	local streak = effectPart(position + SKY_OFFSET, Vector3.one * 3)
	streak.Shape = Enum.PartType.Ball
	streak.Material = Enum.Material.Neon
	streak.Color = Color3.new(1, 1, 1)
	local top = Instance.new("Attachment")
	top.Position = Vector3.new(0, 1.5, 0)
	top.Parent = streak
	local bottom = Instance.new("Attachment")
	bottom.Position = Vector3.new(0, -1.5, 0)
	bottom.Parent = streak
	local trail = Instance.new("Trail")
	trail.Attachment0 = top
	trail.Attachment1 = bottom
	trail.Color = ColorSequence.new(VIOLET)
	trail.LightEmission = 1
	trail.Lifetime = 0.8
	trail.Transparency = NumberSequence.new(0, 1)
	trail.Parent = streak
	streak.Parent = workspace
	TweenService:Create(streak, TweenInfo.new(wait, Enum.EasingStyle.Linear), { Position = position }):Play()
	Debris:AddItem(streak, wait)
	Sounds.play("StarFall", position)

	task.delay(wait, impact, position)
end

local function decorate(shard: Instance)
	if not shard:IsA("BasePart") or shard:FindFirstChild("ShardGlow") then
		return
	end
	local light = Instance.new("PointLight")
	light.Name = "ShardGlow"
	light.Color = VIOLET
	light.Range = 16
	light.Brightness = 2
	light.Parent = shard
	local sparkle = Instance.new("ParticleEmitter")
	sparkle.Color = ColorSequence.new(VIOLET)
	sparkle.LightEmission = 1
	sparkle.Size = NumberSequence.new(0.4, 0)
	sparkle.Lifetime = NumberRange.new(0.8, 1.4)
	sparkle.Speed = NumberRange.new(1, 3)
	sparkle.Rate = 6
	sparkle.SpreadAngle = Vector2.new(180, 180)
	sparkle.Parent = shard
end

-- After a take, the shard nearest to the player has its prompt switched off for this client.
local function hideNearestPrompt()
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return
	end
	local best: BasePart? = nil
	local bestDistance = math.huge
	for _, shard in CollectionService:GetTagged("StarShard") do
		if shard:IsA("BasePart") then
			local distance = (shard.Position - root.Position).Magnitude
			if distance < bestDistance then
				best, bestDistance = shard, distance
			end
		end
	end
	local prompt = if best then best:FindFirstChildOfClass("ProximityPrompt") else nil
	if prompt then
		prompt.Enabled = false
	end
end

local function buildChip()
	local screen = Theme.screen("StarShardChip", 15)
	local chip = Theme.panel(screen, "Chip")
	chip.AnchorPoint = Vector2.new(0.5, 1)
	chip.Position = UDim2.fromScale(0.5, 0.86)
	chip.Size = UDim2.fromScale(0.5, 0.06)
	local limit = Instance.new("UISizeConstraint")
	limit.MinSize = Vector2.new(0, 30)
	limit.MaxSize = Vector2.new(380, 44)
	limit.Parent = chip
	local text = Theme.label(chip, "Star shard: your next forge is Starforged", {
		size = Theme.TEXT_SMALL,
		color = VIOLET,
		alignX = Enum.TextXAlignment.Center,
	})
	text.TextScaled = true
	text.Size = UDim2.fromScale(1, 1)
	local function refresh()
		chip.Visible = player:GetAttribute("StarShard") == true
	end
	player:GetAttributeChangedSignal("StarShard"):Connect(refresh)
	refresh()
end

local Starfall = {}

function Starfall.start()
	Net.onClient("Starfall.Fall", onFall)
	Net.onClient("Starfall.Taken", function(ok: boolean, message: string)
		if type(message) ~= "string" then
			return
		end
		if ok then
			Banners.toast("You hold a star shard", message, VIOLET)
			Sounds.play("ShardTake")
			hideNearestPrompt()
		else
			Banners.toast(message, nil, Theme.MUTED)
		end
	end)
	for _, shard in CollectionService:GetTagged("StarShard") do
		decorate(shard)
	end
	CollectionService:GetInstanceAddedSignal("StarShard"):Connect(decorate)
	buildChip()
end

return Starfall
