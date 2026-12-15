--!strict
-- Names the zone each player stands in (WorldLayout.ZONES), saves the ones they have found under "ZoneDiscovery"
-- and tells the client when the zone changes (docs/spec/SYSTEMS.md "ZoneDiscovery").
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local Zones = require(ReplicatedStorage.Shared.ZoneDiscovery)
local WorldLayout = require(ReplicatedStorage.Shared.WorldLayout)
local Frontier = require(script.Parent.Frontier)
local PlayerData = require(script.Parent.PlayerData)

local ZoneDiscovery = {}

PlayerData.register("ZoneDiscovery", { found = {} })
Net.declare("ZoneDiscovery.Entered")

local current: { [Player]: string } = {} -- the zone id each player is in right now ("" for none)

local function known(zoneId: string): boolean
	for _, zone in WorldLayout.ZONES do
		if zone.id == zoneId then
			return true
		end
	end
	return false
end

local function check(player: Player)
	local data = PlayerData.get(player)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not data or not root or not root:IsA("BasePart") then
		return
	end
	-- A sealed region names no zone, so a character teleported past a seal finds nothing there.
	local zone = if Frontier.allows(player, root.Position) then Zones.zoneAt(WorldLayout.ZONES, root.Position) else nil
	local id: string = if zone then zone.id else ""
	if current[player] == id then
		return
	end
	current[player] = id
	player:SetAttribute("Zone", id)
	if id == "" then
		return
	end
	local found: { string } = data.ZoneDiscovery.found
	local first = table.find(found, id) == nil
	if first then
		table.insert(found, id)
		player:SetAttribute("ZonesDiscovered", Zones.encode(found))
	end
	Net.fire("ZoneDiscovery.Entered", player, id, first)
end

function ZoneDiscovery.start()
	PlayerData.onLoaded(function(player, data)
		-- Drop ids the map no longer has. A renamed zone needs a Shared.SaveMigrations step, which runs before this:
		-- without one its discovery is lost here.
		local kept: { string } = {}
		for _, id in data.ZoneDiscovery.found do
			if type(id) == "string" and known(id) and table.find(kept, id) == nil then
				table.insert(kept, id)
			end
		end
		data.ZoneDiscovery.found = kept
		player:SetAttribute("ZonesDiscovered", Zones.encode(kept))
	end)
	Players.PlayerRemoving:Connect(function(player)
		current[player] = nil
	end)
	while true do
		task.wait(Zones.TICK)
		for _, player in Players:GetPlayers() do
			local ok, err = pcall(check :: (Player) -> any, player)
			if not ok then
				warn(`[ZoneDiscovery] {err}`)
			end
		end
	end
end

return ZoneDiscovery
