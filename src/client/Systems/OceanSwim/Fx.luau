--!strict
-- What a swimmer looks like and feels: bubbles, splashes and dash trails for any nearby figure, and for the local player
-- the breath bar beside the figure, the wax-red screen edge and the heartbeat. Calm under ReducedMotionEnabled.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local AudioMix = require(ReplicatedStorage.Shared.AudioMix)
local SwimConfig = require(ReplicatedStorage.Shared.SwimConfig)
local VisualDirection = require(ReplicatedStorage.Shared.VisualDirection)
local Sounds = require(script.Parent.Parent.Parent.Sounds)
local Theme = require(script.Parent.Parent.Parent.Theme)

local DISC = "rbxasset://textures/whiteCircle.png" -- built-in, as in Seascape's foam
local FOAM = Color3.fromRGB(205, 222, 230)
local PALE = Color3.fromRGB(158, 196, 212)

local BUBBLE_LIFT = 4 -- studs a second, each second
local BUBBLE_RATE = 7
local SPLASH_PARTICLES = 34
local TRAILED = { "Left Arm", "Right Arm", "Left Leg", "Right Leg" }

local BAR = Vector2.new(8, 72) -- pixels
local BAR_AT = Vector3.new(2.5, 0.3, 0) -- studs to the right of the figure, as the camera sees it
local BAR_LIFT = Vector2.new(0, 0.8) -- of the bar's own height, on touch: clear of the health bar over the hotbar
local FOLLOW = 5 -- per second: smooths the server's half-second steps
local EDGE = 0.2 -- screen share of each red edge
local EDGE_STEADY, EDGE_BEAT = 0.5, 0.25
local MIN_BPM, MAX_BPM = 55, 130
local BEAT_VOLUME = 0.9

local player = Players.LocalPlayer

local Fx = {}

local function quality(): number
	local tier = VisualDirection.TIERS[player:GetAttribute("QualityTier") :: string] or VisualDirection.TIERS.Ultra
	return 0.4 + 0.6 * tier.motes
end

-- Bubbles ------------------------------------------------------------------------------------

-- Bubbles from a head this many studs under water; nil stops them. The emitter stays with the head.
function Fx.bubbles(head: BasePart, depth: number?)
	local found = head:FindFirstChild("SwimBubbles")
	if not depth then
		if found and found:IsA("ParticleEmitter") then
			found.Enabled = false
		end
		return
	end
	local emitter = found :: ParticleEmitter?
	if not emitter then
		local made = Instance.new("ParticleEmitter")
		made.Name = "SwimBubbles"
		made.Texture = DISC
		made.Color = ColorSequence.new(FOAM)
		made.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.45),
			NumberSequenceKeypoint.new(0.8, 0.6),
			NumberSequenceKeypoint.new(1, 1),
		})
		made.Size = NumberSequence.new(0.12, 0.34)
		made.Speed = NumberRange.new(0.4, 1.4)
		made.SpreadAngle = Vector2.new(180, 180)
		made.Acceleration = Vector3.new(0, BUBBLE_LIFT, 0)
		made.LightInfluence = 1
		made.Parent = head
		emitter = made
	end
	if emitter then
		-- they die before they would rise through the surface
		emitter.Lifetime = NumberRange.new(math.clamp(math.sqrt(2 * depth / BUBBLE_LIFT), 0.2, 2.2))
		emitter.Rate = BUBBLE_RATE * quality()
		emitter.Enabled = true
	end
end

-- Splash -------------------------------------------------------------------------------------

local splashAt: Attachment? = nil
local splashEmitter: ParticleEmitter? = nil

-- `size`: of a swimmer's splash, which is 1. `volume`: the cue's own when left out; 0 is silent.
function Fx.splash(at: Vector3, size: number?, volume: number?)
	local big = size or 1
	if not splashAt or not splashEmitter then
		local anchor = Instance.new("Attachment")
		anchor.Name = "SwimSplash"
		local burst = Instance.new("ParticleEmitter")
		burst.Texture = DISC
		burst.Color = ColorSequence.new(FOAM)
		burst.Transparency = NumberSequence.new(0.25, 1)
		burst.Lifetime = NumberRange.new(0.5, 1)
		burst.SpreadAngle = Vector2.new(38, 38)
		burst.Acceleration = Vector3.new(0, -40, 0)
		burst.Rate = 0
		burst.Parent = anchor
		anchor.Parent = workspace.Terrain
		splashAt, splashEmitter = anchor, burst
	end
	if splashAt and splashEmitter then
		splashAt.WorldPosition = at
		splashEmitter.Size = NumberSequence.new(0.8 * big, 0.1 * big)
		splashEmitter.Speed = NumberRange.new(10 * big, 24 * big)
		splashEmitter:Emit(math.round(SPLASH_PARTICLES * big * quality()))
		if volume ~= 0 then
			Sounds.play("Splash", at, volume)
		end
	end
end

-- Dash trails --------------------------------------------------------------------------------

local function trailOf(limb: BasePart): Trail
	local found = limb:FindFirstChild("SwimTrail")
	if found and found:IsA("Trail") then
		return found
	end
	local trail = Instance.new("Trail")
	trail.Name = "SwimTrail"
	for i, x in { -0.3, 0.3 } do
		local edge = Instance.new("Attachment")
		edge.Name = "SwimTrailEdge"
		edge.Position = Vector3.new(x, -0.9, 0)
		edge.Parent = limb
		if i == 1 then
			trail.Attachment0 = edge
		else
			trail.Attachment1 = edge
		end
	end
	trail.Color = ColorSequence.new(FOAM, PALE)
	trail.Transparency = NumberSequence.new(0.55, 1)
	trail.WidthScale = NumberSequence.new(1, 0.2)
	trail.Lifetime = 0.4
	trail.FaceCamera = true
	trail.LightInfluence = 0.6
	trail.Enabled = false
	trail.Parent = limb
	return trail
end

function Fx.trails(character: Model)
	if GuiService.ReducedMotionEnabled then
		return
	end
	for _, name in TRAILED do
		local limb = character:FindFirstChild(name)
		if limb and limb:IsA("BasePart") then
			local trail = trailOf(limb)
			trail.Enabled = true
			task.delay(SwimConfig.SPIN_TIME, function()
				trail.Enabled = false
			end)
		end
	end
end

-- Breath -------------------------------------------------------------------------------------

type Breath = { bar: BillboardGui, fill: Frame, edges: { Frame }, heart: AudioPlayer }

local breath: Breath? = nil
local goal, shown = SwimConfig.OXYGEN, SwimConfig.OXYGEN
local beat = 0
local stepping: RBXScriptConnection? = nil

local function build(): Breath
	local bar = Instance.new("BillboardGui")
	bar.Name = "BreathBar"
	bar.Size = UDim2.fromOffset(BAR.X, BAR.Y)
	bar.StudsOffset = BAR_AT
	bar.AlwaysOnTop = true
	bar.LightInfluence = 0
	bar.ResetOnSpawn = false
	bar.Enabled = false
	local back = Instance.new("Frame")
	back.Size = UDim2.fromScale(1, 1)
	back.BackgroundColor3 = Theme.INK
	back.BackgroundTransparency = 0.35
	back.BorderSizePixel = 0
	back.Parent = bar
	local fill = Instance.new("Frame")
	fill.AnchorPoint = Vector2.new(0, 1)
	fill.Position = UDim2.fromScale(0, 1)
	fill.BorderSizePixel = 0
	fill.Parent = back
	Theme.stroke(back, Theme.WOOD_DARK, 1, 0)

	-- edges and heartbeat as in MiniBossHeartbeat: no heartbeat sample exists, so the slowed Rumble stands in
	local screen = Theme.screen("Breath", 3)
	screen.ScreenInsets = Enum.ScreenInsets.None -- the red reaches the edges beside a notch too
	local edges = {}
	for _, spec in
		{
			{ pos = UDim2.fromScale(0, 0), size = UDim2.fromScale(1, EDGE), turn = 90 },
			{ pos = UDim2.fromScale(0, 1 - EDGE), size = UDim2.fromScale(1, EDGE), turn = 270 },
			{ pos = UDim2.fromScale(0, 0), size = UDim2.fromScale(EDGE, 1), turn = 0 },
			{ pos = UDim2.fromScale(1 - EDGE, 0), size = UDim2.fromScale(EDGE, 1), turn = 180 },
		}
	do
		local edge = Instance.new("Frame")
		edge.BackgroundColor3 = Theme.WAX
		edge.BackgroundTransparency = 1
		edge.BorderSizePixel = 0
		edge.Position, edge.Size = spec.pos, spec.size
		local fade = Instance.new("UIGradient")
		fade.Rotation = spec.turn
		fade.Transparency = NumberSequence.new(0, 1)
		fade.Parent = edge
		edge.Parent = screen
		table.insert(edges, edge)
	end
	local heart = Instance.new("AudioPlayer")
	heart.Name = "BreathHeartbeat"
	heart.Asset = Sounds.IDS.Rumble
	heart.Looping = true
	heart.PlaybackSpeed = 0.45
	heart.Volume = 0
	heart.Parent = screen
	local out = Instance.new("AudioDeviceOutput")
	out.Parent = screen
	local wire = Instance.new("Wire")
	wire.SourceInstance, wire.TargetInstance = heart, out
	wire.Parent = screen

	bar.Parent = screen.Parent
	return { bar = bar, fill = fill, edges = edges, heart = heart }
end

-- Pale blue while there is plenty, amber at LOW, ember when it runs out.
local function colorAt(seconds: number): Color3
	local low = SwimConfig.LOW
	if seconds > low then
		return Theme.GOLD:Lerp(PALE, math.min(1, (seconds - low) / low))
	end
	return Theme.EMBER:Lerp(Theme.GOLD, seconds / low)
end

local function step(dt: number)
	local ui = breath
	if not ui then
		return
	end
	shown += (goal - shown) * (1 - math.exp(-FOLLOW * dt))
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local showing = shown < SwimConfig.SHOW_BELOW
	ui.bar.Adornee = if root and root:IsA("BasePart") then root else nil
	ui.bar.Enabled = showing and root ~= nil
	ui.bar.SizeOffset = if UserInputService.PreferredInput == Enum.PreferredInput.Touch then BAR_LIFT else Vector2.zero
	ui.fill.Size = UDim2.fromScale(1, shown / SwimConfig.OXYGEN)
	ui.fill.BackgroundColor3 = colorAt(shown)

	local danger = SwimConfig.danger(shown)
	local pulse = 0
	if danger > 0 then
		beat = (beat + dt * math.lerp(MIN_BPM, MAX_BPM, danger) / 60) % 1
		pulse = math.max(math.exp(-beat * 16), if beat >= 0.3 then 0.7 * math.exp(-(beat - 0.3) * 18) else 0)
	end
	local throb = if GuiService.ReducedMotionEnabled then 0 else EDGE_BEAT * pulse
	for _, edge in ui.edges do
		edge.BackgroundTransparency = 1 - danger * (EDGE_STEADY + throb)
	end
	ui.heart.Volume = pulse * danger * BEAT_VOLUME * AudioMix.BUSES.Sfx * AudioMix.BUSES.Master
	if danger > 0 and not ui.heart.IsPlaying then
		ui.heart:Play()
	elseif danger == 0 and ui.heart.IsPlaying then
		ui.heart:Stop()
	end
	if not showing and goal >= SwimConfig.SHOW_BELOW and stepping then
		stepping:Disconnect()
		stepping = nil
	end
end

-- The server's word on the local player's breath in seconds; nil is full.
function Fx.breath(seconds: number?)
	goal = seconds or SwimConfig.OXYGEN
	if goal < SwimConfig.SHOW_BELOW and not stepping then
		breath = breath or build()
		stepping = RunService.PreRender:Connect(step)
	end
end

return Fx
