--!strict
-- The Runes page of the Memory Book (docs/MVP-SPEC.md "Skill tree"): the tree as a night sky with four constellations of
-- six runes. It draws what the server publishes (the player attributes `SkillNodes`, `SkillResetFree`, `InFight` and
-- `Gold`) with the shared rules, and only ever asks: take this rune, or reset.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Net = require(ReplicatedStorage.Shared.Net)
local Rules = require(ReplicatedStorage.Shared.SkillTree)
local Icons = require(script.Parent.Parent.Icons)
local Sounds = require(script.Parent.Parent.Sounds)
local Theme = require(script.Parent.Parent.Theme)
local Ui = require(script.Parent.MemoryBook.Ui)

local COLUMNS, ROWS = 8, 4 -- the sky's cells; every rune's button fills one
-- shortcut: below this the sky scrolls, so a cell never gets under 47 px for a finger; the slanted lines are not cut at
-- the sky's edge then (the engine clips no turned frame). Only screens under 667 px wide get there.
local SKY_MIN = Vector2.new(376, 188)
local SURE_TIME = 3 -- seconds in which a second press confirms a reset
local STARS = 40 -- faint ones, only to look at

local NAMES = { parry = "Parry", dodge = "Dodge", ailment = "Ailment", mana = "Mana" }

-- Where rune n of a branch stands: cells out from the middle of the sky, cells down in its quarter, and how far its star
-- sits off the middle of its cell (parts of a cell), so the sky looks drawn and not ruled.
local SPOTS = {
	{ out = 0.5, down = 1, dx = 0, dy = 0 },
	{ out = 1.5, down = 0.5, dx = 0.1, dy = 0.08 },
	{ out = 1.5, down = 1.5, dx = -0.06, dy = 0.12 },
	{ out = 2.5, down = 0.5, dx = 0.04, dy = -0.12 },
	{ out = 2.5, down = 1.5, dx = 0.12, dy = -0.08 },
	{ out = 3.5, down = 1, dx = -0.04, dy = 0.14 },
}

type Star = {
	node: Rules.Node,
	button: TextButton,
	disc: Frame,
	rim: UIStroke,
	icon: ImageLabel,
	ring: Frame,
	rays: { Frame },
}
type Link = { from: Rules.Node, to: Rules.Node, line: Frame }

local SkillTree = {}

-- The middle of a rune's cell and of its star, both as parts of the sky. The branches mirror one another.
local function spotOf(node: Rules.Node): (Vector2, Vector2)
	local spot = SPOTS[node.n]
	local quarter = (table.find(Rules.BRANCHES, node.branch) or 1) - 1
	local side = if quarter % 2 == 0 then -1 else 1
	local lower = quarter >= 2
	local cell = Vector2.new(COLUMNS / 2 + side * spot.out, spot.down + if lower then ROWS / 2 else 0)
	local off = Vector2.new(side * spot.dx, if lower then -spot.dy else spot.dy)
	local whole = Vector2.new(COLUMNS, ROWS)
	return cell / whole, (cell + off) / whole
end

local function round(parent: Instance): Frame
	local frame = Instance.new("Frame")
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.BorderSizePixel = 0
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = frame
	frame.Parent = parent
	return frame
end

local function newStar(sky: Frame, node: Rules.Node): Star
	local cell, at = spotOf(node)
	local button = Instance.new("TextButton")
	button.Name = node.id
	button.AnchorPoint = Vector2.new(0.5, 0.5)
	button.BackgroundTransparency = 1
	button.Position = UDim2.fromScale(cell.X, cell.Y)
	button.Size = UDim2.fromScale(1 / COLUMNS, 1 / ROWS)
	button.Text = ""
	local middle = UDim2.fromScale(0.5 + (at.X - cell.X) * COLUMNS, 0.5 + (at.Y - cell.Y) * ROWS)

	local rays = {}
	for _ = 1, 2 do
		local ray = Instance.new("Frame")
		ray.AnchorPoint = Vector2.new(0.5, 0.5)
		ray.BackgroundColor3 = Theme.GOLD
		ray.BorderSizePixel = 0
		ray.Position = middle
		ray.Parent = button
		table.insert(rays, ray)
	end
	local ring = round(button)
	ring.BackgroundTransparency = 1
	ring.Position = middle
	Theme.stroke(ring, Theme.TEXT, 2, 0)
	local disc = round(button)
	disc.Position = middle
	local rim = Theme.stroke(disc, Theme.PARCHMENT, 2, 0)
	local icon = Icons.image(disc, "", Theme.PARCHMENT)
	icon.Size = UDim2.fromScale(0.62, 0.62)
	if node.branch == "dodge" then
		Icons.setHud(icon, "Dash")
	else
		Icons.setBag(
			icon,
			if node.branch == "parry" then "OffHand" elseif node.branch == "ailment" then "Fireball" else "Mana"
		)
	end
	button.Parent = sky
	return { node = node, button = button, disc = disc, rim = rim, icon = icon, ring = ring, rays = rays }
end

-- Three shapes, so the colours are not needed to tell them apart: a small dot no line leads to yet, a dark disc with a
-- light rim that can be taken, and a full gold star with rays that is taken.
local function paint(star: Star, size: number, reached: boolean, taken: boolean)
	local across = if taken or reached then size else 10
	star.disc.Size = UDim2.fromOffset(across, across)
	star.disc.BackgroundColor3 = if taken then Theme.GOLD elseif reached then Theme.GLASS_LIFT else Theme.MUTED
	star.rim.Enabled = reached and not taken
	star.icon.Visible = taken or reached
	star.icon.ImageColor3 = if taken then Theme.INK else Theme.PARCHMENT
	star.ring.Size = UDim2.fromOffset(size + 8, size + 8)
	for i, ray in star.rays do
		ray.Visible = taken
		ray.Size = if i == 1 then UDim2.fromOffset(size * 1.45, 2) else UDim2.fromOffset(2, size * 1.45)
	end
end

local function setEnabled(button: TextButton, on: boolean)
	button.Active = on
	button.AutoButtonColor = on
	button.TextTransparency = if on then 0 else 0.55
end

-- Builds the page. `entries` gives the Memory Book's entries, from which the points are counted.
function SkillTree.build(body: Frame, ctx: Ui.Ctx, entries: () -> { { id: string } }): Ui.Tab
	local player = Players.LocalPlayer
	local root = Theme.panel(body, "Runes")
	root.BackgroundTransparency = 0 -- night, not glass: the paper behind would shine through
	root.Size = UDim2.fromScale(1, 1)
	root.Visible = false

	local scroll = Instance.new("ScrollingFrame")
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.CanvasSize = UDim2.fromOffset(SKY_MIN.X, SKY_MIN.Y)
	scroll.ScrollBarThickness = 4
	scroll.Selectable = false
	scroll.Parent = root
	local sky = Instance.new("Frame")
	sky.BackgroundTransparency = 1
	sky.Size = UDim2.fromScale(1, 1)
	sky.Parent = scroll

	local dice = Random.new(7) -- the same sky every time
	for _ = 1, STARS do
		local dot = round(sky)
		dot.BackgroundColor3 = Theme.TEXT
		dot.BackgroundTransparency = dice:NextNumber(0.45, 0.8)
		dot.Position = UDim2.fromScale(dice:NextNumber(0.01, 0.99), dice:NextNumber(0.02, 0.98))
		local across = dice:NextInteger(1, 3)
		dot.Size = UDim2.fromOffset(across, across)
	end
	local links: { Link } = {}
	for _, node in Rules.NODES do
		for _, id in node.needs do
			local line = Instance.new("Frame")
			line.AnchorPoint = Vector2.new(0.5, 0.5)
			line.BorderSizePixel = 0
			line.Parent = sky
			table.insert(links, { from = Rules.BY_ID[id], to = node, line = line })
		end
	end
	local stars: { Star } = {}
	local titles: { [string]: TextLabel } = {}
	for _, node in Rules.NODES do
		table.insert(stars, newStar(sky, node))
		if node.n == 1 then
			local title = Theme.label(sky, NAMES[node.branch], { size = 12, alignX = Enum.TextXAlignment.Center })
			title.AnchorPoint = Vector2.new(0.5, 1)
			title.Size = UDim2.fromOffset(72, 16)
			title.TextWrapped = false
			titles[node.id] = title
		end
	end

	local info = Instance.new("Frame")
	info.AnchorPoint = Vector2.new(1, 0)
	info.BackgroundColor3 = Theme.GLASS_LIFT
	info.BorderSizePixel = 0
	info.Position = UDim2.fromScale(1, 0)
	info.Parent = root
	Theme.corner(info)
	local function text(top: number, size: number, title: boolean?, color: Color3?): TextLabel
		local label =
			Theme.label(info, "", { size = size, title = title, color = color, alignY = Enum.TextYAlignment.Top })
		label.Position = UDim2.fromOffset(8, top)
		return label
	end
	local points = text(6, 14, true, Theme.TAN_LIGHT)
	points.Size = UDim2.new(1, -16, 0, 16)
	local name = text(24, 16, true)
	name.Size = UDim2.new(1, -16, 0, 18)
	local effect = text(44, 14)
	effect.Size = UDim2.new(1, -16, 1, -44 - 84)
	local status = text(0, 12, false, Theme.MUTED)
	status.AnchorPoint = Vector2.new(0, 1)
	status.Position = UDim2.new(0, 8, 1, -54)
	status.Size = UDim2.new(1, -16, 0, 30)
	status.TextYAlignment = Enum.TextYAlignment.Bottom
	local function wideButton(x: number): TextButton
		local button = Theme.button(info, "", 14)
		button.AnchorPoint = Vector2.new(x, 1)
		button.Position = UDim2.new(x, if x == 0 then 6 else -6, 1, -6)
		button.Size = UDim2.new(0.5, -9, 0, 44)
		return button
	end
	local take = wideButton(0)
	local reset = wideButton(1)

	local selected: string? = nil
	local shown: { string }? = nil -- the taken runes on the screen, to tell which one is new
	local armed: thread? = nil -- running while the reset waits for its second press
	local canTake, canReset = false, false

	local function refresh()
		local phone = ctx.phone()
		local size = if phone then 30 else 44
		local side = if phone then 162 else 240
		scroll.Size = UDim2.new(1, -side, 1, 0)
		info.Size = UDim2.new(0, side, 1, 0)
		Theme.resize(effect, if phone then 12 else 16)
		Theme.resize(status, if phone then 12 else 14)

		local raw = player:GetAttribute("SkillNodes")
		local taken = if type(raw) == "string" and raw ~= "" then string.split(raw, ",") else {}
		local earned, hint = Rules.earned(entries())
		local left = math.max(earned - #taken, 0)
		local fighting = player:GetAttribute("InFight") == true

		for _, star in stars do
			local id = star.node.id
			local has = table.find(taken, id) ~= nil
			paint(star, size, Rules.reached(taken, star.node), has)
			star.ring.Visible = id == selected or star.button.GuiState == Enum.GuiState.Hover
			if has and shown and not table.find(shown, id) then
				Sounds.play("LanternLight")
				if not GuiService.ReducedMotionEnabled then
					local scale = Instance.new("UIScale")
					scale.Scale = 1.5
					scale.Parent = star.disc
					local settle = TweenService:Create(scale, Theme.MOTION.settle, { Scale = 1 })
					settle.Completed:Once(function()
						scale:Destroy()
					end)
					settle:Play()
				end
			end
			if titles[id] then
				local _, at = spotOf(star.node)
				titles[id].Position = UDim2.new(at.X, 0, at.Y, -size / 2 - 3)
			end
		end
		shown = if type(raw) == "string" then taken else nil -- a save that has just loaded is not new
		for _, link in links do
			local _, a = spotOf(link.from)
			local _, b = spotOf(link.to)
			local way = (b - a) * sky.AbsoluteSize
			local lit = table.find(taken, link.from.id) ~= nil and table.find(taken, link.to.id) ~= nil
			link.line.BackgroundColor3 = if lit then Theme.GOLD else Theme.EDGE
			link.line.BackgroundTransparency = if lit then 0 else 0.45
			link.line.Position = UDim2.fromScale((a.X + b.X) / 2, (a.Y + b.Y) / 2)
			link.line.Rotation = math.deg(math.atan2(way.Y, way.X))
			link.line.Size = UDim2.fromOffset(math.max(way.Magnitude - size - 4, 0), if lit then 3 else 1) -- rim to rim
		end

		local node = if selected then Rules.BY_ID[selected] else nil
		local refusal = if node then Rules.refusal(taken, earned, node.id) else nil
		canTake = type(raw) == "string" and node ~= nil and refusal == nil and not fighting
		points.Text = `Points {left}   Runes {#taken}/{Rules.MAX_TAKEN}`
		name.Text = if node then node.name else "Runes"
		effect.Text = if node
			then node.text
			elseif hint then `Press a rune to read it. Next point: {hint}.`
			else "Press a rune to read it."
		status.Text = if type(raw) ~= "string"
			then "Your save is still loading."
			elseif fighting then "Not while you are fighting."
			elseif node then refusal or "Ready to take."
			else ""
		take.Text = "Take"
		setEnabled(take, canTake)

		local price = Rules.resetPrice(player:GetAttribute("SkillResetFree") ~= true)
		local gold = player:GetAttribute("Gold")
		canReset = #taken > 0 and not fighting and type(gold) == "number" and gold >= price
		reset.Text = `{if armed then "Sure?" else "Reset"}\n{if price == 0 then "free" else `{price} gold`}`
		setEnabled(reset, canReset)
	end

	for _, star in stars do
		star.button:GetPropertyChangedSignal("GuiState"):Connect(function()
			star.ring.Visible = star.node.id == selected or star.button.GuiState == Enum.GuiState.Hover
		end)
		star.button.Activated:Connect(function()
			Sounds.play("UiClick")
			selected = if selected == star.node.id then nil else star.node.id
			refresh()
			if canTake and UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
				GuiService.SelectedObject = take -- one press more takes it
			end
		end)
	end
	take.Activated:Connect(function()
		if canTake and selected then
			Net.fireServer("SkillTree.Take", selected)
		end
	end)
	reset.Activated:Connect(function()
		if armed then
			task.cancel(armed)
			armed = nil
			if canReset then
				Net.fireServer("SkillTree.Reset")
			end
		elseif canReset then
			armed = task.delay(SURE_TIME, function()
				armed = nil
				refresh()
			end)
		end
		refresh()
	end)

	local function refreshOpen()
		if ctx.open() and root.Visible then
			refresh()
		end
	end
	for _, attribute in { "SkillNodes", "SkillResetFree", "InFight", "Gold" } do
		player:GetAttributeChangedSignal(attribute):Connect(refreshOpen)
	end
	sky:GetPropertyChangedSignal("AbsoluteSize"):Connect(refreshOpen)
	return { root = root, update = refreshOpen }
end

return SkillTree
