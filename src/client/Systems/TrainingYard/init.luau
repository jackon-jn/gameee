--!strict
-- Training Yard client: dummy DPS/status billboards, damage numbers, counter telegraph circle, dodge popups.
local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local FeelConfig = require(ReplicatedStorage.Shared.FeelConfig)
local Net = require(ReplicatedStorage.Shared.Net)
local Feel = require(script.Parent.Parent.Feel)
local Theme = require(script.Parent.Parent.Theme)

local TrainingYard = {}

local MIN_DAMAGE = 0.5
local CHIP_COLORS: { [string]: Color3 } = {
	Wet = Color3.fromRGB(80, 140, 230),
	Burning = Color3.fromRGB(235, 130, 50),
	Charged = Color3.fromRGB(160, 110, 240),
	Frozen = Color3.fromRGB(170, 230, 240),
}
local OTHER_CHIP = Color3.fromRGB(130, 130, 130)
local DEFAULT_RADIUS = 10

local function floatText(adornee: BasePart, text: string, color: Color3, rise: number, seconds: number, offset: Vector3)
	local tag = Instance.new("BillboardGui")
	tag.Size = UDim2.fromOffset(120, 34)
	tag.StudsOffset = offset
	tag.AlwaysOnTop = true
	tag.Adornee = adornee
	local label =
		Theme.label(tag, text, { size = 24, title = true, color = color, alignX = Enum.TextXAlignment.Center })
	label.Size = UDim2.fromScale(1, 1)
	tag.Parent = adornee
	local info = TweenInfo.new(seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(tag, info, { StudsOffset = offset + Vector3.new(0, rise, 0) }):Play()
	TweenService:Create(label, info, { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	Debris:AddItem(tag, seconds + 0.1)
end

local function telegraph(dummy: Model, at: number, radius: number)
	local root = dummy:FindFirstChild("HumanoidRootPart")
	if not (root and root:IsA("BasePart")) then
		return
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { dummy }
	local hit = workspace:Raycast(root.Position, Vector3.new(0, -30, 0), params)
	local floorY = if hit then hit.Position.Y else root.Position.Y - 3
	local center = Vector3.new(root.Position.X, floorY + 0.08, root.Position.Z)
	local flat = CFrame.new(center) * CFrame.Angles(0, 0, math.rad(90)) -- cylinder axis is X; stand it on end

	local function disc(thickness: number, diameter: number, transparency: number): Part
		local part = Instance.new("Part")
		part.Shape = Enum.PartType.Cylinder
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.CastShadow = false
		part.Material = Enum.Material.Neon
		part.Color = Color3.fromRGB(220, 40, 40)
		part.Transparency = transparency
		part.Size = Vector3.new(thickness, diameter, diameter)
		part.CFrame = flat
		part.Parent = workspace.CurrentCamera
		return part
	end

	local outer = disc(0.1, radius * 2, 0.7)
	local inner = disc(0.12, 0.2, 0.45)
	local duration = math.max(0.05, at - workspace:GetServerTimeNow())
	TweenService:Create(
		inner,
		TweenInfo.new(duration, Enum.EasingStyle.Linear),
		{ Size = Vector3.new(0.12, radius * 2, radius * 2) }
	):Play()
	task.delay(duration, function()
		outer.Transparency = 0.15
		inner.Transparency = 0.1
		TweenService:Create(outer, TweenInfo.new(0.2), { Transparency = 1 }):Play()
		TweenService:Create(inner, TweenInfo.new(0.2), { Transparency = 1 }):Play()
		Debris:AddItem(outer, 0.3)
		Debris:AddItem(inner, 0.3)
	end)
end

local function setup(dummy: Instance)
	if not dummy:IsA("Model") then
		return
	end
	local head = dummy:WaitForChild("Head", 10)
	local humanoid = dummy:WaitForChild("Humanoid", 10)
	if not (head and head:IsA("BasePart") and humanoid and humanoid:IsA("Humanoid")) then
		return
	end

	local board = Instance.new("BillboardGui")
	board.Name = "DummyInfo"
	board.Size = UDim2.fromOffset(180, 56)
	board.StudsOffset = Vector3.new(0, 3, 0)
	board.MaxDistance = 80
	board.Adornee = head
	local dps = Theme.label(
		board,
		"DPS 0",
		{ size = 20, title = true, color = Theme.PARCHMENT, alignX = Enum.TextXAlignment.Center }
	)
	dps.Size = UDim2.fromScale(1, 0.55)
	local chips = Instance.new("Frame")
	chips.BackgroundTransparency = 1
	chips.Position = UDim2.fromScale(0, 0.58)
	chips.Size = UDim2.fromScale(1, 0.4)
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.Padding = UDim.new(0, 4)
	layout.Parent = chips
	chips.Parent = board
	board.Parent = head

	local function refreshDps()
		local value = dummy:GetAttribute("Dps")
		dps.Text = string.format("DPS %d", math.round(if type(value) == "number" then value else 0))
	end
	local function refreshChips()
		for _, child in chips:GetChildren() do
			if child:IsA("TextLabel") then
				child:Destroy()
			end
		end
		local statuses = dummy:GetAttribute("Statuses")
		if type(statuses) ~= "string" then
			return
		end
		for name in string.gmatch(statuses, "[^,]+") do
			name = string.match(name, "^%s*(.-)%s*$") :: string
			if name ~= "" then
				local chip = Theme.label(
					chips,
					name,
					{ size = 13, color = Color3.new(1, 1, 1), alignX = Enum.TextXAlignment.Center }
				)
				chip.BackgroundTransparency = 0.2
				chip.BackgroundColor3 = CHIP_COLORS[name] or OTHER_CHIP
				chip.AutomaticSize = Enum.AutomaticSize.X
				chip.Size = UDim2.fromScale(0, 1)
				Theme.corner(chip, 3)
				local pad = Instance.new("UIPadding")
				pad.PaddingLeft = UDim.new(0, 5)
				pad.PaddingRight = UDim.new(0, 5)
				pad.Parent = chip
			end
		end
	end
	dummy:GetAttributeChangedSignal("Dps"):Connect(refreshDps)
	dummy:GetAttributeChangedSignal("Statuses"):Connect(refreshChips)
	refreshDps()
	refreshChips()

	local lastHealth = humanoid.Health
	humanoid.HealthChanged:Connect(function(health: number)
		local drop = lastHealth - health
		lastHealth = health
		if drop > MIN_DAMAGE then
			local jitter = Vector3.new((math.random() - 0.5) * 2, 1.5, 0)
			floatText(head, tostring(math.round(drop)), Theme.TEXT, 3, 0.8, jitter)
			local character = Players.LocalPlayer.Character
			local root = character and character:FindFirstChild("HumanoidRootPart")
			if
				character
				and root
				and root:IsA("BasePart")
				and (root.Position - head.Position).Magnitude <= FeelConfig.HIT_RADIUS
			then
				Feel.hit("medium", head.Position, { dummy, character })
			end
		end
	end)

	dummy:GetAttributeChangedSignal("TelegraphAt"):Connect(function()
		task.defer(function() -- TelegraphRadius is written together with TelegraphAt
			local at = dummy:GetAttribute("TelegraphAt")
			if type(at) ~= "number" or at <= workspace:GetServerTimeNow() then
				return
			end
			local radius = dummy:GetAttribute("TelegraphRadius")
			telegraph(dummy, at, if type(radius) == "number" then radius else DEFAULT_RADIUS)
		end)
	end)
end

-- Popup over the local character: "Dodged!" or "Parried!".
function TrainingYard.Dodged(kind: string)
	local character = Players.LocalPlayer.Character
	local head = if character then character:FindFirstChild("Head") else nil
	if not (head and head:IsA("BasePart")) then
		return
	end
	local parry = kind == "Parry"
	floatText(
		head,
		if parry then "Parried!" else "Dodged!",
		if parry then Theme.GOLD else Theme.PARCHMENT,
		2.5,
		1,
		Vector3.new(0, 2.5, 0)
	)
end

function TrainingYard.start()
	for _, dummy in CollectionService:GetTagged("TrainingDummy") do
		task.spawn(setup, dummy)
	end
	CollectionService:GetInstanceAddedSignal("TrainingDummy"):Connect(function(dummy)
		task.spawn(setup, dummy)
	end)
	Net.onClient("TrainingYard.Dodged", function(kind: any)
		if type(kind) == "string" then
			TrainingYard.Dodged(kind)
		end
	end)
end

return TrainingYard
