--!strict
-- Forge client: the strike panel and altar panel, spark and shatter effects for everyone, and the floating result.
-- Also the anvil's side of tool upgrades (docs/MVP-SPEC.md "Gathering", "Rules: forging a tool").
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local ForgeRules = require(ReplicatedStorage.Shared.Forge)
local GatheringConfig = require(ReplicatedStorage.Shared.GatheringConfig)
local Items = require(ReplicatedStorage.Shared.Items)
local MiningConfig = require(ReplicatedStorage.Shared.MiningConfig)
local Mutations = require(ReplicatedStorage.Shared.Mutations)
local Net = require(ReplicatedStorage.Shared.Net)
local ReputationConfig = require(ReplicatedStorage.Shared.ReputationConfig)
local Banners = require(script.Parent.Banners)
local Hotbar = require(script.Parent.Hotbar)
local Feel = require(script.Parent.Parent.Feel)
local Sounds = require(script.Parent.Parent.Sounds)
local Theme = require(script.Parent.Parent.Theme)
local AltarPanel = require(script.AltarPanel)
local StrikePanel = require(script.StrikePanel)

local Forge = {}

export type Result = { name: string, userId: number, rarity: string, base: string, mutation: string? }

local SPARK_TEXTURE = "rbxasset://textures/particles/sparkles_main.dds"
local SPARK_RANGE = 120 -- studs from the camera beyond which a Forge.Hit or Forge.Shatter makes no sound or sparks
local HOT_COLOR = Color3.fromRGB(255, 244, 225)
local CLIMB_SECONDS = 1.5 -- local rarity climb before the result lands
local HOLD_SECONDS = 0.6 -- extra beat on Epic and better
local MUTATION_SECONDS = 0.7 -- mutation name comes after the rarity
local BIG_RANK = 4 -- Epic: hold, camera shake and light pillar
local TOAST_RANK = 5 -- Legendary is announced to the whole server
local MUTATION_TOAST_RANK = 3 -- a mutation on Rare or better is announced too
local SHAKE_RANGE = 30 -- studs from the anvil within which the camera shakes (fades with distance)
local SHAKE_TRAUMA = 0.4 -- was a +-0.175 stud random jolt for 0.35 s; trauma^2 * maxOffset 1.1 = 0.18 studs
local RING_POINTS = 6 -- mutation ring emitters around the floating display

local displayTemplate: Instance? = nil
local displays: { [BasePart]: Model } = {}
local hotUntil: { [BasePart]: number } = {}
local cooling: { [BasePart]: boolean } = {}
local toolJob: string? = nil -- the open strike panel's title when it raises a tool

local function localPlayerUserId(): number
	return Players.LocalPlayer.UserId
end

local function inRange(anvil: BasePart): boolean
	local camera = workspace.CurrentCamera
	return camera == nil or (camera.CFrame.Position - anvil.Position).Magnitude <= SPARK_RANGE
end

-- One burst of particles and a short flash of light above the anvil.
local function burst(anvil: BasePart, color: Color3, count: number, speed: NumberRange)
	local attachment = Instance.new("Attachment")
	attachment.Position = Vector3.new(0, anvil.Size.Y / 2 + 0.2, 0)
	local emitter = Instance.new("ParticleEmitter")
	emitter.Texture = SPARK_TEXTURE
	emitter.Rate = 0
	emitter.Enabled = false
	emitter.EmissionDirection = Enum.NormalId.Top
	emitter.SpreadAngle = Vector2.new(70, 70)
	emitter.Speed = speed
	emitter.Lifetime = NumberRange.new(0.4, 0.9)
	emitter.Acceleration = Vector3.new(0, -35, 0)
	emitter.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 0) })
	emitter.LightEmission = 1
	emitter.Color = ColorSequence.new(color)
	emitter.Parent = attachment
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = 14
	light.Brightness = 3
	light.Parent = attachment
	attachment.Parent = anvil
	emitter:Emit(count)
	TweenService:Create(light, TweenInfo.new(0.3), { Brightness = 0 }):Play()
	Debris:AddItem(attachment, 1.5)
end

-- White glow on the anvil while the blade is White-hot; a newer hit extends it.
local function setGlow(anvil: BasePart, seconds: number)
	local light = anvil:FindFirstChild("ForgeHotGlow")
	if not (light and light:IsA("PointLight")) then
		local created = Instance.new("PointLight")
		created.Name = "ForgeHotGlow"
		created.Color = HOT_COLOR
		created.Range = 18
		created.Brightness = 4
		created.Parent = anvil
		light = created
	end
	local glow = light :: PointLight
	glow.Enabled = true
	local endsAt = os.clock() + seconds
	hotUntil[anvil] = endsAt
	task.delay(seconds, function()
		if hotUntil[anvil] == endsAt then
			hotUntil[anvil] = nil
			glow.Enabled = false
		end
	end)
end

local function clearGlow(anvil: BasePart)
	hotUntil[anvil] = nil
	local light = anvil:FindFirstChild("ForgeHotGlow")
	if light and light:IsA("PointLight") then
		light.Enabled = false
	end
end

-- "Ward!" floats up from the anvil and fades.
local function wardFlash(anvil: BasePart)
	local tag = Instance.new("BillboardGui")
	tag.Size = UDim2.fromOffset(160, 44)
	tag.StudsOffsetWorldSpace = Vector3.new(0, 5, 0)
	tag.AlwaysOnTop = true
	tag.MaxDistance = SPARK_RANGE
	tag.Adornee = anvil
	local label =
		Theme.label(tag, "Ward!", { size = 28, title = true, color = Theme.GOLD, alignX = Enum.TextXAlignment.Center })
	label.Size = UDim2.fromScale(1, 1)
	tag.Parent = anvil
	local info = TweenInfo.new(0.9)
	TweenService:Create(tag, info, { StudsOffsetWorldSpace = Vector3.new(0, 7.5, 0) }):Play()
	TweenService:Create(label, info, { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	Debris:AddItem(tag, 1)
end

-- What the anvil would do with the tool in the local player's hand: nil without one, else the prompt's line and
-- whether it can start.
function Forge.upgrade(): (string?, boolean)
	local player = Players.LocalPlayer
	local tool = player.Character and player.Character:FindFirstChildOfClass("Tool")
	if not tool or not table.find(GatheringConfig.TOOLS, tool.Name) then
		return nil, false
	end
	local level = GatheringConfig.tierOf(player:GetAttribute(tool.Name .. "Tier"))
	local tier = GatheringConfig.TIERS[level + 1]
	if not tier then
		return `{GatheringConfig.TIERS[level].name} {tool.Name}: the best there is`, false
	end
	local ids: { string } = {}
	for id in tier.cost do
		table.insert(ids, id)
	end
	table.sort(ids)
	local all: { string } = {}
	local missing: { string } = {}
	local function add(text: string, have: number?, need: number)
		table.insert(all, text)
		if have and have < need then
			table.insert(missing, `{text} ({have})`)
		end
	end
	for _, id in ids do
		local need = tier.cost[id]
		add(`{need} {Items[id].name}`, Hotbar.counts()[id] or 0, need)
	end
	local gold = player:GetAttribute("Gold")
	local price = ReputationConfig.shown(player, tier.gold)
	local name = `{tier.name} {tool.Name}`
	if not price then
		return `{name}: the smith will not serve you`, false
	end
	add(`{price} gold`, if type(gold) == "number" then gold else nil, price)
	if #missing > 0 then
		return `{name} needs {table.concat(missing, ", ")}`, false
	end
	return `{name}: {table.concat(all, ", ")}`, true
end

local function paintPrompt(anvil: Instance)
	local prompt = anvil:FindFirstChildOfClass("ProximityPrompt")
	if not prompt then
		return
	end
	local text = Forge.upgrade()
	prompt.ActionText = if cooling[anvil :: BasePart] then "Cooling..." elseif text then "Upgrade" else "Forge"
	prompt.ObjectText = text or "Anvil"
end

local function paintPrompts()
	for _, anvil in CollectionService:GetTagged("ForgeAnvil") do
		paintPrompt(anvil)
	end
end

-- Local only: the anvil's prompt reads "Cooling..." until the server cooldown is over.
local function coolPrompt(anvil: BasePart)
	local prompt = anvil:FindFirstChildOfClass("ProximityPrompt")
	if not prompt then
		return
	end
	cooling[anvil] = true
	paintPrompt(anvil)
	prompt.Enabled = false
	task.delay(ForgeRules.COOLDOWN, function()
		cooling[anvil] = nil
		if prompt.Parent then
			paintPrompt(anvil)
			local forger = anvil:GetAttribute("Forger")
			prompt.Enabled = not (type(forger) == "string" and forger ~= "")
		end
	end)
end

local function watchCharacter(character: Model)
	character.ChildAdded:Connect(paintPrompts)
	character.ChildRemoved:Connect(paintPrompts)
	paintPrompts()
end

-- Every strike, for everyone in range: sparks, a clink, the White-hot glow and the Ward flash.
function Forge.Hit(anvil: BasePart, hit: StrikePanel.Hit)
	if StrikePanel.anvil() == anvil then
		StrikePanel.update(hit)
	end
	if not inRange(anvil) then
		return
	end
	local hot = hit.hotFor > 0
	if hot then
		setGlow(anvil, hit.hotFor)
	end
	if hit.warded then
		wardFlash(anvil)
	end
	local color = if hot then HOT_COLOR elseif hit.warded then Theme.GOLD else Theme.EMBER
	burst(anvil, color, if hot or hit.warded then 40 else 18, NumberRange.new(12, 26))
	Sounds.play("Anvil", anvil, if hot then 1.4 else nil)
end

-- The blade shattered: a shard burst and a crack for everyone in range; the forger loses the panel and is told.
function Forge.Shatter(anvil: BasePart, shatter: { name: string, rarity: string, base: string })
	local mine = StrikePanel.anvil() == anvil
	clearGlow(anvil)
	if mine then
		StrikePanel.close()
		coolPrompt(anvil)
		local rarity = ForgeRules.rarity(shatter.rarity)
		local color = if rarity then rarity.color else Theme.EMBER
		if toolJob then -- the tool survives; part of the materials do not
			Banners.toast(`{toolJob} shattered`, "Some of the materials are lost.", color)
		else
			Banners.toast(`Shattered — {shatter.rarity} {shatter.base} lost`, nil, color)
		end
	end
	if inRange(anvil) then
		local rarity = ForgeRules.rarity(shatter.rarity)
		burst(anvil, if rarity then rarity.color else Theme.EMBER, 70, NumberRange.new(18, 38))
		Sounds.play("StarImpact", anvil, 0.7) -- the crack; no glass-break cue in Sounds.IDS yet
		Sounds.play("AnvilMiss", anvil)
	end
end
-- Seconds the local reveal takes before the result is fully shown.
local function revealSeconds(rank: number, hasMutation: boolean): number
	return CLIMB_SECONDS
		+ (if rank >= BIG_RANK then HOLD_SECONDS else 0)
		+ (if hasMutation then MUTATION_SECONDS else 0)
end

-- Tall thin neon pillar plus light at the anvil, fading out over about 2 s.
local function lightPillar(anvil: BasePart, color: Color3)
	local pillar = Instance.new("Part")
	pillar.Shape = Enum.PartType.Cylinder
	pillar.Size = Vector3.new(40, 1.2, 1.2)
	pillar.CFrame = CFrame.new(anvil.Position + Vector3.new(0, 20, 0)) * CFrame.Angles(0, 0, math.rad(90))
	pillar.Anchored = true
	pillar.CanCollide = false
	pillar.CanQuery = false
	pillar.CanTouch = false
	pillar.CastShadow = false
	pillar.Material = Enum.Material.Neon
	pillar.Color = color
	pillar.Transparency = 0.2
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = 30
	light.Brightness = 4
	light.Parent = pillar
	pillar.Parent = workspace
	local info = TweenInfo.new(2)
	TweenService:Create(pillar, info, { Transparency = 1 }):Play()
	TweenService:Create(light, info, { Brightness = 0 }):Play()
	Debris:AddItem(pillar, 2.2)
end

-- Dark ink splash plus gold motes at the anvil (one Emit each, under 60 particles).
local function inkBurst(anvil: BasePart)
	local attachment = Instance.new("Attachment")
	attachment.Position = Vector3.new(0, anvil.Size.Y / 2 + 0.2, 0)
	local layers: { { color: Color3, count: number, size: number, glow: boolean } } = {
		{ color = Theme.INK, count = 30, size = 0.9, glow = false },
		{ color = Theme.GOLD, count = 20, size = 0.4, glow = true },
	}
	for _, layer in layers do
		local emitter = Instance.new("ParticleEmitter")
		emitter.Texture = SPARK_TEXTURE
		emitter.Rate = 0
		emitter.Enabled = false
		emitter.EmissionDirection = Enum.NormalId.Top
		emitter.SpreadAngle = Vector2.new(60, 60)
		emitter.Speed = NumberRange.new(8, 20)
		emitter.Lifetime = NumberRange.new(0.8, 1.6)
		emitter.Acceleration = Vector3.new(0, -12, 0)
		emitter.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, layer.size),
			NumberSequenceKeypoint.new(1, 0),
		})
		emitter.LightEmission = if layer.glow then 1 else 0
		emitter.Color = ColorSequence.new(layer.color)
		emitter.Parent = attachment
		emitter:Emit(layer.count)
	end
	attachment.Parent = anvil
	Debris:AddItem(attachment, 2)
end

-- What every client sees and hears for an Epic-or-better result at the anvil.
local function bigMoment(anvil: BasePart, color: Color3)
	lightPillar(anvil, color)
	inkBurst(anvil)
	Sounds.play("Bell", anvil)
	Feel.shake(SHAKE_TRAUMA, anvil.Position, SHAKE_RANGE)
end

-- Colours the display model's blade; Finest reuses it for the plinth items.
function Forge.tint(model: Model, color: Color3)
	local blade = model:FindFirstChild("Blade", true)
	if blade and blade:IsA("BasePart") then
		blade.Color = color
	end
end

-- Particles in the mutation's colour circling the floating display (they move with the model).
local function mutationRing(model: Model, primary: BasePart, color: Color3)
	local ringPart = Instance.new("Part")
	ringPart.Name = "MutationRing"
	ringPart.Size = Vector3.one
	ringPart.Transparency = 1
	ringPart.Anchored = true
	ringPart.CanCollide = false
	ringPart.CanQuery = false
	ringPart.CanTouch = false
	ringPart.CFrame = primary.CFrame
	for i = 1, RING_POINTS do
		local angle = (i / RING_POINTS) * math.pi * 2
		local attachment = Instance.new("Attachment")
		attachment.Position = Vector3.new(math.cos(angle) * 2.4, 0, math.sin(angle) * 2.4)
		local emitter = Instance.new("ParticleEmitter")
		emitter.Texture = SPARK_TEXTURE
		emitter.Rate = 3
		emitter.Lifetime = NumberRange.new(0.8, 1.2)
		emitter.Speed = NumberRange.new(0.5, 1.5)
		emitter.EmissionDirection = Enum.NormalId.Top
		emitter.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.4), NumberSequenceKeypoint.new(1, 0) })
		emitter.LightEmission = 1
		emitter.Color = ColorSequence.new(color)
		emitter.Parent = attachment
		attachment.Parent = ringPart
	end
	ringPart.Parent = model
end

local function getTemplate(): Instance?
	if displayTemplate and displayTemplate.Parent then
		return displayTemplate
	end
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	displayTemplate = if assets then assets:FindFirstChild("ForgeDisplay") else nil
	return displayTemplate
end

local function showDisplay(anvil: BasePart, result: Result, rarity: ForgeRules.Rarity, climb: boolean)
	local previous = displays[anvil]
	if previous then
		displays[anvil] = nil
		previous:Destroy()
	end
	local template = getTemplate()
	local model: Model
	if template and template:IsA("Model") then
		model = template:Clone()
	else
		model = Instance.new("Model")
		local blade = Instance.new("Part")
		blade.Name = "Blade"
		blade.Size = Vector3.new(0.4, 3.5, 0.15)
		blade.Parent = model
		model.PrimaryPart = blade
	end
	local primary = model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart", true)
	if not primary or not anvil.Parent then
		model:Destroy()
		return
	end
	model.PrimaryPart = primary
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.Anchored = true
			part.CanCollide = false
			part.CanQuery = false
			part.CanTouch = false
		end
	end
	local mutation = if result.mutation then Mutations.get(result.mutation) else nil

	local tag = Instance.new("BillboardGui")
	tag.Size = UDim2.fromOffset(280, 70)
	tag.StudsOffset = Vector3.new(0, 2.6, 0)
	tag.MaxDistance = 120
	tag.Adornee = primary
	local base = `{result.rarity} {result.base}`
	local top =
		Theme.label(tag, base, { size = 20, title = true, color = rarity.color, alignX = Enum.TextXAlignment.Center })
	top.Size = UDim2.fromScale(1, 0.55)
	local bottom = Theme.label(
		tag,
		`forged by {result.name}`,
		{ size = 14, color = Theme.MUTED, alignX = Enum.TextXAlignment.Center }
	)
	bottom.Position = UDim2.fromScale(0, 0.55)
	bottom.Size = UDim2.fromScale(1, 0.4)
	tag.Parent = model

	-- Everything the result shows once it has landed (the climb ends here; others see it at once).
	local function land()
		Forge.tint(model, rarity.color)
		top.Text = base
		top.TextColor3 = rarity.color
	end
	local function revealMutation()
		if not mutation or not result.mutation then
			return
		end
		local highlight = Instance.new("Highlight")
		highlight.Adornee = model
		highlight.OutlineColor = mutation.color
		highlight.FillTransparency = 1
		highlight.DepthMode = Enum.HighlightDepthMode.Occluded
		highlight.Parent = model
		top.Text = `{result.mutation} {base}`
		top.TextColor3 = mutation.color
		mutationRing(model, primary, mutation.color)
	end
	local lifetime = ForgeRules.DISPLAY_SECONDS
	if climb then
		lifetime += revealSeconds(rarity.rank, mutation ~= nil)
		-- Cycle Common upward, slowing down, and land on the real rarity.
		local steps = math.max(rarity.rank, 1)
		local delays: { number } = {}
		local total = 0
		for i = 1, steps do
			delays[i] = 1 + (i - 1) * 0.8
			total += delays[i]
		end
		top.Text = ForgeRules.RARITIES[1].id
		top.TextColor3 = ForgeRules.RARITIES[1].color
		Sounds.play("Reveal", anvil)
		task.spawn(function()
			for i = 1, steps do
				local step = ForgeRules.RARITIES[i]
				if step then
					top.Text = step.id
					top.TextColor3 = step.color
				end
				task.wait(delays[i] / total * CLIMB_SECONDS)
				if not model.Parent then
					return
				end
			end
			land()
			if rarity.rank >= BIG_RANK then
				bigMoment(anvil, rarity.color)
				task.wait(HOLD_SECONDS)
			end
			if model.Parent then
				revealMutation()
			end
		end)
	else
		land()
		if rarity.rank >= BIG_RANK then
			bigMoment(anvil, rarity.color)
		end
		revealMutation()
	end

	model.Parent = workspace
	displays[anvil] = model
	local t0 = os.clock()
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function()
		local t = os.clock() - t0
		if t > lifetime or not anvil.Parent or not model.Parent then
			conn:Disconnect()
			if displays[anvil] == model then
				displays[anvil] = nil
			end
			model:Destroy()
			return
		end
		local pos = anvil.Position + Vector3.new(0, 4 + math.sin(t * 2.2) * 0.4, 0)
		model:PivotTo(CFrame.new(pos) * CFrame.Angles(0, t * 1.6, 0))
	end)
end

function Forge.Result(anvil: BasePart, result: Result)
	local rarity = ForgeRules.rarity(result.rarity)
	if not rarity then
		return
	end
	clearGlow(anvil)
	if StrikePanel.anvil() == anvil then
		StrikePanel.close()
	end
	local isLocal = result.userId == localPlayerUserId()
	task.spawn(showDisplay, anvil, result, rarity, isLocal)
	local mutation = if result.mutation then Mutations.get(result.mutation) else nil
	if isLocal then
		coolPrompt(anvil)
	end
	if rarity.rank >= TOAST_RANK or (mutation and rarity.rank >= MUTATION_TOAST_RANK) then
		local title = `{if result.mutation then result.mutation .. " " else ""}{result.rarity} {result.base}`
		-- The forger sees the toast after the reveal, so it does not spoil the climb.
		task.delay(if isLocal then revealSeconds(rarity.rank, mutation ~= nil) else 0, function()
			Banners.toast(
				title,
				`forged by {result.name}`,
				if mutation then mutation.color else rarity.color,
				nil,
				if isLocal then nil else 30 -- somebody else's news grows old
			)
		end)
	end
end

-- A tool was raised a tier: sparks and the reveal sound for everyone near, the news for its owner.
function Forge.Tooled(anvil: BasePart, userId: number, tool: string, level: number)
	clearGlow(anvil)
	if inRange(anvil) then
		burst(anvil, Theme.GOLD, 70, NumberRange.new(18, 38))
		Sounds.play("Reveal", anvil)
	end
	if userId ~= localPlayerUserId() then
		return
	end
	if StrikePanel.anvil() == anvil then
		StrikePanel.close()
	end
	coolPrompt(anvil)
	local opened: string? = nil
	for _, kind in MiningConfig.KINDS do
		if kind.tool == tool and kind.tier == level then
			opened = if tool == "Pickaxe" then `{kind.name}s can be mined now` else `{kind.name} can be chopped now`
		end
	end
	Banners.toast(`{GatheringConfig.TIERS[level].name} {tool} forged`, opened, Theme.GOLD, true)
end

-- The session ended without a result: close the panel and tell the player.
function Forge.Cancel(anvil: BasePart)
	clearGlow(anvil)
	StrikePanel.close()
	Banners.toast("The forge went cold.", nil, Theme.MUTED)
end

local function watchAnvil(anvil: Instance)
	if not anvil:IsA("BasePart") then
		return
	end
	local tag = Instance.new("BillboardGui")
	tag.Name = "ForgingTag"
	tag.Size = UDim2.fromOffset(220, 28)
	tag.StudsOffsetWorldSpace = Vector3.new(0, 4, 0)
	tag.MaxDistance = 60
	tag.Adornee = anvil
	local label = Theme.label(tag, "", { size = 18, title = true, alignX = Enum.TextXAlignment.Center })
	label.Size = UDim2.fromScale(1, 1)
	anvil.ChildAdded:Connect(function(child) -- the server's prompt streams in on its own
		if child:IsA("ProximityPrompt") then
			paintPrompt(anvil)
		end
	end)
	paintPrompt(anvil)
	local function refresh()
		local forger = anvil:GetAttribute("Forger")
		local name = if type(forger) == "string" then forger else ""
		tag.Enabled = name ~= ""
		label.Text = `{name} is forging...`
	end
	anvil:GetAttributeChangedSignal("Forger"):Connect(refresh)
	refresh()
	tag.Parent = anvil
end

local function isResult(value: any): boolean
	return type(value) == "table"
		and type(value.name) == "string"
		and type(value.rarity) == "string"
		and type(value.base) == "string"
		and (value.mutation == nil or type(value.mutation) == "string")
end

local function isHit(value: any): boolean
	return type(value) == "table"
		and type(value.value) == "number"
		and type(value.rarity) == "string"
		and type(value.heat) == "number"
		and type(value.hotFor) == "number"
		and type(value.risk) == "number"
		and type(value.riskAfter) == "number"
		and type(value.warded) == "boolean"
end

function Forge.start()
	for _, anvil in CollectionService:GetTagged("ForgeAnvil") do
		watchAnvil(anvil)
	end
	CollectionService:GetInstanceAddedSignal("ForgeAnvil"):Connect(watchAnvil)
	task.spawn(function() -- look the display model up once, off the result path
		local assets = ReplicatedStorage:WaitForChild("Assets", 10)
		displayTemplate = if assets then assets:WaitForChild("ForgeDisplay", 10) else nil
	end)

	AltarPanel.start()
	local player = Players.LocalPlayer
	player.CharacterAdded:Connect(function(character) -- respawn: nothing stays open
		StrikePanel.close()
		AltarPanel.close()
		watchCharacter(character)
	end)
	if player.Character then
		watchCharacter(player.Character)
	end
	for _, attribute in { "PickaxeTier", "AxeTier", "Gold", "Reputation", "Bounty", "Debt" } do
		player:GetAttributeChangedSignal(attribute):Connect(paintPrompts)
	end
	Hotbar.changed:Connect(paintPrompts)
	-- the server stays silent when a tool job cannot start, so say why here
	ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt, who: Player)
		local anvil = prompt.Parent
		if who == player and anvil and CollectionService:HasTag(anvil, "ForgeAnvil") then
			local text, ready = Forge.upgrade()
			if text and not ready then
				Banners.toast(text, nil, Theme.MUTED)
			end
		end
	end)

	Net.onClient("Forge.Begin", function(anvil: any, info: any)
		if
			typeof(anvil) == "Instance"
			and anvil:IsA("BasePart")
			and type(info) == "table"
			and type(info.base) == "string"
			and type(info.tempered) == "boolean"
			and type(info.keeps) == "boolean"
			and type(info.resetIn) == "number"
			and (info.tool == nil or type(info.tool) == "string")
		then
			toolJob = if info.tool then info.base else nil
			local level = GatheringConfig.tierOf(player:GetAttribute(`{info.tool}Tier`))
			local tier = if info.tool then GatheringConfig.TIERS[level + 1] else nil
			StrikePanel.open(anvil, {
				base = info.base,
				tempered = info.tempered,
				keeps = info.keeps,
				resetIn = info.resetIn,
				goal = if tier then tier.value else nil,
			})
		end
	end)
	Net.onClient("Forge.Hit", function(anvil: any, hit: any)
		if typeof(anvil) == "Instance" and anvil:IsA("BasePart") and isHit(hit) then
			Forge.Hit(anvil, hit)
		end
	end)
	Net.onClient("Forge.Shatter", function(anvil: any, shatter: any)
		if
			typeof(anvil) == "Instance"
			and anvil:IsA("BasePart")
			and type(shatter) == "table"
			and type(shatter.name) == "string"
			and type(shatter.rarity) == "string"
			and type(shatter.base) == "string"
		then
			Forge.Shatter(anvil, shatter)
		end
	end)
	Net.onClient("Forge.Cancel", function(anvil: any)
		if typeof(anvil) == "Instance" and anvil:IsA("BasePart") then
			Forge.Cancel(anvil)
		end
	end)
	Net.onClient("Forge.Tooled", function(anvil: any, info: any)
		if
			typeof(anvil) == "Instance"
			and anvil:IsA("BasePart")
			and type(info) == "table"
			and type(info.userId) == "number"
			and table.find(GatheringConfig.TOOLS, info.tool)
			and type(info.tier) == "number"
			and GatheringConfig.TIERS[info.tier]
		then
			Forge.Tooled(anvil, info.userId, info.tool, info.tier)
		end
	end)
	Net.onClient("Forge.Result", function(anvil: any, result: any)
		if typeof(anvil) == "Instance" and anvil:IsA("BasePart") and isResult(result) then
			Forge.Result(anvil, result)
		end
	end)
end

return Forge
