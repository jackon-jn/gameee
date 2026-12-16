--!strict
-- Looping ambience at AmbientLoop parts (docs/MVP-SPEC.md, Soundscape): water, fire, the market murmur, birds by day.
-- Plus one non-spatial bed per kingdom (shared/Kingdoms.luau) that crossfades with the camera's realm over BED_BLEND seconds.
local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local Kingdoms = require(ReplicatedStorage.Shared.Kingdoms)
local WorldLayout = require(ReplicatedStorage.Shared.WorldLayout)
local Sounds = require(script.Parent.Parent.Sounds)

local TAG = "AmbientLoop"
-- Loop name (a key of Sounds.IDS) -> volume, and the distance in studs where it falls silent (a part's `Range` overrides).
local LOOPS: { [string]: { volume: number, range: number, dayOnly: boolean? } } = {
	FountainLoop = { volume = 0.5, range = 45 },
	FireLoop = { volume = 0.6, range = 35 },
	CrowdLoop = { volume = 0.35, range = 55 },
	BirdsLoop = { volume = 0.4, range = 90, dayOnly = true },
}
local FULL_SHARE = 0.3 -- full volume within this share of the range, then a straight fade to silence
local TICK_SECONDS = 0.25
local BED_BLEND = 6

local Soundscape = {}

-- One AudioPlayer per loop feeds every emitter of that loop.
local loopPlayers: { [string]: AudioPlayer } = {}
local folder: Folder? = nil
local beds: { [string]: AudioPlayer } = {} -- kingdom id -> its bed, made when the realm is first entered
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

-- The bed of a kingdom: a looping player wired to the speakers. Nil when its sound has no asset id (fails inert).
local function bedPlayer(id: string): AudioPlayer?
	if beds[id] then
		return beds[id]
	end
	local asset = Sounds.IDS[Kingdoms.BY_ID[id].bed.sound]
	if not asset or asset == "" then
		return nil
	end
	local player = Instance.new("AudioPlayer")
	player.Name = "Bed_" .. id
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
	player:Play()
	beds[id] = player
	return player
end

local function loopPlayer(name: string): AudioPlayer
	local existing = loopPlayers[name]
	if existing then
		return existing
	end
	local player = Instance.new("AudioPlayer")
	player.Name = name
	player.Asset = Sounds.IDS[name]
	player.Looping = true
	player.Volume = LOOPS[name].volume
	player.Parent = getFolder()
	player:Play()
	loopPlayers[name] = player
	return player
end

-- 0 at night, 1 by day, ramping over 05:00-06:30 and 18:30-20:00.
local function daylight(clock: number): number
	return math.clamp(math.min((clock - 5) / 1.5, (20 - clock) / 1.5), 0, 1)
end

local function attach(inst: Instance)
	local name = inst:GetAttribute("Loop")
	if not inst:IsA("BasePart") or typeof(name) ~= "string" or not LOOPS[name] or not Sounds.IDS[name] then
		warn("[Soundscape] bad AmbientLoop on " .. inst:GetFullName())
		return
	end
	local override = inst:GetAttribute("Range")
	local range: number = if typeof(override) == "number" and override > 0 then override else LOOPS[name].range
	local emitter = Instance.new("AudioEmitter")
	emitter.Name = "AmbientLoop"
	emitter:SetDistanceAttenuation({ [0] = 1, [range * FULL_SHARE] = 1, [range] = 0 })
	-- the wire lives under the emitter, so a part that streams out takes both with it
	local wire = Instance.new("Wire")
	wire.SourceInstance = loopPlayer(name)
	wire.TargetInstance = emitter
	wire.Parent = emitter
	emitter.Parent = inst
end

function Soundscape.start()
	for _, inst in CollectionService:GetTagged(TAG) do
		attach(inst)
	end
	CollectionService:GetInstanceAddedSignal(TAG):Connect(attach)
	while true do
		local light = daylight(Lighting.ClockTime)
		for name, player in loopPlayers do
			local loop = LOOPS[name]
			player.Volume = loop.volume * (if loop.dayOnly then light else 1)
		end
		local camera = workspace.CurrentCamera
		local realm = if camera then Kingdoms.realmAt(WorldLayout.ZONES, camera.CFrame.Position) else nil
		for id, kingdom in Kingdoms.BY_ID do
			local w = bedWeights[id] or 0
			w += math.clamp((if id == realm then 1 else 0) - w, -TICK_SECONDS / BED_BLEND, TICK_SECONDS / BED_BLEND)
			bedWeights[id] = w
			local bed = kingdom.bed
			local player = if w > 0.001 then bedPlayer(id) else beds[id]
			if player then
				player.Volume = bed.volume * w * (if bed.dayOnly then light else 1)
			end
		end
		task.wait(TICK_SECONDS)
	end
end

return Soundscape
