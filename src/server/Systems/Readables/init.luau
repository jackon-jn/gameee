--!strict
-- Readables server: a ProximityPrompt on every Readable part; a triggered page may grant a player attribute.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Data = require(ReplicatedStorage.Shared.Readables)
local MemoryBook = require(script.Parent.MemoryBook)
local Frontier = require(script.Parent.Frontier)
local Journal = require(script.Parent.Journal)

local Readables = {}

local TAG = "Readable"
local PROMPT_DISTANCE = 10
local TRIGGER_DISTANCE = 14

local warned: { [string]: boolean } = {}

local function addPrompt(part: Instance)
	if not part:IsA("BasePart") then
		return
	end
	local id = part:GetAttribute("Page")
	local page = if type(id) == "string" then Data.PAGES[id] else nil
	if not page then
		local key = tostring(id)
		if not warned[key] then
			warned[key] = true
			warn(`Readables: unknown page {key} on {part:GetFullName()}`)
		end
		return
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = page.action
	prompt.ObjectText = page.title
	prompt.MaxActivationDistance = PROMPT_DISTANCE
	prompt.HoldDuration = 0
	prompt.RequiresLineOfSight = false
	prompt.Style = Enum.ProximityPromptStyle.Default
	prompt.KeyboardKeyCode = Enum.KeyCode.T -- E is an ability; every prompt in the world is T
	prompt.Triggered:Connect(function(player: Player)
		local root = if player.Character then player.Character:FindFirstChild("HumanoidRootPart") else nil
		if not (root and root:IsA("BasePart")) or (root.Position - part.Position).Magnitude > TRIGGER_DISTANCE then
			return
		end
		if id == "QuestBoard" then
			Journal.openBoard(player)
		end
		if page.grant then
			player:SetAttribute(page.grant, true)
		end
		if page.lore and Frontier.allows(player, root.Position) then
			MemoryBook.record(player, "lore:" .. tostring(id), page.title)
		end
	end)
	prompt.Parent = part
end

function Readables.start()
	for _, part in CollectionService:GetTagged(TAG) do
		addPrompt(part)
	end
	CollectionService:GetInstanceAddedSignal(TAG):Connect(addPrompt)
end

return Readables
