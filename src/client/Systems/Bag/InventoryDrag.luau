--!strict
-- Dragging an item out of the Bag's grid: the mouse lifts it after a few pixels, a finger after a short hold (a quick
-- swipe scrolls the grid instead). A copy of its icon follows the pointer until it is let go. Input is only listened
-- to between a press and its release.
local UserInputService = game:GetService("UserInputService")

local Theme = require(script.Parent.Parent.Parent.Theme)

local MOUSE_MOVE = 8 -- px before a press is a drag
local TOUCH_HOLD = 0.3 -- seconds
local TOUCH_SLACK = 10 -- px a holding finger may wander
local GHOST = 48 -- px
local ORDER = 23 -- over the docked hotbar

local InventoryDrag = {}

local connections: { RBXScriptConnection } = {}
local ghostGui: ScreenGui? = nil
local grid: ScrollingFrame? = nil
local press = 0 -- counts presses, so an old hold timer knows it is late
local dragging = false

-- True from the lift until just after the drop, so the click that ends a drag is not taken as a click.
function InventoryDrag.active(): boolean
	return dragging
end

function InventoryDrag.cancel()
	press += 1
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
	if ghostGui then
		ghostGui:Destroy()
		ghostGui = nil
	end
	if grid then
		grid.ScrollingEnabled = true
		grid = nil
	end
	if dragging then
		local mine = press
		task.delay(0.1, function()
			if press == mine then
				dragging = false
			end
		end)
	end
end

-- Call from a cell's InputBegan. `lifted` runs when the press becomes a drag, `dropped` with the point where it ends.
function InventoryDrag.press(
	input: InputObject,
	scroller: ScrollingFrame,
	icon: ImageLabel,
	lifted: () -> (),
	dropped: (x: number, y: number) -> ()
)
	local touch = input.UserInputType == Enum.UserInputType.Touch
	if not touch and input.UserInputType ~= Enum.UserInputType.MouseButton1 then
		return
	end
	if input.UserInputState ~= Enum.UserInputState.Begin then
		return -- a finger already down that slid onto another cell: InputBegan fires for that too
	end
	InventoryDrag.cancel()
	dragging = false
	local mine = press
	local from = input.Position
	local ghost: ImageLabel? = nil

	local function follow(at: Vector3)
		if ghost and ghostGui then
			local origin = ghostGui.AbsolutePosition
			ghost.Position = UDim2.fromOffset(at.X - origin.X, at.Y - origin.Y)
		end
	end
	local function lift(at: Vector3)
		dragging = true
		grid = scroller
		scroller.ScrollingEnabled = false
		local gui = Theme.screen("BagDrag", ORDER)
		ghostGui = gui
		local copy = icon:Clone()
		copy.AnchorPoint = Vector2.new(0.5, 0.5)
		copy.Size = UDim2.fromOffset(GHOST, GHOST)
		copy.ImageTransparency = 0.1
		copy.Parent = gui
		ghost = copy
		follow(at)
		lifted()
	end

	table.insert(
		connections,
		UserInputService.InputChanged:Connect(function(changed: InputObject)
			if changed ~= input and (touch or changed.UserInputType ~= Enum.UserInputType.MouseMovement) then
				return
			end
			local moved = (changed.Position - from).Magnitude
			if dragging then
				follow(changed.Position)
			elseif touch and moved > TOUCH_SLACK then
				InventoryDrag.cancel() -- a swipe: the grid scrolls
			elseif not touch and moved > MOUSE_MOVE then
				lift(changed.Position)
			end
		end)
	)
	table.insert(
		connections,
		UserInputService.InputEnded:Connect(function(ended: InputObject)
			if ended ~= input and (touch or ended.UserInputType ~= Enum.UserInputType.MouseButton1) then
				return
			end
			local wasDragging = dragging
			InventoryDrag.cancel()
			if wasDragging then
				dropped(ended.Position.X, ended.Position.Y)
			end
		end)
	)
	if touch then
		task.delay(TOUCH_HOLD, function()
			if press == mine and not dragging then
				lift(input.Position)
			end
		end)
	end
end

return InventoryDrag
