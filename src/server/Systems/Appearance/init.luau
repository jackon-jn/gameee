--!strict
-- The player's look (saved key "Appearance"; docs/MVP-SPEC.md "Tome menu"): picked in the tome menu, checked against
-- Shared.Looks, saved, and put on the character at every spawn and after every bloodline roll.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Bloodlines = require(ReplicatedStorage.Shared.Bloodlines)
local Dress = require(ReplicatedStorage.Shared.Dress)
local Looks = require(ReplicatedStorage.Shared.Looks)
local Net = require(ReplicatedStorage.Shared.Net)
local Bloodline = require(script.Parent.Bloodline)
local PlayerData = require(script.Parent.PlayerData)

local Appearance = {}

local DEFAULT = Looks.DEFAULT
PlayerData.register("Appearance", {
	skin = DEFAULT.skin,
	eyes = DEFAULT.eyes,
	mouth = DEFAULT.mouth,
	mark = DEFAULT.mark,
	hair = DEFAULT.hair,
	hairColor = DEFAULT.hairColor,
	shirt = DEFAULT.shirt,
	shirtColor = DEFAULT.shirtColor,
	trousers = DEFAULT.trousers,
	trousersColor = DEFAULT.trousersColor,
	accessory = DEFAULT.accessory,
	accent = DEFAULT.accent,
	first = DEFAULT.first,
	last = DEFAULT.last,
})

local function dress(player: Player)
	local data = PlayerData.get(player)
	local character = player.Character
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	if not data or not character or not humanoid then
		return
	end
	-- A save can name something later removed from the lists.
	local look = Looks.clean(data.Appearance)
	local line = Bloodlines.get(Bloodline.get(player))
	Dress(character, look, if line then line.color else nil)
	local name = Looks.fullName(look)
	humanoid.DisplayName = if name ~= "" then name else player.DisplayName
end

-- Tells the menu what is saved, one attribute per part of the look.
local function publish(player: Player, look: Looks.Look)
	for _, kind in Looks.KINDS do
		player:SetAttribute(`Look_{kind}`, (look :: any)[kind])
	end
end

function Appearance.start()
	local function onPlayer(player: Player)
		player.CharacterAppearanceLoaded:Connect(function()
			dress(player)
		end)
		player.CharacterAdded:Connect(function()
			dress(player)
		end)
		dress(player)
	end
	Players.PlayerAdded:Connect(onPlayer)
	for _, player in Players:GetPlayers() do
		onPlayer(player)
	end
	PlayerData.onLoaded(function(player, data)
		publish(player, Looks.clean(data.Appearance))
		dress(player)
	end)
	Bloodline.onRolled(dress)
	Net.on("Appearance.Set", {
		check = function(_player, ...)
			return select("#", ...) == 1 and Looks.valid((...))
		end,
		perSecond = 2,
	}, function(player, sent)
		local data = PlayerData.get(player)
		if data then
			local look = Looks.clean(sent) -- never the client's own table
			data.Appearance = look
			publish(player, look)
			dress(player)
		end
	end)
end

return Appearance
