--!strict
-- Light movement effects that CharacterAnims fires for every character on this client (spec: docs/anims/move-fx.md):
-- footstep sounds by floor, soft dust puffs on sprint steps, jumps, landings and dashes, a splash on entering
-- water, and two thin wind lines from the torso while dashing. Particles follow the QualityTier attribute
-- (Performance: none); sounds always play. No Neon, no shadows, no network.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Sounds = require(script.Parent.Parent.Parent.Sounds)
local StepSounds = require(ReplicatedStorage.Shared.StepSounds)
local VisualDirection = require(ReplicatedStorage.Shared.VisualDirection)

local MoveFx = {}

-- Free Creator Store audio, each checked in Studio (IsReady, TimeLength). Added to Sounds.IDS only when the name is
-- free, so the owner of Sounds can take them over.
local IDS: { [string]: string } = {
	Crouch = "rbxassetid://3746956704", -- the pack's crouch sound
	GetUp = "rbxassetid://9113468907", -- ProSoundEffects "Body Bag Movement 4 (SFX)", 1.20 s
	HeartBeat = "rbxassetid://72495845036245", -- ghostfox_storm "heartbeat-sound", 5.04 s; out of stamina
	MoveBodyFall = "rbxassetid://9113469292", -- ProSoundEffects "Body Fall 1 (SFX)", 1.74 s
	MoveCloth1 = "rbxassetid://9113819689", -- ProSoundEffects "Cloth Flap 12 (SFX)", 0.59 s
	MoveCloth2 = "rbxassetid://9113820124", -- ProSoundEffects "Cloth Flap 20 (SFX)", 0.61 s
}
for _, kind in { StepSounds.step, StepSounds.land, StepSounds.jump } do
	for _, ids in kind.sounds do
		for _, id in ids do
			IDS[`Floor{id}`] = `rbxassetid://{id}`
		end
	end
end
for name, id in IDS do
	if Sounds.IDS[name] == nil then
		Sounds.IDS[name] = id
	end
end

local DUST_COLOR = Color3.fromRGB(214, 196, 160) -- warm light tan, reads in golden hour
local KICK_DARK = Color3.fromRGB(150, 138, 118)
local SOUND_RANGE = 70 -- studs; footsteps of far players fade to silence
local FX_RANGE = 160 -- studs from the camera; farther characters get no effects
local LOUDNESS = 0.6 -- the pack's footstep volumes times this, so they sit under the music and combat
local HARD_FALL = 40 -- studs/s, a drop of about 4 studs: bigger dust and a body thud
local OTHER_VOLUME = 0.6 -- other players' sounds, relative to your own
local RAY = 6

local player = Players.LocalPlayer
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.IgnoreWater = true

local dust: ParticleEmitter? = nil
local ripple: ParticleEmitter? = nil
local cloud: ParticleEmitter? = nil -- one big flat cloud under a hard landing
local burst: { { emitter: ParticleEmitter, count: number } } = {} -- the kick of a sprint start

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
	-- Textures and shapes from Arczi's pack (docs/CREDITS.md).
	cloud = emitter("MoveFxCloud", {
		Texture = "rbxassetid://9660494013",
		LightEmission = 1, -- its picture has a black background, which only disappears when added to the scene
		Color = ColorSequence.new(DUST_COLOR),
		Size = NumberSequence.new(0, 7.5),
		Transparency = NumberSequence.new(0.4, 1),
		Lifetime = NumberRange.new(0.5, 0.7),
		Speed = NumberRange.new(0.01),
		Orientation = Enum.ParticleOrientation.VelocityPerpendicular,
	})
	for i, kick in
		{
			{ texture = "9544354287", count = 5, speed = NumberRange.new(4, 14), color = DUST_COLOR },
			{ texture = "7216854921", count = 4, speed = NumberRange.new(3, 10), color = DUST_COLOR },
			{ texture = "9544354287", count = 5, speed = NumberRange.new(8, 22), color = KICK_DARK },
		}
	do
		burst[i] = {
			count = kick.count,
			emitter = emitter(`MoveFxKick{i}`, {
				Texture = `rbxassetid://{kick.texture}`,
				Color = ColorSequence.new(kick.color),
				Size = NumberSequence.new(0.6, 2.4),
				Transparency = NumberSequence.new(0.6, 1),
				Lifetime = NumberRange.new(0.3, 0.6),
				Speed = kick.speed,
				SpreadAngle = Vector2.new(80, 80),
				Drag = 6,
				Rotation = NumberRange.new(0, 360),
			}),
		}
	end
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

local function play(char: Model, name: string, at: Vector3, volume: number, speed: number?)
	local mine = char == player.Character
	Sounds.play(name, at, volume * (if mine then 1 else OTHER_VOLUME), SOUND_RANGE, speed)
end

-- One sound of `kind` for the floor, with the deep layer under your own character's.
local function floorSound(
	char: Model,
	kind: StepSounds.Kind,
	material: Enum.Material,
	at: Vector3,
	pace: number,
	pitch: number
)
	local ids = StepSounds.ids(kind, material.Name)
	play(char, `Floor{ids[math.random(#ids)]}`, at, kind.volume * pace * LOUDNESS, kind.pitch * pitch)
	if char == player.Character then
		local bass = kind.sounds.Bass
		play(char, `Floor{bass[math.random(#bass)]}`, at, kind.bass * math.max(pace - 0.5, 0.2) * LOUDNESS)
	end
end

local rightFoot = false

-- A foot strikes the ground; `sprint` is 0 (walk) to 1 (sprint). Faster feet are louder and higher, and the two feet
-- differ a little.
function MoveFx.step(char: Model, root: BasePart, sprint: number)
	if not near(root) then
		return
	end
	local hit = floor(char, root)
	if not hit then
		return
	end
	rightFoot = not rightFoot
	local v = root.AssemblyLinearVelocity
	local pace = StepSounds.pace(Vector3.new(v.X, 0, v.Z).Magnitude)
	local pitch = (0.95 + 0.1 * math.random()) * (0.5 + 0.5 * pace) * (if rightFoot then 1.05 else 0.95)
	floorSound(char, StepSounds.step, hit.Material, hit.Position, pace, pitch)
	if sprint > 0.5 then
		ensure()
		puff(dust, hit.Position, 1)
	end
end

-- A one-off body event: "jump", "sprint" (a sprint starts), "land" (k = fall speed), "dash", "flip", "ledge", "wall" (a wall
-- run starts), "slide" (a slide starts), "slidedust", "skid" (a sprint stops), "wallstep", "climb" or "swim" (entering water).
function MoveFx.event(char: Model, root: BasePart, kind: string, k: number?)
	if not near(root) then
		return
	end
	ensure()
	local hit = if kind == "swim" then nil else floor(char, root)
	local at = if hit then hit.Position else root.Position - Vector3.new(0, 3, 0)
	if kind == "jump" then
		play(char, "MoveCloth1", root.Position, 0.15)
		if hit then
			floorSound(char, StepSounds.jump, hit.Material, at, 1, 1)
		end
		puff(dust, at, 3)
	elseif kind == "sprint" then
		for _, kick in burst do
			puff(kick.emitter, at, kick.count)
		end
	elseif kind == "slide" or kind == "skid" then
		local hard = kind == "slide"
		if hit then
			floorSound(char, StepSounds.jump, hit.Material, at, if hard then 1.2 else 0.9, 0.9)
			puff(dust, at, if hard then 5 else 3)
		end
		play(char, "MoveCloth2", root.Position, if hard then 0.3 else 0.12)
	elseif kind == "slidedust" then
		if hit then
			puff(dust, at + root.AssemblyLinearVelocity * 0.03, 1)
		end
	elseif kind == "land" then
		local fall = k or 0
		local w = math.clamp((fall - 20) / 50, 0, 1)
		if hit then
			floorSound(char, StepSounds.land, hit.Material, at, 0.7 + 0.5 * w, 1)
		end
		if fall > HARD_FALL then
			play(char, "MoveBodyFall", at, 0.15 + 0.35 * w, 1.1 - 0.3 * w)
			puff(cloud, at, 1)
		end
		puff(dust, at, 2 + math.round(6 * w))
	elseif kind == "dash" then
		if hit then
			puff(dust, at, 5)
		end
	elseif kind == "flip" or kind == "wall" then
		play(char, "MoveCloth2", root.Position, 0.25)
	elseif kind == "ledge" then
		play(char, "MoveCloth1", root.Position, 0.3)
		if hit then
			floorSound(char, StepSounds.step, hit.Material, at, 0.8, 1)
		end
	elseif kind == "wallstep" then
		floorSound(char, StepSounds.step, Enum.Material.Slate, root.Position, 0.8, 1)
	elseif kind == "climb" then
		play(char, "MoveCloth1", root.Position, 0.1)
	elseif kind == "swim" then
		play(char, "Splash", root.Position, 0.35)
		-- Water surface: the root sits about at it when the Swimming state starts.
		puff(ripple, root.Position, 1)
	end
end

-- Thin wind lines on each side of the torso while dashing; made once per character, then toggled.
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
