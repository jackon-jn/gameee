--!strict
-- Takes out of the way (Edit mode): the old kit houses that stand in the four new villages, and the trees and ruin
-- that block the arrival hill's view. Nothing is destroyed: each model moves to ServerStorage.MapArchive.ViewClear.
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
	local hill: Vector2 = Kit.shared("HubLayout").HILL.at
	local map = workspace:FindFirstChild("Map") :: Instance
	local function flat(model: Model): Vector2
		local at = (model:GetBoundingBox()).Position
		return Vector2.new(at.X, at.Z)
	end
	local function inVillage(at: Vector2): boolean
		for _, v in villages do
			if (at - v.centre).Magnitude < 170 then
				return true
			end
		end
		return false
	end
	local function inView(at: Vector2): boolean
		local d = at - hill
		return d.X > 0 and d.X < 300 and d.Y > -20 - 60 * d.X / 295 and d.Y < 20 + 90 * d.X / 295
	end
	-- folder under Map, which models in it, and where they are in the way
	local RULES: { { any } } = {
		{ { "OpenWorld", "KitDress", "Ruins" }, "^House%u$", inVillage },
		{ { "GoldenVale", "Village" }, "^House", inVillage },
		{ { "OpenWorld", "FoliageClusters" }, "^Cluster", inView },
		{ { "OpenWorld", "MicroPois" }, "^watchtowerStump$", inView },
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
		for _, unit in folder:GetChildren() do
			if unit:IsA("Model") and unit.Name:match(rule[2]) and rule[3](flat(unit)) then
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
					home.Value = folder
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
