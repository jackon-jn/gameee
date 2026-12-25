--!strict
-- First person: the hand is out of the picture between blows, so a weapon that wants to be seen (`rest` of its pack) is
-- held in the lower corner of the view while its owner stands or runs. Only drawn: the real hold stays as it was.

local WeaponGuard = require(game:GetService("ReplicatedStorage").Shared.WeaponGuard)

local EyesHold = {}

export type State = { w: number, stride: number, t: number }

-- `rest` is chosen for a view angle of 70 degrees and a window 2.2 times as wide as high; this fits it to others.
function EyesHold.at(rest: CFrame, eye: CFrame, view: Vector2, fov: number, sway: Vector3): CFrame
	local tall = math.tan(math.rad(fov / 2)) / math.tan(math.rad(35))
	local broad = math.sqrt(math.min(view.X / math.max(view.Y, 1) / 2.2, 1))
	return eye * CFrame.new(rest.Position * Vector3.new(tall * broad, tall, 1) + sway) * rest.Rotation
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
	s.w = if idle then math.min(s.w + dt / 0.28, 1) else math.max(s.w - dt / 0.14, 0)
	s.t += dt
	s.stride += dt * math.min(pace, 30) * 0.42
	if s.w <= 0 then
		return seat
	end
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
	at += Vector3.yAxis * math.max(floor + 0.1 - low, 0)
	return seat:Lerp(torso:ToObjectSpace(at), s.w * s.w * (3 - 2 * s.w))
end

return EyesHold
