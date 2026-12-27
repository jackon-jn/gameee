--!strict
-- A gamepad's keys while a menu is open. In the world the D-pad opens the Memory Book, starts the guide, zooms the
-- minimap and drops a beacon, and B dashes; in a menu the D-pad only moves the selection and B closes it.
-- A screen with an InputContext of its own takes the D-pad with `dpad`; a window built anew each time it opens
-- (altar, shops, waystone, readable page, photo mode) gets both keys from `window`. SettingsPanel does the same by
-- itself. `stayNear` closes a window that belongs to a place once the player has left it.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local MenuKeys = {}

-- An open menu's context: over the world's keys (an InputContext starts at 1000), a rider's and a boat's (1500) and a
-- talk's (1600). A sinking context only stops keys of a lower Priority.
MenuKeys.PRIORITY = 2000

local LOOK_EVERY = 0.2 -- seconds between looks at where the player stands

local function action(context: InputContext, name: string, codes: { Enum.KeyCode }): InputAction
	local made = Instance.new("InputAction")
	made.Name = name
	made.Type = Enum.InputActionType.Bool
	for _, code in codes do
		local binding = Instance.new("InputBinding")
		binding.KeyCode = code
		binding.Parent = made
	end
	made.Parent = context
	return made
end

-- Gives the D-pad to a menu's sinking context. Roblox moves the selection by itself; `focus` selects something when
-- nothing is (the menu was opened with a mouse, or the selected row is gone), else the D-pad would do nothing.
function MenuKeys.dpad(context: InputContext, focus: () -> ())
	action(context, "MoveInMenu", {
		Enum.KeyCode.DPadLeft,
		Enum.KeyCode.DPadRight,
		Enum.KeyCode.DPadUp,
		Enum.KeyCode.DPadDown,
	}).Pressed:Connect(function()
		local selected = GuiService.SelectedObject
		if not selected or not selected:IsDescendantOf(game) then
			focus()
		end
	end)
end

-- For a window that is destroyed when it closes: its seal and B call `close`, and a gamepad starts on the seal and
-- stays inside what the seal stands in (the window's panel).
function MenuKeys.window(seal: GuiButton, close: () -> ())
	seal.Activated:Connect(close)
	local panel = seal.Parent :: GuiBase2d
	panel.SelectionGroup = true
	panel.SelectionBehaviorUp = Enum.SelectionBehavior.Stop
	panel.SelectionBehaviorDown = Enum.SelectionBehavior.Stop
	panel.SelectionBehaviorLeft = Enum.SelectionBehavior.Stop
	panel.SelectionBehaviorRight = Enum.SelectionBehavior.Stop
	local keys = Instance.new("InputContext")
	keys.Name = "MenuWindow"
	keys.Priority = MenuKeys.PRIORITY
	keys.Sink = true
	action(keys, "CloseMenu", { Enum.KeyCode.ButtonB }).Pressed:Connect(close)
	local function focus()
		GuiService.SelectedObject = seal
	end
	MenuKeys.dpad(keys, focus)
	keys.Parent = ReplicatedStorage
	seal.Destroying:Once(function() -- also when a frame or gui above it is destroyed
		keys:Destroy()
		task.defer(function() -- once the window is really gone; the next one may hold the selection by now
			local selected = GuiService.SelectedObject
			if selected and not selected:IsDescendantOf(game) then
				GuiService.SelectedObject = nil
			end
		end)
	end)
	-- a selection left on the HUD comes in too, else the D-pad would go on moving it out there
	if GuiService.SelectedObject or UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
		focus()
	end
end

-- Calls `close` once the player is farther than `range` studs from `at` (the server refuses them there), has no character,
-- or what they stood at is gone. Ends by itself when `window` is destroyed.
function MenuKeys.stayNear(window: Instance, at: Vector3 | PVInstance, range: number, close: () -> ())
	task.spawn(function()
		while true do
			task.wait(LOOK_EVERY)
			if not window.Parent then
				return
			end
			local character = Players.LocalPlayer.Character
			local root = character and character:FindFirstChild("HumanoidRootPart")
			local place: Vector3? = nil
			if typeof(at) == "Vector3" then
				place = at
			elseif at.Parent then
				place = at:GetPivot().Position
			end
			if not place or not root or not root:IsA("BasePart") or (root.Position - place).Magnitude > range then
				close()
				return
			end
		end
	end)
end

return MenuKeys
