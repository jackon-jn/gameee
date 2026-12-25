--!strict
-- This player's own view during a dive: out of the diver's own eyes, up and all the way down, then the view they had
-- before. The engine's first person does the looking round (mouse, stick, finger). Systems/Abilities drives it.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local ViewAngle = require(script.Parent.Parent.ViewAngle)

local SHALLOW = -0.42 -- the eyes point at least this far down on the way up, so that the ground is in view
local EASE = 14 -- how fast they turn there

type View = {
	root: BasePart,
	distance: number?, -- studs behind the body before; nil: it was first person already
	tilt: number, -- how far up or down the view looked before
	toward: Vector3,
	turning: boolean,
}

local SkyAim = {}
local player = Players.LocalPlayer
local view: View? = nil

local function step(dt: number)
	local now = view
	if not now then
		return
	end
	local char = now.root.Parent
	local humanoid = char and char:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		SkyAim.close()
		return
	end
	-- the body rises faster than the engine fades it out of the way
	for _, thing in (char :: Instance):GetDescendants() do
		if thing:IsA("BasePart") then
			thing.LocalTransparencyModifier = 1
		end
	end
	if now.turning then -- on the way up the eyes stay on what the player aimed at
		local camera = workspace.CurrentCamera
		local way = (now.toward - camera.CFrame.Position).Unit
		if way ~= way then
			return
		end
		way = Vector3.new(way.X, math.clamp(way.Y, -0.9, SHALLOW), way.Z)
		local look = camera.CFrame.LookVector:Lerp(way.Unit, 1 - math.exp(-EASE * dt))
		camera.CFrame = CFrame.lookAlong(camera.CFrame.Position, look)
	end
end

-- Into the diver's eyes, which turn to `toward`.
function SkyAim.open(root: BasePart, toward: Vector3)
	local camera = workspace.CurrentCamera
	if view or camera.CameraType ~= Enum.CameraType.Custom then
		return
	end
	local distance = (camera.CFrame.Position - camera.Focus.Position).Magnitude
	view = {
		root = root,
		distance = if ViewAngle.first() then nil else math.max(distance, player.CameraMinZoomDistance),
		tilt = camera.CFrame.LookVector.Y,
		toward = toward,
		turning = true,
	}
	player.CameraMode = Enum.CameraMode.LockFirstPerson
end

-- At the top: from here on the player looks where they want.
function SkyAim.free()
	if view then
		view.turning = false
	end
end

-- The dive is over, or was cut short: as far behind the body as before.
function SkyAim.close()
	local now = view
	if not now then
		return
	end
	view = nil
	player.CameraMode = Enum.CameraMode.Classic
	local camera = workspace.CurrentCamera
	local look = camera.CFrame.LookVector * Vector3.new(1, 0, 1)
	if look.Magnitude > 0.01 then -- back to the level of the fight, not down at the own feet
		local level = look.Unit * math.sqrt(1 - now.tilt ^ 2) + Vector3.new(0, now.tilt, 0)
		camera.CFrame = CFrame.lookAlong(camera.CFrame.Position, level)
	end
	local distance = now.distance
	if distance then -- a pinned zoom range is the only way to set the distance
		local least, most = player.CameraMinZoomDistance, player.CameraMaxZoomDistance
		player.CameraMaxZoomDistance = math.max(distance, least)
		player.CameraMinZoomDistance = distance
		task.delay(0.1, function()
			player.CameraMinZoomDistance = least
			player.CameraMaxZoomDistance = most
		end)
	end
end

function SkyAim.start()
	RunService:BindToRenderStep("SkyAim", Enum.RenderPriority.Camera.Value + 1, step)
	player.CharacterRemoving:Connect(SkyAim.close)
end

return SkyAim
