--!strict
-- The capital bell, at parts tagged AmbientLoop with Loop = "BellTower": a stroke on every in-game hour, and a slow low one
-- while a storm lasts. It carries far, and the farther the camera the duller it sounds (a low-pass set at each stroke).
local Debris = game:GetService("Debris")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AudioMix = require(ReplicatedStorage.Shared.AudioMix)

local RANGE = 900 -- studs where it falls silent (a part's `Range` overrides)
local FULL_SHARE = 0.1
local NEAR_HZ, FAR_HZ = 12000, 700
local STORM_EVERY = 25 -- seconds between the low strokes of a storm
local STORM_SPEED = 0.6 -- playback speed of the low stroke: deeper and longer
local TAIL = 20 -- seconds until a stroke is destroyed

local Bell = {}
Bell.NAME = "BellTower"

local towers: { [BasePart]: number } = {} -- part -> range
local lastHour: number? = nil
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
		player.Asset = AudioMix.IDS.Bell
		player.PlaybackSpeed = speed
		player.Volume = AudioMix.CUES.Bell.volume * AudioMix.BUSES.Sfx * gain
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
		Debris:AddItem(player, TAIL)
		Debris:AddItem(emitter, TAIL)
	end
end

function Bell.step(folder: Instance, gain: number)
	local hour = math.floor(Lighting.ClockTime)
	-- not at join, and not for a jump (a realm's fixed clock, the debug clock)
	if lastHour and hour == (lastHour + 1) % 24 then
		strike(folder, gain, 1)
	end
	lastHour = hour
	if workspace:GetAttribute("Weather") == "Storm" and os.clock() >= nextStorm then
		nextStorm = os.clock() + STORM_EVERY
		strike(folder, gain, STORM_SPEED)
	end
end

return Bell
