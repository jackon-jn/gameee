--!strict
-- The special places: Hilltop Shrine, Temple Ruins, the Sealed Catacombs, the Crystal Mine Gate, the volcano ring
-- round Cinderhold and its landing on the west coast. Positions and sizes come from SpecialSitesRuins and
-- SpecialSitesVolcano; this module only makes the parts.
-- MB("SpecialSites") builds the greybox: grey walls, green floors, blue route, yellow things to use, red danger,
-- purple landmark masses, orange frames. MB("SpecialSites", "art") builds the same pieces in the colours of each
-- place, with lamps.
-- Things to use are plain blocks with a `PlannedUse` attribute: no live tag goes on before the real object stands.
-- Replaces Workspace.Map.SpecialSites and touches nothing else. Map step 18b is the only way to build it: that step
-- runs after the plateau step and before WorldZones, WorldGrass, WorldHearth and TriCut. WorldAll does not build it.
local rgb = Color3.fromRGB

local GREYBOX: { [string]: Color3 } = {
	Wall = rgb(150, 150, 150),
	Walk = rgb(96, 170, 96),
	Route = rgb(70, 120, 220),
	Use = rgb(240, 200, 50),
	Danger = rgb(210, 50, 50),
	Mass = rgb(140, 90, 180),
	Frame = rgb(230, 130, 50),
}
local TRIANGLES: { [string]: number } = { Block = 12, Wedge = 8, CornerWedge = 6, Cylinder = 96 }
-- Thin dressing: its shadow costs a draw and shows nothing.
local NO_SHADOW = { TrailFlag = true, Fern = true, GraveGrass = true, GraveFlower = true, DryGrass = true }
local OWNER = "jackon-jn"

return function(Kit: any, mode: string?): string
	assert(mode == nil or mode == "art", `SpecialSites: unknown mode {mode}`)
	local art = mode == "art"
	local L: any = Kit.shared("WorldLayout")
	local map = workspace:FindFirstChild("Map")
	assert(map, "SpecialSites: no Workspace.Map")
	local old = map:FindFirstChild("SpecialSites")
	local owner = if old then old:GetAttribute("Owner") else OWNER
	assert(
		owner == OWNER,
		`SpecialSites: Workspace.Map.SpecialSites belongs to {owner}, not to {OWNER}: nothing changed`
	)

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { workspace.Terrain }
	params.IgnoreWater = true
	local function ground(x: number, z: number): number
		local hit = workspace:Raycast(Vector3.new(x, 1500, z), Vector3.new(0, -2000, 0), params)
		assert(hit, `SpecialSites: no terrain at {x}, {z}`)
		return hit.Position.Y
	end

	-- The old area goes only when the new one is complete: an error on the way leaves the map as it was.
	local sites = {}
	for _, layout in { script.Parent.SpecialSitesRuins, script.Parent.SpecialSitesVolcano } do
		for _, site in (require :: any)(layout)(ground, L) do
			table.insert(sites, site)
		end
	end

	local area = Instance.new("Folder")
	area.Name = "SpecialSites"
	area:SetAttribute("Owner", OWNER)
	area:SetAttribute("Greybox", not art)
	local report = {}
	for _, site in sites do
		local folder = Kit.folder(area, site.name)
		-- The masses are the outline seen from beyond the streaming radius (600): the only thing that is always there.
		local far = Kit.model(folder, "Far")
		far.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
		local triangles, lights = 0, 0
		for _, row in site.rows do
			local make = if row.shape == "Wedge" then Kit.wedge else Kit.part
			local home = if row.role == "Mass" or row.role == "Frame" then far else folder
			local part = make(home, row.name, row.size, row.cf, "HPaper", row.solid)
			if row.shape == "Cylinder" or row.shape == "CornerWedge" then
				part.Shape = (Enum.PartType :: any)[row.shape]
			end
			part.Color = if art then site.tones[row.tone] else GREYBOX[row.role]
			part.CanTouch = false
			if NO_SHADOW[row.name] or math.min(row.size.X, row.size.Y, row.size.Z) <= 1.5 then
				part.CastShadow = false
			elseif row.name == "TrailPost" then
				Kit.small(folder, part)
			end
			if row.use then
				part:SetAttribute("PlannedUse", row.use)
			end
			if art and row.glow then
				part.Material = Enum.Material.Neon
			end
			if art and row.flame then
				(require :: any)(script.Parent.Hearth).flame(part, row.flame)
			end
			if art and row.lamp then
				local light = Kit.light(part, site.tones.lamp, row.lamp, 1)
				if row.flame then
					light:SetAttribute("PlannedUse", "TorchFlicker") -- the flicker goes on the light, not on the part
				end
				lights += 1
			end
			triangles += TRIANGLES[row.shape]
		end
		table.insert(report, `{site.name} {#site.rows} parts, {triangles} triangles, {lights} lights`)
	end
	if old then
		old:Destroy()
	end
	area.Parent = map
	return `SpecialSites {if art then "art" else "greybox"}: {table.concat(report, "; ")}`
end
