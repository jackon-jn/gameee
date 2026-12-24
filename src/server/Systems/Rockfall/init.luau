--!strict
-- Falling rocks, the server half (docs/MVP-SPEC.md "Falling rocks"): the blow that brings a starglass vein down to half
-- its health loosens the rock over whoever stands nearest. Everyone near is warned, then whoever is still under it hurts
-- a leg. The client sends nothing. Never touches HP.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MiningConfig = require(ReplicatedStorage.Shared.MiningConfig)
local Net = require(ReplicatedStorage.Shared.Net)
local Rockfall = require(ReplicatedStorage.Shared.Rockfall)
local Limbs = require(script.Parent.Limbs)

Net.declare("Rockfall.Warn")

local solid = RaycastParams.new()
solid.FilterType = Enum.RaycastFilterType.Exclude
solid.RespectCanCollide = true
solid.IgnoreWater = true

local function aliveRoot(player: Player): BasePart?
	local character = player.Character
	local hum = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if hum and hum.Health > 0 and root and root:IsA("BasePart") then root else nil
end

local function land(spot: Vector3)
	for _, player in Players:GetPlayers() do
		local root = aliveRoot(player)
		if root and Rockfall.hits(spot, root.Position) then
			Limbs.hit(player, 0, "Rockfall", spot)
		end
	end
end

local function loosen(vein: Model)
	local from = vein:GetPivot().Position
	local under: Vector3?, nearest = nil, Rockfall.NEAR
	local bodies: { Instance } = {}
	for _, player in Players:GetPlayers() do
		table.insert(bodies, player.Character)
		local root = aliveRoot(player)
		local distance = if root then (root.Position - from).Magnitude else math.huge
		if root and distance <= nearest then
			under, nearest = root.Position, distance
		end
	end
	if not under then
		return
	end
	solid.FilterDescendantsInstances = bodies
	local floor = workspace:Raycast(under, Vector3.new(0, -Rockfall.FLOOR, 0), solid)
	local roof = workspace:Raycast(under, Vector3.new(0, Rockfall.ROOF, 0), solid)
	if not floor or not roof then
		return
	end
	local spot = floor.Position
	local landsAt = workspace:GetServerTimeNow() + Rockfall.WARNING
	for _, player in Players:GetPlayers() do
		local root = aliveRoot(player)
		if root and (root.Position - spot).Magnitude <= Rockfall.HEAR then
			Net.fire("Rockfall.Warn", player, spot, roof.Position.Y - spot.Y, landsAt)
		end
	end
	task.delay(Rockfall.WARNING, land, spot)
end

local function watch(vein: Instance)
	local max = vein:GetAttribute("MaxHealth")
	if not vein:IsA("Model") or vein:GetAttribute("Kind") ~= Rockfall.VEIN or type(max) ~= "number" then
		return
	end
	local last = max
	vein:GetAttributeChangedSignal("Health"):Connect(function()
		local health = vein:GetAttribute("Health")
		if type(health) ~= "number" then
			return
		end
		local before = last
		last = health
		if Rockfall.loosens(before, health, max) then
			loosen(vein)
		end
	end)
end

local System = {}

function System.start()
	CollectionService:GetInstanceAddedSignal(MiningConfig.TAG):Connect(watch)
	for _, vein in CollectionService:GetTagged(MiningConfig.TAG) do
		watch(vein)
	end
end

return System
