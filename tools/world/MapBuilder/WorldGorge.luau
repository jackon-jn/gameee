--!strict
-- The misty gorge under the Noctis stone viaduct (the landmark kit's arched bridge, deck y 40 over x -3610..-3466 at
-- z 560): a slate ravine carved across the cathedral approach, its two inner piers carried down to the gorge floor,
-- a shallow stream and slow ground mist along the floor. Tapered ends are the way out for anyone who drops in.
-- Run after WorldLandmarks; safe to re-run (it refills and re-carves the same volume, rebuilds OpenWorld.NoctisGorge).
local GORGE_X = -3540 -- centre line, between the west pier (x -3592) and the east abutment (x -3487)
local RIM_Y, FLOOR_Y = 8, -26
local TOP_W, FLOOR_W = 90, 42
local Z0, Z1, TAPER = 400, 720, 100 -- full depth for z Z0..Z1, rising to the rim over TAPER studs at each end
local PIERS = { { x = -3556, w = 9 }, { x = -3520, w = 9 } } -- the inner piers' 9-stud footing at z 548..572
local PIER_Z, PIER_D, PIER_FOOT = 560, 24, 10

return function(Kit: any): string
	local area = Kit.area("OpenWorld", "jackon-jn")
	local terrain = workspace.Terrain
	local depth = RIM_Y - FLOOR_Y
	local slices = 0
	-- refill the whole carve box to the rim first, so a re-run carves the same shape instead of widening the last one
	terrain:FillBlock(
		CFrame.new(GORGE_X, (RIM_Y + FLOOR_Y - 8) / 2, (Z0 + Z1) / 2),
		Vector3.new(TOP_W + 24, RIM_Y - FLOOR_Y + 8, Z1 - Z0 + 2 * TAPER + 8),
		Enum.Material.Slate
	)
	for z = Z0 - TAPER, Z1 + TAPER, 4 do
		local f = if z < Z0 then (z - (Z0 - TAPER)) / TAPER elseif z > Z1 then ((Z1 + TAPER) - z) / TAPER else 1
		local d = depth * f
		-- a winding line and uneven walls, so it reads as a ravine and not a ditch
		local cx = GORGE_X + 5 * math.sin(z / 37) + 2 * math.sin(z / 11)
		local wob = 4 * math.sin(z / 23 + 1.3)
		-- clear anything above the rim first so no lip is left, then step down in 4-stud layers
		terrain:FillBlock(CFrame.new(cx, RIM_Y + 8, z), Vector3.new(TOP_W + wob, 16, 4), Enum.Material.Air)
		local y = RIM_Y
		while y > RIM_Y - d do
			local w = TOP_W + wob - (TOP_W - FLOOR_W) * (RIM_Y - y) / depth
			terrain:FillBlock(CFrame.new(cx, y - 2, z), Vector3.new(w, 4, 4), Enum.Material.Air)
			y -= 4
		end
		-- a shallow stream down the full-depth stretch; the tapered floor rising out of it is its shore
		if f == 1 then
			terrain:FillBlock(CFrame.new(cx, FLOOR_Y + 1, z), Vector3.new(FLOOR_W - 10, 2, 4), Enum.Material.Water)
		end
		slices += 1
		Kit.flush(20)
	end
	-- bare rock walls and floor
	local lo = Vector3.new(GORGE_X - TOP_W / 2 - 8, FLOOR_Y - 8, Z0 - TAPER - 8)
	local hi = Vector3.new(GORGE_X + TOP_W / 2 + 8, RIM_Y + 4, Z1 + TAPER + 8)
	local region = Region3.new(lo, hi):ExpandToGrid(4)
	for _, m in { "Grass", "LeafyGrass", "Ground", "Mud", "Sand", "Rock", "Limestone", "Snow" } do
		terrain:ReplaceMaterial(region, 4, (Enum.Material :: any)[m], Enum.Material.Slate)
	end

	local old = area:FindFirstChild("NoctisGorge")
	if old then
		old:Destroy() -- only this builder's piers and mist emitters
	end
	local folder = Kit.folder(area, "NoctisGorge")
	local stone = workspace.Map.OpenWorld.Landmarks.Noctis:FindFirstChild("NocArcadesA_DarkStone") :: BasePart?
	for i, pr in PIERS do
		local p = Instance.new("Part")
		p.Name = `GorgePier{i}`
		p.Anchored, p.CanTouch = true, false
		p.Size = Vector3.new(pr.w, PIER_FOOT - FLOOR_Y + 4, PIER_D)
		p.Position = Vector3.new(pr.x, (PIER_FOOT + FLOOR_Y - 4) / 2, PIER_Z)
		p.Material = if stone then stone.Material else Enum.Material.Slate
		p.MaterialVariant = if stone then stone.MaterialVariant else ""
		p.Color = if stone then stone.Color else Color3.fromRGB(205, 205, 198)
		p.Parent = folder
	end
	local mists = 0
	for z = Z0 + 20, Z1 - 20, 70 do
		local a = Instance.new("Part")
		a.Name = "GorgeMist"
		a.Anchored, a.CanCollide, a.CanQuery, a.CanTouch, a.CastShadow = true, false, false, false, false
		a.Transparency = 1
		a.Size = Vector3.new(FLOOR_W, 1, 60)
		a.Position = Vector3.new(GORGE_X, FLOOR_Y + 2, z)
		local e = Instance.new("ParticleEmitter")
		e.Texture = "rbxasset://textures/particles/smoke_main.dds"
		e.Color = ColorSequence.new(Color3.fromRGB(196, 204, 222))
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 18), NumberSequenceKeypoint.new(1, 34) })
		e.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.3, 0.72),
			NumberSequenceKeypoint.new(0.7, 0.8),
			NumberSequenceKeypoint.new(1, 1),
		})
		e.Lifetime = NumberRange.new(10, 14)
		e.Rate = 1.5
		e.Speed = NumberRange.new(0.5, 1.5)
		e.SpreadAngle = Vector2.new(60, 60)
		e.Acceleration = Vector3.new(0, 0.6, 0)
		e.RotSpeed = NumberRange.new(-6, 6)
		e.LightInfluence = 1
		e.Parent = a
		a.Parent = folder
		mists += 1
	end
	return `NoctisGorge: {slices} slices carved, {#PIERS} piers, {mists} mist emitters`
end
