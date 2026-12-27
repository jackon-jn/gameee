--!strict
-- The server half of the ocean swim (docs/MVP-SPEC.md "Ocean swim"): breath and drowning, the echo of a spin dash and
-- the skiffs. Breath is counted from the server's own copy of the head and the terrain, never from the client.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local SeaLayout = require(ReplicatedStorage.Shared.SeaLayout)
local SwimConfig = require(ReplicatedStorage.Shared.SwimConfig)
local WorldLayout = require(ReplicatedStorage.Shared.WorldLayout)
local Skiffs = require(script.Skiffs)

local SHORE_Z = SeaLayout.HALF - 256 -- the water starts north of SeaLayout's own sea, at the Southern Shore
local SHORE_X = -WorldLayout.PLAY_HALF -- the west coast: every lake and river ends inland of it
local CELL = 4

local OceanSwim = {}

local breath: { [Player]: number } = {} -- seconds left; no entry while full

-- True when the terrain cell around a point holds water, so a dry cave under the sea does not count.
local function wet(at: Vector3): boolean
	local low = Vector3.new(at.X // CELL, at.Y // CELL, at.Z // CELL) * CELL
	local region = Region3.new(low, low + Vector3.one * CELL)
	local cells = (workspace.Terrain:ReadVoxelChannels(region, CELL, { "LiquidOccupancy" }) :: any).LiquidOccupancy
	return cells[1][1][1] > 0
end

local function underSea(at: Vector3): boolean
	return at.Y < SeaLayout.SEA_Y
		and (at.Z > SHORE_Z or at.X < SHORE_X)
		and at.Z <= SeaLayout.SOUTH
		and at.X >= SeaLayout.WEST
		and at.X <= SeaLayout.EAST
		and wet(at)
end

local function setBreath(player: Player, seconds: number)
	if seconds >= SwimConfig.OXYGEN then
		breath[player] = nil
		player:SetAttribute("Oxygen", nil)
	else
		breath[player] = seconds
		player:SetAttribute("Oxygen", math.round(seconds * 2) / 2)
	end
end

local function breathe(player: Player)
	local left = breath[player]
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local head = character and character:FindFirstChild("Head")
	if not character or not humanoid or humanoid.Health <= 0 or not head or not head:IsA("BasePart") then
		if left then
			setBreath(player, SwimConfig.OXYGEN)
		end
		return
	end
	local under = underSea(head.Position)
		and player:GetAttribute("IntroDone") == true
		and character:FindFirstChildOfClass("ForceField") == nil
	if not under and not left then
		return
	end
	local now = SwimConfig.breathe(left or SwimConfig.OXYGEN, under, SwimConfig.TICK)
	setBreath(player, now)
	if under and now <= 0 then
		humanoid:TakeDamage(humanoid.MaxHealth * SwimConfig.DROWN_SHARE * SwimConfig.TICK)
	end
end

local function inWater(player: Player): boolean
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return humanoid ~= nil and humanoid.Health > 0 and root ~= nil and root:IsA("BasePart") and wet(root.Position)
end

function OceanSwim.start()
	Net.declare("Swim.Dashed")
	Net.on("Swim.Dash", { perSecond = 1, check = inWater }, function(player: Player)
		Net.fireAll("Swim.Dashed", player)
	end)
	Players.PlayerRemoving:Connect(function(player)
		breath[player] = nil
	end)
	Skiffs.start()
	while true do
		task.wait(SwimConfig.TICK)
		for _, player in Players:GetPlayers() do
			breathe(player)
		end
	end
end

return OceanSwim
