--!strict
-- The Bag: the camera comes round to the front of the character, equipment slots appear beside them and a leather
-- panel slides in with everything they carry, in tabs and pages. I, the menu's Bag button, X, B on a gamepad or a
-- click beside the panel closes it; so does walking off or being hurt. One full-screen panel at a time
-- (Theme.claimPanel). Nothing here is a new server request: tools equip as from the hotbar, potions and food go
-- through Hotbar.use. Contract: docs/MVP-SPEC.md "Hotbar and Bag".
local ContentProvider = game:GetService("ContentProvider")
local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Consumables = require(ReplicatedStorage.Shared.Consumables)
local Forge = require(ReplicatedStorage.Shared.Forge)
local InventoryConfig = require(ReplicatedStorage.Shared.InventoryConfig)
local Items = require(ReplicatedStorage.Shared.Items)
local QuickSlots = require(ReplicatedStorage.Shared.QuickSlots)
local Dialogue = require(script.Parent.Dialogue)
local FishData = require(ReplicatedStorage.Shared.FishData)
local Fishing = require(script.Parent.Fishing)
local Hotbar = require(script.Parent.Hotbar)
local Icons = require(script.Parent.Parent.Icons)
local InventoryAnimator = require(script.InventoryAnimator)
local InventoryCameraController = require(script.InventoryCameraController)
local InventoryUIBuilder = require(script.InventoryUIBuilder)
local Sounds = require(script.Parent.Parent.Sounds)
local Theme = require(script.Parent.Parent.Theme)

local HUD_ORDER = 20 -- screens below this are the HUD, hidden while the Bag is open
local KEEP = { Hotbar = true, TouchGui = true, FireballHint = true } -- not ours to hide: docked, hidden, self-managed
local STATS_EVERY = 0.25 -- seconds
local EMPTY_BAG = "Your bag is empty. Herbs, ore and fish wait out in the wilds."
local EMPTY_TAB = "Nothing of this kind yet."

local rarityRank: { [string]: number } = {}
local rarityColor: { [string]: Color3 } = {}
for _, rarity in Forge.RARITIES do
	rarityRank[rarity.id] = rarity.rank
	rarityColor[rarity.id] = rarity.color
end

local player = Players.LocalPlayer

local Bag = {}

local view: InventoryUIBuilder.View
local shutContext: InputContext -- B on a gamepad, only while open
local isOpen = false
local tab, page, sortBy = 1, 1, 1
local entries: { InventoryConfig.Entry } = {} -- on the current page, by cell
local toolOf: { [string]: Tool? } = {}
local shownId: string? = nil -- the entry on the item card
local hidden: { ScreenGui } = {}
local promptsWereOn, touchWasOn = true, true
local watching: RBXScriptConnection? = nil

local function humanoid(): Humanoid?
	local character = player.Character
	local found = character and character:FindFirstChildOfClass("Humanoid")
	return if found and found.Health > 0 then found else nil
end

local function isTouch(): boolean
	return UserInputService.PreferredInput == Enum.PreferredInput.Touch
end

local function isGamepad(): boolean
	return UserInputService.PreferredInput == Enum.PreferredInput.Gamepad
end

local function hideHud()
	for _, gui in player:WaitForChild("PlayerGui"):GetChildren() do
		if
			gui:IsA("ScreenGui")
			and gui.Enabled
			and not KEEP[gui.Name]
			and (gui.DisplayOrder < HUD_ORDER or gui.Name == "Banners")
		then
			gui.Enabled = false
			table.insert(hidden, gui)
		end
	end
	promptsWereOn, touchWasOn = ProximityPromptService.Enabled, GuiService.TouchControlsEnabled
	ProximityPromptService.Enabled = false
	GuiService.TouchControlsEnabled = false
end

local function showHud()
	for _, gui in hidden do
		gui.Enabled = true
	end
	table.clear(hidden)
	ProximityPromptService.Enabled = promptsWereOn
	GuiService.TouchControlsEnabled = touchWasOn
end

-- Everything carried: tools first (one entry per name), then the server's item counts.
local function carried(): { InventoryConfig.Entry }
	local all: { InventoryConfig.Entry } = {}
	local byId: { [string]: InventoryConfig.Entry } = {}
	table.clear(toolOf)
	for _, tool in Hotbar.tools() do
		local id = `tool:{tool.Name}`
		local known = byId[id]
		if known then
			known.count += 1
		else
			local entry = { id = id, name = tool.Name, kind = "Weapon", rarity = "Common", count = 1 }
			byId[id], toolOf[id] = entry, tool
			table.insert(all, entry)
		end
		if tool.Parent == player.Character then
			toolOf[id] = tool
		end
	end
	for id, count in Hotbar.counts() do
		local item = (Items :: any)[id]
		if item and count > 0 then
			table.insert(all, { id = id, name = item.name, kind = item.kind, rarity = item.rarity, count = count })
		end
	end
	-- the creel: one entry a species; the merchant and the fires list every fish with its weight
	for _, caught in Fishing.creel() do
		local id = `fish:{caught.id}`
		local known = byId[id]
		if known then
			known.count += 1
		else
			local fish = FishData.BY_ID[caught.id]
			local entry = { id = id, name = fish.name, kind = "Fish", rarity = fish.rarity, count = 1 }
			byId[id] = entry
			table.insert(all, entry)
		end
	end
	return all
end

-- The fishing dishes borrow the closest icon on the sheet.
local DISH_ICONS: { [string]: string } = { FisherBroth = "HerbStew", AnglerFeast = "GrilledFish" }

local function setIcon(image: ImageLabel, entry: InventoryConfig.Entry)
	local tool = toolOf[entry.id]
	if tool and tool.TextureId ~= "" then
		image.Image = tool.TextureId
		image.ImageRectSize, image.ImageRectOffset = Vector2.zero, Vector2.zero
		image.ImageColor3 = Color3.new(1, 1, 1)
	else
		Icons.setBag(
			image,
			if tool then tool.Name elseif entry.kind == "Fish" then "GrilledFish" else DISH_ICONS[entry.id] or entry.id
		)
		image.ImageColor3 = Theme.WOOD_DARK
	end
end

local function held(): Tool?
	local character = player.Character
	return character and character:FindFirstChildOfClass("Tool")
end

-- Damage a hit, first to last ("12-27"), or nil for a tool that is no weapon. Shared.Weapons (PR #67) replaces
-- Shared.SwordCombo and the shared place already runs it: read whichever is there.
-- ponytail: two sources; drop the SwordCombo half when #67 is on main.
local function damageText(tool: Tool): string?
	local shared = ReplicatedStorage.Shared
	local weapons, combo = shared:FindFirstChild("Weapons"), shared:FindFirstChild("SwordCombo")
	local damage: { number }? = nil
	if weapons then
		local data = (require :: any)(weapons).DATA[tool:GetAttribute("Weapon") or tool.Name]
		damage = data and data.damage
	elseif combo and tool.Name == "Sword" then
		damage = (require :: any)(combo).DAMAGE
	end
	return if damage then `{damage[1]}-{damage[#damage]}` else nil
end

local function paintStats()
	local hum = humanoid()
	local tool = held()
	view.stats.Health.Text = if hum then `{math.ceil(hum.Health)}/{math.round(hum.MaxHealth)}` else "0"
	view.stats.Attack.Text = (tool and damageText(tool)) or "-"
	view.stats.Defense.Text = "0" -- nothing lowers damage until armour exists
	view.stats.Stamina.Text = tostring(math.round((player:GetAttribute("Stamina") :: number?) or 0))
	view.stats.Speed.Text = tostring(if hum then math.round(hum.WalkSpeed) else 0)
end

local function effectText(id: string): string?
	local effect = Consumables.EFFECTS[id]
	if not effect then
		return nil
	end
	local parts = {}
	if effect.heal then
		table.insert(
			parts,
			`Restores {effect.heal} health` .. if effect.healOver then ` over {effect.healOver} s` else ""
		)
	end
	if effect.speed then
		table.insert(parts, `{math.round((effect.speed - 1) * 100)}% faster for {effect.seconds} s`)
	end
	if effect.luck then
		table.insert(parts, `Rare fish bite more often for {(effect.seconds or 0) // 60} minutes`)
	end
	return table.concat(parts, "\n")
end

local function hint(entry: InventoryConfig.Entry): string
	local tool = toolOf[entry.id]
	local verb = if tool
		then (if tool.Parent == player.Character then "put away" else "equip")
		elseif entry.kind == "Potion" then "drink"
		elseif entry.kind == "Food" then "eat"
		else nil
	if not verb then
		return ""
	end
	return if isTouch()
		then `Tap again to {verb}, or tap a slot to keep it there`
		elseif isGamepad() then `Press A to {verb}`
		else `Click to {verb}, or 1-6 to keep it in that slot`
end

local function hideCard()
	shownId = nil
	Hotbar.pick(nil)
	view.card.Visible = false
end

local function showCard(entry: InventoryConfig.Entry, beside: GuiObject)
	shownId = entry.id
	local tool = toolOf[entry.id]
	local quick = if tool then QuickSlots.TOOL .. tool.Name else entry.id
	Hotbar.pick(if QuickSlots.valid(1, quick) then quick else nil)
	view.cardName.Text = entry.name
	local kind = InventoryConfig.KIND_NAME[entry.kind] or entry.kind
	local item = (Items :: any)[entry.id]
	view.cardKind.Text = if item then `{entry.rarity} {string.lower(kind)}` else kind
	-- Rarity colours are made for dark ground; darkened, they read on paper.
	view.cardKind.TextColor3 = if item
		then rarityColor[entry.rarity]:Lerp(Color3.new(), 0.5)
		else Theme.ink(Theme.MUTED)
	local lines = {}
	if item then
		table.insert(lines, item.desc)
		table.insert(lines, effectText(entry.id))
		if item.sell > 0 then
			table.insert(lines, `Sells for {item.sell} gold`)
		end
	else
		local damage = tool and damageText(tool)
		if damage then
			table.insert(lines, `{damage} damage a hit`)
		end
	end
	if entry.kind == "Fish" then
		local worth = 0
		for _, caught in Fishing.creel() do
			if `fish:{caught.id}` == entry.id then
				worth += FishData.price(FishData.BY_ID[caught.id], caught.g)
			end
		end
		table.insert(lines, `The fish merchant pays {worth} gold`)
	end
	view.cardText.Text = table.concat(lines, "\n")
	view.cardText.Visible = #lines > 0
	view.cardHint.Text = hint(entry)
	view.cardHint.Visible = view.cardHint.Text ~= ""
	InventoryUIBuilder.showCard(view, beside)
end

local function act(entry: InventoryConfig.Entry)
	local hum = humanoid()
	local tool = toolOf[entry.id]
	if tool and hum then
		if tool.Parent == player.Character then
			hum:UnequipTools()
		else
			hum:EquipTool(tool)
		end
		Sounds.play("UiClick")
	elseif not tool and Consumables.EFFECTS[entry.id] and not Hotbar.use(entry.id) then
		view.cardHint.Text = "Not right now"
	end
end

local function fill()
	if not isOpen then
		return
	end
	local all = carried()
	local current = InventoryConfig.TABS[tab]
	local list = InventoryConfig.list(all, current, InventoryConfig.SORTS[sortBy], rarityRank)
	local pages = InventoryConfig.pages(#list, view.perPage)
	page = math.clamp(page, 1, pages)
	table.clear(entries)
	local stillShown = false
	for i, cell in view.cells do
		local entry = if i <= view.perPage then list[(page - 1) * view.perPage + i] else nil
		cell.button.Selectable = entry ~= nil
		cell.button.BackgroundTransparency = if entry then 0 else 0.75
		cell.icon.Visible = entry ~= nil
		cell.count.Visible = false
		if entry then
			entries[i] = entry
			setIcon(cell.icon, entry)
			local tool = toolOf[entry.id]
			local named = tool ~= nil and tool.TextureId == "" and not Icons.BAG[tool.Name] -- these share one icon
			cell.count.Text = if named then entry.name else `x{entry.count}`
			cell.count.Visible = named or entry.count > 1
			local inHand = tool ~= nil and tool.Parent == player.Character
			local plain = (rarityRank[entry.rarity] or 1) <= 1
			cell.stroke.Color = if inHand
				then Theme.GOLD
				elseif plain then Theme.WOOD_DARK
				else rarityColor[entry.rarity]
			cell.stroke.Thickness = if inHand then 3 else 2
			if entry.id == shownId then
				stillShown = true
				showCard(entry, cell.button)
			end
		else
			cell.stroke.Color, cell.stroke.Thickness = Theme.WOOD_DARK, 1
		end
	end
	if not stillShown then
		hideCard()
	end
	for i, button in view.tabs do
		button.BackgroundColor3 = if i == tab then Theme.PAPER else Theme.WOOD
		button.TextColor3 = if i == tab then Theme.INK_TEXT else Theme.PARCHMENT
		button.TextStrokeTransparency = if i == tab then 1 else 0.7
	end
	view.empty.Visible = #list == 0
	view.empty.Text = if #all == 0 then EMPTY_BAG else EMPTY_TAB
	view.page.Text = `{page}/{pages}`
	view.previous.Visible, view.next.Visible = pages > 1, pages > 1
	view.sort.Text = `Sort: {InventoryConfig.SORTS[sortBy]}`
	view.gold.Text = tostring(player:GetAttribute("Gold") or 0)

	local tool = held()
	local hand = view.slots.MainHand
	hand.icon.ImageTransparency = if tool then 0 else 0.65
	if tool and tool.TextureId ~= "" then
		hand.icon.Image = tool.TextureId
		hand.icon.ImageRectSize, hand.icon.ImageRectOffset = Vector2.zero, Vector2.zero
	else
		Icons.setBag(hand.icon, if tool then tool.Name else "Blade")
	end
	hand.label.Text = if tool then tool.Name else "Main hand"
	paintStats()
end

local function turnTo(newTab: number, newPage: number)
	tab, page = newTab, newPage
	hideCard()
	fill()
	local scales: { UIScale } = {}
	for i, cell in view.cells do
		if entries[i] then
			table.insert(scales, cell.scale)
		end
	end
	InventoryAnimator.pop(scales)
end

local function focusFirst()
	if isOpen and isGamepad() then
		GuiService.SelectedObject = if entries[1] then view.cells[1].button else view.close
	end
end

local posed = false -- the camera and the character are in the Bag's pose
local openedAt = 0 -- os.clock() of the last opening

local setOpen: (open: boolean, instant: boolean?) -> ()

-- While open: walking off or losing health closes the Bag, dying cuts it. Keys still held from before opening do not
-- count until they are let go.
local function watch(hum: Humanoid): RBXScriptConnection
	local health, wasStill = hum.Health, false
	return RunService.Heartbeat:Connect(function()
		local moving = hum.MoveDirection.Magnitude > 0.05
		if hum.Health <= 0 or not hum:IsDescendantOf(workspace) then
			setOpen(false, true)
		elseif hum.Health < health or (moving and wasStill) then
			setOpen(false)
		end
		health = hum.Health
		wasStill = wasStill or not moving
	end)
end

function setOpen(open: boolean, instant: boolean?)
	if open == isOpen then
		return
	end
	local hum = humanoid()
	if open then
		-- Photo mode is the one thing that turns prompts off: it owns the whole screen until it is left.
		if not hum or player:GetAttribute("IntroDone") ~= true or not ProximityPromptService.Enabled then
			return
		end
		if Dialogue.isOpen() then -- its close shows the hotbar and vitals, which the island's build bar may have hidden
			Dialogue.close()
		end
		-- Claim first: claimPanel runs the last closer, which may be this panel's own from its previous open. The next
		-- panel may want the camera, so its claim closes this one at once.
		Theme.claimPanel(function()
			setOpen(false, true)
		end)
	end
	isOpen = open
	shutContext.Enabled = open
	player:SetAttribute("BagOpen", open) -- for anything that should follow it, such as a pose
	if watching then
		watching:Disconnect()
		watching = nil
	end
	if not open then
		hideCard()
		local selected = GuiService.SelectedObject
		if selected and selected:IsDescendantOf(view.gui) then
			GuiService.SelectedObject = nil
		end
		view.outside.Visible = false -- the mouse and the world are free at once, not after the slide
		InventoryCameraController.close(instant == true)
		InventoryAnimator.close(view.parts, instant == true, function()
			view.gui.Enabled = false
		end)
		Hotbar.dock(nil)
		showHud()
		return
	end

	local fresh = not view.gui.Enabled -- not caught halfway through closing
	view.gui.Enabled = true
	view.outside.Visible = true
	InventoryUIBuilder.layout(view)
	if fresh then
		InventoryAnimator.settle(view.parts, false)
	end
	page = 1
	fill()
	posed = InventoryCameraController.open(view.fraction)
	view.parts.slots.Visible = view.parts.slots.Visible and posed -- they belong around the character
	openedAt = os.clock()
	hideHud()
	Hotbar.dock(view.dock)
	InventoryAnimator.open(view.parts)
	local mine = watch(hum :: Humanoid)
	watching = mine
	Sounds.play("Whoosh", nil, 0.4)
	focusFirst()
	task.spawn(function()
		while watching == mine do -- not `isOpen`: a quick close and reopen would leave two of these running
			paintStats()
			task.wait(STATS_EVERY)
		end
	end)
end

local function wire()
	for i, cell in view.cells do
		cell.button.MouseEnter:Connect(function()
			local entry = entries[i]
			if entry and not isTouch() then -- on touch the first tap shows the card, the second acts
				showCard(entry, cell.button)
			end
		end)
		cell.button.MouseLeave:Connect(function()
			local entry = entries[i]
			if entry and entry.id == shownId and not isTouch() then
				hideCard()
			end
		end)
		cell.button.SelectionGained:Connect(function()
			local entry = entries[i]
			if entry then
				showCard(entry, cell.button)
			end
		end)
		cell.button.Activated:Connect(function()
			local entry = entries[i]
			if not entry then
				hideCard()
			elseif entry.id == shownId then
				act(entry)
			else
				showCard(entry, cell.button)
			end
		end)
	end
	for i, button in view.tabs do
		button.Activated:Connect(function()
			turnTo(i, 1)
		end)
	end
	view.previous.Activated:Connect(function()
		turnTo(tab, page - 1)
	end)
	view.next.Activated:Connect(function()
		turnTo(tab, page + 1)
	end)
	view.sort.Activated:Connect(function()
		sortBy = sortBy % #InventoryConfig.SORTS + 1
		turnTo(tab, 1)
	end)
	view.close.Activated:Connect(function()
		setOpen(false)
	end)
	view.outside.Activated:Connect(function()
		setOpen(false)
	end)
	view.slots.MainHand.frame.Activated:Connect(function()
		local hum = humanoid()
		if hum and held() then
			hum:UnequipTools()
			Sounds.play("UiClick")
		end
	end)
	InventoryCameraController.interrupted:Connect(function()
		setOpen(false, true)
	end)
	view.gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		if isOpen then
			InventoryUIBuilder.layout(view)
			view.parts.slots.Visible = view.parts.slots.Visible and posed
			-- A gui that was off reports the size it last had (800x600 at first), then the real one a frame after it is
			-- turned on: play the opening again from there instead of jumping to its end.
			local opening = os.clock() - openedAt < 0.2
			InventoryAnimator.settle(view.parts, not opening)
			if opening then
				InventoryAnimator.open(view.parts)
			end
			InventoryCameraController.frame(view.fraction)
			Hotbar.dock(view.dock)
			hideCard()
			fill()
		end
	end)
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(function()
		if GuiService.SelectedObject == nil then
			focusFirst()
		end
	end)
end

function Bag.toggle()
	setOpen(not isOpen)
end

-- Turns the gui on once, with everything parked off screen: a gui that was never on reports 800x600 and its images
-- are only made ready when first drawn, so the first opening would flash and show empty icons (seen in Studio).
local function warmUp()
	while player:GetAttribute("IntroDone") ~= true do -- the title turns every screen it hid back on, this one included
		player:GetAttributeChangedSignal("IntroDone"):Wait()
	end
	if isOpen then
		return
	end
	InventoryUIBuilder.layout(view)
	InventoryAnimator.settle(view.parts, false)
	local icon = Icons.image(view.gui, "", Color3.new(1, 1, 1))
	Icons.setBag(icon, "Blade")
	icon.Size = UDim2.fromOffset(1, 1)
	icon.ImageTransparency = 0.99 -- fully transparent images are not drawn, so not loaded
	view.gui.Enabled = true
	ContentProvider:PreloadAsync({ icon })
	local deadline = os.clock() + 10
	repeat
		task.wait(0.5)
	until icon.IsLoaded or os.clock() > deadline
	icon:Destroy()
	if not isOpen then
		view.gui.Enabled = false
	end
end

function Bag.start()
	view = InventoryUIBuilder.build()
	player:SetAttribute("BagOpen", false)

	-- ContextActionService, not an InputContext: the default camera binds I (zoom in) through it, and those bindings
	-- take a key before any InputContext sees it, whatever its Priority (seen in Studio, 2026-12-22).
	ContextActionService:BindActionAtPriority("ToggleBag", function(_name, state)
		if state == Enum.UserInputState.Begin and UserInputService:GetFocusedTextBox() == nil then
			Bag.toggle()
		end
		return Enum.ContextActionResult.Sink
	end, false, Enum.ContextActionPriority.High.Value, Enum.KeyCode.I)

	shutContext = Instance.new("InputContext")
	shutContext.Name = "BagShut"
	shutContext.Priority = 2000
	shutContext.Sink = true
	shutContext.Enabled = false
	local shut = Instance.new("InputAction")
	shut.Name = "ShutBag"
	shut.Type = Enum.InputActionType.Bool
	shut.Parent = shutContext
	local shutBinding = Instance.new("InputBinding")
	shutBinding.KeyCode = Enum.KeyCode.ButtonB
	shutBinding.Parent = shut
	shutContext.Parent = ReplicatedStorage
	shut.Pressed:Connect(function()
		setOpen(false)
	end)

	wire()
	task.spawn(warmUp)
	Hotbar.changed:Connect(fill)
	Fishing.changed:Connect(fill)
	player:GetAttributeChangedSignal("Gold"):Connect(fill)
end

return Bag
