--!strict
-- A press of the tool in hand that can be held, whatever the player presses with. Roblox tells a tool about a finger
-- only once it was a quick tap, so on a phone nothing held (a cast's charge, a run of swings) would work without this.
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")

local STILL = 0.2 -- seconds a finger rests before it presses; one that moves off first is turning the camera
local SLIP = 12 -- px a resting finger may wander
local STICKS = { DynamicThumbstickFrame = true, ThumbstickFrame = true } -- Roblox's own movement sticks

type Press = { down: (tool: Tool) -> (), up: () -> (), atOnce: (() -> boolean)? }

local player = Players.LocalPlayer
local presses: { [Tool]: Press } = setmetatable({}, { __mode = "k" }) :: any
local finger: InputObject? -- the one touch that is the press; more fingers are left alone
local fingerTool: Tool?
local start = Vector3.zero
local held: Press?

local ToolPress = {}

local function toolInHand(): Tool?
	local character = player.Character
	return character and character:FindFirstChildOfClass("Tool")
end

local function onTouch()
	return UserInputService.PreferredInput == Enum.PreferredInput.Touch
end

-- The movement stick never marks its touches as processed, so a walking thumb looks like one on the open view.
local function onStick(input: InputObject)
	local gui = player:FindFirstChildOfClass("PlayerGui")
	for _, object in gui and gui:GetGuiObjectsAtPosition(input.Position.X, input.Position.Y) or {} do
		if STICKS[object.Name] then
			return true
		end
	end
	return false
end

-- Presses the tool if the finger that asks is still resting on it.
local function pressDown(input: InputObject)
	local tool = fingerTool
	local press = tool and presses[tool]
	if held or not tool or not press or toolInHand() ~= tool or (input.Position - start).Magnitude > SLIP then
		return
	end
	held = press
	task.spawn(press.down, tool)
end

local function touchBegan(input: InputObject, processed: boolean)
	if input.UserInputType ~= Enum.UserInputType.Touch or processed or finger then
		return
	end
	local tool = toolInHand()
	if not tool or not presses[tool] or onStick(input) then
		return
	end
	finger, fingerTool, start = input, tool, input.Position
	local atOnce = presses[tool].atOnce
	task.delay(if atOnce and atOnce() then 0 else STILL, function()
		if finger ~= input then
			return
		end
		pressDown(input)
		if not held then
			finger, fingerTool = nil, nil -- it moved off: letting go near the start is no tap either
		end
	end)
end

local function touchEnded(input: InputObject)
	if input ~= finger then
		return
	end
	pressDown(input) -- a tap shorter than the wait
	finger, fingerTool = nil, nil
	local press = held
	held = nil
	if press then
		press.up()
	end
end

-- down runs when the player presses with the tool in hand (it may yield), up when they let go. atOnce says when a
-- finger counts without the wait, for moments where timing matters more than turning the camera. With the map or the
-- book out (HeldPaper) a press beside the sheet turns the view, so it never reaches the tool.
function ToolPress.bind(tool: Tool, down: (tool: Tool) -> (), up: () -> (), atOnce: (() -> boolean)?)
	local function pressed(which: Tool)
		if not player:GetAttribute("Reading") then
			down(which)
		end
	end
	presses[tool] = { down = pressed, up = up, atOnce = atOnce }
	tool.Activated:Connect(function()
		if not onTouch() then
			pressed(tool)
		end
	end)
	tool.Deactivated:Connect(function()
		if not onTouch() then
			up()
		end
	end)
end

-- A sheet under the pointer keeps the letting go from the tool, so opening one lets go of a held button.
player:GetAttributeChangedSignal("Reading"):Connect(function()
	local tool = toolInHand()
	local press = tool and presses[tool]
	if press and player:GetAttribute("Reading") then
		press.up()
	end
end)
UserInputService.InputBegan:Connect(touchBegan)
UserInputService.InputEnded:Connect(touchEnded)

return ToolPress
