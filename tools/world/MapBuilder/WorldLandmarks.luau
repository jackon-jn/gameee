--!strict
-- Open-world landmarks from the Blender landmark kit (ServerStorage.LandmarkKit, LandmarkKitAssemble): the White Royal
-- Castle, the golden World Tree with its root village, the Ashfall keep of Cinderhold, the Noctis cathedrals, the
-- Solarian Sanctum, the Starlight Abyss arrival at the well shaft's foot and the sky islands north of the tree's crown.
-- Each stands at its W.LANDMARKS footprint centre (or `at`), its entrance ramp (kit -Z) turned by `yawDeg` toward its
-- road, snapped to the highest terrain under its base ring unless that would lift the kit's buried bottom (`bury`
-- studs below the pivot) off the lowest ground; `y` fixes the height instead. First clears scattered foliage and
-- roadside props whose pivot lies inside any footprint (the scatter itself never re-runs). Safe to re-run; rebuilds
-- OpenWorld.Landmarks.
type Placement = {
	id: string,
	kit: string,
	yawDeg: number,
	foot: number?,
	bury: number?,
	at: Vector2?,
	y: number?,
	hover: boolean?,
}
local PLACEMENTS: { Placement } = {
	{ id = "Castle", kit = "castle", yawDeg = -45, foot = 60, bury = 0 }, -- gate faces the hub (south-west)
	{ id = "WorldTree", kit = "tree", yawDeg = 90, foot = 40, bury = 3 }, -- ramps west (road 2) and east
	{ id = "Cinderhold", kit = "cinder", yawDeg = -135, foot = 120, bury = 6 }, -- ramp faces the hub
	{ id = "Noctis", kit = "noctis", at = Vector2.new(-3780, 560), yawDeg = -90, foot = 45, bury = 12 }, -- ramp east
	{ id = "Solarian", kit = "solarian", at = Vector2.new(1968, -1332), yawDeg = 45, foot = 60, bury = 0 }, -- ramp to the causeway
	-- the kit's well ring sits on the shaft (-900, 900): its lift deck is at kit (0, -110)
	{ id = "StarlightAbyss", kit = "abyss", at = Vector2.new(-900, 1010), y = -600, yawDeg = 0 },
	-- decorative, out of reach until the sky gate is built; Hover keeps them out of the floating-part check
	{ id = "SkyIslands", kit = "sky", at = Vector2.new(3800, -801), y = 980, yawDeg = 0, hover = true },
}

return function(Kit: any): string
	local H = require(script.Parent.WorldHeight)(Kit)
	local W = Kit.shared("WorldLayout")
	local area = Kit.area("OpenWorld", "jackon-jn")
	local kit = (game:GetService("ServerStorage") :: any).LandmarkKit

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { workspace.Terrain }
	local function ground(x: number, z: number): number
		local hit = workspace:Raycast(Vector3.new(x, 2000, z), Vector3.new(0, -4000, 0), params)
		return if hit then hit.Position.Y else (H.sample(x, z))
	end
	local archive = game:GetService("ServerStorage"):WaitForChild("MapArchive"):WaitForChild("QA")
	local function retire(instance: Instance, from: string)
		instance:SetAttribute("QaFrom", from)
		instance.Parent = archive
	end
	local cleared: { [string]: number } = {}
	local centre: { [string]: Vector2 } = {}
	for _, f in W.LANDMARKS do
		cleared[f.id] = 0
		centre[f.id] = f.c
	end
	for _, rootName in { "FoliageClusters", "RoadsideProps" } do
		local root = area:FindFirstChild(rootName)
		if not root then
			continue
		end
		for _, d in root:GetDescendants() do
			if not (d:IsA("Model") and d.Parent and d.Parent.Parent == root) then
				continue
			end
			local p = d:GetPivot().Position
			for _, f in W.LANDMARKS do
				if (p.X - f.c.X) ^ 2 + (p.Z - f.c.Y) ^ 2 < f.r ^ 2 then
					cleared[f.id] += 1
					retire(d, `{rootName} inside the {f.id} landmark footprint`)
					break
				end
			end
			Kit.flush(200)
		end
	end

	local old = area:FindFirstChild("Landmarks")
	if old then
		old.Name = "Landmarks_replaced"
		retire(old, "OpenWorld.Landmarks (rebuilt by WorldLandmarks)")
	end
	local folder = Kit.folder(area, "Landmarks")
	local placed = {}
	for _, pl in PLACEMENTS do
		local c = pl.at or centre[pl.id]
		local yaw = math.rad(pl.yawDeg)
		local y = pl.y
		if not y then
			local foot, bury = pl.foot or 0, pl.bury or 0
			local lo = ground(c.X, c.Y)
			local hi = lo
			for k = 0, 11 do
				local a = k * math.pi / 6
				local g = ground(c.X + foot * math.cos(a), c.Y + foot * math.sin(a))
				lo, hi = math.min(lo, g), math.max(hi, g)
			end
			y = math.min(hi, lo + bury) -- no base sunk below the high side, no buried bottom above the low side
		end
		assert(y, "placement height")
		local m = kit[pl.kit]:Clone()
		m.Name = pl.id
		m.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
		if pl.hover then
			m:SetAttribute("Hover", true)
		end
		m:PivotTo(CFrame.new(c.X, y, c.Y) * CFrame.Angles(0, yaw, 0))
		m.Parent = folder
		table.insert(placed, `{pl.id}@{math.floor(y + 0.5)}`)
		Kit.flush(1)
	end
	local parts = {}
	for id, n in cleared do
		table.insert(parts, `{id}={n}`)
	end
	table.sort(parts)
	return `{table.concat(placed, " ")}; cleared {table.concat(parts, " ")}`
end
