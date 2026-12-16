--!strict
-- StoryTriggers (server): a Part tagged StoryTriggerZone with LineId (a Chronicle.LINES key) and Once (default true)
-- fires that Chronicler line to a player who walks into it. Once = fire once per player per session. Clients send nothing.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Chronicle = require(ReplicatedStorage.Shared.Chronicle)
local Net = require(ReplicatedStorage.Shared.Net)

local TAG = "StoryTriggerZone"
local TICK = 0.5 -- seconds between position checks

local StoryTriggers = {}

Net.declare("Chronicle.Line") -- already declared by other systems; declaring again only fetches the same remote

local inside: { [Player]: { [BasePart]: boolean } } = {} -- zones each player is in now
local fired: { [Player]: { [BasePart]: boolean } } = {} -- Once zones already shown to each player
local warned: { [BasePart]: boolean } = {}

local function contains(zone: BasePart, position: Vector3): boolean
	local local3 = zone.CFrame:PointToObjectSpace(position)
	local half = zone.Size / 2
	return math.abs(local3.X) <= half.X and math.abs(local3.Y) <= half.Y and math.abs(local3.Z) <= half.Z
end

local function step()
	local zones = CollectionService:GetTagged(TAG)
	for _, player in Players:GetPlayers() do
		local root = if player.Character then player.Character:FindFirstChild("HumanoidRootPart") else nil
		local here = inside[player]
		local done = fired[player]
		if not (root and root:IsA("BasePart") and here and done) then
			continue
		end
		for _, zone in zones do
			if not zone:IsA("BasePart") then
				continue
			end
			local lineId = zone:GetAttribute("LineId")
			if type(lineId) ~= "string" or not Chronicle.LINES[lineId] then
				if not warned[zone] then
					warned[zone] = true
					warn(`[StoryTriggers] {zone:GetFullName()}: LineId {tostring(lineId)} is not a Chronicle line`)
				end
				continue
			end
			if contains(zone, root.Position) then
				if not here[zone] then
					here[zone] = true
					if zone:GetAttribute("Once") == false or not done[zone] then
						done[zone] = true
						Net.fire("Chronicle.Line", player, lineId)
					end
				end
			else
				here[zone] = nil
			end
		end
	end
end

function StoryTriggers.start()
	local function add(player: Player)
		inside[player] = {}
		fired[player] = {}
	end
	for _, player in Players:GetPlayers() do
		add(player)
	end
	Players.PlayerAdded:Connect(add)
	Players.PlayerRemoving:Connect(function(player)
		inside[player] = nil
		fired[player] = nil
	end)
	-- Zones are read from the tag every tick, so zones added or removed at runtime need no signals.
	while true do
		task.wait(TICK)
		xpcall(step, function(err)
			warn(`[StoryTriggers] {err}`)
		end)
	end
end

return StoryTriggers
