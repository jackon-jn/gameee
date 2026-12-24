--!strict
-- A press of the tool in hand that can be held, whatever the player presses with. Roblox tells a tool about a finger
-- only once it was a quick tap, so on a phone nothing held (a cast's charge, a run of swings) would work without this.
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")

local STILL = 0.1 -- seconds a finger rests before it presses; one that moves off first is turning the camera
local SLIP = 12 -- px a resting finger may wander

type Press = { down: (tool: Tool) -> (), up: () -> () }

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
	local tool = toolInHand()
	if input.UserInputType ~= Enum.UserInputType.Touch or processed or finger or not tool or not presses[tool] then
		return
	end
	finger, fingerTool, start = input, tool, input.Position
	task.delay(STILL, function()
		if finger == input then
			pressDown(input)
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

-- down runs when the player presses with the tool in hand (it may yield), up when they let go.
function ToolPress.bind(tool: Tool, down: (tool: Tool) -> (), up: () -> ())
	presses[tool] = { down = down, up = up }
	tool.Activated:Connect(function()
		if not onTouch() then
			down(tool)
		end
	end)
	tool.Deactivated:Connect(function()
		if not onTouch() then
			up()
		end
	end)
end

UserInputService.InputBegan:Connect(touchBegan)
UserInputService.InputEnded:Connect(touchEnded)

return ToolPress
