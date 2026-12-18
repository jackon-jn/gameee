--!strict
-- Genshin-style movement, all client-side: tap Shift/ButtonB (or the touch button) = dash, hold = sprint; in the air
-- the first jump press is a double jump, the next starts a glide, the next stops it. Stamina goes to LocalPlayer
-- attributes Stamina/StaminaMax for the HUD. Windstream parts lift a glider; GuidancePage parts refill stamina.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.MovementConfig)
local Lava = require(ReplicatedStorage.Shared.Lava)
local Sounds = require(script.Parent.Parent.Sounds)
local Theme = require(script.Parent.Parent.Theme)
local TaggedSet = require(script.Parent.Parent.TaggedSet)
local MoveFx = require(script.Parent.Parent.MoveFx)
local MovePoses = require(script.Parent.Parent.MovePoses)
local BodyPose = require(script.Parent.Parent.BodyPose)

local TOUCH_SLOT = 4 -- slots 0-3 are WorldMap, MemoryBook, Objective, Minimap beacon
local WIND_COLOR = ColorSequence.new(Color3.fromRGB(255, 244, 214))

local player = Players.LocalPlayer
local Movement = {}

local humanoid: Humanoid? = nil
local root: BasePart? = nil
local charConns: { RBXScriptConnection } = {}

local stamina = Config.STAMINA_MAX
local shownStamina = -1
local lastSpend = 0
local shiftDown, shiftDownAt, sprinting = false, 0, false
local dashStart, lastDash, dashDir = -1, -1, Vector3.zAxis
local airDashUsed, doubleJumped, gliding = false, false, false
local lastJumpRequest = -1
local peakFall = 0 -- most negative Y velocity of the current fall
local tracks: { [string]: AnimationTrack } = {}
local fallbackBase = 16
local button: TextButton

local winds = {} :: TaggedSet.Set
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

local function playAnim(name: string)
	-- code poses first; the uploaded clips are a fallback for a body BodyPose cannot pose
	local character = player.Character
	local pose = MovePoses[name]
	if character and pose and BodyPose.play(character, pose) then
		return
	end
	local track = tracks[name]
	if track then
		track:Play(0.05)
	end
end

local function spend(cost: number)
	stamina = math.max(0, stamina - cost)
	lastSpend = os.clock()
end

local function shiftPressed()
	if not player:GetAttribute("IntroDone") then -- no dash or sprint under the title screen or the cinematic
		return
	end
	shiftDown, shiftDownAt = true, os.clock()
end

local function tryDash(hum: Humanoid, now: number)
	local air = root and hum.FloorMaterial == Enum.Material.Air
	if gliding or stamina < Config.DASH_COST or now - lastDash < Config.DASH_COOLDOWN or (air and airDashUsed) then
		return
	end
	spend(Config.DASH_COST)
	lastDash, dashStart, dashDir = now, now, heading(hum)
	if air then
		airDashUsed = true
	end
	playAnim("Dash")
	Sounds.play("Whoosh", root)
	if root then
		MoveFx.dash(root, dashDir, not air)
	end
end

local function shiftReleased()
	local was = shiftDown
	shiftDown = false
	local hum = humanoid
	if was and hum and Config.classifyPress(os.clock() - shiftDownAt) == "dash" then
		tryDash(hum, os.clock())
	end
end

local function jumpPressed()
	local hum, rp = humanoid, root
	local now = os.clock()
	-- JumpRequest repeats while the key is held: only a request after a quiet gap is a new press
	local gap = now - lastJumpRequest
	lastJumpRequest = now
	if not hum or not rp or gap < Config.JUMP_DEBOUNCE then
		return
	end
	local state = hum:GetState()
	if
		hum.FloorMaterial ~= Enum.Material.Air
		or (state ~= Enum.HumanoidStateType.Freefall and state ~= Enum.HumanoidStateType.Jumping)
	then
		return
	end
	if gliding then
		gliding = false
	elseif not doubleJumped then
		if stamina >= Config.DOUBLE_JUMP_COST then
			doubleJumped = true
			spend(Config.DOUBLE_JUMP_COST)
			local v = rp.AssemblyLinearVelocity
			rp.AssemblyLinearVelocity = Vector3.new(v.X, Config.DOUBLE_JUMP_SPEED, v.Z)
			playAnim("DoubleJump")
			Sounds.play("Whoosh", rp)
			MoveFx.jump(rp, true)
		end
	elseif stamina > 0 then
		gliding = true
	end
end

local function setPublished()
	local rounded = math.round(stamina * 10) / 10
	if rounded ~= shownStamina then
		shownStamina = rounded
		player:SetAttribute("Stamina", rounded)
	end
end

local function inWindstream(pos: Vector3): BasePart?
	for _, part in winds.parts do
		if Lava.inside(part.CFrame, part.Size, false, pos) then
			return part
		end
	end
	return nil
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
		doubleJumped, airDashUsed, gliding = false, false, false
	elseif not gliding then
		peakFall = math.min(peakFall, rp.AssemblyLinearVelocity.Y)
	end

	if shiftDown and not sprinting and now - shiftDownAt >= Config.HOLD_THRESHOLD and stamina >= Config.SPRINT_MIN then
		sprinting = true
	elseif sprinting and (not shiftDown or stamina <= 0) then
		sprinting = false
		shiftDown = false -- out of stamina: the held key stays spent (no dash on release), a new press sprints again
	end

	local stream = if gliding then inWindstream(rp.Position) else nil
	local drain = 0
	if gliding and not stream then
		drain = Config.GLIDE_DRAIN
	elseif sprinting and not gliding and hum.MoveDirection.Magnitude > 0.1 then
		drain = Config.SPRINT_DRAIN
	end
	if drain > 0 then
		lastSpend = now
	end
	stamina = Config.stepStamina(stamina, drain, dt, now - lastSpend, not air)
	if gliding and stamina <= 0 then
		gliding = false
	end

	local base = hum:GetAttribute("BaseSpeed")
	if type(base) ~= "number" then
		if not sprinting then
			fallbackBase = hum.WalkSpeed
		end
		base = fallbackBase
	end
	local walk = (base :: number) * (if sprinting then Config.SPRINT_MULT else 1)
	if hum.WalkSpeed ~= walk then
		hum.WalkSpeed = walk
	end

	local v = rp.AssemblyLinearVelocity
	local sinceDash = now - dashStart
	if gliding then
		local dir = heading(hum) * Config.GLIDE_SPEED
		-- set after physics, so half of the next frame's gravity goes back in: the frame's average is then the target at any FPS
		local lift = workspace.Gravity * dt / 2
		local vy = if v.Y < -Config.GLIDE_FALL then -Config.GLIDE_FALL + lift else v.Y
		if stream then
			local strength = stream:GetAttribute("Strength")
			dir += stream.CFrame.LookVector * (if type(strength) == "number"
				then strength
				else Config.WINDSTREAM_DEFAULT_STRENGTH)
			vy = Config.WINDSTREAM_LIFT + lift -- a target, not an addition, so it cannot pile up every frame
		end
		rp.AssemblyLinearVelocity = Vector3.new(dir.X, vy, dir.Z)
	elseif sinceDash >= 0 and sinceDash < Config.DASH_TIME + Config.DASH_BLEND then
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
	shiftDown, sprinting, gliding, doubleJumped, airDashUsed, dashStart = false, false, false, false, false, -1
	fallbackBase = hum.WalkSpeed
	table.clear(tracks)
	peakFall = 0
	local animator = hum:FindFirstChildOfClass("Animator") or hum:WaitForChild("Animator", 5)
	if animator and animator:IsA("Animator") then
		for name, id in Config.ANIMS do
			local anim = Instance.new("Animation")
			anim.AnimationId = id
			local track = animator:LoadAnimation(anim)
			track.Priority = Enum.AnimationPriority.Action
			track.Looped = false
			tracks[name] = track
		end
	end
	table.insert(
		charConns,
		hum.StateChanged:Connect(function(old, new)
			if new == Enum.HumanoidStateType.Jumping and old ~= Enum.HumanoidStateType.Freefall then
				peakFall = 0
				playAnim("JumpLaunch")
				MoveFx.jump(rp, false)
			elseif new == Enum.HumanoidStateType.Landed then
				if peakFall < -Config.ROLL_FALL_SPEED then
					playAnim("LandRoll")
					MoveFx.land(rp)
				end
				peakFall = 0
			end
		end)
	)
	table.insert(
		charConns,
		hum:GetAttributeChangedSignal("BaseSpeed"):Connect(function()
			local base = hum:GetAttribute("BaseSpeed")
			if type(base) == "number" then
				hum.WalkSpeed = base * (if sprinting then Config.SPRINT_MULT else 1)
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
	act.Released:Connect(shiftReleased)
	context.Parent = ReplicatedStorage
end

local function makeButton()
	local screen = Theme.screen("MovementButton", 4)
	button = Theme.button(screen, "Dash", 14)
	button.AnchorPoint = Vector2.new(1, 1)
	button.Size = UDim2.fromOffset(56, 56)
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
			-- a finger that slides off the button ends outside it, where InputEnded never fires
			local watch: RBXScriptConnection
			watch = input:GetPropertyChangedSignal("UserInputState"):Connect(function()
				if
					input.UserInputState == Enum.UserInputState.End
					or input.UserInputState == Enum.UserInputState.Cancel
				then
					watch:Disconnect()
					shiftReleased()
				end
			end)
		end
	end)
	button.InputEnded:Connect(function(input)
		if
			input.UserInputType == Enum.UserInputType.Touch
			or input.UserInputType == Enum.UserInputType.MouseButton1
		then
			shiftReleased()
		end
	end)
end

function Movement.start()
	player:SetAttribute("StaminaMax", Config.STAMINA_MAX)
	makeInput()
	makeButton()
	winds = TaggedSet.watch("Windstream", addWind, removeWind)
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
