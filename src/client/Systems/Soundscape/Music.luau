--!strict
-- Background music (AudioMix.MUSIC): one track at a time, chosen by AudioMix.musicFor from the eclipse, the region and
-- the hour; AudioMix.direct puts an awake boss near the camera over it and says how fast each change fades.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AudioMix = require(ReplicatedStorage.Shared.AudioMix)
local CloudAtmosphereConfig = require(ReplicatedStorage.Shared.CloudAtmosphereConfig)
local HubLayout = require(ReplicatedStorage.Shared.HubLayout)
local Kingdoms = require(ReplicatedStorage.Shared.Kingdoms)
local PlateauLayout = require(ReplicatedStorage.Shared.PlateauLayout)
local WorldLayout = require(ReplicatedStorage.Shared.WorldLayout)
local ZoneDiscovery = require(ReplicatedStorage.Shared.ZoneDiscovery)
local Sounds = require(script.Parent.Parent.Parent.Sounds)

local BOSS_SECONDS = 0.5 -- how often the bosses are looked for

type Track = { player: AudioPlayer, weight: number, nextAt: number, leftAt: number? }

local Music = {}

local tracks: { [string]: Track } = {}
local fought: Model? = nil -- the boss whose theme plays; only this one keeps hold over the leave margin
local bossAt = 0
local inCapital = false
local stepBack = 1 -- eased toward AudioMix.musicStepBack of the playing track
local director = AudioMix.newDirector()
local hush = 1 -- the ambience's share: down in the silence before a boss theme

-- The boss already fought while it holds, else any living one within range.
local function livingBossNear(at: Vector3): Model?
	local found: Model? = nil
	for _, inst in CollectionService:GetTagged("Enemy") do
		-- a lurking mini-boss has Awake = false; the other bosses never set it
		if
			inst:IsA("Model")
			and type(inst:GetAttribute("BossId")) == "string"
			and inst:GetAttribute("Awake") ~= false
		then
			local humanoid = inst:FindFirstChildOfClass("Humanoid")
			if
				humanoid
				and humanoid.Health > 0
				and AudioMix.within(
					(inst:GetPivot().Position - at).Magnitude,
					AudioMix.BOSS_RANGE,
					AudioMix.LEAVE_MARGIN.boss,
					inst == fought
				)
			then
				if inst == fought then
					return inst
				end
				found = inst
			end
		end
	end
	return found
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
		made.nextAt = os.clock() + AudioMix.MUSIC[name] * (1 + math.random()) -- a rest of ambience alone
		player.TimePosition = 0
	end)
	tracks[name] = made
	return made
end

-- Times the ambience in Soundscape.
function Music.hush(): number
	return hush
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
		fought = livingBossNear(at)
	end
	local zone = ZoneDiscovery.zoneAt(WorldLayout.ZONES, at)
	local realm = Kingdoms.realmAt(WorldLayout.ZONES, at)
	local key = AudioMix.regionKey(if zone then zone.id else nil, realm, at)
	local eclipse = workspace:GetAttribute("Eclipse")
	local eclipsed = type(eclipse) == "number" and eclipse >= 0.5
	local ground = CloudAtmosphereConfig.groundShare(at.Y) -- 0 on the sky isles and islands above
	local fromCentre = math.max(math.abs(at.X), math.abs(at.Z))
	inCapital = AudioMix.within(fromCentre, HubLayout.HALF, AudioMix.LEAVE_MARGIN.capital, inCapital)
	local explore = AudioMix.musicFor({
		boss = false, -- AudioMix.direct puts the boss over this
		tavern = tavern,
		underground = zone ~= nil and zone.layer ~= "Overworld",
		eclipse = eclipsed,
		arriving = Players.LocalPlayer:GetAttribute("FirstArrival") == true,
		region = AudioMix.REGIONS[key],
		capital = inCapital and ground > 0.5,
		night = night,
	})
	-- the plateau at night is wind only; a fight, a tavern or the eclipse still has its music
	if night and not eclipsed and PlateauLayout.weight(at.X, at.Z) * ground > 0.5 then
		explore = nil
	end
	local now = os.clock()
	local shot = Players.LocalPlayer:GetAttribute("BossShot") == true -- set by BossPresentation while its entrance runs
	local wanted = AudioMix.direct(director, now, key, explore, fought ~= nil, shot)
	if wanted then
		track(wanted, folder)
	end
	local quiet = if director.phase == "hush" then AudioMix.BOSS.duck else 1
	local hushStep = dt / AudioMix.BOSS.fadeOut
	hush += math.clamp(quiet - hush, -hushStep, hushStep)
	local back = AudioMix.musicStepBack(wanted or "", workspace:GetAttribute("Weather"), eclipsed)
	local step = dt / AudioMix.MUSIC_FADE
	stepBack += math.clamp(back - stepBack, -step, step)
	for name, entry in tracks do
		local change = if name == wanted then dt / director.fadeIn else -dt / director.fadeOut
		entry.weight = math.clamp(entry.weight + change, 0, 1)
		local player = entry.player
		if entry.weight == 0 then
			if player.IsPlaying then
				player:Stop() -- TimePosition stays, so a border crossed back and forth does not restart it
			end
			entry.leftAt = entry.leftAt or now
		else
			if entry.leftAt and now - entry.leftAt > AudioMix.REVISIT then
				player.TimePosition = 0 -- long gone: from its beginning, with no rest first
				entry.nextAt = 0
			end
			entry.leftAt = nil
			player.Volume = AudioMix.CUES[name].volume * AudioMix.BUSES.Music * gain * entry.weight * stepBack
			if not player.IsPlaying and now >= entry.nextAt then
				player:Play()
			end
		end
	end
end

return Music
