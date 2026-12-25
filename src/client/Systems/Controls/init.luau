--!strict
-- Small faint key-hint line at the bottom-centre under the CombatHud vitals, worded for the current input device (hidden on touch).
local UserInputService = game:GetService("UserInputService")

local Theme = require(script.Parent.Parent.Theme)

local Controls = {}

local function key(code: Enum.KeyCode): string
	return UserInputService:GetStringForKeyCode(code)
end

function Controls.start()
	local screen = Theme.screen("Controls", 3)
	screen.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	local label = Theme.label(screen, "", { size = 12, color = Theme.MUTED })
	label.AnchorPoint = Vector2.new(0.5, 1)
	label.Position = UDim2.new(0.5, 0, 1, -4)
	label.Size = UDim2.fromOffset(1000, 16)
	label.TextXAlignment = Enum.TextXAlignment.Center
	label.TextWrapped = false
	label.TextTransparency = 0.55
	local function apply()
		local mode = UserInputService.PreferredInput
		label.Visible = mode ~= Enum.PreferredInput.Touch
		label.Text = if mode == Enum.PreferredInput.Gamepad
			then "L1 R1 Y L3 abilities  L2 block  Select Map  DPadLeft Book  DPadUp Guide  DPadDown Beacon  hold DPadRight Zoom  B dash"
			else `1-0 hotbar  Q E R F abilities  right mouse block  T talk  {key(Enum.KeyCode.I)} Bag  {key(
				Enum.KeyCode.M
			)} Map  {key(Enum.KeyCode.J)} Book  {key(Enum.KeyCode.G)} Guide  {key(Enum.KeyCode.B)} Beacon  hold {key(
				Enum.KeyCode.Z
			)} Zoom  Shift dash  Ctrl shift lock  C crouch  X crawl`
	end
	apply()
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(apply)
end

return Controls
