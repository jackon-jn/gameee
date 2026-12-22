--!strict
-- The tome menu, on every join (docs/MVP-SPEC.md "Tome menu"): the closed book on its desk (TomeSet), then the open
-- book as flat pages, so text stays sharp and buttons work on touch. Owns the page turns, the way into the world and
-- the clean-up of everything the menu made.
local ContentProvider = game:GetService("ContentProvider")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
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
local TomeSet = require(script.Parent.TomeSet)

local ORDER = 60 -- above every game screen; Settings (70) opens over it, the way in (80) covers both
local LOAD_LIMIT = 15 -- seconds to wait for the save before the menu goes on without it
local TURN_SECONDS = 0.24 -- half a page turn
local ZOOM_SECONDS = 1.1
local FADE_SECONDS = 0.35
local MAX_WIDTH, MAX_HEIGHT = 1180, 740 -- px of the open book, before the scale for big screens
local COMPACT_HEIGHT = 480 -- px; a lower book uses the phone layout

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

-- One paper page; returns the frame its content goes in.
local function makePage(book: Frame, side: number): Frame
	local page = Instance.new("Frame")
	page.Name = if side == 0 then "LeftPage" else "RightPage"
	page.BackgroundColor3 = Theme.PAPER
	page.BorderSizePixel = 0
	page.Position = UDim2.new(side / 2, if side == 0 then 8 else 0, 0, 8)
	page.Size = UDim2.new(0.5, -8, 1, -16)
	page:SetAttribute("Paper", true)
	page.Parent = book
	-- darker toward the spine
	local shade = Instance.new("UIGradient")
	shade.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)),
		ColorSequenceKeypoint.new(0.85, Color3.fromRGB(246, 238, 224)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(196, 178, 150)),
	})
	shade.Rotation = if side == 0 then 0 else 180
	shade.Parent = page
	local border = Page.box(page, "Border", UDim2.new(1, -12, 1, -12))
	border.Position = UDim2.fromOffset(6, 6)
	Theme.stroke(border, Theme.INK_GOLD, 1, 0.35)
	for _, x in { 0, 1 } do
		for _, y in { 0, 1 } do
			local stud = Instance.new("Frame")
			stud.AnchorPoint = Vector2.new(0.5, 0.5)
			stud.BackgroundColor3 = Theme.GOLD
			stud.BorderSizePixel = 0
			stud.Position = UDim2.fromScale(x, y)
			stud.Rotation = 45
			stud.Size = UDim2.fromOffset(9, 9)
			stud.Parent = border
			Theme.stroke(stud, Theme.INK_GOLD, 1, 0)
		end
	end
	local content = Page.box(page, "Content", UDim2.new(1, -24, 1, -24))
	content.Position = UDim2.fromOffset(12, 12)
	return content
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
		table.insert(undo, function()
			screen:Destroy()
		end)
		table.insert(undo, hideOthers({ screen, veilGui }))
		local set = TomeSet.new()
		table.insert(undo, set.destroy)
		task.spawn(function()
			ContentProvider:PreloadAsync({ MapArt.SPRITE }) -- the only picture the menu cannot do without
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
		hint.AnchorPoint = Vector2.new(0.5, 1)
		hint.Position = UDim2.new(0.5, 0, 1, -8)
		hint.Size = UDim2.new(1, -40, 0, 28)
		local function placeCover()
			local at, size = set.bookRect()
			local origin = veilGui.AbsolutePosition - screen.AbsolutePosition
			cover.Position = UDim2.fromOffset(at.X + origin.X, at.Y + origin.Y)
			cover.Size = UDim2.fromOffset(size.X, size.Y)
		end
		local following = game:GetService("RunService").RenderStepped:Connect(placeCover)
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
		shade.BackgroundTransparency = 0.45
		shade.BorderSizePixel = 0
		shade.Position = UDim2.fromScale(-0.5, -0.5)
		shade.Size = UDim2.fromScale(2, 2)
		shade.Parent = screen
		local book = Instance.new("Frame")
		book.Name = "Book"
		book.AnchorPoint = Vector2.new(0.5, 0.5)
		book.BackgroundColor3 = Theme.LEATHER
		book.BorderSizePixel = 0
		book.Position = UDim2.fromScale(0.5, 0.5)
		book.SelectionGroup = true
		book.SelectionBehaviorUp = Enum.SelectionBehavior.Stop
		book.SelectionBehaviorDown = Enum.SelectionBehavior.Stop
		book.SelectionBehaviorLeft = Enum.SelectionBehavior.Stop
		book.SelectionBehaviorRight = Enum.SelectionBehavior.Stop
		Theme.corner(book, 8)
		Theme.stroke(book, Theme.GOLD, 2, 0.1)
		local scale = Instance.new("UIScale")
		scale.Parent = book
		book.Parent = screen
		local left, right = makePage(book, 0), makePage(book, 1)
		local leaf = Instance.new("Frame") -- the page in the air during a turn
		leaf.Name = "Leaf"
		leaf.BackgroundColor3 = Theme.PAPER_SHADE
		leaf.BorderSizePixel = 0
		leaf.Visible = false
		leaf.ZIndex = 20
		leaf.Active = true
		leaf.Parent = book

		local fit = 1
		local function layout(): boolean
			local area = screen.AbsoluteSize
			fit = math.max(1, area.Y / 1000)
			local w, h = area.X / fit, area.Y / fit
			local height = math.min(h * 0.97, MAX_HEIGHT)
			local width = math.min(w * 0.97, MAX_WIDTH, height * 2.1)
			height = math.min(height, width / 1.2)
			book.Size = UDim2.fromOffset(width, height)
			scale.Scale = fit
			return height < COMPACT_HEIGHT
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
			-- A sheet lifts off one side, shrinks to the spine, then lays itself down on the other.
			local from, to = if back then 0 else 1, if back then 1 else 0
			local function half(side: number, first: number, last: number, style: Enum.EasingDirection)
				leaf.AnchorPoint = Vector2.new(1 - side, 0)
				leaf.Position = UDim2.new(0.5, 0, 0, 8)
				leaf.Size = UDim2.new(first, 0, 1, -16)
				leaf.Visible = true
				local tween = TweenService:Create(
					leaf,
					TweenInfo.new(TURN_SECONDS, Enum.EasingStyle.Sine, style),
					{ Size = UDim2.new(last, 0, 1, -16) }
				)
				tween:Play()
				tween.Completed:Wait()
			end
			half(from, 0.49, 0, Enum.EasingDirection.In)
			half(to, 0, 0.49, Enum.EasingDirection.Out)
			if not over then
				build()
			end
			leaf.Visible = false
			turning = false
		end

		-- Grows the portal (the portrait, or the plate for Continue) to the whole screen, then lets the dark in.
		local function enter(portal: Frame, push: ((number) -> ())?)
			if over or turning then
				return
			end
			over = true
			SettingsPanel.close()
			GuiService.SelectedObject = nil
			Sounds.play("Whoosh", nil, 0.6)
			local at = portal.AbsolutePosition - veilGui.AbsolutePosition
			local size = portal.AbsoluteSize
			portal.AnchorPoint = Vector2.zero
			portal.Position = UDim2.fromOffset(at.X, at.Y)
			portal.Size = UDim2.fromOffset(size.X, size.Y)
			portal.Parent = veilGui
			if still then
				fadeVeil(0, FADE_SECONDS)
				task.wait(FADE_SECONDS)
			else
				if push then
					push(ZOOM_SECONDS)
				end
				TweenService:Create(
					portal,
					TweenInfo.new(ZOOM_SECONDS, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
					{ Position = UDim2.new(), Size = UDim2.fromScale(1, 1) }
				):Play()
				task.wait(ZOOM_SECONDS - FADE_SECONDS * 0.5)
				fadeVeil(0, FADE_SECONDS)
				task.wait(FADE_SECONDS)
			end
			portal:Destroy()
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
				local compact = layout()
				if compact ~= ctx.compact and not over then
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
