--!strict
-- Reverb and muffling by place: one AudioEqualizer + AudioReverb chain between the camera's default AudioListener and its
-- AudioDeviceOutput, so every 3D sound passes through it. No listener or output found: nothing is touched.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AudioMix = require(ReplicatedStorage.Shared.AudioMix)
local WorldLayout = require(ReplicatedStorage.Shared.WorldLayout)
local ZoneDiscovery = require(ReplicatedStorage.Shared.ZoneDiscovery)
local Underwater = require(script.Parent.Parent.Underwater)
local Sounds = require(script.Parent.Parent.Parent.Sounds)

local TICK_SECONDS = 0.1
local PLAZA_RADIUS = 150 -- studs from the origin: the Hub zone's open square
local FLAT = 0.05 -- dB under which an equalizer band counts as flat

type Chain = {
	listener: AudioListener,
	wire: Wire, -- the engine's listener wire, now ending at the equalizer
	output: Instance,
	eq: AudioEqualizer,
	reverb: AudioReverb,
}

local Space = {}

local chain: Chain? = nil
local current: AudioMix.Space = AudioMix.SPACES.Open -- the numbers on the chain now
local from: AudioMix.Space = current
local to: AudioMix.Space = AudioMix.SPACES.Open
local progress = 1
local applied = false -- the chain holds `to`'s numbers

local function build(): Chain?
	local camera = workspace.CurrentCamera
	local listener = if camera then camera:FindFirstChildOfClass("AudioListener") else nil
	if not listener then
		return nil
	end
	for _, found in listener:GetConnectedWires("Output") do
		if found:IsA("Wire") and found.TargetInstance and found.TargetInstance:IsA("AudioDeviceOutput") then
			local output = found.TargetInstance
			local eq = Instance.new("AudioEqualizer")
			eq.MidRange = NumberRange.new(400, 4000)
			eq.Bypass = true
			local reverb = Instance.new("AudioReverb")
			reverb.DryLevel = 0
			reverb.Bypass = true
			local toReverb = Instance.new("Wire")
			toReverb.SourceInstance = eq
			toReverb.TargetInstance = reverb
			local toOutput = Instance.new("Wire")
			toOutput.SourceInstance = reverb
			toOutput.TargetInstance = output
			for _, inst in { eq, reverb, toReverb, toOutput } :: { Instance } do
				inst.Parent = listener
			end
			found.TargetInstance = eq
			applied = false
			return { listener = listener, wire = found, output = output, eq = eq, reverb = reverb }
		end
	end
	return nil
end

-- The chain is lost when its listener goes (a new camera brings a new one) or something destroys a part of it.
local function alive(c: Chain): boolean
	return c.listener:IsDescendantOf(game) and c.reverb.Parent == c.listener and c.eq.Parent == c.listener
end

local function apply(c: Chain, s: AudioMix.Space)
	c.reverb.WetLevel = s.wet
	c.reverb.DecayTime = s.decay
	c.reverb.Bypass = s.wet <= -70
	c.eq.LowGain, c.eq.MidGain, c.eq.HighGain = s.low, s.mid, s.high
	c.eq.Bypass = math.abs(s.low) < FLAT and math.abs(s.mid) < FLAT and math.abs(s.high) < FLAT
end

local function nameAt(position: Vector3): string
	local zone = ZoneDiscovery.zoneAt(WorldLayout.ZONES, position)
	local cave = zone ~= nil and zone.layer ~= "Overworld"
	local plaza = zone ~= nil and zone.id == "Hub" and Vector3.new(position.X, 0, position.Z).Magnitude < PLAZA_RADIUS
	return AudioMix.spaceName(Underwater.share() > 0.5, cave, plaza)
end

function Space.start()
	local target = "Open"
	while true do
		task.wait(TICK_SECONDS)
		Sounds.muffle(Underwater.share()) -- the 2D sounds, which never pass the listener
		if chain and not alive(chain) then
			-- the engine's wire may outlive the chain: give it its output back so nothing goes silent
			if chain.wire.Parent then
				chain.wire.TargetInstance = chain.output
			end
			chain = nil
		end
		chain = chain or build()
		local camera = workspace.CurrentCamera
		if chain and camera then
			local name = nameAt(camera.CFrame.Position)
			if name ~= target then
				target = name
				from, to, progress = current, AudioMix.SPACES[name], 0
			end
			if progress < 1 or not applied then
				progress = math.min(1, progress + TICK_SECONDS / AudioMix.SPACE_BLEND)
				local k = progress
				current = {
					wet = from.wet + (to.wet - from.wet) * k,
					decay = from.decay + (to.decay - from.decay) * k,
					low = from.low + (to.low - from.low) * k,
					mid = from.mid + (to.mid - from.mid) * k,
					high = from.high + (to.high - from.high) * k,
				}
				apply(chain, current)
				applied = progress >= 1
			end
		end
	end
end

return Space
