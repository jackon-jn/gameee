--!strict
-- Runs the day/night cycle and the weather schedule, fires lightning, and reports active conditions.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Net = require(ReplicatedStorage.Shared.Net)
local Clock = require(ReplicatedStorage.Shared.WorldClock)
local Omen = require(script.Parent.Omen)

local ROD_TAG = "LightningRod"
local ROD_LIFT = Vector3.new(0, 2, 0)
local GROUND_RADIUS = 200
local TICK = 1

local rng = Random.new()
local lastRare = 0
local lastWeather: string? = nil
local nextLightningAt = 0

local function roll(): number
	return rng:NextNumber()
end

local function now(): number
	return workspace:GetServerTimeNow()
end

-- Picks the next weather and when it begins, `from` being the moment the previous one ended.
local function scheduleNext(from: number)
	local beginAt = from + rng:NextNumber(Clock.GAP_MIN, Clock.GAP_MAX)
	workspace:SetAttribute("NextWeather", Clock.pickNext(roll, beginAt - lastRare, Omen.starGapScale(), lastWeather))
	workspace:SetAttribute("NextWeatherAt", beginAt)
end

local function endWeather(at: number)
	workspace:SetAttribute("Weather", "Clear")
	workspace:SetAttribute("WeatherEndsAt", 0)
	scheduleNext(at)
end

local function startWeather(id: string, at: number)
	local weather = Clock.WEATHER[id]
	if weather.rare then
		lastRare = at
	end
	lastWeather = id
	workspace:SetAttribute("Weather", id)
	workspace:SetAttribute("WeatherEndsAt", at + weather.duration)
	workspace:SetAttribute("NextWeather", "")
	workspace:SetAttribute("NextWeatherAt", 0)
	nextLightningAt = at + rng:NextNumber(Clock.LIGHTNING_MIN, Clock.LIGHTNING_MAX)
end

local function weatherCentre(): Vector3
	local centre = CollectionService:GetTagged("WeatherCentre")[1]
	if centre and centre:IsA("BasePart") then
		return centre.Position
	elseif centre and centre:IsA("Model") then
		return centre:GetPivot().Position
	end
	return Vector3.zero
end

local function strikeLightning(at: number)
	local position: Vector3
	local rods = {}
	for _, rod in CollectionService:GetTagged(ROD_TAG) do
		if rod:IsA("BasePart") then
			table.insert(rods, rod)
		end
	end
	if #rods > 0 and rng:NextNumber() < 0.5 then
		local rod = rods[rng:NextInteger(1, #rods)]
		rod:SetAttribute("ChargedUntil", at + Clock.ROD_CHARGE)
		position = rod.Position + ROD_LIFT
	else
		local angle = rng:NextNumber(0, 2 * math.pi)
		local distance = GROUND_RADIUS * math.sqrt(rng:NextNumber())
		position = weatherCentre() + Vector3.new(math.cos(angle) * distance, 0, math.sin(angle) * distance)
	end
	Net.fireAll("World.Lightning", position)
end

local function tick()
	local t = now()
	local weather = workspace:GetAttribute("Weather")
	if weather == "Clear" then
		local at = workspace:GetAttribute("NextWeatherAt")
		local id = workspace:GetAttribute("NextWeather")
		if type(at) == "number" and type(id) == "string" and t >= at and Clock.WEATHER[id] then
			startWeather(id, t)
		end
		return
	end
	local endsAt = workspace:GetAttribute("WeatherEndsAt")
	if type(endsAt) == "number" and t >= endsAt then
		endWeather(t)
	elseif weather == "Storm" and t >= nextLightningAt then
		strikeLightning(t)
		nextLightningAt = t + rng:NextNumber(Clock.LIGHTNING_MIN, Clock.LIGHTNING_MAX)
	end
end

local WorldClock = {}

-- The three force functions change the world for everyone on this server, a live one too: the caller checks who asks
-- (docs/spec/PHASE1.md, Admin commands).

-- Moves the day/night cycle so that the clock reads `hour` (0 to 24) now; it runs on from there.
function WorldClock.forceHour(hour: number)
	local start = Clock.cycleStartFor(now(), hour)
	if start then
		workspace:SetAttribute("CycleStart", start)
	end
end

-- Starts a weather now ("Clear" ends the current one); false for an id that is not in Clock.WEATHER.
function WorldClock.forceWeather(id: string): boolean
	if not Clock.WEATHER[id] then
		return false
	end
	local t = now()
	if id ~= "Clear" then
		startWeather(id, t)
	elseif workspace:GetAttribute("Weather") ~= "Clear" then
		endWeather(t)
	end
	return true
end

-- The eclipse stays until it is turned off; clients ease towards the workspace attribute `Eclipse`.
function WorldClock.forceEclipse(on: boolean)
	workspace:SetAttribute("Eclipse", if on then 1 else 0)
end

local function setupDebug()
	workspace:GetAttributeChangedSignal("DebugWeather"):Connect(function()
		local id = workspace:GetAttribute("DebugWeather")
		if type(id) == "string" then
			WorldClock.forceWeather(id)
		end
	end)
	workspace:GetAttributeChangedSignal("DebugClock"):Connect(function()
		WorldClock.forceHour(workspace:GetAttribute("DebugClock") :: any)
	end)
	workspace:GetAttributeChangedSignal("DebugEclipse"):Connect(function()
		WorldClock.forceEclipse(workspace:GetAttribute("DebugEclipse") == true)
	end)
end

-- Active conditions for Mutations.roll: "Night" and the current weather when not Clear.
function WorldClock.conditions(): { string }
	local result = {}
	local start = workspace:GetAttribute("CycleStart")
	if type(start) == "number" then
		local _, isNight = Clock.phaseAt(now() - start)
		if isNight then
			table.insert(result, "Night")
		end
	end
	local weather = workspace:GetAttribute("Weather")
	if type(weather) == "string" and weather ~= "Clear" then
		table.insert(result, weather)
	end
	return result
end

function WorldClock.start()
	Net.declare("World.Lightning")
	local t = now()
	lastRare = t
	workspace:SetAttribute("CycleStart", t - Clock.elapsedFor(Clock.START_CLOCK))
	workspace:SetAttribute("Weather", "Clear")
	workspace:SetAttribute("WeatherEndsAt", 0)
	workspace:SetAttribute("Eclipse", 0)
	scheduleNext(t)
	if RunService:IsStudio() then
		setupDebug()
	end
	while true do
		task.wait(TICK)
		tick()
	end
end

return WorldClock
