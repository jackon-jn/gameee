--!strict
-- The rock masses behind the golden meadow: a broad mauve butte with a broken double top west of the mill, and two more
-- behind a switch, from kit rocks standing in one another; at the mill a cart, crates and hay. Three Oak_B in the same
-- west view pay for it and wait in ServerStorage.MapArchive.HorizonPillars.
--   B("HorizonPillars")            the first butte and the mill's props   (B = require(game.ServerStorage.WorldTools.MapBuilder:Clone()))
--   B("HorizonPillars", "all")     all three buttes: only after the first one's picture was approved
--   B("HorizonPillars", "revert")  removes them and puts the oaks back
-- Run it again after WorldTerrain, WorldFoliage or GoldenVale. The buttes are Persistent: they guide players from far.
local V2, V3 = Vector2.new, Vector3.new

-- on Sandstone, as the vale's own pillars (GoldenVale); the two others are its beds
local MAUVE, PALE, DARK = Color3.fromRGB(132, 150, 205), Color3.fromRGB(156, 184, 232), Color3.fromRGB(104, 118, 168)
local SITES = { -- tall: studs over the ground at its middle; the slope below it shows more, so wide follows that
	{ at = V2(-1880, 120), tall = 170, wide = 170, turn = 4.6 },
	{ at = V2(-1880, 1000), tall = 220, wide = 190, turn = 5.2 },
	{ at = V2(-1180, 1130), tall = 240, wide = 220, turn = 4.1 },
}
-- A rock of a butte: its kit piece, bottom and height as shares of the butte, width, depth and place as shares of the
-- butte's width, turn, stone. They stand in one another and the higher ones are narrower: the lower ones' tops are the
-- ledges. The last five are the talus at its foot.
local ROCKS: { { any } } = {
	{ "Boulder_C", 0, 1, 0.58, 0.66, 0.2, 0.02, 4.7, DARK }, -- the crest, with the notch beside it
	{ "Boulder_C", 0, 0.88, 0.86, 0.82, 0.12, 0.01, 3.2, MAUVE },
	{ "Boulder_C", 0, 0.8, 0.5, 0.5, 0.3, -0.08, 2, MAUVE },
	{ "Boulder_C", 0, 0.7, 0.98, 0.88, 0.1, 0, 1.75, PALE },
	{ "Boulder_C", 0, 0.5, 1.06, 0.98, 0.08, 0, 0.1, MAUVE },
	{ "Boulder_D", 0, 0.82, 0.8, 0.8, -0.24, 0.05, 1.7, MAUVE }, -- the lower top
	{ "Boulder_C", 0, 0.66, 0.6, 0.62, -0.34, 0.04, 2.9, PALE },
	{ "Boulder_C", 0, 0.52, 0.92, 0.9, -0.24, 0.05, 0.6, DARK },
	{ "Boulder_C", 0, 0.62, 0.62, 0.52, 0.24, 0.2, 3.4, MAUVE }, -- the shoulder toward Pilgrim's Rest
	{ "Boulder_C", 0, 0.46, 0.8, 0.62, 0.28, 0.27, 5.6, PALE },
	{ "Boulder_C", 0, 0.3, 0.9, 0.62, 0.2, 0.32, 2.4, MAUVE },
	{ "Boulder_C", -0.12, 0.4, 1.45, 1.2, 0, 0.05, 0.4, DARK },
	{ "Boulder_C", 0, 0.2, 0.36, 0.32, 0.5, -0.28, 0.7, MAUVE },
	{ "Boulder_C", 0, 0.14, 0.3, 0.3, 0.62, 0, 2.2, PALE },
	{ "Boulder_C", 0, 0.12, 0.24, 0.2, 0.14, -0.55, 4, MAUVE },
	{ "Boulder_C", 0, 0.18, 0.4, 0.34, -0.58, 0.18, 5, MAUVE },
	{ "Boulder_C", 0, 0.12, 0.28, 0.22, 0.2, 0.6, 1.2, PALE },
}
local MILL = V2(-1050, 8)
-- What stands on the mill's west side: kit piece, place from the mill, turn, longest side
local PROPS: { { any } } = {
	{ "Cart_A", V2(-27, 16), 0.9, 15 },
	{ "Crates_A", V2(-18, 21), 0.4, 9 },
	{ "HayBale_A", V2(-31, 3), 0.3, 6 },
	{ "HayBale_A", V2(-28, -4), 1.9, 5 },
}
local PAYERS = 3

return function(Kit: any, mode: string?): string
	assert(mode == nil or mode == "all" or mode == "revert", "HorizonPillars: no mode | all | revert")
	local Site = (require :: any)(script.Parent.SiteTools)(Kit)
	local shared = game:GetService("ReplicatedStorage").Shared
	local LandmarkLayout = (require :: any)(shared.LandmarkLayout)
	local WorldLayout = (require :: any)(shared.WorldLayout)
	local folder = Site.folder("OpenWorld", "HorizonPillars")
	local archive = Site.archive("HorizonPillars")
	local back = archive.restore()
	if mode == "revert" then
		folder:Destroy()
		return `removed; {back} oaks back`
	end

	local function sizeOf(name: string): Vector3
		local _, size = Site.kit(name):GetBoundingBox()
		return size
	end
	local function rock(stone: Color3): (BasePart) -> ()
		return function(p)
			p.Material, p.MaterialVariant = Enum.Material.Sandstone, ""
			p.Color = if p.Name == "Moss" then PALE else stone -- the kit's moss caps are its worn tops here
			p.CanTouch = false
		end
	end

	-- No rock of a butte may bury a ravine's rim, the head or foot of a fall, or a road.
	local function clear(i: number, what: string, points: { Vector2 }, width: number)
		local site = SITES[i]
		for _, r in ROCKS do
			local at = CFrame.Angles(0, site.turn, 0) * V3(site.wide * r[6], 0, site.wide * r[7])
			local away = LandmarkLayout.distance(points, site.at.X + at.X, site.at.Y + at.Z) - width / 2
			assert(away > site.wide * math.max(r[4], r[5]) / 2, `HorizonPillars: butte {i} would stand in {what}`)
		end
	end

	local report = {}
	for i, site in SITES do
		if i > 1 and mode ~= "all" then
			break
		end
		local x, z = site.at.X, site.at.Y
		-- The sites are ridges: every rock starts under the lowest ground round the butte and is measured from the middle's.
		local wide = site.wide
		local ground = Site.ground(x, z)
		for _, ravine in WorldLayout.RAVINES do
			clear(i, ravine.id, ravine.points, ravine.width)
		end
		for _, fall in WorldLayout.FALLS do
			clear(i, fall.id, { fall.top, fall.bottom }, fall.width)
		end
		for k, road in WorldLayout.ROADS do
			clear(i, `road {k}`, road.points, road.width)
		end
		local foot = Site.footing(x, z, wide * 0.6) - 4
		local high = ground + site.tall - foot
		local butte = Site.model(folder, `Butte{i}`, true)
		local mesh = Site.mesh("Env_Butte")
		if mesh then -- one rock mass, as wide and deep as the ROCKS together
			local cf = CFrame.new(x, foot, z) * CFrame.Angles(0, site.turn, 0)
			local s = V3(wide * 1.45 / mesh.X, high / mesh.Y, wide * 1.2 / mesh.Z)
			Site.place(butte, "Env_Butte", cf, s, rock(MAUVE))
		end
		for _, r in if mesh then {} else ROCKS do
			local size = sizeOf(r[1])
			local turn = CFrame.Angles(0, site.turn, 0)
			local at = turn * V3(wide * r[6], 0, wide * r[7])
			-- a loose rock stands on its own ground, not on the butte's lowest
			local loose = r[3] < 0.3
			local base = if loose
				then Site.footing(x + at.X, z + at.Z, wide * r[4] / 2) - 3
				else foot + site.tall * r[2]
			local up = if loose then site.tall * r[3] else ground + site.tall * (r[2] + r[3]) - base
			local cf = CFrame.new(x + at.X, base, z + at.Z) * turn * CFrame.Angles(0, r[8], 0)
			local s = V3(wide * r[4] / size.X, up / size.Y, wide * r[5] / size.Z)
			Site.place(butte, r[1], cf, s, rock(r[9]))
		end
		local slim, why = pcall(function() -- a cheap stand-in from far, once Roblox has made it
			(butte :: any).LevelOfDetail = Enum.ModelLevelOfDetail.SLIM
		end)
		if not slim then
			warn(`HorizonPillars: no SLIM: {why}`)
		end
		table.insert(
			report,
			`butte {i}: {site.tall} over its ground, {math.floor(high)} from its foot, {math.floor(wide)} wide`
		)
	end

	local props = Site.model(folder, "MillProps")
	for _, p in PROPS do
		local at = MILL + p[2]
		local size = sizeOf(p[1])
		local s = p[4] / math.max(size.X, size.Z)
		local cf = CFrame.new(at.X, Site.footing(at.X, at.Y, p[4] / 3) - 0.1, at.Y) * CFrame.Angles(0, p[3], 0)
		Site.place(props, p[1], cf, V3(s, s, s))
	end

	-- the oaks that pay: the nearest to the line of sight from the mill to the first butte
	local ahead = SITES[1].at - MILL
	local oaks = {}
	local foliage = folder.Parent:FindFirstChild("FoliageClusters")
	for _, tree in if foliage then foliage:GetDescendants() else {} do
		if tree.Name == "Oak_B" and tree:IsA("Model") then
			local pivot = tree:GetPivot().Position
			local from = V2(pivot.X, pivot.Z) - MILL
			local t = math.clamp(from:Dot(ahead) / ahead:Dot(ahead), 0, 1)
			table.insert(oaks, { tree = tree, away = (from - ahead * t).Magnitude, at = pivot })
		end
	end
	table.sort(oaks, function(a, b)
		return a.away < b.away
	end)
	for i = 1, math.min(PAYERS, #oaks) do
		archive.put(oaks[i].tree)
		table.insert(report, `oak away at ({math.floor(oaks[i].at.X)}, {math.floor(oaks[i].at.Z)})`)
	end
	if #oaks < PAYERS then
		table.insert(report, `ONLY {#oaks} OAKS`)
	end
	return table.concat(report, "; ")
end
