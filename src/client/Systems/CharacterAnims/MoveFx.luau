--!strict
-- Light movement effects that CharacterAnims fires for every character on this client (spec: docs/anims/move-fx.md):
-- footstep sounds by floor, soft dust puffs on sprint steps, jumps, landings, rolls and dashes, a splash on entering
-- water, and two thin wind lines from the torso while dashing or gliding. Particles follow the QualityTier attribute
-- (Performance: none); sounds always play. No Neon, no shadows, no network.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Sounds = require(script.Parent.Parent.Parent.Sounds)
local VisualDirection = require(ReplicatedStorage.Shared.VisualDirection)

local MoveFx = {}

-- Free Creator Store audio, each checked in Studio (IsReady, TimeLength). Added to Sounds.IDS only when the name is
-- free, so the owner of Sounds can take them over.
local IDS: { [string]: string } = {
	MoveStepGround1 = "rbxassetid://111340116520328", -- YuvoNet "Ground Footstep 1", 0.67 s
	MoveStepGround2 = "rbxassetid://139406838352611", -- YuvoNet "Ground Footstep 2", 1.08 s
	MoveStepGround3 = "rbxassetid://115839208850044", -- YuvoNet "Ground Footstep 4", 0.79 s
	MoveStepStone1 = "rbxassetid://133325104274958", -- YuvoNet "Stone Footstep 1", 0.50 s
	MoveStepStone2 = "rbxassetid://93803555891980", -- YuvoNet "Stone Footstep 2", 0.50 s
	MoveStepStone3 = "rbxassetid://85682518019906", -- YuvoNet "Stone Footstep 3", 0.48 s
	MoveStepStone4 = "rbxassetid://80346333847986", -- YuvoNet "Stone Footstep 4", 0.41 s
	MoveBodyFall = "rbxassetid://9113469292", -- ProSoundEffects "Body Fall 1 (SFX)", 1.74 s
	MoveCloth1 = "rbxassetid://9113819689", -- ProSoundEffects "Cloth Flap 12 (SFX)", 0.59 s
	MoveCloth2 = "rbxassetid://9113820124", -- ProSoundEffects "Cloth Flap 20 (SFX)", 0.61 s
}
for name, id in IDS do
	if Sounds.IDS[name] == nil then
		Sounds.IDS[name] = id
	end
end

local SOFT = { -- floors that sound like earth; everything else sounds like stone
	[Enum.Material.Grass] = true,
	[Enum.Material.LeafyGrass] = true,
	[Enum.Material.Ground] = true,
	[Enum.Material.Mud] = true,
	[Enum.Material.Sand] = true,
	[Enum.Material.Snow] = true,
	[Enum.Material.Fabric] = true,
	[Enum.Material.Wood] = true,
	[Enum.Material.WoodPlanks] = true,
}
local DUST_COLOR = Color3.fromRGB(214, 196, 160) -- warm light tan, reads in golden hour
local SOUND_RANGE = 70 -- studs; footsteps of far players fade to silence
local FX_RANGE = 160 -- studs from the camera; farther characters get no effects
local OTHER_VOLUME = 0.6 -- other players' sounds, relative to your own
local RAY = 6

local player = Players.LocalPlayer
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.IgnoreWater = true

local dust: ParticleEmitter? = nil
local ripple: ParticleEmitter? = nil

local function emitter(name: string, props: { [string]: any }): ParticleEmitter
	local a = Instance.new("Attachment")
	a.Name = name
	a.Parent = workspace.Terrain
	local e = Instance.new("ParticleEmitter")
	e.Rate = 0
	e.LightEmission = 0
	e.LightInfluence = 1
	for k, v in props do
		(e :: any)[k] = v
	end
	e.Parent = a
	return e
end

-- One emitter per kind: Emit spawns at the attachment's current spot and the particles stay in world space, so the
-- same emitter serves every character.
local function ensure()
	if dust then
		return
	end
	dust = emitter("MoveFxDust", {
		Texture = "rbxasset://textures/particles/smoke_main.dds",
		Color = ColorSequence.new(DUST_COLOR),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 2) }),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(1, 1) }),
		Lifetime = NumberRange.new(0.45, 0.8),
		Speed = NumberRange.new(3, 7),
		SpreadAngle = Vector2.new(85, 85),
		Drag = 5,
		Acceleration = Vector3.new(0, 1.5, 0),
		RotSpeed = NumberRange.new(-60, 60),
		Rotation = NumberRange.new(0, 360),
	})
	ripple = emitter("MoveFxRipple", {
		Texture = "rbxasset://textures/particles/explosion01_shockwave_main.dds",
		Color = ColorSequence.new(Color3.fromRGB(225, 236, 240)),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 5) }),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.7), NumberSequenceKeypoint.new(1, 1) }),
		Lifetime = NumberRange.new(0.7, 0.9),
		Speed = NumberRange.new(0.01),
		Orientation = Enum.ParticleOrientation.VelocityPerpendicular,
	})
end

local function particleScale(): number
	local tier = VisualDirection.TIERS[player:GetAttribute("QualityTier") :: string]
	if not tier then
		return 1
	end
	-- Balanced keeps most of the dust: it is a handful of particles, not the ambient motes this scale was made for.
	return if tier.motes <= 0 then 0 else math.max(tier.motes, 0.75)
end

local function puff(e: ParticleEmitter?, at: Vector3, count: number)
	local n = math.round(count * particleScale())
	if e == nil or n <= 0 then
		return
	end
	(e.Parent :: Attachment).WorldPosition = at
	e:Emit(n)
end

-- Floor under the character: hit point and material, or nil in the air.
local function floor(char: Model, root: BasePart): RaycastResult?
	params.FilterDescendantsInstances = { char }
	return workspace:Raycast(root.Position, Vector3.new(0, -RAY, 0), params)
end

local function near(root: BasePart): boolean
	local cam = workspace.CurrentCamera
	return cam ~= nil and (cam.CFrame.Position - root.Position).Magnitude <= FX_RANGE
end

local function play(char: Model, name: string, at: Vector3, volume: number)
	local mine = char == player.Character
	Sounds.play(name, at, volume * (if mine then 1 else OTHER_VOLUME), SOUND_RANGE)
end

local stepCount = 0
local function stepSound(material: Enum.Material): string
	stepCount += 1
	if SOFT[material] then
		return `MoveStepGround{stepCount % 3 + 1}`
	end
	return `MoveStepStone{stepCount % 4 + 1}`
end

-- A foot strikes the ground; `sprint` is 0 (walk) to 1 (sprint).
function MoveFx.step(char: Model, root: BasePart, sprint: number)
	if not near(root) then
		return
	end
	local hit = floor(char, root)
	if not hit then
		return
	end
	play(char, stepSound(hit.Material), hit.Position, 0.18 + 0.17 * sprint)
	if sprint > 0.5 then
		ensure()
		puff(dust, hit.Position, 1)
	end
end

-- A one-off body event: "jump", "land" (k = fall speed), "roll", "dash", "flip", "vault", "ledge", "wall" (a wall
-- run starts), "wallstep", "climb" or "swim" (entering water).
function MoveFx.event(char: Model, root: BasePart, kind: string, k: number?)
	if not near(root) then
		return
	end
	ensure()
	local hit = if kind == "swim" then nil else floor(char, root)
	local at = if hit then hit.Position else root.Position - Vector3.new(0, 3, 0)
	if kind == "jump" then
		play(char, "MoveCloth1", root.Position, 0.15)
		puff(dust, at, 3)
	elseif kind == "land" then
		local fall = k or 0
		local w = math.clamp((fall - 20) / 50, 0, 1)
		if hit then
			play(char, stepSound(hit.Material), at, 0.3 + 0.25 * w)
		end
		if w > 0.6 then
			play(char, "MoveBodyFall", at, 0.25 * w)
		end
		puff(dust, at, 2 + math.round(6 * w))
	elseif kind == "roll" then
		play(char, "MoveBodyFall", at, 0.35)
		play(char, "MoveCloth2", root.Position, 0.3)
		puff(dust, at, 9)
	elseif kind == "dash" then
		if hit then
			puff(dust, at, 5)
		end
	elseif kind == "flip" then
		play(char, "MoveCloth2", root.Position, 0.25)
	elseif kind == "vault" or kind == "ledge" then
		play(char, "MoveCloth1", root.Position, 0.3)
		if hit then
			play(char, stepSound(hit.Material), at, 0.25)
		end
	elseif kind == "wall" then
		play(char, "MoveCloth2", root.Position, 0.25)
	elseif kind == "wallstep" then
		play(char, stepSound(Enum.Material.Slate), root.Position, 0.22)
	elseif kind == "climb" then
		play(char, "MoveCloth1", root.Position, 0.1)
	elseif kind == "swim" then
		play(char, "Splash", root.Position, 0.35)
		-- Water surface: the root sits about at it when the Swimming state starts.
		puff(ripple, root.Position, 1)
	end
end

-- Thin wind lines on each side of the torso while dashing or gliding; made once per character, then toggled.
function MoveFx.wind(char: Model, on: boolean)
	local torso = char:FindFirstChild("Torso")
	if not torso or not torso:IsA("BasePart") then
		return
	end
	local trails: Instance? = torso:FindFirstChild("MoveFxWind")
	if trails == nil then
		if not on then
			return
		end
		local folder = Instance.new("Folder")
		folder.Name = "MoveFxWind"
		for _, side in { -1, 1 } do
			local a0 = Instance.new("Attachment")
			a0.Position = Vector3.new(1.15 * side, 0.7, 0.3)
			a0.Parent = torso
			local a1 = Instance.new("Attachment")
			a1.Position = Vector3.new(1.15 * side, 0.6, 0.3)
			a1.Parent = torso
			local t = Instance.new("Trail")
			t.Attachment0, t.Attachment1 = a0, a1
			t.Lifetime = 0.22
			t.MinLength = 0.2
			t.FaceCamera = true
			t.LightEmission = 0.3
			t.Color = ColorSequence.new(Color3.fromRGB(255, 248, 232))
			t.Transparency =
				NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(1, 1) })
			t.WidthScale = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 0) })
			t.Enabled = false
			t.Parent = folder
		end
		folder.Parent = torso
		trails = folder
	end
	local show = on and particleScale() > 0
	for _, t in (trails :: Instance):GetChildren() do
		if t:IsA("Trail") and t.Enabled ~= show then
			t.Enabled = show
		end
	end
end

return MoveFx
