--!strict
-- Tells the player about the limb gear a broken enemy dropped. Wearing and repairing it is in the Bag (Bag/LimbSlots).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Items = require(ReplicatedStorage.Shared.Items)
local LimbGear = require(ReplicatedStorage.Shared.LimbGear)
local Net = require(ReplicatedStorage.Shared.Net)
local Banners = require(script.Parent.Banners)
local Sounds = require(script.Parent.Parent.Sounds)
local Theme = require(script.Parent.Parent.Theme)

local System = {}

function System.start()
	Net.onClient("LimbGear.Found", function(id: any)
		local piece = if type(id) == "string" then LimbGear.PIECES[id] else nil
		if not piece then
			return
		end
		Sounds.play("PaperRustle")
		local limb = if piece.group == "Arm" then "an arm" else "a leg"
		Banners.toast(Items[id].name, `Put it on {limb} in your bag`, Theme.GOLD)
	end)
end

return System
