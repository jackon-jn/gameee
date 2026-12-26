--!strict
-- Background music (AudioMix.MUSIC): one track at a time, chosen by AudioMix.musicFor from the eclipse, a living boss
-- near the camera, the region and the hour; a change cross-fades over MUSIC_FADE seconds.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AudioMix = require(ReplicatedStorage.Shared.AudioMix)
local CloudAtmosphereConfig = require(ReplicatedStorage.Shared.CloudAtmosphereConfig)
local HubLayout = require(ReplicatedStorage.Shared.HubLayout)
local PlateauLayout = require(ReplicatedStorage.Shared.PlateauLayout)
local WorldLayout = require(ReplicatedStorage.Shared.WorldLayout)
local ZoneDiscovery = require(ReplicatedStorage.Shared.ZoneDiscovery)
local Sounds = require(script.Parent.Parent.Parent.Sounds)

local BOSS_SECONDS = 0.5 -- how often the bosses are looked for
local NOCTIS = { Noctis = true, RealmNoctis = true } -- WorldLayout zone ids

type Track = { player: AudioPlayer, weight: number, nextAt: number }

local Music = {}

local tracks: { [string]: Track } = {}
local bossNear, bossAt = false, 0
local inCapital = false
local stepBack = 1 -- eased toward AudioMix.musicStepBack of the playing track

local function livingBossNear(at: Vector3): boolean
	for _, inst in CollectionService:GetTagged("Enemy") do
		if inst:IsA("Model") and type(inst:GetAttribute("BossId")) == "string" then
			local humanoid = inst:FindFirstChildOfClass("Humanoid")
			if
				humanoid
				and humanoid.Health > 0
				and AudioMix.within(
					(inst:GetPivot().Position - at).Magnitude,
					AudioMix.BOSS_RANGE,
					AudioMix.LEAVE_MARGIN.boss,
					bossNear
				)
			then
				return true
			end
		end
	end
	return false
end

local function track(name: string, folder: Instance): Track
	local existing = tracks[name]
	if existing then
		return existing
	end
	local player = Instance.new("AudioPlayer")
	player.Name = name
	player.Asset = AudioMix.IDS[name]
	player.Looping = AudioMix.MUSIC[name] == 0
	player.Volume = 0
	player.Parent = folder
	Sounds.wire(player)
	local made: Track = { player = player, weight = 0, nextAt = 0 }
	player.Ended:Connect(function()
		made.nextAt = os.clock() + AudioMix.MUSIC[name]
	end)
	tracks[name] = made
	return made
end

-- `night` and `tavern` come from Soundscape, `gain` is Master times the current duck, `dt` the seconds since the last step.
function Music.step(folder: Instance, night: boolean, tavern: boolean, gain: number, dt: number)
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local at = camera.CFrame.Position
	if os.clock() >= bossAt then
		bossAt = os.clock() + BOSS_SECONDS
		bossNear = livingBossNear(at)
	end
	local zone = ZoneDiscovery.zoneAt(WorldLayout.ZONES, at)
	local eclipse = workspace:GetAttribute("Eclipse")
	local eclipsed = type(eclipse) == "number" and eclipse >= 0.5
	local ground = CloudAtmosphereConfig.groundShare(at.Y) -- 0 on the sky isles and islands above
	local fromCentre = math.max(math.abs(at.X), math.abs(at.Z))
	inCapital = AudioMix.within(fromCentre, HubLayout.HALF, AudioMix.LEAVE_MARGIN.capital, inCapital)
	local wanted = AudioMix.musicFor({
		boss = bossNear,
		tavern = tavern,
		underground = zone ~= nil and zone.layer ~= "Overworld",
		eclipse = eclipsed,
		arriving = Players.LocalPlayer:GetAttribute("FirstArrival") == true,
		noctis = zone ~= nil and NOCTIS[zone.id] == true,
		capital = inCapital and ground > 0.5,
		night = night,
	})
	-- the plateau at night is wind only; a fight, a tavern or the eclipse still has its music
	if night and not bossNear and not eclipsed and PlateauLayout.weight(at.X, at.Z) * ground > 0.5 then
		wanted = nil
	end
	if wanted then
		track(wanted, folder)
	end
	local step = dt / AudioMix.MUSIC_FADE
	local back = AudioMix.musicStepBack(wanted or "", workspace:GetAttribute("Weather"), eclipsed)
	stepBack += math.clamp(back - stepBack, -step, step)
	for name, entry in tracks do
		entry.weight = math.clamp(entry.weight + (if name == wanted then step else -step), 0, 1)
		local player = entry.player
		if entry.weight == 0 then
			if player.IsPlaying then
				player:Stop()
			end
			player.TimePosition = 0 -- a track that comes back starts from its beginning
			entry.nextAt = 0
		else
			player.Volume = AudioMix.CUES[name].volume * AudioMix.BUSES.Music * gain * entry.weight * stepBack
			if not player.IsPlaying and os.clock() >= entry.nextAt then
				player.TimePosition = 0
				player:Play()
			end
		end
	end
end

return Music
