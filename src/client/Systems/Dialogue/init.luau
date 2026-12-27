--!strict
-- The dialogue banner (docs/MVP-SPEC.md "Dialogue box"): a sheet of paper at the top centre with the speaker's name,
-- the line inked in letter by letter, and one line saying what T does. No choice buttons: T is the answer (Keys), holding
-- it is the second one, walking away from `anchor` (or ButtonB) declines. On a phone the banner itself is T.
-- Dialogue.show replaces whatever it showed before.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GuiService = game:GetService("GuiService")
local ProximityPromptService = game:GetService("ProximityPromptService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local CardsAside = require(ReplicatedStorage.Shared.CardsAside)
local CombatUIConfig = require(ReplicatedStorage.Shared.CombatUIConfig)
local Banners = require(script.Parent.Banners)
local HeldPaper = require(script.Parent.Parent.HeldPaper)
local Feel = require(script.Parent.Parent.FireballFx.Feel)
local Keys = require(script.Keys)
local Minimap = require(script.Parent.Minimap)
local Sounds = require(script.Parent.Parent.Sounds)
local Theme = require(script.Parent.Parent.Theme)

local LETTERS_PER_SECOND = 70
local WIDTH, BIG_WIDTH = 680, 716
local TOUCH_WIDTH, TOUCH_MIN_WIDTH, TOUCH_MARGIN = 560, 360, 180 -- the margins keep the thumb stick and jump free
local TOP = 80 -- px: the boss bar's foot is at 52, and a name plate may stand on the paper's upper edge
-- With a mouse or gamepad: what the quest cards and the menu row under the map take of each side of the screen, and the
-- width under which the cards step aside for the box.
local CARDS, MENU_ROW, MIN_WIDTH = 280, 242, 480
local IN, OUT = 0.1, 0.2 -- seconds to appear and to leave
local OPENING = 0.15 -- the press that opened the box is not an answer to it
local SLIP = 12 -- pixels a finger may move and still count as T

local player = Players.LocalPlayer

export type Action = { label: string, pick: () -> () }
export type Spec = {
	speaker: string,
	title: string?,
	text: string,
	press: Action?, -- what T does; nil closes
	hold: Action?, -- what holding T does
	anchor: BasePart?, -- closes when the player walks farther than `range` from it
	range: number?,
}

local Dialogue = {}

local screen: ScreenGui
local box: Frame
local scale: UIScale
local nameLabel: TextLabel
local titleLabel: TextLabel
local line: TextLabel
local hint: TextLabel
local keys: InputContext
local state = Keys.new()
local shown: Spec? = nil
local openedAt = 0
local promptsShown = 16
local finger: InputObject? = nil -- the touch on the banner that may still act
local fingerFrom = Vector3.zero
local leaving: Tween? = nil
local typing: RBXScriptConnection? = nil
local watching: RBXScriptConnection? = nil

local function stopTyping()
	if typing then
		typing:Disconnect()
		typing = nil
	end
	line.MaxVisibleGraphemes = -1
end

-- On a phone a long line reaches down to the potions and the skill arc, so the hotbar, the vitals and the arc hide while
-- the box is open.
local function setStackHidden(hidden: boolean)
	local gui = player:FindFirstChildOfClass("PlayerGui")
	local hotbar = gui and gui:FindFirstChild("Hotbar")
	if hotbar and hotbar:IsA("ScreenGui") then
		hotbar:SetAttribute("Shut", hidden or nil) -- a sheet that closes now must not bring it back over the box
		hotbar.Enabled = not hidden
	end
	local hud = gui and gui:FindFirstChild("CombatHud")
	local vitals = hud and hud:FindFirstChild("Vitals")
	if vitals and vitals:IsA("GuiObject") then
		vitals.Visible = not hidden
	end
	player:SetAttribute("SkillsAside", hidden) -- CombatHud hides the arc (it requires Bag, which requires this)
end

-- Toasts stand under the box. It grows with its text and opens with a scale, so this runs on every change of its size.
local function pushToasts()
	if shown then
		local tall = box.AbsoluteSize.Y / math.max(scale.Scale, 0.1)
		Banners.makeRoom(math.round(screen.AbsolutePosition.Y + TOP + tall), "dialogue")
	end
end

function Dialogue.close()
	if not shown then
		return
	end
	shown = nil
	state.since = nil
	stopTyping()
	if watching then
		watching:Disconnect()
		watching = nil
	end
	screen:SetAttribute("Shut", true) -- HudFade must not bring a closed box back
	player:SetAttribute("DialogueUp", nil)
	keys.Enabled = false
	ProximityPromptService.MaxPromptsVisible = promptsShown
	setStackHidden(false)
	CardsAside.set(player, "dialogue", false)
	Banners.makeRoom(nil, "dialogue")
	if GuiService.ReducedMotionEnabled then
		screen.Enabled = false
		return
	end
	local tween =
		TweenService:Create(scale, TweenInfo.new(OUT, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Scale = 0 })
	leaving = tween
	tween.Completed:Once(function(result)
		if result == Enum.PlaybackState.Completed and leaving == tween then
			screen.Enabled = false
		end
	end)
	tween:Play()
end
HeldPaper.endTalk = Dialogue.close -- the map and the Memory Book end a talk, as the Bag does

function Dialogue.isOpen(): boolean
	return shown ~= nil
end

local function touching(): boolean
	return UserInputService.PreferredInput == Enum.PreferredInput.Touch
end

local function layout()
	local touch = touching()
	local wide = screen.AbsoluteSize.X
	-- The canvas is shorter than the screen by the top bar: ask the camera for the screen's height.
	local camera = workspace.CurrentCamera
	local big = Theme.bigScreen(if camera then camera.ViewportSize.Y else screen.AbsoluteSize.Y, touch)
	Theme.resize(nameLabel, if big then Theme.TEXT_TITLE else Theme.TEXT_HEADING)
	Theme.resize(line, if big then Theme.TEXT_HEADING else Theme.TEXT_BODY)
	Theme.resize(hint, if big then Theme.TEXT_BODY else Theme.TEXT_SMALL)
	local most = if big then BIG_WIDTH else WIDTH
	local width = CombatUIConfig.lineWidth(wide, CARDS, Minimap.menuInset(), most)
	local aside = touch or width < MIN_WIDTH
	if touch then
		width = math.clamp(wide - 2 * TOUCH_MARGIN, TOUCH_MIN_WIDTH, TOUCH_WIDTH)
	elseif aside then
		width = CombatUIConfig.lineWidth(wide, MENU_ROW, Minimap.menuInset(), most)
	end
	box.Position = UDim2.new(0.5, 0, 0, TOP)
	box.Size = UDim2.fromOffset(width, 0)
	CardsAside.set(player, "dialogue", aside)
	setStackHidden(touch)
	pushToasts()
end

-- The one line that says what a press does.
local function say(spec: Spec)
	local input = UserInputService.PreferredInput
	local press = if spec.press then spec.press.label else "close"
	local hold = spec.hold
	local text: string
	if input == Enum.PreferredInput.Touch then
		text = `Tap: {press}{if hold then `   ·   Hold: {hold.label}` else ""}`
	else
		local key = if input == Enum.PreferredInput.Gamepad then "X" else "T"
		text = `{key}  {press}{if hold then `   ·   Hold {key}  {hold.label}` else ""}`
	end
	hint.Text = text
end

local function finish()
	stopTyping()
	hint.TextTransparency = 0
end

local function act(kind: "press" | "hold")
	local spec = shown
	if not spec then
		return
	end
	local action = if kind == "hold" then spec.hold else spec.press
	if not action then
		Dialogue.close()
		return
	end
	-- one answer per line: what is left of it only closes
	spec.press, spec.hold = nil, nil
	say(spec)
	action.pick()
end

local function down()
	if not shown or os.clock() - openedAt < OPENING then
		return
	end
	if Keys.down(state, os.clock(), typing ~= nil) == "finish" then
		finish()
	end
end

local function up()
	if Keys.up(state) then
		act("press")
	end
end

local function rootPosition(): Vector3?
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root.Position else nil
end

-- True while `spec` is still the box on screen.
function Dialogue.shows(spec: Spec): boolean
	return shown == spec
end

function Dialogue.show(spec: Spec)
	if not shown then
		promptsShown = ProximityPromptService.MaxPromptsVisible
	end
	shown = spec
	state.since, state.ended = nil, nil
	openedAt = os.clock()
	nameLabel.Text = spec.speaker
	titleLabel.Text = spec.title or ""
	titleLabel.Visible = spec.title ~= nil
	line.Text = spec.text
	say(spec)
	hint.TextTransparency = 1

	-- world prompts also answer to T: none shows while the box is open. Not `Enabled`, which the Bag, the map and photo
	-- mode save and restore around themselves.
	ProximityPromptService.MaxPromptsVisible = 0
	local appearing = not screen.Enabled or leaving ~= nil
	if leaving then
		leaving:Cancel()
		leaving = nil
	end
	layout()
	screen:SetAttribute("Shut", nil)
	screen.Enabled = true
	player:SetAttribute("DialogueUp", true) -- the first-forge hint (Intro) steps aside
	keys.Enabled = true
	if appearing and not GuiService.ReducedMotionEnabled then
		Feel.zoomKick(3, 0.4) -- the small camera push as someone speaks
		scale.Scale = 0.9
		TweenService:Create(scale, TweenInfo.new(IN, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	else
		scale.Scale = 1
	end

	stopTyping()
	line.MaxVisibleGraphemes = 0
	local started = os.clock()
	local total = utf8.len(spec.text) or #spec.text
	Sounds.play("PenScratch", nil, 0.35)
	typing = RunService.RenderStepped:Connect(function()
		local count = math.floor((os.clock() - started) * LETTERS_PER_SECOND)
		if count >= total then
			state.ended = os.clock()
			finish()
		else
			line.MaxVisibleGraphemes = count
		end
	end)

	if watching then
		watching:Disconnect()
		watching = nil
	end
	local anchor, range = spec.anchor, spec.range
	-- a speaker that is not streamed in: measure from where the player stood when the box opened
	local from = if anchor then nil else rootPosition()
	local next = 0
	watching = RunService.Heartbeat:Connect(function()
		local now = os.clock()
		if Keys.tick(state, now, shown ~= nil and shown.hold ~= nil) then
			act("hold")
			return
		end
		if not range or now < next then
			return
		end
		next = now + 0.25
		local here = rootPosition()
		local at = if anchor then anchor.Position else from
		if (anchor and not anchor.Parent) or not here or (at and (here - at).Magnitude > range) then
			Dialogue.close()
		end
	end)
end

local function action(name: string, codes: { Enum.KeyCode }): InputAction
	local made = Instance.new("InputAction")
	made.Name = name
	made.Type = Enum.InputActionType.Bool
	for _, code in codes do
		local binding = Instance.new("InputBinding")
		binding.KeyCode = code
		binding.Parent = made
	end
	made.Parent = keys
	return made
end

function Dialogue.start()
	screen = Theme.screen("Dialogue", 21) -- above the Banners clock chip (20)
	screen.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	screen.Enabled = false

	box = Theme.paper(screen, "Box")
	box.AnchorPoint = Vector2.new(0.5, 0)
	box.Active = true
	box.AutomaticSize = Enum.AutomaticSize.Y
	scale = Instance.new("UIScale")
	scale.Parent = box
	box:GetPropertyChangedSignal("AbsoluteSize"):Connect(pushToasts)
	local pad = Instance.new("UIPadding")
	pad.PaddingTop, pad.PaddingBottom = UDim.new(0, Theme.SPACE.m), UDim.new(0, Theme.SPACE.m)
	pad.PaddingLeft, pad.PaddingRight = UDim.new(0, Theme.SPACE.l), UDim.new(0, Theme.SPACE.l)
	pad.Parent = box
	local rows = Instance.new("UIListLayout")
	rows.SortOrder = Enum.SortOrder.LayoutOrder
	rows.Padding = UDim.new(0, Theme.SPACE.s)
	rows.Parent = box

	-- the name stands on a small leather plate across the paper's top edge; its row takes no height of its own
	local row = Instance.new("Frame")
	row.Name = "Head"
	row.BackgroundTransparency = 1
	row.Size = UDim2.fromScale(1, 0)
	row.LayoutOrder = 1
	row.Parent = box
	local head = Instance.new("Frame")
	head.Name = "NamePlate"
	head.AnchorPoint = Vector2.new(0, 0.5)
	head.Position = UDim2.fromOffset(0, -Theme.SPACE.m) -- the paper's padding
	head.AutomaticSize = Enum.AutomaticSize.XY
	head.Size = UDim2.new()
	head.BackgroundColor3 = Theme.LEATHER
	head.BorderSizePixel = 0
	Theme.corner(head)
	Theme.stroke(head, Theme.LINE)
	head.Parent = row
	local rim = Instance.new("UIPadding")
	rim.PaddingLeft, rim.PaddingRight = UDim.new(0, Theme.PADDING), UDim.new(0, Theme.PADDING)
	rim.PaddingTop, rim.PaddingBottom = UDim.new(0, 2), UDim.new(0, 2)
	rim.Parent = head
	local headList = Instance.new("UIListLayout")
	headList.FillDirection = Enum.FillDirection.Horizontal
	headList.VerticalAlignment = Enum.VerticalAlignment.Bottom
	headList.SortOrder = Enum.SortOrder.LayoutOrder
	headList.Padding = UDim.new(0, Theme.SPACE.s)
	headList.Parent = head
	nameLabel = Theme.label(head, "", { size = Theme.TEXT_HEADING, title = true })
	titleLabel = Theme.label(head, "", { size = Theme.TEXT_SMALL, color = Theme.MUTED })
	for order, label in { nameLabel, titleLabel } do
		label.AutomaticSize = Enum.AutomaticSize.XY
		label.Size = UDim2.new()
		label.TextWrapped = false
		label.LayoutOrder = order
	end

	line = Theme.label(box, "", { alignY = Enum.TextYAlignment.Top })
	line.Name = "Line"
	line.AutomaticSize = Enum.AutomaticSize.Y
	line.Size = UDim2.fromScale(1, 0)
	line.LayoutOrder = 2

	hint = Theme.label(box, "", { size = Theme.TEXT_SMALL, bold = true, color = Theme.GOLD })
	hint.Name = "Hint"
	hint.AutomaticSize = Enum.AutomaticSize.Y
	hint.Size = UDim2.fromScale(1, 0)
	hint.LayoutOrder = 3

	-- a finger on the banner is T; a mouse click on it only shows the whole line
	box.InputBegan:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.Touch then
			if input.UserInputState == Enum.UserInputState.Begin then -- not a camera drag sliding onto the banner
				finger, fingerFrom = input, input.Position
				down()
			end
		elseif input.UserInputType == Enum.UserInputType.MouseButton1 and shown then
			finish()
		end
	end)
	-- a swipe that starts on the banner is not T. The service sees the finger after it leaves the banner too.
	UserInputService.TouchMoved:Connect(function(input: InputObject)
		if input == finger and (input.Position - fingerFrom).Magnitude > SLIP then
			finger, state.since = nil, nil
		end
	end)
	UserInputService.TouchEnded:Connect(function(input: InputObject)
		if input == finger then
			finger = nil
			up()
		end
	end)

	keys = Instance.new("InputContext")
	keys.Name = "Dialogue"
	keys.Priority = 1600 -- over a rider's keys (Mount, 1500), under the open Bag (2000)
	keys.Sink = true
	keys.Enabled = false
	local answer = action("Answer", { Enum.KeyCode.T, Enum.KeyCode.ButtonX })
	answer.Pressed:Connect(function()
		if not UserInputService:GetFocusedTextBox() then -- a "t" typed in chat
			down()
		end
	end)
	answer.Released:Connect(up)
	-- Escape is Roblox's own menu; it cannot be taken
	action("CloseDialogue", { Enum.KeyCode.ButtonB }).Pressed:Connect(Dialogue.close)
	keys.Parent = ReplicatedStorage

	screen:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		if shown then
			layout()
		end
	end)
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(function()
		if shown then
			layout()
			say(shown)
		end
	end)
end

return Dialogue
