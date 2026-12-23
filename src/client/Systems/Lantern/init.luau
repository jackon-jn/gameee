--!strict
-- The starter lantern: L or its hotbar slot asks the server (Lantern.Set), and every player whose attribute "IsLightOn"
-- is true gets a small lamp on the hip, a warm beam ahead and a soft glow, drawn on each client. The light swells in,
-- flickers a little and fades out; one Heartbeat connection does it, only while a lantern is lit or fading.
-- Contract: docs/MVP-SPEC.md "Lantern".
local GuiService = game:GetService("GuiService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local DepthConfig = require(ReplicatedStorage.Shared.DepthConfig)
local Net = require(ReplicatedStorage.Shared.Net)
local Sounds = require(script.Parent.Parent.Sounds)

local WARM = Color3.fromRGB(255, 190, 110)
local BEAM = { brightness = 2.6, range = 48, angle = 75 }
local GLOW = { brightness = 0.7, range = 16 } -- more than this burns out the face in the Bag at night
local FADE = 5 -- how fast the light follows its switch, per second
local FLICKER = 0.12 -- share of the light that wavers
local SWAY = math.rad(7)
local DAYLIGHT = 0.3 -- share of the light left at noon, so skin does not burn out in the sun
local HIP = CFrame.new(0.6, -1.15, 0.78) -- back of the belt, clear of the hands and in the player's own view

type Rig = {
	parts: { Instance },
	weld: Weld,
	flame: BasePart,
	beam: SpotLight,
	glow: PointLight,
	root: BasePart,
	level: number,
	seed: number,
}

local player = Players.LocalPlayer
local rigs: { [Player]: Rig } = {}
local ticking: RBXScriptConnection? = nil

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

local function join(a: BasePart, b: BasePart, offset: CFrame): Weld
	local weld = Instance.new("Weld")
	weld.Part0 = a
	weld.Part1 = b
	weld.C0 = offset
	weld.Parent = b
	return weld
end

local function build(owner: Player, root: BasePart): Rig
	local iron = Color3.fromRGB(58, 42, 28)
	local lamp = piece("LanternBase", Vector3.new(0.46, 0.1, 0.46), iron, Enum.Material.Metal)
	local flame = piece("LanternFlame", Vector3.new(0.3, 0.42, 0.3), WARM, Enum.Material.Neon)
	local cap = piece("LanternCap", Vector3.new(0.4, 0.12, 0.4), iron, Enum.Material.Metal)
	local weld = join(root, lamp, HIP)
	join(lamp, flame, CFrame.new(0, 0.26, 0))
	join(lamp, cap, CFrame.new(0, 0.53, 0))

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

	local parts = { lamp, flame, cap, front } :: { Instance }
	for _, part in { lamp, flame, cap } do
		part.Parent = root.Parent
	end
	return {
		parts = parts,
		weld = weld,
		flame = flame,
		beam = beam,
		glow = glow,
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

local function step(dt: number)
	local now = os.clock()
	local still = GuiService.ReducedMotionEnabled
	local sun = math.clamp((math.abs(Lighting.ClockTime - 12) - 5) / 2, DAYLIGHT, 1) -- full from 19:00 to 05:00
	for owner, rig in rigs do
		local target = if owner:GetAttribute("IsLightOn") == true then 1 else 0
		rig.level += (target - rig.level) * math.min(1, dt * FADE)
		if rig.root:IsDescendantOf(workspace) and (target == 1 or rig.level > 0.02) then
			local waver = if still then 0 else math.noise(now * 5, rig.seed) * 2 * FLICKER
			local gloom = DepthConfig.gloomAt(rig.root.Position) -- full in the deep and underground, whatever the hour
			local light = rig.level * (1 + waver) * (sun + (1 - sun) * gloom)
			rig.beam.Brightness = BEAM.brightness * light
			rig.glow.Brightness = GLOW.brightness * light
			rig.flame.Transparency = 1 - 0.95 * rig.level
			if not still then
				local pace = math.min(1, rig.root.AssemblyLinearVelocity.Magnitude / 16)
				rig.weld.C0 = HIP * CFrame.Angles(math.sin(now * 7) * SWAY * pace, 0, math.sin(now * 3.5) * SWAY * pace)
			end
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

	Players.PlayerAdded:Connect(watch)
	Players.PlayerRemoving:Connect(drop)
	for _, owner in Players:GetPlayers() do
		task.spawn(watch, owner)
	end
end

return Lantern
