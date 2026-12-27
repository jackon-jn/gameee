--!strict
-- The capital bell, at parts tagged AmbientLoop with Loop = "BellTower": a stroke at dawn, noon, dusk and midnight, and a
-- slow low one now and then while a storm lasts. It carries far, and the farther the camera the duller it sounds (a low-pass set at each stroke).
local Debris = game:GetService("Debris")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AudioMix = require(ReplicatedStorage.Shared.AudioMix)
local WorldClock = require(ReplicatedStorage.Shared.WorldClock)

local RANGE = 900 -- studs where it falls silent (a part's `Range` overrides)
local FULL_SHARE = 0.1
local NEAR_HZ, FAR_HZ = 12000, 700
local STORM_GAP_MIN, STORM_GAP_MAX = 60, 90 -- seconds between the low strokes of a storm
local STORM_SPEED = 0.6 -- playback speed of the low stroke: deeper and longer
local LENGTH = 53 -- seconds of the recording; a stroke is destroyed only after it has rung out
-- Ambience tolls the small bell at dawn and dusk for about 13 s; the tower answers after it, not on top of it
local AFTER_TOLLS = 14
local TOLLED = { WorldClock.DAWN_CLOCK, WorldClock.DUSK_CLOCK }
local QUIET = { 12, 0 } -- noon and midnight

local Bell = {}
Bell.NAME = "BellTower"

local towers: { [BasePart]: number } = {} -- part -> range
local lastClock: number? = nil
local nextStorm = 0

function Bell.add(part: BasePart, range: number?)
	towers[part] = range or RANGE
end

local function strike(folder: Instance, gain: number, speed: number)
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	for part, range in towers do
		if not part:IsDescendantOf(workspace) then
			towers[part] = nil
			continue
		end
		local distance = (part.Position - camera.CFrame.Position).Magnitude
		if distance >= range then
			continue
		end
		local player = Instance.new("AudioPlayer")
		player.Name = "BellStroke"
		player.Asset = AudioMix.IDS.TowerBell
		player.PlaybackSpeed = speed
		player.Volume = AudioMix.CUES.TowerBell.volume * AudioMix.BUSES.Sfx * gain
		local filter = Instance.new("AudioFilter")
		filter.FilterType = Enum.AudioFilterType.Lowpass12dB
		filter.Frequency = NEAR_HZ * (FAR_HZ / NEAR_HZ) ^ (distance / range)
		filter.Parent = player
		local emitter = Instance.new("AudioEmitter")
		emitter.Name = "BellStroke"
		emitter:SetDistanceAttenuation({ [0] = 1, [range * FULL_SHARE] = 1, [range] = 0 })
		emitter.Parent = part
		local into = Instance.new("Wire")
		into.SourceInstance = player
		into.TargetInstance = filter
		into.Parent = player
		local out = Instance.new("Wire")
		out.SourceInstance = filter
		out.TargetInstance = emitter
		out.Parent = emitter
		player.Parent = folder
		player:Play()
		Debris:AddItem(player, LENGTH / speed + 1)
		Debris:AddItem(emitter, LENGTH / speed + 1)
	end
end

function Bell.step(folder: Instance, gain: number)
	local now = Lighting.ClockTime
	local last = lastClock
	lastClock = now
	if last then
		if AudioMix.clockPassed(last, now, QUIET) then
			strike(folder, gain, 1)
		elseif AudioMix.clockPassed(last, now, TOLLED) then
			task.delay(AFTER_TOLLS, strike, folder, gain, 1)
		end
	end
	if workspace:GetAttribute("Weather") == "Storm" and os.clock() >= nextStorm then
		nextStorm = os.clock() + math.random(STORM_GAP_MIN, STORM_GAP_MAX)
		strike(folder, gain, STORM_SPEED)
	end
end

return Bell
