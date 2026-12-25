--!strict
-- Blink (StarterPack "Blink", hotbar slot 3): click to teleport to the mouse cursor.
-- The client sends only the clicked point. The server checks the tool is equipped, the cooldown and the range,
-- finds ground under the point, then moves the character there.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local FallDamage = require(script.Parent.Systems.FallDamage)

local TOOL_NAME = "Blink"
local RANGE = 1000 -- studs from the root part to the clicked point
local COOLDOWN = 0.1 -- no gameplay cooldown; only stops remote spam (max 10 blinks a second)
local GROUND_PROBE = 15 -- studs searched below the clicked point for ground

local remote = Instance.new("RemoteEvent")
remote.Name = "BlinkTo"
remote.Parent = ReplicatedStorage

local lastBlink: { [Player]: number } = {}
Players.PlayerRemoving:Connect(function(player)
	lastBlink[player] = nil
end)

-- ponytail: no line-of-sight check, so a blink can pass through a wall within RANGE; add a raycast from the
-- head to the point if walls must block it.
remote.OnServerEvent:Connect(function(player: Player, target: unknown)
	if typeof(target) ~= "Vector3" then
		return
	end
	local character = player.Character
	if character == nil then
		return
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart")
	local tool = character:FindFirstChild(TOOL_NAME)
	if humanoid == nil or humanoid.Health <= 0 or root == nil or not root:IsA("BasePart") then
		return
	end
	if
		character:GetAttribute("Stunned")
		or character:GetAttribute("Silenced")
		or humanoid:GetAttribute("SpeedShare") == 0
	then
		return
	end
	if tool == nil or not tool:IsA("Tool") then -- must be equipped
		return
	end
	local now = os.clock()
	if now - (lastBlink[player] or -math.huge) < COOLDOWN then
		return
	end
	-- written as `not (<=)` so a NaN or infinite point fails too
	if not ((target - root.Position).Magnitude <= RANGE) then
		return
	end

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character }
	params.RespectCanCollide = true
	local ground = workspace:Raycast(target + Vector3.new(0, 3, 0), Vector3.new(0, -(GROUND_PROBE + 3), 0), params)
	if ground == nil then
		return
	end
	lastBlink[player] = now

	local stand = ground.Position + Vector3.new(0, math.max(humanoid.HipHeight, 2) + root.Size.Y / 2, 0)
	local facing = Vector3.new(target.X - root.Position.X, 0, target.Z - root.Position.Z)
	local look = if facing.Magnitude > 0.01 then facing.Unit else root.CFrame.LookVector
	character:PivotTo(CFrame.lookAt(stand, stand + look))
	root.AssemblyLinearVelocity = Vector3.zero
	FallDamage.forget(player) -- a blink ends the fall; it is not a landing
end)
