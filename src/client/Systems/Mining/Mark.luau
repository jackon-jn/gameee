--!strict
-- The sweet spot of the node this player last worked on: an amber diamond on its surface and a small one that shows
-- through it (docs/MVP-SPEC.md "Gathering").
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local MiningConfig = require(ReplicatedStorage.Shared.MiningConfig)
local Theme = require(script.Parent.Parent.Parent.Theme)

local Mark = {}

local RANGE = 25 -- studs from the node
local CHEST = 3 -- studs above the node's pivot
local SIZE = 0.45

local node: Model? = nil
local gem: Part? = nil
local through: BillboardGui
local placedFor = ""

local function make(): Part
	local part = Instance.new("Part")
	part.Name = "SweetMark"
	part.Anchored = true
	part.CanCollide, part.CanTouch, part.CanQuery = false, false, false
	part.CastShadow = false
	part.Material = Enum.Material.Neon
	part.Color = Theme.GOLD
	through = Instance.new("BillboardGui")
	through.Name = "SweetMark"
	through.Size = UDim2.fromOffset(14, 14)
	through.AlwaysOnTop = true
	through.ResetOnSpawn = false
	through.Adornee = part
	local diamond = Instance.new("Frame")
	diamond.AnchorPoint = Vector2.new(0.5, 0.5)
	diamond.Position = UDim2.fromScale(0.5, 0.5)
	diamond.Size = UDim2.fromOffset(8, 8)
	diamond.Rotation = 45
	diamond.BackgroundColor3 = Theme.GOLD
	diamond.BackgroundTransparency = 0.35
	diamond.BorderSizePixel = 0
	diamond.Parent = through
	through.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	return part
end

-- Where the mark stands: the first surface met coming in from the sweet side. A tree's is its trunk.
local function place(target: Model, sweet: number): CFrame
	local out = Vector3.new(math.cos(math.rad(sweet)), 0, math.sin(math.rad(sweet)))
	local foot = target:GetPivot().Position
	local kind = MiningConfig.KINDS[target:GetAttribute("Kind") :: string]
	local radius = target:GetAttribute("Radius")
	local at
	if type(radius) == "number" then
		at = foot + Vector3.yAxis * CHEST + out * radius
	else
		local scale = target:GetScale() -- a rock shrinks as it is worked
		local middle = foot + Vector3.yAxis * CHEST * scale
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Include
		params.FilterDescendantsInstances = { target }
		local hit = workspace:Raycast(middle + out * 20, -out * 20, params)
		at = if hit then hit.Position else middle + out * (if kind and kind.size then kind.size / 2 else 3) * scale
	end
	at += out * 0.15
	return CFrame.lookAt(at, at + out) * CFrame.Angles(0, 0, math.pi / 4)
end

local function step()
	local target = node
	if not target then
		return
	end
	local character = Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local sweet, health = target:GetAttribute("Sweet"), target:GetAttribute("Health")
	if
		(type(health) == "number" and health <= 0)
		or not target:IsDescendantOf(workspace)
		or not root
		or not root:IsA("BasePart")
		or (target:GetPivot().Position - root.Position).Magnitude > RANGE
	then
		Mark.watch(nil)
		return
	end
	if type(sweet) ~= "number" then
		return -- the blow's remote came before the attribute
	end
	local part = gem :: Part
	local key = `{sweet} {health}` -- a rock shrinks with its health
	if key ~= placedFor then
		placedFor = key
		part.CFrame = place(target, sweet)
		part.Parent = workspace
		through.Enabled = true
	end
	local pulse = if GuiService.ReducedMotionEnabled then 1 else 1 + 0.15 * math.sin(os.clock() * 4)
	part.Size = Vector3.new(SIZE * pulse, SIZE * pulse, 0.12)
end

function Mark.watch(target: Model?)
	if gem and target ~= node then
		gem.Parent = nil -- until the new node's own side is known
		through.Enabled = false
	end
	node = target
	placedFor = ""
	if target then
		gem = gem or make()
	end
end

function Mark.start()
	RunService.Heartbeat:Connect(step)
end

return Mark
