--!strict
-- The rune stag, client half: K (L3, or the Stag button on touch) calls it or sends it away, the prompt on it gets on.
-- The server says who rides (Player attribute "Riding"); this half then moves the rider's own character the way surfing
-- does: PlatformStand, with a LinearVelocity and an AlignOrientation on the root. Numbers: Shared.MountConfig.
-- Stag.luau draws every player's stag, Fx.luau the rider's camera and wind, Hud.luau the keys. Contract:
-- docs/MVP-SPEC.md "Mount".
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local MountConfig = require(ReplicatedStorage.Shared.MountConfig)
local Net = require(ReplicatedStorage.Shared.Net)
local SurfConfig = require(ReplicatedStorage.Shared.SurfConfig)
local Banners = require(script.Parent.Banners)
local Dialogue = require(script.Parent.Dialogue)
local Fx = require(script.Fx)
local Hud = require(script.Hud)
local Sounds = require(script.Parent.Parent.Sounds)
local Stag = require(script.Stag)
local TaggedSet = require(script.Parent.Parent.TaggedSet)
local Theme = require(script.Parent.Parent.Theme)

local TAG = "Mount"
local CALL_SLOT = 6 -- in the touch row, left of Surf
local PRIORITY = 1500 -- over the skill bar, the menu and Movement, under the open Bag (2000)
local SPRING = 12 -- per second, pulls the root toward the ride height
local MAX_VERTICAL = 90 -- studs a second the spring may ask for
local FORCE_G = 6 -- the stag's push in body weights, as the surfboard's
local LEAN, MAX_LEAN = 0.05, 0.15 -- radians of roll per radian a second of turning, and the most
local EXIT_SPEED = 20 -- forward speed kept when the ride ends
local HOP_ASIDE, HOP_UP, HOP_TIME = 16, 20, 0.3 -- studs a second and seconds, getting off beside the stag
local WADE = 3.5 -- studs of water over the hooves that end the ride
local NOSE = 3.5 -- studs from the rider to the stag's nose
local STEP = 2.2 -- studs over the hooves: a wall is felt for from here, lower things are stepped on
local BRAKE = 0.1 -- seconds ahead a wall is felt for
local STAIR = MountConfig.STEEP / math.sqrt(1 - MountConfig.STEEP ^ 2) -- studs the steepest climbable stair goes back per stud up
local ANSWER_IN = 1.5 -- seconds a called stag has to appear before the player hears that it found no room
local SETTLE = 0.5 -- seconds after getting on before the touch button gets off: it stands where "Ride" was
local CHARACTERS_EVERY = 0.5 -- seconds between looks at which characters the rays must miss

local player = Players.LocalPlayer
local Mount = {}

type Ride = {
	hum: Humanoid,
	root: BasePart,
	attach: Attachment,
	lv: LinearVelocity,
	ao: AlignOrientation,
	heading: Vector3,
	speed: number,
	vy: number,
	onGround: boolean,
	hopping: boolean,
	lastPos: Vector3,
	charactersAt: number,
	conns: { RBXScriptConnection },
}

local ride: Ride? = nil
local galloping, lookingBack = false, false -- the keys now held
local waitingAt: CFrame? = nil -- where the player's own stag last waited: the seat, facing its way
local ownStag: BasePart? = nil -- the last anchor of the player's own stag; gone from the world when it left
local nextCall = 0 -- os.clock before which a call is not sent
local rideKeys: InputContext
local padOff: InputAction -- B also closes books and talks, so it only gets off when none is open
local hiddenGuis: { ScreenGui } = {} -- the Dash and Surf touch buttons, put away while riding
local mountedAt = 0 -- os.clock

local solid = RaycastParams.new()
solid.RespectCanCollide = true
solid.IgnoreWater = true
local water = RaycastParams.new()
water.FilterType = Enum.RaycastFilterType.Include
water.FilterDescendantsInstances = { workspace.Terrain }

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
	galloping, lookingBack = false, false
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

-- Gets off to the stag's left, or to its right when only that side is free.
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
	-- A humanoid with no key held stops itself in the air at once, which would leave the rider inside the stag.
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

-- The wall ahead, or nil. Each height looks twice, a stud apart: a stair's upper look goes deeper, a wall's does not.
local function wallAhead(pos: Vector3, look: Vector3, reach: number): RaycastResult?
	for _, up in { STEP - MountConfig.SEAT_HEIGHT, 0 } do
		local low = workspace:Raycast(pos + Vector3.new(0, up, 0), look * reach, solid)
		if low and low.Normal.Y < MountConfig.STEEP then
			local high = workspace:Raycast(pos + Vector3.new(0, up + 1, 0), look * reach, solid)
			if high and high.Normal.Y < MountConfig.STEEP and high.Distance - low.Distance < STAIR then
				return low
			end
		end
	end
	return nil
end

-- True when more than WADE studs of water stand over the hooves.
local function tooDeep(pos: Vector3): boolean
	local above = Vector3.new(0, 4, 0)
	local hit = workspace:Raycast(pos + above, -above - Vector3.new(0, MountConfig.SEAT_HEIGHT, 0), water)
	return hit ~= nil
		and hit.Material == Enum.Material.Water
		and hit.Position.Y - (pos.Y - MountConfig.SEAT_HEIGHT) > WADE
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
	if tooDeep(pos) then
		Banners.toast("Too deep for the stag", nil, Theme.MUTED)
		return endRide()
	end
	if os.clock() >= r.charactersAt then
		r.charactersAt = os.clock() + CHARACTERS_EVERY
		missCharacters()
	end
	local stopped = busy()
	padOff.Enabled = not stopped and player:GetAttribute("Reading") == nil

	-- the ground: the seat is SEAT_HEIGHT along its normal, so the hooves stay on a slope the stag leans with
	local hit = workspace:Raycast(pos, Vector3.new(0, -(MountConfig.SEAT_HEIGHT / MountConfig.STEEP + 2), 0), solid)
	local normal = if hit then hit.Normal else Vector3.yAxis
	local target = if hit then hit.Position.Y + MountConfig.SEAT_HEIGHT / math.max(normal.Y, MountConfig.STEEP) else 0
	local gap = if hit then pos.Y - target else math.huge
	if r.hopping and r.vy < 0 and gap <= 0.5 then
		r.hopping = false
	end
	r.onGround = gap <= 1.5 and not r.hopping

	-- where to: looking back, the stag holds its line
	local was = r.heading
	local move = hum.MoveDirection
	local wish = if stopped or move.Magnitude < 0.1 then Vector3.zero elseif lookingBack then was else flat(move)
	if r.onGround then
		-- a Shift already held while getting on sends no press
		local fast = galloping or UserInputService:IsKeyDown(Enum.KeyCode.LeftShift)
		local wanted = if wish == Vector3.zero then 0 else MountConfig.topSpeed(fast)
		r.speed = MountConfig.nextSpeed(r.speed, wanted, dt)
	end
	r.heading = SurfConfig.steer(was, wish, MountConfig.maxTurn(r.speed, dt))

	local wall = wallAhead(pos, r.heading, NOSE + r.speed * BRAKE)
	if wall then
		if -wall.Normal:Dot(r.heading) > 0.7 then -- head-on: pull up with the nose just short of it
			r.speed = math.min(r.speed, math.max(0, wall.Distance - NOSE) / BRAKE)
		else -- along it
			local slide = flat(r.heading - wall.Normal * r.heading:Dot(wall.Normal))
			r.heading = if slide == Vector3.zero then r.heading else slide
		end
	end

	local climb: number
	if r.onGround then
		local rise = -(normal.X * r.heading.X + normal.Z * r.heading.Z) / math.max(normal.Y, MountConfig.STEEP)
		r.vy = math.clamp((target - pos.Y) * SPRING + rise * r.speed, -MAX_VERTICAL, MAX_VERTICAL)
		climb = r.vy
	else
		r.vy -= workspace.Gravity * dt
		climb = r.vy + workspace.Gravity * dt / 2 -- the step's mean, so a slow phone jumps as high
	end

	local turn = math.atan2(was.X * r.heading.Z - was.Z * r.heading.X, was:Dot(r.heading)) / dt
	local up = if r.onGround then normal else Vector3.yAxis
	local along = r.heading - up * r.heading:Dot(up)
	r.ao.CFrame = CFrame.lookAlong(Vector3.zero, if along.Magnitude > 0.01 then along.Unit else r.heading, up)
		* CFrame.Angles(0, 0, -math.clamp(turn * LEAN, -MAX_LEAN, MAX_LEAN))
	r.lv.VectorVelocity = r.heading * r.speed + Vector3.new(0, climb, 0)
	Fx.setSpeed(r.speed)
end

local function jump()
	local r = ride
	if r and r.onGround and not busy() then
		r.onGround, r.hopping = false, true
		r.vy = MountConfig.JUMP_SPEED
		Sounds.play("Whoosh", r.root, 0.3)
	end
end

local function gallop(on: boolean)
	galloping = on and ride ~= nil
end

local function lookBack(on: boolean)
	lookingBack = on and ride ~= nil
	Fx.lookBack(lookingBack)
end

local function startRide()
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if ride then
		return
	end
	if not hum or hum.Health <= 0 or not root or not root:IsA("BasePart") or busy() then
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
		hum = hum,
		root = root,
		attach = attach,
		lv = lv,
		ao = ao,
		heading = heading,
		speed = 0,
		vy = 0,
		onGround = true,
		hopping = false,
		lastPos = root.Position,
		charactersAt = 0,
		conns = {
			UserInputService.JumpRequest:Connect(jump),
			RunService.Heartbeat:Connect(step),
		},
	}
	rideKeys.Enabled = true
	for _, name in { "MovementButton", "SurfButton" } do -- a dash or a surfboard would fight the stag
		local gui = (player :: any).PlayerGui:FindFirstChild(name)
		if gui and gui:IsA("ScreenGui") and gui.Enabled then
			gui.Enabled = false
			table.insert(hiddenGuis, gui)
		end
	end
	mountedAt = os.clock()
	Hud.show({
		gallop = gallop,
		lookBack = lookBack,
		getOff = function()
			if os.clock() - mountedAt >= SETTLE then
				getOff()
			end
		end,
	})
	Fx.begin()
	Sounds.play("Whoosh", root)
end

local function stagNear(): boolean
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	return root ~= nil
		and root:IsA("BasePart")
		and ownStag ~= nil
		and ownStag.Parent ~= nil
		and (root.Position - ownStag.Position).Magnitude <= MountConfig.SERVER_RANGE
end

local function call()
	if ride or busy() or player:GetAttribute("IntroDone") ~= true or os.clock() < nextCall then
		return
	end
	nextCall = os.clock() + MountConfig.CALL_COOLDOWN + 0.2 -- a little over the server's, so no call is lost to lag
	if player:GetAttribute("MountUnlocked") == true then
		local calling, before = not stagNear(), ownStag
		Net.fireServer("Mount.Call")
		task.delay(ANSWER_IN, function()
			if calling and not ride and ownStag == before then
				Banners.toast("The stag finds no footing here", nil, Theme.MUTED)
			end
		end)
	else
		Banners.toast("No stag answers you yet", nil, Theme.MUTED)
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
	bind(callKeys, "Call", { Enum.KeyCode.K, Enum.KeyCode.ButtonL3 }, onPress(call))
	callKeys.Parent = ReplicatedStorage

	rideKeys = Instance.new("InputContext")
	rideKeys.Name = "MountRide"
	rideKeys.Priority = PRIORITY
	rideKeys.Sink = true
	rideKeys.Enabled = false
	bind(rideKeys, "GetOff", { Enum.KeyCode.R }, onPress(getOff))
	padOff = bind(rideKeys, "GetOffPad", { Enum.KeyCode.ButtonB }, onPress(getOff))
	bind(rideKeys, "Gallop", { Enum.KeyCode.LeftShift, Enum.KeyCode.ButtonL3 }, gallop)
	bind(rideKeys, "LookBack", { Enum.KeyCode.Tab, Enum.KeyCode.ButtonR3 }, lookBack)
	bind(rideKeys, "NoSurf", { Enum.KeyCode.V, Enum.KeyCode.ButtonX }, function() end) -- only kept from Surf
	rideKeys.Parent = ReplicatedStorage
end

-- Touch has no K: a "Stag" button in the touch row, once the stag is earned and while on foot. While the stag waits it
-- reads "Ride" and gets on, as the minimap can cover the prompt on a phone. Returns what brings the button up to date.
local function makeCallButton(): () -> ()
	local screen = Theme.screen("MountButton", 4)
	local button = Theme.button(screen, "Stag", Theme.TEXT_SMALL)
	button.AnchorPoint = Vector2.new(1, 1)
	button.Size = UDim2.fromOffset(56, 56)
	Theme.brown(button)
	button.Activated:Connect(function()
		if not stagNear() then
			call()
		elseif not ride and not busy() then
			Net.fireServer("Mount.Ride", true)
		end
	end)
	local function place()
		button.Text = if ownStag and ownStag.Parent then "Ride" else "Stag"
		button.Position = Theme.touchRowPosition(CALL_SLOT)
		button.Visible = UserInputService.PreferredInput == Enum.PreferredInput.Touch
			and player:GetAttribute("MountUnlocked") == true
			and player:GetAttribute("Riding") ~= true
	end
	place()
	player:GetAttributeChangedSignal("MountUnlocked"):Connect(place)
	player:GetAttributeChangedSignal("Riding"):Connect(place)
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(place)
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(place)
	return place
end

local function waiting(part: BasePart)
	Stag.add(part)
	if part:GetAttribute("Owner") == player.UserId then
		waitingAt, ownStag = part.CFrame, part
		Sounds.play("Whoosh", part)
		return
	end
	local prompt = part:WaitForChild("ProximityPrompt", 10)
	if prompt and prompt:IsA("ProximityPrompt") then
		prompt.Enabled = false
	end
end

function Mount.start()
	makeInput()
	local updateButton = makeCallButton()
	Stag.start()
	TaggedSet.watch(TAG, function(part)
		task.spawn(waiting, part)
		updateButton()
	end, function(part)
		Stag.remove(part)
		task.defer(updateButton) -- once it has left the world
	end)

	local function sync()
		if player:GetAttribute("Riding") == true then
			startRide()
			return
		end
		-- The server ended it. After a blow or a knock-down the stag waits right here, so the rider still hops clear.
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
