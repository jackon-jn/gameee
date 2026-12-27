--!strict
-- Open-world landmarks from the Blender landmark kit (ServerStorage.LandmarkKit, LandmarkKitAssemble): the White Royal
-- Castle, the golden World Tree with its root village, the Ashfall keep of Cinderhold, the Noctis cathedrals, the
-- Solarian Sanctum, the Starlight Abyss arrival at the well shaft's foot and the sky islands north of the tree's crown.
-- Each stands at its W.LANDMARKS footprint centre (plus `off`, or at `at`), its entrance ramp (kit -Z) turned by `yawDeg` toward its
-- road, snapped to the highest terrain under its base ring unless that would lift the kit's buried bottom (`bury`
-- studs below the pivot) off the lowest ground; `y` fixes the height instead. First clears scattered foliage and
-- roadside props whose pivot lies inside any footprint (the scatter itself never re-runs). Safe to re-run; rebuilds
-- OpenWorld.Landmarks. Mode "roots" only redoes the World Tree's root collision (rootFeet) on the placed tree; mode
-- "looks" only re-applies each placement's `looks` to the placed models.
type Placement = {
	id: string,
	kit: string,
	yawDeg: number,
	foot: number?,
	bury: number?,
	at: Vector2?,
	off: Vector2?,
	y: number?,
	drop: number?, -- studs to lower after the ground fit
	hover: boolean?,
	looks: { [string]: { material: Enum.Material, variant: string } }?, -- per look suffix, over the shared table
}
local PLACEMENTS: { Placement } = {
	{ id = "Castle", kit = "castle", yawDeg = -45, foot = 60, bury = 0 }, -- gate faces the hub (south-west)
	{ id = "WorldTree", kit = "tree", yawDeg = 90, foot = 40, bury = 3 }, -- ramps west (road 2) and east
	-- ramp faces the hub; drop: its foot met the ground with a 1-stud lip (QA gate 2026-12-16)
	{ id = "Cinderhold", kit = "cinder", yawDeg = -135, foot = 120, bury = 6, drop = 1.2 },
	-- the Noctis cathedral is the black-stone capital, the Solarian and abyss marble is the white photo marble
	{
		id = "Noctis",
		kit = "noctis",
		off = Vector2.new(-102, 124),
		yawDeg = -90,
		foot = 45,
		bury = 12,
		looks = { DarkStone = { material = Enum.Material.Granite, variant = "Aev_GothicBlackStone" } },
	}, -- ramp east
	{
		id = "Solarian",
		kit = "solarian",
		off = Vector2.new(113, 113),
		yawDeg = 45,
		foot = 60,
		bury = 0,
		looks = { Marble = { material = Enum.Material.Marble, variant = "Aev_WhiteMarble" } },
	}, -- ramp to the causeway
	-- the kit's well ring sits on the shaft (W.POI.wellHouse, -450, 1900): its lift deck is at kit (0, -110)
	{
		id = "StarlightAbyss",
		kit = "abyss",
		at = Vector2.new(-450, 2010),
		y = -600,
		yawDeg = 0,
		looks = { Marble = { material = Enum.Material.Marble, variant = "Aev_WhiteMarble" } },
	},
	-- the Sky Archipelago of the hub's portal menu: WorldSky builds its gate, RealmArt paints it; Hover keeps it out
	-- of the floating-part check
	{
		id = "SkyIslands",
		kit = "sky",
		at = Vector2.new(3800, -801),
		y = 980,
		yawDeg = 0,
		hover = true,
		looks = { Paper = { material = Enum.Material.Limestone, variant = "Aev_IvoryStone" } },
	},
}

return function(Kit: any, mode: string?): string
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

	-- The tree's roots arch over its ramps and over open ground, but a root's convex decomposition fills the arch, so
	-- the ramps sit inside it. Roots stop colliding; where a root runs within FOOT_H of the terrain outside the deck
	-- ring, an invisible box per 16-stud cell (up to the root's top there) keeps players out of its visible foot.
	local FOOT_H, CELL, DECK_R = 30, 16, 200
	local function rootFeet(tree: Model): string
		local old = tree:FindFirstChild("RootFeet")
		if old then
			old:Destroy() -- invisible colliders only, rebuilt below
		end
		local feet = Instance.new("Folder")
		feet.Name = "RootFeet"
		feet.Parent = tree
		local centre = tree:GetPivot().Position
		local only = RaycastParams.new()
		only.FilterType = Enum.RaycastFilterType.Include
		local roots, boxes = 0, 0
		for _, p in tree:GetChildren() do
			if not (p:IsA("BasePart") and string.match(p.Name, "^WtRoot%d+_")) then
				continue
			end
			roots += 1
			p.CanQuery = true -- the rays below need it; off again at the end
			only.FilterDescendantsInstances = { p }
			local ext = Vector3.new(0, 0, 0)
			for _, sx in { -1, 1 } do
				for _, sy in { -1, 1 } do
					for _, sz in { -1, 1 } do
						local v = p.CFrame:VectorToWorldSpace(p.Size / 2 * Vector3.new(sx, sy, sz))
						ext = ext:Max(Vector3.new(math.abs(v.X), math.abs(v.Y), math.abs(v.Z)))
					end
				end
			end
			local lo, hi = p.Position - ext, p.Position + ext
			local cells: { [string]: { x: number, z: number, top: number, g: number } } = {}
			for x = lo.X, hi.X, 4 do
				for z = lo.Z, hi.Z, 4 do
					if (Vector2.new(x, z) - Vector2.new(centre.X, centre.Z)).Magnitude < DECK_R then
						continue
					end
					local hit =
						workspace:Raycast(Vector3.new(x, hi.Y + 5, z), Vector3.new(0, lo.Y - hi.Y - 10, 0), only)
					if not hit then
						continue
					end
					local g = ground(x, z)
					if hit.Position.Y - g > FOOT_H then
						continue
					end
					local cx, cz = math.floor(x / CELL), math.floor(z / CELL)
					local key = `{cx},{cz}`
					local c = cells[key]
					if not c then
						c = { x = cx, z = cz, top = hit.Position.Y, g = g }
						cells[key] = c
					end
					c.top, c.g = math.max(c.top, hit.Position.Y), math.min(c.g, g)
				end
			end
			for _, c in cells do
				local b = Instance.new("Part")
				b.Name = `{p.Name}_Foot`
				b.Anchored, b.CanCollide, b.CanQuery, b.CanTouch, b.CastShadow = true, true, true, false, false
				b.Transparency = 1
				b.Size = Vector3.new(CELL, c.top - c.g + 3, CELL)
				b.Position = Vector3.new((c.x + 0.5) * CELL, (c.top + c.g - 3) / 2, (c.z + 0.5) * CELL)
				b.Parent = feet
				boxes += 1
			end
			p.CanCollide, p.CanQuery = false, false
			Kit.flush(1)
		end
		return `WorldTree roots {roots}, foot boxes {boxes}`
	end
	if mode == "roots" then
		local tree = area:FindFirstChild("Landmarks") and area.Landmarks:FindFirstChild("WorldTree")
		assert(tree and tree:IsA("Model"), "no placed WorldTree")
		return rootFeet(tree)
	end
	-- a placement's own looks over the kit's shared ones, by part-name suffix (<Piece>_<Look>)
	local function applyLooks(m: Model, pl: Placement): number
		local n, looks = 0, pl.looks
		if looks == nil then
			return 0
		end
		for _, p in m:GetDescendants() do
			local look = looks[string.match(p.Name, "_([^_]+)$") or ""]
			if look and p:IsA("BasePart") then
				p.Material, p.MaterialVariant = look.material, look.variant
				n += 1
			end
		end
		return n
	end
	if mode == "looks" then
		local n = 0
		for _, pl in PLACEMENTS do
			local m = area:FindFirstChild("Landmarks") and area.Landmarks:FindFirstChild(pl.id)
			if m and m:IsA("Model") then
				n += applyLooks(m, pl)
			end
		end
		return `looks: {n} parts`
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
		local c = pl.at or centre[pl.id] + (pl.off or Vector2.zero)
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
		y -= pl.drop or 0
		local m = kit[pl.kit]:Clone()
		m.Name = pl.id
		m.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
		applyLooks(m, pl)
		if pl.hover then
			m:SetAttribute("Hover", true)
		end
		m:PivotTo(CFrame.new(c.X, y, c.Y) * CFrame.Angles(0, yaw, 0))
		m.Parent = folder
		table.insert(placed, `{pl.id}@{math.floor(y + 0.5)}`)
		if pl.id == "WorldTree" then
			table.insert(placed, rootFeet(m))
		end
		Kit.flush(1)
	end
	local parts = {}
	for id, n in cleared do
		table.insert(parts, `{id}={n}`)
	end
	table.sort(parts)
	return `{table.concat(placed, " ")}; cleared {table.concat(parts, " ")}`
end
