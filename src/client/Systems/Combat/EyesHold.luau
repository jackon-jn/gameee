--!strict
-- First person: the hand is out of the picture between blows, so a weapon that wants to be seen (`rest` of its pack) is
-- held in the lower corner of the view while its owner stands or runs. Only drawn: the real hold stays as it was.

local WeaponGuard = require(game:GetService("ReplicatedStorage").Shared.WeaponGuard)

local EyesHold = {}

-- `up`: goes to the resting hold; `off`: where it was drawn at the last change, seen from its new goal; `left`: share of
-- `off` still to go.
export type State = { up: boolean, left: number, off: CFrame, last: CFrame, stride: number, t: number }

function EyesHold.new(): State
	return { up = false, left = 0, off = CFrame.new(), last = CFrame.new(), stride = 0, t = 0 }
end

-- `rest` is chosen for a view angle of 70 degrees and a window 2.2 times as wide as high; this fits it to others.
function EyesHold.at(rest: CFrame, eye: CFrame, view: Vector2, fov: number, sway: Vector3): CFrame
	local tall = math.tan(math.rad(fov / 2)) / math.tan(math.rad(35))
	local broad = math.sqrt(math.min(view.X / math.max(view.Y, 1) / 2.2, 1))
	return eye * CFrame.new(rest.Position * Vector3.new(tall * broad, tall, 1) + sway) * rest.Rotation
end

local function resting(s: State, id: string, rest: CFrame, pace: number, floor: number): CFrame
	local run = math.min(pace / 18, 1)
	local sway = Vector3.new(
		0.12 * run * math.cos(s.stride),
		0.03 * math.sin(s.t * 1.6) - 0.1 * run * math.abs(math.sin(s.stride)),
		0
	)
	local camera = workspace.CurrentCamera
	local at = EyesHold.at(rest, camera.CFrame, camera.ViewportSize, camera.FieldOfView, sway)
	local low = math.huge -- looking down it must not dip into the ground
	local solid: { Vector3 } = WeaponGuard.solid(id) or {}
	for _, point in solid do
		low = math.min(low, (at * point).Y)
	end
	return at + Vector3.yAxis * math.max(floor + 0.1 - low, 0)
end

-- Moves the handle `seat` (Torso space) toward the resting hold while `idle`. `floor` is the height of the ground.
function EyesHold.step(
	s: State,
	id: string,
	rest: CFrame,
	seat: CFrame,
	torso: CFrame,
	idle: boolean,
	pace: number,
	floor: number,
	dt: number
): CFrame
	s.t += dt
	s.stride += dt * math.min(pace, 30) * 0.42
	local goal = if idle then torso:ToObjectSpace(resting(s, id, rest, pace, floor)) else seat
	if idle ~= s.up then
		-- The way to a goal that turns by itself is fixed here: read anew each frame it flips to the other side of the
		-- half turn, and the weapon snaps round.
		s.up, s.left, s.off = idle, 1, goal:ToObjectSpace(s.last)
	end
	s.left = math.max(s.left - dt / (if idle then 0.28 else 0.14), 0)
	s.last = goal * CFrame.new():Lerp(s.off, s.left * s.left * (3 - 2 * s.left))
	return s.last
end

return EyesHold
