--!strict
-- Triangle cuts for the arrival view (Edit mode, saved with the place): the folders full of small dressing get the
-- FarCull tag, so the lower quality tiers hide their small models far away (client Quality/FarCull), and tiny parts in
-- them stop casting shadows. Only folders whose Owner is jackon-jn. What it changed is marked, so it can be undone.
--   MapBuilder("TriCut")   MapBuilder("TriCut", "revert")
-- "far" also archives one big tree in three far out in front of the hill; run it only if the triangle count needs it.
local CollectionService = game:GetService("CollectionService")

local FOLDERS = {
	SpawnHub = {
		"Terraces",
		"CapitalStreet",
		"SpawnGrove",
		"Streets",
		"BookTowerEntrance",
		"WestDistrict",
		"EastDistrict",
	},
	OpenWorld = { "MicroPois", "KitDress", "WildSites", "RoadsideProps" },
	GoldenVale = { "Village" },
}
local TINY = 3 -- studs: a part no larger than this casts no shadow worth its draw
local TAGGED, UNSHADOWED = "TriCutTag", "TriCutShadow"
-- The meadow the arrival shot looks across (x, z): two of three small ground plants move to the archive, but not
-- round the hill where the player stands. The trees that cover the foot of the gate road go with them.
local DRESSING = { GoldenTallGrass = true, FernBush = true, WildflowerPatch = true }
local MEADOW_MIN, MEADOW_MAX = Vector2.new(-1500, -700), Vector2.new(500, 700)
local GATE_MIN, GATE_MAX = Vector2.new(-940, -100), Vector2.new(-880, -60)
local NEAR = 100 -- studs round the hill spot that keep every plant
local FAR_TREES = 700 -- studs east of the hill spot where "far" starts thinning big trees

local function within(at: Vector2, low: Vector2, high: Vector2): boolean
	return at.X > low.X and at.X < high.X and at.Y > low.Y and at.Y < high.Y
end

-- Moves the plants out (or back); nothing is destroyed. Picked by position, so a second run moves nothing more.
local function thin(Kit: any, map: Instance, mode: string?): number
	local archive = Kit.folder(Kit.folder(game:GetService("ServerStorage"), "MapArchive"), "TriCut")
	local moved = 0
	if mode == "revert" then
		for _, model in archive:GetChildren() do
			local home = model:FindFirstChild("ArchivedFrom") :: ObjectValue?
			if home and home.Value then
				model.Parent = home.Value
				home:Destroy()
				moved += 1
			end
		end
		return moved
	end
	local area = map:FindFirstChild("OpenWorld")
	local clusters = area and area:FindFirstChild("FoliageClusters")
	if not area or not clusters or (clusters:GetAttribute("Owner") or area:GetAttribute("Owner")) ~= "jackon-jn" then
		return 0
	end
	local hill: Vector2 = Kit.shared("HubLayout").HILL.at
	for _, cell in clusters:GetChildren() do
		for _, model in cell:GetChildren() do
			if not model:IsA("Model") then
				continue
			end
			local pivot = model:GetPivot().Position
			local at = Vector2.new(pivot.X, pivot.Z)
			local plant = DRESSING[model.Name]
				and within(at, MEADOW_MIN, MEADOW_MAX)
				and (at - hill).Magnitude > NEAR
				and math.floor(at.X + at.Y) % 3 ~= 0
			local ahead = at.X - hill.X
			local tree = mode == "far"
				and ahead > FAR_TREES
				and math.abs(at.Y - hill.Y) < ahead * 1.7 -- the arrival camera's width
				and math.floor(at.X + at.Y) % 3 == 0
				and math.max(model:GetExtentsSize().X, model:GetExtentsSize().Y, model:GetExtentsSize().Z) > 20
			if plant or tree or (model:GetAttribute("TR") and within(at, GATE_MIN, GATE_MAX)) then
				local home = Instance.new("ObjectValue")
				home.Name = "ArchivedFrom"
				home.Value = cell
				home.Parent = model
				model.Parent = archive
				moved += 1
			end
		end
	end
	return moved
end

return function(Kit: any, mode: string?): string
	assert(mode == nil or mode == "revert" or mode == "far", `TriCut: unknown mode {mode}`)
	local map = workspace:FindFirstChild("Map") :: Instance
	local folders, parts = 0, 0
	for areaName, names in FOLDERS do
		local area = map:FindFirstChild(areaName)
		for _, name in names do
			local folder = area and area:FindFirstChild(name)
			if not area or not folder then
				continue
			end
			if (folder:GetAttribute("Owner") or area:GetAttribute("Owner")) ~= "jackon-jn" then
				continue
			end
			if mode == "revert" then
				if folder:GetAttribute(TAGGED) then
					CollectionService:RemoveTag(folder, "FarCull")
					folder:SetAttribute(TAGGED, nil)
					folders += 1
				end
			elseif not CollectionService:HasTag(folder, "FarCull") then
				CollectionService:AddTag(folder, "FarCull")
				folder:SetAttribute(TAGGED, true)
				folders += 1
			end
			for _, d in folder:GetDescendants() do
				if not d:IsA("BasePart") then
					continue
				end
				if mode == "revert" then
					if d:GetAttribute(UNSHADOWED) then
						d.CastShadow = true
						d:SetAttribute(UNSHADOWED, nil)
						parts += 1
					end
				elseif d.CastShadow and math.max(d.Size.X, d.Size.Y, d.Size.Z) <= TINY then
					d.CastShadow = false
					d:SetAttribute(UNSHADOWED, true)
					parts += 1
				end
			end
		end
	end
	local plants = thin(Kit, map, mode)
	return `TriCut{if mode == "revert" then " reverted" else ""}: {folders} folders, {parts} parts, {plants} plants`
end
