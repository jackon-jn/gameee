--!strict
-- A small center-of-screen cursor while the mouse is locked to the center (shift lock on Ctrl, or first person): a
-- slightly wide upside-down V in dark tan, the colour of old map ink. The default mouse icon is hidden meanwhile.
local UserInputService = game:GetService("UserInputService")

local Theme = require(script.Parent.Parent.Theme)

local COLOR = Color3.fromRGB(128, 100, 64) -- dark tan, old map
local ARM = 11 -- px length of each arm
local THICK = 2 -- px
local ANGLE = 32 -- degrees from horizontal; under 45 makes the V wider than tall

local Crosshair = {}

function Crosshair.start()
	local gui = Theme.screen("Crosshair", 50)
	gui.IgnoreGuiInset = true -- (0.5, 0.5) is then the point the mouse is locked to
	local center = Instance.new("Frame")
	center.BackgroundTransparency = 1
	center.Size = UDim2.fromOffset(0, 0)
	center.Position = UDim2.fromScale(0.5, 0.5)
	center.Parent = gui

	local a = math.rad(ANGLE)
	for _, side in { -1, 1 } do
		local arm = Instance.new("Frame")
		arm.AnchorPoint = Vector2.new(0.5, 0.5)
		arm.Size = UDim2.fromOffset(ARM, THICK)
		-- Each arm runs from the tip down and out; arm centers sit level with the screen point, so the V is centered.
		arm.Position = UDim2.fromOffset(side * ARM / 2 * math.cos(a), 0)
		arm.Rotation = side * ANGLE
		arm.BackgroundColor3 = COLOR
		arm.BorderSizePixel = 0
		arm.Parent = center
	end

	local function update()
		local locked = UserInputService.MouseBehavior == Enum.MouseBehavior.LockCenter
		gui.Enabled = locked
		UserInputService.MouseIconEnabled = not locked
	end
	UserInputService:GetPropertyChangedSignal("MouseBehavior"):Connect(update)
	update()
end

return Crosshair
