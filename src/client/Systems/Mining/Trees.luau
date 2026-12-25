--!strict
-- The open world's trees as this client sees them (docs/MVP-SPEC.md "Gathering"): where they stand, and for a felled
-- one the hidden model, the stump and the copy that tips over. The tree Model itself is never changed.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MiningConfig = require(ReplicatedStorage.Shared.MiningConfig)
local Sounds = require(script.Parent.Parent.Parent.Sounds)
local Fx = require(script.Parent.Fx)

local FALL_RANGE = 150 -- studs: nearer than this a felled tree is seen to fall
local FALL_TIME = 1.1
local FADE_TIME = 0.8
local MAX_FALLING = 4
local JUST_NOW = 1 -- seconds after a blow in which a felling is that blow's
local SETTLE = 0.15 -- lets the blow's remote arrive before the new Health is acted on
local STUMP_TALL = 1.5

type Solid = { collide: boolean, query: boolean }
type Watched = {
	connections: { RBXScriptConnection },
	felled: boolean,
	hidden: { [BasePart]: Solid }, -- what each part was before it was hidden
	stump: { BasePart },
	point: Vector3?,
	struckAt: number,
}

local Trees = {}

-- Every streamed-in tree and where its foot is.
Trees.all = {} :: { [Model]: Vector3 }

local watched: { [Model]: Watched } = {}
local falling = 0

function Trees.standing(tree: Model): boolean
	local health = tree:GetAttribute("Health")
	return type(health) ~= "number" or health > 0
end

function Trees.radius(tree: Model): number
	local radius = tree:GetAttribute("Radius")
	return if type(radius) == "number" then radius else 1
end

local function hide(state: Watched, part: Instance)
	if part:IsA("BasePart") then
		if not state.hidden[part] then
			state.hidden[part] = { collide = part.CanCollide, query = part.CanQuery }
		end
		part.LocalTransparencyModifier = 1
		part.CanCollide, part.CanQuery = false, false
	end
end

local function restore(state: Watched)
	state.felled = false
	for part, was in state.hidden do
		part.LocalTransparencyModifier = 0
		part.CanCollide, part.CanQuery = was.collide, was.query
	end
	table.clear(state.hidden)
	for _, part in state.stump do
		part:Destroy()
	end
	table.clear(state.stump)
end

local function wood(state: Watched, color: Color3, height: number, width: number, at: Vector3)
	local part = Instance.new("Part")
	part.Shape = Enum.PartType.Cylinder
	part.Size = Vector3.new(height, width, width)
	part.CFrame = CFrame.new(at) * CFrame.Angles(0, 0, math.pi / 2)
	part.Color = color
	part.Material = Enum.Material.Wood
	part.Anchored = true
	part.CanCollide, part.CanTouch, part.CanQuery = false, false, false
	part.Parent = workspace
	table.insert(state.stump, part)
end

local function raiseStump(tree: Model, state: Watched)
	local kind = MiningConfig.KINDS[tree:GetAttribute("Kind") :: string]
	local color = if kind then kind.color else MiningConfig.KINDS.Greenwood.color
	local foot, width = tree:GetPivot().Position, Trees.radius(tree) * 2
	wood(state, color, STUMP_TALL, width, foot + Vector3.yAxis * STUMP_TALL / 2)
	wood(state, color:Lerp(Color3.new(1, 1, 1), 0.3), 0.1, width * 0.85, foot + Vector3.yAxis * STUMP_TALL)
end

-- Tips a copy of the tree away from `from`. Called before the tree is hidden.
local function fall(tree: Model, from: Vector3)
	if falling >= MAX_FALLING then
		return
	end
	local copy = tree:Clone()
	if not copy then
		return
	end
	local parts: { BasePart } = {}
	for _, thing in { copy :: Instance, table.unpack(copy:GetDescendants()) } do
		for _, tag in CollectionService:GetTags(thing) do
			CollectionService:RemoveTag(thing, tag)
		end
		if thing:IsA("BasePart") then
			thing.Anchored = true
			thing.CanCollide, thing.CanTouch, thing.CanQuery = false, false, false
			thing.CastShadow = false
			table.insert(parts, thing)
		end
	end
	local start = copy:GetPivot()
	local foot = start.Position
	local away = (foot - from) * Vector3.new(1, 0, 1)
	away = if away.Magnitude > 0.1 then away.Unit else Vector3.xAxis
	local axis = Vector3.new(0, 1, 0):Cross(away)
	local tall = copy:GetExtentsSize().Y
	copy.Parent = workspace
	falling += 1
	Sounds.play("StoneCreak", foot, 0.5, FALL_RANGE)
	task.spawn(function()
		local t = 0
		while t < FALL_TIME do
			t = math.min(t + task.wait(), FALL_TIME)
			local turn = CFrame.fromAxisAngle(axis, math.rad(86) * (t / FALL_TIME) ^ 2)
			copy:PivotTo(CFrame.new(foot) * turn * CFrame.new(-foot) * start)
		end
		local crown = foot + away * tall * 0.6
		Sounds.play("Hit", crown, 1, FALL_RANGE)
		Fx.dust(crown, Color3.fromRGB(150, 130, 100), 24)
		local faded = 0
		while faded < 1 do
			faded = math.min(faded + task.wait() / FADE_TIME, 1)
			for _, part in parts do
				part.LocalTransparencyModifier = faded
			end
		end
		copy:Destroy()
		falling -= 1
	end)
end

local function apply(tree: Model)
	local state = watched[tree]
	if not state then
		return
	end
	if Trees.standing(tree) then
		if state.felled then
			restore(state)
		end
		return
	end
	if state.felled then
		return
	end
	state.felled = true
	local character = Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local point = state.point
	if
		point
		and os.clock() - state.struckAt < JUST_NOW
		and root
		and root:IsA("BasePart")
		and (tree:GetPivot().Position - root.Position).Magnitude <= FALL_RANGE
	then
		fall(tree, point)
	end
	for _, thing in tree:GetDescendants() do
		hide(state, thing)
	end
	raiseStump(tree, state)
end

local function watch(tree: Model): Watched
	local known = watched[tree]
	if known then
		return known
	end
	local state: Watched = { connections = {}, felled = false, hidden = {}, stump = {}, point = nil, struckAt = 0 }
	watched[tree] = state
	table.insert(
		state.connections,
		tree:GetAttributeChangedSignal("Health"):Connect(function()
			task.delay(SETTLE, apply, tree)
		end)
	)
	table.insert(
		state.connections,
		tree.DescendantAdded:Connect(function(thing)
			if state.felled then
				hide(state, thing)
			end
		end)
	)
	return state
end

-- A blow landed on `tree` at `point`.
function Trees.struck(tree: Model, point: Vector3)
	local state = watch(tree)
	state.point, state.struckAt = point, os.clock()
	apply(tree)
end

local function add(tree: Instance)
	if tree:IsA("Model") then
		Trees.all[tree] = tree:GetPivot().Position
		if tree:GetAttribute("Health") ~= nil then
			watch(tree)
			apply(tree)
		end
	end
end

local function remove(tree: Instance)
	if not tree:IsA("Model") then
		return
	end
	Trees.all[tree] = nil
	local state = watched[tree]
	if state then
		for _, connection in state.connections do
			connection:Disconnect()
		end
		restore(state)
		watched[tree] = nil
	end
end

function Trees.start()
	CollectionService:GetInstanceAddedSignal(MiningConfig.TREE_TAG):Connect(add)
	CollectionService:GetInstanceRemovedSignal(MiningConfig.TREE_TAG):Connect(remove)
	for _, tree in CollectionService:GetTagged(MiningConfig.TREE_TAG) do
		add(tree)
	end
end

return Trees
