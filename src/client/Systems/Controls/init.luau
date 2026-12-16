--!strict
-- Small key-hint line at the bottom-left, worded for the current input device (hidden on touch).
local UserInputService = game:GetService("UserInputService")

local Theme = require(script.Parent.Parent.Theme)

local Controls = {}

local function key(code: Enum.KeyCode): string
	return UserInputService:GetStringForKeyCode(code)
end

function Controls.start()
	local screen = Theme.screen("Controls", 3)
	screen.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	local label = Theme.label(screen, "", { size = Theme.TEXT_SMALL, color = Theme.MUTED })
	label.AnchorPoint = Vector2.new(0, 1)
	label.Position = UDim2.new(0, 12, 1, -8)
	label.Size = UDim2.fromOffset(420, 18)
	label.TextWrapped = false
	label.TextTransparency = 0.35
	local function apply()
		local mode = UserInputService.PreferredInput
		label.Visible = mode ~= Enum.PreferredInput.Touch
		label.Text = if mode == Enum.PreferredInput.Gamepad
			then "Select Map  Y Book  DPadUp Guide  DPadDown Beacon  hold DPadRight Zoom"
			else `{key(Enum.KeyCode.M)} Map  {key(Enum.KeyCode.T)} Book  {key(Enum.KeyCode.G)} Guide  {key(
				Enum.KeyCode.B
			)} Beacon  hold {key(Enum.KeyCode.Z)} Zoom`
	end
	apply()
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(apply)
end

return Controls
