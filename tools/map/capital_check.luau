--!nocheck
-- Builds the capital's west wall and upper town without Studio and checks what the plan asks of the outline that the
-- arrival hill sees: a wall line that breaks, no two neighbouring towers alike, 10 to 14 unequal roof masses and two
-- bridges, all off the avenues, the lawn, the Waystone and the line of sight from the hill to the clock tower. The
-- real builders run on Lune's instances over HubLayout's ground; doors and houses that stand already need the map.
-- The builders that change what stands run on made-up stand-ins: CapitalTwins and CapitalLooks twice on three houses,
-- TowerRead on a tower of one mesh, for its triangles and for the far copy that has to match it.
-- From the repo root: lune run tools/map/capital_check
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox") :: any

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
local above = {}
for _, line in named.Line do
	local at, top = line.CFrame.Position, line.CFrame.Y + line.Size.Y / 2
	for z = at.Z - line.Size.Z / 2 + 1, at.Z + line.Size.Z / 2 - 1, 3 do
		local wall = -math.huge
		for _, part in named.Wall do
			local p = part.CFrame.Position
			if math.abs(p.X - at.X) < 1 and math.abs(p.Z - z) <= part.Size.Z / 2 then
				wall = math.max(wall, p.Y + part.Size.Y / 2)
			end
		end
		if top > wall then
			table.insert(above, `x {math.round(at.X)}, z {math.round(z)}: {math.round(top - wall)} over`)
		end
	end
end
check("no Line above the wall in front of it", above)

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

-- 3. what phones pay
-- The lead's numbers for this package: with them each of the four measured views (hill, hill tilted up, gate street,
-- square) stays at or below the triangles it had before the package.
local BUDGET = { parts = 240, triangles = 3600 }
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
local greybox = model(model(hub, "LandmarkGreybox"), "TowerGreybox")
local impostor, entrance = model(greybox, "Impostor"), model(hub, "BookTowerEntrance")
local stone = roblox.Instance.new("MeshPart")
stone.Name, stone.Parent = "Stone", model(model(greybox, "Kit"), "LmTowerShaft1")
for _, name in { "UpperDrum", "MidRing", "GalleryDeck", "GalleryRoof" } do
	mesh(impostor, name, "", Vector3.new(6, 224, 224), CFrame.new(0, 800, -260))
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
	elseif part.Name == "FarShaft" then
		table.insert(shaft, part)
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
local reach = 1750 -- the greybox drum's top; the cloud crown's own far copy starts at 4336
for _, part in shaft do
	if part.CFrame.Y - part.Size.X / 2 > reach + 0.1 then
		table.insert(odd, `a gap in the far shaft at {math.round(reach)}`)
	end
	reach = part.CFrame.Y + part.Size.X / 2
end
if reach < 4336 then
	table.insert(odd, `the far shaft ends at {math.round(reach)}, under the cloud crown`)
end
if #entrance:GetChildren() > 0 then
	table.insert(odd, "old bands or cloud discs left")
end
check("the tower's far copy has the real rings, and a shaft up into the cloud crown", odd)
if failures > 0 then
	print(`{failures} checks failed`)
	process.exit(1)
end
