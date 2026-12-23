--!strict
-- The Bag's motion: equipment slots fade and pop in one after another, the panel and the stats sheet slide in from
-- the right, the screen's edges darken, cells pop when a tab turns; closing plays it back together. A new move cancels the last one, and
-- reduced motion jumps to the end. Times: InventoryConfig.TIME.
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local InventoryConfig = require(ReplicatedStorage.Shared.InventoryConfig)

local TIME = InventoryConfig.TIME

export type Slider = { frame: GuiObject, shown: UDim2, hidden: UDim2 }
export type Parts = { slots: CanvasGroup, slotScales: { UIScale }, sliders: { Slider }, shades: { Frame } }

local InventoryAnimator = {}

local running: { Tween } = {}
local move = 0 -- the current open or close; an older one's Completed is ignored

local function play(target: Instance, info: TweenInfo, goal: { [string]: any }): Tween
	local tween = TweenService:Create(target, info, goal)
	table.insert(running, tween)
	tween:Play()
	return tween
end

local function begin(): number
	for _, tween in running do
		tween:Cancel()
	end
	table.clear(running)
	move += 1
	return move
end

local function settle(parts: Parts, open: boolean)
	parts.slots.GroupTransparency = if open then 0 else 1
	for _, scale in parts.slotScales do
		scale.Scale = 1
	end
	for _, slider in parts.sliders do
		slider.frame.Position = if open then slider.shown else slider.hidden
	end
	for _, shade in parts.shades do
		shade.BackgroundTransparency = if open then 0 else 1
	end
end

function InventoryAnimator.open(parts: Parts)
	begin()
	if GuiService.ReducedMotionEnabled then
		settle(parts, true)
		return
	end
	for _, shade in parts.shades do
		play(shade, TweenInfo.new(TIME.camera), { BackgroundTransparency = 0 })
	end
	play(
		parts.slots,
		TweenInfo.new(TIME.pop, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0, false, TIME.slotsDelay),
		{ GroupTransparency = 0 }
	)
	for i, scale in parts.slotScales do
		scale.Scale = 0.7
		local delay = TIME.slotsDelay + (i - 1) * TIME.slotStagger
		play(
			scale,
			TweenInfo.new(TIME.pop, Enum.EasingStyle.Back, Enum.EasingDirection.Out, 0, false, delay),
			{ Scale = 1 }
		)
	end
	for i, slider in parts.sliders do
		local delay = TIME.panelDelay + (i - 1) * 0.06
		play(
			slider.frame,
			TweenInfo.new(TIME.panel, Enum.EasingStyle.Quint, Enum.EasingDirection.Out, 0, false, delay),
			{ Position = slider.shown }
		)
	end
end

function InventoryAnimator.close(parts: Parts, instant: boolean, done: () -> ())
	local mine = begin()
	if instant or GuiService.ReducedMotionEnabled then
		settle(parts, false)
		done()
		return
	end
	local info = TweenInfo.new(TIME.close, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	play(parts.slots, TweenInfo.new(TIME.close * 0.6), { GroupTransparency = 1 })
	for _, slider in parts.sliders do
		play(slider.frame, info, { Position = slider.hidden })
	end
	for _, shade in parts.shades do
		play(shade, info, { BackgroundTransparency = 1 })
	end
	task.delay(TIME.close, function()
		if move == mine then
			settle(parts, false)
			done()
		end
	end)
end

-- Jumps to the open or closed pose, for a layout change.
function InventoryAnimator.settle(parts: Parts, open: boolean)
	begin()
	settle(parts, open)
end

-- A tab turned: the filled cells pop in reading order.
function InventoryAnimator.pop(scales: { UIScale })
	if GuiService.ReducedMotionEnabled then
		return
	end
	for i, scale in scales do
		scale.Scale = 0.8
		TweenService:Create(
			scale,
			TweenInfo.new(
				TIME.pop,
				Enum.EasingStyle.Back,
				Enum.EasingDirection.Out,
				0,
				false,
				(i - 1) * TIME.cellStagger
			),
			{ Scale = 1 }
		):Play()
	end
end

return InventoryAnimator
