--!strict
-- The painted plate on the tome's right page: a watercolour of the Central Meadows that inks itself in, drifts very
-- slowly, and takes the colour of the world's hour. For other art, put its id in TomeArt.PLATE (720 x 860).
-- Returns the picture's frame: it is what Continue pulls the player into.
local GuiService = game:GetService("GuiService")
local Lighting = game:GetService("Lighting")
local TweenService = game:GetService("TweenService")

local Page = require(script.Parent.Page)
local Theme = require(script.Parent.Parent.Parent.Theme)
local TomeArt = require(script.Parent.TomeArt)

local CAPTION = "~ The Central Meadows ~"
local INK_SECONDS = 1.4
local DRIFT_SECONDS = 14
local DRIFT_ZOOM = 1.04
local WARM = Color3.fromRGB(255, 216, 172)
local COOL = Color3.fromRGB(168, 190, 236)
-- Hour of the day -> tint of the picture: none by day, warm at dawn and dusk, cool blue at night.
local TINTS: { { hour: number, color: Color3 } } = {
	{ hour = 0, color = COOL },
	{ hour = 4, color = COOL },
	{ hour = 6, color = WARM },
	{ hour = 8, color = Color3.new(1, 1, 1) },
	{ hour = 16.5, color = Color3.new(1, 1, 1) },
	{ hour = 19, color = WARM },
	{ hour = 21, color = COOL },
	{ hour = 24, color = COOL },
}

local function tintAt(hour: number): Color3
	for i = 2, #TINTS do
		local from, to = TINTS[i - 1], TINTS[i]
		if hour <= to.hour then
			return from.color:Lerp(to.color, (hour - from.hour) / (to.hour - from.hour))
		end
	end
	return COOL
end

-- `inked`: the picture is already there (a page turned back to it), so it does not draw itself in again.
return function(parent: Frame, compact: boolean, inked: boolean?): Frame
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
	local frame = Instance.new("Frame")
	frame.Name = "Plate"
	frame.AnchorPoint = Vector2.new(0.5, 0)
	frame.BackgroundTransparency = 1
	frame.ClipsDescendants = true
	frame.Position = UDim2.new(0.5, 0, 0, top)
	frame.Size = UDim2.new(1, 0, 1, -(top + bottom))
	frame.Parent = parent
	local shape = Instance.new("UIAspectRatioConstraint")
	shape.AspectRatio = 720 / 860
	shape.Parent = frame
	local art = TomeArt.picture(frame, TomeArt.PLATE)
	art.Name = "Picture"
	art.AnchorPoint = Vector2.new(0.5, 0.5)
	art.Position = UDim2.fromScale(0.5, 0.5)
	local caption = Page.text(
		parent,
		CAPTION,
		bottom - 6,
		{ size = 20, title = true, color = Theme.MUTED, alignX = Enum.TextXAlignment.Center }
	)
	caption.AnchorPoint = Vector2.new(0, 1)
	caption.Position = UDim2.fromScale(0, 1)
	if GuiService.ReducedMotionEnabled then
		art.ImageColor3 = tintAt(Lighting.ClockTime)
		return frame
	end
	TweenService:Create(
		art,
		TweenInfo.new(DRIFT_SECONDS, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
		{ Size = UDim2.fromScale(DRIFT_ZOOM, DRIFT_ZOOM) }
	):Play()
	art.ImageColor3 = tintAt(Lighting.ClockTime)
	task.spawn(function()
		while art:IsDescendantOf(game) do
			task.wait(1)
			TweenService:Create(art, TweenInfo.new(1), { ImageColor3 = tintAt(Lighting.ClockTime) }):Play()
		end
	end)
	if inked then
		return frame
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
	return frame
end
