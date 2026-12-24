--!strict
-- Tells the player about the body gear an enemy left (docs/MVP-SPEC.md "Body gear"). Wearing it is in the Bag
-- (Bag/LimbSlots).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BodyGear = require(ReplicatedStorage.Shared.BodyGear)
local Items = require(ReplicatedStorage.Shared.Items)
local Net = require(ReplicatedStorage.Shared.Net)
local Banners = require(script.Parent.Banners)
local Sounds = require(script.Parent.Parent.Sounds)
local Theme = require(script.Parent.Parent.Theme)

local System = {}

function System.start()
	Net.onClient("BodyGear.Found", function(id: any)
		if type(id) == "string" and BodyGear.PIECES[id] then
			Sounds.play("PaperRustle")
			Banners.toast((Items :: any)[id].name, "Put it on in your bag", Theme.GOLD)
		end
	end)
end

return System
