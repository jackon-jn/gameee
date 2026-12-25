--!strict
-- Headless spec for the capital's pilot district (`lune run test`): lanes stay wide enough, doors stay reachable,
-- nothing stands in an existing hub building, and no spot shows the whole street or the whole plaza.
local CapitalLayout = require(script.Parent.CapitalLayout)
local CivilianConfig = require(script.Parent.CivilianConfig)
local HubLayout = require(script.Parent.HubLayout)

type Block = CapitalLayout.Block
type Rect = { id: string, x0: number, z0: number, x1: number, z1: number }

local V2 = Vector2.new
local STREET_SEEN = 0.5 -- the most of the street one look from a lane may show
local PLAZA_SEEN = 0.7
local VIEW = math.rad(113) -- how wide the camera sees on a phone held sideways (19.5:9, 70 degrees high)
local SLOT = 6 -- a gap narrower than this catches a running character: close it or widen it

local function rect(id: string, c: Vector2, size: Vector2): Rect
	return { id = id, x0 = c.X - size.X / 2, z0 = c.Y - size.Y / 2, x1 = c.X + size.X / 2, z1 = c.Y + size.Y / 2 }
end

local function overlap(a: Rect, b: Rect): boolean
	return a.x0 < b.x1 and b.x0 < a.x1 and a.z0 < b.z1 and b.z0 < a.z1
end

-- How far apart two footprints stand; 0 when they touch.
local function gap(a: Rect, b: Rect): number
	local dx = math.max(a.x0 - b.x1, b.x0 - a.x1, 0)
	return V2(dx, math.max(a.z0 - b.z1, b.z0 - a.z1, 0)).Magnitude
end

local function samples(points: { Vector2 }, step: number): { Vector2 }
	local out = { points[1] }
	for i = 1, #points - 1 do
		local n = math.ceil((points[i + 1] - points[i]).Magnitude / step)
		for k = 1, n do
			table.insert(out, points[i]:Lerp(points[i + 1], k / n))
		end
	end
	return out
end

-- The most of `area` one look from `eye` shows, whichever way the camera turns.
local function share(eye: Vector2, area: { Vector2 }): number
	local angles: { number } = {}
	for _, p in area do
		if CapitalLayout.sees(eye, p) then
			table.insert(angles, math.atan2(p.Y - eye.Y, p.X - eye.X))
		end
	end
	table.sort(angles)
	local seen = #angles
	for i = 1, seen do
		angles[seen + i] = angles[i] + 2 * math.pi
	end
	local most, last = 0, 0
	for first = 1, seen do
		while last < 2 * seen and angles[last + 1] - angles[first] <= VIEW do
			last += 1
		end
		most = math.max(most, last - first + 1)
	end
	return most / #area
end

return function()
	local blocks = CapitalLayout.BLOCKS
	local rects: { Rect } = {}
	local ids: { [string]: boolean } = {}
	for _, b in blocks do
		assert(not ids[b.id], `{b.id} is listed twice`)
		ids[b.id] = true
		assert((b.kind == "House") == (b.door ~= nil), `{b.id}: houses and only houses have a door`)
		assert((b.kind == "Stock") == (b.asset ~= nil), `{b.id}: stock and only stock names its model`)
		table.insert(rects, rect(b.id, b.c, b.size))
	end

	-- what already stands there
	local old: { Rect } = {}
	for name, b in HubLayout.BUILDINGS :: { [string]: any } do
		table.insert(old, rect(name, b.c, b.size))
	end
	local yard = HubLayout.FORGE_YARD
	table.insert(old, { id = "ForgeYard", x0 = yard.x0, z0 = yard.z0, x1 = yard.x1, z1 = yard.z1 })
	for _, at in HubLayout.HALL_OF_FAME do
		table.insert(old, rect("HallOfFame", at, V2(12, 12)))
	end
	table.insert(old, rect("Bulletin", HubLayout.BULLETIN.at, V2(12, 8)))
	table.insert(old, rect("HitchingPost", HubLayout.HITCHING_POST, V2(14, 8)))
	table.insert(old, rect("Kiosk", HubLayout.KIOSK.at, V2(12, 12)))
	local function clear(a: Rect, b: Rect)
		assert(not overlap(a, b), `{a.id} stands in {b.id}`)
		local d = gap(a, b)
		-- the forge yard is a floor with a low fence, not a wall
		assert(d == 0 or d >= SLOT or b.id == "ForgeYard", `{d} studs between {a.id} and {b.id}`)
	end
	for i, a in rects do
		for j = i + 1, #rects do
			clear(a, rects[j])
		end
		for _, o in old do
			clear(a, o)
		end
		local ground = HubLayout.groundY(blocks[i].c.X, blocks[i].c.Y)
		for _, corner in { V2(a.x0, a.z0), V2(a.x1, a.z0), V2(a.x0, a.z1), V2(a.x1, a.z1) } do
			-- a pier stands on its own foundation, a house needs level ground
			local slack = if blocks[i].kind == "Pier" or blocks[i].kind == "Mill" then 3 else 1
			assert(math.abs(HubLayout.groundY(corner.X, corner.Y) - ground) < slack, `{a.id} hangs over a slope`)
		end
	end

	-- spans: nothing tall reaches into what hangs overhead
	for _, span in CapitalLayout.SPANS do
		local over = rect(span.id, span.c, span.size)
		for i, a in rects do
			assert(blocks[i].height <= span.bottom or not overlap(over, a), `{span.id} hangs in {a.id}`)
		end
		for _, o in old do
			assert(not overlap(over, o), `{span.id} hangs in {o.id}`)
		end
	end

	-- lanes: LANE_CLEAR free all along, past the map kiosk too
	local onLanes = table.clone(blocks)
	local kiosk: CapitalLayout.Block =
		{ id = "WorldMapKiosk", kind = "Pier", c = HubLayout.KIOSK.at, size = V2(12, 12), height = 12 }
	table.insert(onLanes, kiosk)
	for name, lane in CapitalLayout.LANES do
		for i = 1, #lane - 1 do
			for _, b in onLanes do
				assert(
					not CapitalLayout.crosses(lane[i], lane[i + 1], b, CapitalLayout.LANE_CLEAR / 2),
					`lane {name} is too narrow at {b.id}`
				)
			end
		end
	end

	-- townsfolk walk straight from node to node, up to 2 studs beside the line (server Civilians LANE), 1 more for the body
	for _, link in CivilianConfig.LINKS do
		local a, b = CivilianConfig.NODES[link[1]], CivilianConfig.NODES[link[2]]
		for _, block in onLanes do
			assert(
				not CapitalLayout.crosses(V2(a.X, a.Z), V2(b.X, b.Z), block, 3),
				`townsfolk walk through {block.id} between {link[1]} and {link[2]}`
			)
		end
	end

	-- doors: a DOOR_WIDTH path of 8 studs in front of each one, clear of every other block
	local front: { Block } = table.clone(blocks)
	for name, b in HubLayout.BUILDINGS :: { [string]: any } do
		table.insert(front, { id = name, kind = "House", c = b.c, size = b.size, height = b.height, door = b.door })
	end
	for _, b in front do
		if b.door then
			local out = if b.door == "S" then 1 else -1
			-- the old shops have their door in the middle, the new houses beside the shop window
			local x = if HubLayout.BUILDINGS[b.id] then b.c.X else CapitalLayout.doorX(b)
			local sill = V2(x, b.c.Y + out * b.size.Y / 2)
			for _, other in blocks do
				if other.id ~= b.id then
					assert(
						not CapitalLayout.crosses(sill, sill + V2(0, out * 8), other, CapitalLayout.DOOR_WIDTH / 2),
						`{other.id} blocks the door of {b.id}`
					)
				end
			end
		end
	end

	-- spawn pads: inside the passage, side by side, facing an open way to the tower
	local spawn = CapitalLayout.SPAWN
	local half = spawn.padSize / 2
	for i, p in spawn.pads do
		local inside = p.X - half >= spawn.passage.x0 and p.X + half <= spawn.passage.x1
		assert(
			inside and p.Y - half >= spawn.passage.z0 and p.Y + half <= spawn.passage.z1,
			`pad {i} is not in the passage`
		)
		for j = i + 1, #spawn.pads do
			local d = spawn.pads[j] - p
			assert(math.max(math.abs(d.X), math.abs(d.Y)) >= spawn.padSize, `pads {i} and {j} overlap`)
		end
		for _, b in blocks do
			assert(not CapitalLayout.crosses(p, V2(p.X, -170), b), `{b.id} stands between pad {i} and the tower`)
		end
	end

	-- the guiding light leads out through the gate arch and never through a building
	local toStreet = CapitalLayout.LANES.toStreet
	for i, p in spawn.pads do
		local to = CapitalLayout.ahead(toStreet, p, 44)
		local x = p.X + (to.X - p.X) * (p.Y - spawn.passage.z0) / (p.Y - to.Y)
		assert(x > spawn.passage.x0 and x < spawn.passage.x1, `the light from pad {i} runs into the gatehouse`)
	end
	for _, lane in { toStreet, CapitalLayout.LANES.street } do
		for _, p in samples(lane, 10) do
			local to = CapitalLayout.ahead(lane, p, 44)
			for _, b in blocks do
				assert(not CapitalLayout.crosses(p, to, b), `the light from {p} runs into {b.id}`)
			end
		end
	end
	assert(CapitalLayout.ahead(toStreet, V2(-147, -4), 44) == V2(-147, -4), "a lane's end is as far as it leads")

	-- sightlines
	local function free(p: Vector2): boolean
		for _, b in blocks do
			if CapitalLayout.crosses(p, p + V2(0.01, 0.01), b) then
				return false
			end
		end
		return true
	end
	local street: { Vector2 } = {}
	local s = CapitalLayout.STREET
	for x = s.x0, s.x1, 6 do
		for z = s.z0, s.z1, 6 do
			if free(V2(x, z)) then
				table.insert(street, V2(x, z))
			end
		end
	end
	local plaza: { Vector2 } = {}
	for x = -132, 132, 12 do
		for z = -132, 132, 12 do
			local p = V2(x, z)
			if p.Magnitude < 135 and p.Magnitude > HubLayout.GAZEBO.stepRadii[1] and free(p) then
				table.insert(plaza, p)
			end
		end
	end
	for name, lane in CapitalLayout.LANES do
		for _, eye in samples(lane, 10) do
			local street_, plaza_ = share(eye, street), share(eye, plaza)
			assert(street_ <= STREET_SEEN, `{math.round(street_ * 100)}% of the street shows from {eye} on {name}`)
			assert(plaza_ <= PLAZA_SEEN, `{math.round(plaza_ * 100)}% of the plaza shows from {eye} on {name}`)
		end
	end
end
