--!strict
-- The starter lantern: L or its hotbar slot asks the server (Lantern.Set), and every player whose attribute "IsLightOn"
-- is true gets a small lamp in the left hand (on the hip while that hand is busy), a warm beam ahead and a soft glow,
-- drawn on each client. The light swells in, flickers a little, fades out and reaches further in an eclipse; one Heartbeat connection does it, only while a lantern is lit or fading. Your own
-- beam follows where you look; others point the way their owner faces.
-- Contract: docs/MVP-SPEC.md "Lantern" and "Lantern aim".
local CollectionService = game:GetService("CollectionService")
local GuiService = game:GetService("GuiService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local CivilianConfig = require(ReplicatedStorage.Shared.CivilianConfig)
local DepthConfig = require(ReplicatedStorage.Shared.DepthConfig)
local FishingConfig = require(ReplicatedStorage.Shared.FishingConfig)
local Net = require(ReplicatedStorage.Shared.Net)
local WeaponAnims = require(ReplicatedStorage.Shared.WeaponAnims)
local Weapons = require(ReplicatedStorage.Shared.Weapons)
local Sounds = require(script.Parent.Parent.Sounds)
local Banners = require(script.Parent.Banners)

local WARM = Color3.fromRGB(255, 190, 110)
local BEAM = { brightness = 2.6, range = 48, angle = 75 }
local GLOW = { brightness = 0.7, range = 16 } -- more than this burns out the face in the Bag at night
-- the lantern is the safe light of an eclipse: wider and a little brighter, eased over a second
local ECLIPSE_BEAM = { brightness = 3.2, range = 60, angle = 90 }
local ECLIPSE_GLOW = { brightness = 0.9, range = 28 }
local FADE = 5 -- how fast the light follows its switch, per second
local FLICKER = 0.12 -- share of the light that wavers
local SWAY = math.rad(7)
local AIM_SWAY = math.rad(1.5) -- the own beam bobs this much at full walking pace
local AIM_EASE = 12 -- how fast the own beam catches up with the look, per second
local AIM_CONE = math.rad(75) -- off the body's front at most, so the beam never shines through your back
local FIRST_PERSON = 1.5 -- camera this close to the head counts as first person, in studs
local FAR = 160 -- other players' lights are off past this distance from the camera, in studs
local DAYLIGHT = 0.3 -- share of the light left at noon, so skin does not burn out in the sun
local DARK = 0.5 -- gloom from which an unlit player is told about the lantern
local HIP = CFrame.new(0.6, -1.15, 0.78) -- back of the belt, clear of the hands and in the player's own view
local GRIP = Vector3.new(0, -0.9, -0.15) -- in the Left Arm: where the fist closes
local HANG = CFrame.new(0, -0.77, 0) -- from the fist down to the lamp's base

type Rig = {
	parts: { Instance },
	joint: Motor6D, -- from the left arm or from the root
	flame: BasePart,
	lamp: Attachment,
	beam: SpotLight,
	glow: PointLight,
	aim: Vector3, -- world direction of the own beam
	root: BasePart,
	level: number,
	seed: number,
}

local player = Players.LocalPlayer
local rigs: { [Player]: Rig } = {}
local ticking: RBXScriptConnection? = nil
local eclipse = 0 -- 0..1, eased
local aimParams = RaycastParams.new()
aimParams.FilterType = Enum.RaycastFilterType.Exclude
aimParams.IgnoreWater = true

local Lantern = {}

local function piece(name: string, size: Vector3, color: Color3, material: Enum.Material): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Color = color
	part.Material = material
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Massless = true
	return part
end

-- A Motor6D, not a Weld: a new C0 on a Weld rebuilds the whole character, and one every frame (the sway) takes a
-- swimmer's lift away, so the head stays under water and the breath runs out.
local function join(a: BasePart, b: BasePart, offset: CFrame): Motor6D
	local joint = Instance.new("Motor6D")
	joint.Part0 = a
	joint.Part1 = b
	joint.C0 = offset
	joint.Parent = b
	return joint
end

local function build(owner: Player, root: BasePart): Rig
	local iron = Color3.fromRGB(58, 42, 28)
	local lamp = piece("LanternBase", Vector3.new(0.46, 0.1, 0.46), iron, Enum.Material.Metal)
	local flame = piece("LanternFlame", Vector3.new(0.18, 0.3, 0.18), WARM, Enum.Material.Neon)
	-- SmoothPlastic, not Glass: Glass hides the half-lit flame behind it
	local glass = piece("LanternGlass", Vector3.new(0.34, 0.42, 0.34), WARM, Enum.Material.SmoothPlastic)
	glass.Transparency = 0.75
	local parts = { lamp, flame, glass } :: { Instance }
	local hip = join(root, lamp, HIP)
	join(lamp, flame, CFrame.new(0, 0.22, 0))
	join(lamp, glass, CFrame.new(0, 0.26, 0))
	local function metal(size: Vector3, at: Vector3) -- 12 triangles each, 132 for the whole lamp
		local part = piece("LanternIron", size, iron, Enum.Material.Metal)
		join(lamp, part, CFrame.new(at))
		table.insert(parts, part)
	end
	metal(Vector3.new(0.4, 0.12, 0.4), Vector3.new(0, 0.53, 0)) -- cap
	for _, x in { -0.18, 0.18 } do
		for _, z in { -0.18, 0.18 } do
			metal(Vector3.new(0.05, 0.42, 0.05), Vector3.new(x, 0.26, z))
		end
	end
	for _, x in { -0.1, 0.1 } do
		metal(Vector3.new(0.04, 0.18, 0.04), Vector3.new(x, 0.67, 0))
	end
	metal(Vector3.new(0.24, 0.04, 0.04), Vector3.new(0, 0.77, 0)) -- the handle's grip

	local front = Instance.new("Attachment") -- ahead of the body, so it does not shade its own beam
	front.Name = "LanternLight"
	front.Position = Vector3.new(0, 0.2, -1.4)
	local beam = Instance.new("SpotLight")
	beam.Face = Enum.NormalId.Front
	beam.Color = WARM
	beam.Range = BEAM.range
	beam.Angle = BEAM.angle
	beam.Brightness = 0
	beam.Shadows = owner == player and player:GetAttribute("QualityTier") ~= "Performance"
	beam.Parent = front
	local glow = Instance.new("PointLight")
	glow.Color = WARM
	glow.Range = GLOW.range
	glow.Brightness = 0
	glow.Parent = front
	front.Parent = root

	for _, part in parts do
		part.Parent = root.Parent
	end
	table.insert(parts, front)
	if owner == player then
		aimParams.FilterDescendantsInstances = { root.Parent :: Instance }
	end
	return {
		parts = parts,
		joint = hip,
		flame = flame,
		lamp = front,
		beam = beam,
		glow = glow,
		aim = root.CFrame.LookVector,
		root = root,
		level = 0,
		seed = owner.UserId % 1000,
	}
end

local function drop(owner: Player)
	local rig = rigs[owner]
	if rig then
		rigs[owner] = nil
		for _, part in rig.parts do
			part:Destroy()
		end
	end
end

local function inCone(direction: Vector3, front: Vector3): Vector3
	local unit = direction.Unit
	local along = unit:Dot(front)
	if along >= math.cos(AIM_CONE) then
		return unit
	end
	local side = unit - front * along
	if side.Magnitude < 1e-3 then
		return front -- dead behind
	end
	return front * math.cos(AIM_CONE) + side.Unit * math.sin(AIM_CONE)
end

-- The look in first person; in third, what is under the cursor, or the middle of the screen without a mouse.
local function lookFrom(camera: Camera, rig: Rig): Vector3
	local view = camera.CFrame
	local head = (rig.root.Parent :: Instance):FindFirstChild("Head")
	if head and head:IsA("BasePart") and (view.Position - head.Position).Magnitude < FIRST_PERSON then
		return view.LookVector
	end
	local point = if UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse
		then UserInputService:GetMouseLocation()
		else camera.ViewportSize / 2
	local ray = camera:ViewportPointToRay(point.X, point.Y)
	local from = rig.lamp.WorldPosition
	local reach = ray.Direction * ((ray.Origin - from).Magnitude + BEAM.range)
	local hit = workspace:Raycast(ray.Origin, reach, aimParams)
	return (if hit then hit.Position else ray.Origin + reach) - from
end

local function aim(rig: Rig, camera: Camera, dt: number, now: number, still: boolean)
	local frame = rig.root.CFrame
	local ease = 1 - math.exp(-AIM_EASE * dt)
	rig.aim = inCone(rig.aim:Lerp(inCone(lookFrom(camera, rig), frame.LookVector), ease), frame.LookVector)
	local turn = CFrame.lookAlong(rig.lamp.Position, frame:VectorToObjectSpace(rig.aim))
	if not still then
		local sway = AIM_SWAY * math.min(1, rig.root.AssemblyLinearVelocity.Magnitude / 16)
		turn *= CFrame.Angles(math.sin(now * 7) * sway, math.sin(now * 3.5) * sway, 0)
	end
	rig.lamp.CFrame = turn
end

-- Whether the left hand has other work. Only reads what other systems already publish.
local function leftBusy(owner: Player, character: Model, carrying: { [number]: boolean }): boolean
	if owner:GetAttribute("Riding") == true or owner:GetAttribute("Surfing") ~= nil or carrying[owner.UserId] then
		return true
	end
	for _, name in { "Blocking", "Holding", "OnVine", "Crawling", "HeldFish" } do
		if character:GetAttribute(name) then
			return true
		end
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		local state = humanoid:GetState()
		if humanoid.Sit or state == Enum.HumanoidStateType.Climbing or state == Enum.HumanoidStateType.Swimming then
			return true
		end
	end
	if character:FindFirstChild(FishingConfig.TOOL_NAME) then
		return true
	end
	local _, weapon = Weapons.held(character)
	local set = weapon and WeaponAnims.SETS[weapon]
	return set ~= nil and (set.hold.twoHand ~= nil or not set.hold.leftFree)
end

-- Hangs the lamp upright from the left fist, or puts it on the hip. The one Motor6D moves; the body stays as it is.
local function carry(owner: Player, rig: Rig, carrying: { [number]: boolean }, now: number, still: boolean)
	local character = rig.root.Parent :: Model
	local arm = character:FindFirstChild("Left Arm")
	local pace = if still then 0 else math.min(1, rig.root.AssemblyLinearVelocity.Magnitude / 16)
	local sway = CFrame.Angles(math.sin(now * 7) * SWAY * pace, 0, math.sin(now * 3.5) * SWAY * pace)
	local hand = arm ~= nil and arm:IsA("BasePart") and not leftBusy(owner, character, carrying)
	local anchor = if hand then arm :: BasePart else rig.root
	if rig.joint.Part0 ~= anchor then
		rig.joint.Part0 = anchor
	end
	if hand then
		local grip = CFrame.new(anchor.CFrame:PointToWorldSpace(GRIP)) * rig.root.CFrame.Rotation
		rig.joint.C0 = anchor.CFrame:ToObjectSpace(grip * sway * HANG)
	else
		rig.joint.C0 = HIP * sway
	end
end

local function step(dt: number)
	local now = os.clock()
	local still = GuiService.ReducedMotionEnabled
	local sun = math.clamp((math.abs(Lighting.ClockTime - 12) - 5) / 2, DAYLIGHT, 1) -- full from 19:00 to 05:00
	local camera = workspace.CurrentCamera
	local dark = if (tonumber(workspace:GetAttribute("Eclipse")) or 0) > 0 then 1 else 0
	eclipse += math.clamp(dark - eclipse, -dt, dt)
	local carrying: { [number]: boolean } = {}
	for _, model in CollectionService:GetTagged(CivilianConfig.TAG) do
		local carrier = model:GetAttribute("Carrier")
		if type(carrier) == "number" then
			carrying[carrier] = true
		end
	end
	for owner, rig in rigs do
		local target = if owner:GetAttribute("IsLightOn") == true then 1 else 0
		rig.level += (target - rig.level) * math.min(1, dt * FADE)
		if rig.root:IsDescendantOf(workspace) and (target == 1 or rig.level > 0.02) then
			local waver = if still then 0 else math.noise(now * 5, rig.seed) * 2 * FLICKER
			local gloom = DepthConfig.gloomAt(rig.root.Position) -- full in the deep and underground, whatever the hour
			local light = rig.level * (1 + waver) * math.max(sun + (1 - sun) * gloom, eclipse)
			rig.beam.Brightness = math.lerp(BEAM.brightness, ECLIPSE_BEAM.brightness, eclipse) * light
			rig.beam.Range = math.lerp(BEAM.range, ECLIPSE_BEAM.range, eclipse)
			rig.beam.Angle = math.lerp(BEAM.angle, ECLIPSE_BEAM.angle, eclipse)
			rig.glow.Brightness = math.lerp(GLOW.brightness, ECLIPSE_GLOW.brightness, eclipse) * light
			rig.glow.Range = math.lerp(GLOW.range, ECLIPSE_GLOW.range, eclipse)
			rig.flame.Transparency = 1 - 0.95 * rig.level
			if camera and owner ~= player then
				local near = (camera.CFrame.Position - rig.root.Position).Magnitude <= FAR
				rig.beam.Enabled = near
				rig.glow.Enabled = near
			elseif camera and target == 1 then
				aim(rig, camera, dt, now, still)
			end
			carry(owner, rig, carrying, now, still)
		else
			drop(owner)
		end
	end
	if next(rigs) == nil and ticking then
		ticking:Disconnect()
		ticking = nil
	end
end

local function update(owner: Player)
	local rig = rigs[owner]
	local root = owner.Character and owner.Character:FindFirstChild("HumanoidRootPart")
	if owner:GetAttribute("IsLightOn") ~= true or not root or not root:IsA("BasePart") then
		return -- a lit rig fades out by itself
	end
	if rig and rig.root ~= root then
		drop(owner)
		rig = nil :: any
	end
	if not rig then
		rigs[owner] = build(owner, root)
		if owner == player then
			Sounds.play("LanternLight")
		end
	end
	ticking = ticking or RunService.Heartbeat:Connect(step)
end

local function watch(owner: Player)
	owner:GetAttributeChangedSignal("IsLightOn"):Connect(function()
		update(owner)
	end)
	owner.CharacterAdded:Connect(function(character)
		character:WaitForChild("HumanoidRootPart", 10) -- streamed in after the attribute
		update(owner)
	end)
	update(owner)
end

-- Once a session: the lantern is unlit at every spawn, and the first dark room does not say what helps.
local function hint()
	while true do
		task.wait(1)
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if
			root
			and root:IsA("BasePart")
			and player:GetAttribute("IsLightOn") ~= true
			and DepthConfig.gloomAt(root.Position) > DARK
		then
			local keys = UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse
			Banners.toast("Too dark?", if keys then "Light your lantern (L)" else "Light the lantern in your hotbar")
			return
		end
	end
end

function Lantern.toggle()
	if player:GetAttribute("IntroDone") == true then
		Net.fireServer("Lantern.Set", player:GetAttribute("IsLightOn") ~= true)
	end
end

function Lantern.start()
	local context = Instance.new("InputContext")
	context.Name = "Lantern"
	local action = Instance.new("InputAction")
	action.Name = "LanternToggle"
	action.Type = Enum.InputActionType.Bool
	action.Parent = context
	local binding = Instance.new("InputBinding")
	binding.KeyCode = Enum.KeyCode.L
	binding.Parent = action
	action.Pressed:Connect(function()
		if UserInputService:GetFocusedTextBox() == nil then
			Lantern.toggle()
		end
	end)
	context.Parent = ReplicatedStorage

	task.spawn(hint)
	Players.PlayerAdded:Connect(watch)
	Players.PlayerRemoving:Connect(drop)
	for _, owner in Players:GetPlayers() do
		task.spawn(watch, owner)
	end
end

return Lantern
