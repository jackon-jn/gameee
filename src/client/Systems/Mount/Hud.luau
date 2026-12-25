--!strict
-- What the rider reads and touches: a key bar at the bottom centre, or on touch buttons in the touch row, where Dash,
-- Surf and the mount's stand on foot, and one where the abilities do (Roblox's own jump button makes it jump). Built when
-- a ride starts, rebuilt when the input device changes, gone when the ride ends.
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")

local CombatHud = require(script.Parent.Parent.CombatHud)
local Reel = require(script.Parent.Parent.Fishing.Reel)
local Theme = require(script.Parent.Parent.Parent.Theme)

local GALLOP_SLOT, LOOK_SLOT, OFF_SLOT = 4, 5, 6 -- in the touch row
local HINT_ROW = 36 -- px of the forge hint and its gap

export type Actions = {
	gallop: (on: boolean) -> (),
	lookBack: (on: boolean) -> (),
	rear: () -> (), -- land mounts
	dive: (on: boolean) -> (), -- sea mounts
	getOff: () -> (),
}

local LOOK, OFF = { "Look back", "R", "R3" }, { "Get off", "Q", "B" }
local KEYS = {
	Land = { { "Gallop", "Shift", "L3" }, { "Jump", "Space", "A" }, { "Rear", "E", "Y" }, LOOK, OFF },
	Water = { { "Race", "Shift", "L3" }, { "Leap", "Space", "A" }, { "Dive", "C", "X" }, LOOK, OFF },
}

local Hud = {}

local gui: ScreenGui? = nil
local conns: { RBXScriptConnection } = {}

local function keyBar(screen: ScreenGui, keys: { { string } })
	local pad = UserInputService.PreferredInput == Enum.PreferredInput.Gamepad
	local words = {}
	for _, key in keys do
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

-- Returns the function that puts the buttons in their places, for a screen that changes size.
local function touchButtons(screen: ScreenGui, kind: string, actions: Actions): () -> ()
	local function make(text: string): TextButton
		local button = Theme.button(screen, text, Theme.TEXT_SMALL)
		button.Name = text
		button.AnchorPoint = Vector2.new(1, 1)
		button.Size = UDim2.fromOffset(56, 56)
		button.TextWrapped = true
		Theme.brown(button)
		return button
	end
	local getOff, lookBack = make("Get off"), make("Look back")
	getOff.Activated:Connect(actions.getOff)
	whileHeld(lookBack, actions.lookBack)
	local own = make(if kind == "Water" then "Dive" else "Rear")
	if kind == "Water" then
		whileHeld(own, actions.dive)
	else
		own.Activated:Connect(actions.rear)
	end

	-- A tap turns the gallop on and off, so the thumb is free for the camera.
	local gallop, on = make(if kind == "Water" then "Race" else "Gallop"), false
	gallop.Activated:Connect(function()
		on = not on
		gallop.TextColor3 = if on then Theme.GOLD else Theme.PARCHMENT
		actions.gallop(on)
	end)

	local function place()
		gallop.Position = Theme.touchRowPosition(GALLOP_SLOT)
		lookBack.Position = Theme.touchRowPosition(LOOK_SLOT)
		getOff.Position = Theme.touchRowPosition(OFF_SLOT)
		own.Position = CombatHud.riderSpot()
	end
	place()
	return place
end

function Hud.show(kind: "Land" | "Water", actions: Actions)
	local place: (() -> ())? = nil
	-- the camera's size and the screens' sizes change one after the other, and the places are made from both
	local function placeAgain()
		if place then
			place()
		end
	end
	local function build()
		actions.gallop(false) -- the new buttons start turned off
		actions.dive(false)
		if gui then
			gui:Destroy()
		end
		local screen = Theme.screen("MountKeys", 4)
		gui = screen
		if Reel.isTouch() then
			place = touchButtons(screen, kind, actions)
			screen:GetPropertyChangedSignal("AbsoluteSize"):Connect(placeAgain)
		else
			place = nil
			keyBar(screen, KEYS[kind])
		end
	end
	Hud.hide()
	build()
	table.insert(conns, UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(build))
	table.insert(conns, workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(placeAgain))
end

function Hud.hide()
	for _, conn in conns do
		conn:Disconnect()
	end
	table.clear(conns)
	if gui then
		gui:Destroy()
		gui = nil
	end
end

return Hud
