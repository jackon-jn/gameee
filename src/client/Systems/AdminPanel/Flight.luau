--!strict
-- Admin flight and noclip, client half. The server sets the attributes AdminFly and AdminNoclip (docs/spec/PHASE1.md,
-- Admin commands) and this moves the character by them, carried the way surfing does it. Flight goes along the camera
-- with the move keys, Space up, Shift down, and two buttons on a touch screen. Turned off, it sinks to the ground, slow
-- at the end, so no landing hurts. A teleport, a seat, a horse or a surfboard ends both.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Net = require(ReplicatedStorage.Shared.Net)
local SurfConfig = require(ReplicatedStorage.Shared.SurfConfig)
local Theme = require(script.Parent.Parent.Parent.Theme)

local SPEED = 60 -- studs/s, times AdminSpeed
local FORCE_G = 6 -- the push in body weights, as Surf: too little to fling another player
local SINK_SLOW, SINK_FAST = 15, 150 -- studs/s; the server counts a fall from 20 on, so the last studs stay under it
local SINK_BLIND = 40 -- studs/s while no ground is in sight (not streamed in yet)
local SINK_RANGE = 5000 -- studs
local TOUCH_DOWN = 1 -- studs above standing height where the feet take over
local STUCK = 0.5 -- seconds without sinking: caught on an edge the ray misses
local PRIORITY = 1500 -- over Movement, Surf and the horse call, under the open Bag (2000)

local player = Players.LocalPlayer
local Flight = {}

type Carry = {
	hum: Humanoid,
	root: BasePart,
	attachment: Attachment,
	push: LinearVelocity,
	align: AlignOrientation,
	sinking: boolean,
	stuckFor: number,
}

local carry: Carry? = nil
local ghosts: { [BasePart]: boolean } = {} -- the parts noclip has made passable
local clearAt: CFrame? = nil -- the last spot of a noclip that is not inside something
local lastAt: Vector3? = nil
local stepping: RBXScriptConnection? = nil

local keys = Instance.new("InputContext")
keys.Name = "AdminFlight"
keys.Priority = PRIORITY
keys.Sink = true -- Shift is also the dash, V the surfboard and Y the horse
keys.Enabled = false

local function action(name: string, codes: { Enum.KeyCode }): InputAction
	local made = Instance.new("InputAction")
	made.Name = name
	made.Type = Enum.InputActionType.Bool
	for _, code in codes do
		local binding = Instance.new("InputBinding")
		binding.KeyCode = code
		binding.Parent = made
	end
	made.Parent = keys
	return made
end

local up = action("Up", { Enum.KeyCode.Space, Enum.KeyCode.ButtonA })
local down = action("Down", { Enum.KeyCode.LeftShift, Enum.KeyCode.ButtonB })
action("Swallowed", { Enum.KeyCode.V, Enum.KeyCode.ButtonX, Enum.KeyCode.Y })
keys.Parent = ReplicatedStorage

local touchKeys: ScreenGui? = nil

local function showTouchKeys()
	local screen = touchKeys or Theme.screen("AdminFlight", 13)
	if not touchKeys then
		touchKeys = screen
		for i, made in { up, down } do
			local button = Theme.button(screen, made.Name, 14)
			button.Name = made.Name
			button.AnchorPoint = Vector2.new(1, 1)
			button.Size = UDim2.fromOffset(56, 56)
			button.Position = Theme.touchRowPosition(3 + i) -- over the dash and the surfboard, whose keys flight takes too
			local binding = Instance.new("InputBinding")
			binding.UIButton = button
			binding.Parent = made
		end
	end
	local on = keys.Enabled and UserInputService.PreferredInput == Enum.PreferredInput.Touch
	screen:SetAttribute("Shut", not on) -- a flight that ends while the HUD is hidden: HudFade must not bring them back
	screen.Enabled = on
end

local function body(): (Model?, Humanoid?, BasePart?)
	local character = player.Character
	local hum = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if character and hum and hum.Health > 0 and root and root:IsA("BasePart") then
		return character, hum, root
	end
	return nil, nil, nil
end

-- `keepLying`: a ride has taken the body over and needs it as it is.
local function letGo(keepLying: boolean?)
	local c = carry
	if not c then
		return
	end
	carry = nil
	keys.Enabled = false
	showTouchKeys()
	c.push:Destroy()
	c.align:Destroy()
	c.attachment:Destroy()
	if not keepLying then
		c.hum.PlatformStand = false
	end
end

local function take(hum: Humanoid, root: BasePart)
	local attachment = Instance.new("Attachment")
	attachment.Name = "AdminFlight"
	attachment.Parent = root
	local push = Instance.new("LinearVelocity")
	push.Attachment0 = attachment
	push.RelativeTo = Enum.ActuatorRelativeTo.World
	push.VelocityConstraintMode = Enum.VelocityConstraintMode.Vector
	push.VectorVelocity = Vector3.zero
	push.MaxForce = root.AssemblyMass * workspace.Gravity * FORCE_G
	push.Parent = root
	local align = Instance.new("AlignOrientation")
	align.Mode = Enum.OrientationAlignmentMode.OneAttachment
	align.Attachment0 = attachment
	align.MaxTorque = 1e8
	align.Responsiveness = 40
	align.CFrame = root.CFrame.Rotation
	align.Parent = root
	carry = {
		hum = hum,
		root = root,
		attachment = attachment,
		push = push,
		align = align,
		sinking = false,
		stuckFor = 0,
	}
end

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.RespectCanCollide = true
local overlap = OverlapParams.new()
overlap.FilterType = Enum.RaycastFilterType.Exclude
overlap.RespectCanCollide = true

-- Inside a wall or the ground. The overlap test does not see Terrain, so its voxel is read.
local function buried(character: Model, root: BasePart): boolean
	overlap.FilterDescendantsInstances = { character }
	if #workspace:GetPartsInPart(root, overlap) > 0 then
		return true
	end
	local corner = root.Position // 4 * 4
	local materials, filled = workspace.Terrain:ReadVoxels(Region3.new(corner, corner + 4 * Vector3.one), 4)
	return filled[1][1][1] > 0.5 and materials[1][1][1] ~= Enum.Material.Water
end

local function makeSolid()
	for part in ghosts do
		part.CanCollide = true
	end
	table.clear(ghosts)
end

-- Out of whatever the noclip has ended in.
local function climbOut()
	local character, _, root = body()
	if character and root and clearAt and buried(character, root) then
		character:PivotTo(clearAt)
		root.AssemblyLinearVelocity = Vector3.zero
		lastAt = root.Position
	end
	clearAt = nil
end

-- Studs from the soles to the ground below, or nil while none is in sight.
local function height(c: Carry): number?
	rayParams.FilterDescendantsInstances = { c.root.Parent :: Instance }
	local hit = workspace:Raycast(c.root.Position, Vector3.new(0, -SINK_RANGE, 0), rayParams)
	local legs = if c.hum.RigType == Enum.HumanoidRigType.R6 then 2 else c.hum.HipHeight
	return if hit then hit.Distance - legs - c.root.Size.Y / 2 else nil
end

local function steer(c: Carry)
	local camera = workspace.CurrentCamera.CFrame
	local move = c.hum.MoveDirection -- follows the keys and the stick, flat, turned with the camera
	local ahead = Vector3.new(camera.LookVector.X, 0, camera.LookVector.Z)
	ahead = if ahead.Magnitude > 0.01 then ahead.Unit else c.root.CFrame.LookVector
	local way = camera.LookVector * move:Dot(ahead) + camera.RightVector * move:Dot(camera.RightVector)
	if not UserInputService:GetFocusedTextBox() then
		way += Vector3.yAxis * ((if up:GetState() then 1 else 0) - (if down:GetState() then 1 else 0))
	end
	if way.Magnitude > 1 then
		way = way.Unit
	end
	local times = player:GetAttribute("AdminSpeed")
	local velocity = way * SPEED * (if type(times) == "number" then times else 1)
	local above = if velocity.Y < -SINK_SLOW then height(c) else nil
	if above then -- as in `sink`: flown into the ground at full speed, the server would count a fall
		velocity = Vector3.new(velocity.X, math.max(velocity.Y, -math.max(above * 2, SINK_SLOW)), velocity.Z)
	end
	c.push.VectorVelocity = velocity
	c.align.CFrame = CFrame.lookAlong(Vector3.zero, ahead)
	c.stuckFor = 0
end

local function sink(c: Carry, dt: number)
	local above = height(c)
	c.stuckFor = if math.abs(c.root.AssemblyLinearVelocity.Y) < 1 then c.stuckFor + dt else 0
	if (above and above <= TOUCH_DOWN) or c.stuckFor > STUCK then
		letGo()
		return
	end
	local speed = if above then math.clamp(above * 2, SINK_SLOW, SINK_FAST) else SINK_BLIND
	c.push.VectorVelocity = Vector3.new(0, -speed, 0)
end

local function give(attribute: string, command: string)
	if player:GetAttribute(attribute) then
		Net.fireServer("DevTools.Run", command, { on = false })
	end
end

local function halt()
	if stepping then
		stepping:Disconnect()
		stepping = nil
	end
	lastAt = nil
	clearAt = nil
	makeSolid()
end

local function step(dt: number)
	local character, hum, root = body()
	local c = carry
	if not (character and hum and root) or (c and c.root ~= root) then
		letGo() -- dead, or a new body: the server takes the attributes back by itself
		halt()
		return
	end
	local ridden = player:GetAttribute("Riding") == true or player:GetAttribute("Surfing") ~= nil
	local times = player:GetAttribute("AdminSpeed")
	local reach = SPEED * (if type(times) == "number" then times else 1) * dt
	local jumped = lastAt ~= nil and (root.Position - lastAt).Magnitude > SurfConfig.TELEPORT_JUMP + 2 * reach
	if ridden or jumped or hum.Sit or root.Anchored then
		letGo(ridden)
		halt()
		give("AdminFly", "fly")
		give("AdminNoclip", "noclip")
		return
	end
	lastAt = root.Position
	if player:GetAttribute("AdminNoclip") then
		for _, part in character:GetDescendants() do
			if part:IsA("BasePart") and part.CanCollide then
				part.CanCollide = false
				ghosts[part] = true
			end
		end
		if not buried(character, root) then
			clearAt = root.CFrame
		end
	end
	if c then
		hum.PlatformStand = true -- an updraft or a knock may have stood it up
		if c.sinking then
			sink(c, dt)
		else
			steer(c)
		end
	elseif not player:GetAttribute("AdminNoclip") then
		halt()
	end
end

local function follow()
	local flying = player:GetAttribute("AdminFly") == true
	local ghost = player:GetAttribute("AdminNoclip") == true
	if not ghost then
		makeSolid()
		climbOut()
	end
	local _, hum, root = body()
	if flying and hum and root then
		if not carry then
			take(hum, root)
		end
		(carry :: Carry).sinking = false
	elseif carry and not flying then
		climbOut()
		carry.sinking = true
	end
	keys.Enabled = carry ~= nil and flying
	showTouchKeys()
	if (carry or ghost) and not stepping then
		stepping = RunService.PreSimulation:Connect(step)
	end
end

function Flight.start()
	player:GetAttributeChangedSignal("AdminFly"):Connect(follow)
	player:GetAttributeChangedSignal("AdminNoclip"):Connect(follow)
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(showTouchKeys)
	follow()
end

return Flight
