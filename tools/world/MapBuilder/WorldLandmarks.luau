--!strict
-- Open-world landmarks from the Blender landmark kit (ServerStorage.LandmarkKit, LandmarkKitAssemble): the White Royal
-- Castle, the golden World Tree, Cinderhold Manor (with its bridge over the lava chasm and two basalt cliff faces) and
-- the Noctis spires, each at its W.LANDMARKS footprint centre, snapped to the highest terrain under its base ring
-- unless that would lift the kit's buried bottom (`bury` studs below the pivot) off the lowest ground. First clears
-- scattered foliage and roadside props whose pivot lies inside any footprint (the scatter itself never re-runs).
-- Safe to re-run; rebuilds OpenWorld.Landmarks.
local PLACEMENTS = {
	{ id = "Castle", kit = "castle", yawDeg = -45, foot = 60, bury = 0 }, -- gate faces the hub (south-west)
	{ id = "WorldTree", kit = "tree", yawDeg = 20, foot = 40, bury = 3 },
	{ id = "Cinderhold", kit = "cinder", yawDeg = 45, foot = 120, bury = 6 }, -- gate and bridge face the hub
	{ id = "Noctis", kit = "noctis", yawDeg = 0, foot = 45, bury = 12 },
}
-- Cinderhold bridge: from the island edge to the outer bank across W.CHASM (radii from the manor centre); the kit
-- bridge is 240 long along local Z. The cliff faces sit on the chasm's inner wall either side of the bridge.
local BRIDGE = { from = 245, to = 530, len = 240, cliffR = 300, cliffAz = 0.45 }

-- Moves the kit parts named <prefix>_* out of `m` into their own model, pivot at the kit origin.
local function split(m: Instance, prefix: string, name: string): Model
	local out = Instance.new("Model")
	out.Name = name
	for _, p in m:GetChildren() do
		if string.sub(p.Name, 1, #prefix + 1) == prefix .. "_" then
			p.Parent = out
		end
	end
	out.WorldPivot = CFrame.new()
	out.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	return out
end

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
	local function onGround(p: Vector3): Vector3
		return Vector3.new(p.X, ground(p.X, p.Z), p.Z)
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
					d:Destroy()
					break
				end
			end
			Kit.flush(200)
		end
	end

	local old = area:FindFirstChild("Landmarks")
	if old then
		old:Destroy()
	end
	local folder = Kit.folder(area, "Landmarks")
	local placed = {}
	for _, pl in PLACEMENTS do
		local c = centre[pl.id]
		local yaw = math.rad(pl.yawDeg)
		local lo = ground(c.X, c.Y)
		local hi = lo
		for k = 0, 11 do
			local a = k * math.pi / 6
			local g = ground(c.X + pl.foot * math.cos(a), c.Y + pl.foot * math.sin(a))
			lo, hi = math.min(lo, g), math.max(hi, g)
		end
		local y = math.min(hi, lo + pl.bury) -- no base sunk below the high side, no buried bottom above the low side
		local m = kit[pl.kit]:Clone()
		m.Name = pl.id
		m.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
		if pl.kit == "cinder" then
			local c3 = Vector3.new(c.X, 0, c.Y)
			local d = Vector3.new(math.sin(yaw), 0, math.cos(yaw))
			local a, b = onGround(c3 + d * BRIDGE.from), onGround(c3 + d * BRIDGE.to)
			local bridge = split(m, "Bridge", "CinderholdBridge")
			bridge:ScaleTo((b - a).Magnitude / BRIDGE.len)
			bridge:PivotTo(CFrame.lookAt((a + b) / 2, b))
			-- the mesh's convex collision fills the parapet channel, so players walk on invisible slabs and rails
			-- along the kit's arch (deck 16 wide, top rising 14 at mid-span, parapets 1.4 x 4.4 at x = +-8.2)
			local sc, n = bridge:GetScale(), 12
			local function at(i: number): Vector3
				return Vector3.new(0, 14 * math.sin(math.pi * i / n), BRIDGE.len * (i / n - 0.5)) * sc
			end
			for i = 0, n - 1 do
				local p0, p1 = at(i), at(i + 1)
				local seg = bridge:GetPivot() * CFrame.lookAt((p0 + p1) / 2, p1)
				for _, r in { { 0, -2, 16, 4 }, { 8.2, 2.2, 1.4, 4.4 }, { -8.2, 2.2, 1.4, 4.4 } } do
					local part = Instance.new("Part")
					part.Name = "BridgeWalk"
					part.Anchored, part.CanTouch, part.CastShadow, part.Transparency = true, false, false, 1
					part.Size = Vector3.new(r[3] * sc, r[4] * sc, (p1 - p0).Magnitude + 0.4 * sc)
					part.CFrame = seg * CFrame.new(r[1] * sc, r[2] * sc, 0)
					part.Parent = bridge
				end
			end
			bridge.Parent = folder
			local cliff = split(m, "Canyon", "CinderholdCliff")
			for i, s in { -1, 1 } do
				local o = Vector3.new(math.sin(yaw + s * BRIDGE.cliffAz), 0, math.cos(yaw + s * BRIDGE.cliffAz))
				local p = onGround(c3 + o * BRIDGE.cliffR)
				local one = if i == 1 then cliff else cliff:Clone()
				one.Name = `CinderholdCliff{i}`
				one:PivotTo(CFrame.lookAt(p, p + o)) -- glowing front (kit -Y) faces out over the chasm
				one.Parent = folder
			end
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
