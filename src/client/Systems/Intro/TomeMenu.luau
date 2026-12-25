--!strict
-- The tome menu, on every join (docs/MVP-SPEC.md "Tome menu"): the closed book on its desk (TomeSet), then the open
-- book as flat pages, so text stays sharp and buttons work on touch. Owns the page turns, the way into the world and
-- the clean-up of everything the menu made.
local ContentProvider = game:GetService("ContentProvider")
local Debris = game:GetService("Debris")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Bloodlines = require(ReplicatedStorage.Shared.Bloodlines)
local Looks = require(ReplicatedStorage.Shared.Looks)
local HeroPanel = require(script.Parent.HeroPanel)
local HeroStage = require(script.Parent.HeroStage)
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
local TURN_SECONDS = 0.35 -- a page turn
local BREATH_SECONDS = 0.14 -- the book draws back before it pulls the player in
local PULL_SECONDS = 0.95
local HOLD_SECONDS = 0.35 -- inside the picture, before the flash
local FADE_SECONDS = 0.3
local HINT_SIZE = 24
local HINT_MARGIN = 18 -- px between the hint and the screen's bottom edge
local HINT_CYCLE = 1.6 -- seconds of one fade-pulse
local HERO_RUSH = 0.55 -- the plate rushes up on the way to the stage
local PANEL_SECONDS = 0.35 -- the hero panel slides in
local SCRAPS = 34 -- bits of paper, leaves and light pulled in with the player
local BOOK_HEIGHT = 720 -- px of screen the book is laid out for; other screens scale it
local PHONE_HEIGHT = 520 -- px; a lower screen keeps its text at full size
local COMPACT_HEIGHT = 600 -- px; a lower book uses the phone layout
local FLASH = Color3.fromRGB(255, 246, 222)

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
			{ size = HINT_SIZE, title = true, color = Theme.PARCHMENT, alignX = Enum.TextXAlignment.Center }
		)
		hint.AnchorPoint = Vector2.new(0.5, 1)
		hint.FontFace = Page.ITALIC
		hint.Size = UDim2.new(1, -40, 0, HINT_SIZE + 8)
		hint.TextStrokeColor3 = Theme.INK
		hint.TextStrokeTransparency = 0.25
		hint.ZIndex = 2
		-- With no room under the book the hint sits on the desk, over a soft dark band.
		local band = Instance.new("Frame")
		band.AnchorPoint = Vector2.new(0.5, 1)
		band.BackgroundColor3 = Theme.INK
		band.BorderSizePixel = 0
		band.Position = UDim2.fromScale(0.5, 1)
		band.Size = UDim2.new(1, 0, 0, 110)
		band.Visible = false
		band.Parent = screen
		local soft = Instance.new("UIGradient")
		soft.Rotation = 90
		soft.Transparency = NumberSequence.new(1, 0.25)
		soft.Parent = band
		local function placeCover()
			local at, size = set.bookRect()
			cover.Position = UDim2.fromOffset(at.X, at.Y)
			cover.Size = UDim2.fromOffset(size.X, size.Y)
			local lowest = screen.AbsoluteSize.Y - HINT_MARGIN - select(2, GuiService:GetGuiInset()).Y
			local under = at.Y + size.Y + 6 + HINT_SIZE + 8
			band.Visible = under > lowest
			hint.Position = UDim2.fromOffset(at.X + size.X / 2, math.min(under, lowest))
			hint.TextTransparency = if still
				then 0.1
				else 0.275 + 0.225 * math.sin(os.clock() * math.pi * 2 / HINT_CYCLE)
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
		TweenService:Create(hint, TweenInfo.new(0.25), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
		TweenService:Create(band, TweenInfo.new(0.25), { BackgroundTransparency = 1 }):Play()
		Debris:AddItem(hint, 0.3)
		Debris:AddItem(band, 0.3)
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
		-- The right page in the air during a turn, with the picture on it.
		local leaf = makeSheet(book, 1, vines)
		leaf.Name = "Leaf"
		leaf.Active = true
		leaf.Visible = false
		leaf.ZIndex = 20
		local drawing = TomeArt.picture(leaf, TomeArt.PLATE)
		drawing.AnchorPoint = Vector2.new(0.5, 0.5)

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
			step = 1,
			loaded = player:GetAttribute("IntroSeen") ~= nil,
		}
		local busy = false -- a flip, hero, leaveHero, enter or begin is running: taps do nothing until it ends
		local stale = false -- something asked for a rebuild while busy
		local refresh: () -> ()
		local ctx: Page.Context
		-- The stage: made by hero(), gone after leaveHero(). The panel is built into `holder`, the book is hidden.
		local stage: HeroStage.Stage? = nil
		local holder: Frame? = nil
		local panelUp = false
		table.insert(undo, function()
			if stage then
				stage.destroy()
				return
			end
			-- HeroStage.new broke half way: what it had set up goes too.
			local broken = workspace:FindFirstChild("HeroStage")
			if broken then
				broken:Destroy()
				RunService:UnbindFromRenderStep("HeroStage")
				workspace.CurrentCamera.FieldOfView = 70
				player:SetAttribute("InStage", nil)
			end
		end)

		local function blood(): Bloodlines.Bloodline?
			return Bloodlines.get(player:GetAttribute("Bloodline"))
		end

		-- The hero panel is laid out for BOOK_HEIGHT px of screen: a taller one enlarges it, as it does the book.
		local function fitPanel(panel: Frame)
			local size = math.max(1, screen.AbsoluteSize.Y / BOOK_HEIGHT)
			ctx.scale = size
			local zoom = panel:FindFirstChildOfClass("UIScale") or Instance.new("UIScale")
			zoom.Scale = size
			zoom.Parent = panel
			panel.Size = UDim2.fromScale(1 / size, 1 / size)
		end

		-- Builds what is open again: the hero panel when the stage is up, else the book's spread.
		local function build()
			stale = false
			closeSpread()
			state.look = Page.look(state.picks)
			if stage then
				if panelUp and holder then
					holder:ClearAllChildren()
					fitPanel(holder)
					stage.show(state.look, blood())
					HeroPanel(holder, ctx, stage)
				end
				return
			end
			left:ClearAllChildren()
			right:ClearAllChildren()
			MenuSpread(left, right, ctx)
		end

		-- Takes the one place in line for a transition; false while another runs or the menu is over.
		local function lock(): boolean
			if busy or over then
				return false
			end
			busy = true
			return true
		end
		local function unlock()
			busy = false
			if stale then
				refresh()
			end
		end

		-- Turns the right page: forward the sheet lifts off the new page to the spine, back it comes down with the picture.
		local function flip(back: boolean, draw: () -> ())
			if not lock() then
				return
			end
			Sounds.play("PageTurn", nil, 0.6)
			if still then
				draw()
				unlock()
				return
			end
			local plate = right:FindFirstChild("Plate") :: Frame?
			if plate and not back then
				-- The sheet carries the picture where it lies on the page.
				local sheet = right.Parent :: GuiObject
				local middle = plate.AbsolutePosition + plate.AbsoluteSize / 2 - sheet.AbsolutePosition
				drawing.Position = UDim2.fromScale(middle.X / sheet.AbsoluteSize.X, middle.Y / sheet.AbsoluteSize.Y)
				drawing.Size = UDim2.fromScale(
					plate.AbsoluteSize.X / sheet.AbsoluteSize.X,
					plate.AbsoluteSize.Y / sheet.AbsoluteSize.Y
				)
				local art = plate:FindFirstChild("Picture") :: ImageLabel?
				drawing.ImageColor3 = if art then art.ImageColor3 else Color3.new(1, 1, 1)
			end
			drawing.Visible = back or plate ~= nil
			local flat = { Size = UDim2.fromScale(0.473, 0.955), Rotation = 0, ImageColor3 = Color3.new(1, 1, 1) }
			local up =
				{ Size = UDim2.fromScale(0, 0.975), Rotation = -3.5, ImageColor3 = Color3.fromRGB(170, 160, 145) }
			local from = if back then up else flat
			leaf.Size, leaf.Rotation, leaf.ImageColor3 = from.Size, from.Rotation, from.ImageColor3
			leaf.Visible = true
			if not back then
				draw()
			end
			local ease = if back then Enum.EasingDirection.Out else Enum.EasingDirection.In
			local tween = TweenService:Create(
				leaf,
				TweenInfo.new(TURN_SECONDS, Enum.EasingStyle.Sine, ease),
				if back then flat else up
			)
			tween:Play()
			tween.Completed:Wait()
			if back then
				draw()
			end
			leaf.Visible = false
			unlock()
		end

		-- The whole book rushes up until `portal` fills the screen.
		local function rush(portal: GuiObject, seconds: number)
			local full = veilGui.AbsoluteSize
			local size = portal.AbsoluteSize
			local middle = book.AbsolutePosition + book.AbsoluteSize / 2
			local offset = portal.AbsolutePosition + size / 2 - middle
			local grow = math.max(full.X / size.X, full.Y / size.Y) * 1.08
			local goal = veilGui.AbsolutePosition + full / 2 - offset * grow - screen.AbsolutePosition
			local info = TweenInfo.new(seconds, Enum.EasingStyle.Quart, Enum.EasingDirection.In)
			TweenService:Create(scale, info, { Scale = scale.Scale * grow }):Play()
			TweenService:Create(book, info, { Position = UDim2.fromOffset(goal.X, goal.Y) }):Play()
		end

		-- The flash, the dark behind it, and the way into the world.
		local function flashIn()
			veil.BackgroundColor3 = FLASH
			fadeVeil(0, 0.16)
			task.wait(0.18)
			TweenService:Create(veil, TweenInfo.new(FADE_SECONDS), { BackgroundColor3 = Theme.INK }):Play()
			task.wait(FADE_SECONDS)
			entered:Fire()
		end

		-- Pulls the player into the book: a ring of light on the pressed button, then the whole book rushes up until the
		-- picture is the screen, with loose paper spiralling in, and a flash hands over to the world.
		local function enter(portalOf: () -> Frame, from: GuiObject)
			if not lock() then
				return
			end
			over = true
			local portal = portalOf()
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
			local clear = pullIn(veilGui, portal, PULL_SECONDS)
			rush(portal, PULL_SECONDS)
			task.wait(PULL_SECONDS)
			clear()
			ring:Destroy()
			task.wait(HOLD_SECONDS)
			flashIn()
		end

		-- Book to stage: the plate rushes up and fades to parchment, the book goes, the stage flies in, then the panel.
		local function hero()
			if not lock() then
				return
			end
			SettingsPanel.close()
			GuiService.SelectedObject = nil
			closeSpread()
			book.Interactable = false
			Sounds.play("PageTurn", nil, 0.6)
			veil.BackgroundColor3 = TomeArt.PAPER
			if still then
				fadeVeil(0, FADE_SECONDS)
				task.wait(FADE_SECONDS)
			else
				local fade = TweenInfo.new(
					HERO_RUSH * 0.5,
					Enum.EasingStyle.Quad,
					Enum.EasingDirection.In,
					0,
					false,
					HERO_RUSH * 0.5
				)
				TweenService:Create(veil, fade, { BackgroundTransparency = 0 }):Play()
				rush((right:FindFirstChild("Plate") or right) :: GuiObject, HERO_RUSH)
				task.wait(HERO_RUSH)
			end
			shade.Visible = false
			book.Visible = false
			set.pause(true)
			local surface = Instance.new("Frame")
			surface.Name = "StageSurface"
			surface.Active = true
			surface.BackgroundTransparency = 1
			surface.Size = UDim2.fromScale(1, 1)
			surface.Parent = screen
			local panel = Instance.new("Frame")
			panel.Name = "StagePanel"
			panel.BackgroundTransparency = 1
			panel.Position = UDim2.fromScale(-0.6, 0)
			panel.Size = UDim2.fromScale(1, 1)
			panel.ZIndex = 2
			panel.Parent = screen
			holder = panel
			local made = HeroStage.new(surface)
			stage = made
			made.show(Page.look(state.picks), blood())
			fadeVeil(1, 0.6)
			made.arrive()
			panelUp = true
			build() -- reads the look again: the save may have arrived during the flight
			if still then
				panel.Position = UDim2.fromScale(0, 0)
			else
				TweenService
					:Create(panel, TweenInfo.new(PANEL_SECONDS, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
						Position = UDim2.fromScale(0, 0),
					})
					:Play()
				task.wait(PANEL_SECONDS)
			end
			unlock()
		end

		-- Slides the panel out to the left.
		local function slideOut(panel: Frame)
			TweenService:Create(panel, TweenInfo.new(PANEL_SECONDS, Enum.EasingStyle.Quint, Enum.EasingDirection.In), {
				Position = UDim2.fromScale(-0.6, 0),
			}):Play()
		end

		-- Stage back to the book's Menu spread.
		local function leaveHero()
			local panel, made = holder, stage
			if not panel or not made or not lock() then
				return
			end
			SettingsPanel.close()
			GuiService.SelectedObject = nil
			panelUp = false
			closeSpread()
			veil.BackgroundColor3 = Theme.INK
			fadeVeil(0, PANEL_SECONDS)
			if not still then
				slideOut(panel)
			end
			task.wait(PANEL_SECONDS)
			stage = nil
			made.destroy()
			panel:Destroy()
			holder = nil
			local surface = screen:FindFirstChild("StageSurface")
			if surface then
				surface:Destroy()
			end
			set.pause(false)
			scale.Scale = fit
			book.Position = UDim2.fromScale(0.5, 0.5)
			book.Visible = true
			book.Interactable = true
			shade.Visible = true
			build()
			fadeVeil(1, 0.5)
			unlock()
		end

		-- Stage to the world.
		local function begin()
			local panel, made = holder, stage
			if not panel or not made or not lock() then
				return
			end
			over = true
			SettingsPanel.close()
			GuiService.SelectedObject = nil
			panelUp = false
			if still then
				fadeVeil(0, FADE_SECONDS)
				task.wait(FADE_SECONDS)
				entered:Fire()
				return
			end
			slideOut(panel)
			made.leave()
			flashIn()
		end

		-- Every transition runs protected: one that breaks ends the menu, so the player still gets into the world.
		local function guarded(fn: (...any) -> ()): (...any) -> ()
			return function(...)
				local done, why = pcall(fn :: any, ...)
				if not done then
					warn(`[TomeMenu] {why}`)
					over = true
					entered:Fire()
				end
			end
		end

		ctx = {
			state = state,
			compact = layout(),
			scale = 1,
			flip = guarded(flip),
			enter = guarded(enter),
			hero = guarded(hero),
			leaveHero = guarded(leaveHero),
			begin = guarded(begin),
			onClose = function(fn)
				table.insert(closers, fn)
			end,
		}

		-- The save arrived, on time or after the wait was over (or the wait ended): shows the open spread again with it.
		-- Its attributes come one by one, so one rebuild follows them all. During a transition it waits for the end.
		local queued = false
		function refresh()
			if queued then
				return
			end
			queued = true
			task.defer(function()
				queued = false
				if over then
					return
				elseif busy then
					stale = true
				else
					guarded(build)()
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
					refresh()
				end
				if panelUp and holder then
					fitPanel(holder)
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
