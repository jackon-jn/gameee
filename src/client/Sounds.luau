--!strict
-- Client sound helper: plays one named sound, in 3D at a part or a position, or in 2D, with the Audio API.

local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AudioMix = require(ReplicatedStorage.Shared.AudioMix)

local Sounds = {}

-- Asset ids ("rbxassetid://..."), each proven in Studio (IsReady, TimeLength). A name with an empty id plays nothing.
Sounds.IDS = {
	Anvil = "rbxassetid://9113133597", -- ProSoundEffects "Anvil Hits Ringing Metal Clinks Blacksmith 6", 0.75 s
	AnvilMiss = "rbxassetid://9125362690", -- ProSoundEffects "Anvil Hits Ringing Metal Clinks Some Muted 3", 1.09 s
	Reveal = "rbxassetid://9125646918", -- ProSoundEffects "Magic Whooshes Pass Bys Metallic Shimmering", 1.82 s
	Bell = "rbxassetid://9113804171", -- ProSoundEffects "Church Bell Single Hits Double At Head 4", 4.81 s
	StarFall = "rbxassetid://9125647212", -- ProSoundEffects "Magic Whooshes Pass Bys Metallic Shimmering", 2.94 s
	StarImpact = "rbxassetid://73497918690760", -- subscuwu "BF_V3_Meteor_Ground_Impact_01", 1.06 s
	ShardTake = "rbxassetid://97831431233822", -- CringeMustache "Crystal bell chime", 1.15 s
	LanternLight = "rbxassetid://71757268954484", -- Alika0946 "match strike/ignite", 2 s
	Shutter = "rbxassetid://17208312548", -- Roblox "Roblox GUI - Camera Shutter", 0.53 s
	Rumble = "rbxassetid://18338296007", -- badtomsann "Audio/earth_rumble_2", 4.31 s
	Boing = "rbxassetid://99337878090586", -- Iampopo1701 "W18_Bounce_Spring_01", 0.44 s
	Splash = "rbxassetid://83673781452193", -- timetowitnessacrime "water splash", 1.68 s
	PenScratch = "rbxassetid://117783733322993", -- scripts/sfx_engine.py ui_pen_scratch_myth_3, 0.65 s
	PageTurn = "rbxassetid://70390414161353", -- scripts/sfx_engine.py ui_page_turn_myth_1, 0.57 s
	MapOpen = "rbxassetid://9125723595", -- ProSoundEffects "Paper Packet Handling Unfolding Crumpled She (SFX)", 1.84 s
	MapClose = "rbxassetid://9125723912", -- ProSoundEffects, same series, 0.76 s
	BoneBreak = "rbxassetid://9113542363", -- ProSoundEffects "Bone Cracks 10 (SFX)", 0.59 s
	PaperRustle = "rbxassetid://9125723588", -- ProSoundEffects, same series, 0.47 s
	ChronicleBell = "rbxassetid://105544841300756", -- scripts/sfx_engine.py chronicler_bell_myth_2, 4.45 s
	-- looping ambience (Soundscape)
	FountainLoop = "rbxassetid://9120557577", -- ProSoundEffects "Water Fountain 2 (SFX)", 37.05 s
	FireLoop = "rbxassetid://236387093", -- Jontizm "Fireplace Crackle", 15.01 s
	CrowdLoop = "rbxassetid://9112841064", -- ProSoundEffects "Outdoor Walla 2 (SFX)", 71.47 s
	BirdsLoop = "rbxassetid://9112831284", -- ProSoundEffects "Morning Birds 1 (SFX)", 36.01 s
	WindLoop = "rbxassetid://5799870105", -- Mukar "Ambient wind", 80.51 s
	NightLoop = "rbxassetid://9112764573", -- ProSoundEffects "Crickets Night 3 (SFX)", 64.04 s
	-- interface, feel and weather cues
	UiClick = "rbxassetid://15675032796", -- Roblox "Roblox_UI_Small_Click", 0.13 s
	QuestChime = "rbxassetid://9116395089", -- ProSoundEffects "Magic Glows Soft Clusters Of Chiming Hit", 2.46 s
	Thunder = "rbxassetid://105118686124791", -- MSDLF "WX_Thunder_Distant_03", 7.47 s
	Whoosh = "rbxassetid://15675028888", -- Roblox "Roblox_UI_Whoosh_02", 0.49 s
	Hit = "rbxassetid://127713737439439", -- grendelar "sfx_hit_body03", 0.28 s
	-- distant ambient one-shots (Soundscape)
	Raven = "rbxassetid://127585877029699", -- Haloriur92 "crow_medium", 1.70 s
	Owl = "rbxassetid://138183136", -- bitdecay "owl-hoot", 2.51 s
	WindGust = "rbxassetid://224339308", -- Cindering "Gust of Wind", 3.17 s
	StoneCreak = "rbxassetid://9113807062", -- ProSoundEffects "Cinder Block Slide On Stone Surface Course 2 (SFX)", 4.71 s
	DistantHowl = "rbxassetid://9120790529", -- ProSoundEffects "Wolf Howl Two Versions 1 (SFX)", 3.51 s
} :: { [string]: string }

local FALLBACK_SECONDS = 10

-- Ducking: `duckK` runs 0..1 toward 1 while a duck is held (attack) and back to 0 after it (release), advanced on read.
local duckEnd, duckK, duckAt = 0, 0, os.clock()

local function stepDuck()
	local now = os.clock()
	local d = AudioMix.DUCK
	local dt = now - duckAt
	duckAt = now
	if now < duckEnd then
		duckK = math.min(1, duckK + dt / d.attack)
	else
		duckK = math.max(0, duckK - dt / d.release)
	end
end

-- Dips ambience for `seconds` (attack, hold, release); a call while one is held extends it.
function Sounds.duck(seconds: number)
	stepDuck()
	duckEnd = math.max(duckEnd, os.clock() + seconds)
end

-- Multiplier for looping ambience and beds: Master times the current duck. Callers also apply their own bus gain.
function Sounds.ambienceGain(): number
	stepDuck()
	return AudioMix.BUSES.Master * (1 - duckK * (1 - AudioMix.DUCK.level))
end

-- `range` (3D only): a linear rolloff to silence at that many studs, for far sounds the default inverse-square curve
-- would mute. `speed` is the playback speed (pitch), 1 by default.
function Sounds.play(name: string, at: (BasePart | Vector3)?, volume: number?, range: number?, speed: number?)
	local id = Sounds.IDS[name]
	if id == nil or id == "" then
		return
	end

	-- The holder owns the player, wire and emitter, so destroying it cleans up all of them.
	local holder: Instance
	local emitterParent: Instance? = nil
	local ownsHolder = true
	if typeof(at) == "Vector3" then
		local attachment = Instance.new("Attachment")
		attachment.WorldPosition = at
		attachment.Parent = workspace.Terrain
		holder, emitterParent = attachment, attachment
	elseif typeof(at) == "Instance" then
		holder, emitterParent = at, at
		ownsHolder = false
	else
		holder = Instance.new("Folder")
		holder.Parent = workspace
	end

	local player = Instance.new("AudioPlayer")
	player.Asset = id
	local cue = AudioMix.CUES[name]
	local bus = if cue then AudioMix.BUSES[cue.bus] else 1
	player.Volume = (volume or if cue then cue.volume else 1) * bus * AudioMix.BUSES.Master
	if cue and cue.jitter > 0 then
		player.PlaybackSpeed = 1 + (math.random() * 2 - 1) * cue.jitter
	end
	if speed then
		player.PlaybackSpeed *= speed
	end
	player.Parent = holder

	local target: Instance
	if emitterParent ~= nil then
		local emitter = Instance.new("AudioEmitter")
		if range then
			emitter:SetDistanceAttenuation({ [0] = 1, [range] = 0 })
		end
		emitter.Parent = emitterParent
		target = emitter
	else
		local output = Instance.new("AudioDeviceOutput")
		output.Parent = holder
		target = output
	end
	local wire = Instance.new("Wire")
	wire.SourceInstance = player
	wire.TargetInstance = target
	wire.Parent = holder

	-- A part keeps living, so remove only what we made; an Attachment or Folder is ours whole.
	local function cleanup()
		if ownsHolder then
			holder:Destroy()
		else
			player:Destroy()
			wire:Destroy()
			target:Destroy()
		end
	end
	player.Ended:Once(cleanup)
	Debris:AddItem(player, FALLBACK_SECONDS)
	Debris:AddItem(wire, FALLBACK_SECONDS)
	Debris:AddItem(target, FALLBACK_SECONDS)
	if ownsHolder then
		Debris:AddItem(holder, FALLBACK_SECONDS)
	end
	player:Play()
end

return Sounds
