--!strict
-- The two places to mine (docs/MVP-SPEC.md, Gathering, "Caves"): carves every room and tunnel of CaveLayout into the
-- terrain, with its own rock shell (the live ground is only about 20 studs thick), and builds the greybox props into
-- Workspace.Map.OpenWorld.Caves. Safe to run again, also after a room or tunnel changed; an old mouth stays cut until
-- WorldTerrain has written its rows again. "holes" in the answer counts the 4-stud columns where the live ground is
-- lower than a roof, so the cave is open to the sky there: 0, or move the cave. Run in Edit:
--   require(game.ServerStorage.WorldTools.MapBuilder:Clone())("WorldCaves")
local HubParts = require(script.Parent.HubParts)

local M = Enum.Material
local RES = 4
local CHUNK = 64
local SKIN = 24 -- the ground's own shell is left alone this far under the surface
local HOLE = 16 -- and its holes are filled this far down: a cut surface must not make the next run fill more
local COVER = 6 -- the first tunnel is open to the sky where less ground than this lies over its roof
local MOUTH = 45 -- studs from the mouth within which the surface may be cut
local SWEEP = 16 -- the box looked at is this much wider than the caves, to clear what an older layout left there
local CHANNELS = { "SolidMaterial", "SolidOccupancy", "LiquidOccupancy" }
local TEAL = Color3.fromRGB(90, 225, 205)
local WARM = Color3.fromRGB(255, 180, 100)

local function flat(v: Vector3): Vector2
	return Vector2.new(v.X, v.Z)
end

-- Flat distance from p to a path, and the floor's height there. Segments that are about equally near are blended, so
-- that the floor has no step at a bend.
local function onPath(points: { Vector3 }, x: number, z: number): (number, number)
	local at = Vector2.new(x, z)
	local far, floors, best = {}, {}, math.huge
	for i = 2, #points do
		local a, b = points[i - 1], points[i]
		local along = flat(b - a)
		local u = math.clamp((at - flat(a)):Dot(along) / along:Dot(along), 0, 1)
		far[i - 1] = (at - flat(a) - along * u).Magnitude
		floors[i - 1] = a.Y + (b.Y - a.Y) * u
		best = math.min(best, far[i - 1])
	end
	local sum, weight = 0, 0
	for i, distance in far do
		local w = math.max(0, 1 - (distance - best) / 6)
		sum += floors[i] * w
		weight += w
	end
	return best, sum / weight
end

-- Roughly the distance outside a dome `radius` wide and `tall` high, `out` from its axis and `up` over its floor.
local function dome(out: number, up: number, radius: number, tall: number): number
	local y = math.max(up, 0)
	local k = math.sqrt((out / radius) ^ 2 + (y / tall) ^ 2)
	if k < 0.5 then
		return (k - 1) * math.min(radius, tall)
	end
	return k * (k - 1) / math.sqrt((out / radius ^ 2) ^ 2 + (y / tall ^ 2) ^ 2)
end

return function(Kit: any): string
	local L = Kit.shared("CaveLayout")
	local spots = Kit.shared("MiningConfig").SPOTS
	local terrain = workspace.Terrain
	local area = Kit.area("OpenWorld", "jackon-jn")
	local old = area:FindFirstChild("Caves")
	if old then
		old:Destroy()
	end
	local root = Kit.folder(area, "Caves")
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { terrain }
	params.IgnoreWater = true
	local out = {}

	local function ground(x: number, z: number): number
		local hit = workspace:Raycast(Vector3.new(x, 1500, z), Vector3.new(0, -2500, 0), params)
		return if hit then hit.Position.Y else -math.huge
	end

	local function carve(cave: any): number
		local mine = cave.kind == "mine"
		local holes = 0
		-- one voxel more than WALL: the unevenness can leave the layer at the face half full
		local RING = L.WALL + RES
		local mouth = L.mouth(cave)
		local lo, hi = mouth, mouth
		local function grow(at: Vector3, radius: number, tall: number)
			lo = lo:Min(at - Vector3.new(radius, 0, radius))
			hi = hi:Max(at + Vector3.new(radius, tall, radius))
		end
		local deep = -math.huge -- walls under this height are level 3's
		for _, room in cave.rooms do
			grow(room.at, room.radius, room.tall)
			if room.level == 3 then
				deep = room.at.Y + room.tall + L.WALL
			end
		end
		for _, tunnel in cave.tunnels do
			for _, point in tunnel.points do
				grow(point, tunnel.half, tunnel.half * 2)
			end
		end
		local pad = Vector3.one * (L.WALL + RES + SWEEP)
		lo = ((lo - pad) / RES):Floor() * RES
		hi = ((hi + pad) / RES):Ceil() * RES

		-- Distance into the rock at a point (negative in the open), and whether the floor is what bounds it there.
		-- `near` holds each tunnel's flat distance and floor height for the voxel column.
		local function rock(p: Vector3, near: { { number } }): (number, boolean, number)
			-- uneven, at most 2 studs into the open and 3 into the rock; the floors stay flat
			local rough = if mine then 0 else math.clamp(math.noise(p.X / 11, p.Y / 11, p.Z / 11) * 4, -3, 2)
			local d, floor, base = math.huge, false, math.huge
			local function add(side: number, up: number)
				base = math.min(base, math.max(side, -up))
				local here = math.max(side + rough, -up)
				if here < d then
					d, floor = here, up < 0
				end
			end
			for _, room in cave.rooms do
				local up = p.Y - room.at.Y
				add(dome((flat(p) - flat(room.at)).Magnitude, up, room.radius, room.tall), up)
			end
			for i, tunnel in cave.tunnels do
				local far, up = near[i][1], p.Y - near[i][2]
				if mine then
					add(math.max(far - tunnel.half, up - tunnel.half * 2), up)
				else
					add(dome(far, up, tunnel.half, tunnel.half * 2), up)
				end
			end
			return d, floor, base
		end

		for x0 = lo.X, hi.X - RES, CHUNK do
			for z0 = lo.Z, hi.Z - RES, CHUNK do
				local x1, z1 = math.min(x0 + CHUNK, hi.X), math.min(z0 + CHUNK, hi.Z)
				local region = Region3.new(Vector3.new(x0, lo.Y, z0), Vector3.new(x1, hi.Y, z1))
				local voxels = terrain:ReadVoxelChannels(region, RES, CHANNELS)
				local mats, occs = voxels.SolidMaterial, voxels.SolidOccupancy
				local liquids = voxels.LiquidOccupancy
				for i = 1, (x1 - x0) / RES do
					local x = x0 + (i - 0.5) * RES
					for k = 1, (z1 - z0) / RES do
						local z = z0 + (k - 0.5) * RES
						local surface = ground(x, z)
						local near = {}
						for t, tunnel in cave.tunnels do
							near[t] = { onPath(tunnel.points, x, z) }
						end
						local first = cave.tunnels[1]
						local open = near[1][1] < first.half
							and (Vector2.new(x, z) - flat(mouth)).Magnitude < MOUTH
							and surface < near[1][2] + first.half * 2 + COVER
						if open then
							-- measure depth from the cut, not from the hill it removes: a second run sees only the cut.
							-- Where the hill is lower, the way in is built up to the same floor
							surface = near[1][2]
						end
						local hole = false
						for j = 1, (hi.Y - lo.Y) / RES do
							local y = lo.Y + (j - 0.5) * RES
							local d, floor, base = rock(Vector3.new(x, y, z), near)
							local depth = surface - y
							hole = hole or (not open and base <= 0 and depth <= 0)
							local mat, occ = mats[i][j][k], occs[i][j][k]
							-- `base` ignores the unevenness, so that the noise never leaves a wall paper thin
							if d <= 0 or (open and y > near[1][2]) or (base >= RING and depth > SKIN) then
								mat, occ = M.Air, 0
							elseif depth <= 0 then
								continue
							elseif depth < RES then
								occ = math.min(occ, d / RES)
							elseif base < RING then
								mat = if floor
									then M.Ground
									elseif mine then M.Slate
									elseif y < deep then M.Basalt
									else M.Rock
								occ = math.min(d / RES, 1)
							elseif depth <= HOLE and (mat == M.Air or occ < 1) and liquids[i][j][k] == 0 then
								mat, occ = if mat == M.Air then M.Rock else mat, 1
							end
							mats[i][j][k], occs[i][j][k] = mat, occ
						end
						if hole then
							holes += 1
						end
					end
				end
				terrain:WriteVoxelChannels(
					region,
					RES,
					{ SolidMaterial = mats, SolidOccupancy = occs, LiquidOccupancy = liquids }
				)
				task.wait()
			end
		end
		return holes
	end

	local function furnish(cave: any): (number, number)
		local model = Kit.model(root, cave.id)
		local parts, lights = 0, 0
		local function made(part: any): any
			parts += 1
			return part
		end
		local function box(name: string, size: Vector3, cf: CFrame, look: string, collide: boolean): any
			return made(Kit.part(model, name, size, cf, look, collide))
		end
		local function light(part: any, color: Color3, range: number, brightness: number)
			lights += 1
			Kit.light(part, color, range, brightness)
		end
		local function glow(name: string, at: Vector3, size: number, color: Color3): any
			local ball = made(Kit.ball(model, name, at, size, "Glow", false))
			ball.Color = color
			ball.CastShadow = false
			return ball
		end

		local mouth = L.mouth(cave)
		local half = cave.tunnels[1].half
		local ahead = ((cave.tunnels[1].points[2] - mouth) * Vector3.new(1, 0, 1)).Unit
		local across = Vector3.new(-ahead.Z, 0, ahead.X)
		for _, side in { -1, 1 } do
			local at = mouth - ahead * 2 + across * (side * (half + 2))
			local foot = Vector3.new(at.X, ground(at.X, at.Z) - 0.5, at.Z)
			made(Kit.column(model, "BrazierPost", foot, 14, 0.8, "Iron", true)).CastShadow = false
			light(glow("BrazierFire", foot + Vector3.new(0, 14.5, 0), 3, WARM), WARM, 36, 1)
		end
		-- the name, on the right of the way in and turned to whoever arrives
		local at = mouth - ahead * 10 + across * (half + 6)
		local stand = CFrame.lookAt(at, at - ahead) - Vector3.yAxis * (at.Y - ground(at.X, at.Z))
		box("SignPost", Vector3.new(0.6, 7, 0.6), stand * CFrame.new(0, 3, 0), "Timber", true)
		local board = box("Sign", Vector3.new(9, 2.6, 0.4), stand * CFrame.new(0, 5, -0.5), "Timber", false)
		HubParts.signText(board, cave.name)

		if cave.kind == "mine" then
			-- A timber set across the path: `at` is on the floor, `ahead` flat.
			local function frame(at: Vector3, way: Vector3, width: number, thick: number)
				local cf = CFrame.lookAt(at, at + way)
				local high = width * 2 - 0.6
				for _, side in { -1, 1 } do
					local size = Vector3.new(thick, high + 1, thick)
					box("Post", size, cf * CFrame.new(side * (width - 0.8), (high - 1) / 2, 0), "Timber", true)
				end
				local size = Vector3.new(width * 2, thick, thick + 0.2)
				box("Beam", size, cf * CFrame.new(0, high + thick / 2 - 0.2, 0), "Timber", false)
			end
			frame(mouth + ahead * 2, ahead, half, 1.6)
			local sets = 0
			for _, tunnel in cave.tunnels do
				local walked, due = 0, 16
				for i = 2, #tunnel.points do
					local a, b = tunnel.points[i - 1], tunnel.points[i]
					local way = (b - a) * Vector3.new(1, 0, 1)
					local length = way.Magnitude
					while due < walked + length do
						local at = a:Lerp(b, (due - walked) / length)
						due += 16
						local inRoom = false
						for _, room in cave.rooms do
							inRoom = inRoom
								or (
									flat(at - room.at).Magnitude < room.radius + 2
									and math.abs(at.Y - room.at.Y) < room.tall
								)
						end
						if inRoom then
							continue
						end
						frame(at, way.Unit, tunnel.half, 1)
						sets += 1
						-- past level 2 a player needs their own lantern
						if sets % 3 == 0 and at.Y > cave.rooms[2].at.Y - 1 then
							local hang = at + Vector3.new(0, tunnel.half * 2 - 1.8, 0)
							light(glow("Lantern", hang, 0.9, WARM), WARM, 24, 1)
						end
					end
					walked += length
					if tunnel.half >= 7 then
						for _, side in { -1.5, 1.5 } do
							local shift = Vector3.new(-way.Unit.Z * side, 0.2, way.Unit.X * side)
							local cf = CFrame.lookAt((a + b) / 2 + shift, b + shift)
							box("Rail", Vector3.new(0.3, 0.4, (b - a).Magnitude), cf, "Iron", false).CastShadow = false
						end
					end
				end
			end
		else
			for _, room in cave.rooms do
				local clusters = 0
				for step = 0, 23 do
					local angle = step * math.rad(105) -- spreads them round the wall
					local at = room.at + Vector3.new(math.cos(angle), 0, math.sin(angle)) * (room.radius - 3.5)
					local clear = clusters < 4
					for _, tunnel in cave.tunnels do
						local far, floor = onPath(tunnel.points, at.X, at.Z)
						clear = clear and (far > tunnel.half + 2 or math.abs(floor - room.at.Y) > 12)
					end
					for _, spot in spots do
						clear = clear and (spot.at - flat(at)).Magnitude > 11
					end
					if not clear then
						continue
					end
					clusters += 1
					local cap = glow("Mushroom", at + Vector3.new(0, 0.7, 0), 1.4, TEAL)
					light(cap, TEAL, 18, 0.8)
					glow("Mushroom", at + Vector3.new(1.1, 0.4, 0.2), 0.9, TEAL)
					glow("Mushroom", at + Vector3.new(-0.3, 0.3, 1), 0.7, TEAL)
				end
			end
		end
		return parts, lights
	end

	for _, cave in L.CAVES do
		local holes = carve(cave)
		local parts, lights = furnish(cave)
		table.insert(out, `{cave.id}: carved, {holes} holes, {parts} parts, {lights} lights`)
	end
	return table.concat(out, "; ")
end
