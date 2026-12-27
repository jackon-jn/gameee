--!nocheck
-- Dumps a 1024x1024 grid of the overworld from WorldHeight (pure model) for tools/map/render_worldmap.py.
-- Run from the repo root: lune run tools/map/dump_heights. Output: art/renders/world_grid.txt
-- Row r is z = -HALF + (r + 0.5) * step (north up), column c is x likewise. Per cell: h liqKind surf liqLevel.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox") :: any

local sources: { [string]: string } = {}
local cache: { [string]: any } = {}
local function path(name: string): string
	return `src/shared/{name}.luau`
end
local env: any
local function shared(name: string): any
	if cache[name] == nil then
		local src = fs.readFile(path(name))
		cache[name] = luau.load(src, { debugName = name, environment = env })()
	end
	return cache[name]
end
local function fakeScript(dir: string): any
	return setmetatable({}, {
		__index = function(_, key: string)
			if key == "Parent" then
				return fakeScript(dir)
			end
			return { __module = key }
		end,
	})
end
env = {
	script = fakeScript("src/shared"),
	require = function(target: any)
		return shared(target.__module)
	end,
	Vector3 = roblox.Vector3,
	Vector2 = roblox.Vector2,
	Color3 = roblox.Color3,
	CFrame = roblox.CFrame,
	math = math,
	workspace = {
		FindFirstChild = function(): any
			return nil
		end,
	},
}
local Kit = { shared = shared }
local H = luau.load(
	fs.readFile("tools/world/MapBuilder/WorldHeight.luau"),
	{ debugName = "WorldHeight", environment = env }
)()(Kit)
local W = shared("WorldLayout")

local N = 1024
local half = W.HALF
local step = 2 * half / N
local rows = { `{N} {half}` }
for r = 0, N - 1 do
	local z = -half + (r + 0.5) * step
	local cells = table.create(N)
	for c = 0, N - 1 do
		local x = -half + (c + 0.5) * step
		local h, liq, kind, surf = H.sample(x, z)
		cells[c + 1] = string.format(
			"%.1f,%d,%d,%.1f,%s",
			h,
			kind or 0,
			surf or 0,
			if kind and kind > 0 then liq else 0,
			string.sub(H.realm(x, z), 1, 2)
		)
	end
	rows[#rows + 1] = table.concat(cells, " ")
end
fs.writeFile("art/renders/world_grid.txt", table.concat(rows, "\n"))
local roads = {}
for _, road in W.ROADS do
	local pts = {}
	for _, p in road.points do
		pts[#pts + 1] = string.format("%d,%d", p.X, p.Y)
	end
	roads[#roads + 1] = `{road.width} ` .. table.concat(pts, " ")
end
fs.writeFile("art/renders/world_roads.txt", table.concat(roads, "\n"))
-- 20 sample points for the Studio comparison
local pts = {}
local seed = 12345
for i = 1, 20 do
	seed = (seed * 1103515245 + 12345) % 2147483648
	local x = (seed % 7000) - 3500
	seed = (seed * 1103515245 + 12345) % 2147483648
	local z = (seed % 7000) - 3500
	pts[i] = string.format("{%d,%d,%.2f}", x, z, (H.sample(x, z)))
end
print("{" .. table.concat(pts, ",") .. "}")
