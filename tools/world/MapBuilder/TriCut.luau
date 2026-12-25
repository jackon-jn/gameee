--!strict
-- Triangle cuts for the arrival view (Edit mode, saved with the place): the folders full of small dressing get the
-- FarCull tag, so the lower quality tiers hide their small models far away (client Quality/FarCull), and tiny parts in
-- them stop casting shadows. Only folders whose Owner is jackon-jn. What it changed is marked, so it can be undone.
--   MapBuilder("TriCut")   MapBuilder("TriCut", "revert")
local CollectionService = game:GetService("CollectionService")

local FOLDERS = {
	SpawnHub = {
		"Terraces",
		"CapitalStreet",
		"SpawnGrove",
		"Streets",
		"BookTowerEntrance",
		"WestDistrict",
		"EastDistrict",
	},
	OpenWorld = { "MicroPois", "KitDress", "WildSites", "RoadsideProps" },
	GoldenVale = { "Village" },
}
local TINY = 3 -- studs: a part no larger than this casts no shadow worth its draw
local TAGGED, UNSHADOWED = "TriCutTag", "TriCutShadow"

return function(_: any, mode: string?): string
	assert(mode == nil or mode == "revert", `TriCut: unknown mode {mode}`)
	local map = workspace:FindFirstChild("Map") :: Instance
	local folders, parts = 0, 0
	for areaName, names in FOLDERS do
		local area = map:FindFirstChild(areaName)
		for _, name in names do
			local folder = area and area:FindFirstChild(name)
			if not area or not folder then
				continue
			end
			if (folder:GetAttribute("Owner") or area:GetAttribute("Owner")) ~= "jackon-jn" then
				continue
			end
			if mode == "revert" then
				if folder:GetAttribute(TAGGED) then
					CollectionService:RemoveTag(folder, "FarCull")
					folder:SetAttribute(TAGGED, nil)
					folders += 1
				end
			elseif not CollectionService:HasTag(folder, "FarCull") then
				CollectionService:AddTag(folder, "FarCull")
				folder:SetAttribute(TAGGED, true)
				folders += 1
			end
			for _, d in folder:GetDescendants() do
				if not d:IsA("BasePart") then
					continue
				end
				if mode == "revert" then
					if d:GetAttribute(UNSHADOWED) then
						d.CastShadow = true
						d:SetAttribute(UNSHADOWED, nil)
						parts += 1
					end
				elseif d.CastShadow and math.max(d.Size.X, d.Size.Y, d.Size.Z) <= TINY then
					d.CastShadow = false
					d:SetAttribute(UNSHADOWED, true)
					parts += 1
				end
			end
		end
	end
	return `TriCut{if mode then " reverted" else ""}: {folders} folders, {parts} parts`
end
