--!strict
-- The special places: Hilltop Shrine, Temple Ruins, the Sealed Catacombs, the Crystal Mine Gate, the volcano ring
-- round Cinderhold and its landing on the west coast. Positions and sizes come from SpecialSitesRuins and
-- SpecialSitesVolcano; this module only makes the parts.
-- MB("SpecialSites") builds the greybox: grey walls, green floors, blue route, yellow things to use, red danger,
-- purple landmark masses. MB("SpecialSites", "art") builds the same pieces in the colours of each place, with lamps.
-- Things to use are plain blocks with a `PlannedUse` attribute: no live tag goes on before the real object stands.
-- Rebuilds Workspace.Map.SpecialSites and touches nothing else. Run it after the terrain and plateau steps and before
-- WorldZones, WorldGrass, WorldHearth and TriCut.
local rgb = Color3.fromRGB

local GREYBOX: { [string]: Color3 } = {
	Wall = rgb(150, 150, 150),
	Walk = rgb(96, 170, 96),
	Route = rgb(70, 120, 220),
	Use = rgb(240, 200, 50),
	Danger = rgb(210, 50, 50),
	Mass = rgb(140, 90, 180),
}
local TRIANGLES: { [string]: number } = { Block = 12, Wedge = 8, Cylinder = 96 }

return function(Kit: any, mode: string?): string
	assert(mode == nil or mode == "art", `SpecialSites: unknown mode {mode}`)
	local art = mode == "art"
	local L: any = Kit.shared("WorldLayout")
	local area = Kit.area("SpecialSites", "jackon-jn")
	Kit.clear(area)
	area:SetAttribute("Greybox", not art)

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { workspace.Terrain }
	params.IgnoreWater = true
	local function ground(x: number, z: number): number
		local hit = workspace:Raycast(Vector3.new(x, 1500, z), Vector3.new(0, -2000, 0), params)
		assert(hit, `SpecialSites: no terrain at {x}, {z}`)
		return hit.Position.Y
	end

	local report = {}
	for _, layout in { script.Parent.SpecialSitesRuins, script.Parent.SpecialSitesVolcano } do
		for _, site in (require :: any)(layout)(ground, L) do
			local folder = Kit.folder(area, site.name)
			local triangles, lights = 0, 0
			for _, row in site.rows do
				local make = if row.shape == "Wedge" then Kit.wedge else Kit.part
				local part = make(folder, row.name, row.size, row.cf, "HPaper", row.solid)
				if row.shape == "Cylinder" then
					part.Shape = Enum.PartType.Cylinder
				end
				part.Color = if art then site.tones[row.tone] else GREYBOX[row.role]
				if row.use then
					part:SetAttribute("PlannedUse", row.use)
				end
				if art and row.lamp then
					Kit.light(part, site.tones.lamp, row.lamp, 1)
					lights += 1
				end
				triangles += TRIANGLES[row.shape]
			end
			table.insert(report, `{site.name} {#site.rows} parts, {triangles} triangles, {lights} lights`)
		end
	end
	return `SpecialSites {if art then "art" else "greybox"}: {table.concat(report, "; ")}`
end
