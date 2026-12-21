--!strict
-- Small faint key-hint line at the bottom-centre under the CombatHud vitals, worded for the current input device (hidden on touch).
local UserInputService = game:GetService("UserInputService")

local Theme = require(script.Parent.Parent.Theme)

local Controls = {}

local function key(code: Enum.KeyCode): string
	return UserInputService:GetStringForKeyCode(code)
end

-- Shift lock moves from Shift to Ctrl, so Shift is only dash/sprint (Movement). The default PlayerModule reads
-- these two InputBindings of its MouseLockSwitchAction; changing their KeyCode rebinds it.
local function moveShiftLockToCtrl()
	local module = game:GetService("StarterPlayer"):WaitForChild("PlayerModule", 10)
	local contexts = module and module:WaitForChild("InputContexts", 10)
	local camera = contexts and contexts:WaitForChild("CameraContext", 10)
	local action = camera and camera:WaitForChild("MouseLockSwitchAction", 10)
	if action == nil then
		warn("Controls: MouseLockSwitchAction not found, shift lock stays on Shift")
		return
	end
	for name, code in
		{ KeyboardPrimaryBinding = Enum.KeyCode.LeftControl, KeyboardSecondaryBinding = Enum.KeyCode.RightControl }
	do
		local binding = action:WaitForChild(name, 10)
		if binding and binding:IsA("InputBinding") then
			binding.KeyCode = code
		end
	end
end

function Controls.start()
	task.spawn(moveShiftLockToCtrl)
	local screen = Theme.screen("Controls", 3)
	screen.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	local label = Theme.label(screen, "", { size = 12, color = Theme.MUTED })
	label.AnchorPoint = Vector2.new(0.5, 1)
	label.Position = UDim2.new(0.5, 0, 1, -4)
	label.Size = UDim2.fromOffset(640, 16)
	label.TextXAlignment = Enum.TextXAlignment.Center
	label.TextWrapped = false
	label.TextTransparency = 0.55
	local function apply()
		local mode = UserInputService.PreferredInput
		label.Visible = mode ~= Enum.PreferredInput.Touch
		label.Text = if mode == Enum.PreferredInput.Gamepad
			then "Select Map  Y Book  DPadUp Guide  DPadDown Beacon  hold DPadRight Zoom  B dash / hold sprint  A x3 glide"
			else `1-9 hotbar  {key(Enum.KeyCode.I)} Bag  {key(Enum.KeyCode.M)} Map  {key(Enum.KeyCode.T)} Book  {key(
				Enum.KeyCode.G
			)} Guide  {key(Enum.KeyCode.B)} Beacon  hold {key(Enum.KeyCode.Z)} Zoom  Shift dash / hold sprint  Space x3 glide  Ctrl shift lock`
	end
	apply()
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(apply)
end

return Controls
