--!strict
-- Steers a skiff for the local driver: speed and turning from the seat, height and tilt from the shared swell. The
-- server has given this client the hull, so the forces here are the only ones that move it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local SeaLayout = require(ReplicatedStorage.Shared.SeaLayout)
local SwimConfig = require(ReplicatedStorage.Shared.SwimConfig)

local BOW = 15 -- studs from the hull's middle that must stay clear ahead (or astern)
local BRAKE = 60 -- studs a second, each second, when the way is not clear
local PROBE_UP = 4 -- the depth probe starts this far above the sea
local LIFT, MAX_LIFT = 8, 30 -- how fast the hull is drawn back onto the wave
local FORCE_G = 6 -- the strongest push, in multiples of the boat's weight

local Boat = {}

type Helm = { attachment: Attachment, push: LinearVelocity, align: AlignOrientation, steering: RBXScriptConnection }
local helm: Helm? = nil

local function letGo()
	local h = helm
	if h then
		helm = nil
		h.steering:Disconnect()
		h.push:Destroy()
		h.align:Destroy()
		h.attachment:Destroy()
	end
end

-- Takes the helm when this client's humanoid sits in a skiff's seat; lets go by itself when they leave it.
function Boat.take(humanoid: Humanoid, seat: VehicleSeat)
	letGo()
	local model = seat.Parent
	local hull = if model and model:IsA("Model") then model.PrimaryPart else nil
	if not model or not hull then
		return
	end
	local attachment = Instance.new("Attachment")
	attachment.Name = "Helm"
	attachment.Parent = hull
	local push = Instance.new("LinearVelocity")
	push.Attachment0 = attachment
	push.RelativeTo = Enum.ActuatorRelativeTo.World
	push.VelocityConstraintMode = Enum.VelocityConstraintMode.Vector
	push.VectorVelocity = Vector3.zero
	push.Parent = hull
	local align = Instance.new("AlignOrientation")
	align.Mode = Enum.OrientationAlignmentMode.OneAttachment
	align.Attachment0 = attachment
	align.MaxTorque = 1e8
	align.Responsiveness = 20
	align.CFrame = hull.CFrame.Rotation
	align.Parent = hull

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { model, humanoid.Parent :: Instance }
	params.IgnoreWater = true
	params.RespectCanCollide = true
	-- The sea's edge, or anything solid nearer the surface than the draft.
	local function blocked(way: Vector3, reach: number): boolean
		local at = hull.Position + way * reach
		return not SwimConfig.sails(at.X, at.Z)
			or workspace:Raycast(
					Vector3.new(at.X, SeaLayout.SEA_Y + PROBE_UP, at.Z),
					Vector3.new(0, -(PROBE_UP + SwimConfig.BOAT_DRAFT), 0),
					params
				)
				~= nil
	end

	local _, yaw = hull.CFrame:ToOrientation()
	local speed = 0
	local steering = RunService.Heartbeat:Connect(function(dt)
		if humanoid.SeatPart ~= seat or humanoid.Health <= 0 or not hull:IsDescendantOf(workspace) then
			return letGo()
		end
		-- the engine's own vehicle controls feed the seat from keys, thumbstick and gamepad alike
		local throttle = math.clamp(seat.ThrottleFloat, -1, 1)
		local goal = throttle * (if throttle >= 0 then SwimConfig.BOAT_SPEED else SwimConfig.BOAT_REVERSE)
		local rate = SwimConfig.BOAT_ACCEL
		yaw -= math.clamp(seat.SteerFloat, -1, 1) * SwimConfig.BOAT_TURN * speed / SwimConfig.BOAT_SPEED * dt
		local heading = CFrame.Angles(0, yaw, 0).LookVector
		local way = math.sign(if speed ~= 0 then speed else goal)
		-- looks as far ahead as a second's sailing, so it slows into the shallows and stops at them
		if way ~= 0 and blocked(heading * way, BOW + math.abs(speed)) then
			goal, rate = if goal * way > 0 then 0 else goal, BRAKE
		end
		speed += math.clamp(goal - speed, -rate * dt, rate * dt)

		local at = hull.Position
		local rise, pitch, roll = SwimConfig.wave(workspace:GetServerTimeNow(), at.X, at.Z)
		local lift = math.clamp((SeaLayout.SEA_Y + rise - at.Y) * LIFT, -MAX_LIFT, MAX_LIFT)
		push.MaxForce = hull.AssemblyMass * workspace.Gravity * FORCE_G -- each step: the crew is part of it
		push.VectorVelocity = heading * speed + Vector3.new(0, lift, 0)
		align.CFrame = CFrame.Angles(0, yaw, 0) * CFrame.Angles(pitch, 0, roll)
	end)
	helm = { attachment = attachment, push = push, align = align, steering = steering }
end

return Boat
