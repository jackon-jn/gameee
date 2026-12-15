--!strict
-- Looping ambience at AmbientLoop parts (docs/MVP-SPEC.md, Soundscape): water, fire, the market murmur, birds by day.
local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local SoundService = game:GetService("SoundService")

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
local DAY_CHECK_SECONDS = 2

local Soundscape = {}

-- One AudioPlayer per loop feeds every emitter of that loop.
local loopPlayers: { [string]: AudioPlayer } = {}
local folder: Folder? = nil

local function loopPlayer(name: string): AudioPlayer
	local existing = loopPlayers[name]
	if existing then
		return existing
	end
	if not folder then
		local f = Instance.new("Folder")
		f.Name = "Soundscape"
		f.Parent = SoundService
		folder = f
	end
	local player = Instance.new("AudioPlayer")
	player.Name = name
	player.Asset = Sounds.IDS[name]
	player.Looping = true
	player.Volume = LOOPS[name].volume
	player.Parent = folder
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
		task.wait(DAY_CHECK_SECONDS)
	end
end

return Soundscape
