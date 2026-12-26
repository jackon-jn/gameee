--!strict
-- The world's islands as data, one row each: where an island lies, where its coast runs and whether players can go
-- there. Everything that asks "is this land, sea or sky" asks here, so a new island is one more row and no other rule
-- changes. The numbers come from WorldLayout and SeaLayout; nothing is copied. An island nobody may know about yet is
-- no row here (clients can read this file): it stays in ServerScriptService until it opens.
-- Docs: docs/MVP-SPEC.md "Islands".
local SeaLayout = require(script.Parent.SeaLayout)
local WorldLayout = require(script.Parent.WorldLayout)

local V2, V3 = Vector2.new, Vector3.new
local HALF, SEA_Y = WorldLayout.HALF, WorldLayout.SEA_Y

export type Island = {
	id: string,
	name: string,
	origin: Vector2, -- the middle of its coast (x, z)
	bounds: { min: Vector3, max: Vector3 }, -- everything that belongs to it, its own sea included
	coast: { half: Vector2, corner: number }?, -- the waterline: a rectangle round origin with rounded corners; nil = no shore
	region: string, -- the `layer` of its zones in WorldLayout.ZONES
	seam: string?, -- the id of the row it meets when the worlds join
	seaY: number?, -- its sea level; nil = no sea
	open: boolean, -- players can go there
	-- Filled by the system that needs them, when an island differs from the rest of the world.
	weather: { string }?,
	music: string?,
	sky: string?,
	ores: { string }?,
	fish: { string }?,
	people: { string }?,
	bosses: { string }?,
}

local Islands = {}

local WATERLINE = WorldLayout.PLAY_HALF + 100 -- WorldHeight: every side meets the water about here
local SURFACE_TOP, SURFACE_BOTTOM = 5000, -1000 -- the caves under an island belong to it

local function zoneBounds(id: string): { min: Vector3, max: Vector3 }
	for _, zone in WorldLayout.ZONES do
		if zone.id == id then
			return { min = zone.min, max = zone.max }
		end
	end
	error(`no zone {id}`)
end

local function middle(bounds: { min: Vector3, max: Vector3 }): Vector2
	return V2((bounds.min.X + bounds.max.X) / 2, (bounds.min.Z + bounds.max.Z) / 2)
end

local sky, under = zoneBounds("HalcyonIsles"), zoneBounds("Embermaw")

-- Islands.at returns the first row that holds the point, so a place inside another's bounds stands above it.
Islands.LIST = {
	{
		id = "SkyRealm",
		name = "The Halcyon Isles",
		origin = middle(sky),
		bounds = sky,
		region = "Overworld",
		open = true,
	},
	{
		id = "Underworld",
		name = "The Embermaw",
		origin = middle(under),
		bounds = under,
		region = "Underground",
		open = true,
	},
	{
		id = "MythIsland",
		name = "Aevrathos",
		origin = V2(0, 0),
		bounds = { min = V3(-HALF, SURFACE_BOTTOM, -HALF), max = V3(HALF, SURFACE_TOP, SeaLayout.SOUTH) },
		coast = { half = V2(WATERLINE, WATERLINE), corner = 0 },
		region = "Overworld",
		seam = "ConvergenceZone",
		seaY = SEA_Y,
		open = true,
	},
	{ -- the sea off the east coast, past the world's edge wall: seen (the rift, the ruins), not reached
		id = "ConvergenceZone",
		name = "The Convergence",
		origin = V2(HALF + 1024, 0),
		bounds = { min = V3(HALF, SURFACE_BOTTOM, -HALF), max = V3(HALF + 2048, SURFACE_TOP, HALF) },
		region = "Overworld",
		seam = "MythIsland",
		seaY = SEA_Y,
		open = false,
	},
} :: { Island }

-- The island a point belongs to, open or not. Without a height the point is on the surface.
function Islands.at(x: number, z: number, y: number?): string?
	local height = y or 0
	for _, island in Islands.LIST do
		local min, max = island.bounds.min, island.bounds.max
		if x >= min.X and x <= max.X and z >= min.Z and z <= max.Z and height >= min.Y and height <= max.Y then
			return island.id
		end
	end
	return nil
end

-- Studs to the nearest waterline: positive on land, negative at sea. The cays of the Southern Sea count as sea: the
-- look of the sea stays on while somebody stands on one. Cheap enough for every frame.
function Islands.shore(x: number, z: number): number
	local best = -math.huge
	for _, island in Islands.LIST do
		local coast = island.coast
		if coast then
			-- signed distance to a rounded rectangle
			local dx = math.abs(x - island.origin.X) - coast.half.X + coast.corner
			local dz = math.abs(z - island.origin.Y) - coast.half.Y + coast.corner
			local ox, oz = math.max(dx, 0), math.max(dz, 0)
			best = math.max(best, coast.corner - math.min(math.max(dx, dz), 0) - math.sqrt(ox * ox + oz * oz))
		end
	end
	return best
end

-- The rectangle (x, z) round every open island and its sea: its low corner and its high corner.
function Islands.worldBounds(): (Vector2, Vector2)
	local minX, minZ, maxX, maxZ = math.huge, math.huge, -math.huge, -math.huge
	for _, island in Islands.LIST do
		if island.open then
			local min, max = island.bounds.min, island.bounds.max
			minX, minZ = math.min(minX, min.X), math.min(minZ, min.Z)
			maxX, maxZ = math.max(maxX, max.X), math.max(maxZ, max.Z)
		end
	end
	return V2(minX, minZ), V2(maxX, maxZ)
end

-- Studs any open island reaches past the home island's rectangle, its own sea included. The world map's sheet shows
-- the home island, so this is what the map's view has to add.
function Islands.beyondHome(): number
	local low, high = Islands.worldBounds()
	local past = 0
	for _, island in Islands.LIST do
		if island.id == "MythIsland" then
			local min, max = island.bounds.min, island.bounds.max
			past = math.max(0, min.X - low.X, min.Z - low.Y, high.X - max.X, high.Y - max.Z)
		end
	end
	return past
end

return Islands
