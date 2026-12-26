--!strict
-- Movement, all client-side: Shift/ButtonB (or the touch button) = dash; after SPRINT_AFTER seconds of moving the
-- character sprints by itself (the speed ramps up and down), and stopping ends it; in the air one jump press is a double jump. Stamina goes to
-- LocalPlayer attributes Stamina/StaminaMax for the HUD. Windstream parts show wind wisps; GuidancePage parts refill stamina.
-- While the player holds a sheet (LocalPlayer attribute Reading, from HeldPaper) they walk at half speed, no sprint,
-- dash or double jump. A broken leg (Shared.Limbs) slows the walk, lowers the jump and takes sprint and double jump
-- away, never the dash.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.MovementConfig)
local Limbs = require(ReplicatedStorage.Shared.Limbs)
local Parkour = require(script.Parent.Parkour)
local Sounds = require(script.Parent.Parent.Sounds)
local Theme = require(script.Parent.Parent.Theme)
local TaggedSet = require(script.Parent.Parent.TaggedSet)

local TOUCH_SLOT = 4 -- slots 0-3 are WorldMap, MemoryBook, Objective, Minimap beacon
local WIND_COLOR = ColorSequence.new(Color3.fromRGB(255, 244, 214))
local READING_MULT = 0.5 -- walk speed while a map or book is held up

local player = Players.LocalPlayer
local Movement = {}

local humanoid: Humanoid? = nil
local root: BasePart? = nil
local charConns: { RBXScriptConnection } = {}

local stamina = Config.STAMINA_MAX
local shownStamina = -1
local lastSpend = 0
local movingSince, sprinting = -1, false
local ramp = 0 -- 0 walking, 1 full sprint speed
local dashStart, lastDash, dashDir = -1, -1, Vector3.zAxis
local airDashUsed, doubleJumped = false, false
local lastJumpRequest = -1
local fallbackBase = 16
local appliedWalk = -1 -- the WalkSpeed this system set last; any other value came from outside
local exhausted = false
local jumpPower, jumpHeight = 50, 7.2 -- the character's own, before an injury
local hurtJump = false -- the jump is lowered for a broken leg
local button: TextButton

local windEmitters: { [BasePart]: ParticleEmitter } = {}
local pages = {} :: TaggedSet.Set
local pageBase: { [BasePart]: CFrame } = {}
local pageHiddenUntil: { [BasePart]: number } = {}
local pageActive: { BasePart } = {}

local function flat(v: Vector3): Vector3
	local f = Vector3.new(v.X, 0, v.Z)
	return if f.Magnitude > 0.01 then f.Unit else Vector3.zero
end

-- MoveDirection, or the camera look flattened when standing still.
local function heading(hum: Humanoid): Vector3
	local move = hum.MoveDirection
	return if move.Magnitude > 0.1 then move.Unit else flat(workspace.CurrentCamera.CFrame.LookVector)
end

local function broken(limb: Limbs.Limb): boolean
	return Limbs.read(player.Character, limb) == "Broken"
end

local function legBroken(): boolean
	return broken("LeftLeg") or broken("RightLeg")
end

local function legMultiplier(): number
	local character = player.Character
	return Limbs.walkMultiplier(Limbs.read(character, "LeftLeg"), Limbs.read(character, "RightLeg"))
end

local function spend(cost: number)
	stamina = math.max(0, stamina - cost)
	lastSpend = os.clock()
end

-- Rooted or stunned by an ability.
local function bound(hum: Humanoid): boolean
	return hum:GetAttribute("SpeedShare") == 0
		or (hum.Parent and (hum.Parent :: Instance):GetAttribute("Stunned")) == true
end

local function tryDash(hum: Humanoid, now: number)
	local air = root and hum.FloorMaterial == Enum.Material.Air
	if hum.Parent and (hum.Parent :: Instance):GetAttribute("Crawling") then
		return
	end
	-- PlatformStand: on a zipline, a vine or knocked over, where a dash would only burn stamina
	if bound(hum) or hum.PlatformStand then
		return
	end
	if stamina < Config.DASH_COST or now - lastDash < Config.DASH_COOLDOWN or (air and airDashUsed) then
		return
	end
	spend(Config.DASH_COST)
	Parkour.cancel() -- a dash takes over from a slide or a wall run
	lastDash, dashStart, dashDir = now, now, heading(hum)
	if air then
		airDashUsed = true
	end
	Sounds.play("Whoosh", root)
end

local function shiftPressed()
	local hum = humanoid
	-- no dash under the title screen or the cinematic, with a sheet held up, on the stag or on a board
	if
		hum
		and player:GetAttribute("IntroDone")
		and not player:GetAttribute("Reading")
		and not player:GetAttribute("Riding")
		and player:GetAttribute("Surfing") == nil
	then
		tryDash(hum, os.clock())
	end
end

local function jumpPressed()
	local hum, rp = humanoid, root
	local now = os.clock()
	-- JumpRequest repeats while the key is held: only a request after a quiet gap is a new press
	local gap = now - lastJumpRequest
	lastJumpRequest = now
	if
		not hum
		or not rp
		or gap < Config.JUMP_DEBOUNCE
		or player:GetAttribute("Reading")
		or Parkour.takesJump()
		or bound(hum)
	then
		return
	end
	local state = hum:GetState()
	if
		hum.FloorMaterial ~= Enum.Material.Air
		or (state ~= Enum.HumanoidStateType.Freefall and state ~= Enum.HumanoidStateType.Jumping)
	then
		return
	end
	if not doubleJumped and not legBroken() and stamina >= Config.DOUBLE_JUMP_COST then
		doubleJumped = true
		spend(Config.DOUBLE_JUMP_COST)
		local v = rp.AssemblyLinearVelocity
		rp.AssemblyLinearVelocity = Vector3.new(v.X, Config.DOUBLE_JUMP_SPEED, v.Z)
		Sounds.play("Whoosh", rp)
	end
end

local function setPublished()
	local rounded = math.round(stamina * 10) / 10
	if rounded ~= shownStamina then
		shownStamina = rounded
		player:SetAttribute("Stamina", rounded)
	end
end

local function onHeartbeat(dt: number)
	local hum, rp = humanoid, root
	if not hum or not rp or hum.Health <= 0 then
		return
	end
	local now = os.clock()
	local state = hum:GetState()
	local air = hum.FloorMaterial == Enum.Material.Air
		and (state == Enum.HumanoidStateType.Freefall or state == Enum.HumanoidStateType.Jumping)
	if not air then
		doubleJumped, airDashUsed = false, false
	end
	local reading = player:GetAttribute("Reading") == true
	local hurtLeg = legBroken()
	if hurtLeg ~= hurtJump then -- only on a change: abilities set the jump too
		hurtJump = hurtLeg
		hum.JumpPower = jumpPower * (if hurtLeg then Limbs.LEG_JUMP else 1)
		hum.JumpHeight = jumpHeight * (if hurtLeg then Limbs.LEG_JUMP else 1)
	end

	local char = hum.Parent :: Instance
	local crouching = char:GetAttribute("Crouching") == true
	local crawling = char:GetAttribute("Crawling") == true
	-- Heavy landings and crawl transitions stop the feet until this os.clock() time (set by CharacterAnims).
	local hold = char:GetAttribute("MoveHold")
	local held = type(hold) == "number" and now < hold
	if hum.MoveDirection.Magnitude <= 0.1 or not player:GetAttribute("IntroDone") then
		movingSince = -1
	elseif movingSince < 0 then
		movingSince = now
	end
	sprinting = Config.autoSprint(if movingSince < 0 then 0 else now - movingSince, crouching)
		and not (exhausted or reading or hurtLeg or player:GetAttribute("Riding"))
	-- Only real running costs stamina: not swimming, climbing, sitting or a ride.
	local running = state == Enum.HumanoidStateType.Running or state == Enum.HumanoidStateType.RunningNoPhysics
	local draining = sprinting and running and not air and not held and not player:GetAttribute("Surfing")
	if draining then
		lastSpend = now
	end
	stamina = Config.stepStamina(stamina, if draining then Config.SPRINT_DRAIN else 0, dt, now - lastSpend, not air)
	local wasExhausted = exhausted
	exhausted = Config.exhausted(exhausted, stamina)
	if exhausted and not wasExhausted then
		Sounds.play("HeartBeat", nil, 0.4)
	end
	player:SetAttribute("Exhausted", exhausted) -- read by the stamina bar; Sprinting by CameraFeel
	player:SetAttribute("Sprinting", sprinting and not held)

	local base = hum:GetAttribute("BaseSpeed")
	if type(base) ~= "number" then
		if hum.WalkSpeed ~= appliedWalk then
			fallbackBase = hum.WalkSpeed
		end
		base = fallbackBase
	end
	local buff = hum:GetAttribute("SpeedBuff")
	local buffMult = if type(buff) == "number" and buff > 0 and buff <= 2 then buff else 1
	ramp = Config.stepRamp(ramp, sprinting and not held, dt)
	local walk = Config.walkSpeed(base :: number, ramp, crouching, crawling)
		* buffMult
		* Config.speedShare(hum:GetAttribute("SpeedShare"))
		* (if reading then READING_MULT else 1)
		* legMultiplier()
	if held then
		walk = 0
	end
	appliedWalk = walk
	if hum.WalkSpeed ~= walk then
		hum.WalkSpeed = walk
	end

	local v = rp.AssemblyLinearVelocity
	local sinceDash = now - dashStart
	if sinceDash >= 0 and sinceDash < Config.DASH_TIME + Config.DASH_BLEND and not bound(hum) then
		local blend = math.max(0, sinceDash - Config.DASH_TIME) / Config.DASH_BLEND
		local speed = Config.DASH_SPEED + (walk - Config.DASH_SPEED) * blend
		rp.AssemblyLinearVelocity = Vector3.new(dashDir.X * speed, v.Y, dashDir.Z * speed)
	end
	setPublished()

	-- GuidancePage: bob and spin the nearby ones, collect the ones within reach.
	local t = now
	for _, page in pageActive do
		local hidden = pageHiddenUntil[page]
		if not hidden then
			local at = pageBase[page]
			page.CFrame = at * CFrame.new(0, math.sin(t * 2) * 0.6, 0) * CFrame.Angles(0, t, 0)
			if (page.Position - rp.Position).Magnitude <= Config.PAGE_RADIUS then
				pageHiddenUntil[page] = now + Config.PAGE_HIDE
				page.LocalTransparencyModifier = 1
				stamina = math.min(Config.STAMINA_MAX, stamina + Config.PAGE_STAMINA)
			end
		end
	end
end

-- Every CULL_TICK seconds: switch wind wisps and page animation by distance to the camera, and un-hide spent pages.
local function cullTick()
	local cam = workspace.CurrentCamera.CFrame.Position
	local now = os.clock()
	for part, emitter in windEmitters do
		emitter.Enabled = (part.Position - cam).Magnitude <= Config.CULL_DISTANCE
	end
	table.clear(pageActive)
	for _, page in pages.parts do
		local until_ = pageHiddenUntil[page]
		if until_ and now >= until_ then
			pageHiddenUntil[page] = nil
			page.LocalTransparencyModifier = 0
		end
		if (pageBase[page].Position - cam).Magnitude <= Config.CULL_DISTANCE then
			table.insert(pageActive, page)
		end
	end
end

local function addWind(part: BasePart)
	local attach = Instance.new("Attachment")
	local emitter = Instance.new("ParticleEmitter")
	emitter.Enabled = false
	emitter.Rate = 6
	emitter.Lifetime = NumberRange.new(1.5, 2.5)
	emitter.Speed = NumberRange.new(10, 14)
	emitter.EmissionDirection = Enum.NormalId.Front -- along the part's LookVector, the way the stream pushes
	emitter.Shape = Enum.ParticleEmitterShape.Box
	emitter.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	emitter.Size = NumberSequence.new(0.6)
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.2, 0.6),
		NumberSequenceKeypoint.new(1, 1),
	})
	emitter.Color = WIND_COLOR
	emitter.LightEmission = 0.6
	emitter.Drag = 0
	emitter.Parent = attach
	attach.Parent = part
	windEmitters[part] = emitter
end

local function removeWind(part: BasePart)
	local emitter = windEmitters[part]
	if emitter then
		windEmitters[part] = nil
		if emitter.Parent then
			emitter.Parent:Destroy()
		end
	end
end

local function addPage(part: BasePart)
	pageBase[part] = part.CFrame
end

local function removePage(part: BasePart)
	local at = pageBase[part]
	if at then
		part.CFrame = at
	end
	part.LocalTransparencyModifier = 0
	pageBase[part], pageHiddenUntil[part] = nil, nil
	local i = table.find(pageActive, part)
	if i then
		table.remove(pageActive, i)
	end
end

local function bindCharacter(char: Model)
	for _, c in charConns do
		c:Disconnect()
	end
	table.clear(charConns)
	local hum = char:WaitForChild("Humanoid", 10)
	local rp = char:WaitForChild("HumanoidRootPart", 10)
	if not (hum and hum:IsA("Humanoid") and rp and rp:IsA("BasePart")) then
		return
	end
	humanoid, root = hum, rp
	stamina, shownStamina, lastSpend = Config.STAMINA_MAX, -1, os.clock()
	movingSince, sprinting, doubleJumped, airDashUsed, dashStart = -1, false, false, false, -1
	ramp = 0
	fallbackBase, appliedWalk, exhausted = hum.WalkSpeed, -1, false
	jumpPower, jumpHeight, hurtJump = hum.JumpPower, hum.JumpHeight, false
	table.insert(
		charConns,
		hum:GetAttributeChangedSignal("BaseSpeed"):Connect(function()
			local base = hum:GetAttribute("BaseSpeed")
			local crouched = char:GetAttribute("Crouching") or char:GetAttribute("Crawling")
			if type(base) == "number" and not crouched and hum.WalkSpeed > 0 then
				hum.WalkSpeed = base
					* Config.sprintMult(ramp)
					* Config.speedShare(hum:GetAttribute("SpeedShare"))
					* legMultiplier()
			end
		end)
	)
	table.insert(
		charConns,
		char.AncestryChanged:Connect(function(_, parent)
			if not parent then
				humanoid, root = nil, nil
				for _, c in charConns do
					c:Disconnect()
				end
				table.clear(charConns)
			end
		end)
	)
end

local function makeInput()
	local context = Instance.new("InputContext")
	context.Name = "Movement"
	local act = Instance.new("InputAction")
	act.Name = "MovementShift"
	act.Type = Enum.InputActionType.Bool
	act.Parent = context
	for _, code in { Enum.KeyCode.LeftShift, Enum.KeyCode.ButtonB } do
		local binding = Instance.new("InputBinding")
		binding.KeyCode = code
		binding.Parent = act
	end
	act.Pressed:Connect(shiftPressed)
	context.Parent = ReplicatedStorage
end

local function makeButton()
	local screen = Theme.screen("MovementButton", 4)
	button = Theme.touchButton(screen, "Dash", "Dash")
	local function place()
		button.Visible = UserInputService.PreferredInput == Enum.PreferredInput.Touch
		button.Position = Theme.touchRowPosition(TOUCH_SLOT)
	end
	place()
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(place)
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(place)
	button.InputBegan:Connect(function(input)
		if
			input.UserInputType == Enum.UserInputType.Touch
			or input.UserInputType == Enum.UserInputType.MouseButton1
		then
			shiftPressed()
		end
	end)
end

function Movement.start()
	player:SetAttribute("StaminaMax", Config.STAMINA_MAX)
	-- Stamina that runes give back: the server counts up a total, and what is new of it is added here.
	local given = player:GetAttribute("StaminaGiven") or 0
	player:GetAttributeChangedSignal("StaminaGiven"):Connect(function()
		local total = player:GetAttribute("StaminaGiven") or 0
		stamina = math.min(Config.STAMINA_MAX, stamina + math.max(total - given, 0))
		given = total
	end)
	makeInput()
	makeButton()
	TaggedSet.watch("Windstream", addWind, removeWind)
	pages = TaggedSet.watch("GuidancePage", addPage, removePage)
	UserInputService.JumpRequest:Connect(jumpPressed)
	player.CharacterAdded:Connect(bindCharacter)
	if player.Character then
		task.spawn(bindCharacter, player.Character)
	end
	RunService.Heartbeat:Connect(onHeartbeat)
	task.spawn(function()
		while true do
			cullTick()
			task.wait(Config.CULL_TICK)
		end
	end)
end

return Movement
