--!strict
-- Surfing, client half: V / ButtonX / the touch button toggles a page board on the sea, or the sword on land outside the
-- hub. While riding the humanoid is PlatformStanding and a LinearVelocity plus an AlignOrientation on the root steer it
-- (speed and turning from Shared.SurfConfig). Sea: shallow water ahead ends the ride, a rock stops it. Sword: the slope
-- gives the speed, the board follows the ground, a wall hit at speed crashes (Surf.Crash: damage and ragdoll on the
-- server). Contract: docs/MVP-SPEC.md "Surfing" and "Sword surfing".
-- Board.luau draws the boards of every surfer, Fx.luau the local field of view, wind specks, loops and the crash burst.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Net = require(ReplicatedStorage.Shared.Net)
local SurfConfig = require(ReplicatedStorage.Shared.SurfConfig)
local WorldLayout = require(ReplicatedStorage.Shared.WorldLayout)
local MountConfig = require(ReplicatedStorage.Shared.MountConfig)
local SeaLayout = require(ReplicatedStorage.Shared.SeaLayout)
local Sounds = require(script.Parent.Parent.Sounds)
local Banners = require(script.Parent.Banners)
local Feel = require(script.Parent.Parent.Feel)
local Theme = require(script.Parent.Parent.Theme)
local Board = require(script.Board)
local Fx = require(script.Fx)

local TOUCH_SLOT = 5
local DEEP = 300 -- a floor probe that finds nothing within this many studs means deep water
local WATER_SLACK = 3 -- the sea surface must be this close to SEA_Y
local SPRING = 12 -- per second, pulls the root toward the ride height
local MAX_VERTICAL = 30
local BOB = 0.12
local LEAN = 0.15 -- radians of roll per radian per second of turning
local MAX_LEAN = 0.4
local STEEP = 0.5 -- a hit whose normal is flatter than this (Y) is a wall
local EXIT_SPEED = 20 -- forward speed kept when the ride ends
local BUTTON_TICK = 0.2
local NOTE_COOLDOWN = 3 -- seconds between "too shallow" / "can't surf here" notes
local EDGE_NEAR = 60 -- a wall this close to the sea's outer edge is the world's edge
local FORCE_G = 6 -- the board's push, in body weights: enough to ride and hop, too little to fling another player

local player = Players.LocalPlayer
local Surf = {}

type Ride = {
	mode: string, -- "Page" or "Sword"
	still: number, -- sword: seconds spent below STOP_SPEED
	hum: Humanoid,
	root: BasePart,
	attach: Attachment,
	lv: LinearVelocity,
	ao: AlignOrientation,
	track: AnimationTrack?,
	stand: number, -- root height over the ground on the board
	offset: number, -- the same while riding: higher over grass
	heading: Vector3,
	speed: number,
	vy: number,
	hopping: boolean,
	lastPos: Vector3,
	conns: { RBXScriptConnection },
}

local ride: Ride? = nil
local button: TextButton? = nil
local hinted = false -- the "press V" toast has shown this session
local swordHinted = false -- the same, for the sword on a slope
local lastNote = -math.huge
local readyAt = 0 -- os.clock before which no ride starts (a crash's ragdoll and cooldown)
local SWORD_HINT_SLOPE = 0.2 -- flat part of the ground normal (about 12 degrees) that counts as a slope for the hint
local atEdge = false -- a swimmer was told about the world-edge wall and has not yet gone 200 studs back

local function keyName(): string
	local input = UserInputService.PreferredInput
	if input == Enum.PreferredInput.Touch then
		return "the Surf button"
	elseif input == Enum.PreferredInput.Gamepad then
		return "X"
	end
	return "V"
end

local function note(text: string)
	if os.clock() - lastNote >= NOTE_COOLDOWN then
		lastNote = os.clock()
		Banners.toast(text, nil, Theme.MUTED)
	end
end

-- within EDGE_NEAR (plus margin) of the world-edge wall: past HALF north, west and east, at SeaLayout.SOUTH south
local function nearEdge(pos: Vector3, margin: number): boolean
	local near = EDGE_NEAR + margin
	return pos.Z > SeaLayout.SOUTH - near
		or pos.Z < near - WorldLayout.HALF
		or math.abs(pos.X) > WorldLayout.HALF - near
end

local function flat(v: Vector3): Vector3
	local f = Vector3.new(v.X, 0, v.Z)
	return if f.Magnitude > 0.01 then f.Unit else Vector3.zero
end

local function liveCharacter(): (Humanoid?, BasePart?)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if hum and hum.Health > 0 and root and root:IsA("BasePart") then
		return hum, root
	end
	return nil, nil
end

local solidParams = RaycastParams.new() -- misses water and every character (refreshed by the button tick)
solidParams.FilterType = Enum.RaycastFilterType.Exclude
solidParams.IgnoreWater = true
local waterParams = RaycastParams.new() -- the same, but hits water
waterParams.FilterType = Enum.RaycastFilterType.Exclude
waterParams.IgnoreWater = false

local function refreshParams()
	local chars: { Instance } = {}
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(chars, p.Character)
		end
	end
	solidParams.FilterDescendantsInstances = chars
	waterParams.FilterDescendantsInstances = chars
end

local function rayParams(ignoreWater: boolean): RaycastParams
	return if ignoreWater then solidParams else waterParams
end

-- Studs of water above the floor at (x, z); DEEP when the probe finds nothing.
local function depthAt(x: number, z: number): number
	local hit = workspace:Raycast(Vector3.new(x, WorldLayout.SEA_Y + 5, z), Vector3.new(0, -DEEP, 0), rayParams(true))
	return if hit then WorldLayout.SEA_Y - hit.Position.Y else DEEP
end

-- True when the surface under `pos` is terrain water at sea level.
local function overWater(pos: Vector3): boolean
	local hit = workspace:Raycast(pos + Vector3.new(0, 8, 0), Vector3.new(0, -40, 0), rayParams(false))
	return hit ~= nil
		and hit.Material == Enum.Material.Water
		and math.abs(hit.Position.Y - WorldLayout.SEA_Y) <= WATER_SLACK
end

-- The wished direction, flat and world-space; zero without input. Humanoid.MoveDirection keeps following the move keys
-- while PlatformStanding (seen in Studio, 2026-12-21; this game has no PlayerModule to ask instead).
local function wishDirection(hum: Humanoid): Vector3
	local move = hum.MoveDirection
	return if move.Magnitude < 0.1 then Vector3.zero else flat(move)
end

local function canStartNow(): boolean
	if player:GetAttribute("IntroDone") ~= true then
		return false
	end
	local hum, root = liveCharacter()
	if not hum or not root then
		return false
	end
	local char = player.Character :: Model
	local gap = root.Position.Y - (WorldLayout.SEA_Y + Board.rideOffset(char))
	if math.abs(gap) > SurfConfig.START_TOLERANCE or not overWater(root.Position) then
		return false
	end
	return SurfConfig.canStart(depthAt(root.Position.X, root.Position.Z), gap)
end

-- The ground under a live character's board, or nil in the air (water counts: the caller checks the material).
local function groundUnder(root: BasePart, offset: number): RaycastResult?
	return workspace:Raycast(
		root.Position,
		Vector3.new(0, -(offset + SurfConfig.SWORD.GROUND_REACH), 0),
		rayParams(false)
	)
end

-- Sword start: intro done, a live character standing on dry ground outside the hub, no crash cooldown.
local function swordStartNow(): (boolean, string?)
	if player:GetAttribute("IntroDone") ~= true or os.clock() < readyAt then
		return false, nil
	end
	local hum, root = liveCharacter()
	if not hum or not root then
		return false, nil
	end
	local refusal = SurfConfig.noSword(root.Position)
	if refusal then
		return false, refusal
	end
	local char = player.Character :: Model
	local hit = groundUnder(root, Board.rideOffset(char))
	if not hit or hit.Material == Enum.Material.Water or hum:GetState() == Enum.HumanoidStateType.Swimming then
		return false, nil
	end
	return true, nil
end

local function endRide(keepSpeed: boolean)
	local r = ride
	if not r then
		return
	end
	ride = nil
	for _, c in r.conns do
		c:Disconnect()
	end
	if r.track then
		r.track:Stop(0.2)
		r.track:Destroy()
	end
	r.lv:Destroy()
	r.ao:Destroy()
	r.attach:Destroy()
	if r.hum.Parent then
		r.hum.PlatformStand = false
	end
	if keepSpeed and r.root.Parent then
		r.root.AssemblyLinearVelocity = r.heading * math.min(r.speed, EXIT_SPEED) + Vector3.new(0, r.vy, 0)
	end
	Net.fireServer("Surf.Set", false)
	Fx.finish()
end

-- A sword crash at `impact` studs/s into the wall at `at`: tell the server (damage, ragdoll), tumble back off the wall,
-- shake and burst; the humanoid stays in Physics for RAGDOLL_SECONDS, then gets up.
local function crashRide(r: Ride, at: Vector3, normal: Vector3, impact: number)
	local S = SurfConfig.SWORD
	local hum, root = r.hum, r.root
	Net.fireServer("Surf.Crash", impact)
	endRide(false)
	readyAt = os.clock() + S.RAGDOLL_SECONDS + S.CRASH_COOLDOWN
	hum:ChangeState(Enum.HumanoidStateType.Physics)
	local side = r.heading:Cross(Vector3.yAxis)
	root.AssemblyLinearVelocity = normal * impact * 0.35 + Vector3.new(0, 26, 0)
	root.AssemblyAngularVelocity = side * 9
	local char = player.Character
	Feel.hit("large", at, if char then { char } else nil)
	Sounds.play("StarImpact", at, 0.7)
	Fx.crash(at, normal)
	task.delay(S.RAGDOLL_SECONDS, function()
		if hum.Parent and hum.Health > 0 and hum:GetState() == Enum.HumanoidStateType.Physics then
			hum:ChangeState(Enum.HumanoidStateType.GettingUp)
		end
	end)
end

local function idleTrack(hum: Humanoid, char: Model): AnimationTrack?
	local animate = char:FindFirstChild("Animate")
	local idle = animate and animate:FindFirstChild("idle")
	local source = idle and idle:FindFirstChild("Animation1")
	local animator = hum:FindFirstChildOfClass("Animator")
	if not (source and source:IsA("Animation") and animator) then
		return nil
	end
	local track = animator:LoadAnimation(source)
	track.Priority = Enum.AnimationPriority.Action
	track.Looped = true
	track:Play()
	return track
end

-- Sea. Wall ahead: stop and bump. Shallow ahead or under: end the ride (the player steps off).
local function seaStep(r: Ride, dt: number)
	local hum, root = r.hum, r.root
	local pos = root.Position
	local now = os.clock()
	local wish = wishDirection(hum)
	local oldHeading = r.heading
	r.heading = SurfConfig.steer(r.heading, wish, SurfConfig.TURN_RATE * dt)
	r.speed = SurfConfig.nextSpeed(r.speed, wish.Magnitude > 0, dt)

	-- look ahead
	local length = r.speed * 0.25 + SurfConfig.PROBE_AHEAD
	local params = rayParams(true)
	local wall = workspace:Raycast(pos, r.heading * length, params)
	if wall and wall.Normal.Y < STEEP then
		if r.speed > 8 then
			Sounds.play("Splash", root, 0.5)
		end
		if nearEdge(pos, 0) then
			note("Unwritten waters: the page goes no further")
		end
		r.speed = 0
	else
		local ahead = pos + r.heading * length
		if depthAt(ahead.X, ahead.Z) < SurfConfig.MIN_DEPTH then
			note("Too shallow to surf")
			return endRide(true)
		end
	end
	if depthAt(pos.X, pos.Z) < SurfConfig.MIN_DEPTH then
		note("Too shallow to surf")
		return endRide(true)
	end

	-- vertical: spring to the ride height, or a hop under gravity
	local target = WorldLayout.SEA_Y + r.offset + math.sin(now * 3) * BOB
	if r.hopping then
		r.vy -= workspace.Gravity * dt
		if r.vy < 0 and pos.Y <= target then
			r.hopping = false
			r.vy = 0
			Sounds.play("Splash", root)
		end
	end
	if not r.hopping then
		r.vy = math.clamp((target - pos.Y) * SPRING, -MAX_VERTICAL, MAX_VERTICAL)
	end

	local turn = math.atan2(oldHeading.X * r.heading.Z - oldHeading.Z * r.heading.X, oldHeading:Dot(r.heading)) / dt
	local roll = math.clamp(turn * LEAN, -MAX_LEAN, MAX_LEAN)
	r.ao.CFrame = CFrame.lookAt(Vector3.zero, r.heading) * CFrame.Angles(math.sin(now * 3) * 0.03, 0, roll)
	r.lv.VectorVelocity = r.heading * r.speed + Vector3.new(0, r.vy, 0)
	Fx.setMotion(r.speed, turn)
end

-- Sword. The slope pulls (uphill slows, flat coasts down), the board follows the ground and leaves it over a crest, a
-- wall ahead stops it, or crashes it at CRASH_SPEED or more head-on; a glancing hit slides along the wall.
local function swordStep(r: Ride, dt: number)
	local S = SurfConfig.SWORD
	local hum, root = r.hum, r.root
	local pos = root.Position
	local refusal = SurfConfig.noSword(pos)
	if refusal then
		note(refusal)
		return endRide(true)
	end
	local hit = groundUnder(root, r.offset)
	if hit and hit.Material == Enum.Material.Water then
		note("Swords sink: press V out at sea for a page")
		return endRide(true)
	end
	r.offset = r.stand + (if hit and Board.GRASSY[hit.Material] then S.GRASS_LIFT else 0)
	local normal = if hit then hit.Normal else Vector3.yAxis
	local gap = if hit then pos.Y - (hit.Position.Y + r.offset) else math.huge
	if r.hopping and r.vy < 0 and gap <= 0.5 then
		r.hopping = false
		Sounds.play("Whoosh", root, 0.4)
	end
	local onGround = hit ~= nil and gap <= 1.5 and not r.hopping

	local wish = wishDirection(hum)
	local oldHeading = r.heading
	local fall = Vector3.new(normal.X, 0, normal.Z)
	if wish.Magnitude > 0 then
		r.heading = SurfConfig.steer(r.heading, wish, S.TURN_RATE * dt)
	elseif onGround and fall.Magnitude > 0.1 then
		r.heading = SurfConfig.steer(r.heading, fall, S.FALL_LINE_TURN * dt)
	end
	local look = r.heading
	if onGround then
		r.speed = SurfConfig.nextSwordSpeed(r.speed, SurfConfig.slopeAccel(normal, look, workspace.Gravity), dt)
	end

	-- look ahead at chest height and just above the board
	local length = r.speed * 0.15 + SurfConfig.PROBE_AHEAD
	for _, dy in { 0, 0.8 - r.offset } do
		local wall = workspace:Raycast(pos + Vector3.new(0, dy, 0), look * length, rayParams(true))
		if wall and wall.Normal.Y < STEEP then
			local into = math.max(0, -wall.Normal:Dot(look))
			local impact = r.speed * into
			if impact >= S.CRASH_SPEED then
				return crashRide(r, wall.Position, wall.Normal, impact)
			elseif into > 0.7 then
				if r.speed > S.STOP_SPEED * 3 then -- head-on but slow: a felt bump, no crash
					Feel.shake(0.3)
					Sounds.play("Hit", wall.Position, 0.4)
				end
				r.speed = 0
			else
				local slide = flat(look - wall.Normal * look:Dot(wall.Normal))
				if slide.Magnitude > 0 then
					r.heading = slide
				end
				r.speed *= 0.7
			end
			break
		end
	end

	-- vertical: spring onto the ground plus its rise along the heading, or fall freely in the air
	if onGround and hit then
		local rise = -(normal.X * look.X + normal.Z * look.Z) / math.max(normal.Y, 0.3) * r.speed
		r.vy = math.clamp((hit.Position.Y + r.offset - pos.Y) * SPRING + rise, -3 * MAX_VERTICAL, 3 * MAX_VERTICAL)
	else
		r.vy -= workspace.Gravity * dt
	end

	r.still = if onGround and r.speed < S.STOP_SPEED then r.still + dt else 0
	if r.still >= S.STOP_SECONDS then
		return endRide(true)
	end

	local turn = math.atan2(oldHeading.X * r.heading.Z - oldHeading.Z * r.heading.X, oldHeading:Dot(r.heading)) / dt
	local roll = math.clamp(turn * LEAN, -MAX_LEAN, MAX_LEAN)
	local up = if onGround then normal else Vector3.yAxis
	local along = r.heading - up * r.heading:Dot(up)
	along = if along.Magnitude > 0.01 then along.Unit else r.heading
	r.ao.CFrame = CFrame.lookAt(Vector3.zero, along, up) * CFrame.Angles(0, 0, roll)
	r.lv.VectorVelocity = r.heading * r.speed + Vector3.new(0, r.vy, 0)
	Fx.setMotion(r.speed, turn)
end

local function onHeartbeat(dt: number)
	local r = ride
	if not r then
		return
	end
	local hum, root = r.hum, r.root
	local pos = root.Position
	if hum.Health <= 0 or not root:IsDescendantOf(workspace) or player:GetAttribute("IntroDone") ~= true then
		return endRide(false)
	end
	if (pos - r.lastPos).Magnitude > SurfConfig.TELEPORT_JUMP then
		return endRide(false)
	end
	r.lastPos = pos
	if r.mode == "Sword" then
		swordStep(r, dt)
	else
		seaStep(r, dt)
	end
end

-- True while the board sits on its surface (the sea, or the ground under the sword), so a jump may hop.
local function onSurface(r: Ride): boolean
	if r.mode == "Sword" then
		local hit = groundUnder(r.root, r.offset)
		return hit ~= nil and r.root.Position.Y - (hit.Position.Y + r.offset) <= 1.5
	end
	return r.root.Position.Y <= WorldLayout.SEA_Y + r.offset + 1.5
end

local function startRide(mode: string)
	if ride then
		return
	end
	local hum, root = liveCharacter()
	if not hum or not root or root.AssemblyLinearVelocity.Y < -SurfConfig.FALLING then
		return
	end
	local char = player.Character :: Model
	hum.PlatformStand = true

	local attach = Instance.new("Attachment")
	attach.Name = "SurfAttachment"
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
	local moving = flat(root.AssemblyLinearVelocity)
	local start = if mode == "Sword" and moving.Magnitude > 0 then moving else flat(root.CFrame.LookVector)
	ao.CFrame = CFrame.lookAt(Vector3.zero, if start.Magnitude > 0 then start else Vector3.zAxis)
	ao.Parent = root

	local v = root.AssemblyLinearVelocity
	local r: Ride = {
		mode = mode,
		still = 0,
		hum = hum,
		root = root,
		attach = attach,
		lv = lv,
		ao = ao,
		track = idleTrack(hum, char),
		stand = Board.rideOffset(char),
		offset = Board.rideOffset(char),
		heading = if start.Magnitude > 0 then start else Vector3.zAxis,
		speed = if mode == "Sword" then math.min(Vector3.new(v.X, 0, v.Z).Magnitude, SurfConfig.SWORD.MAX_SPEED) else 0,
		vy = 0,
		hopping = false,
		lastPos = root.Position,
		conns = {},
	}
	ride = r
	table.insert(
		r.conns,
		UserInputService.JumpRequest:Connect(function()
			if ride == r and not r.hopping and onSurface(r) then
				r.hopping = true
				r.vy = SurfConfig.HOP_SPEED
			end
		end)
	)
	table.insert(r.conns, RunService.Heartbeat:Connect(onHeartbeat))
	table.insert(
		r.conns,
		hum.Died:Connect(function()
			if ride == r then
				endRide(false)
			end
		end)
	)
	table.insert(
		r.conns,
		char.AncestryChanged:Connect(function(_, parent)
			if not parent and ride == r then
				endRide(false)
			end
		end)
	)
	-- The server takes "Surfing" back from a ride it will not allow. Waited out, since the nil of the last ride's end
	-- can arrive after this one started.
	local function dropIfRefused()
		if ride == r and player:GetAttribute("Surfing") == nil then
			endRide(true)
		end
	end
	table.insert(
		r.conns,
		player:GetAttributeChangedSignal("Surfing"):Connect(function()
			task.delay(0.6, dropIfRefused)
		end)
	)
	Net.fireServer("Surf.Set", true, mode)
	task.delay(2, dropIfRefused) -- refused from the start: the attribute never changes
	Fx.begin(mode)
	Sounds.play("Whoosh", root)
	if mode == "Page" then
		Sounds.play("Splash", root)
	end
end

local function toggle()
	if ride then
		endRide(true)
		return
	end
	if os.clock() < readyAt then
		return
	end
	-- Not from under the Bag or while its camera eases back: the ride would keep that zoom as the player's own.
	if player:GetAttribute("BagOpen") == true or workspace.CurrentCamera.CameraType == Enum.CameraType.Scriptable then
		return
	end
	if canStartNow() then
		return startRide("Page")
	end
	local sword, why = swordStartNow()
	if sword then
		startRide("Sword")
	elseif why then
		note(why)
	elseif player:GetAttribute("IntroDone") == true then
		local hum = liveCharacter()
		if hum and hum:GetState() == Enum.HumanoidStateType.Swimming then
			note("Wade out into deeper water to surf")
		end
	end
end

local function makeInput()
	local context = Instance.new("InputContext")
	context.Name = "Surf"
	local act = Instance.new("InputAction")
	act.Name = "SurfToggle"
	act.Type = Enum.InputActionType.Bool
	act.Parent = context
	for _, code in { Enum.KeyCode.V, Enum.KeyCode.ButtonX } do
		local binding = Instance.new("InputBinding")
		binding.KeyCode = code
		binding.Parent = act
	end
	act.Pressed:Connect(function()
		if UserInputService:GetFocusedTextBox() == nil then
			toggle()
		end
	end)
	context.Parent = ReplicatedStorage
end

local function makeButton()
	local screen = Theme.screen("SurfButton", 4)
	local b = Theme.touchButton(screen, "Surf", "Wave")
	b.Visible = false
	b.Position = Theme.touchRowPosition(TOUCH_SLOT)
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
		b.Position = Theme.touchRowPosition(TOUCH_SLOT)
	end)
	b.Activated:Connect(toggle)
	button = b
end

function Surf.start()
	makeInput()
	makeButton()
	Board.start()
	task.spawn(function()
		while true do
			refreshParams()
			local can = ride == nil and canStartNow()
			if can and not hinted then
				hinted = true
				Banners.toast("Surf the sea", `Press {keyName()} to ride a page across the water`, Theme.GOLD)
			end
			local sword = ride == nil and not can and not player:GetAttribute("Riding") and swordStartNow()
			if sword and not swordHinted then
				local _, root = liveCharacter()
				local hit = root and groundUnder(root, Board.rideOffset(player.Character :: Model))
				if hit and Vector3.new(hit.Normal.X, 0, hit.Normal.Z).Magnitude >= SWORD_HINT_SLOPE then
					swordHinted = true
					Banners.toast(
						"Ride your sword",
						`Press {keyName()} on a grassy slope and let it carry you down`,
						Theme.GOLD
					)
				end
			end
			local b = button
			if b then
				b.Visible = UserInputService.PreferredInput == Enum.PreferredInput.Touch
					and (ride ~= nil or can or sword)
			end
			-- a swimmer or a sea mount at the world-edge wall gets the same word as a surfer (#53), once until well away again
			-- (bobbing at the line, or the swim state flickering, would repeat it)
			local hum, root = liveCharacter()
			if hum and root then
				local swims = hum:GetState() == Enum.HumanoidStateType.Swimming or MountConfig.ridden(player) == "Water"
				if not atEdge and ride == nil and swims then
					if nearEdge(root.Position, 0) then
						atEdge = true
						Banners.toast("Unwritten waters", "Turn back: nothing is written past here", Theme.MUTED)
					end
				elseif atEdge and not nearEdge(root.Position, 200) then
					atEdge = false
				end
			end
			task.wait(BUTTON_TICK)
		end
	end)
	-- a new character: a ride on the old one is gone with it (the AncestryChanged path normally got there first)
	player.CharacterAdded:Connect(function()
		endRide(false)
	end)
end

return Surf
