--!strict
-- Landmark portals (docs/MVP-SPEC.md, Landmark portals): a server prompt on every LandmarkPortal door moves the player
-- to the matching InteriorAnchor; a "Leave" prompt on the anchor moves them back to the door's ReturnSpawnCFrame.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local Frontier = require(script.Parent.Frontier)

local PORTAL_TAG = "LandmarkPortal"
local ANCHOR_TAG = "InteriorAnchor"
local PROMPT_NAME = "LandmarkPrompt"
local COOLDOWN = 3 -- seconds between two uses per player
local HOLD = 0.25
local PROMPT_RANGE = 10
local RANGE_SLACK = 6 -- studs past the prompt range the server still accepts
local STREAM_TIMEOUT = 5
local ARRIVE_LIFT = 3 -- studs above the anchor
local SEALED_HINT = "The way is sealed."
local LOCKED_HINT = "Something is still missing."

local lastUse: { [Player]: number } = {}

local function partOf(inst: Instance): BasePart?
	return if inst:IsA("BasePart") then inst else nil
end

local function findByTag(tag: string, id: string): BasePart?
	for _, inst in CollectionService:GetTagged(tag) do
		local part = partOf(inst)
		if part and part:IsDescendantOf(workspace) and part:GetAttribute("LandmarkId") == id then
			return part
		end
	end
	return nil
end

-- Same move as TrapTeleporter.teleport (anchor, stream the destination in, PivotTo), without the flash.
local function move(player: Player, character: Model, root: BasePart, dest: CFrame)
	root.Anchored = true
	local streamed = false
	task.spawn(function()
		pcall(player.RequestStreamAroundAsync, player, dest.Position, STREAM_TIMEOUT)
		streamed = true
	end)
	local deadline = os.clock() + STREAM_TIMEOUT
	while not streamed and os.clock() < deadline do
		task.wait(0.1)
	end
	if player.Character == character and root.Parent then
		character:PivotTo(dest)
		root.AssemblyLinearVelocity = Vector3.zero
		root.Anchored = false
	end
end

-- Runs the shared checks; `dest` comes from the caller. Returns nothing: it moves or says why not.
local function use(player: Player, source: BasePart, portal: BasePart, dest: CFrame?, enter: boolean)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not (character and root and root:IsA("BasePart") and humanoid and humanoid.Health > 0) then
		return
	end
	if (root.Position - source.Position).Magnitude > PROMPT_RANGE + RANGE_SLACK then
		return
	end
	local now = os.clock()
	if now - (lastUse[player] or -math.huge) < COOLDOWN then
		return
	end
	lastUse[player] = now
	if enter then -- leaving is never refused, so nobody is shut inside
		-- shortcut: InstancePlace is sealed for now; add TeleportAsync here once the place exists.
		if portal:GetAttribute("EntryMode") ~= "Seamless" then
			Net.fire("Secrets.Hint", player, SEALED_HINT)
			return
		end
		local flag = portal:GetAttribute("LockedByFlag")
		if type(flag) == "string" and flag ~= "" and player:GetAttribute(flag) ~= true then
			Net.fire("Secrets.Hint", player, LOCKED_HINT)
			return
		end
		if dest and not Frontier.allows(player, dest.Position) then
			Net.fire("Secrets.Hint", player, SEALED_HINT)
			return
		end
	end
	if dest then
		move(player, character, root, dest)
	end
end

local function addPrompt(part: BasePart, action: string, objectText: string, onTriggered: (Player) -> ())
	if part:FindFirstChild(PROMPT_NAME) then
		return
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.KeyboardKeyCode = Enum.KeyCode.T
	prompt.Name = PROMPT_NAME
	prompt.ActionText = action
	prompt.ObjectText = objectText
	prompt.HoldDuration = HOLD
	prompt.MaxActivationDistance = PROMPT_RANGE
	prompt.RequiresLineOfSight = false
	prompt.Triggered:Connect(onTriggered)
	prompt.Parent = part
end

local function wirePortal(inst: Instance)
	local part = partOf(inst)
	if not part then
		return
	end
	local title = part:GetAttribute("Title")
	addPrompt(part, "Enter", if type(title) == "string" then title else "", function(player)
		local id = part:GetAttribute("LandmarkId")
		local anchor = if type(id) == "string" then findByTag(ANCHOR_TAG, id) else nil
		use(player, part, part, if anchor then anchor.CFrame * CFrame.new(0, ARRIVE_LIFT, 0) else nil, true)
	end)
end

local function wireAnchor(inst: Instance)
	local part = partOf(inst)
	if not part then
		return
	end
	addPrompt(part, "Leave", "", function(player)
		local id = part:GetAttribute("LandmarkId")
		local portal = if type(id) == "string" then findByTag(PORTAL_TAG, id) else nil
		local back = if portal then portal:GetAttribute("ReturnSpawnCFrame") else nil
		if portal and typeof(back) == "CFrame" then
			use(player, part, portal, back, false)
		end
	end)
end

local function unwire(inst: Instance)
	local prompt = inst:FindFirstChild(PROMPT_NAME)
	if prompt then
		prompt:Destroy()
	end
end

local LandmarkPortals = {}

function LandmarkPortals.start()
	Net.declare("Secrets.Hint") -- reused toast: the client shows its text
	for tag, wire in { [PORTAL_TAG] = wirePortal, [ANCHOR_TAG] = wireAnchor } do
		for _, inst in CollectionService:GetTagged(tag) do
			wire(inst)
		end
		CollectionService:GetInstanceAddedSignal(tag):Connect(wire)
		CollectionService:GetInstanceRemovedSignal(tag):Connect(unwire)
	end
	Players.PlayerRemoving:Connect(function(player)
		lastUse[player] = nil
	end)
end

return LandmarkPortals
