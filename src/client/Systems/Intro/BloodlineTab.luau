--!strict
-- Step 3 of the hero panel, Bloodline & Aura: the player's bloodline, its stats, the odds tooltip, the ink roulette,
-- the lock and the overwrite warning. The server rolls and charges (server Bloodline); this asks, then shows what the
-- attributes say, and tells the stage when to charge and reveal.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Bloodlines = require(ReplicatedStorage.Shared.Bloodlines)
local HeroStage = require(script.Parent.HeroStage)
local Net = require(ReplicatedStorage.Shared.Net)
local MapArt = require(script.Parent.Parent.Parent.MapArt)
local Page = require(script.Parent.Page)
local Picker = require(script.Parent.Picker)
local Sounds = require(script.Parent.Parent.Parent.Sounds)
local Theme = require(script.Parent.Parent.Parent.Theme)
local TomeArt = require(script.Parent.TomeArt)

local CONFIRM_DELAY = 0.7 -- "Yes" sits where Roll was: a double tap must not answer it
local ROLL_LIMIT = 6 -- seconds to wait for the server before the button comes back
local SPIN_MIN = 0.8 -- seconds of even spin before the result may land
local SPIN_SPEED = 12 -- names a second while it spins
local LAND_NAMES = 5 -- the fewest names that still pass while it slows down
local RARITY_ORDER = { "Common", "Rare", "Epic", "Legendary", "Mythic" }

local MAX_HEALTH, MAX_SPEED = 0, 0 -- the best of the list: a bar is full at the strongest bloodline
for _, entry in Bloodlines.LIST do
	MAX_HEALTH = math.max(MAX_HEALTH, entry.health)
	MAX_SPEED = math.max(MAX_SPEED, entry.speed)
end

export type Tab = {
	busy: () -> boolean,
	remind: () -> (), -- the player tried to begin without a bloodline
	closeOdds: () -> (), -- hides the odds tooltip (the step changed)
	first: GuiObject, -- the control the gamepad selection starts on
}

-- `pane` already has a list layout. `onChange` runs with the shown bloodline whenever it changes.
return function(
	pane: GuiObject,
	ctx: Page.Context,
	stage: HeroStage.Stage,
	onChange: (Bloodlines.Bloodline?) -> ()
): Tab
	local player = Players.LocalPlayer
	local compact = ctx.compact
	local still = GuiService.ReducedMotionEnabled

	local center = Enum.TextXAlignment.Center
	local function height(small: number, large: number): number
		return if compact then small else large
	end
	-- The parchment strip: the name at rest, the roulette while it rolls. Pressing it skips to the result.
	local strip = Instance.new("TextButton")
	strip.Name = "Strip"
	strip.Text = ""
	strip.AutoButtonColor = false
	strip.Active = true
	strip.Selectable = false -- render() lets a gamepad reach it while it rolls
	strip.BackgroundColor3 = TomeArt.TILE
	strip.BorderSizePixel = 0
	strip.ClipsDescendants = true
	strip.Size = UDim2.new(1, 0, 0, height(44, 72))
	strip.LayoutOrder = 1
	strip:SetAttribute("Paper", true)
	Theme.corner(strip)
	local edge = Theme.stroke(strip, Theme.INK_GOLD, 2, 0.1)
	-- A soft outer stroke in the bloodline's colour that breathes: the glow of the strip.
	local glow = Instance.new("UIStroke")
	glow.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	glow.Enabled = false
	glow.Thickness = 7
	glow.Transparency = 0.5
	glow.Parent = strip
	strip.Parent = pane
	local bloom = MapArt.image(strip, "glow", 10)
	bloom.Position = UDim2.fromScale(0.5, 0.5)
	bloom.ImageTransparency = 1
	local cells: { TextLabel } = {}
	for _ = 1, 5 do
		local cell = Theme.label(strip, "", { size = height(26, 42), title = true, alignX = center })
		cell.AnchorPoint = Vector2.new(0.5, 0.5)
		cell.Size = UDim2.fromScale(0.6, 0.9)
		Picker.fit(cell, height(26, 42))
		table.insert(cells, cell)
	end

	local kind = Page.text(pane, "", height(20, 26), { size = 20, bold = true, alignX = center })
	kind.LayoutOrder = 2
	local effect = Page.text(pane, "", height(18, 24), { size = 18, alignX = center })
	effect.LayoutOrder = if compact then 5 else 3 -- on a phone the roll row comes first: no scrolling to find it
	local lore = Page.text(pane, "", 44, { size = 17, color = Theme.MUTED, alignX = center })
	lore.LayoutOrder = 4
	lore.Visible = not compact
	for _, label in { kind, effect, lore } do
		Picker.fit(label, 20)
	end

	-- A stat bar: full at the best value in the list. Returns what sets its fill, number and colour.
	local function bar(caption: string, order: number): (number, string, Color3) -> ()
		local line = Page.box(pane, caption, UDim2.new(1, 0, 0, height(20, 24)))
		line.LayoutOrder = order
		local name = Page.text(line, caption, 0, { size = 15, bold = true })
		name.Size = UDim2.fromScale(0.22, 1)
		Picker.fit(name, 15)
		local track = Page.box(line, "Track", UDim2.new(0.5, 0, 0, 10))
		track.AnchorPoint = Vector2.new(0, 0.5)
		track.BackgroundColor3 = TomeArt.PAPER
		track.BackgroundTransparency = 0
		track.Position = UDim2.fromScale(0.24, 0.5)
		Theme.stroke(track, TomeArt.LINE, 1, 0.2)
		local fill = Page.box(track, "Fill", UDim2.fromScale(0, 1))
		fill.BackgroundTransparency = 0
		local number = Page.text(line, "", 0, { size = 15, alignX = Enum.TextXAlignment.Right })
		number.AnchorPoint = Vector2.new(1, 0)
		number.Position = UDim2.fromScale(1, 0)
		number.Size = UDim2.fromScale(0.24, 1)
		Picker.fit(number, 15)
		return function(share: number, text: string, color: Color3)
			fill.BackgroundColor3 = color
			number.Text = text
			local goal = UDim2.fromScale(math.clamp(share, 0, 1), 1)
			if still then
				fill.Size = goal
			else
				TweenService:Create(fill, Theme.MOTION.quick, { Size = goal }):Play()
			end
		end
	end
	local setHealth = bar("Health", 6)
	local setSpeed = bar("Speed", 7)

	local note = Page.text(pane, "", height(30, 40), { size = 17, bold = true, alignX = center })
	note.LayoutOrder = if compact then 3 else 8
	Picker.fit(note, 17)
	local row = Page.box(pane, "Row", UDim2.new(1, 0, 0, 47))
	row.LayoutOrder = if compact then 4 else 9
	local roll = Page.button(row, "Roll Bloodline", height(18, 20))
	roll.Name = "Roll"
	roll.Position = UDim2.fromOffset(3, 1)
	roll.Size = UDim2.new(0.5, -6, 1, -3)
	local lock = Page.button(row, "Lock", height(18, 20))
	lock.Name = "Lock"
	lock.Position = UDim2.new(0.5, 3, 0, 1)
	lock.Size = UDim2.new(0.28, -6, 1, -3)
	local oddsButton = Page.button(row, "Odds", height(18, 20))
	oddsButton.Position = UDim2.new(0.78, 3, 0, 1)
	oddsButton.Size = UDim2.new(0.22, -6, 1, -3)
	for _, button in { roll, lock, oddsButton } do
		local pad = Instance.new("UIPadding")
		pad.PaddingLeft = UDim.new(0, 6)
		pad.PaddingRight = UDim.new(0, 6)
		pad.Parent = button
		Picker.fit(button, 20)
	end

	-- The odds of the NEXT roll, on a parchment card over the panel (the page scrolls and clips, the panel does not).
	local root = (pane:FindFirstAncestor("HeroPanel") or pane) :: GuiObject
	local card = Instance.new("Frame")
	card.Name = "OddsCard"
	card.BackgroundColor3 = TomeArt.TILE
	card.BorderSizePixel = 0
	card.Visible = false
	card.ZIndex = 20
	card:SetAttribute("Paper", true)
	Theme.corner(card)
	Theme.stroke(card, TomeArt.LINE, 2, 0)
	local cardPad = Instance.new("UIPadding")
	cardPad.PaddingBottom = UDim.new(0, 8)
	cardPad.PaddingLeft = UDim.new(0, 10)
	cardPad.PaddingRight = UDim.new(0, 10)
	cardPad.PaddingTop = UDim.new(0, 8)
	cardPad.Parent = card
	local cardList = Page.list(card, 2)
	cardList.HorizontalAlignment = Enum.HorizontalAlignment.Left
	local oddsRows: { [string]: TextLabel } = {}
	local cardHead = Page.text(card, "Next roll", 20, { size = 16, title = true, color = Theme.INK_GOLD })
	cardHead.ZIndex = 21
	Picker.fit(cardHead, 16)
	for i, rarity in RARITY_ORDER do
		local line = Page.box(card, rarity, UDim2.new(1, 0, 0, 20))
		line.LayoutOrder = i
		line.ZIndex = 21
		local left = Page.text(line, rarity, 20, { size = 15, bold = true })
		left.Size = UDim2.fromScale(0.6, 1)
		left.TextColor3 = Bloodlines.RARITIES[rarity].color
		left.ZIndex = 21
		local right = Page.text(line, "", 20, { size = 15, alignX = Enum.TextXAlignment.Right })
		right.Size = UDim2.fromScale(0.4, 1)
		right.AnchorPoint = Vector2.new(1, 0)
		right.Position = UDim2.fromScale(1, 0)
		right.TextColor3 = Bloodlines.RARITIES[rarity].color
		right.ZIndex = 21
		Picker.fit(left, 15)
		Picker.fit(right, 15)
		oddsRows[rarity] = right
	end
	card.Size = UDim2.fromOffset(210, 8 + 20 + 2 + #RARITY_ORDER * 22 + 6)
	card.Parent = root

	-- Shown while the button is pointed at, selected, or pinned open by a press (a tap on a phone).
	local hovered, selected, pinned = false, false, false
	local function syncCard()
		local on = hovered or selected or pinned
		card.Visible = on
		if not on then
			return
		end
		local at = (oddsButton.AbsolutePosition - root.AbsolutePosition) / ctx.scale
		local button, size = oddsButton.AbsoluteSize / ctx.scale, card.AbsoluteSize / ctx.scale
		local room = root.AbsoluteSize.X / ctx.scale
		local width = math.min(size.X, room - 16)
		local x = math.clamp(at.X + button.X - width, 8, math.max(room - width - 8, 8))
		local above = at.Y - size.Y - 6
		card.Position = UDim2.fromOffset(x, if above >= 8 then above else at.Y + button.Y + 6)
	end
	local function closeOdds()
		hovered, selected, pinned = false, false, false
		syncCard()
	end
	oddsButton.MouseEnter:Connect(function()
		hovered = true
		syncCard()
	end)
	oddsButton.MouseLeave:Connect(function()
		hovered = false
		syncCard()
	end)
	oddsButton.SelectionGained:Connect(function()
		selected = true
		syncCard()
	end)
	oddsButton.SelectionLost:Connect(function()
		selected = false
		syncCard()
	end)
	oddsButton.Activated:Connect(function()
		pinned = not pinned
		syncCard()
	end)
	oddsButton:GetPropertyChangedSignal("AbsolutePosition"):Connect(function()
		if card.Visible then
			closeOdds() -- the page scrolled or slid: the card would point at nothing
		end
	end)

	local pulse = TweenService:Create(
		glow,
		TweenInfo.new(1.4, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
		{ Transparency = 0.85 }
	)
	if not still then
		pulse:Play()
	end

	local rolling, asking, closed = false, false, false
	local skip = false
	local message: string? = nil -- shown in place of the spins line until the next press
	local spin: RBXScriptConnection? = nil
	local tweens: { Tween } = {}

	local function animate(target: Instance, seconds: number, goal: { [string]: any })
		local tween =
			TweenService:Create(target, TweenInfo.new(seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), goal)
		table.insert(tweens, tween)
		tween:Play()
	end

	local function current(): Bloodlines.Bloodline?
		return Bloodlines.get(player:GetAttribute("Bloodline"))
	end
	local function spins(): number
		return (player:GetAttribute("BloodlineSpins") :: number?) or 0
	end
	local function gold(): number
		return (player:GetAttribute("Gold") :: number?) or 0
	end

	-- Draws the strip with name number `at` (it may lie between two) in the middle.
	local function drawStrip(at: number)
		local base = math.floor(at + 0.5)
		for i, cell in cells do
			local index = base + i - 3
			local entry = Bloodlines.LIST[index % #Bloodlines.LIST + 1]
			local off = index - at
			cell.Text = entry.name
			cell.TextColor3 = Bloodlines.RARITIES[entry.rarity].color
			cell.Position = UDim2.fromScale(0.5 + off * 0.62, 0.5)
			cell.TextTransparency = math.clamp(math.abs(off) * 0.7, 0, 1)
			cell.Visible = true
		end
	end

	local function render()
		local entry = current()
		for i, cell in cells do
			cell.Visible = i == 3
		end
		cells[3].Position = UDim2.fromScale(0.5, 0.5)
		cells[3].TextTransparency = 0
		cells[3].Text = if entry then entry.name else "Unwritten"
		local color = if entry then Bloodlines.RARITIES[entry.rarity].color else Theme.INK_MUTED
		cells[3].TextColor3 = color
		edge.Color = if entry then color else Theme.INK_GOLD
		edge.Thickness = if entry then 1 + Bloodlines.RARITIES[entry.rarity].rank * 0.5 else 1
		glow.Enabled = entry ~= nil
		glow.Color = color
		setHealth(if entry then entry.health / MAX_HEALTH else 0, if entry then `+{entry.health}` else "-", color)
		setSpeed(
			if entry then entry.speed / MAX_SPEED else 0,
			if entry then `+{math.round(entry.speed * 100)}%` else "-",
			color
		)
		kind.Text = if entry then `{entry.rarity} · {entry.passive}` else "Your blood has not woken yet"
		kind.TextColor3 = color
		effect.Text = if entry then Bloodlines.effect(entry) else "Your first roll is free"
		lore.Text = if entry then entry.lore else "Six bloodlines are written. One of them is yours."
		for _, rarity in RARITY_ORDER do
			local share = Bloodlines.odds(rarity, if entry then entry.id else nil)
			oddsRows[rarity].Text = string.gsub(string.format("%.1f", share * 100), "%.0$", "") .. "%"
		end

		local locked = player:GetAttribute("BloodlineLocked") == true
		local free = spins() > 0
		local loaded = type(player:GetAttribute("Bloodline")) == "string"
		if asking and entry then
			local price = if free then "1 spin" else `{Bloodlines.REROLL_COST} gold`
			note.Text = `Lose {entry.name} ({entry.rarity}) for good? Costs {price}.`
			note.TextColor3 = Theme.WAX
			roll.Text = "Yes, roll again"
			lock.Text = "Keep it"
			Page.setLive(roll, true)
			Page.setLive(lock, true)
			Page.setPrimary(roll, false)
			Page.setPrimary(lock, true)
			return
		end
		local canPay = free or gold() >= Bloodlines.REROLL_COST
		note.TextColor3 = if message then Theme.WAX else Theme.INK_TEXT
		note.Text = message
			or (
				if locked
					then "Locked. Unlock it to roll again."
					elseif not canPay then `No reroll now: it costs {Bloodlines.REROLL_COST} gold, you have {gold()}.`
					else `Rerolls left: {spins()} · then {Bloodlines.REROLL_COST} gold each (you have {gold()})`
			)
		roll.Text = if free or not entry then "Roll Bloodline" else `Roll · {Bloodlines.REROLL_COST} gold`
		lock.Text = if locked then "Unlock" else "Lock"
		Page.setLive(roll, loaded and not rolling and not locked and canPay)
		Page.setLive(lock, entry ~= nil and not rolling)
		strip.Selectable = rolling
		Page.setPrimary(roll, entry == nil)
		Page.setPrimary(lock, false)
	end

	-- Ink bloom, a coloured edge and sparks; more of each for a rarer line.
	local function celebrate(entry: Bloodlines.Bloodline)
		local rarity = Bloodlines.RARITIES[entry.rarity]
		Sounds.play("Reveal", nil, 0.6)
		if rarity.rank >= 3 then
			Sounds.play("ChronicleBell", nil, 0.5)
		end
		if rarity.rank >= 5 then
			Sounds.play("StarFall", nil, 0.6)
		end
		if still then
			return
		end
		bloom.ImageColor3 = entry.color
		bloom.ImageTransparency = 0
		bloom.Size = UDim2.fromOffset(20, 20)
		local wide = strip.AbsoluteSize.X / ctx.scale * 1.6
		animate(bloom, 1.3, { Size = UDim2.fromOffset(wide, wide), ImageTransparency = 0.6 })
		edge.Thickness = 6
		animate(edge, 0.9, { Thickness = 1 + rarity.rank * 0.5 })
		for i = 1, 4 + rarity.rank * 4 do
			local spark = MapArt.image(strip, "glow", 14)
			spark.ImageColor3 = entry.color:Lerp(Theme.GOLD, (i % 3) / 3)
			spark.Position = UDim2.fromScale(0.5, 0.5)
			local angle = i * 2.4
			local reach = 0.25 + (i % 5) * 0.08
			animate(spark, 0.7 + (i % 4) * 0.2, {
				Position = UDim2.fromScale(0.5 + math.cos(angle) * reach, 0.5 + math.sin(angle) * reach * 1.6),
				ImageTransparency = 1,
			})
			task.delay(1.6, function()
				spark:Destroy()
			end)
		end
	end

	local askedAt = 0
	local function startRoll()
		local before = player:GetAttribute("Bloodline")
		rolling, asking, skip, message = true, false, false, nil
		render()
		note.Text = "The ink stirs..."
		kind.Text, effect.Text, lore.Text = "", "", ""
		bloom.ImageTransparency = 1
		edge.Color = Theme.INK_GOLD
		glow.Enabled = false
		closeOdds()
		stage.charge(true)
		Sounds.play("PageTurn", nil, 0.5)
		Sounds.play("PenScratch", nil, 0.4)
		local started = os.clock()
		local at = 0
		local landAt: number? = nil
		local landFrom, landStart, landSeconds = 0, 0, 1
		local lastName = 0

		local function finish(text: string?)
			if spin then
				spin:Disconnect()
				spin = nil
			end
			rolling = false
			stage.charge(false)
			message = text
			render()
			local entry = current()
			if not text and entry then
				celebrate(entry)
				stage.reveal(entry)
				onChange(entry)
			end
		end
		spin = RunService.RenderStepped:Connect(function(dt)
			local now = os.clock()
			local answer = player:GetAttribute("Bloodline")
			if answer ~= before and (still or skip) then
				finish()
				return
			elseif answer == before and now - started > ROLL_LIMIT then
				finish("The ink is slow to dry. Check your bloodline before you roll again.")
				return
			end
			if landAt then
				local t = math.min((now - landStart) / landSeconds, 1)
				at = landFrom + (landAt - landFrom) * (1 - (1 - t) ^ 3)
				if t >= 1 then
					finish()
					return
				end
			else
				at += SPIN_SPEED * dt
				if answer ~= before and now - started > SPIN_MIN then
					-- the next slot of the result that lies far enough ahead; the cubic starts at the spin's own speed
					local target = math.ceil(at) + LAND_NAMES
					while Bloodlines.LIST[target % #Bloodlines.LIST + 1].id ~= answer do
						target += 1
					end
					landAt, landFrom, landStart = target, at, now
					landSeconds = 3 * (target - at) / SPIN_SPEED
				end
			end
			drawStrip(at)
			local name = math.floor(at + 0.5)
			if name ~= lastName then
				lastName = name
				Sounds.play("UiClick", nil, 0.12)
			end
		end)
		Net.fireServer("Bloodline.Roll", before, spins() <= 0)
	end

	strip.Activated:Connect(function()
		skip = rolling
	end)
	roll.Activated:Connect(function()
		if not roll.Active or rolling then
			return
		end
		message = nil
		if current() and not asking then
			asking, askedAt = true, os.clock()
			render()
			Page.focus(lock)
		elseif not asking or os.clock() - askedAt > CONFIRM_DELAY then
			startRoll()
		end
	end)
	lock.Activated:Connect(function()
		if not lock.Active or rolling then
			return
		end
		message = nil
		if asking then
			asking = false
			render()
		else
			Net.fireServer("Bloodline.Lock", player:GetAttribute("BloodlineLocked") ~= true)
		end
	end)

	local connections = {
		Net.onClient("Bloodline.Refused", function(why: any)
			if rolling then
				if spin then
					spin:Disconnect()
					spin = nil
				end
				rolling = false
				stage.charge(false)
				message = if why == "locked"
					then "Locked. Unlock it to roll again."
					else "Not enough gold for a reroll."
				render()
			end
		end),
	}
	for _, name in { "Bloodline", "BloodlineLocked", "BloodlineSpins", "Gold" } do
		table.insert(
			connections,
			player:GetAttributeChangedSignal(name):Connect(function()
				if not rolling then
					if name == "Bloodline" then
						message = nil -- a late answer: what the message said is out of date
					end
					render()
					onChange(current())
				end
			end)
		)
	end
	ctx.onClose(function()
		closed = true
		pulse:Cancel()
		card:Destroy()
		if rolling then
			stage.charge(false)
		end
		if spin then
			spin:Disconnect()
		end
		for _, connection in connections do
			connection:Disconnect()
		end
		for _, tween in tweens do
			tween:Cancel()
		end
	end)
	render()

	return {
		busy = function()
			return rolling
		end,
		remind = function()
			if not closed then
				message = "Roll your bloodline first. It is free."
				render()
				Page.focus(roll)
			end
		end,
		closeOdds = closeOdds,
		first = roll,
	}
end
