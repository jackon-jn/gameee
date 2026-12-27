--!strict
-- Runs the small World* builders in order (terrain and foliage are chunked, so run those by hand first:
-- WorldTerrain "clear" / "rows a b" / "dress", WorldFoliage "clear" / "rows a b"). Never run it after the plateau step.
-- SpecialSites stands on that finished ground, so it is not in this list: map step 18b is the only way to build it.
local ORDER = {
	-- after this list: WorldHearth, then RealmArt (18h)
	"WorldUnderground",
	"WorldWell",
	"WorldTrapRuins",
	"WorldWaystones",
	"WorldAnomalies",
	"WorldLandmarks",
	"WorldGorge",
	"WorldRoadGrade",
	"WorldLava",
	"WorldCaves",
	"WorldSky",
	"WorldBarriers",
	"WorldZones",
	"WorldPortals",
	"WorldRealms",
	"WorldCoast",
	"WorldSpawnFrame",
	"GoldenVale",
	"Plateau",
	"SkyClouds",
}

return function(Kit: any): string
	local out = {}
	for _, name in ORDER do
		local mod = script.Parent:FindFirstChild(name)
		assert(mod and mod:IsA("ModuleScript"), `WorldAll: no module {name}`)
		table.insert(out, `{name}: {(require :: any)(mod)(Kit)}`)
	end
	return table.concat(out, "; ")
end
