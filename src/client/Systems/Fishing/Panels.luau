--!strict
-- The fishmonger's and the cooking fire's screens (opened by their prompts), the toasts for a sale or a meal, and the
-- landed card. They only show and ask: the server prices, sells and cooks.
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local FishData = require(ReplicatedStorage.Shared.FishData)
local FishingConfig = require(ReplicatedStorage.Shared.FishingConfig)
local Items = require(ReplicatedStorage.Shared.Items)
local Net = require(ReplicatedStorage.Shared.Net)
local MenuKeys = require(script.Parent.Parent.Parent.MenuKeys)
local Sounds = require(script.Parent.Parent.Parent.Sounds)
local Theme = require(script.Parent.Parent.Parent.Theme)
local Banners = require(script.Parent.Parent.Banners)
local Reel = require(script.Parent.Reel)

local MAX_ROWS = 100
local CARD_SECONDS = 3.5
local KEEP_RANK = FishData.RARITY.Legendary.rank -- "Sell all" leaves this rank and up (the server decides)

local player = Players.LocalPlayer

local Panels = {}

local creel: () -> { FishingConfig.Caught }
local screen: ScreenGui? = nil
local status: TextLabel? = nil -- the open panel's line under its title: the last sale or meal
local render: (() -> ())? = nil
local walk: RBXScriptConnection? = nil
local card: ScreenGui? = nil

local function close()
	if walk then
		walk:Disconnect()
		walk = nil
	end
	if screen then
		screen:Destroy()
		screen, render, status = nil, nil, nil
	end
end

local function rarityColor(rarity: string): Color3
	return FishData.RARITY[rarity].color
end

local function line(parent: Instance, text: string, y: number, right: number, size: number, color: Color3?): TextLabel
	local label = Theme.label(parent, text, { size = size, color = color })
	label.Position = UDim2.fromOffset(10, y)
	label.Size = UDim2.new(1, -right - 10, 0, size + 4)
	label.TextWrapped = false
	label.TextTruncate = Enum.TextTruncate.AtEnd
	return label
end

local function row(list: Instance, order: number, height: number): Frame
	local frame = Instance.new("Frame")
	frame.LayoutOrder = order
	frame.Size = UDim2.new(1, -10, 0, height)
	frame.BackgroundColor3 = Theme.GLASS_LIFT
	frame.BackgroundTransparency = 0.35
	frame.BorderSizePixel = 0
	Theme.corner(frame)
	Theme.stroke(frame, Theme.EDGE, 1, Theme.EDGE_ALPHA)
	frame.Parent = list
	return frame
end

local function rowButton(parent: Instance, text: string): TextButton
	local button = Theme.button(parent, text, 14)
	button.AnchorPoint = Vector2.new(1, 0.5)
	button.Position = UDim2.new(1, -6, 0.5, 0)
	button.Size = UDim2.fromOffset(64, 44)
	return button
end

local function clear(list: Instance)
	for _, child in list:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
end

-- A panel with a title, a line of text under it, a close button and a scrolling list.
local function frame(name: string, title: string, about: string): (Frame, ScrollingFrame)
	local gui = Theme.screen(name, 21) -- as the Bag
	screen = gui
	local panel = Theme.panel(Reel.safeArea(gui, false), "Panel") -- drawn over the skills, so full width
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Size = UDim2.new(1, 0, 1, -8)
	panel.Active = true
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(560, 430)
	limit.Parent = panel

	local head = Theme.label(panel, title, { size = Theme.TEXT_TITLE, title = true })
	head.Position = UDim2.fromOffset(14, 6)
	head.Size = UDim2.new(1, -60, 0, 30)
	local under = Theme.label(panel, about, { size = 12, color = Theme.MUTED })
	under.Position = UDim2.fromOffset(14, 50) -- below "Sell all" and the seal
	under.Size = UDim2.new(1, -28, 0, 16)
	status = under
	MenuKeys.window(Theme.sealButton(panel), close)
	Theme.ornaments(panel)

	local list = Instance.new("ScrollingFrame")
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.Position = UDim2.fromOffset(14, 70)
	list.Size = UDim2.new(1, -24, 1, -78)
	list.CanvasSize = UDim2.new()
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	list.ScrollingDirection = Enum.ScrollingDirection.Y
	list.ScrollBarThickness = 6
	list.ScrollBarImageColor3 = Theme.GOLD
	list.Parent = panel
	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 6)
	layout.Parent = list
	Theme.rowInset(list)
	return panel, list
end

local function merchant()
	local panel, list = frame("Fishmonger", "Fishmonger", "Keeps Legendary and Mythic fish")
	local all = Theme.button(panel, "Sell all", 14)
	all.AnchorPoint = Vector2.new(1, 0)
	all.Position = UDim2.new(1, -54, 0, 4)
	all.Size = UDim2.fromOffset(180, 44)
	local total = 0
	all.Activated:Connect(function()
		if total > 0 then
			Net.fireServer("Fishing.Sell", 0)
		end
	end)

	render = function()
		clear(list)
		total = 0
		local sorted = {}
		for _, caught in creel() do
			local fish = FishData.BY_ID[caught.id]
			if fish then
				local price = FishData.price(fish, caught.g)
				table.insert(sorted, { u = caught.u, g = caught.g, fish = fish, price = price })
				if FishData.RARITY[fish.rarity].rank < KEEP_RANK then
					total += price
				end
			end
		end
		table.sort(sorted, function(a, b)
			return if a.price ~= b.price then a.price > b.price else a.u < b.u
		end)
		all.Text = `Sell all: {total} gold`
		all.TextTransparency = if total > 0 then 0 else 0.55
		for i = 1, math.min(#sorted, MAX_ROWS) do
			local entry = sorted[i]
			local item = row(list, i, 52)
			line(item, entry.fish.name, 8, 76, 14, rarityColor(entry.fish.rarity))
			line(item, `{FishData.weightText(entry.g)}, {entry.price} gold`, 27, 76, 12)
			rowButton(item, "Sell").Activated:Connect(function()
				Net.fireServer("Fishing.Sell", entry.u)
			end)
		end
		if #sorted == 0 or #sorted > MAX_ROWS then
			local note = if #sorted == 0 then "Your creel is empty." else `And {#sorted - MAX_ROWS} more fish.`
			line(row(list, MAX_ROWS + 1, 30), note, 6, 10, 13)
		end
	end
end

local function needsText(recipe: FishingConfig.Recipe): string
	local parts = {}
	for _, need in recipe.needs do
		table.insert(parts, if need == "Common" then "any fish" else `a fish of {need} or better`)
	end
	return `Needs {table.concat(parts, " and ")}`
end

local function cooking()
	local _, list = frame("Cooking", "Cooking fire", "Never uses Legendary or Mythic fish")
	render = function()
		clear(list)
		for i, recipe in FishingConfig.RECIPES do
			local used = FishingConfig.ingredients(recipe, creel())
			local uses = {}
			if used then
				for _, caught in used do
					table.insert(uses, `{FishData.BY_ID[caught.id].name} {FishData.weightText(caught.g)}`)
				end
			end
			local item = row(list, i, 62)
			line(item, (Items :: any)[recipe.item].name, 4, 76, 15)
			line(item, recipe.note, 24, 76, 12, Theme.MUTED)
			line(item, if used then `Uses {table.concat(uses, ", ")}` else needsText(recipe), 42, 76, 12)
			local cook = rowButton(item, "Cook")
			if used then
				cook.Activated:Connect(function()
					Net.fireServer("Fishing.Cook", recipe.id)
				end)
			else
				Theme.disable(cook)
			end
		end
	end
end

local function open(build: () -> (), at: PVInstance)
	if player:GetAttribute("IntroDone") ~= true then
		return
	end
	Theme.claimPanel(close) -- closes whichever panel was open, this one included
	build()
	if render then
		render()
	end
	walk = RunService.Heartbeat:Connect(function()
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if
			not root
			or not root:IsA("BasePart")
			or not at.Parent
			or (at:GetPivot().Position - root.Position).Magnitude > FishingConfig.SERVER_RANGE
		then
			close()
		end
	end)
end

-- An open panel covers the toasts, so what happened is written on the panel itself.
local function tell(head: string, body: string, color: Color3?)
	if status then
		status.Text = `{head}: {body}`
		status.TextColor3 = Theme.GOLD
	else
		Banners.toast(head, body, color)
	end
end

-- The card for a landed fish: it leaves by itself and never takes input.
function Panels.card(caught: FishingConfig.Caught, isNew: boolean, isBest: boolean)
	local fish = FishData.BY_ID[caught.id]
	if not fish then
		return
	end
	if card then
		card:Destroy()
	end
	local gui = Theme.screen("FishingCard", 6)
	card = gui
	local panel = Theme.panel(gui, "Card")
	-- where the reel was, below the toasts; on a phone between the quest card and the health bar, right of the minimap
	local touch = Reel.isTouch()
	panel.Position = if touch then UDim2.new(0.5, -176, 0, 76) else UDim2.new(0.5, 40, 0.42, 0)
	panel.Size = if touch then UDim2.fromOffset(190, 96) else UDim2.fromOffset(250, 100)
	local function text(body: string, y: number, size: number, color: Color3?)
		local label = Theme.label(panel, body, { size = size, color = color, alignX = Enum.TextXAlignment.Center })
		label.Position = UDim2.fromOffset(8, y)
		label.Size = UDim2.new(1, -16, 0, size + 4)
	end
	text(fish.name, 6, 18)
	text(fish.rarity, 32, 14, rarityColor(fish.rarity))
	text(`{FishData.weightText(caught.g)}, {FishData.price(fish, caught.g)} gold`, 52, 14)
	if isNew or isBest then
		text(if isNew then "New" else "Best yet", 74, 14, Theme.GOLD)
	end
	Sounds.play("Reveal")
	task.delay(CARD_SECONDS, gui.Destroy, gui)
end

function Panels.start(getCreel: () -> { FishingConfig.Caught }, changed: RBXScriptSignal)
	creel = getCreel
	changed:Connect(function()
		if render then
			render()
		end
	end)
	ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt, who: Player)
		local parent = prompt.Parent
		if who ~= player or not parent or not parent:IsA("PVInstance") then
			return
		end
		if player:GetAttribute("Cinematic") then -- no window opens in a camera shot
			return
		end
		if prompt.Name == "SellFish" then
			open(merchant, parent)
		elseif prompt.Name == "CookFish" then
			open(cooking, parent)
		end
	end)
	Net.onClient("Fishing.Sold", function(count: number, gold: number)
		tell("Sold", `{count} fish for {gold} gold`, Theme.GOLD)
		Sounds.play("ShardTake")
	end)
	Net.onClient("Fishing.Cooked", function(itemId: string)
		local item = (Items :: any)[itemId]
		tell("Cooked", if item then item.name else itemId)
		Sounds.play("QuestChime")
	end)
end

return Panels
