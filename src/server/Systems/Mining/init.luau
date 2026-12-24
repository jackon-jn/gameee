--!strict
-- Mining, the server half (docs/MVP-SPEC.md "Mining"): makes the ore rocks, hands out pickaxes, picks the rock a swing
-- hits, rolls criticals and ore, and brings broken rocks back. The client only says that it swung.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPack = game:GetService("StarterPack")

local MiningConfig = require(ReplicatedStorage.Shared.MiningConfig)
local Net = require(ReplicatedStorage.Shared.Net)
local Inventory = require(script.Parent.Inventory)
local Pickaxe = require(script.Pickaxe)
local Rocks = require(script.Rocks)

local RAY = 1000 -- studs down from a spot's `from`
local BODY_ROOM = 2 -- studs a player's middle must be from a rock that comes back
local RETRY = 3 -- seconds until the next try when somebody stands in its place

type Rock = { model: Model, body: BasePart, kind: MiningConfig.Kind, health: number, dealt: { [Player]: number } }

local rng = Random.new()
local rocks: { Rock } = {}
local nextSwing: { [Player]: number } = {} -- os.clock at which a player's next swing is due

local function aliveRoot(player: Player): BasePart?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if humanoid and humanoid.Health > 0 and root and root:IsA("BasePart") then root else nil
end

local function holding(player: Player): boolean
	local tool = player.Character and player.Character:FindFirstChild(MiningConfig.TOOL_NAME)
	return tool ~= nil and tool:IsA("Tool")
end

-- The point of the rock's surface nearest to `from`, and how far that is.
local function surface(body: BasePart, from: Vector3): (Vector3, number)
	local p, half = body.CFrame:PointToObjectSpace(from), body.Size / 2
	local point = body.CFrame:PointToWorldSpace(p:Max(-half):Min(half))
	return point, (from - point).Magnitude
end

-- The nearest standing rock in reach that the player faces.
local function target(root: BasePart): (Rock?, Vector3)
	local best: Rock?, bestPoint, bestDistance = nil, Vector3.zero, MiningConfig.SERVER_RANGE
	local flat = Vector3.new(1, 0, 1)
	local look = root.CFrame.LookVector * flat
	for _, rock in rocks do
		if rock.health <= 0 then
			continue
		end
		local point, distance = surface(rock.body, root.Position)
		local toward = (rock.body.Position - root.Position) * flat
		local faced = toward.Magnitude < 0.1
			or (look.Magnitude > 0.1 and look.Unit:Dot(toward.Unit) >= MiningConfig.FACING)
		if faced and distance <= bestDistance then
			best, bestPoint, bestDistance = rock, point, distance
		end
	end
	return best, bestPoint
end

local function show(rock: Rock, shown: boolean)
	for _, thing in rock.model:GetDescendants() do
		if thing:IsA("BasePart") then
			thing.Transparency = if shown then 0 else 1
		elseif thing:IsA("Light") then
			thing.Enabled = shown
		end
	end
	rock.body.CanCollide, rock.body.CanQuery = shown, shown
end

local function restore(rock: Rock)
	for _, player in Players:GetPlayers() do
		local root = aliveRoot(player)
		if root and select(2, surface(rock.body, root.Position)) < BODY_ROOM then
			task.delay(RETRY, restore, rock) -- it would close around them
			return
		end
	end
	table.clear(rock.dealt)
	rock.health = rock.kind.hp
	rock.model:SetAttribute("Health", rock.health)
	show(rock, true)
end

local function broke(rock: Rock)
	show(rock, false)
	local kind = rock.kind
	for player, dealt in rock.dealt do
		if player.Parent and MiningConfig.paid(dealt, kind.hp) then
			local n = rng:NextInteger(kind.min, kind.max)
			Net.fire("Mining.Got", player, kind.item, if Inventory.add(player, kind.item, n) then n else 0)
		end
	end
	table.clear(rock.dealt)
	task.delay(kind.respawn, restore, rock)
end

local function land(player: Player, rock: Rock, point: Vector3)
	if rock.health <= 0 or not aliveRoot(player) or not holding(player) then
		return
	end
	local critical = rng:NextNumber() < MiningConfig.CRIT_CHANCE
	local damage = MiningConfig.DAMAGE * (if critical then MiningConfig.CRIT_MULTIPLIER else 1)
	damage = math.min(damage, rock.health)
	rock.health -= damage
	rock.dealt[player] = (rock.dealt[player] or 0) + damage
	rock.model:SetAttribute("Health", rock.health)
	Net.fireAll("Mining.Struck", rock.model, point, critical)
	if rock.health <= 0 then
		broke(rock)
	end
end

local function swing(player: Player)
	local root = aliveRoot(player)
	local now = os.clock()
	if not root or not holding(player) then
		return
	end
	local due = nextSwing[player] or 0
	if now < due - MiningConfig.SWING_SLACK then
		return
	end
	nextSwing[player] = math.max(now, due) + MiningConfig.SWING_TIME -- a swing let in early does not speed up the next
	local character = player.Character :: Model
	character:SetAttribute("MineSwingAt", workspace:GetServerTimeNow()) -- other clients pose this swing from it
	local rock, point = target(root)
	if rock then
		task.delay(MiningConfig.HIT_AT, land, player, rock, point) -- the blow lands with the pick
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
		local hit = workspace:Raycast(Vector3.new(spot.at.X, spot.from, spot.at.Y), Vector3.new(0, -RAY, 0), params)
		if not hit then
			warn(`[Mining] no ground under spot {i} ({spot.kind})`)
			continue
		end
		local kind = MiningConfig.KINDS[spot.kind]
		local model = Rocks.build(kind, hit.Position, i)
		model.Parent = folder
		local body = model.PrimaryPart :: BasePart
		table.insert(rocks, { model = model, body = body, kind = kind, health = kind.hp, dealt = {} })
	end
end

local Mining = {}

function Mining.start()
	Net.declare("Mining.Struck")
	Net.declare("Mining.Got")
	Net.on("Mining.Swing", {
		perSecond = 3,
		check = function()
			return true
		end,
	}, swing)
	build()

	Players.PlayerRemoving:Connect(function(player)
		nextSwing[player] = nil
		for _, rock in rocks do
			rock.dealt[player] = nil
		end
	end)

	-- StarterPack gives it on every later spawn; anyone already in gets theirs now.
	local tool = Pickaxe.tool()
	tool.Parent = StarterPack
	for _, player in Players:GetPlayers() do
		local backpack = player:FindFirstChildOfClass("Backpack")
		if player.Character and backpack and not backpack:FindFirstChild(tool.Name) and not holding(player) then
			tool:Clone().Parent = backpack
		end
	end
end

return Mining
