--!strict
-- A landed fish held up in the angler's left hand, drawn on every client while the server's HeldFish attribute is on
-- the character (docs/MVP-SPEC.md "Fishing"). Five plain parts tinted by rarity; the arm is raised here only.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local FishData = require(ReplicatedStorage.Shared.FishData)

local Held = {}

local SWING = 2.1 -- radians the left arm is swung forward and up
local RAISE = CFrame.Angles(0, 0, -SWING) -- the R6 left shoulder's forward swing
-- The fish's frame in the arm (X its length, Y its height), level and upright once the arm is raised.
local HAND =
	CFrame.fromMatrix(Vector3.new(0, -1.3, 0), Vector3.xAxis, Vector3.new(0, math.cos(SWING), -math.sin(SWING)))

local held: { [Model]: { model: Model, shoulder: Motor6D? } } = {}

local function piece(model: Model, arm: BasePart, class: string, size: Vector3, at: CFrame, color: Color3)
	local part = Instance.new(class) :: BasePart
	part.Size, part.Color, part.Material = size, color, Enum.Material.SmoothPlastic
	part.CanCollide, part.CanTouch, part.CanQuery, part.Massless = false, false, false, true
	part.CFrame = arm.CFrame * HAND * at
	local weld = Instance.new("WeldConstraint")
	weld.Part0, weld.Part1 = arm, part
	weld.Parent = part
	part.Parent = model
end

local function draw(character: Model, arm: BasePart, fish: FishData.Fish): Model
	local rarity = FishData.RARITY[fish.rarity]
	local long = 0.8 + rarity.rank * 0.18
	local tall, thick = long * 0.34, long * 0.12
	local fin = rarity.color:Lerp(Color3.new(), 0.35)
	local model = Instance.new("Model")
	model.Name = "HeldFish"
	piece(model, arm, "Part", Vector3.new(long * 0.6, tall, thick), CFrame.identity, rarity.color)
	-- two wedges each for the nose and the tail; both widen toward +X
	for _, x in { -0.4, 0.4 } do
		for _, up in { 1, -1 } do
			local turn = CFrame.fromMatrix(Vector3.zero, -Vector3.zAxis * up, Vector3.yAxis * up, Vector3.xAxis)
			local at = CFrame.new(long * x, up * tall / 4, 0) * turn
			local size = Vector3.new(thick, tall / 2, long * 0.2)
			piece(model, arm, "WedgePart", size, at, if x < 0 then rarity.color else fin)
		end
	end
	model.Parent = character
	return model
end

local function drop(character: Model)
	local entry = held[character]
	if entry then
		held[character] = nil
		entry.model:Destroy()
	end
end

local function show(character: Model)
	drop(character)
	local id = character:GetAttribute("HeldFish")
	local fish = if type(id) == "string" then FishData.BY_ID[id] else nil
	local arm = character:FindFirstChild("Left Arm")
	if not fish or not arm or not arm:IsA("BasePart") then
		return
	end
	local torso = character:FindFirstChild("Torso")
	local shoulder = torso and torso:FindFirstChild("Left Shoulder")
	held[character] = {
		model = draw(character, arm, fish),
		shoulder = if shoulder and shoulder:IsA("Motor6D") then shoulder else nil,
	}
end

local function watch(player: Player)
	local function on(character: Model)
		character:GetAttributeChangedSignal("HeldFish"):Connect(function()
			show(character)
		end)
		show(character)
	end
	player.CharacterAdded:Connect(on)
	player.CharacterRemoving:Connect(drop)
	if player.Character then
		on(player.Character)
	end
end

function Held.start()
	Players.PlayerAdded:Connect(watch)
	for _, player in Players:GetPlayers() do
		watch(player)
	end
	local function raise()
		for character, entry in held do
			if not character:IsDescendantOf(workspace) then
				drop(character)
			elseif entry.shoulder then
				entry.shoulder.Transform = RAISE
			end
		end
	end
	-- deferred, as in R6Pose: after the Animator and the other systems that pose players in this event
	RunService.PreSimulation:Connect(function()
		if next(held) then
			task.defer(raise)
		end
	end)
end

return Held
