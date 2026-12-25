--!strict
-- How the camera moves with your own body: head bob, strafe sway, tilt with the mouse, a dip on landing, a wider view
-- while sprinting, and a lower, narrower, darker view while crouched or crawling. Numbers: Shared.BodyConfig (from
-- Arczi's pack, docs/CREDITS.md). ShiftLock adds its shoulder offset here too.
-- Runs after the default camera and undoes its own change before the next one, so nothing adds up over time. Only while
-- the camera is a normal Custom one and the player is not surfing. Reduced motion leaves out the bob, tilt and sprint view.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local BodyConfig = require(ReplicatedStorage.Shared.BodyConfig)
local ShiftLock = require(script.ShiftLock)
local Theme = require(script.Parent.Parent.Theme)
local ViewAngle = require(script.Parent.Parent.ViewAngle)

local VIGNETTE_IMAGE = "rbxassetid://5340755835"
local VIGNETTE_COLOR = Color3.new(0.0588, 0.0196, 0)
local RUN_SPEED = 20 -- studs/s from where the bob is a run's
local MOVING = 1 -- studs/s
-- Smoothing per frame at 60 FPS, as in the pack.
local BOB_EASE, IDLE_EASE, SWAY_EASE, TILT_EASE = 0.14, 0.025, 0.10, 0.18

local player = Players.LocalPlayer
local CameraFeel = {}

local before: CFrame? = nil -- the camera before our change, and right after it
local after: CFrame? = nil
local timer, bobX, bobY, sway, tilt, dip = 0, 0, 0, 0, 0, 0
local fallSpeed = 0
local fov, lower, dark = 0, 0, 0
local vignette: ImageLabel

local function ease(perFrame: number, dt: number): number
	return 1 - (1 - perFrame) ^ (dt * 60)
end

-- Reaches the target in about `seconds`.
local function toward(value: number, target: number, seconds: number, dt: number): number
	local new = value + (target - value) * (1 - math.exp(-4 * dt / seconds))
	return if math.abs(new - target) < 1e-3 then target else new
end

local function undo()
	local camera = workspace.CurrentCamera
	if before and after and camera.CFrame == after then
		camera.CFrame = before
	end
	before, after = nil, nil
end

local function bob(root: BasePart, grounded: boolean, crouching: boolean, dt: number)
	local v = root.AssemblyLinearVelocity
	local flat = Vector3.new(v.X, 0, v.Z)
	local moving = grounded and flat.Magnitude > MOVING
	local gait = if not moving
		then BodyConfig.BOB.idle
		elseif crouching then BodyConfig.BOB.crouch
		elseif flat.Magnitude > RUN_SPEED then BodyConfig.BOB.run
		else BodyConfig.BOB.walk
	local k = ease(if moving then BOB_EASE else IDLE_EASE, dt)
	timer += dt * gait.frequency
	bobX += (math.cos(timer * 0.5) * gait.side - bobX) * k
	bobY += (math.sin(timer) * gait.height - bobY) * k
	local right = workspace.CurrentCamera.CFrame.RightVector
	local strafe = if moving then math.clamp(flat:Dot(right) / 16, -1, 1) else 0
	sway += (strafe * BodyConfig.STRAFE_SWAY - sway) * ease(SWAY_EASE, dt)
	local limit = BodyConfig.MOUSE_TILT_MAX
	local want = math.clamp(UserInputService:GetMouseDelta().X * BodyConfig.MOUSE_TILT, -limit, limit)
	tilt += (want - tilt) * ease(TILT_EASE, dt)
	if grounded then
		if fallSpeed > 0 then
			dip = -math.min(fallSpeed * 0.012, BodyConfig.LAND_DIP)
			fallSpeed = 0
		end
	else
		fallSpeed = math.max(-v.Y, 0)
	end
	dip *= math.max(0, 1 - dt / BodyConfig.LAND_DIP_TIME * 3)
end

local function step(dt: number)
	dt = math.min(dt, 1 / 20)
	local camera = workspace.CurrentCamera
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not (char and hum and root and root:IsA("BasePart")) then
		return
	end
	local alive = hum.Health > 0
	local normal = camera.CameraType == Enum.CameraType.Custom and player:GetAttribute("Surfing") == nil
	local calm = GuiService.ReducedMotionEnabled
	local crawling = alive and char:GetAttribute("Crawling") == true
	local crouching = alive and char:GetAttribute("Crouching") == true
	local stance: "crawl" | "crouch" | nil = if crawling then "crawl" elseif crouching then "crouch" else nil

	local shoulder = ShiftLock.step(char, hum, root, alive and normal, dt)

	local view = 0
	if stance then
		view = BodyConfig.FOV[stance]
	elseif alive and char:GetAttribute("Diving") then
		view = BodyConfig.FOV.dive
	elseif alive and not calm and player:GetAttribute("Sprinting") then
		view = BodyConfig.FOV.sprint
	end
	fov = toward(fov, view, BodyConfig.STANCE_TIME, dt)
	lower = toward(lower, if stance then BodyConfig.LOWER[stance] else 0, BodyConfig.STANCE_TIME, dt)
	dark = toward(dark, if stance then BodyConfig.VIGNETTE[stance] else 0, BodyConfig.STANCE_TIME, dt)
	if hum.CameraOffset.Y ~= lower then
		hum.CameraOffset = Vector3.new(0, lower, 0)
	end
	vignette.Visible = dark > 0
	vignette.ImageTransparency = 1 - dark

	if not normal then
		ViewAngle.apply(0)
		return
	end
	ViewAngle.apply(fov)

	local offset = shoulder
	local turn = CFrame.new()
	if alive and not calm then
		bob(root, hum.FloorMaterial ~= Enum.Material.Air, crouching, dt)
		offset += Vector3.new(bobX + sway, bobY + dip, 0)
		turn = CFrame.Angles(
			math.rad(bobY * BodyConfig.BOB_PITCH * 6),
			0,
			math.rad(bobX * BodyConfig.BOB_ROLL * 8 + sway * 15 - tilt)
		)
	end
	before = camera.CFrame
	camera.CFrame = camera.CFrame * CFrame.new(offset) * turn
	after = camera.CFrame
end

function CameraFeel.start()
	local screen = Theme.screen("StanceVignette", 0)
	screen.IgnoreGuiInset = true
	vignette = Instance.new("ImageLabel")
	vignette.Name = "Vignette"
	vignette.BackgroundTransparency = 1
	vignette.Size = UDim2.fromScale(1, 1)
	vignette.Image = VIGNETTE_IMAGE
	vignette.ImageColor3 = VIGNETTE_COLOR
	vignette.Visible = false
	vignette.Parent = screen

	ShiftLock.start()
	player.CharacterAdded:Connect(function()
		timer, bobX, bobY, sway, tilt, dip, fallSpeed, lower = 0, 0, 0, 0, 0, 0, 0, 0
	end)
	RunService:BindToRenderStep("CameraFeelUndo", Enum.RenderPriority.Camera.Value - 2, undo)
	-- After the shake (Feel, +1) and the fireball's camera (+2).
	RunService:BindToRenderStep("CameraFeel", Enum.RenderPriority.Camera.Value + 3, step)
end

return CameraFeel
