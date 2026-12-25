--!strict
-- Light movement effects that CharacterAnims fires for every character on this client (spec: docs/anims/move-fx.md):
-- footstep sounds by floor, soft dust puffs on sprint steps, jumps, landings and dashes, a splash on entering
-- water, and one clean white puff of air for the dash and the double jump. Dust follows the QualityTier attribute
-- (Performance: none); sounds and the white puff always show.
-- No shadows, no network.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Client = script.Parent.Parent.Parent
local Sounds = require(Client.Sounds)
local StepSounds = require(ReplicatedStorage.Shared.StepSounds)
local VisualDirection = require(ReplicatedStorage.Shared.VisualDirection)

local MoveFx = {}

-- Free Creator Store audio, each checked in Studio (IsReady, TimeLength). Added to Sounds.IDS only when the name is
-- free, so the owner of Sounds can take them over.
local IDS: { [string]: string } = {
	Crouch = "rbxassetid://9113819689", -- ProSoundEffects "Cloth Flap 12 (SFX)", 0.59 s
	GetUp = "rbxassetid://9113468907", -- ProSoundEffects "Body Bag Movement 4 (SFX)", 1.20 s
	HeartBeat = "rbxassetid://9114555699", -- ProSoundEffects "Gasp Trouble Breathing 3 (SFX)"; out of stamina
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
local DASH_PUFFS = 5 -- puffs along one dash (0.22 s)
local DASH_PUFF_GAP = 0.04

local player = Players.LocalPlayer
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.IgnoreWater = true

local dust: ParticleEmitter? = nil
local ripple: ParticleEmitter? = nil
local air: ParticleEmitter? = nil -- the white puff of a dash and a double jump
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
	air = emitter("MoveFxAir", {
		Texture = "rbxasset://textures/particles/smoke_main.dds",
		LightEmission = 0.4, -- white, not grey, in the shade
		LightInfluence = 0.25,
		Color = ColorSequence.new(Color3.new(1, 1, 1)),
		Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.8),
			NumberSequenceKeypoint.new(0.3, 1.8),
			NumberSequenceKeypoint.new(1, 2.6),
		}),
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.15),
			NumberSequenceKeypoint.new(0.5, 0.45),
			NumberSequenceKeypoint.new(1, 1),
		}),
		EmissionDirection = Enum.NormalId.Front,
		Lifetime = NumberRange.new(0.35, 0.6),
		Speed = NumberRange.new(5, 24),
		Drag = 6,
		RotSpeed = NumberRange.new(-60, 60),
		Rotation = NumberRange.new(0, 360),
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

local function play(char: Model, name: string, at: Vector3, volume: number, speed: number?, start: number?)
	local mine = char == player.Character
	Sounds.play(name, at, volume * (if mine then 1 else OTHER_VOLUME), SOUND_RANGE, speed, start)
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
	local id = ids[math.random(#ids)]
	local clip = StepSounds.CLIPS[id]
	local gain = if clip then clip.gain else 1
	play(char, `Floor{id}`, at, kind.volume * pace * LOUDNESS * gain, kind.pitch * pitch, clip and clip.skip)
	if char == player.Character and StepSounds.THUD[StepSounds.set(material.Name)] then
		local bass = kind.sounds.Bass
		play(char, `Floor{bass[math.random(#bass)]}`, at, kind.bass * math.max(pace - 0.5, 0.2) * LOUDNESS)
	end
end

-- The way a body travels over the ground.
local function heading(root: BasePart): Vector3
	local v = root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)
	return if v.Magnitude > 1 then v.Unit else root.CFrame.LookVector
end

-- Clean white air pushed out by a dash or a double jump: a few soft clouds that fly along `way`, stop and
-- fade. It is the only sign of the move, so it shows on every quality tier.
local function airPuff(at: Vector3, way: Vector3, spread: number, count: number)
	local e = air
	if e then
		(e.Parent :: Attachment).WorldCFrame = CFrame.lookAlong(at, way)
		e.SpreadAngle = Vector2.new(spread, spread)
		e:Emit(count)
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

-- A one-off body event: "jump", "sprint" (a sprint starts), "land" (k = fall speed), "dash", "flip" (a double jump),
-- "ledge", "wall" (a wall run starts), "slide" (a slide starts), "slidedust", "wallstep", "climb" or "swim" (entering
-- water).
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
	elseif kind == "slide" then
		if hit then
			floorSound(char, StepSounds.jump, hit.Material, at, 1.2, 0.9)
			puff(dust, at, 5)
		end
		play(char, "MoveCloth2", root.Position, 0.3)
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
		task.spawn(function()
			for i = 1, DASH_PUFFS do
				if not root.Parent then
					return
				end
				-- The push-off is the big one, the rest trail behind the feet and keep the puff in the camera's view.
				airPuff(root.Position - Vector3.new(0, 1.6, 0), -heading(root), 45, if i == 1 then 8 else 3)
				task.wait(DASH_PUFF_GAP)
			end
		end)
	elseif kind == "flip" or kind == "wall" then
		play(char, "MoveCloth2", root.Position, 0.25)
		if kind == "flip" then
			airPuff(root.Position - Vector3.new(0, 2.8, 0), -Vector3.yAxis, 85, 10)
		end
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

return MoveFx
