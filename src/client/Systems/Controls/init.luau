--!strict
-- Key changes to Roblox's own controls, and the key list that Settings shows.
local Controls = {}

-- What each key does, for the Settings window.
Controls.KEYBOARD = {
	{ "1 - 6", "Hotbar" },
	{ "Q E R F C", "Skills" },
	{ "L", "Lantern" },
	{ "K", "Call or send away your mount" },
	{ "B / I", "Bag" },
	{ "P", "Character" },
	{ "M", "Map" },
	{ "T", "Book" },
	{ "Tab", "Settings" },
	{ "G", "Guide to the goal" },
	{ "N", "Drop a beacon" },
	{ "H", "Return, when its button shows" },
	{ "Z", "Use item, hold to zoom the minimap" },
	{ "Shift", "Dash, hold to sprint" },
	{ "Space x3", "Glide" },
	{ "Ctrl", "Shift lock" },
}
Controls.GAMEPAD = {
	{ "Select", "Map" },
	{ "Y", "Book" },
	{ "DPad Up", "Guide to the goal" },
	{ "DPad Down", "Drop a beacon" },
	{ "DPad Right", "Use item, hold to zoom the minimap" },
	{ "B", "Dash, hold to sprint" },
	{ "A x3", "Glide" },
}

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
end

return Controls
