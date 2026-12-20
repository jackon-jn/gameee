--!strict
-- Headless spec for the open-world layout (`lune run test`): everything stands inside the play square, build pads do
-- not overlap, each kingdom landmark lies in its own (week 1 open) Frontier region and the early ring stays in the meadows.
local W = require(script.Parent.WorldLayout)
local Frontier = require(script.Parent.Frontier)

local function regionId(p: Vector2): string
	return Frontier.regionAt(p.X, p.Y).id
end

return function()
	local limit = W.PLAY_HALF - 300
	local function inside(what: string, p: Vector2, r: number)
		assert(math.abs(p.X) + r <= limit and math.abs(p.Y) + r <= limit, `{what} inside the play square`)
	end
	for id, p in W.POI :: { [string]: Vector2 } do
		inside(id, p, 0)
	end
	for i, pad in W.PADS do
		inside(`pad {pad.id}`, pad.c, pad.r)
		for j = i + 1, #W.PADS do
			local other = W.PADS[j]
			assert((pad.c - other.c).Magnitude >= pad.r + other.r, `pads {pad.id} and {other.id} overlap`)
		end
	end

	-- each kingdom landmark (its whole footprint) in its own region, open in week 1 (only the cyber east is sealed)
	local kingdomOf = {
		Castle = "solarian",
		GreatWaterfall = "solarian",
		Solarian = "solarian",
		WorldTree = "sylvana",
		Cinderhold = "draconic",
		Noctis = "noctis",
	}
	for _, f in W.LANDMARKS do
		local want = kingdomOf[f.id]
		assert(want, `landmark {f.id} has a kingdom`)
		for a = 0, 15 do
			local edge = f.c + Vector2.new(math.cos(a * math.pi / 8), math.sin(a * math.pi / 8)) * f.r
			assert(regionId(f.c) == want and regionId(edge) == want, `landmark {f.id} lies in {want}`)
		end
		assert(Frontier.isOpen(Frontier.regionAt(f.c.X, f.c.Y), 1), `{f.id} is open in week 1`)
	end

	-- the early ring and the Golem's loop stay in the open meadows
	local P = W.POI
	for _, id in
		{
			"hilltopShrine",
			"templeRuins",
			"sealCircleWest",
			"sealCircleSouth",
			"catacombs",
			"crystalMineGate",
			"trapRuinsWest",
			"trapRuinsEast",
			"villageMillbrook",
			"villageRiverbend",
			"villagePinehollow",
			"villageAshford",
		}
	do
		assert(regionId((P :: any)[id]) == "meadows", `{id} in the meadows`)
	end
	for i, p in W.GOLEM.circuit do
		assert(regionId(p) == "meadows", `Golem circuit point {i} in the meadows`)
	end
	local villages = { Millbrook = true, Riverbend = true, Pinehollow = true, Ashford = true }
	for _, boss in W.MINIBOSSES do
		local home = Frontier.regionAt(boss.home.X, boss.home.Y)
		assert(Frontier.isOpen(home, Frontier.CURRENT_WEEK), `{boss.id} home in an open region`)
		-- the whole roam stays in open land, so the Frontier pullback never fires mid-fight
		local edge = Frontier.lockedEdge(boss.home.X, boss.home.Y, Frontier.CURRENT_WEEK)
		assert(edge >= boss.roam, `{boss.id} roam crosses a sealed border ({math.floor(edge)} studs)`)
		for _, stone in W.WAYSTONES do
			local d = (stone.at - boss.home).Magnitude
			assert(d >= 600, `waystone {stone.id} {math.floor(d)} studs from {boss.id}`)
		end
		-- the boss never roams into a village, and the village edge stays out of the lair cue (Ambience LAIR_FAR 400)
		for _, z in W.ZONES do
			if villages[z.id] then
				local dx = math.max(z.min.X - boss.home.X, 0, boss.home.X - z.max.X)
				local dz = math.max(z.min.Z - boss.home.Y, 0, boss.home.Y - z.max.Z)
				local gap = math.sqrt(dx * dx + dz * dz)
				assert(gap >= math.max(boss.roam + 40, 400), `{boss.id} home {math.floor(gap)} studs from {z.id}`)
			end
		end
	end

	-- each realm zone lies inside its kingdom's region (all four corners), and zone ids are unique
	local realmOf: { [string]: string } =
		{ RealmSolarian = "solarian", RealmSylvana = "sylvana", RealmNoctis = "noctis", RealmDraconic = "draconic" }
	local seen: { [string]: boolean } = {}
	for _, z in W.ZONES do
		assert(not seen[z.id], `duplicate zone {z.id}`)
		seen[z.id] = true
		local want = realmOf[z.id]
		if want then
			for _, c in
				{
					Vector2.new(z.min.X, z.min.Z),
					Vector2.new(z.max.X, z.min.Z),
					Vector2.new(z.min.X, z.max.Z),
					Vector2.new(z.max.X, z.max.Z),
				}
			do
				assert(regionId(c) == want, `{z.id} corner in {want}`)
			end
		end
	end
	for id in realmOf do
		assert(seen[id], `realm zone {id} exists`)
	end

	-- every ravine is crossed by a road (WorldGorge puts a viaduct there)
	local function crosses(a: Vector2, b: Vector2, c: Vector2, d: Vector2): boolean
		local function side(p: Vector2, q: Vector2, r: Vector2): number
			return (q.X - p.X) * (r.Y - p.Y) - (q.Y - p.Y) * (r.X - p.X)
		end
		return side(a, b, c) * side(a, b, d) < 0 and side(c, d, a) * side(c, d, b) < 0
	end
	for _, ravine in W.RAVINES do
		local found = false
		for _, road in W.ROADS do
			for i = 1, #road.points - 1 do
				for j = 1, #ravine.points - 1 do
					found = found or crosses(road.points[i], road.points[i + 1], ravine.points[j], ravine.points[j + 1])
				end
			end
		end
		assert(found, `a road crosses ravine {ravine.id}`)
	end
end
