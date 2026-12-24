--!strict
-- Mining, the server half (docs/MVP-SPEC.md "Gathering"): every node broken with a tool, the ore rocks it makes and the
-- trees the world builder tagged. Hands out pickaxe and axe, picks the node a swing hits, moves the sweet spot, pays
-- out a broken node and brings it back. The client only says that it swung.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPack = game:GetService("StarterPack")

local CaveLayout = require(ReplicatedStorage.Shared.CaveLayout)
local GatheringConfig = require(ReplicatedStorage.Shared.GatheringConfig)
local Limbs = require(ReplicatedStorage.Shared.Limbs)
local MiningConfig = require(ReplicatedStorage.Shared.MiningConfig)
local Mutations = require(ReplicatedStorage.Shared.Mutations)
local Net = require(ReplicatedStorage.Shared.Net)
local Gathering = require(script.Parent.Gathering)
local WorldClock = require(script.Parent.WorldClock)
local Rocks = require(script.Rocks)
local Tools = require(script.Tools)

local BODY_ROOM = 2 -- studs a player's middle must be from a node that comes back
local RETRY = 3 -- seconds until the next try when somebody stands in its place
local TRUNK_HEIGHT = 8 -- studs above a tree's foot that a swing can reach
local TREE_NEAR = 60 -- studs from a tree's foot outside which no swing reaches: thousands of trees are ruled out by it
local CHEST = 3 -- studs above a node's foot where someone striking it has their chest
local CLEAR = 5 -- studs in front of a node's surface that must be free on the side of its sweet spot
local STAND = 2.5 -- studs from the surface where the ground is looked for
local DROP = 4 -- studs that ground may lie below the node's foot
local FLAT = Vector3.new(1, 0, 1)

-- What has happened to a node since it was last whole.
type State = {
	health: number,
	sweet: number?, -- degrees around the node, MiningConfig.around
	plain: number, -- blows in a row that missed the sweet spot
	dealt: { [Player]: number },
	crits: { [Player]: number },
}
type Node = {
	model: Model,
	kind: MiningConfig.Kind,
	position: Vector3, -- the foot: the model's pivot
	radius: number,
	body: BasePart?, -- rocks only; a tree is its trunk's axis and radius
	state: State?, -- none while whole
}

local rng = Random.new()
local rocks: { Node } = {}
local trees: { [Instance]: Node } = {}
local worked: { [Node]: boolean } = {} -- the nodes that have a state
local nextSwing: { [Player]: number } = {} -- os.clock at which a player's next swing is due

local function aliveRoot(player: Player): BasePart?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if humanoid and humanoid.Health > 0 and root and root:IsA("BasePart") then root else nil
end

-- The name of the gathering tool in the player's hand.
local function held(player: Player): string?
	local character = player.Character
	local tool = character and character:FindFirstChildOfClass("Tool")
	return if tool and table.find(GatheringConfig.TOOLS, tool.Name) then tool.Name else nil
end

-- The point of the node's surface nearest to `from`, and how far that is.
local function surface(node: Node, from: Vector3): (Vector3, number)
	local body = node.body
	if body then
		local p, half = body.CFrame:PointToObjectSpace(from), body.Size / 2
		local point = body.CFrame:PointToWorldSpace(p:Max(-half):Min(half))
		return point, (from - point).Magnitude
	end
	local foot = node.position
	local axis = Vector3.new(foot.X, math.clamp(from.Y, foot.Y, foot.Y + TRUNK_HEIGHT), foot.Z)
	local out = (from - axis) * FLAT
	local point = if out.Magnitude > 0.01 then axis + out.Unit * node.radius else axis
	return point, (from - axis).Magnitude - node.radius
end

local function standing(node: Node): boolean
	return (node.body ~= nil or trees[node.model] == node) and (node.state == nil or node.state.health > 0)
end

-- The nearest standing node for `tool` in reach that the player faces.
local function target(root: BasePart, tool: string): Node?
	local best: Node?, bestDistance = nil, MiningConfig.SERVER_RANGE
	local look = root.CFrame.LookVector * FLAT
	local function consider(node: Node)
		if node.kind.tool ~= tool or not standing(node) then
			return
		end
		local _, distance = surface(node, root.Position)
		if distance > bestDistance then
			return
		end
		local toward = (node.position - root.Position) * FLAT
		if toward.Magnitude < 0.1 or (look.Magnitude > 0.1 and look.Unit:Dot(toward.Unit) >= MiningConfig.FACING) then
			best, bestDistance = node, distance
		end
	end
	for _, node in rocks do
		consider(node)
	end
	if tool == "Axe" then
		local at = root.Position
		for _, node in trees do
			if (node.position - at).Magnitude < TREE_NEAR then
				consider(node)
			end
		end
	end
	return best
end

-- Whether someone could strike from this side: nothing solid in front of the node and ground to stand on.
local function open(node: Node, angle: number): boolean
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.IgnoreWater = true
	params.RespectCanCollide = true
	local ignored: { Instance } = { node.model }
	for _, player in Players:GetPlayers() do
		table.insert(ignored, player.Character)
	end
	params.FilterDescendantsInstances = ignored
	local direction = Vector3.new(math.cos(math.rad(angle)), 0, math.sin(math.rad(angle)))
	local middle = node.position + Vector3.new(0, CHEST, 0)
	-- from the middle, so that a wall touching the node is not missed
	if workspace:Raycast(middle, direction * (node.radius + CLEAR), params) then
		return false
	end
	local stand = middle + direction * (node.radius + STAND)
	return workspace:Raycast(stand, Vector3.new(0, -(CHEST + DROP), 0), params) ~= nil
end

-- A new side for the sweet spot, a jump away from `from`; `fallback` when no side tried is open.
local function place(node: Node, from: number, fallback: number): number
	local sweet = MiningConfig.SWEET
	local step = rng:NextNumber(sweet.jumpMin, sweet.jumpMax) * (if rng:NextInteger(0, 1) == 0 then -1 else 1)
	for _, offset in { step, -step, step * 2, -step * 2 } do
		if open(node, from + offset) then
			return (from + offset) % 360
		end
	end
	return fallback % 360
end

local function show(node: Node, shown: boolean)
	for _, thing in node.model:GetDescendants() do
		if thing:IsA("BasePart") then
			thing.Transparency = if shown then 0 else 1
		elseif thing:IsA("Light") then
			thing.Enabled = shown
		end
	end
	local body = node.body :: BasePart
	body.CanCollide, body.CanQuery = shown, shown
end

local function restore(node: Node)
	if not node.body and trees[node.model] ~= node then
		return
	end
	for _, player in Players:GetPlayers() do
		local root = aliveRoot(player)
		if root and select(2, surface(node, root.Position)) < BODY_ROOM then
			task.delay(RETRY, restore, node) -- it would close around them
			return
		end
	end
	node.state = nil
	worked[node] = nil
	node.model:SetAttribute("Sweet", nil)
	if not node.body then
		node.model:SetAttribute("Health", nil)
		return
	end
	local mutation = Mutations.roll(function()
		return rng:NextNumber()
	end, WorldClock.conditions())
	Rocks.mutate(node.model, node.kind, mutation)
	node.model:SetAttribute("Health", node.kind.hp)
	show(node, true)
end

local function broke(node: Node, state: State)
	if node.body then
		show(node, false)
	end
	node.model:SetAttribute("Sweet", nil)
	local kind = node.kind
	local times = if node.model:GetAttribute("Mutation") then GatheringConfig.MUTATION_YIELD else 1
	for player, dealt in state.dealt do
		if player.Parent and MiningConfig.paid(dealt, kind.hp) then
			local n = rng:NextInteger(kind.min, kind.max)
			if (state.crits[player] or 0) >= MiningConfig.SWEET.bonusAt then
				n += MiningConfig.SWEET.bonus
			end
			Gathering.give(player, kind.item, n * times)
		end
	end
	table.clear(state.dealt)
	table.clear(state.crits)
	task.delay(kind.respawn, restore, node)
end

local function land(player: Player, node: Node, tool: string)
	local root = aliveRoot(player)
	if player.Parent ~= Players or not root or held(player) ~= tool or not standing(node) then
		return
	end
	local point, distance = surface(node, root.Position)
	if distance > MiningConfig.SERVER_RANGE then
		return
	end
	local tier = Gathering.tier(player, tool)
	if tier < node.kind.tier then
		Net.fireAll("Mining.Struck", node.model, point, "hard", player.UserId)
		return
	end
	local state: State = node.state or { health = node.kind.hp, sweet = nil, plain = 0, dealt = {}, crits = {} }
	node.state = state
	worked[node] = true

	local angle = MiningConfig.around(node.position, root.Position)
	local sweet = state.sweet
	local critical = sweet ~= nil and MiningConfig.isSweet(sweet, angle)
	local damage = GatheringConfig.TIERS[tier].damage * (if critical then MiningConfig.SWEET.multiplier else 1)
	damage = math.round(damage * Limbs.weaponMultiplier(player.Character)) -- a broken right arm
	damage = math.min(damage, state.health)
	state.health -= damage
	state.dealt[player] = (state.dealt[player] or 0) + damage
	if critical then
		state.crits[player] = (state.crits[player] or 0) + 1
	end
	node.model:SetAttribute("Health", state.health)
	Net.fireAll("Mining.Struck", node.model, point, if critical then "critical" else "hit", player.UserId)
	if state.health <= 0 then
		broke(node, state)
		return
	end

	if sweet == nil then
		state.sweet = place(node, angle, angle)
	elseif critical then
		state.plain = 0
		state.sweet = place(node, sweet, angle)
	else
		state.plain += 1
		if state.plain < MiningConfig.SWEET.patience then
			return
		end
		state.plain = 0
		state.sweet = angle % 360
	end
	node.model:SetAttribute("Sweet", state.sweet)
end

local function swing(player: Player)
	local root = aliveRoot(player)
	local tool = held(player)
	local now = os.clock()
	if not root or not tool then
		return
	end
	local due = nextSwing[player] or 0
	if now < due - MiningConfig.SWING_SLACK then
		return
	end
	nextSwing[player] = math.max(now, due) + MiningConfig.SWING_TIME -- a swing let in early does not speed up the next
	local character = player.Character :: Model
	character:SetAttribute("MineSwingAt", workspace:GetServerTimeNow()) -- other clients pose this swing from it
	local node = target(root, tool)
	if node then
		task.delay(MiningConfig.HIT_AT, land, player, node, tool) -- the blow lands with the tool
	end
end

local function addTree(model: Instance)
	local id, radius = model:GetAttribute("Kind"), model:GetAttribute("Radius")
	local kind = if type(id) == "string" then MiningConfig.KINDS[id] else nil
	if not model:IsA("Model") or not kind or kind.tool ~= "Axe" then
		return
	end
	if type(radius) ~= "number" or not (radius >= 0 and radius < math.huge) then
		return
	end
	trees[model] = { model = model, kind = kind, position = model:GetPivot().Position, radius = radius }
end

local function removeTree(model: Instance)
	local node = trees[model]
	if not node then
		return
	end
	trees[model] = nil
	if node.state then
		worked[node] = nil
		node.model:SetAttribute("Health", nil)
		node.model:SetAttribute("Sweet", nil)
	end
end

local function build()
	local folder = Instance.new("Folder")
	folder.Name = "OreRocks"
	folder.Parent = workspace
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.IgnoreWater = true
	params.RespectCanCollide = true
	local characters = {}
	for _, player in Players:GetPlayers() do
		table.insert(characters, player.Character)
	end
	params.FilterDescendantsInstances = characters
	for i, spot in MiningConfig.SPOTS do
		local from = Vector3.new(spot.at.X, spot.from, spot.at.Y)
		local hit = workspace:Raycast(from, Vector3.new(0, -CaveLayout.reach(from), 0), params)
		if not hit then
			warn(`[Mining] no ground under spot {i} ({spot.kind})`)
			continue
		end
		local kind = MiningConfig.KINDS[spot.kind]
		local model = Rocks.build(kind, hit.Position, i)
		model.Parent = folder
		local body = model.PrimaryPart :: BasePart
		table.insert(
			rocks,
			{ model = model, body = body, kind = kind, position = model:GetPivot().Position, radius = body.Size.X / 2 }
		)
	end
end

local Mining = {}

function Mining.start()
	Net.declare("Mining.Struck")
	Net.on("Mining.Swing", {
		perSecond = 3,
		check = function()
			return true
		end,
	}, swing)
	build()
	CollectionService:GetInstanceAddedSignal(MiningConfig.TREE_TAG):Connect(addTree)
	CollectionService:GetInstanceRemovedSignal(MiningConfig.TREE_TAG):Connect(removeTree)
	for _, model in CollectionService:GetTagged(MiningConfig.TREE_TAG) do
		addTree(model)
	end

	Players.PlayerRemoving:Connect(function(player)
		nextSwing[player] = nil
		for node in worked do
			local state = node.state :: State
			state.dealt[player] = nil
			state.crits[player] = nil
		end
	end)

	-- StarterPack gives them on every later spawn; anyone already in gets theirs now.
	for _, name in GatheringConfig.TOOLS do
		local tool = Tools.tool(name)
		tool.Parent = StarterPack
		for _, player in Players:GetPlayers() do
			local backpack = player:FindFirstChildOfClass("Backpack")
			if player.Character and backpack and not backpack:FindFirstChild(name) and held(player) ~= name then
				tool:Clone().Parent = backpack
			end
		end
	end
end

return Mining
