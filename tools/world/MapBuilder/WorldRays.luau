--!strict
-- Light-shaft and mist anchors for the client Rays system: Workspace.Map.OpenWorld.Atmos holds about 40 `GodRay` parts
-- (tall slanted shafts leaning along the sun, round forest clearings and landmarks) and about 24 `ValleyMist` volumes
-- (along ravines, the tarn, the hub stream and pond). Only inside regions open in Frontier.CURRENT_WEEK, on the ground
-- from WorldHeight, from a fixed seed. Sites in closed regions (the castle, the World Tree) are skipped until their region
-- opens. Run after WorldTerrain: require(...MapBuilder:Clone())("WorldRays"). Safe to re-run (replaces Atmos).
local RAYS, MIST = 40, 24
local SUN = Vector3.new(0.45, 0.8, 0.25).Unit -- the shaft's top end points toward the morning sun
local V2 = Vector2.new

-- centre, ring radius range, share of the shafts
local RAY_SITES = {
	{ id = "DawnMeadow", c = V2(0, 0), r0 = 600, r1 = 950, weight = 14 },
	{ id = "Castle", c = V2(2150, -2150), r0 = 80, r1 = 260, weight = 5 },
	{ id = "WorldTree", c = V2(2300, 2000), r0 = 120, r1 = 420, weight = 5 },
	{ id = "Temple", c = V2(867, -333), r0 = 30, r1 = 160, weight = 5 },
	{ id = "Well", c = V2(-450, 1900), r0 = 15, r1 = 100, weight = 5 },
	{ id = "Shrine", c = V2(760, -760), r0 = 20, r1 = 120, weight = 4 },
	{ id = "Riverbend", c = V2(867, 1133), r0 = 40, r1 = 200, weight = 4 },
	{ id = "Pinehollow", c = V2(-600, -2000), r0 = 40, r1 = 200, weight = 3 },
}

-- n points spread evenly along a polyline (by arc length), each with the direction of travel
local function along(points: { Vector2 }, n: number): { { p: Vector2, dir: Vector2 } }
	local lengths, total = {}, 0
	for i = 1, #points - 1 do
		lengths[i] = (points[i + 1] - points[i]).Magnitude
		total += lengths[i]
	end
	local out = {}
	for k = 1, n do
		local s, i = (k - 0.5) / n * total, 1
		while i < #lengths and s > lengths[i] do
			s -= lengths[i]
			i += 1
		end
		local a, b = points[i], points[i + 1]
		out[k] = { p = a:Lerp(b, s / lengths[i]), dir = (b - a).Unit }
	end
	return out
end

local function ring(c: Vector2, r: number): { Vector2 }
	local points = {}
	for i = 0, 8 do
		local a = i / 8 * math.pi * 2
		points[i + 1] = c + V2(math.cos(a), math.sin(a)) * r
	end
	return points
end

return function(Kit: any): string
	local H = require(script.Parent.WorldHeight)(Kit)
	local W = Kit.shared("WorldLayout")
	local Frontier = Kit.shared("Frontier")
	local HubLayout = Kit.shared("HubLayout")
	local area = Kit.area("OpenWorld", "jackon-jn")
	local old = area:FindFirstChild("Atmos")
	if old then
		old:Destroy()
	end
	local folder = Kit.folder(area, "Atmos")
	local rng = Random.new(20261217)

	local function open(p: Vector2): boolean
		return Frontier.isOpen(Frontier.regionAt(p.X, p.Y), Frontier.CURRENT_WEEK)
	end

	local function anchor(name: string, tag: string, size: Vector3, cf: CFrame): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Anchored = true
		p.Transparency = 1
		p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = false, false, false, false
		p.Size = size
		p.CFrame = cf
		Kit.tag(p, tag)
		p.Parent = folder
		return p
	end

	-- God-rays: shares of RAYS by site weight, open sites only; a point on water or in a closed region is re-rolled.
	local sites, totalWeight = {}, 0
	for _, site in RAY_SITES do
		if open(site.c) then
			table.insert(sites, site)
			totalWeight += site.weight
		end
	end
	local rays = 0
	for _, site in sites do
		for i = 1, math.round(RAYS * site.weight / totalWeight) do
			for _ = 1, 30 do
				local a, r = rng:NextNumber(0, math.pi * 2), rng:NextNumber(site.r0, site.r1)
				local p = site.c + V2(math.cos(a), math.sin(a)) * r
				local ground, liquid = H.sample(p.X, p.Y)
				if open(p) and liquid < -1e8 then
					local length, width = rng:NextNumber(60, 120), rng:NextNumber(10, 22)
					local foot = Vector3.new(p.X, ground - 2, p.Y)
					local cf = CFrame.lookAt(foot + SUN * length / 2, foot + SUN * length)
						* CFrame.Angles(-math.pi / 2, 0, 0)
					anchor(`{site.id}Ray{i}`, "GodRay", Vector3.new(width, length, 1), cf)
					rays += 1
					break
				end
			end
		end
	end

	-- Valley mist: the open lines (ravines, the tarn shore, hub stream and pond) share MIST volumes evenly.
	local lines: { { id: string, points: { Vector2 }, width: number } } = {}
	for _, rv in W.RAVINES do
		table.insert(lines, { id = rv.id, points = rv.points, width = rv.width * 0.8 })
	end
	for _, lake in W.LAKES do
		table.insert(lines, { id = lake.id, points = ring(lake.c, lake.r * 0.9), width = 70 })
	end
	table.insert(lines, { id = "HubStream", points = HubLayout.STREAM.points, width = 40 })
	table.insert(lines, { id = "HubPond", points = ring(HubLayout.POND.c, HubLayout.POND.r * 0.8), width = 50 })
	local openLines = {}
	for _, line in lines do
		if open(line.points[1]) and open(line.points[#line.points]) then
			table.insert(openLines, line)
		end
	end
	local mists = 0
	for li, line in openLines do
		local count = MIST // #openLines + (if li <= MIST % #openLines then 1 else 0)
		for i, spot in along(line.points, count) do
			local ground, liquid = H.sample(spot.p.X, spot.p.Y)
			local y = math.max(ground, liquid) + 7
			local pos = Vector3.new(spot.p.X, y, spot.p.Y)
			anchor(
				`{line.id}Mist{i}`,
				"ValleyMist",
				Vector3.new(line.width, 14, 90),
				CFrame.lookAt(pos, pos + Vector3.new(spot.dir.X, 0, spot.dir.Y))
			)
			mists += 1
		end
	end
	return `{rays} GodRay + {mists} ValleyMist anchors in {#sites} ray sites and {#openLines} mist lines`
end
