--!strict
-- Step 1 of the hero panel, Face & Hair: skin, eyes, mouth, mark, hair and hair colour.
local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Looks = require(ReplicatedStorage.Shared.Looks)
local Page = require(script.Parent.Page)
local Picker = require(script.Parent.Picker)
local Theme = require(script.Parent.Parent.Parent.Theme)
local TomeArt = require(script.Parent.TomeArt)

local SURPRISE = { "skin", "eyes", "mouth", "mark", "hair", "hairColor" }

return function(page: ScrollingFrame, ctx: Page.Context, stage: Picker.Stage): Picker.Step
	local picker = Picker.new(ctx, stage)
	local size = if ctx.compact then 60 else 72

	-- The option's picture over the current skin colour.
	local function face(tile: TextButton, art: Frame, option: Looks.Option)
		if not option.image or option.image == "" then
			tile.Text = "None"
			Picker.fit(tile, 18)
			return
		end
		local skin = Looks.find("skin", ctx.state.look.skin)
		local disc = Page.box(art, "Skin", UDim2.fromScale(0.8, 0.8))
		disc.AnchorPoint = Vector2.new(0.5, 0.5)
		disc.BackgroundColor3 = if skin then skin.color else TomeArt.PAPER
		disc.BackgroundTransparency = 0
		disc.Position = UDim2.fromScale(0.5, 0.5)
		Theme.corner(disc, size)
		TomeArt.picture(disc, option.image)
	end
	local function hair(tile: TextButton, art: Frame, option: Looks.Option)
		if option.asset then
			TomeArt.picture(art, `rbxthumb://type=Asset&id={option.asset}&w=150&h=150`)
		else
			tile.Text = "None"
			Picker.fit(tile, 18)
		end
	end

	local first = picker.colors(page, "skin", "Skin", 1)
	picker.pictures(page, "eyes", "Eyes", 2, size, face, "skin")
	picker.pictures(page, "mouth", "Mouth", 3, size, face, "skin")
	picker.pictures(page, "mark", "Mark", 4, size, face, "skin")
	picker.pictures(page, "hair", "Hair", 5, size, hair)
	picker.colors(page, "hairColor", "Hair colour", 6)
	picker.surprise(page, SURPRISE, 7)

	-- Hair shows white until its texture arrives, so all of it starts loading with the panel.
	task.spawn(function()
		local textures: { string } = {}
		for _, option in Looks.LISTS.hair do
			if option.texture and option.texture ~= "" then
				table.insert(textures, option.texture)
			end
		end
		ContentProvider:PreloadAsync(textures)
	end)

	return { open = picker.sync, first = first }
end
