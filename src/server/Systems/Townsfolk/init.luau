--!strict
-- The townsfolk who give the side requests (docs/MVP-SPEC.md "Townsfolk"): one NPC per `NPC_Anchor` part whose `Giver`
-- attribute names a Shared.Townsfolk person, built from the StarterCharacter rig, anchored and coloured, with a Talk
-- prompt. Talking sends `Townsfolk.Talk(id, step, n)` to that player; `Townsfolk.Take` and `Townsfolk.HandIn` take and
-- hand in the request through the Journal when the player stands within SERVER_RANGE of that person.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local JournalRules = require(ReplicatedStorage.Shared.Journal)
local Net = require(ReplicatedStorage.Shared.Net)
local Townsfolk = require(ReplicatedStorage.Shared.Townsfolk)
local Journal = require(script.Parent.Journal)

local GOAL: { [string]: number } = {}
for _, side in JournalRules.SIDE do
	GOAL[side.id] = side.goal
end

local System = {}

type Look = { name: string, title: string, skin: Color3, shirt: Color3, trousers: Color3 }

local roots: { [string]: BasePart } = {} -- person id -> their spawned root

local function near(player: Player, id: string): boolean
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local npc: BasePart? = roots[id]
	return root ~= nil
		and root:IsA("BasePart")
		and npc ~= nil
		and npc.Parent ~= nil
		and (root.Position - npc.Position).Magnitude <= Townsfolk.SERVER_RANGE
end

-- "offer", "waiting", "ready" or "thanks", from the player's journal.
local function step(player: Player, id: string): (string, number)
	local state, n = Journal.sideState(player, id)
	if state == "claimed" then
		return "thanks", n
	elseif state == "active" then
		return if n >= GOAL[id] then "ready" else "waiting", n
	end
	return "offer", 0
end

local function talk(player: Player, id: string, override: string?)
	local s, n = step(player, id)
	Net.fire("Townsfolk.Talk", player, id, override or s, n)
end

-- A still copy of the StarterCharacter rig in the person's colours, feet on the anchor's bottom face (an NPC_Anchor
-- is a 6-stud marker post standing on the ground), facing the anchor's front. Fishing builds its fishmonger with it.
function System.figure(anchor: BasePart, person: Look): (Model?, BasePart?)
	local template = StarterPlayer:FindFirstChild("StarterCharacter")
	if not template or not template:IsA("Model") then
		warn("Townsfolk: no StarterCharacter rig to build from")
		return nil, nil
	end
	local model = template:Clone()
	model.Name = `{person.name} {person.title}`
	for _, d in model:GetDescendants() do
		if d:IsA("LuaSourceContainer") or d:IsA("Shirt") or d:IsA("Pants") or d:IsA("ShirtGraphic") then
			d:Destroy()
		elseif d:IsA("BasePart") then
			d.Anchored = d.Name == "HumanoidRootPart"
			d.CanCollide = false
			d.CanQuery = false -- swords and spells look for NPC Humanoids by query; the townsfolk are not targets
		end
	end
	local colors = model:FindFirstChildOfClass("BodyColors") or Instance.new("BodyColors")
	colors.HeadColor3, colors.LeftArmColor3, colors.RightArmColor3 = person.skin, person.skin, person.skin
	colors.TorsoColor3 = person.shirt
	colors.LeftLegColor3, colors.RightLegColor3 = person.trousers, person.trousers
	colors.Parent = model
	local hum = model:FindFirstChildOfClass("Humanoid")
	local root = model:FindFirstChild("HumanoidRootPart")
	if not hum or not root or not root:IsA("BasePart") then
		model:Destroy()
		return nil, nil
	end
	hum.DisplayName = `{person.name} {person.title}`
	hum.NameDisplayDistance = 40
	hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	hum.BreakJointsOnDeath = false
	hum:SetStateEnabled(Enum.HumanoidStateType.Dead, false)
	local height = hum.HipHeight + root.Size.Y / 2 + (if hum.RigType == Enum.HumanoidRigType.R6 then 2 else 0)
	local feet = anchor.CFrame * CFrame.new(0, -anchor.Size.Y / 2, 0)
	model:PivotTo(feet * CFrame.new(0, height, 0))
	return model, root
end

local function build(anchor: BasePart, person: Townsfolk.Person): Model?
	local model, root = System.figure(anchor, person)
	if not model or not root then
		return nil
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.KeyboardKeyCode = Enum.KeyCode.T
	prompt.ActionText = "Talk"
	prompt.ObjectText = `{person.name} {person.title}`
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = Townsfolk.TALK_RANGE
	prompt.RequiresLineOfSight = false
	prompt.Parent = root
	prompt.Triggered:Connect(function(player)
		if near(player, person.id) then
			talk(player, person.id)
		end
	end)

	model:SetAttribute("Person", person.id)
	CollectionService:AddTag(model, "Townsfolk")
	roots[person.id] = root
	return model
end

-- A passerby says their next line to whoever asks; the client holds the words, the server picks which.
local function buildPasserby(anchor: BasePart, person: Townsfolk.Passerby): Model?
	local model, root = System.figure(anchor, person)
	if not model or not root then
		return nil
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.KeyboardKeyCode = Enum.KeyCode.T
	prompt.ActionText = "Talk"
	prompt.ObjectText = `{person.name} {person.title}`
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = Townsfolk.TALK_RANGE
	prompt.RequiresLineOfSight = false
	prompt.Parent = root
	local said = 0
	prompt.Triggered:Connect(function(player)
		local character = player.Character
		local from = character and character:FindFirstChild("HumanoidRootPart")
		if from and from:IsA("BasePart") and (from.Position - root.Position).Magnitude <= Townsfolk.SERVER_RANGE then
			said = said % #person.chat + 1
			Net.fire("Townsfolk.Talk", player, person.id, "chat", said)
		end
	end)
	model:SetAttribute("Person", person.id)
	CollectionService:AddTag(model, "Townsfolk")
	return model
end

function System.start()
	Net.declare("Townsfolk.Talk")
	local folder = Instance.new("Folder")
	folder.Name = "Townsfolk"
	folder.Parent = workspace
	local spawned: { [BasePart]: Model } = {}

	local function added(anchor: Instance)
		local id = anchor:GetAttribute("Giver")
		local person = if type(id) == "string" then Townsfolk.BY_ID[id] else nil
		local passerby = if type(id) == "string" then Townsfolk.PASSERSBY[id] else nil
		if passerby and anchor:IsA("BasePart") and not spawned[anchor] then
			local model = buildPasserby(anchor, passerby)
			if model then
				model.Parent = folder
				spawned[anchor] = model
			end
		elseif person and anchor:IsA("BasePart") and (roots :: { [string]: BasePart? })[person.id] == nil then
			local model = build(anchor, person)
			if model then
				model.Parent = folder
				spawned[anchor] = model
			end
		end
	end
	CollectionService:GetInstanceAddedSignal("NPC_Anchor"):Connect(added)
	CollectionService:GetInstanceRemovedSignal("NPC_Anchor"):Connect(function(anchor: Instance)
		local model: Model? = if anchor:IsA("BasePart") then spawned[anchor] else nil
		if model then
			local id = model:GetAttribute("Person")
			if type(id) == "string" then
				roots[id] = nil
			end
			model:Destroy()
			spawned[anchor :: BasePart] = nil
		end
	end)
	for _, anchor in CollectionService:GetTagged("NPC_Anchor") do
		added(anchor)
	end

	local function valid(player: Player, id: any): boolean
		return type(id) == "string" and Townsfolk.BY_ID[id] ~= nil and near(player, id)
	end
	Net.on("Townsfolk.Take", { perSecond = 3, check = valid }, function(player: Player, id: string)
		local result = Journal.accept(player, id)
		talk(player, id, if result == "full" then "full" else nil)
	end)
	Net.on("Townsfolk.HandIn", { perSecond = 3, check = valid }, function(player: Player, id: string)
		Journal.handIn(player, id)
		talk(player, id)
	end)
end

return System
