--!strict
-- The capital's paving reflects the sky and the lanterns while it is wet, and is matte stone again once it dries
-- (docs/MVP-SPEC.md, tag WetPaving). Local to this client; the build's own Reflectance is 0.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local WeatherConfig = require(ReplicatedStorage.Shared.WeatherConfig)

local TAG = "WetPaving"
local SHINE = 0.28 -- Reflectance of soaked paving
local STEP = 0.02 -- smallest change of wetness worth writing to the parts

local WetPaving = {}

local wetness, shown = 0, 0

local function paint(part: Instance)
	if part:IsA("BasePart") then
		part.Reflectance = SHINE * shown
	end
end

function WetPaving.start()
	CollectionService:GetInstanceAddedSignal(TAG):Connect(paint) -- paving that streams in during the rain
end

-- `rain`, `storm` and `snow` are the weather's eased weights (0..1), not cut indoors: the street stays wet.
function WetPaving.step(dt: number, rain: number, storm: number, snow: number)
	wetness = WeatherConfig.soak(wetness, rain, storm, snow, dt)
	if wetness == shown or (math.abs(wetness - shown) < STEP and wetness > 0 and wetness < 1) then
		return
	end
	shown = wetness
	for _, part in CollectionService:GetTagged(TAG) do
		paint(part)
	end
end

return WetPaving
