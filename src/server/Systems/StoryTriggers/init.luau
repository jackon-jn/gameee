--!strict
-- StoryTriggers (server): a Part tagged StoryTriggerZone with LineId (a Chronicle.LINES key) and Once (default true)
-- fires that Chronicler line to a player who walks into it. Once = fire once per player per session. With Entry (and
-- EntryNote) instead of LineId it writes that Memory Book entry, which says its own line the first time. Clients send nothing.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Chapters = require(ReplicatedStorage.Shared.Chapters)
local Chronicle = require(ReplicatedStorage.Shared.Chronicle)
local MemoryBook = require(script.Parent.MemoryBook)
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
			local lineId, entry = zone:GetAttribute("LineId"), zone:GetAttribute("Entry")
			local spoken = type(lineId) == "string" and Chronicle.LINES[lineId] ~= nil
			if type(entry) ~= "string" and not spoken then
				if not warned[zone] then
					warned[zone] = true
					warn(`[StoryTriggers] {zone:GetFullName()}: LineId {tostring(lineId)} is not a Chronicle line`)
				end
				continue
			end
			if contains(zone, root.Position) then
				if not here[zone] then
					here[zone] = true
					if type(entry) == "string" then
						MemoryBook.record(player, entry, tostring(zone:GetAttribute("EntryNote") or ""))
					elseif zone:GetAttribute("Once") == false or not done[zone] then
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

-- The spot that ends chapter 6, until the map brings its own.
local function placeEdge()
	for _, zone in CollectionService:GetTagged(TAG) do
		if zone:GetAttribute("Entry") == Chapters.SEALS[1] then
			return
		end
	end
	local edge = Instance.new("Part")
	edge.Name = "StoryEdge"
	edge.Anchored = true
	edge.CanCollide, edge.CanQuery, edge.CanTouch = false, false, false
	edge.Transparency = 1
	edge.Size = Chapters.EDGE.size
	edge.Position = Chapters.EDGE.at
	edge:SetAttribute("Entry", Chapters.SEALS[1])
	edge:SetAttribute("EntryNote", Chapters.EDGE.note)
	edge:AddTag(TAG)
	edge.Parent = workspace
end

function StoryTriggers.start()
	placeEdge()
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
