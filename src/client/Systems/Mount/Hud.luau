--!strict
-- What the rider reads and touches: a key bar at the bottom centre, or on touch four round buttons above the hotbar at
-- its right. Built when a ride starts, rebuilt when the input device changes, gone when the ride ends.
local UserInputService = game:GetService("UserInputService")

local Reel = require(script.Parent.Parent.Fishing.Reel)
local Theme = require(script.Parent.Parent.Parent.Theme)

local VITALS = 56 -- px the health and guard bars take above the hotbar
local BUTTON, GAP = 56, 8

export type Actions = {
	gallop: (on: boolean) -> (),
	lookBack: (on: boolean) -> (),
	jump: () -> (),
	getOff: () -> (),
}

local KEYS = {
	{ "Gallop", "Shift", "L3" },
	{ "Jump", "Space", "A" },
	{ "Look back", "Tab", "R3" },
	{ "Get off", "R", "B" },
}

local Hud = {}

local gui: ScreenGui? = nil
local conn: RBXScriptConnection? = nil

local function keyBar(screen: ScreenGui)
	local pad = UserInputService.PreferredInput == Enum.PreferredInput.Gamepad
	local words = {}
	for _, key in KEYS do
		local name = if pad then key[3] else key[2]
		table.insert(words, `<font color="#{Theme.GOLD:ToHex()}">{name}</font> {key[1]}`)
	end
	local bar = Instance.new("Frame")
	bar.Name = "Keys"
	bar.AnchorPoint = Vector2.new(0.5, 1)
	bar.Position = UDim2.new(0.5, 0, 1, -VITALS)
	bar.AutomaticSize = Enum.AutomaticSize.X
	bar.Size = UDim2.fromOffset(0, 30)
	Theme.brown(bar)
	Theme.corner(bar)
	local inset = Instance.new("UIPadding")
	inset.PaddingLeft, inset.PaddingRight = UDim.new(0, 14), UDim.new(0, 14)
	inset.Parent = bar
	local label = Theme.label(bar, table.concat(words, "      "), { bold = true, color = Theme.PARCHMENT })
	label.RichText = true
	label.TextWrapped = false
	label.AutomaticSize = Enum.AutomaticSize.X
	label.Size = UDim2.fromScale(0, 1)
	bar.Parent = Reel.safeArea(screen, false)
end

-- Calls `held(true)` while a finger is on the button. A finger that slides off ends outside it, where InputEnded never
-- fires, so the touch itself is watched.
local function whileHeld(button: TextButton, held: (on: boolean) -> ())
	button.InputBegan:Connect(function(input)
		if
			input.UserInputType ~= Enum.UserInputType.Touch
			and input.UserInputType ~= Enum.UserInputType.MouseButton1
		then
			return
		end
		held(true)
		local watch: RBXScriptConnection
		watch = input:GetPropertyChangedSignal("UserInputState"):Connect(function()
			if
				input.UserInputState == Enum.UserInputState.End
				or input.UserInputState == Enum.UserInputState.Cancel
			then
				watch:Disconnect()
				held(false)
			end
		end)
	end)
end

local function touchButtons(screen: ScreenGui, actions: Actions)
	local grid = Instance.new("Frame")
	grid.Name = "Buttons"
	grid.BackgroundTransparency = 1
	grid.AnchorPoint = Vector2.new(1, 1)
	grid.Position = UDim2.new(1, 0, 1, -VITALS)
	grid.Size = UDim2.fromOffset(2 * BUTTON + GAP, 2 * BUTTON + GAP)
	grid.Parent = Reel.safeArea(screen, true)

	local function make(text: string, column: number, row: number): TextButton
		local button = Theme.button(grid, text, Theme.TEXT_SMALL)
		button.Name = text
		button.Position = UDim2.fromOffset(column * (BUTTON + GAP), row * (BUTTON + GAP))
		button.Size = UDim2.fromOffset(BUTTON, BUTTON)
		button.TextWrapped = true
		Theme.brown(button)
		local corner = button:FindFirstChildOfClass("UICorner")
		if corner then
			corner.CornerRadius = UDim.new(0.5, 0)
		end
		return button
	end
	make("Get off", 0, 0).Activated:Connect(actions.getOff)
	whileHeld(make("Look back", 1, 0), actions.lookBack)
	make("Jump", 0, 1).Activated:Connect(actions.jump)
	whileHeld(make("Gallop", 1, 1), actions.gallop)
end

function Hud.show(actions: Actions)
	local function build()
		if gui then
			gui:Destroy()
		end
		local screen = Theme.screen("MountKeys", 4)
		gui = screen
		if Reel.isTouch() then
			touchButtons(screen, actions)
		else
			keyBar(screen)
		end
	end
	Hud.hide()
	build()
	conn = UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(build)
end

function Hud.hide()
	if conn then
		conn:Disconnect()
		conn = nil
	end
	if gui then
		gui:Destroy()
		gui = nil
	end
end

return Hud
