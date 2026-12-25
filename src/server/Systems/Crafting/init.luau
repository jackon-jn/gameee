--!strict
-- Crafting, the server half (docs/MVP-SPEC.md "Crafting and campfire"): turns gathered herbs and wood into bandages and
-- splints, builds the campfire, and keeps the player attribute ByFire, which Limbs and Herbs read. The client only
-- names a recipe; costs, counts, place and time are decided here.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Recipes = require(ReplicatedStorage.Shared.Crafting)
local Net = require(ReplicatedStorage.Shared.Net)
local HubSafeZone = require(script.Parent.HubSafeZone)
local Inventory = require(script.Parent.Inventory)
local Campfire = require(script.Campfire)

local STEP = 0.5 -- seconds between two looks at who is beside a fire
local FEET = 3 -- studs from the middle of an R6 character down to its feet

local Crafting = {}

local folder = Instance.new("Folder")
folder.Name = "Campfires"
local fires: { [Player]: Model } = {} -- by builder

local function aliveRoot(player: Player): (BasePart?, Humanoid?)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if humanoid and humanoid.Health > 0 and root and root:IsA("BasePart") then
		return root, humanoid
	end
	return nil, nil
end

-- The ground in front of a player where a fire can stand, or nil.
local function spot(root: BasePart, humanoid: Humanoid): Vector3?
	local look = root.CFrame.LookVector * Vector3.new(1, 0, 1)
	if look.Magnitude < 0.1 or humanoid:GetState() == Enum.HumanoidStateType.Swimming then
		return nil
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.IgnoreWater = false
	params.RespectCanCollide = true
	local skip: { Instance } = {}
	for _, player in Players:GetPlayers() do
		table.insert(skip, player.Character)
	end
	params.FilterDescendantsInstances = skip

	local ahead = look.Unit * Recipes.FIRE_AHEAD
	if workspace:Raycast(root.Position, ahead, params) then
		return nil -- a wall, a tree or a steep bank in between
	end
	local hit = workspace:Raycast(root.Position + ahead, Vector3.new(0, -(FEET + Recipes.FIRE_DROP), 0), params)
	if
		not hit
		or hit.Material == Enum.Material.Water
		or hit.Normal.Y < Recipes.FIRE_FLAT
		or not (hit.Instance :: BasePart).Anchored
	then
		return nil
	end
	return hit.Position
end

local function putOut(player: Player)
	local fire = fires[player]
	if fire then
		fires[player] = nil
		fire:Destroy()
	end
end

local function light(player: Player, ground: Vector3)
	putOut(player)
	local fire = Campfire.build(ground)
	fires[player] = fire
	fire.Parent = folder
	task.delay(Recipes.FIRE_TIME, function()
		if fires[player] == fire then
			putOut(player)
		end
	end)
end

-- Nothing in here yields, so what was counted is still there when it is taken.
local function make(player: Player, id: string): string?
	local root, humanoid = aliveRoot(player)
	if not root or not humanoid then
		return nil
	end
	local short = Recipes.missing(id, function(item)
		return Inventory.count(player, item)
	end)
	if #short > 0 then
		return "materials"
	end
	local ground: Vector3? = nil
	if id == "Campfire" then
		if HubSafeZone.inHub(root.Position) then
			return "hub"
		end
		ground = spot(root, humanoid)
		if not ground then
			return "ground"
		elseif HubSafeZone.inHub(ground) then
			return "hub"
		end
	elseif Inventory.count(player, id) >= Inventory.MAX_STACK then
		return "full"
	end
	for _, part in Recipes.RECIPES[id].cost do
		Inventory.remove(player, part.item, part.count)
	end
	if ground then
		light(player, ground)
	else
		Inventory.add(player, id, 1)
	end
	return "made"
end

local function byFire(player: Player): boolean
	local root = aliveRoot(player)
	if root then
		for _, fire in fires do
			if (fire:GetPivot().Position - root.Position).Magnitude <= Recipes.FIRE_RANGE then
				return true
			end
		end
	end
	return false
end

function Crafting.start()
	folder.Parent = workspace
	Net.declare("Crafting.Made")
	Net.on("Crafting.Make", {
		perSecond = 2,
		check = function(_, id)
			return type(id) == "string" and Recipes.RECIPES[id] ~= nil
		end,
	}, function(player: Player, id: string)
		local result = make(player, id)
		if result then
			Net.fire("Crafting.Made", player, id, result)
		end
	end)
	Players.PlayerRemoving:Connect(putOut)

	while true do
		task.wait(STEP)
		for _, player in Players:GetPlayers() do
			local near = byFire(player)
			if player:GetAttribute("ByFire") ~= near then
				player:SetAttribute("ByFire", near)
			end
		end
	end
end

return Crafting
