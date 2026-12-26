--!strict
-- Runs every Hub* builder in order (each clears and rebuilds its own SpawnHub folder). In Studio prefer running
-- them one at a time through MapBuilder so a long build never freezes the editor. Needs WorldTerrain first: the
-- buildings are built on flat ground and VillageLift moves them onto the hillside; the ground pieces after it
-- follow the built terrain, and HubLamps skips spots the lifted buildings stand on. HubVillage swaps the lifted shop
-- shells for the Sanctuary Village kit buildings (run HubVillage "assemble" once after a kit import).
local ORDER = {
	"HubCentre",
	"HubBookTower",
	"HubWest",
	"HubEast",
	"HubPlayground",
	"HubSecrets",
	"VillageLift",
	"HubVillage",
	"HubGround",
	"HubLamps",
	"HubTerraces",
	"HubKitDress",
	"CapitalStreet", -- after the builders above: it clears its lots of what they put there
	"UpperTown",
	"CapitalTwins", -- repaints three houses of HubKitDress
	"TowerRead", -- after HubBookTower; says "no tower kit" and does nothing until landmark_dress has made the kit
	"CapitalLooks", -- repaints what the others left in the old photo looks
	"HillPlants", -- last: recolours plants the others (and OpenWorld) planted
}

return function(Kit: any): string
	local out = {}
	for _, name in ORDER do
		local mod = script.Parent:FindFirstChild(name)
		assert(mod and mod:IsA("ModuleScript"), `HubAll: no module {name}`)
		table.insert(out, `{name}: {(require :: any)(mod)(Kit)}`)
	end
	return table.concat(out, "; ")
end
