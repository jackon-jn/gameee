--!strict
-- The live portrait on the tome's right page: the game's own R6 character in a ViewportFrame, over a small meadow, dressed
-- by Shared.Dress exactly as the server dresses the real one, with the bloodline's aura drawn around it.
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local TweenService = game:GetService("TweenService")

local Dress = require(ReplicatedStorage.Shared.Dress)
local Looks = require(ReplicatedStorage.Shared.Looks)
local MapArt = require(script.Parent.Parent.Parent.MapArt)
local Theme = require(script.Parent.Parent.Parent.Theme)

local FOV = 34
local EYE = Vector3.new(0, 0.9, -11.5) -- the camera's place; the body faces -Z
local FOCUS = Vector3.new(0, 0.15, 0)
local SPARKS = 9 -- drifting lights in the aura
local TEETH = 15 -- torn bits of paper per side

export type Portrait = {
	frame: Frame, -- grows to the whole screen when the journey begins
	show: (look: Looks.Look, blood: Color3?) -> (),
	push: (seconds: number) -> (), -- the camera moves in on the body
	destroy: () -> (),
}

local Portrait = {}

function Portrait.new(parent: GuiObject): Portrait
	local still = GuiService.ReducedMotionEnabled
	local frame = Instance.new("Frame")
	frame.Name = "Portal"
	frame.BackgroundColor3 = Color3.new(1, 1, 1)
	frame.BorderSizePixel = 0
	frame.ClipsDescendants = true
	frame.Size = UDim2.fromScale(1, 1)
	frame.Parent = parent
	local sky = Instance.new("UIGradient")
	sky.Rotation = 90
	sky.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(96, 140, 178)),
		ColorSequenceKeypoint.new(0.55, Color3.fromRGB(236, 206, 152)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(120, 138, 84)),
	})
	sky.Parent = frame

	local function viewport(name: string, z: number): (ViewportFrame, WorldModel, Camera)
		local view = Instance.new("ViewportFrame")
		view.Name = name
		view.BackgroundTransparency = 1
		view.Size = UDim2.fromScale(1, 1)
		view.ZIndex = z
		view.Ambient = Color3.fromRGB(150, 140, 130)
		view.LightColor = Color3.fromRGB(255, 232, 196)
		view.LightDirection = Vector3.new(-0.6, -0.7, 0.9)
		local world = Instance.new("WorldModel")
		world.Parent = view
		local camera = Instance.new("Camera")
		camera.FieldOfView = FOV
		camera.CFrame = CFrame.lookAt(EYE, FOCUS)
		camera.Parent = view
		view.CurrentCamera = camera
		view.Parent = frame
		return view, world, camera
	end
	-- Two layers, so the aura sits between the meadow and the body.
	local _, meadow, farCamera = viewport("Meadow", 1)
	local _, stage, nearCamera = viewport("Body", 4)

	local function prop(shape: Enum.PartType, size: Vector3, at: CFrame, color: Color3)
		local p = Instance.new("Part")
		p.Shape = shape
		p.Size = size
		p.CFrame = at
		p.Color = color
		p.Material = Enum.Material.SmoothPlastic
		p.Anchored = true
		p.Parent = meadow
	end
	local upright = CFrame.Angles(0, 0, math.rad(90))
	local stone = Color3.fromRGB(150, 142, 128)
	prop(Enum.PartType.Ball, Vector3.one * 60, CFrame.new(0, -33, 14), Color3.fromRGB(104, 142, 76))
	prop(Enum.PartType.Ball, Vector3.one * 44, CFrame.new(-26, -20, 46), Color3.fromRGB(122, 152, 98))
	prop(Enum.PartType.Ball, Vector3.one * 50, CFrame.new(30, -22, 56), Color3.fromRGB(136, 160, 116))
	-- a Waystone on the left, the great tower far off on the right
	prop(Enum.PartType.Block, Vector3.new(1.1, 5.2, 0.8), CFrame.new(4.4, 0.4, 9) * CFrame.Angles(0, 0.4, 0.05), stone)
	prop(
		Enum.PartType.Block,
		Vector3.new(0.4, 2.2, 0.9),
		CFrame.new(4.4, 0.9, 8.9) * CFrame.Angles(0, 0.4, 0.05),
		Theme.GOLD
	)
	prop(
		Enum.PartType.Cylinder,
		Vector3.new(20, 3.4, 3.4),
		CFrame.new(-11, 8, 46) * upright,
		stone:Lerp(Color3.fromRGB(236, 206, 152), 0.45)
	)
	prop(Enum.PartType.Cylinder, Vector3.new(6, 2, 2), CFrame.new(-11, 20, 46) * upright, stone:Lerp(Theme.GOLD, 0.45))

	-- The body: the game's own starter rig, the same for every player. Never the player's Roblox avatar.
	local body: Model? = nil
	local source = StarterPlayer:FindFirstChild("StarterCharacter")
	if not source then
		warn("Portrait: no StarterCharacter rig to show")
	elseif source:IsA("Model") then
		local wasArchivable = source.Archivable
		source.Archivable = true
		local copy = source:Clone() :: Model
		source.Archivable = wasArchivable
		local idle = copy:FindFirstChild("Animation1", true)
		local idleId = if idle and idle:IsA("Animation") then idle.AnimationId else ""
		for _, item in copy:GetDescendants() do
			if item:IsA("LuaSourceContainer") then
				item:Destroy()
			end
		end
		local root = copy:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			root.Anchored = true
			copy.PrimaryPart = root
		end
		copy:PivotTo(CFrame.new())
		copy.Parent = stage
		body = copy
		local humanoid = copy:FindFirstChildOfClass("Humanoid")
		if humanoid then
			humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
			local animator = humanoid:FindFirstChildOfClass("Animator") or Instance.new("Animator")
			animator.Parent = humanoid
			if idleId ~= "" and not still then
				local animation = Instance.new("Animation")
				animation.AnimationId = idleId
				animation.Parent = copy
				local ok, track: any = pcall(function(): any
					return (animator :: Animator):LoadAnimation(animation)
				end)
				if ok then
					track.Looped = true
					track:Play()
				end
			end
		end
	end

	-- ViewportFrames show no particles, so the aura is 2D: a halo behind the body and lights rising around it.
	local halo = MapArt.image(frame, "glow", 10)
	halo.ZIndex = 2
	halo.Position = UDim2.fromScale(0.5, 0.52)
	halo.Size = UDim2.fromScale(1.5, 1.1)
	halo.ImageTransparency = 1
	local sparks: { ImageLabel } = {}
	for i = 1, SPARKS do
		local spark = MapArt.image(frame, "glow", 16)
		spark.ZIndex = if i % 2 == 0 then 3 else 5
		spark.Visible = false
		table.insert(sparks, spark)
	end

	-- Torn paper around the portal.
	local edge = Instance.new("Folder")
	edge.Name = "TornEdge"
	edge.Parent = frame
	local rng = Random.new(7)
	for i = 0, TEETH do
		for _, side in { { i / TEETH, 0 }, { i / TEETH, 1 }, { 0, i / TEETH }, { 1, i / TEETH } } do
			local tooth = Instance.new("Frame")
			tooth.AnchorPoint = Vector2.new(0.5, 0.5)
			tooth.BackgroundColor3 = Theme.PAPER:Lerp(Theme.PAPER_SHADE, rng:NextNumber(0, 0.5))
			tooth.BorderSizePixel = 0
			tooth.Position = UDim2.fromScale(side[1], side[2])
			tooth.Rotation = rng:NextNumber(20, 70)
			tooth.Size = UDim2.fromScale(0.085, 0.085)
			tooth.SizeConstraint = Enum.SizeConstraint.RelativeXX
			tooth.ZIndex = 6
			tooth.Parent = edge
		end
	end

	local lit = false
	local loop = RunService.RenderStepped:Connect(function()
		if still or not body then
			return
		end
		local now = os.clock()
		body:PivotTo(CFrame.Angles(0, math.sin(now * 0.5) * 0.35, 0))
		if lit then
			halo.ImageTransparency = 0.35 + math.sin(now * 1.7) * 0.12
			for i, spark in sparks do
				local t = (now * 0.16 + i / SPARKS) % 1
				spark.Position = UDim2.fromScale(0.5 + math.sin(i * 2.4 + now * 0.4) * 0.3, 0.92 - t * 0.8)
				spark.ImageTransparency = 1 - math.sin(t * math.pi) * 0.85
			end
		end
	end)

	local tweens: { Tween } = {}
	local portrait = {}
	portrait.frame = frame
	function portrait.show(look: Looks.Look, blood: Color3?)
		if body then
			Dress(body, look, blood)
		end
		lit = blood ~= nil
		halo.ImageColor3 = blood or Theme.GOLD
		halo.ImageTransparency = if blood then 0.35 else 1
		for _, spark in sparks do
			spark.Visible = lit and not still
			spark.ImageColor3 = (blood or Theme.GOLD):Lerp(Color3.new(1, 1, 1), 0.35)
		end
	end
	function portrait.push(seconds: number)
		edge:Destroy()
		for _, camera in { farCamera, nearCamera } do
			local goal = CFrame.lookAt(Vector3.new(0, 1.2, -4.2), Vector3.new(0, 1.2, 0))
			local tween = TweenService:Create(
				camera,
				TweenInfo.new(seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
				{ CFrame = goal }
			)
			table.insert(tweens, tween)
			tween:Play()
		end
	end
	function portrait.destroy()
		loop:Disconnect()
		for _, tween in tweens do
			tween:Cancel()
		end
		frame:Destroy()
	end
	return portrait
end

return Portrait
