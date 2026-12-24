--!strict
-- Step 2 of the hero panel, Attire & Movement: shirt, trousers, their colours, the accessory, the trim colour, and
-- Idle / Walk / Run previews on the stage (nothing of that is saved).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Looks = require(ReplicatedStorage.Shared.Looks)
local HeroStage = require(script.Parent.HeroStage)
local Page = require(script.Parent.Page)
local Picker = require(script.Parent.Picker)
local Theme = require(script.Parent.Parent.Parent.Theme)

local SURPRISE = { "shirt", "shirtColor", "trousers", "trousersColor", "accessory", "accent" }
local CLIPS: { Looks.Option } =
	{ { id = "Idle", name = "Idle" }, { id = "Walk", name = "Walk" }, { id = "Run", name = "Run" } }

-- A cut of the clothes template (an R6 shirt and pants layout), tinted by the picked colour.
local function cut(parent: Instance, image: string, at: Vector2, size: Vector2, color: Color3): ImageLabel
	local label = Instance.new("ImageLabel")
	label.BackgroundTransparency = 1
	label.Image = image
	label.ImageColor3 = color
	label.ImageRectOffset = at
	label.ImageRectSize = size
	label.Size = UDim2.fromScale(1, 1)
	label.Parent = parent
	return label
end

return function(page: ScrollingFrame, ctx: Page.Context, stage: HeroStage.Stage): Picker.Step
	local picker = Picker.new(ctx, stage)
	local size = if ctx.compact then 60 else 72
	local state = ctx.state

	local function colorOf(kind: string): Color3
		local option = Looks.find(kind, (state.look :: any)[kind])
		return if option and option.color then option.color else Color3.new(1, 1, 1)
	end
	-- The art on top, the option's name under it.
	local function framed(art: Frame, option: Looks.Option): Frame
		local picture = Page.box(art, "Picture", UDim2.fromScale(0.8, 0.7))
		picture.AnchorPoint = Vector2.new(0.5, 0)
		picture.Position = UDim2.fromScale(0.5, 0.04)
		local ratio = Instance.new("UIAspectRatioConstraint")
		ratio.Parent = picture
		local words = Page.text(art, option.name, 0, { size = 13, alignX = Enum.TextXAlignment.Center })
		words.AnchorPoint = Vector2.new(0.5, 1)
		words.Position = UDim2.new(0.5, 0, 1, -2)
		words.Size = UDim2.new(1, -4, 0.24, 0)
		words.TextColor3 = Theme.INK_TEXT
		words.TextStrokeTransparency = 1
		Picker.fit(words, 13)
		return picture
	end
	local function shirt(_tile: TextButton, art: Frame, option: Looks.Option)
		cut(framed(art, option), option.image or "", Vector2.new(231, 74), Vector2.new(128, 128), colorOf("shirtColor"))
	end
	local function trousers(_tile: TextButton, art: Frame, option: Looks.Option)
		local picture = framed(art, option)
		local color = colorOf("trousersColor")
		-- the right leg's front on the viewer's left, the left leg's on the right
		for i, x in { 217, 308 } do
			local half = cut(picture, option.image or "", Vector2.new(x, 355), Vector2.new(64, 128), color)
			half.Position = UDim2.fromScale((i - 1) / 2, 0)
			half.Size = UDim2.fromScale(0.5, 1)
		end
	end

	picker.pictures(page, "shirt", "Shirt", 1, size, shirt, "shirtColor")
	local first = picker.colors(page, "shirtColor", "Shirt colour", 2)
	picker.pictures(page, "trousers", "Trousers", 3, size, trousers, "trousersColor")
	picker.colors(page, "trousersColor", "Trousers colour", 4)
	local markAccessory = picker.buttons(page, "Accessory", 5, Looks.LISTS.accessory, 3, function(id)
		picker.apply({ accessory = id })
	end)
	picker.watch({
		kind = "accessory",
		mark = function()
			markAccessory(state.look.accessory)
		end,
	})
	picker.colors(page, "accent", "Trim colour", 6)
	local markClip: (string) -> ()
	markClip = picker.buttons(page, "Movement", 7, CLIPS, 3, function(id)
		markClip(id)
		stage.preview(id :: any)
	end)
	picker.surprise(page, SURPRISE, 8)

	return {
		open = function()
			picker.sync()
			markClip("Idle")
			stage.preview("Idle")
		end,
		first = first,
	}
end
