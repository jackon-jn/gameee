--!strict
-- Runs the day/night cycle and the weather schedule, fires lightning, and reports active conditions.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Net = require(ReplicatedStorage.Shared.Net)
local Clock = require(ReplicatedStorage.Shared.WorldClock)

local ROD_TAG = "LightningRod"
local ROD_LIFT = Vector3.new(0, 2, 0)
local GROUND_RADIUS = 200
local TICK = 1

local rng = Random.new()
local nextLightningAt = 0
-- A forced weather (admin, debug) holds until `endsAt`, then the timetable takes over again.
local forced: { id: string, endsAt: number }? = nil

local function now(): number
	return workspace:GetServerTimeNow()
end

-- Writes what the timetable (or a forced weather) says for server time `t`. An attribute fires only when it changes.
local function show(t: number)
	if forced and t >= forced.endsAt then
		forced = nil
	end
	local id: string, endsAt = Clock.weatherAt(t)
	if forced then
		id, endsAt = forced.id, if forced.id == "Clear" then 0 else forced.endsAt
	end
	if id == "Storm" and workspace:GetAttribute("Weather") ~= "Storm" then
		nextLightningAt = t + rng:NextNumber(Clock.LIGHTNING_MIN, Clock.LIGHTNING_MAX)
	end
	workspace:SetAttribute("Weather", id)
	workspace:SetAttribute("WeatherEndsAt", endsAt)
	local nextId, nextAt = "", 0
	if id == "Clear" then
		nextId, nextAt = Clock.nextWeather(if forced then forced.endsAt else t)
	end
	workspace:SetAttribute("NextWeather", nextId)
	workspace:SetAttribute("NextWeatherAt", nextAt)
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
	show(t)
	if workspace:GetAttribute("Weather") == "Storm" and t >= nextLightningAt then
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
	local weather = Clock.WEATHER[id]
	if not weather then
		return false
	end
	local t = now()
	if id ~= "Clear" then
		forced = { id = id, endsAt = t + weather.duration }
	else -- hold Clear over what the timetable still has running
		local running, endsAt = Clock.weatherAt(t)
		forced = if running ~= "Clear" then { id = id :: string, endsAt = endsAt } else nil
	end
	show(t)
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

-- Active conditions for Mutations and fish: "Night", the current weather when not Clear, and "Eclipse".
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
	if workspace:GetAttribute("Eclipse") == 1 then
		table.insert(result, "Eclipse")
	end
	return result
end

function WorldClock.start()
	Net.declare("World.Lightning")
	local t = now()
	workspace:SetAttribute("CycleStart", t // Clock.CYCLE * Clock.CYCLE) -- unix time: the same hour on every server
	workspace:SetAttribute("Eclipse", 0)
	show(t)
	if RunService:IsStudio() then
		setupDebug()
	end
	while true do
		task.wait(TICK)
		tick()
	end
end

return WorldClock
