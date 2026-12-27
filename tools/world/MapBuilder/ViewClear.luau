--!strict
-- Takes out of the way (Edit mode): the old kit houses that stand in the four new villages, the trees and ruin that
-- block the arrival hill's view or are a second tree style in it, what stands on the
-- surf run, what the dug lake left standing in its water, and the three kit arches in the West Trap Ruins, which have an
-- arch of their own (SurfaceArt).
-- Nothing is destroyed: each model moves to ServerStorage.MapArchive.ViewClear.
--   MapBuilder("ViewClear", "dry")   only lists what would move, with its Owner
--   MapBuilder("ViewClear")          moves it
--   MapBuilder("ViewClear", "revert")
return function(Kit: any, mode: string?): string
	assert(mode == nil or mode == "dry" or mode == "revert", `ViewClear: unknown mode {mode}`)
	local archive = Kit.folder(Kit.folder(game:GetService("ServerStorage"), "MapArchive"), "ViewClear")
	if mode == "revert" then
		local n = 0
		for _, unit in archive:GetChildren() do
			local home = unit:FindFirstChild("ArchivedFrom") :: ObjectValue?
			if home and home.Value then
				unit.Parent = home.Value
				home:Destroy()
				n += 1
			end
		end
		return `{n} put back`
	end

	local villages = Kit.shared("Villages")
	local layout = Kit.shared("HubLayout")
	local hill: Vector2 = layout.HILL.at
	local map = workspace:FindFirstChild("Map") :: Instance
	local function flat(model: Model): Vector2
		local at = (model:GetBoundingBox()).Position
		return Vector2.new(at.X, at.Z)
	end
	local function inVillage(model: Model): boolean
		local at = flat(model)
		for _, v in villages do
			if (at - v.centre).Magnitude < 170 then
				return true
			end
		end
		return false
	end
	local function inView(model: Model): boolean
		local d = flat(model) - hill
		return d.X > 0 and d.X < 300 and d.Y > -20 - 60 * d.X / 295 and d.Y < 20 + 90 * d.X / 295
	end
	-- The arrival view holds one tree style, the round clumped oaks. Every other tree from the hill to the wall goes.
	local function otherTree(model: Model): boolean
		local d = flat(model) - hill
		local ahead = d.X > -20 and d.X < 430 and math.abs(d.Y) < 90 + 0.55 * math.max(d.X, 0)
		return ahead and model:GetAttribute("TR") ~= nil and not model.Name:match("^Oak_")
	end
	local function onSurf(model: Model): boolean
		for _, part in model:GetDescendants() do
			if part:IsA("BasePart") then
				local p = Vector2.new(part.Position.X, part.Position.Z)
				local reach = 13 + math.max(part.Size.X, part.Size.Z) / 2
				for i = 2, #layout.SURF do
					local a, ab = layout.SURF[i - 1], layout.SURF[i] - layout.SURF[i - 1]
					local t = math.clamp((p - a):Dot(ab) / ab:Dot(ab), 0, 1)
					if (p - a - ab * t).Magnitude < reach then
						return true
					end
				end
			end
		end
		return false
	end
	local function inLake(model: Model): boolean
		local at = flat(model)
		for _, pool in layout.LAKE.pools do
			if (at - pool.at).Magnitude < pool.r then
				return true
			end
		end
		return false
	end
	local function inTrapRuins(model: Model): boolean
		return (flat(model) - Vector2.new(-790, -340)).Magnitude < 110
	end
	-- folder under Map, which models in it, and where they are in the way
	local RULES: { { any } } = {
		{ { "OpenWorld", "KitDress", "Ruins" }, "^House%u$", inVillage },
		{ { "GoldenVale", "Village" }, "^House", inVillage },
		{ { "OpenWorld", "KitDress", "Ruins" }, "^BiomeRuinArch$", inTrapRuins },
		{ { "OpenWorld", "FoliageClusters" }, "^Cluster", inView },
		{ { "OpenWorld", "MicroPois" }, "^watchtowerStump$", inView },
		{ { "OpenWorld", "MicroPois" }, "", onSurf },
		{ { "OpenWorld", "RoadsideProps" }, "", onSurf, true },
		-- true: the models sit one folder further down (a grove's trees, a cluster's pieces)
		{ { "GoldenVale", "Groves" }, "", onSurf, true },
		{ { "OpenWorld", "FoliageClusters" }, "", otherTree, true },
		{ { "OpenWorld", "FoliageClusters" }, "", onSurf, true },
		{ { "OpenWorld", "MicroPois" }, "", inLake },
		{ { "OpenWorld", "KitDress", "Roads" }, "", inLake },
		{ { "OpenWorld", "RoadsideProps" }, "", inLake, true },
		{ { "OpenWorld", "FoliageClusters" }, "", inLake, true },
		{ { "GoldenVale", "Village" }, "", inLake },
	}

	local counts: { [string]: number } = {}
	for _, rule in RULES do
		local folder: Instance? = map
		for _, name in rule[1] do
			folder = folder and folder:FindFirstChild(name)
		end
		if not folder then
			continue
		end
		local units = folder:GetChildren()
		if rule[4] then
			local inner = {}
			for _, group in units do
				table.move(group:GetChildren(), 1, #group:GetChildren(), #inner + 1, inner)
			end
			units = inner
		end
		for _, unit in units do
			if unit:IsA("Model") and unit.Name:match(rule[2]) and rule[3](unit) then
				local holder: Instance? = unit
				while holder and holder:GetAttribute("Owner") == nil do
					holder = holder.Parent
				end
				local owner = tostring(holder and holder:GetAttribute("Owner"))
				local key = `{unit.Name} ({owner})`
				if owner ~= "jackon-jn" then
					key ..= " LEFT, not ours"
				elseif mode ~= "dry" then
					local home = Instance.new("ObjectValue")
					home.Name = "ArchivedFrom"
					home.Value = unit.Parent
					home.Parent = unit
					unit.Parent = archive
				end
				counts[key] = (counts[key] or 0) + 1
			end
		end
	end
	local out = {}
	for key, n in counts do
		table.insert(out, `{n} x {key}`)
	end
	table.sort(out)
	return `{if mode == "dry" then "would move" else "moved"}: {table.concat(out, ", ")}`
end
