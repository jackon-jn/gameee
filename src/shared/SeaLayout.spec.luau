--!strict
-- Headless spec for the Southern Sea (`lune run test`): everything sits in the sea clear of the edge reef, islands and
-- stacks do not crowd each other, each island is land and reachable over open water from the Southern Shore, chests
-- and the waystone stand on land, and WorldLayout's zones and waystone match.
local S = require(script.Parent.SeaLayout)
local W = require(script.Parent.WorldLayout)

local V2 = Vector2.new

return function()
	assert(S.HALF == W.HALF and S.SEA_Y == W.SEA_Y, "SeaLayout copies WorldLayout.HALF and SEA_Y")
	local margin = S.REEF_WIDTH + 40
	local function inside(what: string, c: Vector2, r: number)
		assert(c.X - r >= S.WEST + margin and c.X + r <= S.EAST - margin, `{what} clear of the east/west reef`)
		assert(c.Y + r <= S.SOUTH - margin and c.Y - r >= W.HALF + 150, `{what} inside the sea, clear of the reef`)
	end

	local byId = {}
	for i, island in S.ISLANDS do
		inside(island.id, island.c, island.r) -- a shoal may run into the reef
		byId[island.id] = island
		local landAt = if island.kind == "atoll" then island.r - 30 else island.r * 0.4 -- an atoll is land on its ring
		assert(S.groundAt(island.c.X + landAt, island.c.Y) > W.SEA_Y, `{island.id} is land`)
		assert(S.groundAt(island.c.X, island.c.Y - island.r - 20) < W.SEA_Y, `{island.id} has water round it`)
		for j = i + 1, #S.ISLANDS do
			local other = S.ISLANDS[j]
			assert(
				(island.c - other.c).Magnitude > island.shoal + other.shoal,
				`{island.id} and {other.id} shoals overlap`
			)
		end
	end

	local stacks = table.clone(S.STACKS)
	for _, leg in S.ARCH.legs do
		table.insert(stacks, leg)
	end
	for i, stack in stacks do
		inside(`stack {i}`, stack.c, stack.r)
		assert(S.groundAt(stack.c.X, stack.c.Y) > W.SEA_Y + 50, `stack {i} stands tall`)
		for _, island in S.ISLANDS do
			if stack.on == island.id then
				assert((stack.c - island.c).Magnitude < island.r, `stack {i} stands on {island.id}`)
			else
				assert((stack.c - island.c).Magnitude > island.shoal + stack.r, `stack {i} clear of {island.id}`)
			end
		end
		for j = i + 1, #stacks do
			local gap = (stack.c - stacks[j].c).Magnitude - stack.r - stacks[j].r
			assert(gap >= 40, `stacks {i} and {j} leave a surfable gap ({math.floor(gap)} studs)`)
		end
	end
	local legA, legB = S.ARCH.legs[1], S.ARCH.legs[2]
	assert((legA.c - legB.c).Magnitude - legA.r - legB.r >= 40, "the arch is wide enough to surf through")
	assert(S.ARCH.lintelBottom >= 40 and S.ARCH.lintelTop < math.min(legA.h, legB.h), "the lintel sits on the legs")

	-- open water (at least 3 deep) on a straight run from the Southern Shore to each island's shoal
	local start = V2(-300, 4020)
	assert(S.groundAt(start.X, start.Y) < W.SEA_Y - 3, "deep water just off the Southern Shore beach")
	for _, island in S.ISLANDS do
		local to = island.c - (island.c - start).Unit * (island.r + 30)
		for t = 0, 1, 0.01 do
			local p = start:Lerp(to, t)
			local blocked = S.groundAt(p.X, p.Y) >= W.SEA_Y - 2.5
			assert(not blocked, `a surf line to {island.id} is blocked near ({math.floor(p.X)}, {math.floor(p.Y)})`)
		end
	end

	-- the atoll opens toward the beach: a straight run from its mouth into the lagoon stays surfable
	for _, island in S.ISLANDS do
		if island.kind == "atoll" then
			local gap = island.gap or 0
			local mouth = island.c + V2(math.cos(gap), math.sin(gap)) * (island.r + 30)
			for t = 0, 1, 0.02 do
				local p = mouth:Lerp(island.c, t)
				assert(
					S.groundAt(p.X, p.Y) < W.SEA_Y - 2.5,
					`{island.id} lagoon mouth blocked at {math.floor(t * 100)}%`
				)
			end
			local toBeach = (start - island.c).Unit
			assert(math.abs(toBeach:Dot(V2(math.cos(gap), math.sin(gap)))) > 0.95, `{island.id} opens toward the beach`)
		end
	end

	-- the edge reef: shallow but still water at the far edge, deep in the open sea
	assert(math.abs(S.groundAt(0, S.SOUTH - 10) - S.REEF_Y) < 2, "a reef along the south edge")
	assert(S.groundAt(-1800, 4700) < W.SEA_Y - 30, "the open sea is deep")

	-- the Inkdeep: clear of everything else, its shelves near flat, its floor above the underground, no gap at the rim
	local deep = S.INKDEEP
	inside(deep.id, deep.c, deep.r)
	for _, island in S.ISLANDS do
		assert((island.c - deep.c).Magnitude > island.shoal + deep.r, `{island.id} stands clear of the Inkdeep`)
	end
	for i, stack in stacks do
		assert((stack.c - deep.c).Magnitude > stack.r + 14 + deep.r, `stack {i} stands clear of the Inkdeep`)
	end
	local lowest = 0
	for a = 0, 2 * math.pi, 0.05 do
		local way = V2(math.cos(a), math.sin(a))
		local last = S.groundAt((deep.c + way * (deep.r + 4)).X, (deep.c + way * (deep.r + 4)).Y)
		for d = deep.r, 0, -4 do
			local p = deep.c + way * d
			local y = S.groundAt(p.X, p.Y)
			lowest = math.min(lowest, y)
			assert(math.abs(y - last) < 14, `a cliff the terrain crust cannot cover at ({p.X}, {p.Y})`)
			last = y
		end
	end
	assert(lowest < -276 and lowest > -290, `the Inkdeep's lowest ground is {lowest}`)

	local poiAt = {}
	for _, poi in S.POIS do
		assert(not poiAt[poi.id], `{poi.id} listed once`)
		poiAt[poi.id] = poi
		assert(S.inSea(poi.c.X, poi.c.Y), `{poi.id} in the sea`)
		local y = S.groundAt(poi.c.X, poi.c.Y)
		if poi.kind == "Beacon" then
			assert(y > W.SEA_Y + 50, `{poi.id} stands on a stack`)
		else
			assert(y < W.SEA_Y - 20, `{poi.id} has water over it`)
		end
	end
	local function depthOf(id: string): number
		return W.SEA_Y - S.groundAt(poiAt[id].c.X, poiAt[id].c.Y)
	end
	assert(math.abs(depthOf("Marginalia") - 104) < 8, `the wreck lies on the first shelf ({depthOf("Marginalia")})`)
	assert(math.abs(depthOf("SunkenCloister") - 184) < 8, "the cloister stands on the second shelf")
	assert(depthOf("Scriptorium") > 268, "the scriptorium stands on the floor")

	for _, chest in S.CHESTS do
		local y = S.groundAt(chest.at.X, chest.at.Y)
		if chest.island then
			assert(byId[chest.island], `{chest.id} names an island`)
			assert(y > W.SEA_Y + 1, `{chest.id} stands on land`)
		else
			assert(y < W.SEA_Y - 90, `{chest.id} lies deep`)
		end
		assert(chest.gold > 0 and chest.gold <= 200, `{chest.id} gold in range`)
	end
	assert(S.groundAt(S.WAYSTONE.at.X, S.WAYSTONE.at.Y) > W.SEA_Y + 1, "the Farshore waystone stands on land")

	local stone
	for _, w in W.WAYSTONES do
		if w.id == S.WAYSTONE.id then
			stone = w
		end
	end
	assert(stone and stone.at == S.WAYSTONE.at, "WorldLayout.WAYSTONES has the Farshore stone at SeaLayout's spot")
	for _, island in S.ISLANDS do
		local found = false
		for _, zone in W.ZONES do
			if zone.id == island.id then
				found = true
				local zc = V2((zone.min.X + zone.max.X) / 2, (zone.min.Z + zone.max.Z) / 2)
				assert((zc - island.c).Magnitude < 1, `zone {island.id} is centred on its island`)
			end
		end
		assert(found, `a discovery zone for {island.id}`)
	end
	assert(S.inSea(0, 5000) and not S.inSea(0, 4000) and not S.inSea(0, S.SOUTH + 1), "inSea bounds")
end
