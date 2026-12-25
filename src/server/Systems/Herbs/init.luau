--!strict
-- Herbs and their poison twins, the server half (docs/MVP-SPEC.md "Gathering"): grows the plants, takes the picks and
-- remembers which species a player knows, saved under the `Herbs` key. A plant is rolled anew each time it grows.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CaveLayout = require(ReplicatedStorage.Shared.CaveLayout)
local GatheringConfig = require(ReplicatedStorage.Shared.GatheringConfig)
local HerbData = require(ReplicatedStorage.Shared.HerbData)
local MiningConfig = require(ReplicatedStorage.Shared.MiningConfig)
local Mutations = require(ReplicatedStorage.Shared.Mutations)
local Net = require(ReplicatedStorage.Shared.Net)
local Gathering = require(script.Parent.Gathering)
local Inventory = require(script.Parent.Inventory)
local PlayerData = require(script.Parent.PlayerData)
local WorldClock = require(script.Parent.WorldClock)
local Plants = require(script.Plants)

local TRIES = 12
local RETRY = 30 -- seconds until a patch with no good spot tries again
local SPACING = 3 -- studs between two plants of a patch
local FLAT = 0.8 -- least normal.Y of the ground

type Standing = { [Model]: boolean }

PlayerData.register("Herbs", { Known = {} })

local rng = Random.new()
local folder = Instance.new("Folder")
folder.Name = "Herbs"

local Herbs = {}

local function knownBy(player: Player): { [string]: boolean }?
	local data = PlayerData.get(player)
	return if data then data.Herbs.Known else nil
end

-- Marks the species known and turns the raw ones in the Bag into the named herb.
function Herbs.learn(player: Player, species: string, how: "lantern" | "taste")
	local known = knownBy(player)
	if not known or not HerbData.SPECIES[species] then
		return
	end
	local new = not known[species]
	known[species] = true
	local raw = HerbData.raw(species)
	local n = Inventory.count(player, raw)
	if n > 0 and Inventory.remove(player, raw, n) and not Inventory.add(player, species, n) then
		Inventory.add(player, raw, n) -- the named stack is full: both or neither
	end
	if new then
		Net.fire("Herbs.Known", player, species, how)
	end
end

local function spot(patch: HerbData.Patch, standing: Standing): Vector3?
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.IgnoreWater = false
	params.RespectCanCollide = true
	local skip: { Instance } = { folder }
	for _, player in Players:GetPlayers() do
		table.insert(skip, player.Character)
	end
	params.FilterDescendantsInstances = skip

	for _ = 1, TRIES do
		local angle, out = rng:NextNumber(0, 2 * math.pi), patch.radius * math.sqrt(rng:NextNumber())
		local from = Vector3.new(patch.at.X + math.cos(angle) * out, patch.from, patch.at.Y + math.sin(angle) * out)
		local hit = workspace:Raycast(from, Vector3.new(0, -CaveLayout.reach(from), 0), params)
		if
			not hit
			or hit.Material == Enum.Material.Water
			or hit.Normal.Y < FLAT
			or not (hit.Instance :: BasePart).Anchored
			or (patch.from > 0 and not hit.Instance:IsA("Terrain")) -- the realms below stand on parts
			or MiningConfig.onSpot(hit.Position)
			or CaveLayout.onLandmark(hit.Position)
		then
			continue
		end
		local clear = true
		for other in standing do
			if (other:GetPivot().Position - hit.Position).Magnitude < SPACING then
				clear = false
				break
			end
		end
		if clear then
			return hit.Position
		end
	end
	return nil
end

local grow: (patch: HerbData.Patch, standing: Standing, regrown: boolean) -> ()

local function pick(player: Player, model: Model, patch: HerbData.Patch, standing: Standing)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local body = model.PrimaryPart
	local known = knownBy(player)
	if not humanoid or humanoid.Health <= 0 or not root or not root:IsA("BasePart") or not body or not known then
		return
	end
	if not standing[model] or (root.Position - body.Position).Magnitude > HerbData.REACH + HerbData.SLACK then
		return
	end
	standing[model] = nil -- taken before anything else can pick it
	local species = model:GetAttribute("Species") :: string
	local item = if known[species] then species else HerbData.raw(species)
	local n = if model:GetAttribute("Mutation") then GatheringConfig.MUTATION_YIELD else 1
	if not Gathering.give(player, item, n) then
		standing[model] = true
		return
	end
	model:Destroy()
	task.delay(HerbData.REGROW, grow, patch, standing, true)
end

function grow(patch: HerbData.Patch, standing: Standing, regrown: boolean)
	local at = spot(patch, standing)
	if not at then
		task.delay(RETRY, grow, patch, standing, regrown)
		return
	end
	local species = HerbData.grow(patch.herb, rng:NextNumber())
	local model = Plants.build(species, CFrame.new(at), rng:NextInteger(1, 1000000))
	local body = model.PrimaryPart :: BasePart

	local id = if regrown
		then Mutations.roll(function()
			return rng:NextNumber()
		end, WorldClock.conditions())
		else nil
	local mutation = if id then Mutations.get(id) else nil
	if mutation then
		model:SetAttribute("Mutation", mutation.id)
		local light = Instance.new("PointLight")
		light.Color = mutation.color
		light.Range = 10
		light.Shadows = false
		light.Parent = body
	end

	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Gather"
	prompt.ObjectText = "Herb"
	prompt.HoldDuration = HerbData.HOLD
	prompt.KeyboardKeyCode = Enum.KeyCode.T
	prompt.MaxActivationDistance = HerbData.REACH
	prompt.RequiresLineOfSight = false
	prompt.Triggered:Connect(function(player)
		pick(player, model, patch, standing)
	end)
	prompt.Parent = body

	standing[model] = true
	CollectionService:AddTag(model, HerbData.TAG)
	model.Parent = folder
end

function Herbs.start()
	Net.declare("Herbs.Known")
	Net.on("Herbs.Examine", {
		perSecond = 1,
		check = function(_, item)
			return type(item) == "string" and HerbData.speciesOf(item) ~= nil
		end,
	}, function(player: Player, item: string)
		local lit = player:GetAttribute("IsLightOn") == true or player:GetAttribute("ByFire") == true
		if Inventory.count(player, item) < 1 or not lit then
			return
		end
		Herbs.learn(player, HerbData.speciesOf(item) :: string, "lantern")
	end)

	folder.Parent = workspace
	for _, patch in HerbData.PATCHES do
		local standing: Standing = {}
		for _ = 1, patch.count do
			grow(patch, standing, false)
			task.wait() -- the first growth is spread over frames
		end
	end
end

return Herbs
