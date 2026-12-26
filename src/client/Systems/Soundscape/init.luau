--!strict
-- Looping ambience at AmbientLoop parts (docs/MVP-SPEC.md, Soundscape): water, fire, the market murmur, birds by day, the
-- tavern band and the capital bell (Bell). Background music is Music's.
-- The sky isles and the underworld (shared/Realms) have a bed of their own; the ground's crickets and ravens stay below the
-- clouds. Plus the non-spatial beds of the place the camera is in (AudioMix.REGIONS), crossfading over BED_BLEND seconds,
-- and one source each for the nearest sea edge and waterfall, moved with the camera.
local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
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
	NoctisWindLoop = { range = 90 },
	MineLoop = { range = 50 },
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
			return PlateauLayout.weight(at.X, at.Z) * CloudAtmosphereConfig.groundShare(at.Y) -- not on the islands above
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
type Bed = { player: AudioPlayer, half: AudioPlayer?, layer: AudioMix.Layer }
local beds: { [string]: { Bed } } = {} -- region key -> its players
local regionWeights: { [string]: number } = {}
local draconic = 0 -- share of the Draconic realm, which melts the snow wind
local outdoors = 0 -- share of the wind and the crickets, eased: none in the caves or the title book's study
local shore: { coast: BasePart?, fall: BasePart? } = {}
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

-- In the title book's study: a room that stands far out over the sea, so the sounds of that place are not for it.
local function inTome(): boolean
	return Players.LocalPlayer:GetAttribute("InTome") == true
end

-- Sets a looping player's volume and plays it only while that is above 0, so a silent loop costs no voice. `half` is its
-- second player, half a length behind (LOOPS.halves).
local function drive(player: AudioPlayer, volume: number, half: AudioPlayer?)
	player.Volume = volume
	if volume > 0 then
		if not player.IsPlaying then
			player:Play()
		end
	elseif player.IsPlaying then
		player:Stop()
	end
	if half and player.TimeLength > 0 then
		if volume > 0 and not half.IsPlaying then
			half.TimePosition = (player.TimePosition + player.TimeLength / 2) % player.TimeLength
		end
		drive(half, volume)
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
	player.Parent = getFolder()
	Sounds.wire(player)
	return player
end

-- The players of a region's beds, made when it is first entered. A muffle or a cave's echo goes between a player and
-- the speakers.
local function regionBeds(key: string): { Bed }
	if beds[key] then
		return beds[key]
	end
	local list = {}
	beds[key] = list
	for i, layer in AudioMix.REGIONS[key].beds do
		local player = makeBed(`{key}{i}`, AudioMix.IDS[layer.sound])
		local wire = if player then player:FindFirstChildOfClass("Wire") else nil
		if not (player and wire) then
			continue
		end
		player.PlaybackSpeed = layer.speed or 1
		local function insert(effect: Instance)
			local out = Instance.new("Wire")
			out.SourceInstance, out.TargetInstance = effect, wire.TargetInstance
			out.Parent = effect
			wire.TargetInstance = effect
			effect.Parent = player
			wire = out
		end
		if layer.high then
			local eq = Instance.new("AudioEqualizer")
			eq.MidRange = NumberRange.new(400, 4000)
			eq.HighGain = layer.high
			insert(eq)
		end
		if layer.echo then
			local reverb = Instance.new("AudioReverb")
			reverb.DecayTime = AudioMix.SPACES.Cave.decay
			reverb.WetLevel = AudioMix.SPACES.Cave.wet
			insert(reverb)
		end
		local loop = LOOPS[layer.sound]
		local half: AudioPlayer? = nil
		if loop and loop.halves then
			local copy: AudioPlayer = (player :: Instance):Clone() :: any -- its wires and effects come along
			copy.Parent = getFolder()
			half = copy
		end
		table.insert(list, { player = player, half = half, layer = layer })
	end
	return list
end

-- An invisible client-side part that carries one AmbientLoop source round with the camera.
local function shorePart(loop: string): BasePart
	local part = Instance.new("Part")
	part.Name = "Shore" .. loop
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
	part.Transparency = 1
	part.Size = Vector3.one
	part:SetAttribute("Loop", loop)
	part:SetAttribute("Range", AudioMix.SHORE.range)
	part.Parent = workspace
	return part
end

-- The sea source goes to the nearest point of the coast, the waterfall source to the foot of the nearest fall.
local function moveShore(at: Vector3)
	local x, z = AudioMix.coastPoint(at.X, at.Z, WorldLayout.PLAY_HALF + AudioMix.SHORE.inset)
	if shore.coast then
		shore.coast.Position = Vector3.new(x, WorldLayout.SEA_Y, z)
	end
	local here = Vector2.new(at.X, at.Z)
	local nearest = WorldLayout.FALLS[1].bottom
	for _, fall in WorldLayout.FALLS do
		if (fall.bottom - here).Magnitude < (nearest - here).Magnitude then
			nearest = fall.bottom
		end
	end
	if shore.fall then
		-- shortcut: the falls table has no height, so the source keeps the camera's within the land's range
		shore.fall.Position = Vector3.new(nearest.X, math.clamp(at.Y, -60, 400), nearest.Y)
	end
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
	if camera then
		moveShore(camera.CFrame.Position)
	end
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

local recent: { string } = {} -- the latest one-shots, shared across the pools (AudioMix.pick)

-- One task: now and then a distant one-shot at a random point round the camera, from the region's own pool, else the
-- world's day or night one (none of those in the caves or over the clouds).
local function oneShots()
	local own = false
	while true do
		local o = if own then AudioMix.REGION_SHOTS else AudioMix.ONESHOTS
		task.wait(o.minGap + math.random() * (o.maxGap - o.minGap))
		local camera = workspace.CurrentCamera
		if not camera or inTome() then
			continue
		end
		local position = camera.CFrame.Position
		local zone = ZoneDiscovery.zoneAt(WorldLayout.ZONES, position)
		local realm = Kingdoms.realmAt(WorldLayout.ZONES, position)
		local key = AudioMix.regionKey(if zone then zone.id else nil, realm, position)
		local shots = AudioMix.REGIONS[key].shots
		own = shots ~= nil
		local low = AudioMix.heightShare(key, position.Y) > 0.5
		if not low or (not shots and zone ~= nil and zone.layer ~= "Overworld") then
			continue
		end
		local world = AudioMix.ONESHOTS
		local spot = if shots then AudioMix.REGION_SHOTS else world
		local pool = shots or (if daylight(Lighting.ClockTime) >= 0.5 then world.day else world.night)
		local angle = math.random() * math.pi * 2
		local dist = spot.minDist + math.random() * (spot.maxDist - spot.minDist)
		local name = AudioMix.pick(pool, recent)
		Sounds.play(
			name,
			position + Vector3.new(math.cos(angle) * dist, 0, math.sin(angle) * dist),
			AudioMix.CUES[name].volume * spot.volume,
			spot.range
		)
	end
end

function Soundscape.start()
	task.spawn(oneShots)
	for _, inst in CollectionService:GetTagged(TAG) do
		attach(inst)
	end
	CollectionService:GetInstanceAddedSignal(TAG):Connect(attach)
	shore = { coast = shorePart("CoastLoop"), fall = shorePart("WaterfallLoop") }
	attach(shore.coast :: BasePart)
	attach(shore.fall :: BasePart)
	task.spawn(Sounds.preload)
	task.spawn(Space.start)
	local nextNear = 0
	local blend = TICK_SECONDS / BED_BLEND
	while true do
		local light = daylight(Lighting.ClockTime)
		local mix = Sounds.ambienceGain() -- Master x duck
		local gain = mix * Music.hush() -- the ambience drops again in the silence before a boss theme
		local bedGain = gain * AudioMix.BUSES.Beds
		if os.clock() >= nextNear then
			nextNear = os.clock() + NEAR_SECONDS
			updateNear()
		end
		for name, player in loopPlayers do
			local cue = AudioMix.CUES[name]
			local volume = cue.volume * gain * AudioMix.BUSES[cue.bus] * (if LOOPS[name].dayOnly then light else 1)
			drive(player, if loopNear[name] then volume else 0, halfPlayers[name])
		end
		local camera = workspace.CurrentCamera
		local position = if camera then camera.CFrame.Position else nil
		local realm = if position then Kingdoms.realmAt(WorldLayout.ZONES, position) else nil
		local zone = if position then ZoneDiscovery.zoneAt(WorldLayout.ZONES, position) else nil
		local study = inTome()
		local under = study or (zone ~= nil and zone.layer ~= "Overworld")
		outdoors += math.clamp((if under then 0 else 1) - outdoors, -blend, blend)
		local ground = if position then CloudAtmosphereConfig.groundShare(position.Y) else 1
		for name, realmBed in REALM_BEDS do
			local target = if position then realmBed.shareAt(position) else 0
			local w = bedWeights[name] or 0
			w += math.clamp(target - w, -blend, blend)
			bedWeights[name] = w
			local bed = if w > 0.001 then globalBed(name) else globalBeds[name]
			if bed then
				drive(bed, AudioMix.CUES[name].volume * w * bedGain)
			end
		end
		local weather = Weather.sound() -- already 0 under water, under ground and over the clouds
		local function weatherBed(name: string, share: number)
			local bed = if share > 0.001 then globalBed(name) else globalBeds[name]
			if bed then
				drive(bed, AudioMix.CUES[name].volume * bedGain * share)
			end
		end
		weatherBed("DrizzleLoop", weather.drizzle)
		weatherBed("RainLoop", weather.downpour)
		weatherBed("BlizzardLoop", weather.blizzard)
		local wind = globalBed("WindLoop")
		if wind then
			wind.PlaybackSpeed = weather.pitch
			local town = zone ~= nil and AudioMix.WIND.townZones[zone.id] == true
			drive(
				wind,
				AudioMix.CUES.WindLoop.volume
					* bedGain
					* outdoors
					* weather.wind
					* (if town then AudioMix.WIND.townScale else 1)
			)
		end
		-- wind over the snow ground (WeatherConfig: the north ridge and the east edge, high up), and Snow weather anywhere
		local snowShare = if position then WeatherConfig.snowShare(position.Y, draconic) * outdoors else 0
		weatherBed("SnowWindLoop", math.max(snowShare, weather.snowWind))
		local night = globalBed("NightLoop")
		if night then
			drive(night, AudioMix.CUES.NightLoop.volume * bedGain * outdoors * ground * (1 - light))
		end
		local open = if position then 1 - CaveLayout.gloomAt(position) else 1 -- the land above is not heard in a cave
		draconic += math.clamp((if realm == "RealmDraconic" then 1 else 0) - draconic, -blend, blend)
		local here = if position then AudioMix.regionKey(if zone then zone.id else nil, realm, position) else nil
		-- a zone holds its own heights; outside them all, the land fades at the clouds and the sea far below them
		local present = if study
			then 0
			elseif zone or not (here and position) then 1
			else AudioMix.heightShare(here, position.Y)
		for key in AudioMix.REGIONS do
			local w = regionWeights[key] or 0
			w += math.clamp((if key == here then present else 0) - w, -blend, blend)
			regionWeights[key] = w
			local list: { Bed }? = if w > 0.001 then regionBeds(key) else beds[key]
			if list then
				for _, bed in list do
					local layer = bed.layer
					local share = w * (if layer.echo then 1 else open) * (if layer.dayOnly then light else 1)
					drive(bed.player, layer.volume * share * bedGain, bed.half)
				end
			end
		end
		Music.step(getFolder(), light < 0.5, inTavern, mix, TICK_SECONDS)
		Bell.step(getFolder(), gain)
		task.wait(TICK_SECONDS)
	end
end

return Soundscape
