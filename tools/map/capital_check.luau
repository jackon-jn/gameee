--!nocheck
-- Builds the capital's west wall and upper town without Studio and checks what the plan asks of the outline that the
-- arrival hill sees: a wall line that breaks, no two neighbouring towers alike, 10 to 14 unequal roof masses and two
-- bridges, all off the avenues, the lawn, the Waystone and the line of sight from the hill to the clock tower. The
-- real builders run on Lune's instances over HubLayout's ground; doors and houses that stand already need the map.
-- CapitalTwins and CapitalLooks run twice on three made-up houses. TowerRead runs on the tower's real greybox, for its
-- triangles and for the far copy, which the real Skyline.luau then draws for a player who looks up at it.
-- From the repo root: lune run tools/map/capital_check
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox") :: any
local serde = require("@lune/serde")

local Vector3, CFrame, Enum = roblox.Vector3, roblox.CFrame, roblox.Enum
local place = roblox.Instance.new("DataModel")
local workspace = place:GetService("Workspace")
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
	CollectionService = {
		AddTag = function(_, instance: any, tag: string)
			instance:AddTag(tag)
		end,
		GetTagged = function()
			return {}
		end,
	},
}
env = {
	require = function(target: any)
		return load(target.file)
	end,
	game = {
		GetService = function(_, name: string)
			return SERVICES[name] or place:GetService(name)
		end,
	},
	workspace = workspace,
	task = { wait = function() end },
	warn = function(message: string)
		print("warn: " .. message)
	end,
	RaycastParams = {
		new = function()
			return {}
		end,
	},
	Random = {
		new = function(seed: number)
			local state = seed
			local random = {}
			function random.NextNumber(_, low: number?, high: number?): number
				state = (state * 1103515245 + 12345) % 2147483648
				return (low or 0) + ((high or 1) - (low or 0)) * state / 2147483648
			end
			function random.NextInteger(_, low: number, high: number): number
				return low + math.floor(random:NextNumber() * (high - low + 1))
			end
			return random
		end,
	},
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
		"NumberRange",
		"NumberSequence",
		"NumberSequenceKeypoint",
		"ColorSequence",
		"ColorSequenceKeypoint",
	}
do
	env[name] = roblox[name]
end
env.os, env.UDim = os, roblox.UDim -- for Skyline.luau

local H = load("src/shared/HubLayout.luau")
roblox.implementMethod("Workspace", "Raycast", function(_, from: any)
	local y = H.groundY(from.X, from.Z)
	return { Position = Vector3.new(from.X, y, from.Z), Material = Enum.Material.Grass, Instance = workspace.Terrain }
end)

local failures = 0
local function check(what: string, bad: { string })
	print(`{if #bad == 0 then "PASS" else "FAIL"}  {what}{if #bad == 0 then "" else ": " .. table.concat(bad, "; ")}`)
	failures += if #bad == 0 then 0 else 1
end

local Kit = load("tools/world/MapBuilder/Kit.luau")
for _, name in { "ArrivalGrey", "UpperTown" } do
	print(`{name}: {load(`tools/world/MapBuilder/{name}.luau`)(Kit)}`)
end
local named: { [string]: { any } } = {}
for _, part in workspace:GetDescendants() do
	if part:IsA("BasePart") then
		named[part.Name] = named[part.Name] or {}
		table.insert(named[part.Name], part)
	end
end

-- 0. the first run: Arrivals' five lines from the hill to the foot of the lake's bridge hold nothing solid
local LANES = { from = H.HILL.at.X, low = -1 - 4, high = 13 + 4 } -- Arrivals' outer lines and 4 studs beside them
local bridge, inWay = math.huge, {}
for _, part in named.BridgeRamp do
	bridge = math.min(bridge, part.CFrame.X - part.Size.Z / 2)
end
for name, list in named do
	for _, part in list do
		local at, r = part.CFrame.Position, math.max(part.Size.X, part.Size.Z) / 2
		if
			name ~= "Terrain"
			and part.CanCollide
			and at.X + r > LANES.from
			and at.X - r < bridge
			and at.Z + r > LANES.low
			and at.Z - r < LANES.high
			and not string.find(name, "^Bridge")
			and at.Y - part.Size.Y / 2 < H.groundY(at.X, at.Z) + 6
		then
			table.insert(inWay, `{name} at {math.round(at.X)}, {math.round(at.Z)}`)
		end
	end
end
check(`nothing solid on the first run from x {LANES.from} to the bridge at x {math.round(bridge)}`, inWay)

-- 1. the wall, read from north to south: its roofs, and the tops of its towers' neighbours
local towers = named.TowerEave
table.sort(towers, function(a, b)
	return a.CFrame.Z < b.CFrame.Z
end)
local alike, breaks = {}, 0
for i = 2, #towers do
	local a, b = towers[i - 1], towers[i]
	local step = math.abs(a.CFrame.Y - b.CFrame.Y)
	-- the gate's own pair shares its width, because the arch and both doors are fitted between them
	local gate = a.CFrame.Z < 0 and b.CFrame.Z > 0
	local same = math.abs(a.Size.X - b.Size.X) < 1 and a.CFrame.Rotation == b.CFrame.Rotation
	if step < (if gate then 10 else 4) or (same and not gate) then
		table.insert(alike, `towers at z {math.round(a.CFrame.Z)} and {math.round(b.CFrame.Z)}`)
	end
	breaks += if step >= 8 then 1 else 0
end
check("neighbouring wall towers differ in height, and in width or turn (the gate's pair in height only)", alike)
check(`the wall's line breaks at least 5 times ({breaks})`, if breaks >= 5 then {} else { "too even" })

-- the far stand-in stays hidden inside the wall: at every spot of a Line the wall round it is the higher one
local above, flush = {}, {}
for _, line in named.Line do
	local at, top, half = line.CFrame.Position, line.CFrame.Y + line.Size.Y / 2, line.Size.Z / 2
	local function wallAt(z: number): number
		local wall = -math.huge
		for _, part in named.Wall do
			local p = part.CFrame.Position
			if math.abs(p.X - at.X) < 1 and math.abs(p.Z - z) <= part.Size.Z / 2 then
				wall = math.max(wall, p.Y + part.Size.Y / 2)
			end
		end
		return wall
	end
	for z = at.Z - half + 1, at.Z + half - 1, 3 do
		local wall = wallAt(z)
		if top > wall then
			table.insert(above, `x {math.round(at.X)}, z {math.round(z)}: {math.round(top - wall)} over`)
		end
	end
	-- a wall that goes on lower just past the end shows the end face, in one plane with the higher wall's own; where a
	-- tower stands on the joint it hides both
	for _, z in { at.Z - half - 0.3, at.Z + half + 0.3 } do
		local wall, tower = wallAt(z), false
		for _, part in named.Tower do
			tower = tower or (part.CFrame.Position - Vector3.new(at.X, part.CFrame.Y, z)).Magnitude < 6
		end
		if wall > 0 and top > wall and not tower then
			table.insert(flush, `z {math.round(z)}, y {math.round(wall)} to {math.round(top)}`)
		end
	end
end
check("no Line above the wall in front of it", above)
check("no Line ends in the plane where its wall drops to a lower one", flush)

-- 2. the upper town: one plinth, body and ridge beam for each mass, in the same order
local bases, ridges = named.TerracePlinth, named.RoofRidge
check(`10 to 14 roof masses ({#bases})`, if #bases >= 10 and #bases <= 14 then {} else { "count" })
check("two bridges", if #named.BridgeDeck == 2 then {} else { "count" })
local heights, twins, blocked = {}, {}, {}
for i, base in bases do
	local at = base.CFrame.Position
	local ridge = ridges[i].CFrame.Y
	local over = ridge - H.groundY(at.X, at.Z)
	local who = `mass {i} at {math.round(at.X)}, {math.round(at.Z)}`
	if ridge < 80 or over > 130 then
		table.insert(heights, `{who}: ridge {math.round(ridge)}, {math.round(over)} over ground`)
	end
	for other = i + 1, #bases do
		local near = (bases[other].CFrame.Position - at).Magnitude < 130
		if near and math.abs(ridges[other].CFrame.Y - ridge) < 4 then
			table.insert(twins, `masses {i} and {other}`)
		end
	end
	-- its corners and its middle, on the ground
	for _, corner in { { 0, 0 }, { 1, 1 }, { 1, -1 }, { -1, 1 }, { -1, -1 } } do
		local p = base.CFrame * CFrame.new(corner[1] * base.Size.X / 2, 0, corner[2] * base.Size.Z / 2)
		local x, z = p.X, p.Z
		local band = (x + 985) / 515 -- the clock tower stands 515 studs from the hill, 59 to 89 aside
		local onWest = math.abs(z) < 22 and x < -130
		local onSouth = math.abs(x) < 22 and z > 130
		local onLawn = x > -450 and x < -150 and z > 130 and z < 340
		local inSight = x < -470 and z > 59 * band and z < 89 * band
		if onWest or onSouth or onLawn or inSight or math.sqrt(x * x + z * z) < 60 then
			table.insert(blocked, `{who}: corner {math.round(x)}, {math.round(z)}`)
		end
	end
end
check("every ridge is 80 or higher and at most 130 over its ground", heights)
check("masses near each other differ in height", twins)
check("avenues, lawn, Waystone and the hill's sight of the clock tower stay free", blocked)

-- The side of a mass that looks at the gate street (z 0) needs windows where a player on the street sees that side.
-- Every part and every planned house is a convex body: the normals and distances of its planes, in its own space.
local bodies = {}
local function body(at: any, size: any, shape: string)
	local half = size / 2
	local normals = { Vector3.xAxis, -Vector3.xAxis, Vector3.yAxis, -Vector3.yAxis, Vector3.zAxis, -Vector3.zAxis }
	local reach = { half.X, half.X, half.Y, half.Y, half.Z, half.Z }
	if shape == "Wedge" then
		table.insert(normals, Vector3.new(0, half.Z, -half.Y).Unit)
		table.insert(reach, 0)
	elseif shape == "Cylinder" then
		for i = 0, 15 do
			table.insert(normals, Vector3.new(0, math.cos(i * math.pi / 8), math.sin(i * math.pi / 8)))
			table.insert(reach, math.min(half.Y, half.Z))
		end
	end
	table.insert(bodies, { to = at:Inverse(), at = at.Position, r = half.Magnitude, normals = normals, reach = reach })
end
for _, part in workspace:GetDescendants() do
	if part:IsA("BasePart") and part.ClassName ~= "Terrain" and part.Transparency < 0.5 then
		local drum = part.ClassName == "Part" and part.Shape == Enum.PartType.Cylinder
		body(part.CFrame, part.Size, if part.ClassName == "WedgePart" then "Wedge" elseif drum then "Cylinder" else "")
	end
end
env.Vector2 = roblox.Vector2
local function planned(house: any, height: number)
	local at = CFrame.new(house.c.X, H.groundY(house.c.X, house.c.Y) + height / 2, house.c.Y)
	body(at, Vector3.new(house.size.X, height, house.size.Y), "")
end
for _, house in load("src/shared/CapitalLayout.luau").BLOCKS do
	planned(house, house.height + (if house.kind == "House" then 9 else 0)) -- 9 and 12: their roofs
end
for _, house in H.BUILDINGS do
	planned(house, house.height + 12)
end
-- The bodies that reach within `spare` studs of the line between two points.
local function between(from: { any }, eye: any, target: any, spare: number): { any }
	local way, close = target - eye, {}
	for _, solid in from do
		local off = solid.at - eye
		local along = math.clamp(off:Dot(way) / way:Dot(way), 0, 1)
		if (off - way * along).Magnitude <= solid.r + spare then
			table.insert(close, solid)
		end
	end
	return close
end
local last: any = nil -- what hid one point most likely hides the next one too, so it is asked first
local function sees(eye: any, target: any, around: { any }): boolean
	local way = target - eye
	local function hides(solid: any): boolean
		local from, step = solid.to * eye, solid.to:VectorToWorldSpace(way)
		local enter, leave = 0, 1 - 0.5 / way.Magnitude
		for i, normal in solid.normals do
			local rate, room = normal:Dot(step), solid.reach[i] - normal:Dot(from)
			if math.abs(rate) < 1e-9 then
				leave = if room < 0 then -1 else leave
			elseif rate > 0 then
				leave = math.min(leave, room / rate)
			else
				enter = math.max(enter, room / rate)
			end
		end
		return enter < leave
	end
	if last and hides(last) then
		return false
	end
	for _, solid in between(around, eye, target, 0) do
		if hides(solid) then
			last = solid
			return false
		end
	end
	for i = 1, 39 do
		local p = eye:Lerp(target, i / 40)
		if H.groundY(p.X, p.Z) > p.Y then
			return false
		end
	end
	return true
end
local EYES = {} -- the whole street
for x = -540, -40, 20 do
	for _, z in { -14, 0, 14 } do
		table.insert(EYES, Vector3.new(x, H.groundY(x, z) + 6, z))
	end
end
local SEEN = 6000 -- px² of wall on a 1080p screen (fov 70), about 80 by 80, from which a blank side reads as a blank block
local PX = 540 / math.tan(math.rad(35)) -- the screen's px for one stud at one stud away
local masses, blank = {}, {}
for _, part in workspace.Map.SpawnHub.UpperTown.UpperTownOutline:GetChildren() do
	if part.Name == "TerracePlinth" then
		table.insert(masses, { at = part.CFrame.Position })
	end
	table.insert(masses[#masses], part)
end
-- The sides of a mass's parts of these names that look both at the street and at the eye.
local function sides(mass: any, names: string, eye: any): { any }
	local street, list = Vector3.new(0, 0, if mass.at.Z < 0 then 1 else -1), {}
	for _, part in ipairs(mass) do
		local at, size = part.CFrame, part.Size
		for _, axis in
			if string.find(names, part.Name, 1, true)
				then { Vector3.xAxis, -Vector3.xAxis, Vector3.zAxis, -Vector3.zAxis }
				else {}
		do
			local out = at:VectorToWorldSpace(axis)
			local thick = if axis.X ~= 0 then size.X else size.Z
			local wide = if axis.X ~= 0 then size.Z else size.X
			local middle = at.Position + out * (thick / 2 + 0.15)
			local slope = part.Name == "GableWall" and axis.Z ~= 0 -- a wedge's ends are its ±X sides
			if out:Dot(street) >= 0.7 and out:Dot(eye - middle) > 0 and not slope then
				local across = at:VectorToWorldSpace(if axis.X ~= 0 then Vector3.zAxis else Vector3.xAxis)
				table.insert(
					list,
					{ part = part, out = out, across = across, middle = middle, wide = wide, thick = thick }
				)
			end
		end
	end
	return list
end
-- How many px² of a mass's wall the eye sees; without `around`, as if nothing stood in between.
local function wallSeen(mass: any, eye: any, around: { any }?): number
	local area = 0
	for _, side in sides(mass, "HouseBody JettyStorey GableWall", eye) do
		local high = side.part.Size.Y
		local rows = math.max(3, math.ceil(high / 6))
		for a = 0.5, 7.5 do
			for b = 0.5, rows - 0.5 do
				local u, v = a / 8 - 0.5, b / rows - 0.5
				local point = side.middle + side.across * (u * side.wide) + Vector3.yAxis * (v * high)
				if (side.part.Name ~= "GableWall" or v <= u) and (not around or sees(eye, point, around)) then
					local way = eye - point
					area += side.wide / 8 * high / rows * side.out:Dot(way.Unit) * (PX / way.Magnitude) ^ 2
				end
			end
		end
	end
	return area
end
for i, mass in masses do
	local worst, few, spot = 0, 0, nil
	for _, eye in EYES do
		if wallSeen(mass, eye) < SEEN then
			continue
		end
		local around, panes = between(bodies, eye, mass.at, 130), 0 -- a mass is at most 110 high from its plinth
		for _, side in sides(mass, "Window", eye) do
			panes += if side.wide > side.thick and sees(eye, side.middle, around) then 1 else 0
		end
		local area = if panes < 2 then wallSeen(mass, eye, around) else 0
		if area >= SEEN and area > worst then
			worst, few, spot = area, panes, eye
		end
	end
	if spot then
		table.insert(
			blank,
			`mass {i} at {math.round(mass.at.X)}, {math.round(mass.at.Z)}: {few} in {math.round(worst)} px² from {spot.X}, {spot.Z}`
		)
	end
end
check(`every wall that fills {SEEN} px² from any of {#EYES} spots on the gate street shows 2 windows there`, blank)

-- 3. what phones pay
-- The lead's numbers for this package: with them each of the four measured views (hill, hill tilted up, gate street,
-- square) stays at or below the triangles it had before the package.
local BUDGET = { parts = 260, triangles = 3600 }
local TOWER_TRIANGLES = 4400 -- the Book Tower's added parts with its cloud collar
local CLOUD_TRIANGLES = 2920 -- HubTowerCloudA's own count
local triangles, parts, loose, neon = 0, 0, 0, 0
for _, part in workspace.Map.SpawnHub.UpperTown:GetDescendants() do
	if part:IsA("BasePart") then
		parts += 1
		triangles += if part.ClassName == "WedgePart" then 8 else 12
		loose += if part.Anchored then 0 else 1
		neon += if part.Material == Enum.Material.Neon then 1 else 0
	end
end
check(
	`the upper town stays inside {BUDGET.parts} parts and {BUDGET.triangles} triangles ({parts}, {triangles})`,
	if parts <= BUDGET.parts and triangles <= BUDGET.triangles then {} else { "over" }
)
check("everything is anchored and nothing is neon", if loose + neon == 0 then {} else { `{loose} loose, {neon} neon` })

-- 4. the repaint and the three houses: right once, and a second run changes nothing
local hub = workspace.Map.SpawnHub
local houses = roblox.Instance.new("Folder")
houses.Name, houses.Parent = "Houses", hub
local function mesh(parent: any, name: string, variant: string, size: any, at: any)
	local part = roblox.Instance.new("Part")
	part.Name, part.MaterialVariant, part.Size, part.CFrame = name, variant, size, at
	part.Anchored = true
	part:SetAttribute("PbrLook", "old")
	part.Parent = parent
	return part
end
for i, name in { "HouseD_6", "HouseD_20", "HouseD_32" } do
	local foot = CFrame.new(-455, 31, 90 * i)
	local house, glow = roblox.Instance.new("Model"), roblox.Instance.new("Model")
	house.Name, glow.Name = name, name .. "_Glow"
	house.Parent, glow.Parent = houses, houses
	mesh(house, "DarkStone", "Aev_WeatheredStone", Vector3.new(24, 4, 22), foot * CFrame.new(0, 2, 0))
	mesh(house, "Stone", "Aev_CarvedStone", Vector3.new(22, 14, 20), foot * CFrame.new(0, 11, 0))
	mesh(house, "RoofBlue", "Aev_BlueRoofTiles", Vector3.new(26, 14, 24), foot * CFrame.new(0, 25, 0))
	mesh(house, "RuneRing", "Pbr_KerbSetts", Vector3.new(4, 1, 12), foot * CFrame.new(0, 0.5, 30))
	mesh(house, "Leaf", "Aev_Leaf", Vector3.new(2, 20, 8), foot * CFrame.new(0, 12, 11))
	mesh(glow, "Glow", "", Vector3.new(4, 4, 1), foot * CFrame.new(0, 10, 10))
end
local function run(name: string): string
	return load(`tools/world/MapBuilder/{name}.luau`)(Kit)
end
print(`CapitalTwins: {run("CapitalTwins")}`)
print(`CapitalLooks: {run("CapitalLooks")}`)
local function state(): string
	local lines = {}
	for _, part in houses:GetDescendants() do
		if part:IsA("BasePart") then
			table.insert(lines, `{part.Name} {part.Size} {part.CFrame} {part.Color} {part.MaterialVariant}`)
		end
	end
	return table.concat(lines, "\n")
end
local once, wrong = state(), {}
run("CapitalTwins")
run("CapitalLooks")
if state() ~= once then
	table.insert(wrong, "a second run changes the houses")
end
local roofs = {}
for i, name in { "HouseD_6", "HouseD_20", "HouseD_32" } do
	local house, foot = houses[name], Vector3.new(-455, 31, 90 * i)
	local roof, wall = house.RoofBlue, house.DarkStone
	roofs[`{roof.MaterialVariant} {roof.Color}`] = true
	if house.RuneRing.MaterialVariant ~= "Cap_CastleAshlar" then
		table.insert(wrong, `{name} kept its dark setts`)
	end
	if math.abs(wall.CFrame.Y - wall.Size.Y / 2 - foot.Y) > 0.01 then
		table.insert(wrong, `{name} left the ground`)
	end
	if (house:FindFirstChild("Leaf") ~= nil) ~= (i == 1) then
		table.insert(wrong, `{name}: wrong ivy`)
	end
	-- the pane of light, 10 studs before the door, turns and grows with its house
	local glow = houses[name .. "_Glow"].Glow.CFrame.Position - foot
	local want = if i == 2 then Vector3.new(9.5, 9, 0) else Vector3.new(0, if i == 3 then 11.4 else 10, 10)
	if (glow - want).Magnitude > 0.01 then
		table.insert(wrong, `{name}: its light stands at {glow}`)
	end
end
for _, part in houses:GetDescendants() do
	if part:IsA("BasePart") and part.Name ~= "Leaf" and part.Name ~= "Glow" then
		if string.sub(part.MaterialVariant, 1, 4) ~= "Cap_" or part:GetAttribute("PbrLook") then
			table.insert(wrong, `{part:GetFullName()} wears {part.MaterialVariant}`)
		end
	end
end
local kinds = 0
for _ in roofs do
	kinds += 1
end
if kinds ~= 3 then
	table.insert(wrong, `{kinds} kinds of roof`)
end
check("the three houses differ, stand on the ground, wear painted looks, and a second run changes nothing", wrong)
-- the open world's Waystones and signposts: the dark photo goes, tint, carved stone and marble stay, a second run finds
-- nothing
local world = Kit.area("OpenWorld", "jackon-jn")
local stand, dress = roblox.Instance.new("Folder"), roblox.Instance.new("Folder")
local signs, sign = roblox.Instance.new("Folder"), roblox.Instance.new("Model")
stand.Name, dress.Name, signs.Name, sign.Name = "Waystones", "KitDress", "Roads", "BiomeSignpost"
stand.Parent, dress.Parent, signs.Parent, sign.Parent = world, world, dress, signs
local shaft = mesh(stand, "HStone", "Aev_CarvedStone", Vector3.one, CFrame.identity)
shaft.Color = roblox.Color3.fromRGB(190, 182, 170)
local marble = mesh(stand, "HMarble", "Aev_WeatheredMarble", Vector3.one, CFrame.identity)
local rock = mesh(sign, "Rock", "", Vector3.one, CFrame.identity)
local post = mesh(sign, "Post", "Aev_WeatheredStone", Vector3.one, CFrame.identity)
post.Color = roblox.Color3.fromRGB(120, 110, 90)
local looks = load("tools/world/MapBuilder/CapitalLooks.luau")
local first, again = looks(Kit, "roads"), looks(Kit, "roads")
check(
	`the roads' stones and signposts lose the dark photo ({first})`,
	if post.MaterialVariant == "Cap_CastleAshlar"
			and post.Color == roblox.Color3.fromRGB(120, 110, 90)
			and shaft.MaterialVariant == "Aev_CarvedStone"
			and shaft.Color == roblox.Color3.fromRGB(190, 182, 170)
			and marble.MaterialVariant == "Aev_WeatheredMarble"
			and rock.Color == roblox.Color3.fromRGB(196, 188, 176)
			and again == "repainted: "
		then {}
		else { again }
)
-- plain stone gets a stone of its own, lighter; leaves, hidden boxes and what already names a variant stay
for _, path in
	{
		"Ashford.Grey",
		"Millbrook.Grey",
		"Pinehollow.Grey",
		"Riverbend.Grey",
		"SpawnHub.SpawnGrove",
		"OpenWorld.KitDress.Trees",
		"OpenWorld.LandmarkGreybox.CitadelGreybox",
		"OpenWorld.MicroPois",
		"OpenWorld.VistaHook.CathedralRuins",
		"OpenWorld.WildSites.BarrowCamp",
		"OpenWorld.WildSites.FrontierWatch",
	}
do
	local names = string.split(path, ".")
	local at = Kit.area(table.remove(names, 1) :: string, "jackon-jn")
	for _, name in names do
		at = Kit.folder(at, name)
	end
end
local grey = workspace.Map.Ashford.Grey
local function plain(name: string, material: any, variant: string)
	local part = mesh(grey, name, variant, Vector3.one, CFrame.identity)
	part.Material, part.Color = material, roblox.Color3.fromRGB(100, 90, 250)
	return part
end
local wall, hidden = plain("Wall", Enum.Material.Limestone, ""), plain("Hidden", Enum.Material.Rock, "")
local rune = plain("Rune", Enum.Material.Slate, "")
rune.Parent = workspace.Map.SpawnHub.SpawnGrove
local moss, done = plain("Moss", Enum.Material.LeafyGrass, ""), plain("Done", Enum.Material.Rock, "Aev_MossyRock")
hidden.Transparency = 1
local perch = roblox.Instance.new("Model")
perch.Name, perch.Parent = "ArcherPerch_A", world.MicroPois
local planks, crate = plain("Wood", Enum.Material.Wood, ""), plain("Wood", Enum.Material.Wood, "")
planks.Parent = perch
first, again = looks(Kit, "stones"), looks(Kit, "stones")
check(
	`plain stone loses the terrain's photo ({first})`,
	if first == "repainted: Ashford.Grey 1, SpawnHub.SpawnGrove 1, OpenWorld.MicroPois 1"
			and again == "repainted: "
			and looks(Kit) == "repainted: " -- the city's own pass leaves the grove's stone
			and rune.MaterialVariant == "Pbr_Flagstone"
			and wall.MaterialVariant == "Cap_CastleAshlar"
			and wall.Color == roblox.Color3.new(120 / 255, 108 / 255, 1)
			and hidden.MaterialVariant == ""
			and planks.MaterialVariant == Kit.LOOKS.Wood.variant
			and crate.MaterialVariant == ""
			and moss.MaterialVariant == ""
			and done.MaterialVariant == "Aev_MossyRock"
		then {}
		else { first, again, tostring(wall.Color) }
)
-- leaves turn smooth in their own colour, in the kits too; turf on stone keeps the terrain's photo; runes take rune stone
local kit = roblox.Instance.new("Folder")
SERVICES.ServerStorage.FoliageKit = kit
SERVICES.ServerStorage.FindFirstChild = function(services: any, name: string)
	return services[name]
end
local bank, carved = plain("Bank", Enum.Material.LeafyGrass, ""), plain("HRune", Enum.Material.Slate, "")
local oak, fern = plain("Leaf", Enum.Material.LeafyGrass, "Aev_LeafCanopy"), plain("Fern", Enum.Material.Grass, "")
oak.Color, oak.Parent, fern.Parent = roblox.Color3.fromRGB(104, 112, 58), kit, kit
first, again = looks(Kit, "plain"), looks(Kit, "plain")
check(
	`leaves turn smooth, turf stays ({first})`,
	if first == "repainted: Fern 1, HRune 1, Moss 1"
			and again == "repainted: "
			and moss.Material == Enum.Material.SmoothPlastic
			and moss.Color == roblox.Color3.fromRGB(100, 90, 250)
			and bank.Material == Enum.Material.LeafyGrass
			and oak.Material == Enum.Material.LeafyGrass
			and carved.MaterialVariant == "Aev_RuneStone2"
			and looks(Kit, "stones") == "repainted: "
		then {}
		else { first, again }
)
local bright = looks(Kit, "lighter")
check(
	`the dark tint over the leaf photo turns light, and back ({bright})`,
	if bright == "repainted: Leaf 1"
			and looks(Kit, "lighter") == "repainted: "
			and oak.Color == roblox.Color3.fromRGB(191, 197, 139)
			and looks(Kit, "darker") == bright
			and oak.Color == roblox.Color3.fromRGB(104, 112, 58)
		then {}
		else { bright, tostring(oak.Color) }
)
SERVICES.ServerStorage.FoliageKit = nil
-- a house without its light model is repainted all the same
houses.HouseD_20_Glow:Destroy()
houses.HouseD_20:SetAttribute("Twin", nil) -- so the builder takes it for a new one
local fine, notes = pcall(run, "CapitalTwins")
check(
	"a house without its glow does not stop the builder",
	if fine and string.find(notes, "HouseD_20 changed", 1, true) then {} else { tostring(notes) }
)

-- 5. the Book Tower and its far copy, which must keep its shape when the engine swaps the two
local function model(parent: any, name: string): any
	local made = roblox.Instance.new("Model")
	made.Name, made.Parent = name, parent
	return made
end
local stops = {}
local function refuse(missing: string)
	local calm, refusal = pcall(run, "TowerRead")
	if not (calm and string.find(refusal, "no tower kit", 1, true)) then
		table.insert(stops, `{missing}: {refusal}`)
	end
end
refuse("no greybox")
local greybox = model(model(hub, "LandmarkGreybox"), "TowerGreybox")
local impostor, entrance = model(greybox, "Impostor"), model(hub, "BookTowerEntrance")
local kit = model(greybox, "Kit")
refuse("an empty Kit")
check("without the tower's kit TowerRead says so, and the builders after it still run", stops)
local stone = roblox.Instance.new("MeshPart")
stone.Name, stone.Parent = "Stone", model(kit, "LmTowerShaft1")
model(greybox, "CloudCrown"):SetAttribute("SkylineFloating", true)
-- the greybox that landmark_dress hides in Impostor, without the parts that it takes away or moves
local GONE = "Beacon BeaconBeam FloatingPage CloudBelt1600 Girdle4 Belfry CrownSpire CoreShaft LiftLanding"
for _, saved in serde.decode("json", fs.readFile("art/lm_tower/greybox.json")).parts do
	local away = table.find(string.split(GONE, " "), saved.n) and (saved.path == "" or saved.n == "LiftLanding")
	if not away and saved.path ~= "SkyLift" then
		local class, shape = string.match(saved.cls, "^(%w+)%.?(%w*)$")
		local part = roblox.Instance.new(class)
		if shape ~= "" then
			part.Shape = Enum.PartType[shape]
		end
		part.Name, part.Size, part.CFrame =
			saved.n, Vector3.new(table.unpack(saved.s)), CFrame.new(table.unpack(saved.cf))
		part.Material, part.Color = Enum.Material[saved.mat], roblox.Color3.fromRGB(table.unpack(saved.rgb))
		part.Transparency = 1
		part:SetAttribute("Transparency", 0)
		part.Parent = impostor
	end
end
mesh(entrance, "WallBandLow", "", Vector3.one, CFrame.new())
mesh(entrance, "CloudBank", "", Vector3.one, CFrame.new())
local cloud = roblox.Instance.new("MeshPart")
cloud.Size, cloud.CFrame = Vector3.new(420, 60, 420), CFrame.new()
SERVICES.ServerStorage.HubHeroKit = { HubTowerCloudA = { HCloud = cloud } }
local report = run("TowerRead")
print(`TowerRead: {report}`)
local boxes = tonumber(string.match(report, "about (%d+) triangles")) :: number
local total = boxes + CLOUD_TRIANGLES
check(
	`the Book Tower's additions stay inside {TOWER_TRIANGLES} triangles with the collar ({total})`,
	if total <= TOWER_TRIANGLES then {} else { "over" }
)
local rings, shaft, odd = {}, {}, {}
for _, part in impostor.TowerRead:GetChildren() do
	if part.Name == "FarBand" then
		rings[`{part.Size} {part.CFrame} {part.Color}`] = true
	end
end
local skylines = { greybox } -- the tower, then the models that hold a stretch of the far shaft alone
for _, child in greybox:GetChildren() do
	if child:HasTag("Skyline") then
		table.insert(skylines, child)
	end
end
for _, skyline in skylines do
	for _, part in skyline.Impostor:GetDescendants() do
		if part.Name == "FarShaft" then
			table.insert(shaft, part)
		end
	end
end
for _, part in greybox.TowerRead:GetChildren() do
	if part.Name == "Band" and not rings[`{part.Size} {part.CFrame} {part.Color}`] then
		table.insert(odd, `no far ring at {math.round(part.CFrame.Y)}`)
	end
end
table.sort(shaft, function(a, b)
	return a.CFrame.Y < b.CFrame.Y
end)
local reach = 1750 -- the greybox drum's top
for _, part in shaft do
	if part.CFrame.Y - part.Size.X / 2 > reach + 0.1 then
		table.insert(odd, `a gap in the far shaft at {math.round(reach)}`)
	end
	reach = part.CFrame.Y + part.Size.X / 2
end
if #entrance:GetChildren() > 0 then
	table.insert(odd, "old bands or cloud discs left")
end
check("the tower's far copy has the real rings, and a shaft without gaps", odd)

-- The far shaft on the screen: a flat copy that faces the screen climbs past the real shaft, and slides off beside it,
-- when its pieces stand far above the middle of their model. It has to come out of the collar, stand where the real
-- shaft stands and end where that goes into the cloud crown, also when a player looks up past the tower.
local ENTRY = 4360 -- where the crown's cloud closes round the real shaft
-- px that the middle of a piece may stand beside the real shaft, which is 62 wide at 2,300 studs. Only the middle is
-- measured: a piece is drawn upright, so its ends stand further off the leaning real shaft (28 px at pitch 50).
local ASIDE = 20
local VIEWS = { { 2300, 20, 10 }, { 1500, 20, 20 }, { 1400, 30, 20 }, { 3500, 10, 30 } } -- studs, pitch, yaw
for _, away in { 1400, 2300, 3500 } do
	for _, pitch in { 0, 20, 40, 50 } do
		table.insert(VIEWS, { away, pitch, 0 })
		table.insert(VIEWS, { away, pitch, 20 })
	end
end
local quiet = { Connect = function() end }
SERVICES.CollectionService = {
	GetTagged = function()
		return skylines
	end,
	GetInstanceAddedSignal = function()
		return quiet
	end,
	GetInstanceRemovedSignal = function()
		return quiet
	end,
}
SERVICES.Lighting = {
	GetSunDirection = function()
		return Vector3.new(0.5, 0.8, 0.2)
	end,
	FindFirstChildOfClass = function() end,
}
for _, part in greybox:GetDescendants() do
	if part:IsA("BasePart") then
		part.Position = part.CFrame.Position -- Lune does not derive it
	end
end
local Skyline = load("src/client/Systems/Ambience/Skyline.luau")
Skyline.start()
local boards, haze = {}, roblox.Color3.new(0.6, 0.6, 0.6)
for _, anchor in workspace:GetDescendants() do
	if anchor.Name == "SkylineImpostor" then
		table.insert(boards, anchor)
	end
end
-- what the copy shows: the shaft's pieces from the lowest up, the collar's, and the outline's highest
local function drawn(eye: Vector3, camera: CFrame): ({ any }, { any }, any)
	Skyline.update(eye + Vector3.zAxis * 9000, haze) -- it redraws only after a move
	Skyline.update(eye, haze)
	Skyline.cull({ CFrame = camera, FieldOfView = 70, ViewportSize = roblox.Vector2.new(1920, 1080) })
	local pieces, puffs, drum = {}, {}, nil
	for _, board in boards do
		local gui, at = board:FindFirstChildOfClass("BillboardGui"), camera:PointToObjectSpace(board.Position)
		local k = gui.Size.X.Scale / -at.Z * PX
		for _, frame in if gui.Enabled then gui:GetChildren() else {} do
			local wide, high = frame.Size.X.Scale * k, frame.Size.Y.Scale * k
			local left = at.X / -at.Z * PX + (frame.Position.X.Scale - 0.5) * k
			local top = at.Y / -at.Z * PX + (0.5 - frame.Position.Y.Scale) * k
			local seen = { foot = top - high, top = top, left = left, right = left + wide, x = left + wide / 2 }
			if not frame.Visible then
				continue
			elseif frame.ZIndex == 4 and high * 3 >= wide then -- flatter ones are the drum's rings and discs
				table.insert(pieces, seen)
			elseif frame.ZIndex == 5 then
				table.insert(puffs, seen)
			elseif frame.ZIndex == 3 and (not drum or top > drum.top) then
				drum = seen
			end
		end
	end
	table.sort(pieces, function(a, b)
		return a.foot < b.foot
	end)
	return pieces, puffs, drum
end
local strips, asides, bent, beside = {}, {}, {}, {}
for _, view in VIEWS do
	local away, pitch, yaw = view[1], math.rad(view[2]), math.rad(view[3])
	local where = table.concat(view, "/")
	local eye = Vector3.new(-away, 150, -260)
	local look = Vector3.new(math.cos(pitch) * math.cos(yaw), math.sin(pitch), math.cos(pitch) * math.sin(yaw))
	local camera = CFrame.lookAt(eye, eye + look)
	local function px(y: number): (number, number) -- a point of the real shaft's axis, from the screen's middle
		local at = camera:PointToObjectSpace(Vector3.new(0, y, -260))
		return at.X / -at.Z * PX, at.Y / -at.Z * PX
	end
	local pieces, puffs, drum = drawn(eye, camera)
	-- 1. out of the collar: no sky above it, nothing below it beside the drum
	local lowest = pieces[1]
	if drum and lowest and lowest.foot < 540 then -- both boards on the screen
		local under, over = math.huge, -math.huge
		for _, puff in puffs do
			under = math.min(under, puff.foot)
		end
		for _, x in { lowest.left + 1, lowest.x, lowest.right - 1 } do
			local cover = if x > drum.left and x < drum.right then drum.top else -math.huge
			for _, puff in puffs do -- a frame with round ends
				local r = (puff.top - puff.foot) / 2
				local past = math.max(0, math.abs(x - puff.x) - ((puff.right - puff.left) / 2 - r))
				if past < r then
					cover = math.max(cover, puff.foot + r + math.sqrt(r * r - past * past))
				end
			end
			-- looking up higher than 20 degrees, the drum's own copy and its collar slide off beside the tower too
			if cover > -math.huge or view[2] <= 20 then
				over = math.max(over, lowest.foot - cover)
			end
		end
		if over > 1 and lowest.foot > -540 then
			table.insert(beside, `{where}: {math.round(over)} px of sky over the collar`)
		end
		local out = math.max(lowest.right - drum.right, drum.left - lowest.left)
		if out > 3 and under - lowest.foot > 1 and under > -540 then
			table.insert(
				beside,
				`{where}: hangs {math.round(under - lowest.foot)} px out of the collar beside the drum`
			)
		end
	end
	-- 2. on to the crown without a gap, where the real one stands
	local _, entry = px(ENTRY)
	local x1, y1 = px(1000)
	local x2, y2 = px(4000)
	local top, aside = -math.huge, 0
	for i, piece in pieces do
		if i > 1 and piece.foot > top + 1 and piece.foot > -540 and top < 540 then
			table.insert(bent, `{where}: a gap of {math.round(piece.foot - top)} px`)
		end
		top = math.max(top, piece.top)
		if piece.foot < 540 and piece.top > -540 then
			local real = x1 + (x2 - x1) * ((piece.foot + piece.top) / 2 - y1) / (y2 - y1)
			aside = math.max(aside, math.abs(piece.x - real))
		end
	end
	if pieces[1] then
		table.insert(strips, `{where}: {math.round(top)} of {math.round(entry)}`)
	end
	-- the crown's copy hangs 50 px and more under the entry, so a top up to 30 px short of it stays covered
	if top > entry or (entry < 540 and top < entry - 30) then
		table.insert(bent, `{where}: ends {math.round(top - entry)} px off`)
	end
	if yaw > 0 then
		table.insert(asides, `{where}: {math.round(aside)}`)
	end
	if aside > ASIDE then
		table.insert(beside, `{where}: {math.round(aside)} px aside`)
	end
end
print(`the far shaft's top of the real entry, px (studs/pitch/yaw): {table.concat(strips, ", ")}`)
print(`px that it stands beside the real shaft: {table.concat(asides, ", ")}`)
check("the far shaft ends at the cloud crown, not above it, for a player who looks up", bent)
check(
	`one far shaft, out of the collar and at most {ASIDE} px beside the real one, for a player who looks past it`,
	beside
)
-- On the main road the copies go off one after another as the player comes nearer. One that goes off before the one above
-- it leaves a hole, with sky in it if the engine does not draw the real shaft that far up (the lowest quality). Only
-- holes between copies count: once the upper two are off, the shaft over FarShaftLow is the real one alone.
local holes, offAt = {}, {}
for x = -1500, -500, 5 do
	local eye = Vector3.new(x, 100, 0)
	local toTower = Vector3.new(-x, 0, -260).Unit
	for _, pitch in { 40, 50, 60 } do
		local look = toTower * math.cos(math.rad(pitch)) + Vector3.yAxis * math.sin(math.rad(pitch))
		local top
		for _, piece in drawn(eye, CFrame.lookAt(eye, eye + look)) do
			if top and piece.foot > top + 1 and piece.foot > -540 and top < 540 then
				table.insert(holes, `x {x}, pitch {pitch}: {math.round(math.min(piece.foot, 540) - top)} px of sky`)
			end
			top = math.max(top or piece.top, piece.top)
		end
	end
	for i, board in boards do
		if i > 1 and not offAt[i] and not board:FindFirstChildOfClass("BillboardGui").Enabled then
			offAt[i] = `{skylines[i].Name} {x}`
		end
	end
end
print(`on the main road the far shaft's copies go off at x: {table.concat(offAt, ", ", 2)}`)
check("no hole in the far shaft anywhere on the main road from x -1500 to -500", holes)
if failures > 0 then
	print(`{failures} checks failed`)
	process.exit(1)
end
