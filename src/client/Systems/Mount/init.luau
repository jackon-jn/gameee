--!strict
-- Mounts, client half: Y (or the mount's button on touch) calls the player's mount or sends it away, the prompt on it
-- gets on. The server says who rides (Player attribute "Riding") and what (MountId, MountSkin); this half then moves the
-- rider's own character the way surfing does: PlatformStand, with a LinearVelocity and an AlignOrientation on the root,
-- steered by the file of the mount's kind (Land.luau, Water.luau). Numbers: Shared.MountConfig. Look.luau draws every player's
-- mount, Fx.luau the rider's camera and wind, Hud.luau the keys, Stable.luau the stable's counter. Contract: docs/MVP-SPEC.md "Mount".
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local MountConfig = require(ReplicatedStorage.Shared.MountConfig)
local Stable = require(script.Stable)
local Net = require(ReplicatedStorage.Shared.Net)
local SurfConfig = require(ReplicatedStorage.Shared.SurfConfig)
local Banners = require(script.Parent.Banners)
local Dialogue = require(script.Parent.Dialogue)
local Fx = require(script.Fx)
local Hud = require(script.Hud)
local Land = require(script.Land)
local Look = require(script.Look)
local Sounds = require(script.Parent.Parent.Sounds)
local TaggedSet = require(script.Parent.Parent.TaggedSet)
local Theme = require(script.Parent.Parent.Theme)
local Water = require(script.Water)
local depthAt = require(ReplicatedStorage.Shared.WaterDepth)
local jumpAction = require(script.Parent.Parent.JumpAction)

local MOVERS = { Land = Land, Water = Water } -- by the row's `kind`
local TAG = "Mount"
local CALL_SLOT = 6 -- in the touch row, left of Surf
local PRIORITY = 1500 -- over the skill bar, the menu and Movement, under the open Bag (2000)
local FORCE_G = 6 -- the mount's push in body weights, as the surfboard's
local EXIT_SPEED = 20 -- forward speed kept when the ride ends
local HOP_ASIDE, HOP_UP, HOP_TIME = 16, 20, 0.3 -- studs a second and seconds, getting off beside the mount
local ANSWER_IN = 1.5 -- seconds a called mount has to appear before the player hears that it found no room
local SETTLE = 0.5 -- seconds after getting on before the touch button gets off: it stands where "Ride" was
local CHARACTERS_EVERY = 0.5 -- seconds between looks at which characters the rays must miss

local player = Players.LocalPlayer
local Mount = {}

local ride: Land.Ride? = nil
local galloping, lookingBack, diving = false, false, false -- the keys now held
local rising: InputAction? = nil -- the jump button: held down under water, it goes up
local held: Land.Held = { gallop = false, lookBack = false, dive = false, rise = false, stopped = false } -- what the mover hears of them
local waitingAt: CFrame? = nil -- where the player's own mount last waited: the seat, facing its way
local ownMount: BasePart? = nil -- the last anchor of the player's own mount; gone from the world when it left
local nextCall = 0 -- os.clock before which a call is not sent
local rideKeys: InputContext
local padOff: InputAction -- B also closes books and talks, so it only gets off when none is open
local hiddenGuis: { ScreenGui } = {} -- the Dash and Surf touch buttons, put away while riding
local mountedAt = 0 -- os.clock

local solid = RaycastParams.new()
solid.RespectCanCollide = true
solid.IgnoreWater = true

local function swimming(): boolean
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	return hum ~= nil and hum:GetState() == Enum.HumanoidStateType.Swimming
end

-- The row of the mount a call brings here, or nil: for a swimmer the sea mount, else the chosen land mount.
local function calledRow(): MountConfig.Mount?
	return MountConfig.MOUNTS[player:GetAttribute(if swimming() then "SeaMount" else "MountId") :: any]
end

local function missCharacters()
	local chars: { Instance } = {}
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(chars, p.Character)
		end
	end
	solid.FilterDescendantsInstances = chars
end

local function flat(v: Vector3): Vector3
	local f = Vector3.new(v.X, 0, v.Z)
	return if f.Magnitude > 0.01 then f.Unit else Vector3.zero
end

-- The Bag, a talk or a scene has the player's attention or the camera.
local function busy(): boolean
	return player:GetAttribute("BagOpen") == true
		or Dialogue.isOpen()
		or workspace.CurrentCamera.CameraType == Enum.CameraType.Scriptable
end

-- Tells the server that nobody rides here, and again while it still says so: a message can be refused for its rate.
local function tellOff()
	while not ride and player:GetAttribute("Riding") == true do
		Net.fireServer("Mount.Ride", false)
		task.wait(1)
	end
end

-- Ends the ride on this client and tells the server unless it said so first. `exit`: the velocity to leave with.
local function endRide(exit: Vector3?)
	local r = ride
	if not r then
		return
	end
	ride = nil
	for _, c in r.conns do
		c:Disconnect()
	end
	r.lv:Destroy()
	r.ao:Destroy()
	r.attach:Destroy()
	rideKeys.Enabled = false
	galloping, lookingBack, diving = false, false, false
	Hud.hide()
	Fx.finish()
	for _, gui in hiddenGuis do
		gui.Enabled = true
	end
	table.clear(hiddenGuis)
	if r.hum.Parent then
		r.hum.PlatformStand = false
	end
	if r.root.Parent then
		r.root.AssemblyLinearVelocity = exit
			or r.heading * math.min(r.speed, EXIT_SPEED) + Vector3.new(0, math.min(r.vy, 0), 0)
		r.root.AssemblyAngularVelocity = Vector3.zero
	end
	task.spawn(tellOff)
end

-- Gets off to the mount's left, or to its right when only that side is free.
local function getOff()
	local r = ride
	if not r then
		return
	end
	local root = r.root
	local aside = r.heading:Cross(Vector3.yAxis) * -HOP_ASIDE
	local reach = HOP_TIME + 2 / HOP_ASIDE -- the hop and half a rider
	if
		workspace:Raycast(root.Position, aside * reach, solid)
		and not workspace:Raycast(root.Position, -aside * reach, solid)
	then
		aside = -aside
	end
	endRide(aside + Vector3.new(0, HOP_UP, 0))
	-- A humanoid with no key held stops itself in the air at once, which would leave the rider inside the mount.
	local over = os.clock() + HOP_TIME
	local push: RBXScriptConnection
	push = RunService.PreSimulation:Connect(function()
		if os.clock() >= over or ride or root.Anchored or not root:IsDescendantOf(workspace) then
			push:Disconnect()
			return
		end
		root.AssemblyLinearVelocity = Vector3.new(aside.X, root.AssemblyLinearVelocity.Y, aside.Z)
	end)
end

local function step(dt: number)
	local r = ride
	if not r then
		return
	end
	local hum, root = r.hum, r.root
	local pos = root.Position
	if
		hum.Health <= 0
		or not root:IsDescendantOf(workspace)
		or hum.Sit
		or not hum.PlatformStand -- another ride (a zipline) ended and stood the player up
		or player:GetAttribute("IntroDone") ~= true
		or (pos - r.lastPos).Magnitude > SurfConfig.TELEPORT_JUMP
	then
		return endRide(Vector3.zero)
	end
	r.lastPos = pos
	if os.clock() >= r.charactersAt then
		r.charactersAt = os.clock() + CHARACTERS_EVERY
		missCharacters()
	end
	held.stopped = busy()
	held.lookBack = lookingBack
	-- a Shift already held while getting on sends no press
	held.gallop = galloping or UserInputService:IsKeyDown(Enum.KeyCode.LeftShift)
	held.dive = diving
	held.rise = rising ~= nil and rising:GetState() == true
	padOff.Enabled = not held.stopped and player:GetAttribute("Reading") == nil
	local over = MOVERS[r.row.kind].step(r, held, dt)
	if over then
		Banners.toast(over, nil, Theme.MUTED)
		return endRide()
	end
	Fx.setSpeed(r.speed)
end

local function jump()
	local r = ride
	if r and not busy() then
		MOVERS[r.row.kind].jump(r)
	end
end

local function rear()
	local r = ride
	if r and not busy() and MOVERS[r.row.kind].rear(r) then
		Look.rear(player)
		Net.fireServer("Mount.Rear")
	end
end

local function gallop(on: boolean)
	galloping = on and ride ~= nil
end

local function lookBack(on: boolean)
	lookingBack = on and ride ~= nil
	Fx.lookBack(lookingBack)
end

local function dive(on: boolean)
	diving = on and ride ~= nil
end

local function startRide()
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if ride then
		return
	end
	local row = MountConfig.MOUNTS[player:GetAttribute("MountId") :: any]
	if not row or not hum or hum.Health <= 0 or not root or not root:IsA("BasePart") or busy() then
		task.spawn(tellOff)
		return
	end
	local seat = waitingAt or root.CFrame
	local heading = flat(seat.LookVector)
	heading = if heading == Vector3.zero then Vector3.zAxis else heading
	hum.PlatformStand = true
	root.CFrame = CFrame.lookAlong(seat.Position, heading)
	root.AssemblyLinearVelocity = Vector3.zero

	local attach = Instance.new("Attachment")
	attach.Name = "MountAttachment"
	attach.Parent = root
	local lv = Instance.new("LinearVelocity")
	lv.Attachment0 = attach
	lv.RelativeTo = Enum.ActuatorRelativeTo.World
	lv.VelocityConstraintMode = Enum.VelocityConstraintMode.Vector
	lv.MaxForce = root.AssemblyMass * workspace.Gravity * FORCE_G
	lv.VectorVelocity = Vector3.zero
	lv.Parent = root
	local ao = Instance.new("AlignOrientation")
	ao.Mode = Enum.OrientationAlignmentMode.OneAttachment
	ao.Attachment0 = attach
	ao.RigidityEnabled = false
	ao.MaxTorque = 1e8
	ao.Responsiveness = 40
	ao.CFrame = CFrame.lookAlong(Vector3.zero, heading)
	ao.Parent = root

	ride = {
		row = row,
		hum = hum,
		root = root,
		attach = attach,
		lv = lv,
		ao = ao,
		solid = solid,
		heading = heading,
		speed = 0,
		vy = 0,
		onGround = true,
		hopping = false,
		diving = depthAt(seat.Position) ~= nil,
		rearing = 0,
		lastPos = root.Position,
		charactersAt = 0,
		conns = {
			UserInputService.JumpRequest:Connect(jump),
			RunService.Heartbeat:Connect(step),
		},
	}
	rideKeys.Enabled = true
	for _, name in { "MovementButton", "SurfButton" } do -- a dash or a surfboard would fight the mount
		local gui = (player :: any).PlayerGui:FindFirstChild(name)
		if gui and gui:IsA("ScreenGui") and gui.Enabled then
			gui.Enabled = false
			table.insert(hiddenGuis, gui)
		end
	end
	mountedAt = os.clock()
	Hud.show(row.kind, {
		gallop = gallop,
		lookBack = lookBack,
		rear = rear,
		dive = dive,
		getOff = function()
			if os.clock() - mountedAt >= SETTLE then
				getOff()
			end
		end,
	})
	Fx.begin(row, root)
	Sounds.play(row.sounds.call, root)
end

-- The player's mount that stands waiting, or nil. A swimmer cannot get on a land mount, so one on the pier is no answer.
local function waitingMount(): BasePart?
	if not ownMount or not ownMount.Parent then
		return nil
	end
	local row = MountConfig.MOUNTS[ownMount:GetAttribute("MountId") :: any]
	return if swimming() and not (row and row.kind == "Water") then nil else ownMount
end

local function mountNear(): boolean
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local mount = waitingMount()
	return root ~= nil
		and root:IsA("BasePart")
		and mount ~= nil
		and (root.Position - mount.Position).Magnitude <= MountConfig.SERVER_RANGE
end

local function call()
	if ride or busy() or player:GetAttribute("IntroDone") ~= true or os.clock() < nextCall then
		return
	end
	nextCall = os.clock() + MountConfig.CALL_COOLDOWN + 0.2 -- a little over the server's, so no call is lost to lag
	local row = calledRow()
	if row then
		local calling, before = not mountNear(), ownMount
		Net.fireServer("Mount.Call")
		task.delay(ANSWER_IN, function()
			if calling and not ride and ownMount == before then
				Banners.toast(`The {row.short:lower()} cannot come here right now`, nil, Theme.MUTED)
			end
		end)
	else
		Banners.toast(`No {if swimming() then "sea mount" else "mount"} answers you yet`, nil, Theme.MUTED)
	end
end

local function bind(
	context: InputContext,
	name: string,
	codes: { Enum.KeyCode },
	changed: (on: boolean) -> ()
): InputAction
	local action = Instance.new("InputAction")
	action.Name = name
	action.Type = Enum.InputActionType.Bool
	action.Parent = context
	for _, code in codes do
		local binding = Instance.new("InputBinding")
		binding.KeyCode = code
		binding.Parent = action
	end
	action.Pressed:Connect(function()
		if UserInputService:GetFocusedTextBox() == nil then
			changed(true)
		end
	end)
	action.Released:Connect(function()
		changed(false)
	end)
	return action
end

local function onPress(run: () -> ()): (on: boolean) -> ()
	return function(on)
		if on then
			run()
		end
	end
end

local function makeInput()
	local callKeys = Instance.new("InputContext")
	callKeys.Name = "MountCall"
	bind(callKeys, "Call", { Enum.KeyCode.Y }, onPress(call))
	callKeys.Parent = ReplicatedStorage

	rideKeys = Instance.new("InputContext")
	rideKeys.Name = "MountRide"
	rideKeys.Priority = PRIORITY
	rideKeys.Sink = true
	rideKeys.Enabled = false
	bind(rideKeys, "GetOff", { Enum.KeyCode.Q, Enum.KeyCode.Y }, onPress(getOff))
	padOff = bind(rideKeys, "GetOffPad", { Enum.KeyCode.ButtonB }, onPress(getOff))
	bind(rideKeys, "Gallop", { Enum.KeyCode.LeftShift, Enum.KeyCode.ButtonL3 }, gallop)
	local back = bind(rideKeys, "LookBack", { Enum.KeyCode.R, Enum.KeyCode.ButtonR3 }, lookBack)
	local backKey = back:FindFirstChildOfClass("InputBinding") :: InputBinding
	player:GetAttributeChangedSignal("KeysTaken"):Connect(function() -- R turns a piece while building on an island
		backKey.KeyCode = if player:GetAttribute("KeysTaken") then Enum.KeyCode.None else Enum.KeyCode.R
	end)
	bind(rideKeys, "Rear", { Enum.KeyCode.E, Enum.KeyCode.ButtonY }, onPress(rear))
	bind(rideKeys, "Dive", { Enum.KeyCode.C, Enum.KeyCode.ButtonX }, dive) -- on land only kept from crouching and Surf
	bind(rideKeys, "NoSurf", { Enum.KeyCode.V }, function() end) -- only kept from Surf
	rideKeys.Parent = ReplicatedStorage
end

-- Touch has no Y: a button with the mount's name in the touch row, once one is earned and while on foot. While it waits
-- the button reads "Ride" and gets on, as the minimap can cover the prompt on a phone. Returns what brings the button up to date.
local function makeCallButton(): () -> ()
	local screen = Theme.screen("MountButton", 4)
	local button = Theme.button(screen, "Ride", Theme.TEXT_SMALL)
	button.AnchorPoint = Vector2.new(1, 1)
	button.Size = UDim2.fromOffset(56, 56)
	Theme.brown(button)
	button.Activated:Connect(function()
		if not mountNear() then
			call()
		elseif not ride and not busy() then
			Net.fireServer("Mount.Ride", true)
		end
	end)
	local function place()
		local row = calledRow()
		button.Text = if not row or waitingMount() then "Ride" else row.short
		button.Position = Theme.touchRowPosition(CALL_SLOT)
		button.Visible = UserInputService.PreferredInput == Enum.PreferredInput.Touch
			and row ~= nil
			and player:GetAttribute("Riding") ~= true
	end
	place()
	player:GetAttributeChangedSignal("MountId"):Connect(place)
	player:GetAttributeChangedSignal("SeaMount"):Connect(place)
	player:GetAttributeChangedSignal("Riding"):Connect(place)
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(place)
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(place)
	local function watchWater(char: Model)
		local hum = char:WaitForChild("Humanoid", 10)
		if hum and hum:IsA("Humanoid") then
			hum.StateChanged:Connect(place) -- in and out of the water
		end
	end
	player.CharacterAdded:Connect(watchWater)
	if player.Character then
		task.spawn(watchWater, player.Character)
	end
	return place
end

local function waiting(part: BasePart)
	task.spawn(Look.add, part)
	if part:GetAttribute("Owner") == player.UserId then
		waitingAt, ownMount = part.CFrame, part
		local row = MountConfig.MOUNTS[part:GetAttribute("MountId") :: any]
		if row then
			Sounds.play(row.sounds.call, part)
		end
		return
	end
	local prompt = part:WaitForChild("ProximityPrompt", 10)
	if prompt and prompt:IsA("ProximityPrompt") then
		prompt.Enabled = false
	end
end

function Mount.start()
	task.spawn(function()
		rising = jumpAction()
	end)
	makeInput()
	local updateButton = makeCallButton()
	Look.start()
	Stable.start()
	TaggedSet.watch(TAG, function(part)
		task.spawn(waiting, part)
		updateButton()
	end, function(part)
		Look.remove(part)
		task.defer(updateButton) -- once it has left the world
	end)

	local function sync()
		if player:GetAttribute("Riding") == true then
			startRide()
			return
		end
		-- The server ended it. After a blow or a knock-down the mount waits right here, so the rider still hops clear.
		local r = ride
		if
			r
			and r.hum.Health > 0
			and player:GetAttribute("Surfing") == nil
			and (r.root.Position - r.lastPos).Magnitude <= SurfConfig.TELEPORT_JUMP
		then
			getOff()
		else
			endRide()
		end
	end
	player:GetAttributeChangedSignal("Riding"):Connect(sync)
	sync()
end

return Mount
