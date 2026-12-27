--!strict
-- What all gathering shares on the client (docs/MVP-SPEC.md "Gathering"): says what was gathered, or why nothing was.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GatheringConfig = require(ReplicatedStorage.Shared.GatheringConfig)
local Items = require(ReplicatedStorage.Shared.Items)
local Net = require(ReplicatedStorage.Shared.Net)
local Banners = require(script.Parent.Banners)

local tips: { [string]: string } = {}
for _, find in GatheringConfig.FINDS do
	tips[find.item] = find.tip
end

local Gathering = {}

function Gathering.start()
	Net.onClient("Gathering.Got", function(itemId: unknown, n: unknown, note: unknown)
		if type(itemId) ~= "string" or type(n) ~= "number" then
			return
		end
		local item = Items[itemId]
		if not item then
			return
		end
		if note == "rest" then
			Banners.toast("Enough for now", `The land gives again in {n} min`)
		elseif note == "full" then
			Banners.toast("Your bag is full", `No room for {item.name}`)
		else
			Banners.gain(item.name, n, if note == "new" then tips[itemId] else nil, nil, itemId)
		end
	end)
end

return Gathering
