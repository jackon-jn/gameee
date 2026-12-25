--!strict
-- What the rider reads and touches: a key bar at the bottom centre, or on touch buttons in the touch row, where Dash,
-- Surf and the mount's stand on foot, and one above them (Roblox's own jump button makes it jump). Built when a ride starts, rebuilt
-- when the input device changes, gone when the ride ends.
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")

local Reel = require(script.Parent.Parent.Fishing.Reel)
local Theme = require(script.Parent.Parent.Parent.Theme)

local GALLOP_SLOT, LOOK_SLOT, OFF_SLOT = 4, 5, 6 -- in the touch row
local HINT_ROW = 36 -- px of the forge hint and its gap

export type Actions = {
	gallop: (on: boolean) -> (),
	lookBack: (on: boolean) -> (),
	rear: () -> (),
	getOff: () -> (),
}

local KEYS = {
	{ "Gallop", "Shift", "L3" },
	{ "Jump", "Space", "A" },
	{ "Rear", "E", "Y" },
	{ "Look back", "R", "R3" },
	{ "Get off", "Q", "B" },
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
	-- A new player's forge hint has this row, so the keys go one row up.
	local lift = if Players.LocalPlayer:GetAttribute("ForgeHint") then HINT_ROW else 0
	bar.Position = UDim2.new(0.5, 0, 1, -Reel.VITALS - lift)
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
	local function make(text: string, slot: number): TextButton
		local button = Theme.button(screen, text, Theme.TEXT_SMALL)
		button.Name = text
		button.AnchorPoint = Vector2.new(1, 1)
		button.Position = Theme.touchRowPosition(slot)
		button.Size = UDim2.fromOffset(56, 56)
		button.TextWrapped = true
		Theme.brown(button)
		return button
	end
	make("Get off", OFF_SLOT).Activated:Connect(actions.getOff)
	whileHeld(make("Look back", LOOK_SLOT), actions.lookBack)
	local rear = make("Rear", GALLOP_SLOT)
	rear.Position -= UDim2.fromOffset(0, 64)
	rear.Activated:Connect(actions.rear)

	-- A tap turns the gallop on and off, so the thumb is free for the camera.
	local gallop, on = make("Gallop", GALLOP_SLOT), false
	gallop.Activated:Connect(function()
		on = not on
		gallop.TextColor3 = if on then Theme.GOLD else Theme.PARCHMENT
		actions.gallop(on)
	end)
end

function Hud.show(actions: Actions)
	local function build()
		actions.gallop(false) -- the new button starts turned off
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
