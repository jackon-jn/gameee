--!strict
-- Finest client: shows this server's three best forges floating over each FinestPlinth with a name label.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local ForgeRules = require(ReplicatedStorage.Shared.Forge)
local Mutations = require(ReplicatedStorage.Shared.Mutations)
local Banners = require(script.Parent.Banners)
local Forge = require(script.Parent.Forge)
local Theme = require(script.Parent.Parent.Theme)

local Finest = {}

local TAG = "FinestPlinth"
local FLOAT_HEIGHT = 4 -- studs above the plinth's centre
local ANIMATE_RANGE = 200 -- studs from the camera within which the item turns
local JOIN_GRACE = 1 -- seconds after start during which a first-place change is the state at join

type Entry = {
	plinth: BasePart,
	model: Model?,
	name: TextLabel,
	rarity: TextLabel,
	mutation: TextLabel,
	forger: TextLabel,
	signature: string,
	conns: { RBXScriptConnection },
	pending: boolean,
}

local entries: { [BasePart]: Entry } = {}
local template: Instance? = nil
local startedAt = 0

local function text(plinth: BasePart, attribute: string): string
	local value = plinth:GetAttribute(attribute)
	return if type(value) == "string" then value else ""
end

local function newModel(): Model?
	if not (template and template:IsA("Model")) then
		return nil
	end
	local model = template:Clone()
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.Anchored = true
			part.CanCollide = false
			part.CanQuery = false
			part.CanTouch = false
		end
	end
	if not model.PrimaryPart then
		model.PrimaryPart = model:FindFirstChildWhichIsA("BasePart", true)
	end
	return model
end

local function refresh(entry: Entry, quiet: boolean?)
	entry.pending = false
	local plinth = entry.plinth
	local item, rarityId, mutationId, forger =
		text(plinth, "ItemName"), text(plinth, "Rarity"), text(plinth, "Mutation"), text(plinth, "Forger")
	local rarity = ForgeRules.rarity(rarityId)
	local mutation = if mutationId ~= "" then Mutations.get(mutationId) else nil
	local color = if rarity then rarity.color else Theme.TEXT
	local filled = item ~= ""

	entry.name.Text = item
	entry.name.TextColor3 = color
	entry.rarity.Text = rarityId
	entry.rarity.TextColor3 = color
	entry.mutation.Text = mutationId
	entry.mutation.TextColor3 = if mutation then mutation.color else Theme.TEXT
	entry.forger.Text = if filled then `forged by {forger}` else ""

	if filled and not entry.model then
		local model = newModel()
		if model then
			model:PivotTo(CFrame.new(plinth.Position + Vector3.new(0, FLOAT_HEIGHT, 0)))
			model.Parent = workspace
			entry.model = model
		end
	elseif not filled and entry.model then
		entry.model:Destroy()
		entry.model = nil
	end
	if entry.model then
		Forge.tint(entry.model, color)
	end

	local signature = `{item}|{rarityId}|{mutationId}|{forger}`
	local changed = signature ~= entry.signature
	entry.signature = signature
	if
		changed
		and not quiet
		and filled
		and plinth:GetAttribute("Place") == 1
		and os.clock() - startedAt > JOIN_GRACE
	then
		local prefix = if mutationId ~= "" then mutationId .. " " else ""
		Banners.toast("Finest this server", `{prefix}{rarityId} {item}, forged by {forger}`, color, nil, 30)
	end
end

local function watch(instance: Instance)
	if not instance:IsA("BasePart") or entries[instance] then
		return
	end
	local gui = Instance.new("BillboardGui")
	gui.Name = "FinestLabel"
	gui.Size = UDim2.fromOffset(260, 84)
	gui.StudsOffsetWorldSpace = Vector3.new(0, FLOAT_HEIGHT + 3.5, 0)
	gui.MaxDistance = 120
	gui.Adornee = instance
	local function line(top: number, height: number, size: number, title: boolean): TextLabel
		local label = Theme.label(gui, "", { size = size, title = title, alignX = Enum.TextXAlignment.Center })
		label.Position = UDim2.fromScale(0, top)
		label.Size = UDim2.fromScale(1, height)
		return label
	end
	local entry: Entry = {
		plinth = instance,
		model = nil,
		name = line(0, 0.32, 22, true),
		rarity = line(0.32, 0.22, 16, false),
		mutation = line(0.54, 0.22, 16, false),
		forger = line(0.76, 0.24, 14, false),
		signature = "",
		conns = {},
		pending = false,
	}
	entry.forger.TextColor3 = Theme.MUTED
	gui.Parent = instance
	entries[instance] = entry
	-- The server writes four attributes in a row; refresh once per frame for all of them.
	local function queue()
		if not entry.pending then
			entry.pending = true
			task.defer(refresh, entry)
		end
	end
	for _, attribute in { "ItemName", "Rarity", "Mutation", "Forger" } do
		table.insert(entry.conns, instance:GetAttributeChangedSignal(attribute):Connect(queue))
	end
	refresh(entry, true) -- the state found when the plinth streams in is not news
end

local function unwatch(instance: Instance)
	local entry = entries[instance :: BasePart]
	if not entry then
		return
	end
	entries[instance :: BasePart] = nil
	for _, conn in entry.conns do
		conn:Disconnect()
	end
	if entry.model then
		entry.model:Destroy()
	end
	local gui = instance:FindFirstChild("FinestLabel")
	if gui then
		gui:Destroy()
	end
end

function Finest.start()
	startedAt = os.clock()
	for _, instance in CollectionService:GetTagged(TAG) do
		watch(instance)
	end
	CollectionService:GetInstanceAddedSignal(TAG):Connect(watch)
	CollectionService:GetInstanceRemovedSignal(TAG):Connect(unwatch)

	-- One loop for every plinth: turn and bob the items near the camera.
	RunService.Heartbeat:Connect(function()
		local camera = workspace.CurrentCamera
		if not camera then
			return
		end
		local t = os.clock()
		for plinth, entry in entries do
			local model = entry.model
			if model and (plinth.Position - camera.CFrame.Position).Magnitude <= ANIMATE_RANGE then
				local pos = plinth.Position + Vector3.new(0, FLOAT_HEIGHT + math.sin(t * 2) * 0.3, 0)
				model:PivotTo(CFrame.new(pos) * CFrame.Angles(0, t * 0.8, 0))
			end
		end
	end)

	task.spawn(function() -- the display model is looked up once; items already filled appear when it arrives
		local assets = ReplicatedStorage:WaitForChild("Assets", 10)
		template = if assets then assets:WaitForChild("ForgeDisplay", 10) else nil
		for _, entry in entries do
			refresh(entry)
		end
	end)
end

return Finest
