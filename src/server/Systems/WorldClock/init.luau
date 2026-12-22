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
	workspace:SetAttribute("NextWeather", Clock.pickNext(roll, beginAt - lastRare, Omen.starGapScale()))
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

local function setupDebug()
	workspace:GetAttributeChangedSignal("DebugWeather"):Connect(function()
		local id = workspace:GetAttribute("DebugWeather")
		if type(id) ~= "string" or not Clock.WEATHER[id] then
			return
		end
		local t = now()
		if id == "Clear" then
			if workspace:GetAttribute("Weather") ~= "Clear" then
				endWeather(t)
			end
		else
			startWeather(id, t)
		end
	end)
	workspace:GetAttributeChangedSignal("DebugClock"):Connect(function()
		local value = workspace:GetAttribute("DebugClock")
		if type(value) == "number" and value >= 0 and value <= 24 then
			workspace:SetAttribute("CycleStart", now() - Clock.elapsedFor(value))
		end
	end)
end

local WorldClock = {}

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
	scheduleNext(t)
	-- TEMPORARY: on in every server while every player is a dev (DevClock button); restore the IsStudio() gate before public
	setupDebug()
	while true do
		task.wait(TICK)
		tick()
	end
end

return WorldClock
