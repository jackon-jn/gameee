--!strict
-- The one row the hub's people add to the screen, under the quest cards: a wax seal with the price on the player's
-- head while there is one, and where to bring a lost traveller while the player leads or carries one.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.CivilianConfig)
local Minimap = require(script.Parent.Parent.Minimap)
local Theme = require(script.Parent.Parent.Parent.Theme)

local SIZE = 34 -- px: the row fits between the quest cards and the health bar on an 844 x 390 phone
local GAP = 6

local player = Players.LocalPlayer

local Seal = {}

local screen: ScreenGui
local seal: Frame
local number: TextLabel
local pulse: UIScale
local note: Frame
local cards: { GuiObject } = {} -- the story and objective cards: this row goes under the lower one
local bounty = 0
local leading = false

local function place()
	local aside = player:GetAttribute("CardsAside") == true -- the Chronicler is writing there (a short phone)
	seal.Visible = bounty > 0 and not aside
	note.Visible = leading and not aside
	if not seal.Visible and not note.Visible then
		return
	end
	local x, width = Minimap.cardSpan(screen.AbsoluteSize.X)
	local y = Minimap.MARGIN
	for _, card in cards do
		if card.Visible then
			y = math.max(y, card.AbsolutePosition.Y - screen.AbsolutePosition.Y + card.AbsoluteSize.Y + GAP)
		end
	end
	seal.Position = UDim2.fromOffset(x + SIZE / 2, y + SIZE / 2)
	local beside = if seal.Visible then SIZE + GAP else 0
	note.Position = UDim2.fromOffset(x + beside, y)
	note.Size = UDim2.fromOffset(width - beside, SIZE)
end

-- A round of wax with an uneven edge: squares turned over each other, with a pressed ring.
local function buildSeal()
	seal = Instance.new("Frame")
	seal.Name = "Bounty"
	seal.AnchorPoint = Vector2.new(0.5, 0.5)
	seal.Size = UDim2.fromOffset(SIZE, SIZE)
	seal.BackgroundTransparency = 1
	seal.Visible = false
	for i = 0, 2 do
		local wax = Instance.new("Frame")
		wax.AnchorPoint = Vector2.new(0.5, 0.5)
		wax.Position = UDim2.fromScale(0.5, 0.5)
		wax.Size = UDim2.fromScale(0.86, 0.86)
		wax.Rotation = i * 30
		wax.BackgroundColor3 = Theme.WAX
		wax.BorderSizePixel = 0
		Theme.corner(wax, 8)
		wax.Parent = seal
	end
	local ring = Instance.new("Frame")
	ring.AnchorPoint = Vector2.new(0.5, 0.5)
	ring.Position = UDim2.fromScale(0.5, 0.5)
	ring.Size = UDim2.fromScale(0.74, 0.74)
	ring.BackgroundColor3 = Theme.WAX:Lerp(Theme.SHADOW, 0.25)
	ring.BorderSizePixel = 0
	Theme.corner(ring, SIZE)
	ring.Parent = seal
	number = Theme.label(ring, "", {
		size = 13,
		bold = true,
		color = Theme.PARCHMENT,
		alignX = Enum.TextXAlignment.Center,
	})
	number.Size = UDim2.fromScale(1, 1)
	number.TextWrapped = false
	pulse = Instance.new("UIScale")
	pulse.Parent = seal
	seal.Parent = screen
end

local function onBounty()
	local value = player:GetAttribute("Bounty")
	local now = if type(value) == "number" then value else 0
	if now > bounty then
		pulse.Scale = 1.4
		TweenService:Create(pulse, Theme.MOTION.settle, { Scale = 1 }):Play()
	end
	bounty = now
	number.Text = tostring(now)
	place()
end

-- Shows or hides where to bring the traveller.
function Seal.lead(on: boolean)
	if on ~= leading then
		leading = on
		place()
	end
end

local function watch(screenName: string, cardName: string)
	local gui = player:WaitForChild("PlayerGui"):WaitForChild(screenName, 60)
	local card = gui and gui:WaitForChild(cardName, 60)
	if card and card:IsA("GuiObject") then
		table.insert(cards, card)
		for _, property in { "Visible", "AbsolutePosition", "AbsoluteSize" } do
			card:GetPropertyChangedSignal(property):Connect(place)
		end
		place()
	end
end

function Seal.start()
	screen = Theme.screen("CivilianRow", 5)
	screen.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets -- same screen space as the quest cards
	buildSeal()
	note = Theme.panel(screen, "Lead")
	note.Visible = false
	local line = Theme.label(note, `Lead the {Config.LOST_LOOK.name:lower()} to the Sanctuary`, { size = 14 })
	line.Position = UDim2.fromOffset(10, 2)
	line.Size = UDim2.new(1, -20, 1, -4)
	line.TextScaled = true -- shrinks to fit a small phone's narrow card
	screen:GetPropertyChangedSignal("AbsoluteSize"):Connect(place)
	Minimap.resized:Connect(place)
	player:GetAttributeChangedSignal("CardsAside"):Connect(place)
	player:GetAttributeChangedSignal("Bounty"):Connect(onBounty)
	onBounty()
	task.spawn(watch, "StoryTracker", "Tracker")
	task.spawn(watch, "Objective", "Objective")
end

return Seal
