--!strict
-- The ink plate on the tome's right page: a drawing of the Central Meadows that inks itself in. For other art, put its
-- id in TomeArt.PLATE (about 5:6, clear behind the ink).
local GuiService = game:GetService("GuiService")
local TweenService = game:GetService("TweenService")

local Page = require(script.Parent.Page)
local Theme = require(script.Parent.Parent.Parent.Theme)
local TomeArt = require(script.Parent.TomeArt)

local CAPTION = "~ The Central Meadows ~"
local INK_SECONDS = 1.4

return function(parent: Frame, compact: boolean)
	local top = if compact then 0 else 44
	local bottom = if compact then 24 else 34
	if not compact then
		Page.text(
			parent,
			"PLATE I",
			20,
			{ size = 15, title = true, color = Theme.MUTED, alignX = Enum.TextXAlignment.Center }
		)
		local rule = Page.rule(parent, 120)
		rule.AnchorPoint = Vector2.new(0.5, 0)
		rule.Position = UDim2.new(0.5, 0, 0, 24)
	end
	local art = TomeArt.picture(parent, TomeArt.PLATE)
	art.Name = "Plate"
	art.Position = UDim2.fromOffset(0, top)
	art.ScaleType = Enum.ScaleType.Fit
	art.Size = UDim2.new(1, 0, 1, -(top + bottom))
	local caption = Page.text(
		parent,
		CAPTION,
		bottom - 6,
		{ size = 20, title = true, color = Theme.MUTED, alignX = Enum.TextXAlignment.Center }
	)
	caption.AnchorPoint = Vector2.new(0, 1)
	caption.Position = UDim2.fromScale(0, 1)
	if GuiService.ReducedMotionEnabled then
		return
	end
	local ink = Instance.new("UIGradient")
	ink.Rotation = 75
	ink.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.4, 0),
		NumberSequenceKeypoint.new(0.6, 1),
		NumberSequenceKeypoint.new(1, 1),
	})
	ink.Offset = Vector2.new(0, -0.7)
	ink.Parent = art
	local tween = TweenService:Create(
		ink,
		TweenInfo.new(INK_SECONDS, Enum.EasingStyle.Sine, Enum.EasingDirection.Out),
		{ Offset = Vector2.new(0, 0.7) }
	)
	tween.Completed:Once(function()
		ink:Destroy()
	end)
	tween:Play()
end
