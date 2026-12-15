--!strict
-- Forge client: timing panel with closing rings, spark bursts, "is forging" tags and the floating result.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local ForgeRules = require(ReplicatedStorage.Shared.Forge)
local Mutations = require(ReplicatedStorage.Shared.Mutations)
local Net = require(ReplicatedStorage.Shared.Net)
local Banners = require(script.Parent.Banners)
local Sounds = require(script.Parent.Parent.Sounds)
local Theme = require(script.Parent.Parent.Theme)

local Forge = {}

export type Result = { name: string, userId: number, rarity: string, base: string, mutation: string? }

local RING_LEAD = 1 -- seconds before a beat that its ring starts closing
local RING_START_SCALE = 2.4
local SPARK_TEXTURE = "rbxasset://textures/particles/sparkles_main.dds"
local SPARK_RANGE = 120 -- studs from the camera beyond which a Forge.Spark makes no sound or sparks
local GRADE_COLORS: { [string]: Color3 } = {
	Perfect = Theme.GOLD,
	Good = Theme.PARCHMENT,
	Miss = Theme.EMBER,
}
local SPARK_COUNT: { [string]: number } = { Perfect = 40, Good = 22, Miss = 7 }
local CLIMB_SECONDS = 1.5 -- local rarity climb before the result lands
local HOLD_SECONDS = 0.6 -- extra beat on Epic and better
local MUTATION_SECONDS = 0.7 -- mutation name comes after the rarity
local BIG_RANK = 4 -- Epic: hold, camera shake and light pillar
local TOAST_RANK = 5 -- Legendary is announced to the whole server
local MUTATION_TOAST_RANK = 3 -- a mutation on Rare or better is announced too
local GRADE_MAX_AGE = 10 -- seconds a Spark grade stays valid for the pips
local SHAKE_RANGE = 30 -- studs from the anvil within which the camera shakes
local RING_POINTS = 6 -- mutation ring emitters around the floating display

type Panel = {
	anvil: BasePart,
	frame: Frame,
	header: TextLabel,
	rings: { Frame },
	beats: { number },
	token: number,
	conn: RBXScriptConnection,
}

local gui: ScreenGui? = nil
local panel: Panel? = nil
local context: InputContext? = nil
local panelToken = 0
local lastStrike = 0
local displayTemplate: Instance? = nil
local displays: { [BasePart]: Model } = {}
local grades: { [BasePart]: { { grade: string, at: number } } } = {}

local function ensureGui(): ScreenGui
	if gui and gui.Parent then
		return gui
	end
	local screen = Theme.screen("Forge", 10)
	screen.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	gui = screen
	return screen
end

local function closePanel()
	local current = panel
	if not current then
		return
	end
	panel = nil
	current.conn:Disconnect()
	current.frame:Destroy()
	if context then
		context.Enabled = false
	end
end

local function strike()
	local now = os.clock()
	if not panel or now - lastStrike < 0.12 then
		return
	end
	lastStrike = now
	Net.fireServer("Forge.Strike")
	local frame = panel.frame:FindFirstChild("Strike")
	if frame and frame:IsA("TextButton") then
		frame.BackgroundColor3 = Theme.EMBER
		TweenService:Create(frame, TweenInfo.new(0.25), { BackgroundColor3 = Theme.INK }):Play()
	end
end

-- Gamepad strike through the Input Action System; mouse and touch use the on-screen button's Activated.
local function ensureInput()
	if context then
		return
	end
	local ctx = Instance.new("InputContext")
	ctx.Name = "ForgeInput"
	ctx.Enabled = false
	ctx.Sink = true
	local action = Instance.new("InputAction")
	action.Name = "Strike"
	action.Type = Enum.InputActionType.Bool
	for _, key in { Enum.KeyCode.ButtonR2 } do -- not Space: it would also jump
		local binding = Instance.new("InputBinding")
		binding.KeyCode = key
		binding.Parent = action
	end
	action.Pressed:Connect(strike)
	action.Parent = ctx
	ctx.Parent = ensureGui()
	context = ctx
end

local function ring(parent: Instance, thickness: number, color: Color3): Frame
	local frame = Instance.new("Frame")
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = UDim2.fromScale(0.5, 0.5)
	frame.Size = UDim2.fromScale(1, 1)
	frame.BackgroundTransparency = 1
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = frame
	Theme.stroke(frame, color, thickness, 0)
	frame.Parent = parent
	return frame
end

function Forge.Begin(anvil: BasePart, beats: { number }, pityLeft: number?)
	closePanel()
	ensureInput()
	grades[anvil] = nil
	panelToken += 1
	local token = panelToken

	local frame = Theme.panel(ensureGui(), "Panel")
	frame.AnchorPoint = Vector2.new(0.5, 1)
	frame.Position = UDim2.new(0.5, 0, 1, -16)
	frame.Size = UDim2.fromScale(0.46, 0.3)
	local limit = Instance.new("UISizeConstraint")
	limit.MinSize = Vector2.new(300, 150)
	limit.MaxSize = Vector2.new(460, 170)
	limit.Parent = frame

	local header = Theme.label(frame, "Strike as the rings close", {
		size = 20,
		title = true,
		color = Theme.PARCHMENT,
		alignX = Enum.TextXAlignment.Center,
	})
	header.Position = UDim2.fromScale(0, 0.02)
	header.Size = UDim2.fromScale(1, 0.18)
	if pityLeft then
		local rank = ForgeRules.ANNOUNCE_RANK -- the rank the pity guarantee gives (Forge.roll)
		local pityRarity = ForgeRules.RARITIES[rank]
		local what = if pityRarity and pityRarity.rank == rank then `{pityRarity.id}+` else "Guaranteed"
		local pity = Theme.label(frame, `{what} in {math.max(0, math.floor(pityLeft))}`, {
			size = Theme.TEXT_SMALL,
			color = Theme.GOLD,
			alignX = Enum.TextXAlignment.Center,
		})
		pity.AnchorPoint = Vector2.new(0.5, 1)
		pity.Position = UDim2.new(0.5, 0, 0, -2)
		pity.Size = UDim2.new(1, 0, 0, 18)
	end

	local row = Instance.new("Frame")
	row.BackgroundTransparency = 1
	row.Position = UDim2.fromScale(0, 0.2)
	row.Size = UDim2.fromScale(1, 0.42)
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.Padding = UDim.new(0.12, 0)
	layout.Parent = row
	row.Parent = frame

	local rings: { Frame } = {}
	for i = 1, #beats do
		local slot = Instance.new("Frame")
		slot.Name = `Beat{i}`
		slot.BackgroundTransparency = 1
		slot.Size = UDim2.fromScale(0, 0.8)
		local aspect = Instance.new("UIAspectRatioConstraint")
		aspect.DominantAxis = Enum.DominantAxis.Height
		aspect.Parent = slot
		ring(slot, 2, Theme.GOLD) -- the target
		local closing = ring(slot, 2, Theme.PARCHMENT)
		closing.Visible = false
		rings[i] = closing
		slot.Parent = row
	end

	local button = Theme.button(frame, "STRIKE", 22)
	button.Name = "Strike"
	button.AnchorPoint = Vector2.new(0.5, 1)
	button.Position = UDim2.fromScale(0.5, 0.96)
	button.Size = UDim2.fromScale(0.5, 0.27)
	local buttonLimit = Instance.new("UISizeConstraint")
	buttonLimit.MinSize = Vector2.new(96, 48) -- phone touch target
	buttonLimit.Parent = button
	button.Activated:Connect(strike)

	local conn = RunService.RenderStepped:Connect(function()
		local now = workspace:GetServerTimeNow()
		for i, closing in rings do
			local remaining = beats[i] - now
			closing.Visible = remaining <= RING_LEAD and remaining > -0.3
			local scale = 1 + math.clamp(remaining, 0, RING_LEAD) / RING_LEAD * (RING_START_SCALE - 1)
			closing.Size = UDim2.fromScale(scale, scale)
			local stroke = closing:FindFirstChildOfClass("UIStroke")
			if stroke then
				stroke.Transparency = math.clamp(-remaining / 0.3, 0, 1)
			end
		end
	end)

	panel = { anvil = anvil, frame = frame, header = header, rings = rings, beats = beats, token = token, conn = conn }
	if context then
		context.Enabled = true
	end

	local last = beats[#beats] or workspace:GetServerTimeNow()
	task.delay(math.max(0, last - workspace:GetServerTimeNow()) + 3, function()
		if panel and panel.token == token then
			closePanel()
		end
	end)
end

function Forge.Spark(anvil: BasePart, grade: string)
	local color = GRADE_COLORS[grade] or Theme.EMBER
	local list = grades[anvil] or {}
	grades[anvil] = list
	table.insert(list, { grade = grade, at = os.clock() })
	if panel and panel.anvil == anvil then
		panel.header.Text = grade
		panel.header.TextColor3 = color
	end
	-- the grade is kept for the pips at any range; sound and sparks only where they can be seen
	local camera = workspace.CurrentCamera
	if camera and (camera.CFrame.Position - anvil.Position).Magnitude > SPARK_RANGE then
		return
	end
	Sounds.play(if grade == "Miss" then "AnvilMiss" else "Anvil", anvil)
	local attachment = Instance.new("Attachment")
	attachment.Position = Vector3.new(0, anvil.Size.Y / 2 + 0.2, 0)
	local emitter = Instance.new("ParticleEmitter")
	emitter.Texture = SPARK_TEXTURE
	emitter.Rate = 0
	emitter.Enabled = false
	emitter.EmissionDirection = Enum.NormalId.Top
	emitter.SpreadAngle = Vector2.new(70, 70)
	emitter.Speed = NumberRange.new(12, 26)
	emitter.Lifetime = NumberRange.new(0.4, 0.8)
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
	emitter:Emit(SPARK_COUNT[grade] or SPARK_COUNT.Miss)
	TweenService:Create(light, TweenInfo.new(0.3), { Brightness = 0 }):Play()
	Debris:AddItem(attachment, 1.5)
end

local function localPlayerUserId(): number
	return Players.LocalPlayer.UserId
end

-- Seconds the local reveal takes before the result is fully shown.
local function revealSeconds(rank: number, hasMutation: boolean): number
	return CLIMB_SECONDS
		+ (if rank >= BIG_RANK then HOLD_SECONDS else 0)
		+ (if hasMutation then MUTATION_SECONDS else 0)
end

local function pipDot(parent: Instance, grade: string)
	local color = GRADE_COLORS[grade] or Theme.EMBER
	local dot = Instance.new("Frame")
	dot.Size = UDim2.fromOffset(12, 12)
	dot.BorderSizePixel = 0
	dot.BackgroundColor3 = color
	dot.BackgroundTransparency = if grade == "Miss" then 1 else 0 -- Perfect filled, Good half, Miss empty
	if grade == "Good" then
		local half = Instance.new("UIGradient")
		half.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(0.5, 0),
			NumberSequenceKeypoint.new(0.501, 1),
			NumberSequenceKeypoint.new(1, 1),
		})
		half.Parent = dot
	end
	Theme.corner(dot, 6)
	Theme.stroke(dot, color, 1, 0)
	dot.Parent = parent
end

local function recentGrades(anvil: BasePart): { string }
	local out: { string } = {}
	local list = grades[anvil]
	grades[anvil] = nil
	if list then
		local now = os.clock()
		for _, entry in list do
			if now - entry.at <= GRADE_MAX_AGE then
				table.insert(out, entry.grade)
			end
		end
	end
	while #out > 3 do
		table.remove(out, 1)
	end
	return out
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

-- A few frames of camera offset, applied after the camera script each frame and then unbound.
local function shakeCamera()
	local t0 = os.clock()
	local name = "ForgeShake"
	RunService:BindToRenderStep(name, Enum.RenderPriority.Camera.Value + 1, function()
		local camera = workspace.CurrentCamera
		local t = os.clock() - t0
		if t > 0.35 or not camera then
			RunService:UnbindFromRenderStep(name)
			return
		end
		local power = 0.35 * (1 - t / 0.35)
		camera.CFrame = camera.CFrame * CFrame.new((math.random() - 0.5) * power, (math.random() - 0.5) * power, 0)
	end)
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
	local camera = workspace.CurrentCamera
	if camera and (camera.CFrame.Position - anvil.Position).Magnitude <= SHAKE_RANGE then
		shakeCamera()
	end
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
	top.Size = UDim2.fromScale(1, 0.4)
	local bottom = Theme.label(
		tag,
		`forged by {result.name}`,
		{ size = 14, color = Theme.MUTED, alignX = Enum.TextXAlignment.Center }
	)
	bottom.Position = UDim2.fromScale(0, 0.4)
	bottom.Size = UDim2.fromScale(1, 0.3)
	local pips = Instance.new("Frame")
	pips.BackgroundTransparency = 1
	pips.Position = UDim2.fromScale(0, 0.72)
	pips.Size = UDim2.fromScale(1, 0.28)
	local pipLayout = Instance.new("UIListLayout")
	pipLayout.FillDirection = Enum.FillDirection.Horizontal
	pipLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	pipLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	pipLayout.Padding = UDim.new(0, 6)
	pipLayout.Parent = pips
	local strikes = recentGrades(anvil)
	for i = 1, 3 do
		pipDot(pips, strikes[i] or "Miss")
	end
	pips.Parent = tag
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

-- Local only: the anvil's prompt reads "Cooling..." until the server cooldown is over.
local function coolPrompt(anvil: BasePart)
	local prompt = anvil:FindFirstChildOfClass("ProximityPrompt")
	if not prompt then
		return
	end
	local actionText = if prompt.ActionText == "Cooling..." then "Forge" else prompt.ActionText
	prompt.ActionText = "Cooling..."
	prompt.Enabled = false
	task.delay(ForgeRules.COOLDOWN, function()
		if prompt.Parent then
			prompt.ActionText = actionText
			local forger = anvil:GetAttribute("Forger")
			prompt.Enabled = not (type(forger) == "string" and forger ~= "")
		end
	end)
end

function Forge.Result(anvil: BasePart, result: Result)
	local rarity = ForgeRules.rarity(result.rarity)
	if not rarity then
		return
	end
	if panel and panel.anvil == anvil then
		closePanel()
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
			Banners.toast(title, `forged by {result.name}`, if mutation then mutation.color else rarity.color)
		end)
	end
end

-- The session ended without a result: close the panel and tell the player.
function Forge.Cancel(anvil: BasePart)
	grades[anvil] = nil
	closePanel()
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

function Forge.start()
	for _, anvil in CollectionService:GetTagged("ForgeAnvil") do
		watchAnvil(anvil)
	end
	CollectionService:GetInstanceAddedSignal("ForgeAnvil"):Connect(watchAnvil)
	task.spawn(function() -- look the display model up once, off the result path
		local assets = ReplicatedStorage:WaitForChild("Assets", 10)
		displayTemplate = if assets then assets:WaitForChild("ForgeDisplay", 10) else nil
	end)

	Net.onClient("Forge.Begin", function(anvil: any, beats: any, pityLeft: any)
		if typeof(anvil) ~= "Instance" or not anvil:IsA("BasePart") or type(beats) ~= "table" then
			return
		end
		local clean: { number } = {}
		for _, beat in beats do
			if type(beat) == "number" then
				table.insert(clean, beat)
			end
		end
		if #clean > 0 then
			Forge.Begin(anvil, clean, if type(pityLeft) == "number" then pityLeft else nil)
		end
	end)
	Net.onClient("Forge.Spark", function(anvil: any, grade: any)
		if typeof(anvil) == "Instance" and anvil:IsA("BasePart") and type(grade) == "string" then
			Forge.Spark(anvil, grade)
		end
	end)
	Net.onClient("Forge.Cancel", function(anvil: any)
		if typeof(anvil) == "Instance" and anvil:IsA("BasePart") then
			Forge.Cancel(anvil)
		end
	end)
	Net.onClient("Forge.Result", function(anvil: any, result: any)
		if typeof(anvil) == "Instance" and anvil:IsA("BasePart") and isResult(result) then
			Forge.Result(anvil, result)
		end
	end)
end

return Forge
