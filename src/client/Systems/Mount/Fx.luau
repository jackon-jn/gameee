--!strict
-- What only the rider sees: the view widens from a trot to a full gallop, near full speed a ring of air bursts open
-- once and wind streaks pass (neither with reduced motion), and the camera looks back while asked to. begin() starts it, setSpeed() feeds it, finish() eases the
-- view back and tears it all down.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local MountConfig = require(ReplicatedStorage.Shared.MountConfig)
local ViewAngle = require(script.Parent.Parent.Parent.ViewAngle)

local FOV_EASE = 6 -- per second
local HOME_FOV = 70 -- the resting view; the camera's own value may still be easing back from a surf
local STREAKS = 60 -- a second at a full gallop
local RING = "rbxassetid://116604875426361" -- a thin broken ring, as in FireballFx.Kit
local BACK_UNDO, BACK_TURN = "MountLookBackUndo", "MountLookBackTurn"
local WALL_GAP = 0.6 -- studs the turned view stays off a wall
local HEAD_ROOM = 9 -- studs ahead of the rider that a stag's antlers fill
local OVER_HEAD = Vector3.new(0, 1.5, 0) -- where the view turns when it would land in the antlers

local viewParams = RaycastParams.new()
viewParams.RespectCanCollide = true
viewParams.IgnoreWater = true

local Fx = {}

local conn: RBXScriptConnection? = nil
local active = false
local row: MountConfig.Mount = MountConfig.MOUNTS[MountConfig.DEFAULT] -- the mount now ridden, or last
local speed = 0
local ownFov: number? = nil -- the view before it widened; nil while it is not widened
local wind: Part? = nil
local streaks: ParticleEmitter? = nil
local ring: Attachment? = nil
local fast = false
local lookingBack = false
local ownView: CFrame? = nil -- the camera script's own view, while the shown one is turned round

local function buildWind()
	local part = Instance.new("Part")
	part.Name = "MountWind"
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
	part.Transparency = 1
	part.Size = Vector3.new(34, 18, 30)
	local e = Instance.new("ParticleEmitter")
	e.Enabled = false
	e.Shape = Enum.ParticleEmitterShape.Box
	e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	e.Orientation = Enum.ParticleOrientation.VelocityParallel
	e.Lifetime = NumberRange.new(0.3, 0.5)
	e.Speed = NumberRange.new(70, 90)
	e.EmissionDirection = Enum.NormalId.Front
	e.SpreadAngle = Vector2.new(4, 4)
	e.Texture = "rbxasset://textures/whiteCircle.png"
	e.Size = NumberSequence.new(0.4)
	e.Squash = NumberSequence.new(-3) -- a dot drawn out along its motion
	e.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.2, 0.5),
		NumberSequenceKeypoint.new(1, 0.7),
	})
	e.LightEmission = 0.4
	e.Color = ColorSequence.new(Color3.fromRGB(235, 245, 255))
	e.Parent = part
	part.Parent = workspace.CurrentCamera
	wind, streaks = part, e
end

-- The ring stands across the way ridden, where the mount broke into the gallop.
local function buildRing(root: BasePart)
	local at = Instance.new("Attachment")
	at.Name = "MountRing"
	local e = Instance.new("ParticleEmitter")
	e.Enabled = false
	e.Texture = RING
	e.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
	e.EmissionDirection = Enum.NormalId.Front
	e.Speed = NumberRange.new(1)
	e.Lifetime = NumberRange.new(0.45)
	e.Rotation = NumberRange.new(0, 360)
	e.Size = NumberSequence.new(3, 17)
	e.Transparency = NumberSequence.new(0.35, 1)
	e.LightEmission = 0.4
	e.Color = ColorSequence.new(Color3.fromRGB(235, 245, 255))
	e.Parent = at
	at.Parent = root
	ring = at
end

local function teardown()
	if conn then
		conn:Disconnect()
		conn = nil
	end
	if wind then
		wind:Destroy()
		wind, streaks = nil, nil
	end
end

local function step(dt: number)
	local camera = workspace.CurrentCamera
	local share = math.clamp((speed - row.trot) / (row.gallop - row.trot), 0, 1)
	if camera.CameraType ~= Enum.CameraType.Scriptable then -- the Bag and the scenes own the view of theirs
		if share > 0 and ownFov == nil then
			ownFov = HOME_FOV
		end
		local own = ownFov
		if own then
			local goal = own + MountConfig.FOV_ADD * share
			local fov = ViewAngle.base()
			fov += (goal - fov) * (1 - math.exp(-FOV_EASE * dt))
			if share == 0 and math.abs(fov - own) < 0.05 then
				fov = own
				ownFov = nil
			end
			ViewAngle.setBase(fov)
		end
	end
	if wind and streaks then
		local was = fast
		fast = speed >= MountConfig.STREAK_FROM * row.gallop and not GuiService.ReducedMotionEnabled
		if fast and not was and ring then
			(ring:FindFirstChildOfClass("ParticleEmitter") :: ParticleEmitter):Emit(1)
		end
		streaks.Enabled = fast
		if fast then
			streaks.Rate = STREAKS * speed / row.gallop
			-- ahead of the camera, streaming toward it
			wind.CFrame = camera.CFrame * CFrame.new(0, 0, -40) * CFrame.Angles(0, math.pi, 0)
		end
	end
	if not active and ownFov == nil then
		teardown()
	end
end

function Fx.begin(ridden: MountConfig.Mount, root: BasePart)
	active = true
	row = ridden
	speed = 0
	fast = false
	buildRing(root)
	if conn == nil then
		buildWind()
		conn = RunService.Heartbeat:Connect(step)
	end
end

function Fx.setSpeed(now: number)
	speed = now
end

-- The camera script reads its own last CFrame back each frame, so the turn is undone before it runs and made again
-- after it. The controls run in between: the move keys keep meaning what they mean looking ahead.
-- The turned view comes closer when a wall stands between it and the rider.
function Fx.lookBack(on: boolean)
	if on == lookingBack then
		return
	end
	lookingBack = on
	local function undo()
		if ownView then
			workspace.CurrentCamera.CFrame = ownView
			ownView = nil
		end
	end
	if not on then
		RunService:UnbindFromRenderStep(BACK_UNDO)
		RunService:UnbindFromRenderStep(BACK_TURN)
		undo()
		return
	end
	local char = Players.LocalPlayer.Character
	viewParams.FilterDescendantsInstances = if char then { char } else {}
	RunService:BindToRenderStep(BACK_UNDO, Enum.RenderPriority.First.Value, undo)
	RunService:BindToRenderStep(BACK_TURN, Enum.RenderPriority.Camera.Value + 1, function()
		local camera = workspace.CurrentCamera
		if camera.CameraType == Enum.CameraType.Scriptable then
			return
		end
		ownView = camera.CFrame
		local centre = CFrame.new(camera.Focus.Position)
		local turned = centre * CFrame.Angles(0, math.pi, 0) * centre:Inverse() * camera.CFrame
		local out = turned.Position - centre.Position
		local wall = workspace:Raycast(centre.Position, out, viewParams)
		local room = if wall then wall.Distance - WALL_GAP else out.Magnitude
		if room < HEAD_ROOM then
			turned = turned.Rotation + centre.Position + OVER_HEAD
		elseif wall then
			turned = turned.Rotation + centre.Position + out.Unit * room
		end
		camera.CFrame = turned
	end)
end

function Fx.finish()
	active = false
	speed = 0
	if ring then
		ring:Destroy()
		ring = nil
	end
	Fx.lookBack(false)
end

return Fx
