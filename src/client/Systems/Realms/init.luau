--!strict
-- The ways into the sky isles and the underworld, client only: the updrafts that carry this player's own character,
-- the slow fall home, the fade over the underworld's door, the underworld's light (a step in Ambience's order,
-- docs/MVP-SPEC.md "Environment by layer") and what floats in the air there (Air). The door itself is the server's
-- (LandmarkPortals). Numbers: shared/Realms.
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local CaveLayout = require(ReplicatedStorage.Shared.CaveLayout)
local Config = require(ReplicatedStorage.Shared.Realms)
local Air = require(script.Air)
local Palettes = require(script.Parent.Ambience.Palettes)
local Sounds = require(script.Parent.Parent.Sounds)
local Theme = require(script.Parent.Parent.Theme)

local WARM = Color3.fromRGB(255, 236, 196)
local SHAFT = Color3.fromRGB(214, 160, 96) -- the updraft's column: pale tones read as a white pole from afar
local SHAFT_TOP = 0.35 -- its width at the top, as a share of the foot's
local SHAFT_CLEAR = 0.985 -- its transparency at the top
local SECTION = 1000 -- studs per step of the column
local GUST_SECONDS = 3
local FADE_IN, FADE_OUT = 0.2, 0.9
local LONGEST_FADE = 7 -- the server gives streaming 5 seconds

local player = Players.LocalPlayer

local Realms = {}

local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

-- Wine-red haze behind dark rock: the haze is lighter than the rock, so pillars and the keep read as shapes, and it is
-- not the Starlight Abyss's violet. Its air is classic fog, not the Atmosphere: an Atmosphere scatters the open sky's
-- blue into its haze even down here. Ambience takes the Atmosphere out while the camera is inside, which turns FOG on.
local EMBER = {
	ambient = rgb(132, 112, 140),
	outdoor = rgb(132, 112, 140),
	brightness = 0.4,
	exposure = 0.3,
	tint = rgb(248, 236, 250),
	saturation = -0.1,
	contrast = 0,
	rays = 0,
	motes = 0,
}
Realms.FOG = { color = rgb(124, 58, 78), from = 60, to = 1250 }

-- The isles' warm bounce light: marble and gold in any hour's light, night included.
local HALCYON = { ambient = rgb(176, 158, 132), outdoor = rgb(196, 176, 146), blend = 0.55, exposure = 0.12 }

-- Under the ground in a cave or a mine (shared/CaveLayout): dim enough to want a lantern, never black.
-- One look for each level, top first, so a player can tell by the colour how deep they are.
local CAVES: { [string]: { { [string]: any } } } = {
	cave = {
		{ ambient = rgb(84, 104, 92), tint = rgb(226, 242, 230), atmoColor = rgb(42, 60, 52), decay = rgb(20, 30, 26) },
		{
			ambient = rgb(70, 100, 108),
			tint = rgb(214, 238, 242),
			atmoColor = rgb(32, 56, 62),
			decay = rgb(14, 28, 32),
		},
		{ ambient = rgb(84, 84, 122), tint = rgb(226, 226, 250), atmoColor = rgb(42, 42, 70), decay = rgb(20, 20, 36) },
	},
	mine = {
		{ ambient = rgb(100, 90, 78), tint = rgb(248, 240, 226), atmoColor = rgb(58, 50, 42), decay = rgb(30, 25, 20) },
		{ ambient = rgb(90, 90, 92), tint = rgb(238, 238, 240), atmoColor = rgb(48, 48, 50), decay = rgb(24, 24, 26) },
		{ ambient = rgb(78, 92, 116), tint = rgb(220, 232, 250), atmoColor = rgb(36, 46, 64), decay = rgb(16, 22, 34) },
	},
}
for _, levels in CAVES do
	for _, dark in levels do
		dark.outdoor = dark.ambient
		dark.brightness, dark.exposure, dark.saturation, dark.contrast = 0.4, 0, -0.05, 0.05
		dark.density, dark.haze, dark.glare, dark.rays, dark.motes = 0.3, 1, 0, 0, 10
	end
end
local EYE = 10 -- studs over a floor within which the camera still counts as standing on it
local CAVE_FILL = 0.5 -- of the sky's fill light; any less and Ambience swaps the Atmosphere for the underworld's fog

local function blend(look: Palettes.Look, change: { [string]: any }, share: number): Palettes.Look
	local to: any = table.clone(look)
	for key, value in change do
		to[key] = value
	end
	return Palettes.lerp(look, to, share)
end

-- Called by Ambience with its finished look, the embers per second over the volcano and WeatherConfig.particleScale.
-- Returns the look and the share of the sky's fill light left, 0 to 1.
function Realms.step(look: Palettes.Look, eye: Vector3, embers: number, particleScale: number): (Palettes.Look, number)
	local warm, share = Config.halcyonShare(eye), Config.underworldShare(eye)
	Air.step(eye, embers, warm, share, particleScale)
	if warm > 0 then
		local lit = blend(look, { ambient = HALCYON.ambient, outdoor = HALCYON.outdoor }, HALCYON.blend * warm)
		lit.exposure += HALCYON.exposure * warm
		return lit, 1
	end
	local cave = CaveLayout.caveAt(eye)
	if cave then
		local gloom = CaveLayout.gloomAt(eye)
		local looks = CAVES[cave.kind]
		local lit = blend(look, looks[1], gloom)
		for level = 2, #looks do -- the ramp down fades into the next level's look
			local above, floor = cave.rooms[level - 1].at.Y, cave.rooms[level].at.Y
			lit = blend(lit, looks[level], gloom * math.clamp((above + EYE - eye.Y) / (above - floor), 0, 1))
		end
		return lit, 1 + (CAVE_FILL - 1) * gloom
	end
	if share == 0 then
		return look, 1
	end
	return blend(look, EMBER, share), 1 + (Config.UNDERWORLD.skyFill - 1) * share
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

-- A soft amber column, wide and faint with a thinner core, that narrows and pales toward the top, and dust rising from
-- its foot.
local function drawLift(lift: Config.Lift, parent: Instance)
	local tall = lift.hover - lift.base
	local steps = math.max(4, math.ceil(tall / SECTION))
	local long = tall / steps
	for _, layer in { { width = 2, clear = 0.955 }, { width = 0.9, clear = 0.93 } } do
		for i = 0, steps - 1 do
			local up = i / (steps - 1)
			local wide = lift.radius * layer.width * (1 + (SHAFT_TOP - 1) * up)
			local tube = scenery("Column", parent)
			tube.Shape = Enum.PartType.Cylinder
			tube.Material = Enum.Material.Neon
			tube.Color = SHAFT
			tube.Transparency = layer.clear + (SHAFT_CLEAR - layer.clear) * up
			tube.Size = Vector3.new(long, wide, wide)
			tube.CFrame = CFrame.new(lift.at.X, lift.base + (i + 0.5) * long, lift.at.Y)
				* CFrame.Angles(0, 0, math.pi / 2)
		end
	end
	local foot = scenery("Foot", parent)
	foot.Transparency = 1
	foot.Size = Vector3.new(lift.radius * 1.6, 1, lift.radius * 1.6)
	foot.CFrame = CFrame.new(lift.at.X, lift.base + 1, lift.at.Y)
	motes(foot, lift.radius * 1.5, 18)
	foot:AddTag("StandingFx") -- Rays thins it out on a phone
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
	trail:AddTag("StandingFx")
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
