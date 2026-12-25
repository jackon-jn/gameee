--!strict
-- Fog of war (server): every TICK seconds uncovers the world-map cells around each player on the overworld, saves
-- them under "MapFog" and mirrors them to the player attribute MapFog for the world map. Clients send nothing.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CaveLayout = require(ReplicatedStorage.Shared.CaveLayout)
local Fog = require(ReplicatedStorage.Shared.MapFog)
local WorldLayout = require(ReplicatedStorage.Shared.WorldLayout)
local Frontier = require(script.Parent.Frontier)
local PlayerData = require(script.Parent.PlayerData)

local TICK = 1
local SEED_MAX = 1500 -- on saves from before the fog, found zones narrower than this (towns, sites) start uncovered

PlayerData.register("MapFog", "")

local MapFog = {}

-- Saves made before the fog existed: uncover the spawn and the small zones already found.
local function seed(data: any): string
	local s = Fog.reveal(Fog.blank(), 0, 0)
	local found = if type(data.ZoneDiscovery) == "table" then data.ZoneDiscovery.found else nil
	for _, zone in WorldLayout.ZONES do
		local w, d = zone.max.X - zone.min.X, zone.max.Z - zone.min.Z
		if
			zone.layer == "Overworld"
			and math.max(w, d) < SEED_MAX
			and type(found) == "table"
			and table.find(found, zone.id)
		then
			s = Fog.reveal(
				s,
				(zone.min.X + zone.max.X) / 2,
				(zone.min.Z + zone.max.Z) / 2,
				math.max(Fog.RADIUS, w / 2, d / 2)
			)
		end
	end
	return s
end

function MapFog.start()
	PlayerData.onLoaded(function(player: Player, data: any)
		if not Fog.valid(data.MapFog) then
			data.MapFog = Fog.fit(data.MapFog) or seed(data) -- a map of another world size keeps its places
		end
		player:SetAttribute("MapFog", data.MapFog)
	end)
	task.spawn(function()
		while true do
			task.wait(TICK)
			for _, player in Players:GetPlayers() do
				local data = PlayerData.get(player)
				local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
				if data and Fog.valid(data.MapFog) and root and root:IsA("BasePart") then
					local at = root.Position
					local under = at.Y < WorldLayout.UNDER_Y / 2 or CaveLayout.gloomAt(at) > 0
					if not under and Frontier.allows(player, at) then
						local s, changed = Fog.reveal(data.MapFog, at.X, at.Z)
						if changed then
							data.MapFog = s
							player:SetAttribute("MapFog", s)
						end
					end
				end
			end
		end
	end)
end

return MapFog
