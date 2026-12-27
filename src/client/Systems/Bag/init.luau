--!strict
-- The Bag: the camera comes round to the front of the character, equipment slots appear beside them and a glass
-- panel slides in with everything they carry, in tabs. Pointing at a thing shows its card and what it would do to the
-- stats, a click pins the card with its buttons, a double-click equips it (potions and food take a hold on the card's
-- button instead) and a drag puts it in a hotbar slot. I, the menu's Bag button, X, B on a gamepad or a click beside
-- the panel closes it; so does walking off or being hurt. One full-screen panel at a time (Theme.claimPanel). The only server requests made here are Inventory.Drop, the Wear of LimbGear and BodyGear (both
-- in LimbSlots), LimbGear.Repair, Herbs.Examine and Crafting.Make: tools equip as from the hotbar, potions, food and
-- slots go through Hotbar.
-- Contract: docs/MVP-SPEC.md "Hotbar and Bag".
local CollectionService = game:GetService("CollectionService")
local ContentProvider = game:GetService("ContentProvider")
local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Consumables = require(ReplicatedStorage.Shared.Consumables)
local Crafting = require(ReplicatedStorage.Shared.Crafting)
local GatheringConfig = require(ReplicatedStorage.Shared.GatheringConfig)
local HerbData = require(ReplicatedStorage.Shared.HerbData)
local InventoryConfig = require(ReplicatedStorage.Shared.InventoryConfig)
local Items = require(ReplicatedStorage.Shared.Items)
local Mana = require(ReplicatedStorage.Shared.Mana)
local Net = require(ReplicatedStorage.Shared.Net)
local QuickSlots = require(ReplicatedStorage.Shared.QuickSlots)
local Weapons = require(ReplicatedStorage.Shared.Weapons)
local WeaponStyles = require(ReplicatedStorage.Shared.WeaponStyles)
local Dialogue = require(script.Parent.Dialogue)
local FishData = require(ReplicatedStorage.Shared.FishData)
local Forge = require(ReplicatedStorage.Shared.Forge)
local Limbs = require(ReplicatedStorage.Shared.Limbs)
local Fishing = require(script.Parent.Fishing)
local Hotbar = require(script.Parent.Hotbar)
local Icons = require(script.Parent.Parent.Icons)
local InventoryAnimator = require(script.InventoryAnimator)
local InventoryCameraController = require(script.InventoryCameraController)
local InventoryDrag = require(script.InventoryDrag)
local InventoryUIBuilder = require(script.InventoryUIBuilder)
local LimbSlots = require(script.LimbSlots)
local MenuKeys = require(script.Parent.Parent.MenuKeys)
local Sounds = require(script.Parent.Parent.Sounds)
local Theme = require(script.Parent.Parent.Theme)

local HUD_ORDER = 20 -- screens below this are the HUD, hidden while the Bag is open
-- Not ours to hide: docked, hidden, self-managed, and the Bag's own dark edges.
local KEEP = { Hotbar = true, TouchGui = true, FireballHint = true, BagShade = true }
local STATS_EVERY = 0.25 -- seconds
local DOUBLE = 0.35 -- seconds between the two clicks of a double-click
local SAVE_SETTLES = 1 -- seconds for the items of a late save to arrive after it
local EMPTY_BAG = "Your bag is empty. Herbs, ore and fish wait out in the wilds."
local EMPTY_TAB = "Nothing of this kind yet."

local rarityRank: { [string]: number } = {}
local rarityColor: { [string]: Color3 } = {}
local rarityGlow: { [string]: ColorSequence } = {} -- a cell's face, from its upper edge down
local WHITE = Color3.new(1, 1, 1)
for _, rarity in FishData.RARITIES do -- the forge's five and the fish's Mythic
	rarityRank[rarity.id] = rarity.rank
	rarityColor[rarity.id] = rarity.color
	rarityGlow[rarity.id] = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Theme.GLASS_LIFT),
		ColorSequenceKeypoint.new(0.35, Theme.GLASS_LIFT),
		ColorSequenceKeypoint.new(1, Theme.GLASS_LIFT:Lerp(rarity.color, 0.45)),
	})
end

local player = Players.LocalPlayer

local Bag = {}

local view: InventoryUIBuilder.View
local shutContext: InputContext -- B on a gamepad, only while open
local isOpen = false
local tab, sortBy = 1, 1
local entries: { InventoryConfig.Entry } = {} -- in the current tab, by cell
local toolOf: { [string]: Tool? } = {}
local shown: InventoryConfig.Entry? = nil -- the entry on the item card
local shownBeside: GuiObject? = nil
local pinned = false -- a click keeps the card, with its buttons, until it is clicked away
local dropAsked, dropSure = false, false -- the Drop button was pressed once; it was pressed again
local seen: { [string]: boolean } = {} -- every id carried this session
local newIds: { [string]: boolean } = {} -- first carried since the game began, and not looked at yet
local noticing = false -- true once what the save held has been seen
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
			and (gui.DisplayOrder < HUD_ORDER or gui.Name == "Banners") -- those are drawn above the HUD, but would cover the Bag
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

-- A drawn weapon's rarity from its style's tier (1..10, two tiers a rarity); nil for any other tool.
local function styleRarity(tool: Tool?): string?
	local id = tool and (tool:GetAttribute("Weapon") or tool:GetAttribute("Style"))
	local style = if type(id) == "string" then WeaponStyles.DATA[id] else nil
	return if style then Forge.RARITIES[math.ceil(style.tier / 2)].id else nil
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
			local entry = {
				id = id,
				name = tool.Name,
				kind = "Weapon",
				rarity = styleRarity(tool) or "Common",
				count = 1,
				value = 0,
			}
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
			table.insert(all, {
				id = id,
				name = item.name,
				kind = item.kind,
				rarity = item.rarity,
				count = count,
				value = item.sell * count,
			})
		end
	end
	-- the creel: one entry a species; the merchant and the fires list every fish with its weight
	for _, caught in Fishing.creel() do
		local id = `fish:{caught.id}`
		local fish = FishData.BY_ID[caught.id]
		local worth = FishData.price(fish, caught.g)
		local known = byId[id]
		if known then
			known.count += 1
			known.value += worth
		else
			local entry = { id = id, name = fish.name, kind = "Fish", rarity = fish.rarity, count = 1, value = worth }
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
		if not LimbSlots.setIcon(image, entry.id) then
			local name = if tool
				then tool.Name
				elseif entry.kind == "Fish" then "GrilledFish"
				else DISH_ICONS[entry.id] or entry.id
			Icons.setBag(image, name)
			-- things that share a picture differ by colour, a poison herb from its twin among them
			image.ImageColor3 = Icons.TINT[name] or Theme.TAN_LIGHT
		else
			image.ImageColor3 = Theme.TAN_LIGHT
		end
	end
end

local function held(): Tool?
	local character = player.Character
	return character and character:FindFirstChildOfClass("Tool")
end

-- The damage of each hit of a combo, or nil for a tool that is no weapon.
local function damageOf(tool: Tool): { number }?
	local data = Weapons.DATA[(tool:GetAttribute("Weapon") or tool.Name) :: string]
	return data and data.damage
end

-- "12-27", first hit to last.
local function damageText(tool: Tool?): string?
	local damage = tool and damageOf(tool)
	return if damage then `{damage[1]}-{damage[#damage]}` else nil
end

local function average(damage: { number }?): number
	if not damage then
		return 0
	end
	local sum = 0
	for _, hit in damage do
		sum += hit
	end
	return sum / #damage
end

-- How much more a hit of `tool` does than one with what is in hand, or nil when there is nothing to compare.
local function attackGain(tool: Tool?): number?
	local damage = tool and damageOf(tool)
	local inHand = held()
	if not damage or tool == inHand then
		return nil
	end
	return math.round(average(damage) - average(inHand and damageOf(inHand)))
end

-- What using or equipping the entry on the card would do to the stats.
local function changes(hum: Humanoid?): { [string]: InventoryConfig.Change }
	if not shown or not hum then
		return {}
	end
	local tool = toolOf[shown.id]
	local gain = attackGain(tool)
	if gain then
		if gain == 0 then
			return {}
		end
		local delta = `{if gain > 0 then "+" else ""}{gain}`
		return { Attack = { delta = delta, after = damageText(tool) :: string, gain = gain > 0 } }
	end
	local health = LimbSlots.health(shown)
	if health ~= 0 then
		local delta = `{if health > 0 then "+" else ""}{math.round(health)}`
		return { Health = { delta = delta, after = tostring(math.round(hum.MaxHealth + health)), gain = health > 0 } }
	end
	local before, after = LimbSlots.defense(shown)
	local by = math.round(after) - math.round(before)
	if by ~= 0 then
		local delta = `{if by > 0 then "+" else ""}{by}%`
		return { Defense = { delta = delta, after = `{math.round(after)}%`, gain = by > 0 } }
	end
	local effect = Consumables.EFFECTS[shown.id]
	return if effect
		then InventoryConfig.preview(effect, {
			health = hum.Health,
			maxHealth = hum.MaxHealth,
			speed = hum.WalkSpeed,
			buff = (hum:GetAttribute("SpeedBuff") :: number?) or 1,
		})
		else {}
end

local function coloured(change: InventoryConfig.Change, text: string): string
	return `<font color="#{(if change.gain then Theme.GAIN else Theme.LOSS):ToHex()}">{text}</font>`
end

local function paintStats()
	local hum = humanoid()
	view.stats.Health.Text = if hum then `{math.ceil(hum.Health)}/{math.round(hum.MaxHealth)}` else "0"
	view.stats.Attack.Text = damageText(held()) or "-"
	view.stats.Defense.Text = `{math.round((LimbSlots.defense()))}%` -- of the harm to limbs, over all four
	view.stats.Mana.Text = tostring(math.floor(Mana.of(player)))
	view.stats.Stamina.Text = tostring(math.round((player:GetAttribute("Stamina") :: number?) or 0))
	view.stats.Speed.Text = tostring(if hum then math.round(hum.WalkSpeed) else 0)
	for stat, change in changes(hum) do
		local label = view.stats[stat]
		label.Text = if view.short -- no room for both there
			then coloured(change, `{if change.gain then "▲" else "▼"} {change.after}`)
			else `{label.Text} {coloured(change, change.delta)}`
	end
end

local function effectText(id: string): string?
	local effect = Consumables.EFFECTS[id]
	if not effect then
		return nil
	end
	if effect.taste then
		return "Nobody knows until someone tries"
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

-- What the card's first button does; nil for a thing that is only carried.
local function verb(entry: InventoryConfig.Entry): string?
	local tool = toolOf[entry.id]
	if tool then
		return if tool.Parent == player.Character then "Put away" else "Equip"
	end
	local slot = LimbSlots.slotOf(entry.id)
	if slot then
		return if LimbSlots.worn(slot) then "Take off" else nil
	elseif entry.kind == "Armour" or entry.kind == "Gear" then
		return "Put on"
	end
	local recipe = Crafting.startingFrom(entry.id)
	if recipe then
		return Crafting.RECIPES[recipe].verb
	end
	return if entry.kind == "Potion" then "Drink" elseif entry.kind == "Food" then "Eat" else nil
end

local function swallows(entry: InventoryConfig.Entry): boolean
	return entry.kind == "Potion" or entry.kind == "Food"
end

-- What only the card's button uses up, never a double-click.
local function byButton(entry: InventoryConfig.Entry): boolean
	return swallows(entry) or Crafting.startingFrom(entry.id) ~= nil
end

-- The value a hotbar slot keeps for this entry, or nil when it cannot go there.
local function quickOf(entry: InventoryConfig.Entry): string?
	local tool = toolOf[entry.id]
	local quick = if tool then QuickSlots.TOOL .. tool.Name else entry.id
	return if QuickSlots.valid(1, quick) then quick else nil
end

local function hint(entry: InventoryConfig.Entry): string
	local droppable = (Items :: any)[entry.id] ~= nil
	if LimbSlots.slotOf(entry.id) then
		if pinned or not verb(entry) then
			return if LimbSlots.price(entry) then "Repairs are done in the hub" else ""
		end
		return if isGamepad() then "Press A for options" else "Click for options"
	elseif pinned then
		if entry.kind == "Armour" and not isGamepad() then
			return if isTouch() then "Hold and drag it to choose the side" else "Drag it to choose the side"
		end
		local keep = if not quickOf(entry) or isGamepad()
			then ""
			elseif HerbData.speciesOf(entry.id) then if isTouch()
				then "Hold and drag it to a slot"
				else "Drag it to a slot"
			elseif isTouch() then "Tap a slot, or hold and drag"
			else "1-6 or drag: keep it in that slot"
		if not swallows(entry) or isGamepad() then
			return keep
		end
		local hold = `Hold the button to {string.lower(verb(entry) :: string)}`
		return if keep == "" then hold else `{hold}\n{keep}`
	elseif not verb(entry) and not droppable then
		return ""
	elseif isGamepad() then
		return "Press A for options"
	end
	local does = verb(entry)
	return "Click for options" .. if does and not byButton(entry) then `, twice to {string.lower(does)}` else ""
end

local focusFirst: () -> ()

-- Drinking and eating take a short hold on the card's button, so a stray click never wastes one.
local HOLD = TweenInfo.new(0.6, Enum.EasingStyle.Linear)
local holding: Tween? = nil

local function stopHold()
	if holding then
		holding:Cancel()
		holding = nil
	end
	view.cardUseFill.Size = UDim2.fromScale(0, 1)
end

local function hideCard()
	stopHold()
	shown, shownBeside, pinned = nil, nil, false
	dropAsked, dropSure = false, false
	Hotbar.pick(nil)
	view.card.Visible = false
	local selected = GuiService.SelectedObject
	if selected and selected:IsDescendantOf(view.card) then
		GuiService.SelectedObject = nil
		focusFirst()
	end
end

local function showCard(entry: InventoryConfig.Entry, beside: GuiObject)
	shown, shownBeside = entry, beside
	newIds[entry.id] = nil
	local badge = beside:FindFirstChild("New")
	if badge and badge:IsA("GuiObject") then
		badge.Visible = false
	end
	local tool = toolOf[entry.id]
	local quick, does = quickOf(entry), verb(entry)
	local raw = HerbData.speciesOf(entry.id) ~= nil
	Hotbar.pick(if raw then nil else quick) -- a tap on a slot must light the lantern, not take the herb
	view.cardName.Text = entry.name
	local kind = InventoryConfig.KIND_NAME[entry.kind] or entry.kind
	local item = (Items :: any)[LimbSlots.itemId(entry.id)]
	local use = tool and GatheringConfig.USE[tool.Name]
	local worn, price = LimbSlots.slotOf(entry.id) ~= nil, LimbSlots.price(entry)
	local rated = item ~= nil or styleRarity(tool) ~= nil
	view.cardKind.Text = if rated then `{entry.rarity} {string.lower(kind)}` elseif use then "Tool" else kind
	view.cardKind.TextColor3 = if rated then rarityColor[entry.rarity] else Theme.MUTED
	local lines = {}
	if item then
		table.insert(lines, item.desc)
		table.insert(lines, effectText(entry.id))
		table.move(Crafting.lines(entry.id), 1, #Crafting.ORDER, #lines + 1, lines)
		if item.sell > 0 then
			table.insert(lines, `Sells for {item.sell} gold`)
		end
	else
		local damage = damageText(tool)
		if damage then
			table.insert(lines, `{damage} damage a hit`)
		end
		table.insert(lines, use)
	end
	if entry.kind == "Fish" then
		table.insert(lines, `The fish merchant pays {entry.value} gold`)
	end
	table.move(LimbSlots.lines(entry), 1, 2, #lines + 1, lines)
	view.cardText.Text = table.concat(lines, "\n")
	view.cardText.Visible = #lines > 0
	local compared = {}
	if not swallows(entry) then -- potions and food say it in their own lines
		for stat, change in changes(humanoid()) do
			table.insert(compared, coloured(change, `{if change.gain then "▲" else "▼"} {change.delta} {stat}`))
		end
	end
	view.cardCompare.Visible = #compared > 0
	view.cardCompare.Text = table.concat(compared, "\n")
	view.cardHint.Text = hint(entry)
	view.cardHint.Visible = view.cardHint.Text ~= ""
	view.cardUse.Visible, view.cardSlot.Visible, view.cardDrop.Visible =
		does ~= nil, quick ~= nil or price ~= nil, item ~= nil and not worn
	view.cardActions.Visible = pinned and (does ~= nil or quick ~= nil or item ~= nil)
	view.cardUse.Text = does or ""
	view.cardSlot.Text = if price
		then `Repair {price}g`
		elseif raw then "Examine" -- dragging still puts a raw herb in a slot
		elseif quick and Hotbar.slotOf(quick) then "Unpin"
		else "Quick slot"
	local locked = Hotbar.locked(entry.id)
	view.cardDrop.Text = if locked then "Locked" elseif dropAsked and not dropSure then "Sure?" else "Drop"
	view.cardDrop.TextTransparency = if locked then 0.55 else 0
	view.cardLock.Visible = pinned and item ~= nil and not worn
	view.cardLock.Text = if locked then "Unlock" else "Lock"
	if isTouch() then
		view.cardActions.Size = UDim2.new(1, 0, 0, 44)
		view.cardLock.Size = UDim2.new(1, 0, 0, 44)
	end
	view.card.Visible = true
	InventoryUIBuilder.placeCard(view, beside)
	paintStats()
end

local askedUntil = 0 -- a Crafting.Make is unanswered until then; an impatient second tap must not pay twice

local function craft(recipe: string)
	if os.clock() < askedUntil then
		return
	end
	local short = Crafting.missing(recipe, function(item)
		return Hotbar.counts()[item] or 0
	end)
	if #short > 0 then
		view.cardHint.Text, view.cardHint.Visible = `Needs {Crafting.costText(short)} more`, true
	else
		askedUntil = os.clock() + 2 -- seconds; Net drops a refused call without an answer
		Net.fireServer("Crafting.Make", recipe)
	end
end

local function act(entry: InventoryConfig.Entry)
	local hum = humanoid()
	local tool = toolOf[entry.id]
	local slot, recipe = LimbSlots.slotOf(entry.id), Crafting.startingFrom(entry.id)
	if slot then
		if LimbSlots.worn(slot) then
			LimbSlots.wear("", slot)
		end
	elseif entry.kind == "Armour" or entry.kind == "Gear" then
		LimbSlots.wear(entry.id)
	elseif recipe then
		craft(recipe)
	elseif tool and hum then
		if tool.Parent == player.Character then
			hum:UnequipTools()
		else
			hum:EquipTool(tool)
		end
		Sounds.play("UiClick")
	elseif not tool and Consumables.EFFECTS[entry.id] and not Hotbar.use(entry.id) then
		view.cardHint.Text, view.cardHint.Visible = "Not right now", true
	end
end

-- The gold fill of the hold; it only counts while a mouse or a finger keeps the button pressed. A gamepad needs no hold:
-- there the card's button is already a second press.
local function wireHold()
	local use = view.cardUse
	use:GetPropertyChangedSignal("GuiState"):Connect(function()
		stopHold()
		local entry = shown
		if use.GuiState ~= Enum.GuiState.Press or not entry or not swallows(entry) or isGamepad() then
			return
		end
		local tween = TweenService:Create(view.cardUseFill, HOLD, { Size = UDim2.fromScale(1, 1) })
		holding = tween
		tween.Completed:Connect(function(state)
			if state ~= Enum.PlaybackState.Completed or holding ~= tween then
				return
			end
			stopHold()
			if shown and shown.id == entry.id then
				act(entry)
			end
		end)
		tween:Play()
	end)
end

-- Marks what was never carried or worn before as new, for its badge.
local function notice(all: { InventoryConfig.Entry })
	for _, slot in LimbSlots.ORDER do
		local id = LimbSlots.worn(slot)
		if id then
			seen[id] = true
		end
	end
	for _, entry in all do
		if not seen[entry.id] then
			seen[entry.id] = true
			if noticing then
				newIds[entry.id] = true
			end
		end
	end
end

local wireCell: (i: number) -> ()

local function fill()
	local all = carried()
	notice(all)
	if not isOpen then
		return
	end
	local current = InventoryConfig.TABS[tab]
	local list = InventoryConfig.list(all, current, InventoryConfig.SORTS[sortBy], rarityRank)
	local wired = #view.cells
	InventoryUIBuilder.fit(view, #list)
	for i = wired + 1, #view.cells do
		wireCell(i)
	end
	entries = list
	local stillShown = false
	for i, cell in view.cells do
		local entry = list[i]
		cell.button.Selectable = entry ~= nil
		cell.button.BackgroundTransparency = if entry then 0 else 0.75
		cell.icon.Visible = entry ~= nil
		cell.count.Visible = false
		cell.badge.Visible = entry ~= nil and newIds[entry.id] == true
		cell.locked.Visible = entry ~= nil and Hotbar.locked(entry.id)
		local glows = entry ~= nil and (rarityRank[entry.rarity] or 1) > 1
		cell.glow.Enabled = glows
		cell.rank.Visible = glows
		cell.icon.Position = UDim2.fromScale(if glows then 0.62 else 0.5, 0.5) -- clear of the letter
		cell.button.BackgroundColor3 = if glows then WHITE else Theme.GLASS_LIFT -- a gradient multiplies its ground
		if entry then
			setIcon(cell.icon, entry)
			local tool = toolOf[entry.id]
			-- a tool's icon is shared or borrowed, so it is named wherever a count is not needed
			local named = tool ~= nil and tool.TextureId == "" and (entry.count == 1 or not Icons.BAG[tool.Name])
			-- a long name keeps its last word in the small cell ("Rod"); the card says it in full
			local short = if #entry.name > 9 then string.match(entry.name, "%S+$") :: string else entry.name
			cell.count.Text = if named then short else `x{entry.count}`
			cell.count.Visible = named or entry.count > 1
			local inHand = tool ~= nil and tool.Parent == player.Character
			cell.stroke.Color = if inHand then Theme.GOLD else rarityColor[entry.rarity]
			cell.glow.Color = rarityGlow[entry.rarity]
			cell.rank.Text = string.sub(entry.rarity, 1, 1)
			cell.rank.TextColor3 = rarityColor[entry.rarity]
			cell.stroke.Thickness = if inHand then 3 else 2
			cell.stroke.Transparency = 0
			if shown and entry.id == shown.id then
				stillShown = true
				showCard(entry, cell.button)
			end
		else
			cell.stroke.Color, cell.stroke.Thickness = Theme.EDGE, 1
			cell.stroke.Transparency = Theme.EDGE_ALPHA
		end
	end
	local slot = if shown then LimbSlots.slotOf(shown.id) else nil
	if slot then
		local entry = LimbSlots.entry(slot)
		stillShown = verb(entry) ~= nil or not pinned
		if stillShown then
			showCard(entry, view.slots[slot].frame)
		end
	end
	if not stillShown then
		hideCard()
	end
	LimbSlots.paint(view)
	for i, button in view.tabs do
		Theme.openTab(button, i == tab)
	end
	view.empty.Visible = #list == 0
	view.empty.Text = if #all == 0 then EMPTY_BAG else EMPTY_TAB
	view.sort.Text = `Sort: {InventoryConfig.SORTS[sortBy]}`
	view.gold.Text = tostring(player:GetAttribute("Gold") or 0)

	local tool = held()
	local hand = view.slots.MainHand
	hand.icon.ImageTransparency = if tool then 0 else InventoryUIBuilder.EMPTY_SLOT
	if tool and tool.TextureId ~= "" then
		hand.icon.Image = tool.TextureId
		hand.icon.ImageRectSize, hand.icon.ImageRectOffset = Vector2.zero, Vector2.zero
	else
		Icons.setBag(hand.icon, if tool then tool.Name else "Blade")
	end
	hand.label.Text = if tool then tool.Name else "Main hand"
	paintStats()
end

local function turnTo(newTab: number)
	tab = newTab
	hideCard()
	view.grid.CanvasPosition = Vector2.zero
	fill()
	local scales: { UIScale } = {}
	for i, cell in view.cells do
		if entries[i] and i <= InventoryConfig.GRID.columns * view.rows then
			table.insert(scales, cell.scale)
		end
	end
	InventoryAnimator.pop(scales)
end

function focusFirst()
	if isOpen and isGamepad() then
		GuiService.SelectedObject = if entries[1] then view.cells[1].button else view.close
	end
end

local function focusCard()
	for _, button in { view.cardUse, view.cardSlot, view.cardLock, view.cardDrop } do
		if button.Visible then
			GuiService.SelectedObject = button
			break
		end
	end
end

local posed = false -- the camera and the character are in the Bag's pose
local openedAt = 0 -- os.clock() of the last opening
-- Share of maximum health: one bite of poison and a half, so a bite never counts as a hit and a real hit does.
local POISON_BITE = 1.5 * HerbData.POISON.share / HerbData.POISON.seconds

local setOpen: (open: boolean, instant: boolean?) -> ()

-- The panel and the dark edges, each a gui of its own.
local function draw(on: boolean)
	view.gui.Enabled = on
	view.shade.Enabled = on
end

-- While open: walking off or losing health closes the Bag, dying cuts it. Keys still held from before opening do not
-- count until they are let go, nor does health that falls with its maximum when a piece of gear comes off, nor the
-- bites of a poison: the cure is in here.
local function watch(hum: Humanoid): RBXScriptConnection
	local health, maxHealth, wasStill = hum.Health, hum.MaxHealth, false
	return RunService.Heartbeat:Connect(function()
		local moving = hum.MoveDirection.Magnitude > 0.05
		local bite = if player:GetAttribute("PoisonedUntil") then hum.MaxHealth * POISON_BITE else 0
		local hurt = hum.Health < health - bite and hum.MaxHealth == maxHealth
		if hum.Health <= 0 or not hum:IsDescendantOf(workspace) then
			setOpen(false, true)
		elseif hurt or (moving and wasStill) then
			setOpen(false)
		end
		health, maxHealth = hum.Health, hum.MaxHealth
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
		if player:GetAttribute("Cinematic") then -- HudFade would show it when the shot ends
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
		InventoryDrag.cancel()
		hideCard()
		entries = {} -- a click while the panel slides out finds nothing to pin or drag
		local selected = GuiService.SelectedObject
		if selected and selected:IsDescendantOf(view.gui) then
			GuiService.SelectedObject = nil
		end
		view.outside.Visible = false -- the mouse and the world are free at once, not after the slide
		InventoryCameraController.close(instant == true)
		InventoryAnimator.close(view.parts, instant == true, function()
			draw(false)
		end)
		Hotbar.dock(nil)
		showHud()
		return
	end

	local fresh = not view.gui.Enabled -- not caught halfway through closing
	draw(true)
	view.outside.Visible = true
	InventoryUIBuilder.layout(view)
	if fresh then
		InventoryAnimator.settle(view.parts, false)
	end
	view.grid.CanvasPosition = Vector2.zero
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

function wireCell(i: number)
	local cell = view.cells[i]
	local lastClick, lastId = 0, ""
	cell.button.MouseEnter:Connect(function()
		local entry = entries[i]
		if entry and not pinned and not isTouch() and not InventoryDrag.active() then
			showCard(entry, cell.button)
		end
	end)
	cell.button.MouseLeave:Connect(function()
		if shownBeside == cell.button and not pinned and not isTouch() and not InventoryDrag.active() then
			hideCard()
		end
	end)
	cell.button.SelectionGained:Connect(function()
		local entry = entries[i]
		if entry and not pinned then
			showCard(entry, cell.button)
		end
	end)
	cell.button.InputBegan:Connect(function(input)
		local entry = entries[i]
		local quick = entry and quickOf(entry)
		if entry and (entry.kind == "Armour" or entry.kind == "Gear") then
			InventoryDrag.press(input, view.grid, cell.icon, function()
				hideCard()
				LimbSlots.paint(view, entry.id) -- the slots it fits light up
			end, function(x, y)
				LimbSlots.paint(view)
				local slot = LimbSlots.at(view, entry.id, x, y)
				if slot then
					LimbSlots.wear(entry.id, slot)
				end
			end)
			return
		elseif not quick then
			return
		end
		InventoryDrag.press(input, view.grid, cell.icon, function()
			hideCard()
			Hotbar.pick(quick) -- the slots light up as targets
		end, function(x, y)
			Hotbar.pick(nil)
			local slot = Hotbar.slotAt(x, y)
			if slot then
				Hotbar.place(slot, quick)
			end
		end)
	end)
	cell.button.Activated:Connect(function()
		local entry = entries[i]
		if InventoryDrag.active() then
			return
		elseif not entry then
			hideCard()
			return
		end
		local now = os.clock()
		local double = now - lastClick <= DOUBLE and lastId == entry.id
		lastClick, lastId = if double then 0 else now, entry.id
		if double and not byButton(entry) then
			act(entry)
			return
		end
		local again = pinned and shown ~= nil and shown.id == entry.id
		hideCard()
		if again and isTouch() then
			return
		end
		pinned = not again
		showCard(entry, cell.button)
		if not view.cardActions.Visible and not isTouch() then
			pinned = false -- nothing to press on it, so it keeps following the pointer or the selection
		elseif pinned and isGamepad() then
			focusCard()
		end
	end)
end

local function wireSlot(slot: string)
	local frame = view.slots[slot].frame
	local function peek()
		if isOpen and not pinned and not isTouch() and not InventoryDrag.active() then
			showCard(LimbSlots.entry(slot), frame)
		end
	end
	frame.MouseEnter:Connect(function()
		if not view.short then -- there the card opens over the slot and would flicker under the pointer
			peek()
		end
	end)
	frame.SelectionGained:Connect(peek)
	frame.MouseLeave:Connect(function()
		if shownBeside == frame and not pinned and not isTouch() then
			hideCard()
		end
	end)
	frame.Activated:Connect(function()
		if not isOpen or InventoryDrag.active() then
			return
		end
		local entry = LimbSlots.entry(slot)
		local again = pinned and shown ~= nil and shown.id == entry.id
		hideCard()
		if again then
			return
		elseif not verb(entry) then
			for i, each in InventoryConfig.TABS do -- nothing on it: show what could go there
				if each.id == "Equipment" and i ~= tab then
					turnTo(i)
				end
			end
			showCard(entry, frame)
			return
		end
		pinned = true
		showCard(entry, frame)
		if isGamepad() then
			focusCard()
		end
	end)
	for _, attribute in LimbSlots.attributes(slot) do
		player:GetAttributeChangedSignal(attribute):Connect(fill)
	end
end

-- The server's answer to a Wear or LimbGear.Repair.
local function onGear(result: any)
	if not isOpen then
		return
	elseif result == "worn" or result == "off" or result == "repaired" then
		Sounds.play("UiClick")
		return
	end
	view.cardHint.Text = if result == "gold"
		then "Not enough gold"
		elseif result == "hub" then "Go back to the hub to repair it"
		else "Your bag cannot hold more"
	view.cardHint.Visible = true
end

-- The server's answer to a Crafting.Make. A made item shows in the grid, which the inventory's own sync repaints.
local function onMade(recipe: any, result: any)
	askedUntil = 0
	if result == "made" then
		if recipe == "Campfire" then
			Sounds.play("LanternLight")
			setOpen(false) -- the Bag's camera stands where the fire is
		else
			Sounds.play("PaperRustle")
		end
	elseif isOpen then
		view.cardHint.Text = if result == "hub"
			then "No campfires in the hub"
			elseif result == "ground" then "Needs flat, dry ground in front of you"
			elseif result == "full" then "Your bag cannot hold more"
			else "Not enough materials"
		view.cardHint.Visible = true
	end
end

local function wire()
	local function watchLimbs(character: Model) -- a limb that breaks while the Bag is open marks its slot
		for _, limb in Limbs.ORDER do
			character:GetAttributeChangedSignal(Limbs.attribute(limb :: any)):Connect(fill)
		end
	end
	if player.Character then
		watchLimbs(player.Character)
	end
	player.CharacterAdded:Connect(watchLimbs)
	for i, button in view.tabs do
		button.Activated:Connect(function()
			turnTo(i)
		end)
	end
	view.sort.Activated:Connect(function()
		sortBy = sortBy % #InventoryConfig.SORTS + 1
		turnTo(tab)
	end)
	view.close.Activated:Connect(function()
		setOpen(false)
	end)
	view.outside.Activated:Connect(function(input)
		if not InventoryUIBuilder.onPaper(view, input.Position.X, input.Position.Y) then
			setOpen(false)
		end
	end)
	view.cardUse.Activated:Connect(function()
		if shown and (isGamepad() or not swallows(shown)) then
			act(shown)
		end
	end)
	wireHold()
	view.cardSlot.Activated:Connect(function()
		local slot = if shown then LimbSlots.slotOf(shown.id) else nil
		if slot then
			Net.fireServer("LimbGear.Repair", slot)
			return
		end
		if shown and HerbData.speciesOf(shown.id) then
			if player:GetAttribute("IsLightOn") == true or player:GetAttribute("ByFire") == true then
				Net.fireServer("Herbs.Examine", shown.id)
			else
				view.cardHint.Text = "Light your lantern or sit by a campfire to examine it"
				view.cardHint.Visible = true
			end
			return
		end
		local quick = shown and quickOf(shown)
		if not quick then
			return
		end
		local at, free = Hotbar.slotOf(quick), Hotbar.slotShowing(quick) or Hotbar.slotOf("")
		if at then
			Hotbar.place(at, "")
		elseif free then
			Hotbar.place(free, quick)
		else
			view.cardHint.Text = if isTouch() then "Slots are full: tap one" else "Slots are full: press 1-6"
			view.cardHint.Visible = true
		end
	end)
	view.cardLock.Activated:Connect(function()
		if shown then
			dropAsked, dropSure = false, false -- a "Sure?" does not carry over a lock
			Net.fireServer("Inventory.Lock", shown.id, not Hotbar.locked(shown.id))
			Sounds.play("UiClick")
		end
	end)
	view.cardDrop.Activated:Connect(function()
		if not shown or Hotbar.locked(shown.id) then
			return
		elseif not dropAsked then
			dropAsked = true
			view.cardDrop.Text = "Sure?"
			return
		end
		dropSure = true -- the next pieces of the same thing go without asking
		view.cardDrop.Text = "Drop"
		Net.fireServer("Inventory.Drop", shown.id)
		Sounds.play("PaperRustle")
	end)
	view.card:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		if view.card.Visible then
			InventoryUIBuilder.placeCard(view, shownBeside)
		end
	end)
	view.slots.MainHand.frame.Activated:Connect(function()
		local hum = humanoid()
		if hum and held() then
			hum:UnequipTools()
			Sounds.play("UiClick")
		end
	end)
	for _, slot in LimbSlots.ORDER do
		wireSlot(slot)
	end
	Net.onClient("LimbGear.Result", onGear)
	Net.onClient("BodyGear.Result", onGear)
	Net.onClient("Crafting.Made", onMade)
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
	task.spawn(function()
		if player:GetAttribute("SaveVersion") == nil then -- the menu goes on without a save that is slow to come
			player:GetAttributeChangedSignal("SaveVersion"):Wait()
			task.wait(SAVE_SETTLES)
		end
		notice(carried()) -- what the save held is not new
		noticing = true
	end)
	if isOpen then
		return
	end
	InventoryUIBuilder.layout(view)
	InventoryAnimator.settle(view.parts, false)
	local icon = Icons.image(view.gui, "", Color3.new(1, 1, 1))
	Icons.setBag(icon, "Blade")
	icon.Size = UDim2.fromOffset(1, 1)
	icon.ImageTransparency = 0.99 -- fully transparent images are not drawn, so not loaded
	draw(true)
	ContentProvider:PreloadAsync({ icon })
	local deadline = os.clock() + 10
	repeat
		task.wait(0.5)
	until icon.IsLoaded or os.clock() > deadline
	icon:Destroy()
	if not isOpen then
		draw(false)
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
	shutContext.Priority = MenuKeys.PRIORITY
	shutContext.Sink = true
	shutContext.Enabled = false
	local shut = Instance.new("InputAction")
	shut.Name = "ShutBag"
	shut.Type = Enum.InputActionType.Bool
	shut.Parent = shutContext
	local shutBinding = Instance.new("InputBinding")
	shutBinding.KeyCode = Enum.KeyCode.ButtonB
	shutBinding.Parent = shut
	MenuKeys.dpad(shutContext, focusFirst)
	shutContext.Parent = ReplicatedStorage
	shut.Pressed:Connect(function()
		local cell = shownBeside
		if pinned and cell and isGamepad() then -- back from the card's buttons to its cell
			hideCard()
			GuiService.SelectedObject = cell
		else
			setOpen(false)
		end
	end)

	wire()
	task.spawn(warmUp)
	Hotbar.changed:Connect(fill)
	Fishing.changed:Connect(fill)
	player:GetAttributeChangedSignal("Gold"):Connect(fill)

	-- A dropped sack only answers to the one who dropped it (Inventory.Drops); nobody else is shown its prompt.
	local function hideOthers(sack: Instance)
		local prompt = sack:WaitForChild("ProximityPrompt", 10)
		if prompt and prompt:IsA("ProximityPrompt") and sack:GetAttribute("Owner") ~= player.UserId then
			prompt.Enabled = false
		end
	end
	CollectionService:GetInstanceAddedSignal("DroppedItem"):Connect(hideOthers)
	for _, sack in CollectionService:GetTagged("DroppedItem") do
		task.spawn(hideOthers, sack)
	end
end

return Bag
