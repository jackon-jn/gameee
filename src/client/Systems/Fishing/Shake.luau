--!strict
-- The SHAKE prompt while the bobber floats: a round leather button that comes up now and then at a new place (click,
-- tap or gamepad A). It only shows and reports the press; the server decides what a shake is worth.
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local FishingConfig = require(ReplicatedStorage.Shared.FishingConfig)
local Sounds = require(script.Parent.Parent.Parent.Sounds)
local Theme = require(script.Parent.Parent.Parent.Theme)
local Reel = require(script.Parent.Reel)

local FIRST = 0.7 -- seconds after the bobber lands
local GAP = FishingConfig.SHAKE_EVERY + 0.1 -- after a button goes; the spare keeps lag from crowding two presses
local SIZE = 72
local LATE = 0.35 -- seconds after a button goes in which a press was still meant for it

local run = 0 -- raised by stop, so late timers do nothing
local gui: ScreenGui? = nil
local context: InputContext? = nil
local goneAt = 0

local Shake = {}

local function unbind()
	if context then
		context:Destroy()
		context = nil
	end
end

function Shake.stop()
	run += 1
	unbind()
	if gui then
		gui:Destroy()
		gui = nil
	end
end

local function offer(mine: number, left: number, onPress: () -> ())
	if mine ~= run then
		return
	end
	local screen = Theme.screen("FishingShake", 6)
	gui = screen

	local button = Instance.new("TextButton")
	button.Active = true -- sinks the click, so it never reaches the rod and reels in
	button.Selectable = false -- gamepad A comes through the context below
	button.BackgroundColor3 = Theme.LEATHER
	button.BorderSizePixel = 0
	button.FontFace = Theme.TITLE_FONT
	button.Text = "SHAKE"
	button.TextColor3 = Theme.PARCHMENT
	button.TextSize = 20
	button.Size = UDim2.fromOffset(SIZE, SIZE)
	-- the same share for anchor and position keeps the whole button inside the area
	local at = Vector2.new(0.1 + math.random() * 0.8, 0.25 + math.random() * 0.7)
	button.AnchorPoint = at
	button.Position = UDim2.fromScale(at.X, at.Y)
	Theme.corner(button).CornerRadius = UDim.new(0.5, 0)
	Theme.stroke(button, Theme.WOOD_DARK, 3, 0)
	local scale = Instance.new("UIScale")
	scale.Parent = button
	button.Parent = Reel.safeArea(screen, true)

	local open = true
	local function close()
		open = false
		goneAt = os.clock()
		unbind()
		if left > 1 then
			task.delay(GAP, offer, mine, left - 1, onPress)
		end
	end
	local function press()
		if not open then
			return
		end
		close()
		Sounds.play("UiClick")
		onPress()
		if GuiService.ReducedMotionEnabled then
			screen:Destroy()
		else
			TweenService:Create(scale, Theme.MOTION.quick, { Scale = 0.85 }):Play()
			task.delay(Theme.MOTION.quick.Time, screen.Destroy, screen)
		end
	end
	button.Activated:Connect(press)

	local input = Instance.new("InputContext")
	input.Name = "FishingShake"
	input.Priority = 100
	input.Sink = true -- so A does not jump as well
	local action = Instance.new("InputAction")
	action.Name = "Shake"
	action.Type = Enum.InputActionType.Bool
	action.Parent = input
	local binding = Instance.new("InputBinding")
	binding.KeyCode = Enum.KeyCode.ButtonA
	binding.Parent = action
	action.Pressed:Connect(function()
		if not UserInputService:GetFocusedTextBox() then
			press()
		end
	end)
	input.Parent = ReplicatedStorage
	context = input

	task.delay(FishingConfig.SHAKE_SHOWN, function()
		if open and mine == run then
			close()
			screen:Destroy()
		end
	end)
end

-- One wait's worth of buttons; `onPress` runs for each one answered.
function Shake.start(onPress: () -> ())
	Shake.stop()
	task.delay(FIRST, offer, run, FishingConfig.SHAKE_MAX, onPress)
end

-- True just after a button went: that press must not reel the line in.
function Shake.justGone(): boolean
	return os.clock() - goneAt < LATE
end

return Shake
