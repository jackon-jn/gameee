--!strict
-- Swing vines, client half (docs/MVP-SPEC.md, Playground, "Vines"): catching a vine in the air, the kinematic pendulum
-- swing, letting go with Jump, the rope turning for every swinger, idle sway, the R6 arm pose and the one-time hint.
-- The numbers and the maths are in src/shared/VineConfig.luau. The swinger's own client owns its movement.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local MovementConfig = require(ReplicatedStorage.Shared.MovementConfig)
local Net = require(ReplicatedStorage.Shared.Net)
local VineConfig = require(ReplicatedStorage.Shared.VineConfig)
local Banners = require(script.Parent.Parent.Banners)
local Sounds = require(script.Parent.Parent.Parent.Sounds)

local C = VineConfig
local TAG = "SwingVine"
local player = Players.LocalPlayer

type Vine = {
	anchor: BasePart,
	id: string,
	length: number, -- Length + HANG
	rope: Model?,
	angle: number, -- the angle the rope was last drawn at
}

local vines: { [BasePart]: Vine } = {}
local byId: { [string]: Vine } = {}
local near: { Vine } = {}
local lastLetGo: { [BasePart]: number } = {}
local lastAnyLetGo = -math.huge
local hinted = false
-- After a Jump let-go: the flat release velocity, held in the air until `untilTime` (see `stepCarry`).
local carry: { velocity: Vector3, untilTime: number, lastJump: number }? = nil

-- The local swing, or nil.
local swing: { vine: Vine, theta: number, omega: number, stop: (Vector3?) -> () }? = nil
-- What a swinger can push off: anything solid but their own character.
local solid = RaycastParams.new()
solid.FilterType = Enum.RaycastFilterType.Exclude
solid.RespectCanCollide = true

local function localParts(): (BasePart?, Humanoid?)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if root and root:IsA("BasePart") and humanoid and humanoid.Health > 0 then
		return root, humanoid
	end
	return nil, nil
end

local function track(anchor: Instance)
	if not anchor:IsA("BasePart") or vines[anchor] then
		return
	end
	local id = anchor:GetAttribute("VineId")
	if type(id) ~= "string" then
		return
	end
	local model = anchor.Parent
	local rope = model and model:FindFirstChild("Rope")
	local vine: Vine = {
		anchor = anchor,
		id = id,
		length = C.clampLength(anchor:GetAttribute("Length")) + C.HANG,
		rope = if rope and rope:IsA("Model") then rope else nil,
		angle = 0,
	}
	vines[anchor] = vine
	byId[id] = vine
end

local function untrack(anchor: Instance)
	local vine = vines[anchor :: BasePart]
	if not vine then
		return
	end
	vines[anchor :: BasePart] = nil
	if byId[vine.id] == vine then
		byId[vine.id] = nil
	end
	lastLetGo[anchor :: BasePart] = nil
	local index = table.find(near, vine)
	if index then
		table.remove(near, index)
	end
end

-- Swing ----------------------------------------------------------------------------------------

local function startSwing(vine: Vine, root: BasePart, humanoid: Humanoid)
	local anchor = vine.anchor
	local look = anchor.CFrame.LookVector
	local velocity = root.AssemblyLinearVelocity
	local theta, omega = C.catchState(root.Position - anchor.Position, velocity, look, vine.length)
	local startPosition = root.Position
	local along = velocity:Dot(look)
	local flatLook = Vector3.new(look.X, 0, look.Z)
	local facing = if math.abs(along) > 1
		then flatLook * math.sign(along)
		else root.CFrame.LookVector * Vector3.new(1, 0, 1)
	if facing.Magnitude < 0.01 then
		facing = flatLook
	end
	facing = facing.Unit

	local connections: { RBXScriptConnection } = {}
	local ended = false
	local elapsed = 0
	local lastPlaced = startPosition
	local lastJumpRequest = os.clock()
	local state = { vine = vine, theta = theta, omega = omega, stop = function(_: Vector3?) end }

	local function stop(velocityOut: Vector3?)
		if ended then
			return
		end
		ended = true
		swing = nil
		lastLetGo[anchor] = os.clock()
		lastAnyLetGo = os.clock()
		for _, connection in connections do
			connection:Disconnect()
		end
		if root.Parent and humanoid.Parent then
			humanoid.PlatformStand = false
			root.AssemblyLinearVelocity = velocityOut or C.swingVelocity(state.theta, state.omega, vine.length, look)
		end
		Net.fireServer("Playground.Vine", nil)
	end
	state.stop = stop
	swing = state

	humanoid.PlatformStand = true
	solid.FilterDescendantsInstances = { humanoid.Parent :: Instance }
	Sounds.play("Whoosh", root)
	Net.fireServer("Playground.Vine", anchor)

	table.insert(
		connections,
		RunService.Heartbeat:Connect(function(dt)
			if not root.Parent or humanoid.Health <= 0 or not anchor:IsDescendantOf(game) then
				stop()
				return
			end
			if (root.Position - lastPlaced).Magnitude > C.TELEPORT_JUMP then
				stop(root.AssemblyLinearVelocity)
				return
			end
			dt = math.min(dt, 0.1)
			local m = humanoid.MoveDirection:Dot(look)
			local lastTheta, lastOmega = state.theta, state.omega
			state.theta, state.omega = C.step(lastTheta, lastOmega, dt, workspace.Gravity, vine.length, m)
			local target = anchor.Position + C.offset(state.theta, vine.length, look)
			elapsed += dt
			local position = if elapsed < C.CATCH_BLEND
				then startPosition:Lerp(target, elapsed / C.CATCH_BLEND)
				else target
			-- The swing places the root itself, so nothing solid stops it: a swinger who meets a wall, a trunk or the
			-- ground pushes off it and swings back instead of passing through.
			local move = position - lastPlaced
			if move.Magnitude > 0.01 and workspace:Spherecast(lastPlaced, C.BODY_RADIUS, move, solid) then
				state.theta, state.omega = lastTheta, -lastOmega * C.BOUNCE
				position = lastPlaced
			end
			lastPlaced = position
			root.CFrame = CFrame.lookAt(position, position + facing)
			root.AssemblyLinearVelocity = C.swingVelocity(state.theta, state.omega, vine.length, look)
		end)
	)
	table.insert(
		connections,
		UserInputService.JumpRequest:Connect(function()
			-- JumpRequest repeats while the key is held: only a fresh press lets go, so the held jump that caught the vine does not.
			local now = os.clock()
			local gap = now - lastJumpRequest
			lastJumpRequest = now
			if gap < MovementConfig.JUMP_DEBOUNCE then
				return
			end
			local release = C.releaseVelocity(state.theta, state.omega, vine.length, look)
			stop(release)
			carry = { velocity = release * Vector3.new(1, 0, 1), untilTime = now + C.CARRY_TIME, lastJump = now }
			Sounds.play("Whoosh", root)
		end)
	)
	table.insert(
		connections,
		humanoid.Died:Connect(function()
			stop()
		end)
	)
	table.insert(
		connections,
		player.CharacterRemoving:Connect(function()
			stop()
		end)
	)
	table.insert(
		connections,
		player:GetAttributeChangedSignal("Surfing"):Connect(function()
			if player:GetAttribute("Surfing") ~= nil then
				stop()
			end
		end)
	)
end

-- Carry ----------------------------------------------------------------------------------------

-- The Humanoid's air control pulls a jumper back to walking speed at once, so the flat part of the release velocity is
-- held until the player lands, swims or climbs, presses Jump afresh (Movement's double jump or glide takes over), a
-- faster push comes in (a dash), another vine is caught, or CARRY_TIME runs out.
local function stepCarry()
	local held = carry
	if not held then
		return
	end
	local root, humanoid = localParts()
	local state = humanoid and humanoid:GetState()
	if
		not root
		or not humanoid
		or swing ~= nil
		or os.clock() > held.untilTime
		or humanoid.FloorMaterial ~= Enum.Material.Air
		or state == Enum.HumanoidStateType.Swimming
		or state == Enum.HumanoidStateType.Climbing
	then
		carry = nil
		return
	end
	local v = root.AssemblyLinearVelocity
	if Vector3.new(v.X, 0, v.Z).Magnitude > held.velocity.Magnitude + 5 then
		carry = nil
		return
	end
	root.AssemblyLinearVelocity = Vector3.new(held.velocity.X, v.Y, held.velocity.Z)
end

local function onJumpRequest()
	local held = carry
	if not held then
		return
	end
	local now = os.clock()
	local gap = now - held.lastJump
	held.lastJump = now
	if gap >= MovementConfig.JUMP_DEBOUNCE then
		carry = nil
	end
end

-- Catch ----------------------------------------------------------------------------------------

local function canCatch(humanoid: Humanoid): boolean
	local state = humanoid:GetState()
	return (state == Enum.HumanoidStateType.Freefall or state == Enum.HumanoidStateType.Jumping)
		and not humanoid.PlatformStand
		and player:GetAttribute("Surfing") == nil
		and (humanoid.Parent :: Instance):GetAttribute("Ragdolled") == nil
		and swing == nil
end

local function refreshNear(root: BasePart)
	table.clear(near)
	for _, vine in vines do
		local distance = (vine.anchor.Position - root.Position).Magnitude
		if distance <= C.NEAR_RANGE + vine.length then
			table.insert(near, vine)
		end
		if not hinted and distance <= C.HINT_RANGE then
			hinted = true
			Banners.toast("Jump into a vine to swing", "Jump again to let go")
		end
	end
end

local function tryCatch()
	local root, humanoid = localParts()
	if not root or not humanoid or not canCatch(humanoid) then
		return
	end
	local now = os.clock()
	if now - lastAnyLetGo < C.ANY_COOLDOWN then
		return
	end
	for _, vine in near do
		local anchor = vine.anchor
		if now - (lastLetGo[anchor] or -math.huge) >= C.REGRAB_COOLDOWN then
			local offset = root.Position - anchor.Position
			if C.catchDistance(offset, vine.length) <= C.CATCH_RADIUS then
				startSwing(vine, root, humanoid)
				return
			end
		end
	end
end

-- Look -----------------------------------------------------------------------------------------

local function swingers(): { [Vine]: { angle: number, character: Model } }
	local out: { [Vine]: { angle: number, character: Model } } = {}
	for _, other in Players:GetPlayers() do
		local character = other.Character
		if not character then
			continue
		end
		if other == player then
			if swing then
				out[swing.vine] = { angle = swing.theta, character = character }
			end
			continue
		end
		local id = character:GetAttribute("OnVine")
		local vine = if type(id) == "string" then byId[id] else nil
		local root = character:FindFirstChild("HumanoidRootPart")
		if vine and root and root:IsA("BasePart") then
			local offset = root.Position - vine.anchor.Position
			if offset.Magnitude <= vine.length + C.OTHER_SLACK then
				out[vine] = { angle = C.angleOf(offset, vine.anchor.CFrame.LookVector), character = character }
			end
		end
	end
	return out
end

local function raiseArms(character: Model)
	local torso = character:FindFirstChild("Torso")
	if not torso then
		return
	end
	for _, name in { "Left Shoulder", "Right Shoulder" } do
		local motor = torso:FindFirstChild(name)
		if motor and motor:IsA("Motor6D") then
			motor.Transform = CFrame.Angles(-C.ARM_RAISE, 0, 0)
		end
	end
end

local armed: { Model } = {}

local function drawRopes()
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local eye = camera.CFrame.Position
	local active = swingers()
	local now = workspace:GetServerTimeNow()
	table.clear(armed)
	for _, vine in vines do
		local rope = vine.rope
		if not rope or not rope.Parent then
			rope = vine.anchor.Parent and vine.anchor.Parent:FindFirstChild("Rope") :: Model?
			vine.rope = rope
		end
		if not rope then
			continue
		end
		local distance = (vine.anchor.Position - eye).Magnitude
		local swinger = active[vine]
		local angle = vine.angle
		if swinger and distance <= C.DRAW_RANGE then
			angle = swinger.angle
			table.insert(armed, swinger.character)
		elseif distance <= C.SWAY_RANGE then
			angle = C.sway(vine.id, now)
		elseif angle ~= 0 then
			angle = 0
		else
			continue
		end
		vine.angle = angle
		rope:PivotTo(vine.anchor.CFrame * CFrame.Angles(angle, 0, 0))
	end
end

local Vine = {}

function Vine.start()
	for _, anchor in CollectionService:GetTagged(TAG) do
		track(anchor)
	end
	CollectionService:GetInstanceAddedSignal(TAG):Connect(track)
	CollectionService:GetInstanceRemovedSignal(TAG):Connect(untrack)

	task.spawn(function()
		while true do
			local root = localParts()
			if root then
				refreshNear(root)
			end
			task.wait(C.NEAR_REFRESH)
		end
	end)
	RunService.Heartbeat:Connect(tryCatch)
	RunService.Heartbeat:Connect(stepCarry)
	UserInputService.JumpRequest:Connect(onJumpRequest)
	RunService.PreRender:Connect(drawRopes)
	-- After the Animator has posed the rig, so the arm pose wins.
	RunService.PreSimulation:Connect(function()
		for _, character in armed do
			raiseArms(character)
		end
	end)
end

return Vine
