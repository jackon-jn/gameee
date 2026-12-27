--!strict
-- Red rays that fan out below the eclipse's black sun, thin at the disc and wide and clear at the far end. They sway a
-- little, very slowly, and never flicker. Ambience owns the disc they hang on, which has to face the camera.
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local EffectBudget = require(ReplicatedStorage.Shared.EffectBudget)
local LightShaft = require(script.Parent.Parent.Parent.LightShaft)

local COLOR = Color3.fromRGB(255, 80, 50)
local STRENGTH = 0.2
local SPREAD = math.rad(75) -- to each side of straight down
local LENGTH = 460 -- studs, at the disc's 900 from the camera
local SWAY, SWAY_SECONDS = math.rad(2), 8

local EclipseRays = {}

-- `radius`: the disc's, in studs. Returns the function that shows them: how much (0..1) and WeatherConfig.particleScale.
function EclipseRays.build(disc: BasePart, radius: number): (number, number) -> ()
	LightShaft.warm() -- here because this runs once, as the client starts
	local rays: { LightShaft.Shaft } = {}
	for _ = 1, EffectBudget.BEAMS.Eclipse.pc do
		table.insert(rays, LightShaft.shaft(disc, COLOR, 1))
	end
	local laid = 0 -- how many rays stand still in their places (reduced motion): they are placed only once
	return function(share: number, scale: number)
		local count = EffectBudget.beams("Eclipse", scale)
		local still = GuiService.ReducedMotionEnabled
		local lay = not still or laid ~= count
		for i, ray in rays do
			local shown = i <= count and share > 0
			LightShaft.show(ray, if shown then share * STRENGTH else 0)
			if shown and lay then
				local angle = SPREAD * (2 * (i - 0.5) / count - 1)
				if not still then
					angle += SWAY * math.sin(os.clock() * 2 * math.pi / SWAY_SECONDS + i * 1.7)
				end
				local way = Vector3.new(math.sin(angle), -math.cos(angle), 0)
				local length = if i % 2 == 0 then LENGTH * 0.7 else LENGTH -- uneven, as drawn rays are
				LightShaft.place(ray, way * radius * 1.05, way * (radius + length), radius * 0.3, radius * 1.1)
			end
		end
		if not still then
			laid = 0
		elseif share > 0 then
			laid = count
		end
	end
end

return EclipseRays
