--!strict
-- Client sound helper: plays one named sound, in 3D at a part or a position, or in 2D, with the Audio API.

local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local UserInputService = game:GetService("UserInputService")

local AudioMix = require(ReplicatedStorage.Shared.AudioMix)

local Sounds = {}

Sounds.IDS = AudioMix.IDS

-- Running one-shots, oldest first. A voice is over when its player has left the DataModel (Ended, destroyed, streamed
-- out with its part, or the Debris fallback), so the list is pruned by that and a count cannot leak.
local voices: { { player: AudioPlayer, bus: string, cleanup: () -> () } } = {}
local FALLBACK_SECONDS = AudioMix.VOICES.fallback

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

-- Every 2D sound but the interface's ends in one equalizer, muffled under water like the 3D chain (Soundscape/Space).
local flat: AudioEqualizer? = nil

local function flatFilter(): AudioEqualizer
	if flat then
		return flat
	end
	local eq = Instance.new("AudioEqualizer")
	eq.Name = "Underwater2D"
	eq.MidRange = NumberRange.new(400, 4000)
	eq.Bypass = true
	local output = Instance.new("AudioDeviceOutput")
	output.Parent = eq
	local wire = Instance.new("Wire")
	wire.SourceInstance, wire.TargetInstance = eq, output
	wire.Parent = eq
	eq.Parent = SoundService
	flat = eq
	return eq
end

-- Sends a 2D player to the speakers through that filter. The wire goes with the player.
function Sounds.wire(player: AudioPlayer)
	local wire = Instance.new("Wire")
	wire.SourceInstance, wire.TargetInstance = player, flatFilter()
	wire.Parent = player
end

-- `share` 0 dry to 1 under water.
function Sounds.muffle(share: number)
	local eq = flatFilter()
	local under = AudioMix.SPACES.Water
	eq.LowGain, eq.MidGain, eq.HighGain = under.low * share, under.mid * share, under.high * share
	eq.Bypass = share < 0.01
end

-- Multiplier for looping ambience and beds: Master times the current duck. Callers also apply their own bus gain.
function Sounds.ambienceGain(): number
	stepDuck()
	return AudioMix.BUSES.Master * (1 - duckK * (1 - AudioMix.DUCK.level))
end

-- Loads the first-minute sounds ahead: an AudioPlayer loads its Asset as soon as it is set (AutoLoad), and the player stays
-- in SoundService so the asset is not let go. Run in its own thread by the caller.
function Sounds.preload()
	for _, name in AudioMix.PRELOAD do
		local id = Sounds.IDS[name]
		if id ~= nil and id ~= "" then
			local player = Instance.new("AudioPlayer")
			player.Asset = id
			player.Parent = SoundService
		end
	end
end

-- `range` (3D only): a linear rolloff to silence at that many studs, for far sounds the default inverse-square curve
-- would mute. A 3D sound with a range that starts farther away than that is not started.
-- `speed` is the playback speed (pitch), 1 by default.
-- `skip` starts that many seconds into the clip.
function Sounds.play(
	name: string,
	at: (BasePart | Vector3)?,
	volume: number?,
	range: number?,
	speed: number?,
	skip: number?
)
	local id = Sounds.IDS[name]
	if id == nil or id == "" then
		return
	end

	if range and at ~= nil then
		local camera = workspace.CurrentCamera
		local position = if typeof(at) == "Vector3" then at else at.Position
		if camera and (position - camera.CFrame.Position).Magnitude > range then
			return
		end
	end

	local cue = AudioMix.CUES[name]
	local busName = if cue then cue.bus else "Sfx"
	for i = #voices, 1, -1 do
		if not voices[i].player:IsDescendantOf(game) then
			table.remove(voices, i)
		end
	end
	local buses = {}
	for i, voice in voices do
		buses[i] = voice.bus
	end
	local cap = if UserInputService.PreferredInput == Enum.PreferredInput.Touch
		then AudioMix.VOICES.touch
		else AudioMix.VOICES.max
	local start, evict = AudioMix.voiceAction(buses, busName, cap)
	if not start then
		return
	end
	if evict then
		voices[evict].cleanup()
		table.remove(voices, evict)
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
	local bus = if cue then AudioMix.BUSES[cue.bus] else 1
	player.Volume = AudioMix.playVolume(name, volume) * bus * AudioMix.BUSES.Master
	if cue and cue.jitter > 0 then
		player.PlaybackSpeed = 1 + (math.random() * 2 - 1) * cue.jitter
	end
	if speed then
		player.PlaybackSpeed *= speed
	end
	player.Parent = holder

	local target: Instance
	local shared = false -- the filter outlives this sound
	if emitterParent ~= nil then
		local emitter = Instance.new("AudioEmitter")
		if range then
			emitter:SetDistanceAttenuation({ [0] = 1, [range] = 0 })
		end
		emitter.Parent = emitterParent
		target = emitter
	elseif busName == "Ui" then
		local output = Instance.new("AudioDeviceOutput")
		output.Parent = holder
		target = output
	else
		target = flatFilter()
		shared = true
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
	table.insert(voices, { player = player, bus = busName, cleanup = cleanup })
	player.Ended:Once(cleanup)
	Debris:AddItem(player, FALLBACK_SECONDS)
	Debris:AddItem(wire, FALLBACK_SECONDS)
	if not shared then
		Debris:AddItem(target, FALLBACK_SECONDS)
	end
	if ownsHolder then
		Debris:AddItem(holder, FALLBACK_SECONDS)
	end
	if skip then
		player.TimePosition = skip -- past a quiet lead-in
	end
	player:Play()
end

return Sounds
