--!strict
-- The two places to mine (docs/MVP-SPEC.md, Gathering, "Caves"): carves every room and tunnel of CaveLayout into the
-- terrain, with its own rock shell (the live ground is only about 20 studs thick), and builds into
-- Workspace.Map.OpenWorld.Caves the mouths, each level's landmark and light, and a warm lamp where the way leads up.
-- Safe to run again, also after a room or tunnel changed; an old mouth stays cut until WorldTerrain has written its rows
-- again. "holes" in the answer counts the 4-stud columns where the live ground is lower than a roof, so the cave is open
-- to the sky there: 0, or move the cave. Run in Edit:
--   require(game.ServerStorage.WorldTools.MapBuilder:Clone())("WorldCaves")
local Hearth = require(script.Parent.Hearth)
local HubParts = require(script.Parent.HubParts)

local M = Enum.Material
local RES = 4
local CHUNK = 64
local SKIN = 24 -- the ground's own shell is left alone this far under the surface
local HOLE = 16 -- and its holes are filled this far down: a cut surface must not make the next run fill more
local COVER = 6 -- the first tunnel is open to the sky where less ground than this lies over its roof
local MOUTH = 45 -- studs from the mouth within which the surface may be cut
-- From the mine's mouth, the bare landing in front of it; the ridge behind keeps its own ground.
local LANDING_LOW, LANDING_HIGH = Vector3.new(-76, -24, -60), Vector3.new(76, 24, 28)
local SWEEP = 16 -- the box looked at is this much wider than the caves, to clear what an older layout left there
local CHANNELS = { "SolidMaterial", "SolidOccupancy", "LiquidOccupancy" }
local BOULDER = "rbxassetid://77540803402899" -- the mesh of Boulder_C, already all over the map
local TEAL = Color3.fromRGB(90, 225, 205)
local WARM = Color3.fromRGB(255, 180, 100) -- at the mouth and where the way leads up, and in the mine's top level
local PALE = Color3.fromRGB(255, 205, 150) -- what a flame throws on brown rock and ore: WARM turns both one orange
local MOSS = Color3.fromRGB(196, 240, 190)
local VIOLET = Color3.fromRGB(150, 130, 255)
local DUSTY = Color3.fromRGB(185, 140, 215)
local COLD = Color3.fromRGB(125, 175, 255)
local LEVEL_LIGHT = { MOSS, TEAL, VIOLET } -- the natural cave's colour, level by level
local STONE = Color3.fromRGB(105, 100, 96)
local DARK = Color3.fromRGB(38, 36, 40)
local GREEN = Color3.fromRGB(78, 112, 58)
local CAP = Color3.fromRGB(46, 150, 140)
local STALK = Color3.fromRGB(190, 200, 180)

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
	-- before the old caves go: a mesh that does not load must not leave the place without them
	local shape = game:GetService("AssetService")
		:CreateMeshPartAsync(Content.fromUri(BOULDER), { CollisionFidelity = Enum.CollisionFidelity.Hull })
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
			-- uneven, at most 2 studs into the open and 3 into the rock; the floors stay flat. The mine is cut
			-- straight, but its deepest room is a natural vault
			local noise = math.clamp(math.noise(p.X / 11, p.Y / 11, p.Z / 11) * 4, -3, 2)
			local d, floor, base = math.huge, false, math.huge
			local function add(side: number, up: number, rough: number)
				base = math.min(base, math.max(side, -up))
				local here = math.max(side + rough, -up)
				if here < d then
					d, floor = here, up < 0
				end
			end
			for _, room in cave.rooms do
				local up = p.Y - room.at.Y
				local rough = if mine and room.level ~= 3 then 0 else noise
				add(dome((flat(p) - flat(room.at)).Magnitude, up, room.radius, room.tall), up, rough)
			end
			for i, tunnel in cave.tunnels do
				local far, up = near[i][1], p.Y - near[i][2]
				if mine then
					add(math.max(far - tunnel.half, up - tunnel.half * 2), up, 0)
				else
					add(dome(far, up, tunnel.half, tunnel.half * 2), up, noise)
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
									then M.Mud -- stays brown under the warm lamps; Ground burns orange
									elseif y < deep then M.Basalt
									elseif mine then M.Slate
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
		if mine then -- the bare landing in front of it burns orange too; the natural cave opens onto grass
			local landing = Region3.new(mouth + LANDING_LOW, mouth + LANDING_HIGH):ExpandToGrid(RES)
			terrain:ReplaceMaterial(landing, RES, M.Ground, M.Mud)
		end
		return holes
	end

	local function furnish(cave: any): (number, number)
		local model = Kit.model(root, cave.id)
		local mine = cave.kind == "mine"
		local parts, lights = 0, 0
		local function made(part: any): any
			parts += 1
			return part
		end
		local function box(name: string, size: Vector3, cf: CFrame, look: string, collide: boolean): any
			return made(Kit.part(model, name, size, cf, look, collide))
		end
		-- a small part in a colour of its own
		local function tinted(name: string, size: Vector3, cf: CFrame, color: Color3, collide: boolean): any
			local part = box(name, size, cf, "Paper", collide)
			part.Color = color
			return part
		end
		local function column(name: string, base: Vector3, height: number, width: number, look: string): any
			return made(Kit.column(model, name, base, height, width, look, true))
		end
		local function boulder(
			name: string,
			size: Vector3,
			cf: CFrame,
			look: string,
			color: Color3,
			collide: boolean
		): any
			local part = shape:Clone()
			part.Name = name
			part.Size = size
			part.CFrame = cf
			part.Anchored = true
			Kit.apply(part, look)
			part.Color = color
			part.CanCollide, part.CanTouch, part.CanQuery = collide, false, collide
			part.CastShadow = collide
			part.Parent = model
			Kit.flush()
			return made(part)
		end
		local function light(part: any, color: Color3, range: number, brightness: number): any
			lights += 1
			return Kit.light(part, color, range, brightness)
		end
		local function glow(name: string, at: Vector3, size: number, color: Color3): any
			local ball = made(Kit.ball(model, name, at, size, "Glow", false))
			ball.Color = color
			ball.CastShadow = false
			return ball
		end
		-- a part that is only there to hold a light or a flame
		local function hidden(name: string, at: Vector3): any
			local part = box(name, Vector3.one, CFrame.new(at), "Iron", false)
			part.Transparency = 1
			part.CastShadow = false
			return part
		end

		-- Whether decor `radius` wide may stand here: off every way in, the ore and the landmarks.
		local function clear(at: Vector3, radius: number): boolean
			for _, tunnel in cave.tunnels do
				local far, floor = onPath(tunnel.points, at.X, at.Z)
				if far <= tunnel.half + radius and math.abs(floor - at.Y) <= 12 then
					return false
				end
			end
			for _, spot in spots do
				if (spot.at - flat(at)).Magnitude <= 12 + radius then
					return false
				end
			end
			for _, mark in cave.landmarks do
				if (flat(mark.at - at)).Magnitude <= mark.radius + radius and math.abs(mark.at.Y - at.Y) < 12 then
					return false
				end
			end
			return true
		end

		-- A mushroom no one takes for a Glowcap: far wider, teal, with glowing dots under the cap.
		local function mushroom(at: Vector3, width: number, height: number)
			column("Stalk", at, height, width * 0.25, "Paper").Color = STALK
			local top = at + Vector3.new(0, height, 0)
			for i, tier in { width, width * 0.6 } do
				local cap = column("Cap", top + Vector3.new(0, (i - 1) * 0.4, 0), 0.4, tier, "Paper")
				cap.Color = CAP
				cap.CanCollide, cap.CastShadow = false, false
			end
			for i = 1, 3 do
				local turn = i * 2.1
				local out = Vector3.new(math.cos(turn), 0, math.sin(turn)) * (width * 0.32)
				glow("Dot", top + out + Vector3.new(0, -0.15, 0), 0.35, TEAL)
			end
		end

		-- A leaning group of shafts, each with a thin glowing core at its tip.
		local function crystals(base: CFrame, color: Color3, size: number)
			for _, c in
				{ { 0, 0, 1, 0 }, { -1.6, 0.4, 0.65, 0.3 }, { 1.5, -0.3, 0.75, -0.28 }, { 0.3, 1.3, 0.45, 0.1 } }
			do
				local high = size * c[3]
				local cf = base * CFrame.new(c[1], -0.5, c[2]) * CFrame.Angles(c[4] / 2, math.rad(45), c[4])
				local shaft =
					tinted("Crystal", Vector3.new(1.3, high, 1.3), cf * CFrame.new(0, high / 2, 0), color, true)
				shaft.Transparency = 0.25
				local core = tinted("Core", Vector3.new(0.4, 1.4, 0.4), cf * CFrame.new(0, high + 0.4, 0), color, false)
				core.Material = M.Neon
				core.CastShadow = false
			end
		end

		-- One per level, each taking the room, its floor point, and the way the room is first seen from.
		local landmarks: { [string]: { (room: any, at: Vector3, way: Vector3) -> () } } = {
			cave = {
				-- moss chimney: a ring in the roof, a faint shaft and a lit mound. The moss glows, not the sky
				function(room, at, _way)
					local high = room.tall - 2
					for i = 1, 9 do
						local turn = i * math.rad(40)
						local out = Vector3.new(math.cos(turn), 0, math.sin(turn)) * 4.5
						local cf = CFrame.new(at + out + Vector3.new(0, high + i % 2, 0))
							* CFrame.Angles(0.3, turn, 0.2)
						local look, color = "Rock", STONE
						if i % 2 == 0 then
							look, color = "Moss", GREEN
						end
						boulder("Chimney", Vector3.new(3.6, 2.6, 3), cf, look, color, false)
					end
					local beam = column("Shaft", at, high, 5, "Paper")
					beam.Color = MOSS
					beam.Transparency = 0.93
					beam.CanCollide, beam.CanQuery, beam.CastShadow = false, false, false
					light(hidden("ShaftLight", at + Vector3.new(0, 9, 0)), MOSS, 30, 1.2)
					boulder(
						"Mound",
						Vector3.new(8.5, 3, 7.5),
						CFrame.new(at + Vector3.new(0, 0.6, 0)),
						"Moss",
						GREEN,
						true
					)
					for i = 1, 7 do
						local turn = i * 2.4
						local cf = CFrame.new(at + Vector3.new(0, 1.6, 0))
							* CFrame.Angles(0, turn, 0)
							* CFrame.Angles(math.rad(35), 0, 0)
							* CFrame.new(0, 0, -2.4)
						local frond = tinted("Fern", Vector3.new(0.8, 0.12, 3), cf, GREEN:Lerp(MOSS, 0.2), false)
						frond.CastShadow = false
					end
					for i = 1, 3 do
						local turn = i * 2.1 + 1
						local out = Vector3.new(math.cos(turn), 0, math.sin(turn)) * 3.8
						boulder("Stone", Vector3.new(1.8, 1.3, 1.6), CFrame.new(at + out), "Rock", STONE, false)
					end
				end,
				-- giant mushroom: the cap starts 10 up, where the Glowcaps' ground ray starts
				function(_room, at, _way)
					column("Trunk", at, 10.4, 2.2, "Paper").Color = STALK
					local cap = CFrame.new(at + Vector3.new(0, 11.6, 0))
					boulder("GiantCap", Vector3.new(9.6, 3.2, 9.6), cap, "Paper", CAP, true)
					for i = 1, 7 do
						local turn = i * math.rad(51)
						local out = Vector3.new(math.cos(turn), 0, math.sin(turn)) * 3
						glow("Dot", at + out + Vector3.new(0, 10, 0), 0.6, TEAL)
					end
					light(hidden("CapLight", at + Vector3.new(0, 9, 0)), TEAL, 32, 1.2)
				end,
				-- still pool, with violet crystals on its far side
				function(_room, at, way)
					local pool = made(Kit.disc(model, "Pool", flat(at), at.Y + 0.35, 15, 0.3, "HGlass", false))
					pool.Transparency = 0.15
					pool.Reflectance = 0.25
					local back = math.atan2(way.Z, way.X)
					for i = 1, 12 do
						local turn = back + i * math.rad(30)
						if i % 4 == 2 or i == 12 then
							continue -- gaps in the rim, and none in front of the crystals
						end
						local out = Vector3.new(math.cos(turn), 0, math.sin(turn)) * 8.2
						local cf = CFrame.new(at + out + Vector3.new(0, 0.4, 0)) * CFrame.Angles(0, turn * 3, 0)
						boulder("Rim", Vector3.new(2.6, 1.6, 2.2), cf, "Rock", STONE, true)
					end
					local behind = at + way * 9
					crystals(CFrame.lookAt(behind, behind + way), VIOLET, 7)
					light(hidden("CrystalLight", behind + Vector3.new(0, 6, 0) - way * 2), VIOLET, 34, 1.2)
				end,
			},
			mine = {
				-- ore cart on the rails, with its spilled load and a lamp left burning
				function(_room, at, _way)
					local from = cave.tunnels[1].points[#cave.tunnels[1].points]
					local along = (cave.tunnels[2].points[1] - from) * Vector3.new(1, 0, 1)
					local cf = CFrame.lookAt(at, at + along)
					box("CartFloor", Vector3.new(2.8, 0.3, 4), cf * CFrame.new(0, 1.2, 0), "Iron", true)
					for _, side in { -1, 1 } do
						box("CartSide", Vector3.new(0.3, 1.6, 4), cf * CFrame.new(side * 1.35, 2.1, 0), "Timber", true)
						box("CartEnd", Vector3.new(2.4, 1.6, 0.3), cf * CFrame.new(0, 2.1, side * 1.85), "Timber", true)
						for _, z in { -1.2, 1.2 } do
							box("Wheel", Vector3.new(0.3, 1, 1), cf * CFrame.new(side * 1.5, 0.7, z), "Iron", false)
						end
					end
					box("LampStem", Vector3.new(0.2, 1, 0.2), cf * CFrame.new(0, 3.4, -1.85), "Iron", false)
					local lamp = hidden("CartLamp", (cf * CFrame.new(0, 4.2, -1.85)).Position)
					Hearth.flame(lamp, 1.2)
					light(lamp, PALE, 28, 1)
					local rust = Color3.fromRGB(150, 88, 64)
					for i = -1, 1 do
						local load = cf * CFrame.new(i * 0.4, 2.7, i * 1.1) * CFrame.Angles(i, i * 2, 0)
						boulder("Load", Vector3.new(1.6, 1.2, 1.5), load, "Paper", rust, false)
						local heap = cf * CFrame.new(2.4, 0.3, i * 0.8) * CFrame.Angles(0, i * 2, i)
						boulder("Heap", Vector3.new(1.4, 1.1 - math.abs(i) * 0.3, 1.4), heap, "Paper", rust, false)
					end
				end,
				-- collapsed gallery: broken timbers under the fallen roof
				function(_room, at, way)
					local cf = CFrame.lookAt(at, at + way)
					local function timber(size: Vector3, x: number, y: number, z: number, lean: number)
						box("Timber", size, cf * CFrame.new(x, y, z) * CFrame.Angles(0, 0, lean), "Timber", true)
					end
					timber(Vector3.new(1.2, 9, 1.2), -3.6, 4, 0, 0.1)
					timber(Vector3.new(1.2, 5, 1.2), 3.6, 2.2, 0, -0.25)
					timber(Vector3.new(9, 1, 1), 0, 4.6, 0.4, -0.6)
					timber(Vector3.new(4, 1, 1), -2.2, 8.4, 0, -0.2)
					for _, r in
						{ { 0, 1, 1.8, 4.5 }, { 2.4, 0.8, 0.6, 3.4 }, { -1.6, 0.8, 2.4, 3 }, { 1.4, 2.8, 2, 2.6 } }
					do
						local size = Vector3.new(r[4], r[4] * 0.7, r[4] * 0.85)
						local fallen = cf * CFrame.new(r[1], r[2], r[3]) * CFrame.Angles(r[1], r[4], r[2])
						boulder("Fallen", size, fallen, "Rock", STONE, true)
					end
					light(hidden("GalleryLight", at - way * 4 + Vector3.new(0, 6, 0)), DUSTY, 26, 0.8)
				end,
				-- cold blue crystals, as tall as a house door and more
				function(_room, at, way)
					crystals(CFrame.lookAt(at, at + way), COLD, 9)
					light(hidden("CrystalLight", at - way * 3 + Vector3.new(0, 7, 0)), COLD, 36, 1.4)
				end,
			},
		}

		local mouth = L.mouth(cave)
		local half = cave.tunnels[1].half
		local ahead = ((cave.tunnels[1].points[2] - mouth) * Vector3.new(1, 0, 1)).Unit
		local across = Vector3.new(-ahead.Z, 0, ahead.X)
		for _, side in { -1, 1 } do
			local at = mouth - ahead * 2 + across * (side * (half + 2))
			local foot = Vector3.new(at.X, ground(at.X, at.Z) - 0.5, at.Z)
			column("BrazierPost", foot, 14, 0.8, "Iron").CastShadow = false
			column("BrazierBowl", foot + Vector3.new(0, 14, 0), 0.9, 2.6, "Iron")
			local flameAt = foot + Vector3.new(0, 15.4, 0)
			local fire = hidden("BrazierFire", flameAt)
			Hearth.flame(fire, 5)
			Kit.tag(light(fire, WARM, 36, 1), "TorchFlicker")
			Kit.tag(fire, "AmbientLoop", { Loop = "FireLoop" })
			-- the flame is too high to light the ground at night: a pale light low down, on the side people arrive from
			local low = hidden("GroundLight", flameAt - Vector3.new(0, 7, 0) - ahead * 5)
			light(low, PALE, 40, 0.5)
		end
		-- the name, on the right of the way in and turned to whoever arrives
		local at = mouth - ahead * 10 + across * (half + 6)
		local stand = CFrame.lookAt(at, at - ahead) - Vector3.yAxis * (at.Y - ground(at.X, at.Z))
		box("SignPost", Vector3.new(0.6, 7, 0.6), stand * CFrame.new(0, 3, 0), "Timber", true)
		local board = box("Sign", Vector3.new(9, 2.6, 0.4), stand * CFrame.new(0, 5, -0.5), "Timber", false)
		HubParts.signText(board, cave.name)

		for _, mark in cave.landmarks do
			for _, room in cave.rooms do
				if room.level ~= mark.level or (flat(mark.at - room.at)).Magnitude >= room.radius then
					continue
				end
				-- away from the way in: from the foot of the tunnel that arrives here to the room's middle
				local way = Vector3.zAxis
				for _, tunnel in cave.tunnels do
					local last = tunnel.points[#tunnel.points]
					if math.abs(last.Y - room.at.Y) < 0.1 and (flat(last - room.at)).Magnitude < room.radius then
						way = ((room.at - last) * Vector3.new(1, 0, 1)).Unit
					end
				end
				landmarks[cave.kind][mark.level](room, mark.at, way)
			end
		end

		-- The way out: a warm lamp where a tunnel climbs away from a room, beside its lane.
		for _, tunnel in cave.tunnels do
			local last, before = tunnel.points[#tunnel.points], tunnel.points[#tunnel.points - 1]
			if last.Y >= tunnel.points[1].Y then
				continue
			end
			local on = ((last - before) * Vector3.new(1, 0, 1)).Unit
			local beside = Vector3.new(-on.Z, 0, on.X)
			local spot: Vector3? = nil
			for step = 0, 12 do
				for _, side in { -1, 1 } do
					local p = last + on * step + beside * (side * (tunnel.half + 1.5))
					for _, room in cave.rooms do
						local inside = math.abs(room.at.Y - p.Y) < 0.1
							and (flat(p - room.at)).Magnitude < room.radius - 2
						if not spot and inside and clear(p, 0.5) then
							spot = p
						end
					end
				end
			end
			local foot = assert(spot, `{cave.id}: no place for the lamp at {last}`)
			column("LampPost", foot, 6, 0.5, "Timber")
			box("LampCap", Vector3.new(1.4, 0.3, 1.4), CFrame.new(foot + Vector3.new(0, 7.1, 0)), "Iron", false)
			light(glow("WayLamp", foot + Vector3.new(0, 6.5, 0), 0.9, WARM), WARM, 28, 1.2)
		end

		if mine then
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
			local function rails(a: Vector3, b: Vector3)
				local way = ((b - a) * Vector3.new(1, 0, 1)).Unit
				for _, side in { -1.5, 1.5 } do
					local shift = Vector3.new(-way.Z * side, 0.2, way.X * side)
					local cf = CFrame.lookAt((a + b) / 2 + shift, b + shift)
					box("Rail", Vector3.new(0.3, 0.4, (b - a).Magnitude), cf, "Iron", false).CastShadow = false
				end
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
						-- lit on level 1 only: further down the way out has its lamp and a player their lantern
						if sets % 3 == 0 and at.Y > cave.rooms[1].at.Y - 1 then
							local hang = at + Vector3.new(0, tunnel.half * 2 - 1.8, 0)
							light(glow("Lantern", hang, 0.9, WARM), PALE, 24, 1)
						end
					end
					walked += length
					if tunnel.half >= 7 then
						rails(a, b)
					end
				end
			end
			-- and across the two upper rooms, from one tunnel of the main route to the next
			for level = 1, 2 do
				local from = cave.tunnels[level].points[#cave.tunnels[level].points]
				local to = cave.tunnels[level + 1].points[1]
				if level == 2 then
					-- bent east: straight across would run past an amethyst
					local bend = cave.rooms[2].at + Vector3.new(4, 0, 2)
					rails(from, bend)
					rails(bend, to)
				else
					rails(from, to)
				end
			end
		else
			-- the mouth: a black arch of rock
			for _, side in { -1, 1 } do
				local foot = mouth + ahead * 3 + across * (side * (half + 5))
				local cf = CFrame.lookAt(foot, foot + ahead) * CFrame.new(0, 11, 0)
				boulder(
					"Pillar",
					Vector3.new(8, 26, 8),
					cf * CFrame.Angles(0, 0, side * math.rad(4)),
					"Basalt",
					DARK,
					true
				)
			end
			local over = mouth + ahead * 3 + Vector3.new(0, 25, 0)
			local lintel = Vector3.new(half * 2 + 18, 7, 8)
			boulder("Lintel", lintel, CFrame.lookAt(over, over + ahead), "Basalt", DARK, true)
			for _, room in cave.rooms do
				local clusters = 0
				for step = 0, 23 do
					local angle = step * math.rad(105) -- spreads them round the wall
					local round = Vector3.new(math.cos(angle), 0, math.sin(angle))
					local at = room.at + round * (room.radius - 3.5)
					local twin = at + Vector3.new(-round.Z, 0, round.X) * 2.8
					if clusters >= 4 or not (clear(at, 1.7) and clear(twin, 1.5)) then
						continue
					end
					clusters += 1
					mushroom(at, 3.4, 2.4)
					mushroom(twin, 3, 1.4)
					if clusters == 1 then
						local under = at + Vector3.new(0, 1.8, 0) - round * 2
						light(hidden("ClusterLight", under), LEVEL_LIGHT[room.level], 20, 0.8)
					end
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
