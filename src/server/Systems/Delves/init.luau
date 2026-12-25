--!strict
-- Pocket-hall chests (docs/MVP-SPEC.md, Open-world pass): a small chest and an "Open" prompt on every ChestAnchor of a
-- hall in OpenWorld.DELVES. The server checks range, cooldown, frontier and the Memory Book; one hoard per player.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MemoryBookRules = require(ReplicatedStorage.Shared.MemoryBook)
local Net = require(ReplicatedStorage.Shared.Net)
local OpenWorld = require(ReplicatedStorage.Shared.OpenWorld)
local Frontier = require(script.Parent.Frontier)
local Inventory = require(script.Parent.Inventory)
local MemoryBook = require(script.Parent.MemoryBook)
local PlayerData = require(script.Parent.PlayerData)

local TAG = "ChestAnchor"
local PROMPT_NAME = "DelvePrompt"
local BUILT_NAME = "DelveChest"
local HOLD = 0.5
local RANGE_MARGIN = 2 -- the prompt reaches a little less far than the server accepts
local ALREADY = "You have already opened this hoard."
local WOOD = Color3.fromRGB(110, 72, 40)
local GOLD = Color3.fromRGB(214, 170, 60)

local lastTry: { [Player]: number } = {}

local function piece(
	parent: Instance,
	name: string,
	size: Vector3,
	cframe: CFrame,
	color: Color3,
	material: Enum.Material
)
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.CFrame = cframe
	part.Color = color
	part.Material = material
	part.Anchored = true
	part.CastShadow = false
	part.Parent = parent
	return part
end

-- Wooden box, a lid and a gold band, standing on the floor under the anchor (the anchor's bottom face).
local function buildChest(anchor: BasePart): Model
	local model = Instance.new("Model")
	model.Name = BUILT_NAME
	local base = CFrame.new(anchor.Position - Vector3.new(0, anchor.Size.Y / 2, 0))
	piece(model, "Box", Vector3.new(3, 1.6, 2), base * CFrame.new(0, 0.8, 0), WOOD, Enum.Material.Wood)
	local lid = piece(model, "Lid", Vector3.new(3.1, 0.6, 2.1), base * CFrame.new(0, 1.9, 0), WOOD, Enum.Material.Wood)
	local band =
		piece(model, "Band", Vector3.new(0.4, 2.3, 2.2), base * CFrame.new(0, 1.15, 0), GOLD, Enum.Material.Metal)
	band.CanCollide = false
	lid.CanCollide = false
	return model
end

local function wire(inst: Instance)
	if not inst:IsA("BasePart") then
		return
	end
	local anchor = inst
	local id = anchor:GetAttribute("LandmarkId")
	local delve = if type(id) == "string" then OpenWorld.DELVES[id] else nil
	if type(id) ~= "string" or not delve or anchor:FindFirstChild(PROMPT_NAME) then
		return
	end
	buildChest(anchor).Parent = anchor
	local prompt = Instance.new("ProximityPrompt")
	prompt.KeyboardKeyCode = Enum.KeyCode.T
	prompt.Name = PROMPT_NAME
	prompt.ActionText = "Open"
	prompt.ObjectText = delve.title
	prompt.HoldDuration = HOLD
	prompt.MaxActivationDistance = OpenWorld.DELVE.useRange - RANGE_MARGIN
	prompt.RequiresLineOfSight = false
	prompt.Triggered:Connect(function(player)
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if not (root and root:IsA("BasePart") and humanoid and humanoid.Health > 0) then
			return
		end
		if (root.Position - anchor.Position).Magnitude > OpenWorld.DELVE.useRange then
			return
		end
		local now = os.clock()
		if now - (lastTry[player] or -math.huge) < OpenWorld.DELVE.cooldown then
			return
		end
		lastTry[player] = now
		local data = PlayerData.get(player)
		if not data or not Frontier.allows(player, anchor.Position) then
			return
		end
		local entryId = "delve:" .. id
		if MemoryBookRules.has(data.MemoryBook.entries, entryId) then
			Net.fire("Secrets.Hint", player, ALREADY)
			return
		end
		if Inventory.addGold(player, OpenWorld.DELVE.gold) then
			MemoryBook.record(player, entryId, delve.title)
		end
	end)
	prompt.Parent = anchor
end

local function unwire(inst: Instance)
	for _, name in { PROMPT_NAME, BUILT_NAME } do
		local child = inst:FindFirstChild(name)
		if child then
			child:Destroy()
		end
	end
end

local Delves = {}

function Delves.start()
	for id in OpenWorld.DELVES do
		assert(MemoryBookRules.validId("delve:" .. id), `Delves: "delve:{id}" does not fit the Memory Book`)
	end
	Net.declare("Secrets.Hint") -- reused toast; declare is shared with LandmarkPortals
	for _, inst in CollectionService:GetTagged(TAG) do
		wire(inst)
	end
	CollectionService:GetInstanceAddedSignal(TAG):Connect(wire)
	CollectionService:GetInstanceRemovedSignal(TAG):Connect(unwire)
	Players.PlayerRemoving:Connect(function(player)
		lastTry[player] = nil
	end)
end

return Delves
