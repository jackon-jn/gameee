--!strict
-- The Bag's camera: eases from the player's view to a front view with the character standing beside the panel, turns
-- the character to face it, and softens the background; closing plays the same path back. One value `t` (0 player
-- view, 1 bag view) drives everything, so a close halfway through an open just turns round. Another system taking
-- the camera ends it (`interrupted`). Numbers: InventoryConfig.CAMERA and TIME.
local GuiService = game:GetService("GuiService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local InventoryConfig = require(ReplicatedStorage.Shared.InventoryConfig)

local CAMERA, TIME = InventoryConfig.CAMERA, InventoryConfig.TIME
local gameSettings = UserSettings():GetService("UserGameSettings")
local STEP = "BagCamera"
local HOME_FOV = 70 -- the engine's default, which every system here rests at; reading it live could catch a zoom kick
local HAND_BACK = 10 -- seconds after letting go in which a camera held Scriptable at our zoom is still ours to free
local LIGHT = 1 -- the soft light on the character's front, so it reads at night
local TAKEN_JUMP = 2 -- studs the camera may be off from where this put it before someone else is steering it

type Shot = {
	camera: Camera,
	root: BasePart,
	humanoid: Humanoid,
	home: CFrame, -- the player's view, relative to the root part's position (not its turn)
	homeYaw: number,
	look: Vector3, -- level view direction, kept through the shot
	fraction: number,
	t: number,
	opening: boolean,
	written: CFrame,
	writtenFov: number,
	fovs: { [number]: boolean }, -- every zoom written in this shot, but the player's own
	rotation: Enum.RotationType, -- CameraRelative under shift lock, which would turn the character's back again
	light: PointLight, -- this client's own
	dof: DepthOfFieldEffect?,
	dofBase: { far: number, focus: number, radius: number }?,
}

local interruptedEvent = Instance.new("BindableEvent")
local shot: Shot? = nil

local InventoryCameraController = {}
InventoryCameraController.interrupted = interruptedEvent.Event -- someone else has the camera: the Bag should close at once

local function setDof(s: Shot, alpha: number)
	local dof, base = s.dof, s.dofBase
	if dof and base then
		dof.FarIntensity = math.lerp(base.far, CAMERA.dofFar, alpha)
		dof.FocusDistance = math.lerp(base.focus, CAMERA.distance, alpha)
		dof.InFocusRadius = math.lerp(base.radius, CAMERA.dofRadius, alpha)
	end
end

-- A system that found the camera Scriptable (a fireball's shot, a waystone trip) puts it back to Scriptable when it
-- ends, even after this let go: hand it to the player then. At once when it brings back a zoom this wrote; otherwise,
-- if it was taken mid-shot, once nothing has moved it for longer than any trip holds it still (3 s).
local function watchHandBack(camera: Camera, fovs: { [number]: boolean }, taken: boolean)
	local ends = os.clock() + HAND_BACK
	local last, still = camera.CFrame, 0
	while shot == nil and (os.clock() < ends or camera.CameraType == Enum.CameraType.Scriptable) do
		if camera.CameraType ~= Enum.CameraType.Scriptable then
			taken = false
		elseif fovs[camera.FieldOfView] or (taken and still >= 4) then
			camera.CameraType = Enum.CameraType.Custom
			camera.FieldOfView = HOME_FOV
		elseif not taken and os.clock() > ends then
			return
		end
		still += task.wait(0.1)
		if camera.CFrame ~= last then
			last, still = camera.CFrame, 0
		end
	end
end

-- Lets go of everything. `restoreView`: put the player's own view back too (not when another system has the camera).
local function release(s: Shot, restoreView: boolean)
	RunService:UnbindFromRenderStep(STEP)
	shot = nil
	local front = s.light.Parent -- gone already when the root was destroyed under us
	if front then
		front:Destroy()
	end
	gameSettings.RotationType = s.rotation
	setDof(s, 0)
	if restoreView or math.abs(s.camera.FieldOfView - s.writtenFov) < 0.01 then -- not a view the new owner has set
		s.camera.FieldOfView = HOME_FOV
	end
	if restoreView then
		if s.root.Parent then
			s.camera.CFrame = CFrame.new(s.root.Position) * s.home
		end
		s.camera.CameraType = Enum.CameraType.Custom
	end
	task.spawn(watchHandBack, s.camera, s.fovs, not restoreView)
end

local function stageView(s: Shot): CFrame
	local size = s.camera.ViewportSize
	local shift = InventoryConfig.sideShift(s.fraction, CAMERA.distance, CAMERA.fov, size.X / math.max(1, size.Y))
	local right = s.look:Cross(Vector3.yAxis)
	local focus = s.root.Position + Vector3.yAxis * CAMERA.lift
	local offset = right * shift - s.look * CAMERA.distance
	-- A wall behind the camera pulls it in along the same line, so the character keeps its place on the screen.
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { s.humanoid.Parent :: Instance }
	local hit = workspace:Raycast(focus, offset, params)
	if hit then
		offset *= math.max(0.3, (hit.Distance - 0.5) / offset.Magnitude)
	end
	return CFrame.lookAlong(focus + offset, s.look)
end

local function turn(s: Shot, dt: number)
	local _, yaw = s.root.CFrame:ToOrientation()
	local target = if s.opening then math.atan2(s.look.X, s.look.Z) else s.homeYaw
	local gap = (target - yaw + math.pi) % (2 * math.pi) - math.pi
	if math.abs(gap) > 0.01 then
		local rate = if GuiService.ReducedMotionEnabled then 1 else 1 - math.exp(-CAMERA.turnRate * dt)
		s.root.CFrame = CFrame.new(s.root.Position) * CFrame.Angles(0, yaw + gap * rate, 0)
	end
end

local function step(dt: number)
	local s = shot
	if not s then
		return
	end
	if not s.root:IsDescendantOf(workspace) or s.humanoid.Health <= 0 then
		release(s, true)
		return
	end
	local jumped = (s.camera.CFrame.Position - s.written.Position).Magnitude > TAKEN_JUMP
	if s.camera.CameraType ~= Enum.CameraType.Scriptable or jumped then
		release(s, false)
		interruptedEvent:Fire()
		return
	end

	if s.humanoid.MoveDirection.Magnitude < 0.05 then
		gameSettings.RotationType = Enum.RotationType.MovementRelative
		turn(s, dt)
	end

	local seconds = if s.opening then TIME.camera else TIME.close
	local change = if GuiService.ReducedMotionEnabled then 1 else dt / seconds
	s.t = math.clamp(s.t + (if s.opening then change else -change), 0, 1)
	if s.t == 0 and not s.opening then
		release(s, true)
		return
	end
	local alpha = TweenService:GetValue(s.t, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
	local home = CFrame.new(s.root.Position) * s.home
	s.camera.CFrame = home:Lerp(stageView(s), alpha)
	s.camera.Focus = CFrame.new(s.root.Position)
	s.camera.FieldOfView = math.lerp(HOME_FOV, CAMERA.fov, alpha)
	s.written, s.writtenFov = s.camera.CFrame, s.camera.FieldOfView
	if s.writtenFov ~= HOME_FOV then
		s.fovs[s.writtenFov] = true
	end
	s.light.Brightness = LIGHT * alpha
	setDof(s, alpha)
end

-- Starts the move, or turns a running close back into an open. `fraction`: where across the view the character stands.
-- Returns false (and does nothing) when the character is not free to pose: dead, seated, in the air, or the camera
-- belongs to someone else.
function InventoryCameraController.open(fraction: number): boolean
	local running = shot
	if running then
		running.opening = true
		running.fraction = fraction
		return true
	end
	local camera = workspace.CurrentCamera
	local character = Players.LocalPlayer.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = humanoid and humanoid.RootPart
	if
		not camera
		or camera.CameraType ~= Enum.CameraType.Custom
		or not humanoid
		or not root
		or humanoid.Health <= 0
		or humanoid.Sit
		or humanoid.PlatformStand
		or root.Anchored
		or humanoid.FloorMaterial == Enum.Material.Air
	then
		return false
	end
	local look = camera.CFrame.LookVector * Vector3.new(1, 0, 1)
	if look.Magnitude < 0.01 then -- looking straight down
		look = root.CFrame.LookVector * Vector3.new(1, 0, 1)
	end
	local _, yaw = root.CFrame:ToOrientation()
	local dof = Lighting:FindFirstChild("QualityDof") -- made by Quality, off on the low tiers
	local effect = if dof and dof:IsA("DepthOfFieldEffect") then dof else nil
	local front = Instance.new("Attachment")
	front.Name = "BagLight"
	front.Position = Vector3.new(2, 2, -5) -- in front of the face, a little to the side
	front.Parent = root
	local light = Instance.new("PointLight")
	light.Brightness = 0
	light.Color = Color3.fromRGB(255, 238, 220)
	light.Range = 10
	light.Parent = front
	shot = {
		camera = camera,
		root = root,
		humanoid = humanoid,
		home = CFrame.new(-root.Position) * camera.CFrame,
		homeYaw = yaw,
		look = look.Unit,
		fraction = fraction,
		t = 0,
		opening = true,
		written = camera.CFrame,
		writtenFov = camera.FieldOfView,
		fovs = {},
		light = light,
		rotation = gameSettings.RotationType,
		dof = effect,
		dofBase = if effect
			then { far = effect.FarIntensity, focus = effect.FocusDistance, radius = effect.InFocusRadius }
			else nil,
	}
	camera.CameraType = Enum.CameraType.Scriptable
	RunService:BindToRenderStep(STEP, Enum.RenderPriority.Camera.Value + 1, step)
	return true
end

-- Eases back to the player's view, or cuts to it (`instant`) when another panel needs the camera now.
function InventoryCameraController.close(instant: boolean)
	local s = shot
	if not s then
		return
	end
	s.opening = false
	if instant then
		release(s, true)
	end
end

-- Follows a resized window or a rotated phone.
function InventoryCameraController.frame(fraction: number)
	if shot then
		shot.fraction = fraction
	end
end

return InventoryCameraController
