--!strict
-- The ways into the sky isles and the underworld, client only: the updrafts that carry this player's own character,
-- the slow fall home, the fade over the underworld's door, and the underworld's light (a step in Ambience's order,
-- docs/MVP-SPEC.md "Environment by layer"). The door itself is the server's (LandmarkPortals). Numbers: shared/Realms.
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Realms)
local Palettes = require(script.Parent.Ambience.Palettes)
local Sounds = require(script.Parent.Parent.Sounds)
local Theme = require(script.Parent.Parent.Theme)

local WARM = Color3.fromRGB(255, 236, 196)
local SECTION = 2000 -- longest cylinder; a part stops at 2048
local GUST_SECONDS = 3
local FADE_IN, FADE_OUT = 0.2, 0.9
local LONGEST_FADE = 7 -- the server gives streaming 5 seconds

local player = Players.LocalPlayer

local Realms = {}

local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

-- Dark smoke against strong fire: the braziers and the lava do the lighting.
local EMBER = {
	ambient = rgb(62, 38, 36),
	outdoor = rgb(50, 30, 30),
	brightness = 0.4,
	exposure = 0.05,
	density = 0.42,
	haze = 1.8,
	atmoColor = rgb(104, 44, 32),
	decay = rgb(56, 18, 14),
	glare = 0,
	tint = rgb(255, 230, 218),
	saturation = 0.05,
	contrast = 0.12,
	rays = 0,
	motes = 0,
}

-- Called by Ambience with its finished look. Returns the look and the share of the sky's fill light left, 0 to 1.
function Realms.step(look: Palettes.Look, eye: Vector3): (Palettes.Look, number)
	local share = Config.underworldShare(eye)
	if share == 0 then
		return look, 1
	end
	local under: any = table.clone(look)
	for key, value in EMBER :: any do
		under[key] = value
	end
	return Palettes.lerp(look, under, share), 1 + (Config.UNDERWORLD.skyFill - 1) * share
end

local function scenery(name: string, parent: Instance): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
	part.CastShadow = false
	part.Parent = parent
	return part
end

local function motes(parent: BasePart, rate: number, speed: number): ParticleEmitter
	local emitter = Instance.new("ParticleEmitter")
	emitter.Rate = rate
	emitter.Speed = NumberRange.new(speed * 0.6, speed)
	emitter.EmissionDirection = Enum.NormalId.Top
	emitter.SpreadAngle = Vector2.new(4, 4)
	emitter.Lifetime = NumberRange.new(1.5, 3)
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.2, 0.7),
		NumberSequenceKeypoint.new(1, 0),
	})
	emitter.Color = ColorSequence.new(WARM)
	emitter.LightEmission = 0.6
	emitter.Parent = parent
	return emitter
end

-- A pale column of light, wide and faint with a thinner core, and dust rising from its foot.
local function drawLift(lift: Config.Lift, parent: Instance)
	local tall = lift.hover - lift.base
	for _, layer in { { width = 2, clear = 0.93 }, { width = 0.9, clear = 0.9 } } do
		for i = 0, math.ceil(tall / SECTION) - 1 do
			local long = math.min(SECTION, tall - i * SECTION)
			local tube = scenery("Column", parent)
			tube.Shape = Enum.PartType.Cylinder
			tube.Material = Enum.Material.Neon
			tube.Color = WARM
			tube.Transparency = layer.clear
			tube.Size = Vector3.new(long, lift.radius * layer.width, lift.radius * layer.width)
			tube.CFrame = CFrame.new(lift.at.X, lift.base + i * SECTION + long / 2, lift.at.Y)
				* CFrame.Angles(0, 0, math.pi / 2)
		end
	end
	local foot = scenery("Foot", parent)
	foot.Transparency = 1
	foot.Size = Vector3.new(lift.radius * 1.6, 1, lift.radius * 1.6)
	foot.CFrame = CFrame.new(lift.at.X, lift.base + 1, lift.at.Y)
	motes(foot, lift.radius * 1.5, 18)
end

local function groundUnder(character: Model, root: BasePart): number?
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = { character }
	local hit = Workspace:Raycast(root.Position, Vector3.new(0, -Config.FALL_LOOK, 0), params)
	return if hit then hit.Distance else nil
end

local function rideLoop(home: Instance)
	-- dust ahead of the rider, so the climb reads as speed in empty sky
	local trail = scenery("RiderDust", home)
	trail.Transparency = 1
	trail.Size = Vector3.new(40, 1, 40)
	local dust = motes(trail, 60, 2)
	dust.Enabled = false
	local soft = false -- falls slowly from the first ride until the next landing on the ground
	local lastGust = 0
	local lastDt = 0
	RunService.Heartbeat:Connect(function(dt)
		local frame = math.min(math.max(dt, lastDt), 0.1) -- the longer of two frames: a stutter must not drop the rider
		lastDt = dt
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if not (character and root and root:IsA("BasePart") and humanoid) then
			dust.Enabled = false
			soft = false
			return
		end
		if root.Anchored or humanoid.Health <= 0 then
			dust.Enabled = false
			return
		end
		local at = root.Position
		local lift = Config.liftAt(at)
		if lift then
			soft = true
			local sink = workspace.Gravity * frame / 2
			root.AssemblyLinearVelocity = Config.ride(lift, at, root.AssemblyLinearVelocity, sink)
			local climb = root.AssemblyLinearVelocity.Y
			if humanoid:GetState() ~= Enum.HumanoidStateType.Freefall and climb > 10 then
				humanoid:ChangeState(Enum.HumanoidStateType.Freefall) -- or its feet hold it to the ground
			end
			if climb > 30 and os.clock() - lastGust > GUST_SECONDS then
				lastGust = os.clock()
				Sounds.play("WindGust", root)
			end
			dust.Enabled = climb > 80
			trail.CFrame = CFrame.new(at + Vector3.new(0, 40, 0))
			return
		end
		dust.Enabled = false
		if not soft then
			return
		end
		local v = root.AssemblyLinearVelocity
		if humanoid.FloorMaterial ~= Enum.Material.Air or humanoid:GetState() == Enum.HumanoidStateType.Swimming then
			soft = at.Y > Config.ISLES[1].y - 100 -- still up there: the way home is still a jump
		elseif v.Y < 0 then
			local cap = Config.fallCap(at.Y, groundUnder(character, root))
			if v.Y < -cap then
				root.AssemblyLinearVelocity = Vector3.new(v.X, -cap, v.Z)
			end
		end
	end)
end

-- Black while the server moves the player through the underworld's door and streams the other side in.
local function fadeDoor()
	local screen = Theme.screen("RealmFade", 90)
	screen.IgnoreGuiInset = true
	local sheet = Instance.new("Frame")
	sheet.Size = UDim2.fromScale(1, 1)
	sheet.BackgroundColor3 = rgb(8, 4, 4)
	sheet.BackgroundTransparency = 1
	sheet.BorderSizePixel = 0
	sheet.Parent = screen
	local busy = false
	ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt)
		local door = prompt.Parent
		if busy or not door or door:GetAttribute("LandmarkId") ~= Config.UNDERWORLD.portal then
			return
		end
		busy = true
		TweenService:Create(sheet, TweenInfo.new(FADE_IN), { BackgroundTransparency = 0 }):Play()
		local began = os.clock()
		task.wait(0.8) -- the server's hold has replicated by now, or it refused and nothing will move
		while os.clock() - began < LONGEST_FADE do
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
			if not (root and root:IsA("BasePart") and root.Anchored) then
				break
			end
			task.wait(0.1)
		end
		TweenService:Create(sheet, TweenInfo.new(FADE_OUT), { BackgroundTransparency = 1 }):Play()
		task.wait(FADE_OUT)
		busy = false
	end)
end

function Realms.start()
	local home = Instance.new("Folder")
	home.Name = "RealmLifts"
	home.Parent = Workspace
	for _, lift in Config.LIFTS do
		drawLift(lift, home)
	end
	rideLoop(home)
	fadeDoor()
end

return Realms
