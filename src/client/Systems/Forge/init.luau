--!strict
-- Forge client: timing panel with closing rings, spark bursts, "is forging" tags and the floating result.
local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local ForgeRules = require(ReplicatedStorage.Shared.Forge)
local Mutations = require(ReplicatedStorage.Shared.Mutations)
local Net = require(ReplicatedStorage.Shared.Net)
local Banners = require(script.Parent.Banners)
local Theme = require(script.Parent.Parent.Theme)

local Forge = {}

export type Result = { name: string, userId: number, rarity: string, base: string, mutation: string? }

local RING_LEAD = 1 -- seconds before a beat that its ring starts closing
local RING_START_SCALE = 2.4
local SPARK_TEXTURE = "rbxasset://textures/particles/sparkles_main.dds"
local GRADE_COLORS: { [string]: Color3 } = {
	Perfect = Theme.GOLD,
	Good = Theme.PARCHMENT,
	Miss = Theme.EMBER,
}
local SPARK_COUNT: { [string]: number } = { Perfect = 40, Good = 22, Miss = 7 }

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

local function ensureGui(): ScreenGui
	if gui and gui.Parent then
		return gui
	end
	local screen = Theme.screen("Forge", 10)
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

-- Keyboard and gamepad strike through the Input Action System; the on-screen button uses Activated.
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
	for _, key in { Enum.KeyCode.Space, Enum.KeyCode.ButtonR2 } do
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

function Forge.Begin(anvil: BasePart, beats: { number })
	closePanel()
	ensureInput()
	panelToken += 1
	local token = panelToken

	local frame = Theme.panel(ensureGui(), "Panel")
	frame.AnchorPoint = Vector2.new(0.5, 1)
	frame.Position = UDim2.new(0.5, 0, 1, -16)
	frame.Size = UDim2.fromScale(0.46, 0.3)
	local limit = Instance.new("UISizeConstraint")
	limit.MinSize = Vector2.new(300, 130)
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
	local attachment = Instance.new("Attachment")
	attachment.Position = Vector3.new(0, anvil.Size.Y / 2 + 0.2, 0)
	local color = GRADE_COLORS[grade] or Theme.EMBER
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

	if panel and panel.anvil == anvil then
		panel.header.Text = grade
		panel.header.TextColor3 = color
	end
end

local function showDisplay(anvil: BasePart, result: Result, rarity: ForgeRules.Rarity)
	local started = os.clock()
	local assets = ReplicatedStorage:WaitForChild("Assets", 5)
	local template = if assets
		then assets:WaitForChild("ForgeDisplay", math.max(0.1, 5 - (os.clock() - started)))
		else nil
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
	local blade = model:FindFirstChild("Blade", true)
	if blade and blade:IsA("BasePart") then
		blade.Color = rarity.color
	end
	local mutation = if result.mutation then Mutations.get(result.mutation) else nil
	if mutation then
		local highlight = Instance.new("Highlight")
		highlight.Adornee = model
		highlight.OutlineColor = mutation.color
		highlight.FillTransparency = 1
		highlight.DepthMode = Enum.HighlightDepthMode.Occluded
		highlight.Parent = model
	end

	local tag = Instance.new("BillboardGui")
	tag.Size = UDim2.fromOffset(280, 48)
	tag.StudsOffset = Vector3.new(0, 2.6, 0)
	tag.MaxDistance = 120
	tag.Adornee = primary
	local name = `{if result.mutation then result.mutation .. " " else ""}{result.rarity} {result.base}`
	local top =
		Theme.label(tag, name, { size = 20, title = true, color = rarity.color, alignX = Enum.TextXAlignment.Center })
	top.Size = UDim2.fromScale(1, 0.55)
	local bottom = Theme.label(
		tag,
		`forged by {result.name}`,
		{ size = 14, color = Theme.MUTED, alignX = Enum.TextXAlignment.Center }
	)
	bottom.Position = UDim2.fromScale(0, 0.55)
	bottom.Size = UDim2.fromScale(1, 0.45)
	tag.Parent = model

	model.Parent = workspace
	local t0 = os.clock()
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function()
		local t = os.clock() - t0
		if t > ForgeRules.DISPLAY_SECONDS or not anvil.Parent or not model.Parent then
			conn:Disconnect()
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
	if panel and panel.anvil == anvil then
		closePanel()
	end
	task.spawn(showDisplay, anvil, result, rarity)
	local mutation = if result.mutation then Mutations.get(result.mutation) else nil
	if rarity.rank >= ForgeRules.ANNOUNCE_RANK or mutation then
		local title = `{if result.mutation then result.mutation .. " " else ""}{result.rarity} {result.base}`
		Banners.toast(title, `forged by {result.name}`, if mutation then mutation.color else rarity.color)
	end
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

	Net.onClient("Forge.Begin", function(anvil: any, beats: any)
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
			Forge.Begin(anvil, clean)
		end
	end)
	Net.onClient("Forge.Spark", function(anvil: any, grade: any)
		if typeof(anvil) == "Instance" and anvil:IsA("BasePart") and type(grade) == "string" then
			Forge.Spark(anvil, grade)
		end
	end)
	Net.onClient("Forge.Result", function(anvil: any, result: any)
		if typeof(anvil) == "Instance" and anvil:IsA("BasePart") and isResult(result) then
			Forge.Result(anvil, result)
		end
	end)
end

return Forge
