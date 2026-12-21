--!strict
-- Smooth shift lock (Left Ctrl): the mouse stays in the centre, the camera slides over the right shoulder on a spring
-- and the body turns smoothly to where the camera looks. It replaces Roblox's own mouse lock, which is switched off.
-- CameraFeel calls step() each frame after the default camera. A new character starts unlocked.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Parkour = require(script.Parent.Parent.Parkour)

local OFFSET = Vector3.new(1.75, 0.25, 0)
local DAMPER = 0.7
local SPEED_IN, SPEED_OUT = 10, 14
local TURN_SPEED = 15 -- per second
local FIRST_PERSON = 1.5 -- studs from head to camera; closer than this there is no shoulder

local player = Players.LocalPlayer
local ShiftLock = {}

local on = false
local turning = false -- we switched AutoRotate off
local position, velocity = Vector3.zero, Vector3.zero

local function spring(target: Vector3, dt: number): Vector3
	local speed = if on then SPEED_IN else SPEED_OUT
	velocity += ((target - position) * speed * speed - velocity * 2 * DAMPER * speed) * dt
	position += velocity * dt
	if (target - position).Magnitude < 1e-3 and velocity.Magnitude < 1e-2 then
		position, velocity = target, Vector3.zero
	end
	return position
end

local function set(value: boolean)
	if on == value then
		return
	end
	on = value
	UserInputService.MouseBehavior = if on then Enum.MouseBehavior.LockCenter else Enum.MouseBehavior.Default
end

-- Turns the body and returns the shoulder offset for the camera.
function ShiftLock.step(char: Model, hum: Humanoid, root: BasePart, active: boolean, dt: number): Vector3
	if on and active then
		UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter -- the default camera resets it each frame
	end
	-- Moves that steer the body themselves keep it.
	local turn = on
		and active
		and not (hum.Sit or hum.PlatformStand or root.Anchored)
		and not char:GetAttribute("Crawling")
		and not char:GetAttribute("Ragdolled")
		and Parkour.state() == nil
	local camera = workspace.CurrentCamera
	if turn then
		turning = true
		hum.AutoRotate = false
		local _, yaw = camera.CFrame:ToOrientation()
		local goal = CFrame.new(root.Position) * CFrame.Angles(0, yaw, 0)
		root.CFrame = root.CFrame:Lerp(goal, math.min(dt * TURN_SPEED, 1))
	elseif turning then
		turning = false
		hum.AutoRotate = true
	end
	local head = char:FindFirstChild("Head")
	local close = head ~= nil
		and head:IsA("BasePart")
		and (head.Position - camera.CFrame.Position).Magnitude < FIRST_PERSON
	local offset = spring(if on and active then OFFSET else Vector3.zero, dt)
	return if close then Vector3.zero else offset
end

function ShiftLock.start()
	player.DevEnableMouseLock = false
	local context = Instance.new("InputContext")
	context.Name = "ShiftLock"
	local action = Instance.new("InputAction")
	action.Name = "Toggle"
	action.Type = Enum.InputActionType.Bool
	local binding = Instance.new("InputBinding")
	binding.KeyCode = Enum.KeyCode.LeftControl
	binding.Parent = action
	action.Parent = context
	action.Pressed:Connect(function()
		set(not on)
	end)
	context.Parent = ReplicatedStorage -- same home as Movement's context
	player.CharacterAdded:Connect(function()
		turning = false
		set(false)
	end)
end

return ShiftLock
