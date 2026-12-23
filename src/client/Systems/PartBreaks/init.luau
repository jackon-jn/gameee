--!strict
-- What a broken boss limb looks like (docs/MVP-SPEC.md "Part breaks"): an arm falls off in pieces and stays hidden, a
-- leg goes dark, with a crack, dust and a jolt for players nearby. Reads the model's attributes; nothing is sent.
local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local FeelConfig = require(ReplicatedStorage.Shared.FeelConfig)
local Rules = require(ReplicatedStorage.Shared.PartBreaks)
local Feel = require(script.Parent.Parent.Feel)
local Sounds = require(script.Parent.Parent.Sounds)

local RANGE = 250 -- studs from the camera within which a break is drawn and heard
local LIE_TIME, FADE_TIME = 8, 1.5 -- seconds the pieces lie on the ground, then fade
local DARKEN = 0.35
local STUMP = "Shoulder" -- the golem's shoulder stays on when its arm is gone

-- the model with the attributes -> the model that is drawn (a creature's look is a separate local model)
local watched: { [Model]: Model? } = setmetatable({}, { __mode = "k" }) :: any
local colors: { [BasePart]: Color3 } = setmetatable({}, { __mode = "k" }) :: any

local function partsOf(body: Model, limb: string): { BasePart }
	local list = {}
	for _, part in body:GetDescendants() do
		if part:IsA("BasePart") and part:GetAttribute(Rules.PART_ATTRIBUTE) == limb then
			table.insert(list, part)
		end
	end
	return list
end

-- The lasting look: fallen arms hidden, broken legs dark. LocalTransparencyModifier, because the server resets every
-- part's Transparency on each swipe.
local function dress(model: Model, limb: any)
	local broken = Rules.broken(model, limb)
	for _, part in partsOf(watched[model] :: Model, limb) do
		if part.Name == STUMP then
			continue
		end
		part.LocalTransparencyModifier = if Rules.gone(model, part) then 1 else 0
		if broken and not colors[part] then
			colors[part] = part.Color
			part.Color = part.Color:Lerp(Color3.new(), 1 - DARKEN)
		elseif not broken and colors[part] then
			part.Color = colors[part]
			colors[part] = nil
		end
	end
end

local function dust(at: Vector3, size: number)
	local attachment = Instance.new("Attachment")
	attachment.WorldPosition = at
	attachment.Parent = workspace.Terrain
	local smoke = Instance.new("ParticleEmitter")
	smoke.Enabled = false
	smoke.Texture = "rbxasset://textures/particles/smoke_main.dds"
	smoke.Color = ColorSequence.new(Color3.fromRGB(150, 140, 126))
	smoke.Size = NumberSequence.new(size * 0.4, size)
	smoke.Transparency = NumberSequence.new(0.35, 1)
	smoke.Lifetime = NumberRange.new(0.8, 1.6)
	smoke.Speed = NumberRange.new(size, size * 2)
	smoke.SpreadAngle = Vector2.new(180, 180)
	smoke.Drag = 3
	smoke.Parent = attachment
	smoke:Emit(24)
	Debris:AddItem(attachment, 2)
end

-- A copy of the piece drops to the ground, lies there and fades. Tweened, not simulated: a loose boulder would push
-- the player's character on this client.
local function drop(part: BasePart, model: Model, params: RaycastParams)
	local piece = part:Clone()
	piece:ClearAllChildren()
	for _, tag in CollectionService:GetTags(piece) do
		piece:RemoveTag(tag)
	end
	piece.Anchored = true
	piece.CanCollide, piece.CanQuery, piece.CanTouch = false, false, false
	piece.LocalTransparencyModifier = 0
	piece.CFrame = part.CFrame
	piece.Parent = workspace
	local away = (part.Position - model:GetPivot().Position) * Vector3.new(1, 0, 1)
	local rest = part.Position + (if away.Magnitude > 0.1 then away.Unit * part.Size.Magnitude * 0.3 else Vector3.zero)
	local hit = workspace:Raycast(rest + Vector3.new(0, 20, 0), Vector3.new(0, -200, 0), params)
	local thin = math.min(part.Size.X, part.Size.Y, part.Size.Z)
	local ground = (if hit then hit.Position.Y else model:GetPivot().Position.Y) + thin * 0.4
	local time = math.sqrt(2 * math.max(part.Position.Y - ground, 1) / workspace.Gravity) + 0.35
	local tilt = CFrame.Angles(math.rad(90), 0, math.rad((#model.Name * 37 + part.Size.Y * 13) % 60 - 30))
	local goal = CFrame.new(rest.X, ground, rest.Z) * part.CFrame.Rotation * tilt
	TweenService:Create(piece, TweenInfo.new(time, Enum.EasingStyle.Bounce), { CFrame = goal }):Play()
	task.delay(time * 0.4, dust, Vector3.new(rest.X, ground, rest.Z), thin)
	TweenService:Create(
		piece,
		TweenInfo.new(FADE_TIME, Enum.EasingStyle.Linear, Enum.EasingDirection.Out, 0, false, LIE_TIME),
		{ Transparency = 1 }
	):Play()
	Debris:AddItem(piece, LIE_TIME + FADE_TIME)
end

local function burst(model: Model, limb: any)
	local body = watched[model] :: Model
	local parts = partsOf(body, limb)
	if #parts == 0 and body.PrimaryPart then
		parts = { body.PrimaryPart } -- a wolf's fur is one mesh: only the dust, the sound and its limp show it
	end
	local camera = workspace.CurrentCamera
	if #parts == 0 or camera == nil or (camera.CFrame.Position - parts[1].Position).Magnitude > RANGE then
		return
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { workspace.Terrain }
	local biggest = parts[1]
	for _, part in parts do
		if part.Size.Magnitude > biggest.Size.Magnitude then
			biggest = part
		end
		if Rules.gone(model, part) and part.Name ~= STUMP then
			drop(part, model, params)
		end
	end
	dust(biggest.Position, math.max(biggest.Size.Magnitude * 0.4, 2))
	Sounds.play("BoneBreak", biggest.Position, 1, RANGE)
	local boss = body == model
	if boss then
		Sounds.play("Rumble", biggest.Position)
	end
	local character = Players.LocalPlayer.Character
	Feel.hit(
		if boss then FeelConfig.BOSS_DEATH_TIER else FeelConfig.BOSS_HIT_TIER,
		biggest.Position,
		if character then { character } else nil
	)
end

-- Shows the breaks of `model` on `body`. Again with a new body when a creature streams back in.
local function watch(model: Model, body: Model)
	local known = watched[model] ~= nil
	watched[model] = body
	for _, limb: Rules.Limb in Rules.ORDER do
		local was = Rules.broken(model, limb)
		if was then
			dress(model, limb)
		end
		if known then
			continue
		end
		model:GetAttributeChangedSignal(Rules.attribute(limb)):Connect(function()
			local now = Rules.broken(model, limb)
			if now == was then
				return
			end
			was = now
			if now then
				burst(model, limb)
			end
			dress(model, limb)
		end)
	end
end

local function watchBoss(instance: Instance)
	if instance:IsA("Model") and type(instance:GetAttribute("BossId")) == "string" then
		watch(instance, instance)
	end
end

local PartBreaks = {}

-- For the Ecosystem client: `look` is the creature's local model at the origin. A knight's pieces are named by place.
function PartBreaks.creature(model: Model, look: Model, parts: { BasePart })
	if model:GetAttribute("EcoSpecies") == "Knight" then
		for _, part in parts do
			local group: any = Rules.limbAt(part.Position)
			if group then
				Rules.tag(part, group, part.Position.X > 0)
			end
		end
	end
	watch(model, look)
end

function PartBreaks.start()
	CollectionService:GetInstanceAddedSignal("Enemy"):Connect(watchBoss)
	for _, model in CollectionService:GetTagged("Enemy") do
		watchBoss(model)
	end
end

return PartBreaks
