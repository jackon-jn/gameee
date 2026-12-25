--!strict
-- What is true around the player as a villager is spoken to, and the line that follows (shared VillagerLines).
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.CivilianConfig)
local ReputationConfig = require(ReplicatedStorage.Shared.ReputationConfig)
local StoryQuest = require(ReplicatedStorage.Shared.StoryQuest)
local VillagerLines = require(ReplicatedStorage.Shared.VillagerLines)
local WorldClock = require(ReplicatedStorage.Shared.WorldClock)

local CROWD = 20 -- studs within which another player counts as company

local player = Players.LocalPlayer
local said: { [string]: number } = {}
local rng = Random.new()

local Greeting = {}

local function number(name: string): number
	local value = player:GetAttribute(name)
	return if type(value) == "number" then value else 0
end

local function tags(at: Vector3): { [string]: boolean }
	local now: { [string]: boolean } = {}
	local start = workspace:GetAttribute("CycleStart")
	if type(start) == "number" then
		local hour = WorldClock.phaseAt(workspace:GetServerTimeNow() - start)
		local part = if hour >= 5 and hour < 11
			then "morning"
			elseif hour >= 11 and hour < 17 then "day"
			elseif hour >= 17 and hour < 21 then "evening"
			else "night"
		now[part] = true
	end
	local weather = tostring(workspace:GetAttribute("Weather"))
	now.rain = weather == "Rain" or weather == "Storm" -- a storm rains too
	now.storm = weather == "Storm"
	now.snow = weather == "Snow"
	now.fog = weather == "Fog"
	now.starfall = weather == "Starfall"
	now.clear = weather == "Clear" and not now.night -- those lines talk of sun and washing
	local standing = ReputationConfig.standing(number("Reputation"), number("Bounty"))
	now.hero = standing == "Hero"
	now.shady = standing ~= "Hero" and standing ~= "Neutral"
	now.newcomer = StoryQuest.STEPS[StoryQuest.clamp(player:GetAttribute("StoryStep"))] ~= nil
	for _, model in CollectionService:GetTagged("Enemy") do
		if model:IsA("Model") and (model:GetAttribute("BossId") ~= nil or model:HasTag("MiniBoss")) then
			if (model:GetPivot().Position - at).Magnitude <= Config.VILLAGE_BOSS then
				now.boss = true
			end
		end
	end
	for _, other in Players:GetPlayers() do
		local character = if other ~= player then other.Character else nil
		if character and (character:GetPivot().Position - at).Magnitude <= CROWD then
			now.crowd = true
		end
	end
	local deed = player:GetAttribute("Deed")
	if type(deed) == "string" then
		now[deed] = true
	end
	return now
end

-- The line a villager of `race` standing at `root` says now; nil when everything fitting was said lately.
function Greeting.line(race: string, root: BasePart): string?
	local line = VillagerLines.pick(race, tags(root.Position), said, os.clock(), rng:NextNumber())
	local name = player:GetAttribute("DeedName")
	return line and (line:gsub("{name}", if type(name) == "string" then name else "them"))
end

return Greeting
