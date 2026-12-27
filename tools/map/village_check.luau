--!nocheck
-- Builds the four race villages without Studio and checks what the plan asks of them: every resident's spot, stall,
-- workplace and guard post stays free with room for the six who share it, every home keeps its door, nothing stands near
-- the Waystone, on a road or outside the plot, no part hangs loose in the air, neighbours differ in plan, height and
-- roof, no tag is lost, and parts, triangles and lights stay inside the budget. The real MapBuilder modules run on
-- Lune's instances over the pure terrain model (WorldHeight), so voxel details (cobbles, the Riverbend pond) need Studio.
-- From the repo root: lune run tools/map/village_check [builder folder] [folder for one JSON of parts per village]
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox") :: any
local serde = require("@lune/serde")

local BUILDERS = process.args[1] or "tools/world/MapBuilder"
local JSON_FOLDER = process.args[2]

local Vector2, Vector3, CFrame, Enum = roblox.Vector2, roblox.Vector3, roblox.CFrame, roblox.Enum
local game = roblox.Instance.new("DataModel")
local workspace = game:GetService("Workspace")
roblox.Instance.new("Terrain").Parent = workspace

-- `script.Parent.Name` and `Shared:Clone()[name]` become a token that holds the file to load.
local cache: { [string]: any } = {}
local env: any
local function folderOf(dir: string): any
	return setmetatable({}, {
		__index = function(self, key: string)
			if key == "Parent" then
				return self
			elseif key == "Clone" then
				return function()
					return self
				end
			end
			return setmetatable({ file = `{dir}/{key}.luau` }, {
				__index = function(token, member: string)
					return if member == "Clone"
						then function()
							return token
						end
						else folderOf(`{dir}/{key}`)[member]
				end,
			})
		end,
	})
end
local function load(file: string): any
	if cache[file] == nil then
		local own = table.clone(env)
		own.script = folderOf(string.match(file, "^(.*)/[^/]+$"))
		cache[file] = luau.load(fs.readFile(file), { debugName = file, environment = own })()
	end
	return cache[file]
end

local SERVICES = {
	ReplicatedStorage = { Shared = folderOf("src/shared") },
	ServerStorage = { WorldTools = folderOf("tools/world") },
}
local function random(seed: number): any
	local state = seed
	return {
		NextNumber = function(_, low: number?, high: number?): number
			state = (state * 1103515245 + 12345) % 2147483648
			local t = state / 2147483648
			return (low or 0) + ((high or 1) - (low or 0)) * t
		end,
	}
end
env = {
	require = function(target: any)
		return load(target.file)
	end,
	game = {
		GetService = function(_, name: string)
			return SERVICES[name]
		end,
	},
	workspace = workspace,
	task = { wait = function() end },
	Random = { new = random },
}
for _, name in
	{
		"Instance",
		"Enum",
		"Vector2",
		"Vector3",
		"CFrame",
		"Color3",
		"UDim2",
		"BrickColor",
		"NumberRange",
		"NumberSequence",
		"NumberSequenceKeypoint",
		"ColorSequence",
		"ColorSequenceKeypoint",
		"PhysicalProperties",
	}
do
	env[name] = roblox[name]
end
env.RaycastParams = {
	new = function()
		return {}
	end,
}
-- Riverbend digs its pond with these; here the ground stays as the model has it
env.Region3 = {
	new = function()
		return setmetatable({}, {
			__index = function(self)
				return function()
					return self
				end
			end,
		})
	end,
}
local none = { Size = Vector3.zero }
for _, method in { "ReplaceMaterial", "FillCylinder", "FillBall", "FillBlock", "WriteVoxels" } do
	roblox.implementMethod("Terrain", method, function() end)
end
roblox.implementMethod("Terrain", "ReadVoxels", function()
	return none, none
end)

local Height = load("tools/world/MapBuilder/WorldHeight.luau")({
	shared = function(name: string)
		return load(`src/shared/{name}.luau`)
	end,
})
roblox.implementMethod("Workspace", "Raycast", function(_, from: any)
	return { Position = Vector3.new(from.X, (Height.sample(from.X, from.Z)), from.Z), Material = Enum.Material.Grass }
end)

local Kit = load(`{BUILDERS}/Kit.luau`)

local function round2(n: number): number
	return math.round(n * 100) / 100
end
local function shapeOf(part: any): string
	if part.ClassName == "WedgePart" or part.ClassName == "CornerWedgePart" then
		return if part.ClassName == "WedgePart" then "Wedge" else "Corner"
	end
	return part.Shape.Name
end
-- every part of a village, for a picture made outside Studio: { shape, size, CFrame, colour, name, flags }
local function dump(name: string, folder: any)
	local centre = load("src/shared/Villages.luau")["village" .. name].centre
	local parts, heights = {}, {}
	for _, d in folder:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency < 1 then
			local cf = {}
			for i, n in { d.CFrame:GetComponents() } do
				cf[i] = math.round(n * 10000) / 10000
			end
			table.insert(parts, {
				shape = shapeOf(d),
				size = { round2(d.Size.X), round2(d.Size.Y), round2(d.Size.Z) },
				cf = cf,
				color = { round2(d.Color.R), round2(d.Color.G), round2(d.Color.B) },
				name = d.Name,
				glow = d:HasTag("NightGlow"),
				neon = d.Material == Enum.Material.Neon,
				collide = d.CanCollide,
			})
		end
	end
	for z = -200, 200, 10 do
		for x = -200, 200, 10 do
			table.insert(heights, round2((Height.sample(centre.X + x, centre.Y + z))))
		end
	end
	local slots = {}
	for _, d in folder:GetDescendants() do
		if d.ClassName == "Model" and d:GetAttribute("MeshSlot") then
			local at = d.WorldPivot.Position
			table.insert(slots, { name = d.Name, at = { round2(at.X), round2(at.Y), round2(at.Z) } })
		end
	end
	local out = { centre = { centre.X, centre.Y }, parts = parts, heights = heights, slots = slots }
	fs.writeFile(`{JSON_FOLDER}/{name}.json`, serde.encode("json", out))
end

-- What the builders made before this rework: triangles by Kit.tally's count, lights (WorldHearth doubles them) and the
-- tags other systems read.
local BEFORE = {
	Ashford = { triangles = 6532, lights = 6, tags = { NightGlow = 33, FarCull = 8 } },
	Pinehollow = { triangles = 47296, lights = 6, tags = { NightGlow = 85, FarCull = 13 } },
	Millbrook = { triangles = 14236, lights = 6, tags = { NightGlow = 53, FarCull = 10, Hover = 1 } },
	Riverbend = { triangles = 8112, lights = 6, tags = { NightGlow = 47, FarCull = 8 } },
}
local MORE_TRIANGLES = 2500
local WAYSTONE_CLEAR = 14 -- studs round the village centre
local HEAD = 10 -- a rider's head: anything lower than this over a road is in the way
local STEP = 0.7 -- paving, planks and other things people walk over are lower than this
local LIGHTS_APART = 60
local LANE = 2.5 -- studs round a shared spot that its people keep to (Civilians/Village.luau); twice that at a meeting
local BEHIND = 6 -- studs back from the first stall, where the keeper stands (Civilians/Keepers.luau)
-- Riverbend's own pond out to its uneven shore, offset from the centre. It reaches past the village circle, and only its
-- boats and reeds stand there.
local POND = { village = "Riverbend", at = Vector2.new(0, 122), radius = 102 }
local AFLOAT = { Reed = true, Hull = true, Board = true, Sail = true, Pole = true }
local WAY_OFF = 10 -- studs a deck's rail may leave open: a bridge is 8 wide, and about one more on each side
local TOUCH = 0.1 -- studs between two parts that still count as touching

local MOUND_CLEAR = 14 -- studs from a mound's foot to a road, a lane, a place to stand, water and the Waystone
local MOUND_STEEP = 30 -- degrees

local PLAIN_STONE = load("src/shared/PBRMaterialRegistry.luau").PLAIN_STONE

local failures = 0
local function check(what: string, bad: { string })
	print(if #bad == 0 then "  PASS" else "  FAIL", what, table.concat(bad, "; "))
	failures += if #bad == 0 then 0 else 1
end
local function flat(v: any): any
	return Vector2.new(v.X, v.Z)
end
local function groundAt(at: any): number
	return (Height.sample(at.X, at.Y))
end
local function inside(part: any, point: any): boolean
	local p = part.CFrame:PointToObjectSpace(point)
	local half = part.Size / 2
	if math.abs(p.X) > half.X or math.abs(p.Y) > half.Y or math.abs(p.Z) > half.Z then
		return false
	end
	if shapeOf(part) == "Cylinder" then -- its axis is X
		return Vector2.new(p.Y, p.Z).Magnitude <= half.Y
	end
	-- a wedge is solid under the slope that rises to +Z
	return part.ClassName ~= "WedgePart" or p.Y / half.Y <= p.Z / half.Z
end
-- does the part come nearer than `reach` to the way through `points`, between a step and a rider's head?
local function standsIn(part: any, points: { any }, reach: number): boolean
	local size, at = part.Size, flat(part.CFrame.Position)
	local function away(p: any): number
		local best = math.huge
		for i = 1, #points do
			local a, b = points[i], points[i + 1] or points[i]
			local ab = b - a
			local t = if ab.Magnitude < 0.01 then 0 else math.clamp((p - a):Dot(ab) / ab:Dot(ab), 0, 1)
			best = math.min(best, (a + ab * t - p).Magnitude)
		end
		return best
	end
	if away(at) > reach + size.Magnitude / 2 then
		return false
	end
	local n = Vector3.new(math.ceil(size.X / 1.5), math.ceil(size.Y / 1.5), math.ceil(size.Z / 1.5))
	for x = 0, n.X do
		for y = 0, n.Y do
			for z = 0, n.Z do
				local offset = Vector3.new(x / n.X - 0.5, y / n.Y - 0.5, z / n.Z - 0.5) * size
				local p = part.CFrame * offset
				local up = p.Y - groundAt(flat(p))
				if up > STEP and up < HEAD and away(flat(p)) < reach then
					return true
				end
			end
		end
	end
	return false
end

-- The point of a part nearest to (x, y, z), by its real shape. Plain numbers: half a million pairs of parts are measured.
local function nearest(p: any, x: number, y: number, z: number): (number, number, number)
	local dx, dy, dz = x - p.x, y - p.y, z - p.z
	local a = dx * p.r00 + dy * p.r10 + dz * p.r20
	local b = dx * p.r01 + dy * p.r11 + dz * p.r21
	local c = dx * p.r02 + dy * p.r12 + dz * p.r22
	if p.shape == "Ball" then
		local over = math.max(1, math.sqrt(a * a + b * b + c * c) / p.a)
		a, b, c = a / over, b / over, c / over
	elseif p.shape == "Cylinder" then
		local over = math.max(1, math.sqrt(b * b + c * c) / p.b)
		a, b, c = math.clamp(a, -p.a, p.a), b / over, c / over
	else
		if p.shape == "Wedge" and b * p.c > c * p.b then -- over the slope that rises to +Z: down onto it
			local t = math.clamp((b * p.b + c * p.c) / (p.b * p.b + p.c * p.c), -1, 1)
			b, c = t * p.b, t * p.c
		end
		a, b, c = math.clamp(a, -p.a, p.a), math.clamp(b, -p.b, p.b), math.clamp(c, -p.c, p.c)
	end
	return p.x + a * p.r00 + b * p.r01 + c * p.r02,
		p.y + a * p.r10 + b * p.r11 + c * p.r12,
		p.z + a * p.r20 + b * p.r21 + c * p.r22
end
-- From one part's surface to the other's and back until the two points stop coming nearer.
local function touching(p: any, q: any): boolean
	local x, y, z = q.x, q.y, q.z
	for _ = 1, 200 do
		local ax, ay, az = nearest(p, x, y, z)
		x, y, z = nearest(q, ax, ay, az)
		if (x - ax) ^ 2 + (y - ay) ^ 2 + (z - az) ^ 2 <= TOUCH * TOUCH then
			return true
		end
	end
	return false
end
-- The parts that no chain of touching parts joins to the ground.
local function loose(parts: { any }): { string }
	local list, open = {}, {}
	for i, part in parts do
		local size, at = part.Size / 2, part.CFrame
		local x, y, z, r00, r01, r02, r10, r11, r12, r20, r21, r22 = at:GetComponents()
		local p: any = { part = part, shape = shapeOf(part), a = size.X, b = size.Y, c = size.Z, x = x, y = y, z = z }
		p.r00, p.r01, p.r02, p.r10, p.r11, p.r12, p.r20, p.r21, p.r22 = r00, r01, r02, r10, r11, r12, r20, r21, r22
		p.w = math.abs(r00) * size.X + math.abs(r01) * size.Y + math.abs(r02) * size.Z + TOUCH
		p.h = math.abs(r10) * size.X + math.abs(r11) * size.Y + math.abs(r12) * size.Z + TOUCH
		p.d = math.abs(r20) * size.X + math.abs(r21) * size.Y + math.abs(r22) * size.Z + TOUCH
		-- its lowest point over the ground there
		local lx, ly, lz = nearest(p, x, y - 1000, z)
		if ly - groundAt(Vector2.new(lx, lz)) <= TOUCH or y - p.h <= groundAt(Vector2.new(x, z)) then
			p.held = true
			table.insert(open, p)
		end
		list[i] = p
	end
	while #open > 0 do
		local p = table.remove(open) :: any
		for _, q in list do
			if
				not q.held
				and math.abs(p.x - q.x) < p.w + q.w
				and math.abs(p.y - q.y) < p.h + q.h
				and math.abs(p.z - q.z) < p.d + q.d
				and touching(p, q)
			then
				q.held = true
				table.insert(open, q)
			end
		end
	end
	local names, order = {}, {}
	for _, p in list do
		if not p.held then
			local name = p.part.Name
			if not names[name] then
				names[name] = {}
				table.insert(order, name)
			end
			table.insert(names[name], `({math.round(p.x)}, {math.round(p.y)}, {math.round(p.z)})`)
		end
	end
	for i, name in order do
		order[i] = `{#names[name]} {name} {table.concat(names[name], " ", 1, math.min(3, #names[name]))}`
	end
	return order
end

-- Studs from a point to a way through points.
local function distance(p: any, points: { any }): number
	local best = math.huge
	for i = 1, #points do
		local a, b = points[i], points[i + 1] or points[i]
		local ab = b - a
		local t = if ab.Magnitude < 0.01 then 0 else math.clamp((p - a):Dot(ab) / ab:Dot(ab), 0, 1)
		best = math.min(best, (a + ab * t - p).Magnitude)
	end
	return best
end

-- The painted lanes and the mounds of VillageGround, which hold no parts.
local function checkGround(name: string, village: any, parts: { any })
	local plan = load(`{BUILDERS}/VillageGround.luau`)(Kit, "plan")
	local ground, centre = plan.ground[name], village.centre
	local W = load("src/shared/WorldLayout.luau")
	local ways: { any } = {} -- the roads through the village and every lane, with half their width
	for _, road in W.ROADS do
		if distance(centre, road.points) < 30 then
			table.insert(ways, { points = road.points, half = road.width / 2 })
		end
	end
	local bad, doors = {}, table.clone(village.homes)
	for i, row in ground.lanes do
		local points = {}
		for k = 1, #row - 1, 2 do
			table.insert(points, centre + Vector2.new(row[k], row[k + 1]))
		end
		local start, finish = points[1], points[#points]
		for k, home in doors do
			if (home - start).Magnitude < 1 then
				table.remove(doors, k)
				break
			end
		end
		-- a lane ends on the square or on a way that is already joined to it
		local joined = plan.paving(ground, finish.X - centre.X, finish.Y - centre.Y) == ground.square
			and (finish - centre).Magnitude < 37
		for _, way in ways do
			joined = joined or distance(finish, way.points) <= way.half
		end
		if not joined then
			table.insert(bad, `lane {i} ends in the grass`)
		end
		-- the first step belongs to the doorstep
		local walk = table.clone(points)
		walk[1] = start + (points[2] - start).Unit * math.min(5, (points[2] - start).Magnitude)
		for _, part in parts do
			if part.CanCollide and standsIn(part, walk, 2) then
				table.insert(bad, `{part.Name} on lane {i}`)
			end
		end
		table.insert(ways, { points = points, half = plan.half })
	end
	for _, home in doors do
		table.insert(bad, `no lane to the door at ({home.X - centre.X}, {home.Y - centre.Y})`)
	end
	check(`a paved lane to each of {#village.homes} doors`, bad)

	bad = {}
	local spots = { centre, village.meeting }
	for _, list in { village.homes, village.work, village.stalls, village.guards } do
		table.move(list, 1, #list, #spots + 1, spots)
	end
	local steepest = 0
	for i, row in ground.mounds do
		local at, r, h = centre + Vector2.new(row[1], row[2]), row[3], row[4]
		local from = (at - centre).Magnitude
		local clear = math.huge
		for _, way in ways do
			clear = math.min(clear, distance(at, way.points) - way.half - r)
		end
		for _, spot in spots do
			clear = math.min(clear, (spot - at).Magnitude - r)
		end
		if name == POND.village then
			clear = math.min(clear, (centre + POND.at - at).Magnitude - POND.radius - r)
		end
		for _, river in W.RIVERS do
			clear = math.min(clear, distance(at, river.points) - river.width / 2 - r)
		end
		for _, lake in W.LAKES do
			clear = math.min(clear, (lake.c - at).Magnitude - lake.r - r)
		end
		if clear < MOUND_CLEAR then
			table.insert(bad, `mound {i} is {round2(clear)} studs from a way, a spot or water`)
		end
		if from - r < 140 or from + r > 200 then
			table.insert(bad, `mound {i} leaves the ring 140 to 200`)
		end
		for k = i + 1, #ground.mounds do
			local other = ground.mounds[k]
			if (centre + Vector2.new(other[1], other[2]) - at).Magnitude < r + other[3] then
				table.insert(bad, `mounds {i} and {k} overlap`)
			end
		end
		for _, part in parts do
			if standsIn(part, { at }, r) then
				table.insert(bad, `{part.Name} in mound {i}`)
			end
		end
		local function height(x: number, z: number): number
			local d = math.sqrt(x * x + z * z)
			return groundAt(at + Vector2.new(x, z)) + (if d < r then h * (math.cos(math.pi * d / r) + 1) / 2 else 0)
		end
		for x = -r, r, 2 do
			for z = -r, r, 2 do
				local y = height(x, z)
				local steep =
					math.deg(math.atan(math.sqrt((height(x + 2, z) - y) ^ 2 + (height(x, z + 2) - y) ^ 2) / 2))
				steepest = math.max(steepest, steep)
				if steep > MOUND_STEEP and bad[#bad] ~= `mound {i} is too steep` then
					table.insert(bad, `mound {i} is too steep`)
				end
			end
		end
	end
	check(
		`{#ground.mounds} mounds clear of ways, spots, water and parts, steepest slope {math.round(steepest)} degrees`,
		bad
	)
end

local function checkVillage(name: string, folder: any)
	local village = load("src/shared/Villages.luau")["village" .. name]
	local parts, lights, triangles, casting = {}, {}, 0, 0
	for _, d in folder:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(parts, d)
			casting += if d.CastShadow then 1 else 0
		elseif d:IsA("Light") then
			table.insert(lights, { at = d.Parent.CFrame.Position, range = d.Range })
		end
	end
	triangles = tonumber(string.match(Kit.tally(folder), "about (%d+)")) :: number

	-- 1. a person (2 wide, from the knee to the head) fits on every spot, on each of the six stands round a shared one
	-- and behind the first stall, and stands there no higher than on the spot itself
	local bad, spots = {}, 0
	local function stand(what: string, at: any, level: number?): number
		spots += 1
		local ground = groundAt(at)
		local near, floor, on = {}, ground, "the ground"
		for _, part in parts do
			if part.CanCollide and (flat(part.CFrame.Position) - at).Magnitude < part.Size.Magnitude / 2 + 1 then
				table.insert(near, part)
				for up = 0, 10, 0.1 do -- people land on the first thing under a point 10 studs over the ground
					if ground + up > floor and inside(part, Vector3.new(at.X, ground + up, at.Y)) then
						floor, on = ground + up, part.Name
					end
				end
			end
		end
		if level and floor - level > STEP then
			table.insert(bad, `{what} on top of {on}`)
		end
		for _, part in near do
			local hit = false
			for turn = 0, 7 do
				local way = Vector2.new(math.cos(turn * math.pi / 4), math.sin(turn * math.pi / 4))
				for up = 1.6, 5, 0.85 do
					hit = hit or inside(part, Vector3.new(at.X + way.X, floor + up, at.Y + way.Y))
				end
			end
			if hit then
				table.insert(bad, `{what} blocked by {part.Name}`)
			end
		end
		return floor
	end
	local groups = { homes = village.homes, work = village.work, stalls = village.stalls, guards = village.guards }
	groups.meeting = { village.meeting }
	for kind, list in groups do
		for i, at in list do
			local level = stand(`{kind} {i}`, at)
			local far = if kind == "meeting" then 2 * LANE elseif kind == "work" or kind == "stalls" then LANE else nil
			for k = 1, if far then 6 else 0 do
				local a = k / 6 * 2 * math.pi
				stand(`{kind} {i}, person {k}`, at + Vector2.new(math.cos(a), math.sin(a)) * far, level)
			end
		end
	end
	stand("keeper", village.stalls[1] + (village.stalls[1] - village.meeting).Unit * BEHIND)
	check(`{spots} places to stand are free`, bad)

	-- every home still has its door: at the spot, or in Riverbend on the deck its ramp leads up to
	bad = {}
	local reach = if name == "Riverbend" then 24 else 4.5
	for i, at in village.homes do
		local found = false
		for _, part in parts do
			found = found or part.Name == "Door" and (flat(part.CFrame.Position) - at).Magnitude < reach
		end
		if not found then
			table.insert(bad, `home {i} has none`)
		end
	end
	check("a door for every home", bad)

	-- 2. and 3. the Waystone's square and the roads
	bad = {}
	local onRoad = {}
	for _, part in parts do
		if standsIn(part, { village.centre }, WAYSTONE_CLEAR) then
			table.insert(bad, part.Name)
		end
		for i, road in load("src/shared/WorldLayout.luau").ROADS do
			for k = 1, #road.points - 1 do
				local a, b = road.points[k], road.points[k + 1]
				local near = math.min((a - village.centre).Magnitude, (b - village.centre).Magnitude) < 30
				if near and standsIn(part, { a, b }, road.width / 2) then
					table.insert(onRoad, `{part.Name} on road {i}`)
				end
			end
		end
	end
	check(`nothing within {WAYSTONE_CLEAR} studs of the Waystone`, bad)
	check("nothing on the roads", onRoad)

	-- a part that names no variant wears the terrain's photo (PbrMaps' base material overrides), near-black on a leaf;
	-- only turf laid on stone may
	bad = {}
	for _, part in parts do
		local material = part.Material.Name
		if part.MaterialVariant == "" and part.Transparency < 1 then
			local leaf = (material == "Grass" or material == "LeafyGrass") and part.Name ~= "Bank"
			if PLAIN_STONE[material] or material == "Sandstone" or leaf then
				table.insert(bad, `{part.Name} {material}`)
			end
		end
	end
	check("no stone and no leaf wears the terrain's photo", bad)
	bad = {}
	for _, part in parts do
		local size, cf = part.Size / 2, part.CFrame
		for _, x in { -1, 1 } do
			for _, y in { -1, 1 } do
				for _, z in { -1, 1 } do
					local p = flat(cf * (Vector3.new(x, y, z) * size)) - village.centre
					local afloat = name == POND.village and AFLOAT[part.Name] and (p - POND.at).Magnitude < POND.radius
					if p.Magnitude > village.radius and not afloat and not table.find(bad, part.Name) then
						table.insert(bad, part.Name)
					end
				end
			end
		end
	end
	check(`nothing further than {village.radius} studs from the centre, but for a village pond`, bad)
	bad = loose(parts)
	check("no part hangs loose in the air", bad)

	-- a round deck's rail is open only where a bridge or the stair meets it, and no wider than that
	bad = {}
	local decks, openings = 0, 0
	for _, deck in parts do
		if deck.Name ~= "Deck" or shapeOf(deck) ~= "Cylinder" then
			continue
		end
		decks += 1
		local ring, middle, rails = deck.Size.Y / 2, deck.CFrame.Position, {}
		for _, part in parts do
			local at = part.CFrame.Position - middle
			if
				part.Name == "RailGuard"
				and part.CanCollide
				and math.abs(at.Y - 2.1) < 0.1
				and flat(at).Magnitude < ring
			then
				local a, b =
					part.CFrame * Vector3.new(0, 0, part.Size.Z / 2), part.CFrame * Vector3.new(0, 0, -part.Size.Z / 2)
				local from, to = math.atan2(a.Z - middle.Z, a.X - middle.X), math.atan2(b.Z - middle.Z, b.X - middle.X)
				table.insert(rails, { from = from, to = to, a = flat(a), b = flat(b) })
			end
		end
		table.sort(rails, function(p, q)
			return p.from < q.from
		end)
		if #rails == 0 then
			table.insert(bad, "a deck without a rail")
		end
		for i, r in rails do
			local after = rails[i % #rails + 1]
			local wide = (after.a - r.b).Magnitude
			if wide > 1 then
				openings += 1
				local half = (after.from - r.to) % (2 * math.pi) / 2
				local way = Vector3.new(math.cos(r.to + half), 0, math.sin(r.to + half))
				local out, leads = middle + way * (ring - 0.2) + Vector3.yAxis * 0.2, false
				for _, part in parts do
					leads = leads or (part.Name == "BridgePlanks" or part.Name == "Step") and inside(part, out)
				end
				if wide > WAY_OFF or not leads then
					local at = flat(out) - village.centre
					local where = `({math.round(at.X)}, {math.round(at.Y)})`
					table.insert(
						bad,
						`{round2(wide)} studs open at {where}{if leads then "" else ", no way off there"}`
					)
				end
			end
		end
	end
	if decks > 0 then
		check(`{openings} openings in the rails of {decks} round decks, at most {WAY_OFF} studs wide`, bad)
	end

	-- 4. every house differs from its nearest neighbour in plan, height and roof
	bad = {}
	local houses = {}
	for _, model in folder:GetDescendants() do
		if model.ClassName == "Model" and model:GetAttribute("Roof") then
			local walls, top
			for _, part in model:GetDescendants() do
				if part:IsA("BasePart") and part.CanCollide then
					local size = part.Size
					if not walls or size.X * size.Y * size.Z > walls.Size.X * walls.Size.Y * walls.Size.Z then
						walls = part
					end
				end
			end
			for _, part in model:GetDescendants() do
				if part:IsA("BasePart") and not string.match(part.Name, "^Chimney") then
					top = math.max(
						top or -math.huge,
						part.CFrame.Position.Y + math.abs(part.CFrame.UpVector.Y) * part.Size.Y / 2
					)
				end
			end
			local at = flat(walls.CFrame.Position)
			table.insert(houses, {
				name = `{model.Name} {#houses + 1}`,
				roof = model:GetAttribute("Roof"),
				at = at,
				wide = math.max(walls.Size.X, walls.Size.Z),
				deep = math.min(walls.Size.X, walls.Size.Z),
				tall = top - groundAt(at),
			})
		end
	end
	for _, a in houses do
		local b
		for _, other in houses do
			if other ~= a and (not b or (other.at - a.at).Magnitude < (b.at - a.at).Magnitude) then
				b = other
			end
		end
		local plan = math.max(math.abs(a.wide - b.wide), math.abs(a.deep - b.deep))
		local tall = math.abs(a.tall - b.tall)
		if plan < 1 or tall < 1 or a.roof == b.roof then
			local note = `plan {round2(plan)}, height {round2(tall)}, roofs {a.roof}/{b.roof}`
			table.insert(bad, `{a.name} like {b.name}: {note}`)
		end
	end
	check(`{#houses} houses differ from their neighbours`, bad)

	-- 5. the budget
	local cap = BEFORE[name].triangles + MORE_TRIANGLES
	check(`{triangles} triangles, at most {cap}`, if triangles <= cap then {} else { "too many" })
	bad = {}
	for i, a in lights do
		for k = i + 1, #lights do
			local apart = (a.at - lights[k].at).Magnitude
			if apart < LIGHTS_APART then
				table.insert(bad, `{round2(apart)} studs between two`)
			end
		end
	end
	check(`{#lights} lights (before {BEFORE[name].lights}), {LIGHTS_APART} studs apart`, bad)
	bad = {}
	for _, a in lights do
		for x = -a.range, a.range, 2 do
			for y = -a.range, a.range, 2 do
				for z = -a.range, a.range, 2 do
					local reached = 0
					for _, b in lights do
						reached += if (a.at + Vector3.new(x, y, z) - b.at).Magnitude < b.range then 1 else 0
					end
					if reached > 2 and #bad == 0 then
						table.insert(bad, `{reached} at {a.at + Vector3.new(x, y, z)}`)
					end
				end
			end
		end
	end
	check("at most two lights reach one place", bad)
	checkGround(name, village, parts)

	bad = {}
	local kept = {}
	for tag, before in BEFORE[name].tags do
		local count = 0
		for _, d in folder:GetDescendants() do
			count += if d:HasTag(tag) then 1 else 0
			if tag == "NightGlow" and d:HasTag(tag) and d:GetAttribute("GlowColor") == nil then
				table.insert(bad, `{d.Name} has no GlowColor`)
			elseif tag == "Hover" and d:HasTag(tag) and not (d:GetAttribute("Hover") and d:GetAttribute("Spin")) then
				table.insert(bad, `{d.Name} does not turn`)
			end
		end
		table.insert(kept, `{tag} {count} (before {before})`)
		if count < before then
			table.insert(bad, `{before - count} {tag} lost`)
		end
	end
	table.sort(kept)
	check(`tags: {table.concat(kept, ", ")}`, bad)
	bad = {}
	for _, part in parts do
		local size = part.Size
		if part.CastShadow and math.max(size.X, size.Y, size.Z) < 4 then
			table.insert(bad, part.Name)
		end
	end
	check(`{casting} of {#parts} parts cast a shadow, no small one`, bad)
end

for _, name in { "Ashford", "Pinehollow", "Millbrook", "Riverbend" } do
	print(name, load(`{BUILDERS}/{name}.luau`)(Kit))
	local folder = workspace.Map[name].Grey
	checkVillage(name, folder)
	if JSON_FOLDER then
		dump(name, folder)
	end
end
if failures > 0 then
	print(`{failures} checks failed`)
	process.exit(1)
end
