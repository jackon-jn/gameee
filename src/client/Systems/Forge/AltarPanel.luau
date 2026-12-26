--!strict
-- Forge altar panel: opens when the player triggers a ForgeAltar prompt and lists the Forge.BOOSTS offerings
-- (cost, blades held, charges). The server checks and spends everything; this only fires Forge.Offer.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local ForgeRules = require(ReplicatedStorage.Shared.Forge)
local Items = require(ReplicatedStorage.Shared.Items)
local Net = require(ReplicatedStorage.Shared.Net)
local MenuKeys = require(script.Parent.Parent.Parent.MenuKeys)
local Theme = require(script.Parent.Parent.Parent.Theme)

local AltarPanel = {}

local CLOSE_DISTANCE = 16 -- studs from the altar; the server accepts 14
local OFFER_GAP = 0.5 -- the server takes 2 offers a second

type Row = { info: TextLabel, button: TextButton }
type Open = {
	altar: BasePart,
	gui: ScreenGui,
	message: TextLabel,
	rows: { [string]: Row },
	conns: { RBXScriptConnection },
}

local current: Open? = nil
local held: { [string]: number }? = nil -- the last Inventory.Sync; nil until one arrives
local lastOffer = 0

local function itemName(id: string): string
	local item = Items[id]
	return if item then item.name else id
end

local function charges(attribute: string): number
	local value = Players.LocalPlayer:GetAttribute(attribute)
	return if type(value) == "number" then value else 0
end

local function refresh()
	local open = current
	if not open then
		return
	end
	for _, boost in ForgeRules.BOOSTS do
		local row = open.rows[boost.id]
		if row then
			local have = if held then tostring(held[boost.cost] or 0) else "?"
			row.info.Text = `{boost.count} × {itemName(boost.cost)}  (you hold {have})\nCharges {charges(
				boost.attribute
			)}/{boost.cap}`
		end
	end
end

function AltarPanel.close()
	local open = current
	if not open then
		return
	end
	current = nil
	for _, conn in open.conns do
		conn:Disconnect()
	end
	open.gui:Destroy()
end

local function offer(boostId: string)
	local now = os.clock()
	if not current or now - lastOffer < OFFER_GAP then
		return
	end
	lastOffer = now
	Net.fireServer("Forge.Offer", boostId)
end

function AltarPanel.open(altar: BasePart)
	Theme.claimPanel(AltarPanel.close) -- closes whichever panel was open, this one included
	local gui = Theme.screen("ForgeAltar", 21) -- as the Bag
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets

	local frame = Theme.panel(gui, "Panel")
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = UDim2.fromScale(0.5, 0.5)
	frame.Size = UDim2.fromScale(0.7, 0.8)
	frame.Active = true
	local limit = Instance.new("UISizeConstraint")
	limit.MinSize = Vector2.new(280, 200)
	limit.MaxSize = Vector2.new(460, 420)
	limit.Parent = frame

	local title = Theme.label(frame, "Altar of Offerings", { size = 22, title = true, color = Theme.PARCHMENT })
	title.Position = UDim2.fromOffset(Theme.PADDING, 0)
	title.Size = UDim2.new(1, -(Theme.PADDING + 56), 0, 44)
	MenuKeys.window(Theme.sealButton(frame), AltarPanel.close)
	Theme.ornaments(frame)

	local message =
		Theme.label(frame, "Offer blades for charges this server.", { size = Theme.TEXT_SMALL, color = Theme.MUTED })
	message.Position = UDim2.fromOffset(Theme.PADDING, 46)
	message.Size = UDim2.new(1, -2 * Theme.PADDING, 0, 22)

	local scroll = Instance.new("ScrollingFrame")
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.Position = UDim2.fromOffset(Theme.PADDING, 72)
	scroll.Size = UDim2.new(1, -2 * Theme.PADDING, 1, -72 - Theme.PADDING)
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.CanvasSize = UDim2.new()
	scroll.ScrollBarThickness = 4
	scroll.ScrollBarImageColor3 = Theme.GOLD
	scroll.Parent = frame
	local list = Instance.new("UIListLayout")
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Padding = UDim.new(0, 6)
	list.Parent = scroll
	Theme.rowInset(scroll)

	local rows: { [string]: Row } = {}
	for index, boost in ForgeRules.BOOSTS do
		local card = Theme.panel(scroll, boost.id)
		card.LayoutOrder = index
		card.Size = UDim2.new(1, -6, 0, 96)
		local name = Theme.label(card, boost.name, { size = 18, title = true, color = Theme.GOLD })
		name.Position = UDim2.fromOffset(8, 4)
		name.Size = UDim2.new(1, -112, 0, 22)
		local text = Theme.label(card, boost.text, { size = 13 })
		text.Position = UDim2.fromOffset(8, 26)
		text.Size = UDim2.new(1, -112, 0, 34)
		text.TextYAlignment = Enum.TextYAlignment.Top
		local info = Theme.label(card, "", { size = 13, color = Theme.MUTED })
		info.Position = UDim2.fromOffset(8, 60)
		info.Size = UDim2.new(1, -112, 0, 32)
		local button = Theme.button(card, "Offer", 18)
		button.AnchorPoint = Vector2.new(1, 0.5)
		button.Position = UDim2.new(1, -8, 0.5, 0)
		button.Size = UDim2.fromOffset(92, 44)
		button.Activated:Connect(function()
			offer(boost.id)
		end)
		rows[boost.id] = { info = info, button = button }
	end

	local open: Open = { altar = altar, gui = gui, message = message, rows = rows, conns = {} }
	current = open
	for _, boost in ForgeRules.BOOSTS do
		table.insert(open.conns, Players.LocalPlayer:GetAttributeChangedSignal(boost.attribute):Connect(refresh))
	end
	table.insert(
		open.conns,
		RunService.Heartbeat:Connect(function()
			local character = Players.LocalPlayer.Character
			local root = character and character:FindFirstChild("HumanoidRootPart")
			if not (root and root:IsA("BasePart")) or (root.Position - altar.Position).Magnitude > CLOSE_DISTANCE then
				AltarPanel.close()
			end
		end)
	)
	refresh()
end

function AltarPanel.start()
	-- a second listener on Inventory.Sync is fine: Net.onClient only connects to the remote
	Net.onClient("Inventory.Sync", function(items: any)
		if type(items) == "table" then
			held = items
			refresh()
		end
	end)
	Net.onClient("Forge.Offered", function(ok: any, text: any)
		local open = current
		if open and type(text) == "string" then
			open.message.Text = text
			open.message.TextColor3 = if ok == true then Theme.GOLD else Theme.LOSS
		end
	end)
	ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt, player: Player)
		local parent = prompt.Parent
		if
			player == Players.LocalPlayer
			and not player:GetAttribute("Cinematic") -- no window opens in a camera shot
			and parent
			and parent:IsA("BasePart")
			and CollectionService:HasTag(parent, "ForgeAltar")
		then
			AltarPanel.open(parent)
		end
	end)
end

return AltarPanel
