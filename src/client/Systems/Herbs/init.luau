--!strict
-- Herbs on this screen (docs/MVP-SPEC.md "Gathering"): the clues a lit lantern or a campfire shows on a plant (veins, spores that
-- rise or sink, a faint sound), the toast for a species just learnt, and the edge and countdown while poisoned.
local CollectionService = game:GetService("CollectionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local CombatUIConfig = require(ReplicatedStorage.Shared.CombatUIConfig)
local Crafting = require(ReplicatedStorage.Shared.Crafting)
local HerbData = require(ReplicatedStorage.Shared.HerbData)
local Items = require(ReplicatedStorage.Shared.Items)
local Net = require(ReplicatedStorage.Shared.Net)
local Banners = require(script.Parent.Banners)
local Sounds = require(script.Parent.Parent.Sounds)
local Theme = require(script.Parent.Parent.Theme)

local SCAN = 0.25 -- seconds
local SOUND_GAP = 4
local PALE = Color3.fromRGB(214, 236, 224) -- the same for both twins: only the direction tells them apart
local VIOLET = Color3.fromRGB(44, 16, 64)

local player = Players.LocalPlayer

local Herbs = {}

local spores: { [Instance]: Attachment } = {} -- by plant, while its clues show
local nextSound = 0

local function rootOf(who: Player): BasePart?
	local character = who.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

-- Sets on every scan, so a vein that streams in late is caught too.
local function veins(plant: Instance, on: boolean)
	for _, part in plant:GetDescendants() do
		if part.Name == "Vein" and part:IsA("BasePart") then
			part.Material = Enum.Material.Neon
			part.Color = PALE
			part.Transparency = if on then 0 else 1
		end
	end
end

local function hide(plant: Instance)
	local at = spores[plant]
	if at then
		at:Destroy()
		spores[plant] = nil
		veins(plant, false)
	end
end

local function newSpores(): Attachment
	local at = Instance.new("Attachment")
	at.Name = "Spores"
	local emitter = Instance.new("ParticleEmitter")
	emitter.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	emitter.Color = ColorSequence.new(PALE)
	emitter.LightEmission = 1
	emitter.Size = NumberSequence.new(0.22)
	emitter.Transparency = NumberSequence.new(0.2, 1)
	emitter.Lifetime = NumberRange.new(1.4)
	emitter.Rate = 4
	emitter.Speed = NumberRange.new(0.3)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Parent = at
	at.Parent = workspace.Terrain
	return at
end

local function show(plant: Model, species: HerbData.Species)
	veins(plant, true)
	local at = spores[plant] or newSpores()
	spores[plant] = at
	local box, size = plant:GetBoundingBox()
	at.WorldPosition = box.Position + Vector3.new(0, size.Y / 2 + 0.8, 0)
	local emitter = at:FindFirstChildOfClass("ParticleEmitter")
	if emitter then
		emitter.Acceleration = Vector3.new(0, if species.poison then -1.4 else 1.4, 0)
	end
end

local function scan()
	local lamps: { Vector3 } = {}
	for _, other in Players:GetPlayers() do
		local root = rootOf(other)
		if root and other:GetAttribute("IsLightOn") == true then
			table.insert(lamps, root.Position)
		end
	end
	for _, fire in CollectionService:GetTagged(Crafting.FIRE_TAG) do
		if fire:IsA("Model") and fire:IsDescendantOf(workspace) then
			table.insert(lamps, fire:GetPivot().Position)
		end
	end
	local mine = rootOf(player)
	local showing: { [Instance]: boolean } = {}
	local near: Vector3? = nil
	local nearDistance, nearPoison = HerbData.READ_RANGE, false
	for _, plant in CollectionService:GetTagged(HerbData.TAG) do
		if not plant:IsA("Model") or not plant:IsDescendantOf(workspace) then
			continue
		end
		local id = plant:GetAttribute("Species")
		local species = if type(id) == "string" then HerbData.SPECIES[id] else nil
		local position = plant:GetPivot().Position
		for _, lamp in lamps do
			if species and (lamp - position).Magnitude <= HerbData.READ_RANGE then
				showing[plant] = true
				show(plant, species)
				local distance = if mine then (mine.Position - position).Magnitude else math.huge
				if distance <= nearDistance then
					near, nearDistance, nearPoison = position, distance, species.poison
				end
				break
			end
		end
	end
	for plant in spores do
		if not showing[plant] then
			hide(plant)
		end
	end
	if near and os.clock() >= nextSound then
		nextSound = os.clock() + SOUND_GAP
		Sounds.play(if nearPoison then "PaperRustle" else "ShardTake", near, if nearPoison then 0.2 else 0.12, 24)
	end
end

-- A dark violet band along each screen edge; the middle stays clear and nothing takes input.
local function buildPoison()
	local edge = Theme.screen("PoisonEdge", 2)
	edge.ScreenInsets = Enum.ScreenInsets.None
	local bands: { Frame } = {}
	for _, side in
		{
			{ anchor = Vector2.new(0, 0), size = UDim2.fromScale(0.1, 1), turn = 0 },
			{ anchor = Vector2.new(1, 0), size = UDim2.fromScale(0.1, 1), turn = 180 },
			{ anchor = Vector2.new(0, 0), size = UDim2.fromScale(1, 0.14), turn = 90 },
			{ anchor = Vector2.new(0, 1), size = UDim2.fromScale(1, 0.14), turn = 270 },
		}
	do
		local band = Instance.new("Frame")
		band.AnchorPoint = side.anchor
		band.Position = UDim2.fromScale(side.anchor.X, side.anchor.Y)
		band.Size = side.size
		band.BackgroundColor3 = VIOLET
		band.BorderSizePixel = 0
		band.Visible = false
		local fade = Instance.new("UIGradient")
		fade.Rotation = side.turn
		fade.Transparency = NumberSequence.new(0, 1)
		fade.Parent = band
		band.Parent = edge
		table.insert(bands, band)
	end

	local top = Theme.screen("PoisonLabel", 5)
	top.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	local label = Theme.label(top, "", { size = 15, bold = true, alignX = Enum.TextXAlignment.Center })
	label.AnchorPoint = Vector2.new(0.5, 1)
	label.Size = UDim2.fromOffset(160, 18)
	label.TextStrokeColor3 = Theme.INK
	label.TextStrokeTransparency = 0
	label.Visible = false

	-- Only the children are hidden: the Bag turns whole screens off and on again itself.
	RunService.Heartbeat:Connect(function()
		local untilAt = player:GetAttribute("PoisonedUntil")
		local left = if type(untilAt) == "number" then untilAt - workspace:GetServerTimeNow() else 0
		local on = left > 0
		label.Visible = on
		for _, band in bands do
			band.Visible = on
		end
		if on then
			local pulse = if GuiService.ReducedMotionEnabled then 0 else math.sin(os.clock() * 2.5) * 0.15
			for _, band in bands do
				band.BackgroundTransparency = 0.35 + pulse
			end
			local touch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
			label.Position = UDim2.new(0.5, 0, 1, -CombatUIConfig.stackTop(touch))
			label.Text = `Poisoned {math.ceil(left)} s`
		end
	end)
end

function Herbs.start()
	buildPoison()
	Net.onClient("Herbs.Known", function(species: any)
		local data = if type(species) == "string" then HerbData.SPECIES[species] else nil
		if data then
			Banners.toast(`You know this one: {(Items :: any)[data.id].name}`, data.tip)
		end
	end)
	while true do
		scan()
		task.wait(SCAN)
	end
end

return Herbs
