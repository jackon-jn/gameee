--!strict
-- This player's own view during a dive: straight down from high above to choose the place, then behind the diver all the
-- way down, and back to exactly the view it took over. Local only; Systems/Abilities drives it.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local ViewAngle = require(script.Parent.Parent.ViewAngle)

local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)
local EYE = 35 -- studs from the diver up to the eye
local CHASE = 13 -- studs behind the diver on the way down
local STICK = 70 -- studs a second the place moves by thumbstick
local BLEND = { sky = 0.35, chase = 0.16, back = 0.3 }

type View = {
	root: BasePart,
	mode: "sky" | "chase" | "back",
	since: number,
	from: CFrame, -- the view when this mode began
	home: CFrame, -- the player's own view, its place relative to the body
	heading: Vector3,
	inside: boolean, -- it began in first person: the body has to be shown
	stick: Vector3, -- where a thumbstick has moved the place to, from right below
	down: { from: Vector3, goal: Vector3, time: number }?,
}

local SkyAim = {}
local view: View? = nil

local function smooth(u: number): number
	u = math.clamp(u, 0, 1)
	return u * u * (3 - 2 * u)
end

-- As near to `eye` as this view of the body gets without going through a wall or a roof.
local function clear(body: BasePart, eye: Vector3): Vector3
	local params = RaycastParams.new()
	params.RespectCanCollide = true
	params.FilterDescendantsInstances = { body.Parent :: Instance }
	local way = eye - body.Position
	if way.Magnitude < 1 then
		return eye
	end
	local hit = workspace:Spherecast(body.Position, 0.6, way, params)
	return if hit then body.Position + way.Unit * hit.Distance else eye
end

local function mode(now: View, name: "sky" | "chase" | "back")
	now.mode, now.since, now.from = name, os.clock(), workspace.CurrentCamera.CFrame
end

local function finish(now: View)
	view = nil
	local camera = workspace.CurrentCamera
	if now.root.Parent then
		camera.CFrame = now.home + now.root.Position
	end
	camera.CameraType = Enum.CameraType.Custom
	camera:SetAttribute("Shakes", nil)
end

local function step(dt: number)
	local now = view
	if not now then
		return
	end
	local root, camera = now.root, workspace.CurrentCamera
	local char = root.Parent
	local humanoid = char and char:FindFirstChildOfClass("Humanoid")
	if not (char and humanoid) or humanoid.Health <= 0 then
		finish(now)
		return
	end
	local body, age = root.Position, os.clock() - now.since
	local own = now.home + body
	local want = own
	if now.mode == "sky" then
		UserInputService.MouseBehavior = Enum.MouseBehavior.Default
		now.stick += humanoid.MoveDirection * FLAT * STICK * dt
		local eye = body + UP * EYE
		want = CFrame.lookAt(eye, body, now.heading)
	elseif now.mode == "chase" and now.down then
		local along = (now.down.goal - now.down.from).Unit
		local eye = body - along * CHASE - now.heading * 5
		local behind = CFrame.lookAt(eye, now.down.goal + now.heading * 2, now.heading)
		want = behind:Lerp(own, smooth((age / now.down.time - 0.45) / 0.55)) -- it lands in the player's own view
	end
	if now.inside then
		for _, part in char:GetDescendants() do
			if part:IsA("BasePart") then
				part.LocalTransparencyModifier = 0
			end
		end
	end
	local seen = now.from:Lerp(want, smooth(age / BLEND[now.mode]))
	camera.CFrame = seen.Rotation + clear(root, seen.Position)
	if now.mode == "back" and age > BLEND.back then
		finish(now)
	end
end

-- The view goes up over the body.
function SkyAim.open(root: BasePart)
	local camera = workspace.CurrentCamera
	if view or camera.CameraType ~= Enum.CameraType.Custom then
		return
	end
	local look = camera.CFrame.LookVector * FLAT
	view = {
		root = root,
		mode = "sky",
		since = os.clock(),
		from = camera.CFrame,
		home = camera.CFrame - root.Position,
		heading = if look.Magnitude > 0.01 then look.Unit else root.CFrame.LookVector,
		inside = ViewAngle.first(),
		stick = Vector3.zero,
		down = nil,
	}
	camera.CameraType = Enum.CameraType.Scriptable
	camera:SetAttribute("Shakes", true) -- it is placed anew every frame, so Feel may shake it
end

-- The point at the height `floor` that the player points at: the mouse, `tap` (a finger), or the thumbstick.
function SkyAim.point(origin: Vector3, tap: Vector2?): Vector3
	local now = view
	local at = tap
	if not at and UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse then
		at = UserInputService:GetMouseLocation()
	end
	if at then
		local ray = workspace.CurrentCamera:ViewportPointToRay(at.X, at.Y)
		if ray.Direction.Y < -0.05 then
			return ray.Origin + ray.Direction * ((ray.Origin.Y - origin.Y) / -ray.Direction.Y)
		end
	end
	return origin + (if now then now.stick else Vector3.zero)
end

-- The place is chosen: down behind the diver, `time` seconds.
function SkyAim.chase(goal: Vector3, time: number)
	local now = view
	if now then
		now.down = { from = now.root.Position, goal = goal, time = time }
		mode(now, "chase")
	end
end

-- The dive is over, or was cut short: the player's own view again.
function SkyAim.close()
	local now = view
	if now and now.mode ~= "back" then
		mode(now, "back")
	end
end

function SkyAim.start()
	RunService:BindToRenderStep("SkyAim", Enum.RenderPriority.Camera.Value + 1, step)
	Players.LocalPlayer.CharacterRemoving:Connect(function()
		if view then
			finish(view)
		end
	end)
end

return SkyAim
