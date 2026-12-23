--!strict
-- The tome menu, on every join (docs/MVP-SPEC.md "Tome menu"): the closed book on its desk (TomeSet), then the open
-- book as flat pages, so text stays sharp and buttons work on touch. Owns the page turns, the way into the world and
-- the clean-up of everything the menu made.
local ContentProvider = game:GetService("ContentProvider")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Looks = require(ReplicatedStorage.Shared.Looks)
local HeroSpread = require(script.Parent.HeroSpread)
local MapArt = require(script.Parent.Parent.Parent.MapArt)
local MenuSpread = require(script.Parent.MenuSpread)
local Page = require(script.Parent.Page)
local SettingsPanel = require(script.Parent.Parent.SettingsPanel)
local Sounds = require(script.Parent.Parent.Parent.Sounds)
local Theme = require(script.Parent.Parent.Parent.Theme)
local TomeArt = require(script.Parent.TomeArt)
local TomeSet = require(script.Parent.TomeSet)

local ORDER = 60 -- above every game screen; Settings (70) opens over it, the way in (80) covers both
-- Seconds to wait for the save before the menu goes on without it. Above the server's own 90 s limit (PlayerData's
-- LOAD_TIMEOUT), which kicks: a returning player never gets the new-player menu, and a broken server traps nobody.
local LOAD_LIMIT = 100
local TURN_SECONDS = 0.26 -- half a page turn
local BREATH_SECONDS = 0.14 -- the book draws back before it pulls the player in
local PULL_SECONDS = 0.95
local HOLD_SECONDS = 0.35 -- inside the picture, before the flash
local FADE_SECONDS = 0.3
local SCRAPS = 34 -- bits of paper, leaves and light pulled in with the player
local BOOK_HEIGHT = 720 -- px of screen the book is laid out for; other screens scale it
local PHONE_HEIGHT = 520 -- px; a lower screen keeps its text at full size
local COMPACT_HEIGHT = 600 -- px; a lower book uses the phone layout
local FLASH = Color3.fromRGB(255, 246, 222)

local SPREADS: { [string]: (Frame, Frame, Page.Context) -> () } = { Menu = MenuSpread, Hero = HeroSpread }

local TomeMenu = {}

-- Hides every other enabled ScreenGui and any made while the menu is up; returns the function that shows them again.
local function hideOthers(keep: { Instance }): () -> ()
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	local hidden: { ScreenGui } = {}
	local function hide(child: Instance)
		if child:IsA("ScreenGui") and child.Enabled and child.Name ~= "Settings" and not table.find(keep, child) then
			child.Enabled = false
			table.insert(hidden, child)
		end
	end
	for _, child in playerGui:GetChildren() do
		hide(child)
	end
	-- Deferred: a screen is parented before its owner turns it off, and one hidden in between would open with the game.
	local conn: RBXScriptConnection
	conn = playerGui.ChildAdded:Connect(function(child)
		task.defer(function()
			if conn.Connected then
				hide(child)
			end
		end)
	end)
	return function()
		conn:Disconnect()
		for _, gui in hidden do
			if gui.Parent == playerGui then
				gui.Enabled = true
			end
		end
	end
end

-- A sheet of the book (side 0 = left, 1 = right) with its two vines, which layout() sizes.
local function makeSheet(book: Frame, side: number, vines: { ImageLabel }): ImageLabel
	local sheet = TomeArt.picture(book, TomeArt.PAGE)
	sheet.AnchorPoint = Vector2.new(1 - side, 0)
	sheet.Position = UDim2.fromScale(if side == 0 then 0.494 else 0.506, 0.011)
	sheet.Size = UDim2.fromScale(0.473, 0.955)
	sheet.ZIndex = 2
	sheet:SetAttribute("Paper", true)
	if side == 1 then
		sheet.ImageRectOffset = Vector2.new(TomeArt.PAGE_SIZE.X, 0)
		sheet.ImageRectSize = Vector2.new(-TomeArt.PAGE_SIZE.X, TomeArt.PAGE_SIZE.Y)
	end
	for y = 0, 1 do
		local vine = TomeArt.sprite(sheet, "vine", side == 1, y == 1)
		vine.AnchorPoint = Vector2.new(side, y)
		vine.Position = UDim2.fromScale(side, y)
		vine.ZIndex = 3
		table.insert(vines, vine)
	end
	return sheet
end

-- The cloth, the gold corners, the paper block under the pages and the rings on the spine.
local function makeBinding(book: Frame, corners: { ImageLabel })
	local function strip(name: string, color: Color3, position: UDim2, size: UDim2)
		local frame = Instance.new("Frame")
		frame.Name = name
		frame.AnchorPoint = Vector2.new(0.5, 0.5)
		frame.BackgroundColor3 = color
		frame.BorderSizePixel = 0
		frame.Position = position
		frame.Size = size
		frame.Parent = book
	end
	strip("Block", TomeArt.PAPER:Lerp(Theme.INK, 0.35), UDim2.fromScale(0.5, 0.5), UDim2.fromScale(0.952, 0.955))
	strip("Spine", TomeArt.CLOTH:Lerp(Theme.INK, 0.6), UDim2.fromScale(0.5, 0.5), UDim2.fromScale(0.014, 1))
	for _, y in { 0.05, 0.075, 0.925, 0.95 } do
		strip("Ring", TomeArt.LINE, UDim2.fromScale(0.5, y), UDim2.new(0.014, 2, 0, 3))
	end
	for x = 0, 1 do
		for y = 0, 1 do
			local corner = TomeArt.sprite(book, "corner", x == 1, y == 1)
			corner.AnchorPoint = Vector2.new(x, y)
			corner.Position = UDim2.fromScale(x, y)
			table.insert(corners, corner)
		end
	end
end

-- Paper, leaves and streaks of light spiral into the picture. Returns the function that clears them.
local function pullIn(over: ScreenGui, portal: GuiObject, seconds: number): () -> ()
	local folder = Instance.new("Folder")
	folder.Name = "Pull"
	folder.Parent = over
	local rng = Random.new()
	local reach = over.AbsoluteSize.Magnitude * 0.5
	local bits: { { item: GuiObject, angle: number, reach: number, size: number, delay: number, streak: boolean } } = {}
	for i = 1, SCRAPS do
		local streak = i % 4 == 0
		local item: GuiObject
		if streak then
			local line = Instance.new("Frame")
			line.BackgroundColor3 = FLASH
			line.BorderSizePixel = 0
			line.Parent = folder
			item = line
		else
			item = TomeArt.sprite(folder, ({ "scrap", "leaf", "curl" })[i % 4])
		end
		item.AnchorPoint = Vector2.new(0.5, 0.5)
		item.Visible = false
		table.insert(bits, {
			item = item,
			angle = rng:NextNumber(0, math.pi * 2),
			reach = reach * rng:NextNumber(0.55, 1.05),
			size = reach * rng:NextNumber(0.03, 0.075),
			delay = rng:NextNumber(0, 0.4),
			streak = streak,
		})
	end
	local start = os.clock()
	local loop = RunService.RenderStepped:Connect(function()
		local middle = portal.AbsolutePosition + portal.AbsoluteSize / 2 - over.AbsolutePosition
		local now = (os.clock() - start) / seconds
		for _, bit in bits do
			local t = math.clamp((now - bit.delay) / (1 - bit.delay), 0, 1)
			local item = bit.item
			item.Visible = t > 0 and t < 1
			local distance = bit.reach * (1 - t * t)
			local angle = bit.angle + t * t * 2.2
			item.Position =
				UDim2.fromOffset(middle.X + math.cos(angle) * distance, middle.Y + math.sin(angle) * distance)
			local clear = math.max(1 - t * 5, 0)
			if bit.streak then
				item.Rotation = math.deg(angle)
				item.Size = UDim2.fromOffset(bit.size * (1 + t * 3), 2)
				item.BackgroundTransparency = math.max(clear, 0.35)
			else
				item.Rotation = math.deg(bit.angle) + t * 400
				local size = bit.size * (1.1 - t * 0.8);
				(item :: ImageLabel).ImageTransparency = clear
				item.Size = UDim2.fromOffset(size, size)
			end
		end
	end)
	return function()
		loop:Disconnect()
		folder:Destroy()
	end
end

-- Shows the menu and yields until the player is in the world. `handover` runs once, behind a dark screen: it gives the
-- camera and controls back. It always runs, and everything is always cleaned up, even if the menu breaks.
function TomeMenu.show(handover: () -> ())
	local player = Players.LocalPlayer
	local still = GuiService.ReducedMotionEnabled
	local undo: { () -> () } = {}
	local entered = Instance.new("BindableEvent")
	local over = false -- the way in has started, or the menu is gone

	local veilGui = Theme.screen("TomeVeil", ORDER + 20)
	veilGui.ScreenInsets = Enum.ScreenInsets.None
	local veil = Instance.new("Frame")
	veil.Name = "Veil"
	veil.BackgroundColor3 = Theme.INK
	veil.BackgroundTransparency = 0
	veil.BorderSizePixel = 0
	veil.Size = UDim2.fromScale(1, 1)
	veil.ZIndex = 10
	veil.Parent = veilGui
	local function fadeVeil(to: number, seconds: number)
		TweenService:Create(veil, TweenInfo.new(seconds), { BackgroundTransparency = to }):Play()
	end

	local ok, err = pcall(function()
		local screen = Theme.screen("Tome", ORDER)
		screen.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
		screen.ClipToDeviceSafeArea = false -- the picture fills the whole screen on the way in
		table.insert(undo, function()
			screen:Destroy()
		end)
		table.insert(undo, hideOthers({ screen, veilGui }))
		local set = TomeSet.new()
		table.insert(undo, set.destroy)
		task.spawn(function()
			ContentProvider:PreloadAsync({
				TomeArt.COVER,
				TomeArt.PAGE,
				TomeArt.SHEET,
				TomeArt.PLATE,
				TomeArt.TORN,
				MapArt.SPRITE,
			})
		end)
		fadeVeil(1, 0.6)

		-- The closed book. The cover's button follows the book on screen.
		local cover = Instance.new("TextButton")
		cover.Name = "Cover"
		cover.BackgroundTransparency = 1
		cover.Text = ""
		cover.Parent = screen
		local hint = Theme.label(
			screen,
			if UserInputService.PreferredInput == Enum.PreferredInput.Touch
				then "Tap the book to open it"
				else "Click the book to open it",
			{ size = 20, title = true, color = Theme.PARCHMENT, alignX = Enum.TextXAlignment.Center }
		)
		hint.AnchorPoint = Vector2.new(0.5, 0)
		hint.FontFace = Page.ITALIC
		hint.Size = UDim2.new(1, -40, 0, 28)
		local function placeCover()
			local at, size = set.bookRect()
			cover.Position = UDim2.fromOffset(at.X, at.Y)
			cover.Size = UDim2.fromOffset(size.X, size.Y)
			local under = math.min(at.Y + size.Y + 6, screen.AbsoluteSize.Y - 30)
			hint.Position = UDim2.fromOffset(at.X + size.X / 2, under)
		end
		local following = RunService.RenderStepped:Connect(placeCover)
		table.insert(undo, function()
			following:Disconnect()
		end)
		cover.MouseEnter:Connect(function()
			set.hover(true)
		end)
		cover.MouseLeave:Connect(function()
			set.hover(false)
		end)
		cover.SelectionGained:Connect(function()
			set.hover(true)
		end)
		Page.focus(cover)
		cover.Activated:Wait()
		following:Disconnect()
		cover:Destroy()
		hint:Destroy()
		set.hover(false)
		set.open()

		-- The open book.
		local shade = Instance.new("Frame")
		shade.Name = "Shade"
		shade.BackgroundColor3 = Theme.INK
		shade.BackgroundTransparency = 0.75
		shade.BorderSizePixel = 0
		shade.Position = UDim2.fromScale(-0.5, -0.5)
		shade.Size = UDim2.fromScale(2, 2)
		shade.Parent = screen
		local book = Instance.new("Frame")
		book.Name = "Book"
		book.AnchorPoint = Vector2.new(0.5, 0.5)
		book.BackgroundColor3 = TomeArt.CLOTH
		book.BorderSizePixel = 0
		book.Position = UDim2.fromScale(0.5, 0.5)
		book.SelectionGroup = true
		book.SelectionBehaviorUp = Enum.SelectionBehavior.Stop
		book.SelectionBehaviorDown = Enum.SelectionBehavior.Stop
		book.SelectionBehaviorLeft = Enum.SelectionBehavior.Stop
		book.SelectionBehaviorRight = Enum.SelectionBehavior.Stop
		Theme.corner(book, 8)
		Theme.stroke(book, TomeArt.CLOTH:Lerp(Theme.INK, 0.5), 2, 0)
		local scale = Instance.new("UIScale")
		scale.Parent = book
		book.Parent = screen
		local vines: { ImageLabel } = {}
		local corners: { ImageLabel } = {}
		makeBinding(book, corners)
		local function page(side: number): Frame
			local content = Page.box(makeSheet(book, side, vines), "Content", UDim2.fromScale(0.87, 0.89))
			content.AnchorPoint = Vector2.new(0.5, 0.5)
			content.Position = UDim2.fromScale(0.5, 0.5)
			return content
		end
		local left, right = page(0), page(1)
		-- The page in the air during a turn, one per side. The plate is always on the back of the right one.
		local leaves = { [0] = makeSheet(book, 0, vines), [1] = makeSheet(book, 1, vines) }
		for _, leaf in leaves do
			leaf.Name = "Leaf"
			leaf.Active = true
			leaf.Visible = false
			leaf.ZIndex = 20
		end
		local drawing = TomeArt.picture(leaves[1], TomeArt.PLATE)
		drawing.AnchorPoint = Vector2.new(0.5, 0.5)
		drawing.Position = UDim2.fromScale(0.5, 0.5)
		drawing.Size = UDim2.fromScale(0.8, 0.76)

		local fit = 1
		local function layout(): boolean
			local area = screen.AbsoluteSize
			fit = if area.Y < PHONE_HEIGHT then 1 else area.Y / BOOK_HEIGHT
			local height = area.Y / fit * 0.95
			local width = math.min(area.X / fit * 0.97, height * (if height < COMPACT_HEIGHT then 2.1 else 1.55))
			height = math.min(height, width / 1.2)
			local compact = height < COMPACT_HEIGHT
			book.Size = UDim2.fromOffset(width, height)
			scale.Scale = fit
			local vine = if compact then 0.17 else 0.27
			for _, item in vines do
				item.Size = UDim2.fromScale(vine, vine * (width * 0.473) / (height * 0.955))
			end
			for _, item in corners do
				item.Size = UDim2.fromOffset(height * 0.1, height * 0.1)
			end
			return compact
		end

		local closers: { () -> () } = {}
		local function closeSpread()
			for _, fn in closers do
				fn()
			end
			table.clear(closers)
		end
		table.insert(undo, closeSpread)

		local state: Page.State = {
			look = Page.look({}),
			picks = {},
			kind = "skin",
			tab = "Appearance",
			loaded = player:GetAttribute("IntroSeen") ~= nil,
		}
		local shown = "Menu"
		local turning = false
		local ctx: Page.Context

		local function build()
			closeSpread()
			state.look = Page.look(state.picks)
			left:ClearAllChildren()
			right:ClearAllChildren()
			SPREADS[shown](left, right, ctx)
		end

		local function turn(spread: string, back: boolean)
			if turning or over then
				return
			end
			turning = true
			SettingsPanel.close()
			shown = spread
			Sounds.play("PageTurn", nil, 0.6)
			if still then
				build()
				turning = false
				return
			end
			-- The ink goes, a sheet lifts off one side, shrinks to the spine, then lays itself down on the other.
			closeSpread()
			left:ClearAllChildren()
			right:ClearAllChildren()
			local function half(side: number, falling: boolean)
				local leaf = leaves[side]
				local flat = { Size = UDim2.fromScale(0.473, 0.955), Rotation = 0, ImageColor3 = Color3.new(1, 1, 1) }
				local up = {
					Size = UDim2.fromScale(0, 0.975),
					Rotation = if side == 0 then 3.5 else -3.5,
					ImageColor3 = Color3.fromRGB(170, 160, 145),
				}
				local first, last = if falling then up else flat, if falling then flat else up
				for key, value in first :: any do
					(leaf :: any)[key] = value
				end
				leaf.Visible = true
				local tween = TweenService:Create(
					leaf,
					TweenInfo.new(
						TURN_SECONDS,
						Enum.EasingStyle.Sine,
						if falling then Enum.EasingDirection.Out else Enum.EasingDirection.In
					),
					last
				)
				tween:Play()
				tween.Completed:Wait()
			end
			half(if back then 0 else 1, false)
			leaves[if back then 0 else 1].Visible = false
			half(if back then 1 else 0, true)
			if not over then
				build()
			end
			leaves[0].Visible = false
			leaves[1].Visible = false
			turning = false
		end

		-- Pulls the player into the book: a ring of light on the pressed button, then the whole book rushes up until the
		-- picture is the screen, with loose paper spiralling in, and a flash hands over to the world.
		local function enter(portal: Frame, push: ((number) -> ())?, from: GuiObject)
			if over or turning then
				return
			end
			over = true
			SettingsPanel.close()
			GuiService.SelectedObject = nil
			book.Interactable = false
			if still then
				fadeVeil(0, FADE_SECONDS)
				task.wait(FADE_SECONDS)
				entered:Fire()
				return
			end
			local ring = TomeArt.sprite(veilGui, "ring")
			ring.AnchorPoint = Vector2.new(0.5, 0.5)
			local at = from.AbsolutePosition + from.AbsoluteSize / 2 - veilGui.AbsolutePosition
			ring.Position = UDim2.fromOffset(at.X, at.Y)
			ring.Size = UDim2.fromOffset(50 * fit, 50 * fit)
			TweenService:Create(
				ring,
				TweenInfo.new(0.4, Enum.EasingStyle.Quad),
				{ Size = UDim2.fromOffset(120 * fit, 120 * fit), ImageTransparency = 1 }
			):Play()
			Sounds.play("PaperRustle", nil, 0.6)
			TweenService:Create(scale, TweenInfo.new(BREATH_SECONDS, Enum.EasingStyle.Quad), { Scale = fit * 0.97 })
				:Play()
			task.wait(BREATH_SECONDS)

			left.Visible = false
			(from.Parent :: GuiObject).Visible = false -- on phones the buttons sit under the portal
			Sounds.play("Whoosh", nil, 0.7)
			if push then
				push(PULL_SECONDS + HOLD_SECONDS)
			end
			local clear = pullIn(veilGui, portal, PULL_SECONDS)
			local full = veilGui.AbsoluteSize
			local size = portal.AbsoluteSize
			local middle = book.AbsolutePosition + book.AbsoluteSize / 2
			local offset = portal.AbsolutePosition + size / 2 - middle
			local grow = math.max(full.X / size.X, full.Y / size.Y) * 1.08
			local goal = veilGui.AbsolutePosition + full / 2 - offset * grow - screen.AbsolutePosition
			local rush = TweenInfo.new(PULL_SECONDS, Enum.EasingStyle.Quart, Enum.EasingDirection.In)
			TweenService:Create(scale, rush, { Scale = scale.Scale * grow }):Play()
			TweenService:Create(book, rush, { Position = UDim2.fromOffset(goal.X, goal.Y) }):Play()
			task.wait(PULL_SECONDS)
			clear()
			ring:Destroy()
			task.wait(HOLD_SECONDS)
			veil.BackgroundColor3 = FLASH
			fadeVeil(0, 0.16)
			task.wait(0.18)
			TweenService:Create(veil, TweenInfo.new(FADE_SECONDS), { BackgroundColor3 = Theme.INK }):Play()
			task.wait(FADE_SECONDS)
			entered:Fire()
		end

		ctx = {
			state = state,
			compact = layout(),
			turn = turn,
			enter = enter,
			onClose = function(fn)
				table.insert(closers, fn)
			end,
		}
		-- The save arrived, on time or after the wait was over (or the wait ended): shows the open spread again with it.
		-- Its attributes come one by one, so one rebuild follows them all. A page turn builds the spread itself.
		local queued = false
		local function refresh()
			if queued then
				return
			end
			queued = true
			task.defer(function()
				queued = false
				if not over and not turning then
					build()
				end
			end)
		end
		local connections = {
			player:GetAttributeChangedSignal("IntroSeen"):Connect(function()
				state.loaded = true
				refresh()
			end),
			screen:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
				if over then
					return
				end
				local compact = layout()
				if compact ~= ctx.compact then
					ctx.compact = compact
					build()
				end
			end),
		}
		for _, kind in Looks.KINDS do
			table.insert(connections, player:GetAttributeChangedSignal(`Look_{kind}`):Connect(refresh))
		end
		table.insert(undo, function()
			for _, connection in connections do
				connection:Disconnect()
			end
		end)
		task.delay(LOAD_LIMIT, function()
			if not over and not state.loaded then
				state.loaded = true
				refresh()
			end
		end)
		build()
		if not still then
			scale.Scale = fit * 0.86
			TweenService:Create(scale, TweenInfo.new(0.3, Enum.EasingStyle.Quad), { Scale = fit }):Play()
		end
		entered.Event:Wait()
	end)
	if not ok then
		warn(`[TomeMenu] {err}`)
	end

	over = true
	veil.BackgroundColor3 = Theme.INK
	veil.BackgroundTransparency = 0
	pcall(SettingsPanel.close)
	for i = #undo, 1, -1 do
		local undone, why = pcall(function()
			undo[i]()
			return nil
		end)
		if not undone then
			warn(`[TomeMenu] {why}`)
		end
	end
	entered:Destroy()
	GuiService.SelectedObject = nil
	pcall(handover)
	task.wait(0.3) -- the game camera settles behind the dark
	fadeVeil(1, 0.7)
	task.delay(0.8, function()
		veilGui:Destroy()
	end)
end

return TomeMenu
