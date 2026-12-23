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
PlayerData.register(
	"Appearance",
	{ skin = DEFAULT.skin, face = DEFAULT.face, hair = DEFAULT.hair, outfit = DEFAULT.outfit }
)

local function dress(player: Player)
	local data = PlayerData.get(player)
	local character = player.Character
	if not data or not character or not character:FindFirstChildOfClass("Humanoid") then
		return
	end
	-- A save can name something later removed from the lists.
	local look = if Looks.valid(data.Appearance) then data.Appearance else DEFAULT
	local line = Bloodlines.get(Bloodline.get(player))
	Dress(character, look, if line then line.color else nil)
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
		publish(player, if Looks.valid(data.Appearance) then data.Appearance else DEFAULT)
		dress(player)
	end)
	Bloodline.onRolled(dress)
	Net.on("Appearance.Set", {
		check = function(_player, ...)
			local skin, face, hair, outfit = ...
			return select("#", ...) == 4 and Looks.valid({ skin = skin, face = face, hair = hair, outfit = outfit })
		end,
		perSecond = 2,
	}, function(player, skin, face, hair, outfit)
		local data = PlayerData.get(player)
		if data then
			local look = { skin = skin, face = face, hair = hair, outfit = outfit }
			for kind, id in look do
				data.Appearance[kind] = id
			end
			publish(player, look)
			dress(player)
		end
	end)
end

return Appearance
