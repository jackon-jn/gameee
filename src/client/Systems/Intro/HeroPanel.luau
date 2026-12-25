--!strict
-- The left panel of the character stage: four steps (Face & Hair, Attire & Movement, Bloodline & Aura, Finalize) on a
-- parchment sheet in a green and gold frame, with the step marks above and Back / Next below. A changed look is sent
-- once, when the journey begins.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local AttireStep = require(script.Parent.AttireStep)
local BloodlineTab = require(script.Parent.BloodlineTab)
local Bloodlines = require(ReplicatedStorage.Shared.Bloodlines)
local FaceStep = require(script.Parent.FaceStep)
local FinalStep = require(script.Parent.FinalStep)
local HeroStage = require(script.Parent.HeroStage)
local Looks = require(ReplicatedStorage.Shared.Looks)
local Net = require(ReplicatedStorage.Shared.Net)
local Page = require(script.Parent.Page)
local Picker = require(script.Parent.Picker)
local Sounds = require(script.Parent.Parent.Parent.Sounds)
local Theme = require(script.Parent.Parent.Parent.Theme)
local TomeArt = require(script.Parent.TomeArt)

local STEPS: { { title: string, frame: HeroStage.Step } } = {
	{ title = "Face & Hair", frame = "Face" },
	{ title = "Attire & Movement", frame = "Attire" },
	{ title = "Bloodline & Aura", frame = "Bloodline" },
	{ title = "Finalize", frame = "Final" },
}
local SLIDE = TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local SHIFT = 24 -- px a page moves while it changes
local TARGET = 44 -- px; the smallest thumb target
local HINT_SECONDS = 8 -- the control hint fades by itself after this
local STEP_DELAY = 0.35 -- s before Back and Next answer again: a double tap moves one step
local CONFIRM_DELAY = 0.7 -- s before Begin Journey answers: a double click on Next must not start the game

return function(holder: Frame, ctx: Page.Context, stage: HeroStage.Stage)
	local player = Players.LocalPlayer
	local state = ctx.state
	local compact = ctx.compact
	local still = GuiService.ReducedMotionEnabled
	local margin = if compact then 6 else 12
	local pad = if compact then 6 else 12
	local titleHeight = if compact then 22 else 30
	local head = TARGET + titleHeight + 4

	local root = Page.box(holder, "HeroPanel", UDim2.new(0.3, 0, 1, -2 * margin))
	root.Active = true -- a drag on the panel must not turn the character behind it
	root.BackgroundColor3 = TomeArt.CLOTH
	root.BackgroundTransparency = 0
	root.Position = UDim2.fromOffset(margin, margin)
	Theme.corner(root)
	Theme.stroke(root, Theme.GOLD, 2, 0)
	if compact then
		root.Size = UDim2.new(0, 330, 1, -2 * margin)
	else
		local limit = Instance.new("UISizeConstraint")
		limit.MaxSize = Vector2.new(470, math.huge)
		limit.MinSize = Vector2.new(330, 0)
		limit.Parent = root
	end
	local inner = Page.box(root, "Inner", UDim2.new(1, -8, 1, -8))
	inner.Position = UDim2.fromOffset(4, 4)
	Theme.corner(inner)
	Theme.stroke(inner, Theme.GOLD, 1, 0.35)
	for _, x in { 0, 1 } do
		for _, y in { 0, 1 } do
			Page.diamond(root, x, y, 9, Theme.GOLD).ZIndex = 3
		end
	end

	-- Step marks, joined by a thin gold line, and the step's title.
	local top = Page.box(root, "Header", UDim2.new(1, -2 * pad, 0, head))
	top.Position = UDim2.fromOffset(pad, pad)
	local joint = Instance.new("Frame")
	joint.BackgroundColor3 = Theme.GOLD
	joint.BackgroundTransparency = 0.3
	joint.BorderSizePixel = 0
	joint.Position = UDim2.new(0.125, 0, 0, TARGET / 2)
	joint.Size = UDim2.new(0.75, 0, 0, 1)
	joint.Parent = top
	local title =
		Theme.label(top, "", { size = 26, title = true, color = Theme.GOLD, alignX = Enum.TextXAlignment.Center })
	title.Position = UDim2.fromOffset(0, TARGET + 4)
	title.Size = UDim2.new(1, 0, 0, titleHeight)
	Picker.fit(title, if compact then 20 else 26)
	local marks: { { button: TextButton, gem: Frame, number: TextLabel } } = {}
	for i = 1, #STEPS do
		local button = Instance.new("TextButton")
		button.Name = `Step{i}`
		button.AnchorPoint = Vector2.new(0.5, 0)
		button.AutoButtonColor = false
		button.BackgroundTransparency = 1
		button.Position = UDim2.fromScale((i - 0.5) / #STEPS, 0)
		button.Size = UDim2.fromOffset(TARGET, TARGET)
		button.Text = ""
		button.Parent = top
		local gem = Page.diamond(button, 0.5, 0.5, 24)
		Theme.stroke(gem, Theme.GOLD, 1, 0)
		local number =
			Theme.label(button, tostring(i), { size = 18, title = true, alignX = Enum.TextXAlignment.Center })
		number.Size = UDim2.fromScale(1, 1)
		number.TextStrokeTransparency = 1
		Picker.fit(number, 18)
		number.ZIndex = 2
		marks[i] = { button = button, gem = gem, number = number }
	end

	-- The parchment sheet; each step is a page of it, so a step keeps its place while another is open.
	local sheet = Page.box(root, "Sheet", UDim2.new(1, -2 * pad, 1, -(2 * pad + head + TARGET + 12)))
	sheet.BackgroundColor3 = TomeArt.PAPER
	sheet.BackgroundTransparency = 0
	sheet.ClipsDescendants = true
	sheet.Position = UDim2.fromOffset(pad, pad + head + 4)
	sheet:SetAttribute("Paper", true)
	Theme.corner(sheet, 2)
	Theme.stroke(sheet, TomeArt.LINE, 1, 0.2)
	local groups: { CanvasGroup } = {}
	local scrolls: { ScrollingFrame } = {}
	for i = 1, #STEPS do
		local group = Instance.new("CanvasGroup")
		group.Name = `Page{i}`
		group.BackgroundTransparency = 1
		group.Size = UDim2.fromScale(1, 1)
		group.Visible = false
		group.Parent = sheet
		local scroll = Instance.new("ScrollingFrame")
		scroll.Name = "Scroll"
		scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
		scroll.BackgroundTransparency = 1
		scroll.BorderSizePixel = 0
		scroll.CanvasSize = UDim2.new()
		scroll.ScrollBarImageColor3 = TomeArt.LINE
		scroll.ScrollBarThickness = 4
		scroll.ScrollingDirection = Enum.ScrollingDirection.Y
		scroll.Size = UDim2.fromScale(1, 1)
		scroll.VerticalScrollBarInset = Enum.ScrollBarInset.Always
		scroll.Parent = group
		Page.list(scroll, if compact then 6 else 16)
		local inset = Instance.new("UIPadding")
		inset.PaddingBottom = UDim.new(0, 10)
		inset.PaddingLeft = UDim.new(0, 8)
		inset.PaddingRight = UDim.new(0, 4)
		inset.PaddingTop = UDim.new(0, 8)
		inset.Parent = scroll
		groups[i] = group
		scrolls[i] = scroll
	end

	local function look()
		state.look = Page.look(state.picks)
		return state.look
	end
	local go: (step: number) -> ()
	local tab = BloodlineTab(scrolls[3], ctx, stage, function(entry)
		stage.show(look(), entry)
	end)
	local steps: { Picker.Step } = {
		FaceStep(scrolls[1], ctx, stage),
		AttireStep(scrolls[2], ctx, stage),
		{ open = function() end, first = tab.first },
		FinalStep(scrolls[4], ctx, stage, function(step)
			go(step)
		end),
	}

	-- Back and Next sit in the same place on every step.
	local foot = Page.box(root, "Footer", UDim2.new(1, -2 * pad, 0, TARGET))
	foot.AnchorPoint = Vector2.new(0, 1)
	foot.Position = UDim2.new(0, pad, 1, -pad)
	local back = Picker.quiet(foot, "Back", Theme.TEXT, TARGET)
	back.Size = UDim2.fromScale(0.3, 1)
	local nextButton = Page.primary(foot, "Next", if compact then 20 else 22)
	nextButton.AnchorPoint = Vector2.new(1, 0)
	nextButton.Position = UDim2.fromScale(1, 0)
	nextButton.Size = UDim2.fromScale(0.62, 1)

	local shown = 0
	local running: { [CanvasGroup]: Tween } = {}
	local function paintMarks()
		for i, mark in marks do
			local done, open = i < shown, i == shown
			mark.gem.BackgroundColor3 = if done then Theme.GOLD elseif open then TomeArt.TILE else TomeArt.CLOTH
			mark.gem.Size = UDim2.fromOffset(if open then 30 else 24, if open then 30 else 24)
			Theme.stroke(mark.gem, Theme.GOLD, if open then 2 else 1, if done or open then 0 else 0.3)
			mark.number.TextColor3 = if done then TomeArt.CLOTH elseif open then Theme.INK_TEXT else Theme.GOLD
		end
	end
	local wentAt = 0
	go = function(step: number)
		if tab.busy() or step == shown then
			return
		end
		local old = shown
		shown = step
		wentAt = os.clock()
		state.step = step
		tab.closeOdds()
		local dir = if step > old then 1 else -1
		for i, group in groups do
			if running[group] then
				running[group]:Cancel()
				running[group] = nil
			end
			local slide = old ~= 0 and not still
			if i == step then
				group.Visible = true
				scrolls[i].CanvasPosition = Vector2.zero
				group.GroupTransparency = if slide then 1 else 0
				group.Position = if slide then UDim2.fromOffset(dir * SHIFT, 0) else UDim2.new()
				if slide then
					running[group] =
						TweenService:Create(group, SLIDE, { GroupTransparency = 0, Position = UDim2.new() })
					running[group]:Play()
				end
			elseif i == old and slide then
				local out = TweenService:Create(group, SLIDE, {
					GroupTransparency = 1,
					Position = UDim2.fromOffset(-dir * SHIFT, 0),
				})
				running[group] = out
				out.Completed:Connect(function()
					if shown ~= i then
						group.Visible = false
					end
				end)
				out:Play()
			else
				group.Visible = false
			end
		end
		if old ~= 0 then
			Sounds.play("PageTurn", nil, 0.3)
		end
		stage.frame(STEPS[step].frame)
		steps[step].open()
		title.Text = STEPS[step].title
		nextButton.Text = if step == #STEPS then "Begin Journey" else "Next"
		paintMarks()
		Page.focus(steps[step].first)
	end
	for i, mark in marks do
		mark.button.Activated:Connect(function()
			go(i)
		end)
	end
	back.Activated:Connect(function()
		if tab.busy() or os.clock() - wentAt < STEP_DELAY then
			return
		end
		if shown == 1 then
			ctx.leaveHero()
		else
			go(shown - 1)
		end
	end)

	local began = false
	nextButton.Activated:Connect(function()
		if tab.busy() or os.clock() - wentAt < STEP_DELAY then
			return
		elseif shown < #STEPS then
			go(shown + 1)
			return
		elseif os.clock() - wentAt < CONFIRM_DELAY then
			return
		end
		-- "" = loaded without a bloodline. nil = the save never came; do not trap the player (the shrine rolls free too).
		if player:GetAttribute("Bloodline") == "" then
			go(3)
			tab.remind()
		elseif not began then
			began = true
			if next(state.picks) then
				-- Spawned: a save that is still on its way gets the picks when it lands, and keeps the rest of its look.
				task.spawn(function()
					for _, kind in Looks.KINDS do
						while player:GetAttribute(`Look_{kind}`) == nil do
							player:GetAttributeChangedSignal(`Look_{kind}`):Wait()
						end
					end
					Net.fireServer("Appearance.Set", Page.look(state.picks))
				end)
			end
			ctx.begin()
		end
	end)

	-- How far the panel reaches, so the stage centres the character in the rest.
	local function inset()
		local width = holder.AbsoluteSize.X
		if width > 0 then
			local reach = root.AbsolutePosition.X - holder.AbsolutePosition.X + root.AbsoluteSize.X
			stage.inset(math.min(reach / width, 0.6))
		end
	end
	local sized = root:GetPropertyChangedSignal("AbsoluteSize"):Connect(inset)

	-- A quiet hint of the camera controls for the input in use; it fades after the first drag or a few seconds.
	local hint = Instance.new("TextLabel")
	hint.Name = "Hint"
	hint.AnchorPoint = Vector2.new(1, 1)
	hint.BackgroundTransparency = 1
	hint.FontFace = Theme.BODY_FONT
	hint.Position = UDim2.new(1, -16, 1, -12)
	hint.Size = UDim2.fromOffset(320, 22)
	hint.TextColor3 = Theme.TEXT
	hint.TextStrokeColor3 = Theme.SHADOW
	hint.TextStrokeTransparency = 0.3
	hint.TextXAlignment = Enum.TextXAlignment.Right
	hint.Parent = holder
	Picker.fit(hint, 16)
	local function hintText()
		local input = UserInputService.PreferredInput
		hint.Text = if input == Enum.PreferredInput.Gamepad or input == Enum.PreferredInput.MicroGamepad
			then "Right stick to turn and zoom"
			elseif input == Enum.PreferredInput.Touch then "Drag to turn, pinch to zoom"
			else "Drag to turn, scroll to zoom"
	end
	hintText()
	local gone, faded = false, false
	local function fade()
		if faded or gone then
			return
		end
		faded = true
		if still then
			hint.Visible = false
		else
			TweenService:Create(hint, TweenInfo.new(0.6), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
		end
	end
	task.delay(HINT_SECONDS, fade)
	local connections = {
		sized,
		UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(hintText),
		UserInputService.InputChanged:Connect(function(input)
			local moved = input.UserInputType == Enum.UserInputType.Touch
				or (input.UserInputType == Enum.UserInputType.MouseMovement and UserInputService:IsMouseButtonPressed(
					Enum.UserInputType.MouseButton1
				))
				or (input.KeyCode == Enum.KeyCode.Thumbstick2 and input.Position.Magnitude > 0.3)
			if moved then
				fade()
			end
		end),
	}
	ctx.onClose(function()
		gone = true
		for _, connection in connections do
			connection:Disconnect()
		end
		for _, tween in running do
			tween:Cancel()
		end
	end)

	stage.show(look(), Bloodlines.get(player:GetAttribute("Bloodline")))
	go(math.clamp(state.step, 1, #STEPS))
	inset()
end
