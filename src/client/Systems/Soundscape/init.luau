--!strict
-- Looping ambience at AmbientLoop parts (docs/MVP-SPEC.md, Soundscape): water, fire, the market murmur, birds by day, the
-- tavern band and the capital bell (Bell). Background music is Music's.
-- The sky isles and the underworld (shared/Realms) have a bed of their own; the ground's crickets and ravens stay below the
-- clouds. Plus one non-spatial bed per kingdom (shared/Kingdoms.luau) that crossfades with the camera's realm over BED_BLEND seconds.
local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local AudioMix = require(ReplicatedStorage.Shared.AudioMix)
local CaveLayout = require(ReplicatedStorage.Shared.CaveLayout)
local CloudAtmosphereConfig = require(ReplicatedStorage.Shared.CloudAtmosphereConfig)
local Kingdoms = require(ReplicatedStorage.Shared.Kingdoms)
local PlateauLayout = require(ReplicatedStorage.Shared.PlateauLayout)
local Realms = require(ReplicatedStorage.Shared.Realms)
local WeatherConfig = require(ReplicatedStorage.Shared.WeatherConfig)
local WorldLayout = require(ReplicatedStorage.Shared.WorldLayout)
local ZoneDiscovery = require(ReplicatedStorage.Shared.ZoneDiscovery)
local Sounds = require(script.Parent.Parent.Sounds)
local Bell = require(script.Bell)
local Music = require(script.Music)
local Space = require(script.Space)
local Weather = require(script.Parent.Ambience.Weather)

local TAG = "AmbientLoop"
-- Loop name (a key of AudioMix.IDS) -> the distance in studs where it falls silent (a part's `Range` overrides). Volumes
-- and buses live in AudioMix.CUES.
-- `halves`: the recording fades in and out, so a second player runs half a length behind to fill the dips.
local LOOPS: { [string]: { range: number, dayOnly: boolean?, halves: boolean? } } = {
	FountainLoop = { range = 45 },
	FireLoop = { range = 35 },
	CrowdLoop = { range = 55 },
	BirdsLoop = { range = 90, dayOnly = true },
	ForgeLoop = { range = 40 },
	WindmillLoop = { range = 60 },
	TavernLoop = { range = 50 },
	StreamLoop = { range = 40 },
	CoastLoop = { range = 120, halves = true },
	WaterfallLoop = { range = 110 },
	WaystoneHum = { range = 20 },
}
local FULL_SHARE = 0.3 -- full volume within this share of the range, then a straight fade to silence
local TICK_SECONDS = 0.1 -- quick enough that stepping under a roof has no audible steps
local BED_BLEND = 6
local NEAR_MARGIN = 10 -- studs past its range where a loop keeps playing, so it does not flap at the edge
local NEAR_SECONDS = 1 -- how often the distances to the emitters are checked
local TAVERN_SHARE = 0.6 -- within this share of a TavernLoop's range its band replaces the background music
-- How deep in the gloom of a cave of this kind a point is, 0 to 1.
local function shareIn(kind: string): (Vector3) -> number
	return function(at)
		local cave = CaveLayout.caveAt(at)
		return if cave and cave.kind == kind then CaveLayout.gloomAt(at) else 0
	end
end

-- Realm bed name (a key of AudioMix.IDS) -> how much of it is heard at a point, 0 to 1.
local REALM_BEDS: { [string]: { shareAt: (Vector3) -> number } } = {
	HalcyonLoop = { shareAt = Realms.halcyonShare },
	EmberLoop = { shareAt = Realms.underworldShare },
	CaveLoop = { shareAt = shareIn("cave") },
	MineLoop = { shareAt = shareIn("mine") },
	PlateauWindLoop = {
		shareAt = function(at: Vector3): number
			return PlateauLayout.weight(at.X, at.Z)
		end,
	},
}

local Soundscape = {}

-- One AudioPlayer per loop feeds every emitter of that loop.
local loopPlayers: { [string]: AudioPlayer } = {}
local loopEmitters: { [string]: { { part: BasePart, range: number } } } = {}
local loopNear: { [string]: boolean } = {} -- some emitter of the loop is within its range of the camera
local halfPlayers: { [string]: AudioPlayer } = {}
local inTavern = false
local warned: { [string]: boolean } = {}
local folder: Folder? = nil
local beds: { [string]: AudioPlayer } = {} -- kingdom id -> its bed, made when the realm is first entered
local globalBeds: { [string]: AudioPlayer? } = {} -- WindLoop / NightLoop / REALM_BEDS; no entry while the sound has no asset id
local globalBedTried: { [string]: boolean } = {}
local bedWeights: { [string]: number } = {}

local function getFolder(): Folder
	if not folder then
		local f = Instance.new("Folder")
		f.Name = "Soundscape"
		f.Parent = SoundService
		folder = f
	end
	return folder :: Folder
end

-- Sets a looping player's volume and plays it only while that is above 0, so a silent loop costs no voice.
local function drive(player: AudioPlayer, volume: number)
	player.Volume = volume
	if volume > 0 then
		if not player.IsPlaying then
			player:Play()
		end
	elseif player.IsPlaying then
		player:Stop()
	end
end

-- The bed of a kingdom: a looping player wired to the speakers, silent and stopped until `drive` raises it. Nil when its sound has no asset id (fails inert).
local function makeBed(name: string, asset: string?): AudioPlayer?
	if not asset or asset == "" then
		return nil
	end
	local player = Instance.new("AudioPlayer")
	player.Name = "Bed_" .. name
	player.Asset = asset
	player.Looping = true
	player.Volume = 0
	local output = Instance.new("AudioDeviceOutput")
	local wire = Instance.new("Wire")
	wire.SourceInstance = player
	wire.TargetInstance = output
	player.Parent = getFolder()
	output.Parent = player
	wire.Parent = player
	return player
end

local function bedPlayer(id: string): AudioPlayer?
	if not beds[id] then
		local player = makeBed(id, AudioMix.IDS[Kingdoms.BY_ID[id].bed.sound])
		if player then
			beds[id] = player
		end
	end
	return beds[id]
end

-- A bed shared by the whole world (WindLoop, NightLoop) or a realm's own (REALM_BEDS). Nil while the sound has no asset id; asked once.
local function globalBed(name: string): AudioPlayer?
	if not globalBedTried[name] then
		globalBedTried[name] = true
		globalBeds[name] = makeBed(name, AudioMix.IDS[name])
	end
	return globalBeds[name]
end

local function loopPlayer(name: string): AudioPlayer
	local existing = loopPlayers[name]
	if existing then
		return existing
	end
	local player = Instance.new("AudioPlayer")
	player.Name = name
	player.Asset = AudioMix.IDS[name]
	player.Looping = true
	player.Volume = 0
	player.Parent = getFolder()
	loopPlayers[name] = player
	return player
end

-- 0 at night, 1 by day, ramping over 05:00-06:30 and 18:30-20:00.
local function daylight(clock: number): number
	return math.clamp(math.min((clock - 5) / 1.5, (20 - clock) / 1.5), 0, 1)
end

local function attach(inst: Instance)
	local name = inst:GetAttribute("Loop")
	local loop = if typeof(name) == "string" then LOOPS[name] else nil
	if not inst:IsA("BasePart") or typeof(name) ~= "string" or not (loop or name == Bell.NAME) then
		local unknown = tostring(name)
		if not warned[unknown] then
			warned[unknown] = true
			warn(`[Soundscape] bad AmbientLoop "{unknown}" on {inst:GetFullName()}`)
		end
		return
	end
	local override = inst:GetAttribute("Range")
	local custom = if typeof(override) == "number" and override > 0 then override else nil
	if not loop then
		Bell.add(inst, custom)
		return
	end
	if AudioMix.IDS[name] == "" then
		return -- no sound chosen for it yet
	end
	local range: number = custom or loop.range
	local emitter = Instance.new("AudioEmitter")
	emitter.Name = "AmbientLoop"
	emitter:SetDistanceAttenuation({ [0] = 1, [range * FULL_SHARE] = 1, [range] = 0 })
	-- the wires live under the emitter, so a part that streams out takes them with it
	local function connect(player: AudioPlayer)
		local wire = Instance.new("Wire")
		wire.SourceInstance = player
		wire.TargetInstance = emitter
		wire.Parent = emitter
	end
	connect(loopPlayer(name))
	if loop.halves then
		local half: AudioPlayer = halfPlayers[name] or (loopPlayer(name) :: Instance):Clone() :: any
		half.Parent = getFolder()
		halfPlayers[name] = half
		connect(half)
	end
	emitter.Parent = inst
	local list = loopEmitters[name] or {}
	loopEmitters[name] = list
	table.insert(list, { part = inst, range = range })
end

-- Once per NEAR_SECONDS: which loops have an emitter within reach of the camera. Parts that streamed out leave the lists.
local function updateNear()
	local camera = workspace.CurrentCamera
	local tavern = false
	for name, list in loopEmitters do
		local near = camera == nil
		for i = #list, 1, -1 do
			local entry = list[i]
			if not entry.part:IsDescendantOf(workspace) then
				table.remove(list, i)
			elseif camera then
				local distance = (entry.part.Position - camera.CFrame.Position).Magnitude
				near = near or distance <= entry.range + NEAR_MARGIN
				tavern = tavern or (name == "TavernLoop" and distance <= entry.range * TAVERN_SHARE)
			end
		end
		loopNear[name] = near
	end
	inTavern = tavern
end

-- Pick from a pool, never one of the last `noRepeat` picks (history is shared across pools, newest first).
local recent: { string } = {}
local function pick(pool: { string }): string
	local choices = {}
	for _, name in pool do
		if not table.find(recent, name) then
			table.insert(choices, name)
		end
	end
	local name = choices[math.random(#choices)] or pool[math.random(#pool)]
	table.insert(recent, 1, name)
	recent[AudioMix.ONESHOTS.noRepeat + 1] = nil
	return name
end

-- One task: every minGap..maxGap seconds a day or night one-shot sounds at a random point round the camera.
local function oneShots()
	local o = AudioMix.ONESHOTS
	while true do
		task.wait(o.minGap + math.random() * (o.maxGap - o.minGap))
		local camera = workspace.CurrentCamera
		local zone = if camera then ZoneDiscovery.zoneAt(WorldLayout.ZONES, camera.CFrame.Position) else nil
		local low = camera and CloudAtmosphereConfig.groundShare(camera.CFrame.Position.Y) > 0.5
		if camera and low and not (zone and zone.layer ~= "Overworld") then -- none in the caves or over the clouds
			local pool = if daylight(Lighting.ClockTime) >= 0.5 then o.day else o.night
			local angle = math.random() * math.pi * 2
			local dist = o.minDist + math.random() * (o.maxDist - o.minDist)
			local name = pick(pool)
			Sounds.play(
				name,
				camera.CFrame.Position + Vector3.new(math.cos(angle) * dist, 0, math.sin(angle) * dist),
				AudioMix.CUES[name].volume * o.volume,
				o.range
			)
		end
	end
end

function Soundscape.start()
	task.spawn(oneShots)
	for _, inst in CollectionService:GetTagged(TAG) do
		attach(inst)
	end
	CollectionService:GetInstanceAddedSignal(TAG):Connect(attach)
	task.spawn(Sounds.preload)
	task.spawn(Space.start)
	local nextNear = 0
	while true do
		local light = daylight(Lighting.ClockTime)
		local gain = Sounds.ambienceGain() -- Master x duck
		local bedGain = gain * AudioMix.BUSES.Beds
		if os.clock() >= nextNear then
			nextNear = os.clock() + NEAR_SECONDS
			updateNear()
		end
		for name, player in loopPlayers do
			local cue = AudioMix.CUES[name]
			local volume = cue.volume * gain * AudioMix.BUSES[cue.bus] * (if LOOPS[name].dayOnly then light else 1)
			local heard = if loopNear[name] then volume else 0
			drive(player, heard)
			local half = halfPlayers[name]
			if half and player.TimeLength > 0 then
				if heard > 0 and not half.IsPlaying then
					half.TimePosition = (player.TimePosition + player.TimeLength / 2) % player.TimeLength
				end
				drive(half, heard)
			end
		end
		local camera = workspace.CurrentCamera
		local position = if camera then camera.CFrame.Position else nil
		local realm = if position then Kingdoms.realmAt(WorldLayout.ZONES, position) else nil
		local zone = if position then ZoneDiscovery.zoneAt(WorldLayout.ZONES, position) else nil
		local outdoors = if zone and zone.layer ~= "Overworld" then 0 else 1 -- no wind or crickets in the caves
		local ground = if position then CloudAtmosphereConfig.groundShare(position.Y) else 1
		for name, realmBed in REALM_BEDS do
			local target = if position then realmBed.shareAt(position) else 0
			local w = bedWeights[name] or 0
			w += math.clamp(target - w, -TICK_SECONDS / BED_BLEND, TICK_SECONDS / BED_BLEND)
			bedWeights[name] = w
			local bed = if w > 0.001 then globalBed(name) else globalBeds[name]
			if bed then
				drive(bed, AudioMix.CUES[name].volume * w * bedGain)
			end
		end
		local rainHeard, windHeard, windPitch = Weather.sound() -- already 0 under water, under ground and over the clouds
		local rain = if rainHeard > 0.001 then globalBed("RainLoop") else globalBeds.RainLoop
		if rain then
			drive(rain, AudioMix.CUES.RainLoop.volume * bedGain * rainHeard)
		end
		local wind = globalBed("WindLoop")
		if wind then
			wind.PlaybackSpeed = windPitch
			local town = zone ~= nil and AudioMix.WIND.townZones[zone.id] == true
			drive(
				wind,
				AudioMix.CUES.WindLoop.volume
					* bedGain
					* outdoors
					* windHeard
					* (if town then AudioMix.WIND.townScale else 1)
			)
		end
		-- wind over the snow ground (WeatherConfig: the north ridge and the east edge, high up)
		local snowShare = if position
			then WeatherConfig.snowShare(position.Y, bedWeights.RealmDraconic or 0) * outdoors
			else 0
		local snowWind = if snowShare > 0.001 then globalBed("SnowWindLoop") else globalBeds.SnowWindLoop
		if snowWind then
			drive(snowWind, AudioMix.CUES.SnowWindLoop.volume * bedGain * snowShare)
		end
		local night = globalBed("NightLoop")
		if night then
			drive(night, AudioMix.CUES.NightLoop.volume * bedGain * outdoors * ground * (1 - light))
		end
		local open = if position then 1 - CaveLayout.gloomAt(position) else 1 -- the land above is not heard in a cave
		for id, kingdom in Kingdoms.BY_ID do
			local w = bedWeights[id] or 0
			w += math.clamp((if id == realm then 1 else 0) - w, -TICK_SECONDS / BED_BLEND, TICK_SECONDS / BED_BLEND)
			bedWeights[id] = w
			local bed = kingdom.bed
			local player = if w > 0.001 then bedPlayer(id) else beds[id]
			if player then
				drive(player, bed.volume * w * bedGain * open * (if bed.dayOnly then light else 1))
			end
		end
		Music.step(getFolder(), light < 0.5, inTavern, gain, TICK_SECONDS)
		Bell.step(getFolder(), gain)
		task.wait(TICK_SECONDS)
	end
end

return Soundscape
