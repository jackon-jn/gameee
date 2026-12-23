--!strict
-- The Bloodline tab of the tome: the player's bloodline, its odds, the ink roulette, the lock and the overwrite
-- warning. The server rolls and charges (server Bloodline); this asks, then shows what the attributes say.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Bloodlines = require(ReplicatedStorage.Shared.Bloodlines)
local Net = require(ReplicatedStorage.Shared.Net)
local MapArt = require(script.Parent.Parent.Parent.MapArt)
local Page = require(script.Parent.Page)
local Sounds = require(script.Parent.Parent.Parent.Sounds)
local Theme = require(script.Parent.Parent.Parent.Theme)
local TomeArt = require(script.Parent.TomeArt)

local CONFIRM_DELAY = 0.7 -- "Yes" sits where Roll was: a double tap must not answer it
local ROLL_LIMIT = 6 -- seconds to wait for the server before the button comes back
local SPIN_MIN = 0.8 -- seconds of even spin before the result may land
local SPIN_SPEED = 12 -- names a second while it spins
local LAND_NAMES = 5 -- the fewest names that still pass while it slows down
local RARITY_ORDER = { "Common", "Rare", "Epic", "Legendary", "Mythic" }

export type Tab = {
	busy: () -> boolean,
	remind: () -> (), -- the player tried to begin without a bloodline
}

-- `onChange` runs with the shown bloodline whenever it changes.
return function(pane: Frame, ctx: Page.Context, onChange: (Bloodlines.Bloodline?) -> ()): Tab
	local player = Players.LocalPlayer
	local compact = ctx.compact
	local still = GuiService.ReducedMotionEnabled
	local list = Page.list(pane, if compact then 1 else 6)
	list.HorizontalAlignment = Enum.HorizontalAlignment.Left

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
	strip.Selectable = false
	strip.BackgroundColor3 = TomeArt.TILE
	strip.BorderSizePixel = 0
	strip.ClipsDescendants = true
	strip.Size = UDim2.new(1, 0, 0, height(36, 72))
	strip.LayoutOrder = 1
	strip:SetAttribute("Paper", true)
	Theme.corner(strip)
	local edge = Theme.stroke(strip, Theme.INK_GOLD, 2, 0.1)
	strip.Parent = pane
	local bloom = MapArt.image(strip, "glow", 10)
	bloom.Position = UDim2.fromScale(0.5, 0.5)
	bloom.ImageTransparency = 1
	local cells: { TextLabel } = {}
	for _ = 1, 5 do
		local cell = Theme.label(strip, "", { size = height(26, 42), title = true, alignX = center })
		cell.AnchorPoint = Vector2.new(0.5, 0.5)
		cell.Size = UDim2.fromScale(0.6, 0.9)
		cell.TextScaled = true
		table.insert(cells, cell)
	end

	local kind = Page.text(pane, "", height(18, 26), { size = 20, bold = true, alignX = center })
	kind.LayoutOrder = 2
	local effect = Page.text(pane, "", height(16, 24), { size = 18, alignX = center })
	effect.LayoutOrder = 3
	local lore = Page.text(pane, "", 40, { size = 17, color = Theme.MUTED, alignX = center })
	lore.LayoutOrder = 4
	lore.Visible = not compact
	local odds = Page.text(pane, "", height(26, 42), { size = 16, alignX = center })
	odds.LayoutOrder = 5
	odds.RichText = true
	local note = Page.text(pane, "", height(16, 38), { size = 17, bold = true, alignX = center })
	note.LayoutOrder = 6
	local row = Page.box(pane, "Row", UDim2.new(1, 0, 0, height(Page.ROW, 46)))
	row.LayoutOrder = 7
	local roll = Page.button(row, "Roll Bloodline", height(18, 20))
	roll.Name = "Roll"
	roll.Position = UDim2.fromOffset(3, 1)
	roll.Size = UDim2.new(0.66, -9, 1, -3)
	roll.TextScaled = true
	local lock = Page.button(row, "Lock", height(18, 20))
	lock.Name = "Lock"
	lock.Position = UDim2.new(0.66, 3, 0, 1)
	lock.Size = UDim2.new(0.34, -6, 1, -3)
	lock.TextScaled = true
	for _, button in { roll, lock } do
		local pad = Instance.new("UIPadding")
		pad.PaddingLeft = UDim.new(0, 6)
		pad.PaddingRight = UDim.new(0, 6)
		pad.Parent = button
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
		kind.Text = if entry then `{entry.rarity} · {entry.passive}` else "Your blood has not woken yet"
		kind.TextColor3 = color
		effect.Text = if entry then Bloodlines.effect(entry) else "Your first roll is free"
		lore.Text = if entry then entry.lore else "Six bloodlines are written. One of them is yours."
		local parts = {}
		for _, rarity in RARITY_ORDER do
			local share = Bloodlines.odds(rarity, if entry then entry.id else nil)
			if share > 0 then -- a rarity whose only bloodline is the current one cannot come up
				local percent = string.gsub(string.format("%.1f", share * 100), "%.0$", "")
				local color16 = Bloodlines.RARITIES[rarity].color:ToHex()
				table.insert(parts, `<font color="#{color16}">{rarity} {percent}%</font>`)
			end
		end
		odds.Text = `Next roll: {table.concat(parts, " · ")}`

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
		note.TextColor3 = if message then Theme.WAX else Theme.INK_TEXT
		note.Text = message
			or (
				if locked
					then "Locked. Unlock it to roll again."
					else `Rerolls left: {spins()} · then {Bloodlines.REROLL_COST} gold each (you have {gold()})`
			)
		roll.Text = if free or not entry then "Roll Bloodline" else `Roll · {Bloodlines.REROLL_COST} gold`
		lock.Text = if locked then "Unlock" else "Lock"
		local canPay = free or gold() >= Bloodlines.REROLL_COST
		Page.setLive(roll, loaded and not rolling and not locked and canPay)
		Page.setLive(lock, entry ~= nil and not rolling)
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
		local wide = strip.AbsoluteSize.X * 1.6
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
			message = text
			render()
			local entry = current()
			if not text and entry then
				celebrate(entry)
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
	}
end
