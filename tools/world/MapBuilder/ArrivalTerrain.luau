--!strict
-- The ground of the first walk (Edit mode, shared terrain): the brow cut so the arrival camera sees the lake, the lake
-- as real water in a level shelf, the path as paving, short lime grass round the pad and down the view, the bump beside
-- the path taken out. Run it before ArrivalGrey, which stands things on this ground. A second run changes nothing.
--   MapBuilder("ArrivalTerrain")
return function(Kit: any): string
	local H = Kit.shared("HubLayout")
	local terrain = workspace.Terrain
	local hill: Vector2, lake = H.HILL.at, H.LAKE

	local LO, HI = Vector3.new(-1040, -16, -208), Vector3.new(-544, 144, 208) -- on the 4 stud voxel grid
	local materials, occupancy = terrain:ReadVoxels(Region3.new(LO, HI), 4)
	local nx, ny, nz = (HI.X - LO.X) / 4, (HI.Y - LO.Y) / 4, (HI.Z - LO.Z) / 4
	local AIR, WATER = Enum.Material.Air, Enum.Material.Water

	-- the top of the ground in a column and what it is made of
	local function top(i: number, k: number): (number?, Enum.Material)
		for j = ny, 1, -1 do
			local m = materials[i][j][k]
			if m ~= AIR and m ~= WATER and occupancy[i][j][k] > 0 then
				return LO.Y + (j - 1) * 4 + occupancy[i][j][k] * 4, m
			end
		end
		return nil, AIR
	end
	local function topAt(x: number, z: number): number
		local i, k = math.floor((x - LO.X) / 4) + 1, math.floor((z - LO.Z) / 4) + 1
		return (top(i, k)) or lake.y
	end

	-- The sight line from the arrival camera (VistaReveal) to the near water: the ground stays under it.
	local NEAR_WATER = -712 -- x of the nearest water the camera has to see
	local eye = Vector2.new(hill.X - H.REVEAL.back, topAt(hill.X, hill.Y) + H.REVEAL.up) -- (x, height)
	local slope = (eye.Y - lake.y - 1) / (NEAR_WATER - eye.X) -- height lost per stud from the camera down to it

	local bump = Vector2.new(-768, 23)
	local ring = 0
	for n = 0, 7 do
		local a = n / 8 * math.pi * 2
		ring += topAt(bump.X + math.cos(a) * 20, bump.Y + math.sin(a) * 20) / 8
	end

	local path = {
		hill + Vector2.new(6, 0),
		Vector2.new(-880, -14),
		Vector2.new(-760, 12),
		Vector2.new(-640, 4),
		Vector2.new(-552, 0),
	}
	-- the long clean surf slope north of the path: nothing stands on it, it bends into the path before the gate
	local surf = {
		hill + Vector2.new(0, -20),
		Vector2.new(-860, -72),
		Vector2.new(-700, -56),
		Vector2.new(-600, -20),
		Vector2.new(-560, -4),
	}
	local function distance(p: Vector2, line: { Vector2 }): number
		local best = math.huge
		for i = 2, #line do
			local a, ab = line[i - 1], line[i] - line[i - 1]
			local t = math.clamp((p - a):Dot(ab) / ab:Dot(ab), 0, 1)
			best = math.min(best, (p - a - ab * t).Magnitude)
		end
		return best
	end

	local changed = 0
	for i = 1, nx do
		local x = LO.X + i * 4 - 2
		for k = 1, nz do
			local z = LO.Z + k * 4 - 2
			local height, surface = top(i, k)
			if not height then
				continue
			end
			local p = Vector2.new(x, z)
			local target = height

			-- the view: a wedge from the pad that opens to the lake's width
			local along = math.clamp((x - hill.X) / 295, 0, 1)
			local outside = math.max((-14 - 46 * along) - (z - hill.Y), (z - hill.Y) - (14 + 76 * along), 0)
			local inView = x > hill.X - 10 and x < hill.X + 295 and outside == 0
			if x > hill.X - 10 and x < hill.X + 295 then
				local cap = eye.Y - slope * (x - eye.X) - 1.5 + outside * 0.5 -- 1.5 for the grass; soft sides
				target = math.min(target, math.max(cap, lake.y + 1))
			end

			local toBump = (p - bump).Magnitude
			if toBump < 16 then
				target = math.min(target, ring + (target - ring) * toBump / 16)
			end

			local shore = math.huge
			for _, pool in lake.pools do
				shore = math.min(shore, (p - pool.at).Magnitude - pool.r)
			end
			if shore < 0 then
				target, surface = lake.y - 8, Enum.Material.Sand
			elseif shore < 16 then
				local rim = lake.y + 1
				target = rim + (target - rim) * math.clamp((shore - 4) / 12, 0, 1)
				target = math.max(target, rim)
			elseif distance(p, path) <= 7 then
				surface = Enum.Material.Cobblestone
			elseif distance(p, surf) <= 13 then
				surface = Enum.Material.Sand
			-- Grass on the pad and in the view too: LeafyGrass has no photo map and read as a black disc at dusk
			elseif
				surface == Enum.Material.Ground
				or surface == Enum.Material.Sand
				or surface == Enum.Material.Mud
				or (surface == Enum.Material.LeafyGrass and ((p - hill).Magnitude <= 40 or inView))
			then
				surface = Enum.Material.Grass -- the orange blotches in the hill's view
			end

			local _, was = top(i, k)
			if math.abs(target - height) < 0.05 and surface == was then
				continue
			end
			changed += 1
			-- only the skin is rewritten: from a voxel under the lower of the two tops upwards
			local from = math.max(1, math.floor((math.min(height, target) - LO.Y) / 4) - 1)
			for j = from, ny do
				local bottom = LO.Y + (j - 1) * 4
				if bottom < target then
					local under = materials[i][j][k]
					materials[i][j][k] = if bottom + 8 >= target
							or under == AIR
							or under == WATER
						then surface
						else under
					occupancy[i][j][k] = math.clamp((target - bottom) / 4, 0, 1)
				elseif shore < 0 and bottom < lake.y then
					materials[i][j][k] = WATER
					occupancy[i][j][k] = 1
				else
					materials[i][j][k] = AIR
					occupancy[i][j][k] = 0
				end
			end
		end
	end
	terrain:WriteVoxels(Region3.new(LO, HI), 4, materials, occupancy)
	return `{changed} columns reshaped or repainted, eye at x {eye.X} y {math.round(eye.Y)}, bump ring {math.round(ring)}`
end
