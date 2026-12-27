--!strict
-- A slow ribbon of cyan and green light in the northern night sky: upright beams with the sky's own aurora picture
-- (CloudAtmosphereConfig), over the tallest hills, following the camera. Client only; hidden, it writes nothing.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CloudAtmosphereConfig = require(ReplicatedStorage.Shared.CloudAtmosphereConfig)
local EffectBudget = require(ReplicatedStorage.Shared.EffectBudget)
local LightShaft = require(script.Parent.Parent.Parent.LightShaft)

-- by QualityTier, and at most EffectBudget's (one on a phone): each is one big, see-through beam
local CURTAINS = { Ultra = 3, Balanced = 1, Performance = 0 }
local DISTANCE = 1800 -- nearer than far beams that low graphics levels leave out
local LOW, HIGH = 21, 47 -- degrees over the horizon
local LEAN = { 2, -27, 29 } -- degrees east of north, per curtain; the first stands alone on Balanced
local SPREAD = 38 -- degrees a curtain is wide: its picture's sides are clear, so neighbours overlap
local FULL = 0.6 -- the most a curtain covers
local GREEN, CYAN = Color3.fromRGB(80, 255, 190), Color3.fromRGB(84, 170, 255)
local DRIFT_DEGREES, DRIFT_SECONDS = 4, 90 -- the whole ribbon swings slowly
local BREATH_SECONDS = 21 -- each curtain in turn grows weaker and stronger

local player = Players.LocalPlayer

local Aurora = {}

-- The invisible part to keep under the camera; `show` (0 to 1, and WeatherConfig.particleScale); `follow`, every frame,
-- does nothing while hidden. With reduced motion the ribbon stands still.
function Aurora.build(): (Part, (visible: number, scale: number) -> (), (eye: Vector3) -> ())
	local host = LightShaft.host("Aurora")
	local beams: { Beam } = {}
	for i, lean in LEAN do
		local yaw = math.rad(lean)
		local out = Vector3.new(math.sin(yaw), 0, -math.cos(yaw)) * DISTANCE -- north is -Z
		local high, low = Instance.new("Attachment"), Instance.new("Attachment")
		local lift = math.sin(i * 2) * 0.04 -- so the curtains' feet make a wave, not a line
		high.Position = out + Vector3.yAxis * DISTANCE * (math.tan(math.rad(HIGH)) + lift)
		low.Position = out + Vector3.yAxis * DISTANCE * (math.tan(math.rad(LOW)) + lift)
		high.Parent, low.Parent = host, host
		local beam = Instance.new("Beam")
		beam.Attachment0, beam.Attachment1 = high, low -- the picture's top is drawn at Attachment0
		local width = 2 * DISTANCE * math.tan(math.rad(SPREAD / 2))
		beam.Width0, beam.Width1 = width * 1.1, width
		beam.FaceCamera = true
		beam.Segments = 6
		beam.LightEmission, beam.LightInfluence = 1, 0
		beam.Texture = CloudAtmosphereConfig.TEXTURES.aurora
		beam.TextureMode = Enum.TextureMode.Stretch
		beam.TextureSpeed = 0 -- it scrolls by default
		beam.Color = ColorSequence.new(CYAN, GREEN)
		beam.Enabled = false
		beam.Parent = host
		LightShaft.watch(beam)
		beams[i] = beam
	end
	local shown = false
	local covers: { number } = {}
	local function show(visible: number, scale: number)
		local still = GuiService.ReducedMotionEnabled
		local curtains = math.min(
			CURTAINS[player:GetAttribute("QualityTier") :: string] or CURTAINS.Ultra,
			EffectBudget.beams("Aurora", scale)
		)
		shown = visible > 0.01 and curtains > 0
		for i, beam in beams do
			local breath = if still
				then 0.75
				else 0.75 + 0.25 * math.sin(os.clock() / BREATH_SECONDS * 2 * math.pi + i * 2.1)
			local cover = if i <= curtains then math.round(visible * FULL * breath * 100) / 100 else 0
			if cover ~= covers[i] then
				covers[i] = cover
				beam.Enabled = cover > 0
				beam.Transparency = NumberSequence.new(1 - cover) -- one value: a big beam that ends at 1 is not drawn
			end
		end
	end
	return host,
		show,
		function(eye)
			if shown then
				local swing = if GuiService.ReducedMotionEnabled
					then 0
					else math.sin(os.clock() / DRIFT_SECONDS * 2 * math.pi) * math.rad(DRIFT_DEGREES)
				host.CFrame = CFrame.new(eye) * CFrame.Angles(0, swing, 0)
			end
		end
end

return Aurora
