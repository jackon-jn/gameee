--!nocheck
-- Builds the capital's west wall and upper town without Studio and checks what the plan asks of the outline that the
-- arrival hill sees: a wall line that breaks, no two neighbouring towers alike, 10 to 14 unequal roof masses and two
-- bridges, all off the avenues, the lawn, the Waystone and the line of sight from the hill to the clock tower. The
-- real builders run on Lune's instances over HubLayout's ground; doors and houses that stand already need the map.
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
local BUDGET = { parts = 330, triangles = 4000 }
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
if failures > 0 then
	print(`{failures} checks failed`)
	process.exit(1)
end
