--!strict
-- Grey plan of the first walk, for the review gate (docs/spec/PHASE1.md): the path from the arrival hill to a new west
-- gate, the stone arch, the stream, the cart, the windmill's place and the surf slope. Parts only, ground read by
-- raycast. Run MapBuilder("ArrivalGrey"); it rebuilds Workspace.Map.ArrivalPlan.Grey and touches nothing else.
return function(Kit: any): string
	local H = Kit.shared("HubLayout")
	local folder = Kit.folder(Kit.area("ArrivalPlan", "jackon-jn"), "Grey")
	Kit.clear(folder)

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { workspace.Terrain }
	local function ground(x: number, z: number): Vector3
		local hit = workspace:Raycast(Vector3.new(x, 600, z), Vector3.new(0, -900, 0), params)
		return Vector3.new(x, if hit then hit.Position.Y else 0, z)
	end

	local count = 0
	local function paint(part: BasePart, grey: number): BasePart
		part.Material = Enum.Material.SmoothPlastic
		part.MaterialVariant = ""
		part.Color = Color3.fromRGB(grey, grey, grey)
		count += 1
		return part
	end
	local function box(name: string, size: Vector3, cf: CFrame, grey: number, collide: boolean?): BasePart
		return paint(Kit.part(folder, name, size, cf, "HStone", collide), grey)
	end
	-- A flat ribbon that lies on the ground along `points`.
	local function ribbon(name: string, points: { Vector2 }, width: number, grey: number)
		for i = 2, #points do
			local a, b = points[i - 1], points[i]
			local n = math.ceil((b - a).Magnitude / 12)
			for k = 1, n do
				local p, q = a:Lerp(b, (k - 1) / n), a:Lerp(b, k / n)
				local from, to = ground(p.X, p.Y), ground(q.X, q.Y)
				local size = Vector3.new(width, 0.6, (to - from).Magnitude + 0.6)
				box(name, size, CFrame.lookAt((from + to) / 2, to), grey, false)
			end
		end
	end

	local hill = H.HILL.at
	-- The path: it bends once on the slope and once below it, and meets the west avenue on its centre line.
	ribbon("Path", {
		hill + Vector2.new(6, 0),
		Vector2.new(-880, -14),
		Vector2.new(-760, 12),
		Vector2.new(-640, 4),
		Vector2.new(-552, 0),
		Vector2.new(-440, 0),
	}, 14, 168)
	-- The long clean surf slope, north of the path: nothing stands on it, it runs out flat.
	ribbon("SurfSlope", { hill + Vector2.new(0, -20), Vector2.new(-860, -72), Vector2.new(-640, -88) }, 26, 205)

	local function column(name: string, at: Vector3, height: number, width: number, grey: number)
		paint(Kit.column(folder, name, at, height, width, "HStone", true), grey)
	end
	-- West gate on the hub edge: two towers and a wall walk over a 24 stud opening.
	local gate = ground(-552, 0)
	for _, side in { -1, 1 } do
		local foot = ground(-552, side * 19)
		column("GateTower", foot, 52, 14, 140)
		column("GateRoof", foot + Vector3.yAxis * 52, 10, 17, 110)
		for i = 1, 4 do -- curtain wall running off each tower
			local at = ground(-552, side * (26 + i * 20 - 10))
			box("Wall", Vector3.new(6, 24, 20), CFrame.new(at + Vector3.yAxis * 12), 132, true)
		end
	end
	box("GateArch", Vector3.new(10, 8, 26), CFrame.new(gate + Vector3.yAxis * 26), 140, true)

	-- Stone arch over the path, a stream with a flat bridge, a fruit cart.
	for _, side in { -1, 1 } do
		column("ArchPier", ground(-815, 3 + side * 13), 18, 5, 150)
	end
	box("Arch", Vector3.new(5, 4, 31), CFrame.new(ground(-815, 3) + Vector3.yAxis * 19), 150, false)
	ribbon("Stream", { Vector2.new(-700, -60), Vector2.new(-690, 8), Vector2.new(-676, 70) }, 9, 90)
	box("Bridge", Vector3.new(16, 1, 16), CFrame.new(ground(-690, 8) + Vector3.yAxis * 1), 178, true)
	box("Cart", Vector3.new(10, 6, 6), CFrame.new(ground(-762, 28) + Vector3.yAxis * 3), 120, true)

	-- The windmill stands on its hill already; the marker says which way it must face the path.
	local mill = ground(-1043, 8)
	box("WindmillFace", Vector3.new(1, 1, 30), CFrame.new(mill + Vector3.new(20, 40, 0)), 90, false)

	return `{count} parts, path {math.round((-440 - hill.X))} studs`
end
