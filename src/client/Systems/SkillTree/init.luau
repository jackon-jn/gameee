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
local ANSWER_TIME = 2 -- seconds the server has to take a rune before the screen says it did not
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

-- Every rune has a picture of its own: a cell of the Bag's sheet, a cell of the HUD's, or a whole image.
local ART: { [string]: { bag: string?, hud: string?, image: string? } } = {
	parry_1 = { bag = "Stamina" },
	parry_2 = { bag = "Blade" },
	parry_3 = { bag = "OffHand" },
	parry_4 = { bag = "Lock" },
	parry_5 = { bag = "Health" },
	parry_6 = { bag = "Defense" }, -- a bolt thrown off a shield
	dodge_1 = { hud = "Dash" },
	dodge_2 = { bag = "Legs" },
	dodge_3 = { bag = "SwiftTonic" },
	dodge_4 = { bag = "WildHerb" },
	dodge_5 = { bag = "Speed" },
	dodge_6 = { bag = "Blink" },
	ailment_1 = { hud = "Wave" },
	ailment_2 = { bag = "Fireball" },
	ailment_3 = { bag = "Glowcap" },
	ailment_4 = { bag = "Emberroot" }, -- spreading roots
	ailment_5 = { image = Icons.CHAPTER.Blood },
	ailment_6 = { bag = "Attack" },
	mana_1 = { bag = "Mana" },
	mana_2 = { image = Icons.BOOK },
	mana_3 = { hud = "Scroll" },
	mana_4 = { image = Icons.CHAPTER["The Unwritten"] },
	mana_5 = { bag = "Chest" },
	mana_6 = { bag = "Starglass" },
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

local function isTip(node: Rules.Node): boolean
	return node.n == #SPOTS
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
	local art = ART[node.id]
	local icon = Icons.image(disc, art.image or "", Theme.PARCHMENT)
	icon.Size = UDim2.fromScale(0.62, 0.62)
	if art.hud then
		Icons.setHud(icon, art.hud)
	elseif art.bag then
		Icons.setBag(icon, art.bag)
	end
	if isTip(node) then -- the end of a branch is a diamond, not a disc
		(disc:FindFirstChildOfClass("UICorner") :: UICorner):Destroy()
		disc.Rotation = 45
		icon.Rotation = -45
	end
	if node.number then -- a small plus on the edge
		local plus = round(disc)
		plus.BackgroundColor3 = Theme.PARCHMENT
		plus.Position = UDim2.fromScale(0.86, 0.86)
		plus.Size = UDim2.fromOffset(14, 14)
		local sign =
			Theme.label(plus, "+", { size = 12, bold = true, color = Theme.INK, alignX = Enum.TextXAlignment.Center })
		sign.Size = UDim2.fromScale(1, 1)
	end
	button.Parent = sky
	return { node = node, button = button, disc = disc, rim = rim, icon = icon, ring = ring, rays = rays }
end

-- Three looks, so the colours are not needed to tell them apart: an empty thin outline that cannot be taken (no line leads
-- to it yet, or the tree is full), a dark disc with a thick light rim that can, and a full gold star with rays that is.
local function paint(star: Star, size: number, reached: boolean, taken: boolean)
	local across = if isTip(star.node) then size * 0.85 else size -- a diamond's corners stand out as far as the ring
	star.disc.Size = UDim2.fromOffset(across, across)
	star.disc.BackgroundColor3 = if taken then Theme.GOLD else Theme.GLASS_LIFT
	star.disc.BackgroundTransparency = if taken or reached then 0 else 1
	star.rim.Enabled = not taken
	star.rim.Thickness = if reached then 2 else 1
	star.rim.Transparency = if reached then 0 else 0.6
	star.icon.ImageColor3 = if taken then Theme.INK else Theme.PARCHMENT
	star.icon.ImageTransparency = if taken or reached then 0 else 0.5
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
	local asked: thread? = nil -- running while a take waits for the server
	local refused: string? = nil -- the rune the server did not take
	local canTake, canReset = false, false

	-- The white ring: the rune that is read, and the one the pointer or a gamepad's selection rests on.
	local function showRing(star: Star)
		star.ring.Visible = star.node.id == selected
			or star.button.GuiState == Enum.GuiState.Hover
			or GuiService.SelectedObject == star.button
	end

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
			paint(star, size, #taken < Rules.MAX_TAKEN and Rules.reached(taken, star.node), has)
			showRing(star)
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
		canTake = type(raw) == "string" and node ~= nil and refusal == nil and not fighting and asked == nil
		points.Text = `Points {left}   Runes {#taken}/{Rules.MAX_TAKEN}`
		name.Text = if node then node.name else "Runes"
		effect.Text = if node
			then node.text
			elseif hint then `Press a rune to read it. Next point: {hint}.`
			else "Press a rune to read it."
		status.Text = if type(raw) ~= "string"
			then "Your save is still loading."
			elseif fighting then "Not while you are fighting."
			elseif asked then ""
			elseif node and refusal then refusal
			elseif node and refused == node.id then "The server did not take it. Try again."
			elseif node then "Ready to take."
			else "Diamond: branch end.\n+: just a number."
		take.Text = if asked then "Taking..." else "Take"
		setEnabled(take, canTake)

		local price = Rules.resetPrice(player:GetAttribute("SkillResetFree") ~= true)
		local gold = player:GetAttribute("Gold")
		canReset = #taken > 0 and not fighting and type(gold) == "number" and gold >= price
		reset.Text = `{if armed then "Sure?" else "Reset"}\n{if price == 0 then "free" else `{price} gold`}`
		setEnabled(reset, canReset)
	end

	local function refreshOpen()
		if ctx.open() and root.Visible then
			refresh()
		end
	end

	for _, star in stars do
		local function ring()
			showRing(star)
		end
		star.button:GetPropertyChangedSignal("GuiState"):Connect(ring)
		star.button.SelectionGained:Connect(ring)
		star.button.SelectionLost:Connect(ring)
		star.button.Activated:Connect(function()
			Sounds.play("UiClick")
			selected = if selected == star.node.id then nil else star.node.id
			refused = nil
			refresh()
			if canTake and UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
				GuiService.SelectedObject = take -- one press more takes it
			end
		end)
	end
	take.Activated:Connect(function()
		local id = selected
		if canTake and id then
			refused = nil
			asked = task.delay(ANSWER_TIME, function()
				asked, refused = nil, id
				refreshOpen()
			end)
			Net.fireServer("SkillTree.Take", id)
			refresh()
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

	player:GetAttributeChangedSignal("SkillNodes"):Connect(function()
		if asked then -- the server's answer
			task.cancel(asked)
			asked = nil
		end
		refused = nil
		refreshOpen()
	end)
	for _, attribute in { "SkillResetFree", "InFight", "Gold" } do
		player:GetAttributeChangedSignal(attribute):Connect(refreshOpen)
	end
	sky:GetPropertyChangedSignal("AbsoluteSize"):Connect(refreshOpen)

	-- Out of sight, by another ribbon or with the whole book: the next look starts calm. No reset is half pressed, and
	-- a rune taken in the meantime is not celebrated late.
	local function leave()
		if armed then
			task.cancel(armed)
			armed = nil
		end
		shown, refused = nil, nil
	end
	root:GetPropertyChangedSignal("Visible"):Connect(function()
		if not root.Visible then
			leave()
		end
	end)
	SkillTree.closed = leave
	return { root = root, update = refreshOpen }
end

-- The book closed; `build` fills it in.
SkillTree.closed = function() end

return SkillTree
