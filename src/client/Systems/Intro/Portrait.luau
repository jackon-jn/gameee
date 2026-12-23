--!strict
-- The live portrait on the tome's right page: the game's own R6 character in a ViewportFrame, in a forest ruin, dressed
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
local TomeArt = require(script.Parent.TomeArt)

local FOV = 34
local EYE = Vector3.new(0, 0.9, -11.5) -- the camera's place; the body faces -Z
local FOCUS = Vector3.new(0, 0.15, 0)
local SPARKS = 9 -- drifting lights in the aura
local WAVE = "rbxassetid://128777973" -- Roblox's own R6 wave

export type Portrait = {
	frame: Frame, -- the picture itself, which becomes the whole screen when the journey begins
	show: (look: Looks.Look, blood: Color3?) -> (),
	push: (seconds: number) -> (), -- the camera rises to the face and the hero waves
	destroy: () -> (),
}

local Portrait = {}

function Portrait.new(parent: GuiObject): Portrait
	local still = GuiService.ReducedMotionEnabled
	local holder = Instance.new("Frame")
	holder.Name = "Portrait"
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.BackgroundTransparency = 1
	holder.Position = UDim2.fromScale(0.5, 0.5)
	holder.Size = UDim2.fromScale(0.95, 0.97)
	holder.Parent = parent
	local frame = Instance.new("Frame")
	frame.Name = "Portal"
	frame.BackgroundColor3 = Color3.new(1, 1, 1)
	frame.BorderSizePixel = 0
	frame.ClipsDescendants = true
	frame.Size = UDim2.fromScale(1, 1)
	frame.Parent = holder
	-- The page is torn open around the picture.
	local torn = TomeArt.picture(holder, TomeArt.TORN)
	torn.AnchorPoint = Vector2.new(0.5, 0.5)
	torn.Position = UDim2.fromScale(0.5, 0.5)
	torn.Size = UDim2.fromScale(1.05, 1.04)
	torn.ZIndex = 2
	local sky = Instance.new("UIGradient")
	sky.Rotation = 90
	sky.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(28, 62, 96)),
		ColorSequenceKeypoint.new(0.55, Color3.fromRGB(86, 142, 150)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(34, 60, 48)),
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

	local function prop(shape: Enum.PartType, size: Vector3, at: CFrame, color: Color3, near: boolean?)
		local p = Instance.new("Part")
		p.Shape = shape
		p.Size = size
		p.CFrame = at
		p.Color = color
		p.Material = Enum.Material.SmoothPlastic
		p.Anchored = true
		p.Parent = if near then stage else meadow
	end
	-- A ruin in a blue-green wood. The camera looks along +Z, so +X is on the left.
	local rng = Random.new(7)
	local upright = CFrame.Angles(0, 0, math.rad(90))
	local stone = Color3.fromRGB(112, 134, 146)
	local haze = Color3.fromRGB(74, 122, 134)
	prop(Enum.PartType.Ball, Vector3.one * 60, CFrame.new(0, -33, 14), Color3.fromRGB(44, 74, 52))
	prop(Enum.PartType.Ball, Vector3.one * 44, CFrame.new(-26, -18, 46), haze:Lerp(Color3.fromRGB(40, 80, 60), 0.4))
	prop(Enum.PartType.Ball, Vector3.one * 50, CFrame.new(30, -20, 56), haze)
	local function pillar(x: number, z: number, height: number, color: Color3)
		prop(Enum.PartType.Block, Vector3.new(2.6, 0.7, 2.6), CFrame.new(x, -2.9, z), color)
		prop(
			Enum.PartType.Block,
			Vector3.new(2.1, 0.6, 2.1),
			CFrame.new(x, -2.3, z),
			color:Lerp(Color3.new(1, 1, 1), 0.08)
		)
		prop(Enum.PartType.Cylinder, Vector3.new(height, 1.5, 1.5), CFrame.new(x, height / 2 - 2.2, z) * upright, color)
		for y = 0.4, height - 2.6, 2.6 do
			prop(
				Enum.PartType.Cylinder,
				Vector3.new(0.35, 1.8, 1.8),
				CFrame.new(x, y, z) * upright,
				color:Lerp(Color3.new(1, 1, 1), 0.15)
			)
		end
	end
	pillar(3.9, 5, 14, stone)
	pillar(-4.1, 7, 14, stone:Lerp(haze, 0.2))
	pillar(4.6, 18, 11, stone:Lerp(haze, 0.55))
	pillar(-4.8, 20, 11, stone:Lerp(haze, 0.6))
	prop(Enum.PartType.Block, Vector3.new(12, 1.3, 1.6), CFrame.new(0, 8.4, 19), stone:Lerp(haze, 0.5)) -- the arch
	for _ = 1, 26 do -- leaves, hanging in from the top and the sides
		local side = if rng:NextNumber() < 0.5 then -1 else 1
		prop(
			Enum.PartType.Ball,
			Vector3.one * rng:NextNumber(0.8, 2.2),
			CFrame.new(side * rng:NextNumber(3, 7), rng:NextNumber(2.4, 7.5), rng:NextNumber(3, 12)),
			Color3.fromRGB(54, 122, 84):Lerp(Color3.fromRGB(150, 190, 84), rng:NextNumber())
		)
	end
	for i = 1, 54 do -- grass, a third of it in front of the feet
		local near = i % 3 == 0
		local tall = rng:NextNumber(0.6, 1.5)
		prop(
			Enum.PartType.Wedge,
			Vector3.new(0.07, tall, 0.2),
			CFrame.new(
				rng:NextNumber(-4, 4),
				-3.1 + tall / 2,
				if near then rng:NextNumber(-2, -1.2) else rng:NextNumber(1, 5)
			) * CFrame.Angles(0, rng:NextNumber(0, 6), rng:NextNumber(-0.35, 0.35)),
			Color3.fromRGB(70, 118, 58):Lerp(Color3.fromRGB(176, 196, 84), rng:NextNumber()),
			near
		)
	end

	-- The body: the game's own starter rig, the same for every player. Never the player's Roblox avatar.
	local body: Model? = nil
	local mover: Animator? = nil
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
			mover = animator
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
		if mover then
			local wave = Instance.new("Animation")
			wave.AnimationId = WAVE
			local animator = mover
			pcall(function()
				animator:LoadAnimation(wave):Play(0.15)
			end)
		end
		for _, camera in { farCamera, nearCamera } do
			local goal = CFrame.lookAt(Vector3.new(0, 1.35, -9.5), Vector3.new(0, 1, 0))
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
		holder:Destroy()
	end
	return portrait
end

return Portrait
