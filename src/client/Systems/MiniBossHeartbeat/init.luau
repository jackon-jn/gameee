--!strict
-- Mini-boss proximity warning: within 300 studs of a living MiniBoss a heartbeat starts (a pitched-down looping rumble
-- pulsed lub-dub) and the screen edges flash red with each beat; faster and stronger up to 50 studs. No heartbeat
-- sample exists in Sounds, so the lava rumble (EmberLoop) stands in. The player's own broken limbs beat the same heart, without the
-- red edges. Nothing plays or runs per frame when neither calls for it or the player is dead. With reduced motion the
-- edges hold a steady red instead of flashing.
local CollectionService = game:GetService("CollectionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AudioMix = require(ReplicatedStorage.Shared.AudioMix)
local Limbs = require(ReplicatedStorage.Shared.Limbs)
local WorldClock = require(ReplicatedStorage.Shared.WorldClock)
local Sounds = require(script.Parent.Parent.Sounds)
local Steady = require(script.Parent.Parent.Steady)
local Theme = require(script.Parent.Parent.Theme)

local FAR, NEAR = 300, 50 -- studs: the heartbeat starts at FAR and is strongest at NEAR
local POLL = 0.1 -- seconds between searches for bosses
local MIN_BPM, MAX_BPM = 50, 140
local MAX_VOLUME = 2.3 -- the recording is 2.5 times quieter than the one this level was set for
local EDGE = 0.22 -- screen share each edge vignette covers

local player = Players.LocalPlayer

local MiniBossHeartbeat = {}

local edges: { Frame } = {}
local sound: AudioPlayer? = nil
local closeness = 0 -- 0 when no boss is near, up to 1 at NEAR
local strain = 0 -- what the player's own injuries ask for, 0 to 1
local phase = 0

local function build()
	local screen = Theme.screen("BossHeartbeat", 3)
	screen.IgnoreGuiInset = true
	local specs: { { pos: UDim2, size: UDim2, rot: number } } = {
		{ pos = UDim2.fromScale(0, 0), size = UDim2.fromScale(1, EDGE), rot = 90 },
		{ pos = UDim2.fromScale(0, 1 - EDGE), size = UDim2.fromScale(1, EDGE), rot = 270 },
		{ pos = UDim2.fromScale(0, 0), size = UDim2.fromScale(EDGE, 1), rot = 0 },
		{ pos = UDim2.fromScale(1 - EDGE, 0), size = UDim2.fromScale(EDGE, 1), rot = 180 },
	}
	for _, spec in specs do
		local edge = Instance.new("Frame")
		edge.BackgroundColor3 = Color3.fromRGB(150, 10, 10)
		edge.BorderSizePixel = 0
		edge.Position = spec.pos
		edge.Size = spec.size
		edge.BackgroundTransparency = 1
		local fade = Instance.new("UIGradient")
		fade.Rotation = spec.rot
		fade.Transparency = NumberSequence.new(0, 1) -- solid at the screen edge, clear toward the middle
		fade.Parent = edge
		edge.Parent = screen
		table.insert(edges, edge)
	end

	local id = Sounds.IDS.EmberLoop
	if id and id ~= "" then
		local audio = Instance.new("AudioPlayer")
		audio.Name = "BossHeartbeat"
		audio.Asset = id
		audio.Looping = true
		audio.PlaybackSpeed = 0.45
		audio.Volume = 0
		audio.Parent = screen
		Sounds.wire(audio)
		sound = audio
	end
end

-- Distance to the nearest living MiniBoss, or nil.
local function nearestBoss(from: Vector3): number?
	local best: number? = nil
	for _, model in CollectionService:GetTagged("MiniBoss") do
		if model:IsA("Model") and model:GetAttribute("Alive") == true then
			local part = model.PrimaryPart
			if part then
				local d = (part.Position - from).Magnitude
				if best == nil or d < best then
					best = d
				end
			end
		end
	end
	return best
end

local function poll()
	closeness, strain = 0, 0
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not root or not root:IsA("BasePart") or not humanoid or humanoid.Health <= 0 then
		return
	end
	local start = workspace:GetAttribute("CycleStart")
	local night = false
	if type(start) == "number" then
		local _, dark = WorldClock.phaseAt(workspace:GetServerTimeNow() - start)
		night = dark
	end
	strain = Limbs.heartbeat(character, night)
	local d = nearestBoss(root.Position)
	if d and d <= FAR then
		closeness = 1 - (math.clamp(d, NEAR, FAR) - NEAR) / (FAR - NEAR)
	end
end

local function step(dt: number)
	local level = math.max(closeness, strain)
	local pulse = 0
	if level > 0 then
		phase = (phase + dt * (MIN_BPM + (MAX_BPM - MIN_BPM) * level) / 60) % 1
		local lub = math.exp(-phase * 16)
		local dub = if phase >= 0.3 then 0.7 * math.exp(-(phase - 0.3) * 18) else 0
		pulse = math.max(lub, dub)
	end
	local red = if GuiService.ReducedMotionEnabled then 0.4 else pulse
	for _, edge in edges do
		edge.BackgroundTransparency = 1 - red * closeness * 0.65
	end
	if sound then
		sound.Volume = pulse * level * MAX_VOLUME * AudioMix.BUSES.Sfx * AudioMix.BUSES.Master
		if level > 0 and not sound.IsPlaying then
			sound:Play()
		elseif level == 0 and sound.IsPlaying then
			sound:Stop()
		end
	end
end

function MiniBossHeartbeat.start()
	build()
	local beating: RBXScriptConnection? = nil
	local function look()
		poll()
		if closeness > 0 or strain > 0 then
			beating = beating or RunService.RenderStepped:Connect(step)
		elseif beating then
			beating:Disconnect()
			beating = nil
			step(0) -- level 0: clears the edges and stops the sound
		end
	end
	while true do
		Steady.step("MiniBossHeartbeat", look)
		task.wait(POLL)
	end
end

return MiniBossHeartbeat
