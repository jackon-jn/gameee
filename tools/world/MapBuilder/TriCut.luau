--!strict
-- Triangle cuts for the arrival view (Edit mode, saved with the place): the folders full of small dressing get the
-- FarCull tag, so the lower quality tiers hide their small models far away (client Quality/FarCull), and tiny parts in
-- them stop casting shadows. Only folders whose Owner is jackon-jn. What it changed is marked, so it can be undone.
--   MapBuilder("TriCut")   MapBuilder("TriCut", "revert")
-- "far" also thins the big trees far out in front of the hill; run it only if the triangle count needs it.
--
-- The deeper cuts towards the phone's 500k are apart, so they can be undone without undoing the above:
--   MapBuilder("TriCut", "cut", "dry")   lists what would go, changes nothing
--   MapBuilder("TriCut", "cut")          MapBuilder("TriCut", "uncut")
-- They archive (never destroy) far trees, greybox pieces no viewpoint sees, the Terraces' kit walls and fences (the
-- collider slabs are shown instead, with a cap stone line), every other small repeated prop in three dense folders and
-- every other road lantern; the hub's lantern balls become cubes.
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
local HILL_EYE = Vector3.new(-1025, 132.3, -12)
local CLOCK_TOWER = Vector2.new(-470, 74)
local KEEP_SPOT = 100 -- studs round both arrival points that the cuts leave alone
local SIGHT_HALF = 30 -- and either side of the sight line from the hill to the clock tower
local WALK_HALF = 60 -- dressing this close to the walk from the gate to the square stays
local SMALL, REPEATED = 12, 4 -- a prop this small (studs), standing this often in one folder, is dressing
local DENSE = { "WestDistrict", "SpawnGrove", "CapitalStreet" }
local COSMETIC = { WindSway = true, Slim = true, FarCull = true, FarCullPlants = true } -- tags that only dress a prop
local LANTERN = 2 -- studs: HubParts.lantern hangs 1.8 balls; anything bigger under that name keeps its round shape
local NEAR_EYE = 40 -- studs outside a greybox piece's box where someone walking past looks from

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
			if plant or (model:GetAttribute("TR") and within(at, GATE_MIN, GATE_MAX)) then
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

local function flat(v: Vector3): Vector2
	return Vector2.new(v.X, v.Z)
end

local function toSegment(p: Vector2, a: Vector2, b: Vector2): number
	local t = math.clamp((p - a):Dot(b - a) / (b - a):Dot(b - a), 0, 1)
	return (p - a:Lerp(b, t)).Magnitude
end

local function archiveModel(model: Instance, archive: Instance)
	local home = Instance.new("ObjectValue")
	home.Name = "ArchivedFrom"
	home.Value = model.Parent
	home.Parent = model
	model.Parent = archive
end

-- The outermost models that hold parts themselves: one prop, one tree.
local function units(root: Instance, into: { Model }?): { Model }
	local list: { Model } = into or {}
	for _, child in root:GetChildren() do
		if child:IsA("Model") and not child.Name:match("^Cluster_") and child:FindFirstChildWhichIsA("BasePart") then
			table.insert(list, child)
		else
			units(child, list)
		end
	end
	return list
end

-- Why a model must stay, or nil: it can be used, a script looks for it, it is a light or a creature. `cosmetic`
-- lets the tags that only dress a prop pass.
local function inUse(model: Model, cosmetic: boolean): string?
	if model.Name:match("Creature") or model.Name:match("Stag") or model.Name:match("Ledger") then
		return "name"
	end
	local all = model:GetDescendants()
	table.insert(all, model)
	for _, d in all do
		for _, tag in CollectionService:GetTags(d) do
			if not (cosmetic and COSMETIC[tag]) then
				return tag
			end
		end
		if d:IsA("ProximityPrompt") or d:IsA("Humanoid") or d:IsA("Light") or d:IsA("ParticleEmitter") then
			return d.ClassName
		end
	end
	return nil
end

-- Far trees, thinned behind a front row: per degree of the view from the hill the nearest one and the one that
-- stands highest against the sky stay, so the ridge keeps its outline; two of three of the rest go.
local function farTrees(list: { Model }, hill: Vector2, may: (Model) -> boolean): { Model }
	local far = {}
	local front: { [number]: any }, ridge: { [number]: any } = {}, {}
	for _, model in list do
		local cf, size = model:GetBoundingBox()
		local at = flat(cf.Position)
		local ahead = at.X - hill.X
		if
			ahead > FAR_TREES
			and math.abs(at.Y - hill.Y) < ahead * 1.7 -- the arrival camera's width
			and math.max(size.X, size.Y, size.Z) > 20
		then
			local distance = (at - flat(HILL_EYE)).Magnitude
			local bearing = math.floor(math.deg(math.atan2(at.Y - HILL_EYE.Z, at.X - HILL_EYE.X)))
			local rise = (cf.Position.Y + size.Y / 2 - HILL_EYE.Y) / distance
			local tree = { model = model, at = at, distance = distance, bearing = bearing, rise = rise }
			table.insert(far, tree)
			if not front[bearing] or distance < front[bearing].distance then
				front[bearing] = tree
			end
			if not ridge[bearing] or rise > ridge[bearing].rise then
				ridge[bearing] = tree
			end
		end
	end
	local out = {}
	for _, tree in far do
		if
			front[tree.bearing] ~= tree
			and ridge[tree.bearing] ~= tree
			and math.floor(tree.at.X + tree.at.Y) % 3 ~= 0
			and may(tree.model)
		then
			table.insert(out, tree.model)
		end
	end
	return out
end

-- No ray from any of the far eyes, nor from eight eyes on the ground round the piece, reaches its middle or a corner
-- of its box. See-through parts and the pieces already chosen (`gone`) do not hide it.
local function unseen(model: Model, far: { Vector3 }, ground: (number, number) -> Vector3, gone: { Model }): boolean
	local cf, size = model:GetBoundingBox()
	local points = { cf.Position }
	local halfX, halfZ = 0, 0
	for _, x in { -0.5, 0.5 } do
		for _, y in { -0.5, 0.5 } do
			for _, z in { -0.5, 0.5 } do
				local point = cf:PointToWorldSpace(size * Vector3.new(x, y, z))
				table.insert(points, point)
				halfX = math.max(halfX, math.abs(point.X - cf.X))
				halfZ = math.max(halfZ, math.abs(point.Z - cf.Z))
			end
		end
	end
	local eyes = table.clone(far)
	for i = 0, 7 do
		local angle = i * math.pi / 4
		-- out to the box's side or corner in that direction, then NEAR_EYE further
		local x, z = math.round(math.cos(angle)), math.round(math.sin(angle))
		table.insert(eyes, ground(cf.X + x * (halfX + NEAR_EYE), cf.Z + z * (halfZ + NEAR_EYE)))
	end
	for _, eye in eyes do
		for _, point in points do
			local skip: { Instance } = { model, table.unpack(gone) }
			while true do
				local params = RaycastParams.new()
				params.FilterDescendantsInstances = skip
				local hit = workspace:Raycast(eye, point - eye, params)
				if not hit then
					return false
				end
				if hit.Instance:IsA("Terrain") or (hit.Instance :: BasePart).Transparency < 0.5 then
					break
				end
				table.insert(skip, hit.Instance)
			end
		end
	end
	return true
end

-- The kit walls and fences go; their invisible collider slabs show in the painted stone, each parapet capped. They
-- sit inside the SLIM models. A slab that comes anywhere near a protected spot keeps its kit pieces.
local function plainTerraces(folder: Instance, archive: Instance, dry: boolean, clear: (Vector2) -> boolean): number
	local slabs: { BasePart } = {}
	for _, d in folder:GetDescendants() do
		if d:IsA("BasePart") and (d.Name == "RetainingWall" or d.Name == "Parapet") then
			local long = if d.Size.X > d.Size.Z then Vector3.xAxis * d.Size.X else Vector3.zAxis * d.Size.Z
			local steps = math.max(1, math.ceil(long.Magnitude / 10))
			local ok = true
			for i = 0, steps do
				ok = ok and clear(flat(d.CFrame:PointToWorldSpace(long * (i / steps - 0.5))))
			end
			if ok then
				table.insert(slabs, d)
			end
		end
	end
	local count = 0
	for _, d in folder:GetDescendants() do
		if d:IsA("Model") and (d.Name:match("^WallStraight") or d.Name:match("^Fence")) then
			local at = d:GetPivot().Position
			for _, slab in slabs do
				local off = slab.CFrame:PointToObjectSpace(at)
				local over = off:Abs() - slab.Size / 2
				if over.X < 1 and over.Y < 1 and over.Z < 1 and clear(flat(at)) then
					count += 1
					if not dry then
						archiveModel(d, archive)
					end
					break
				end
			end
		end
	end
	if not dry then
		for _, slab in slabs do
			if slab.Transparency ~= 1 then
				continue
			end
			slab.Transparency = 0
			slab.CastShadow = true
			slab:SetAttribute("TriCutShown", true)
			if slab.Name == "Parapet" then
				local cap = Instance.new("Part")
				cap.Name = "TriCutCap"
				cap.Anchored = true
				cap.CanCollide = false
				cap.Material = slab.Material
				cap.MaterialVariant = slab.MaterialVariant
				cap.Color = slab.Color:Lerp(Color3.new(1, 1, 1), 0.15)
				cap.Size = Vector3.new(slab.Size.X + 0.8, 0.8, slab.Size.Z)
				cap.CFrame = slab.CFrame * CFrame.new(0, slab.Size.Y / 2 + 0.4, 0)
				cap.Parent = slab.Parent
			end
		end
	end
	return count
end

local function cut(Kit: any, map: Instance, dry: boolean): string
	local HL = Kit.shared("HubLayout")
	local hill: Vector2, square: Vector2 = HL.HILL.at, HL.ARRIVAL.at
	local archive = Kit.folder(Kit.folder(game:GetService("ServerStorage"), "MapArchive"), "TriCutDeep")

	local function owned(areaName: string, name: string): Instance?
		local area = map:FindFirstChild(areaName)
		local folder = area and area:FindFirstChild(name)
		if area and folder and (folder:GetAttribute("Owner") or area:GetAttribute("Owner")) == "jackon-jn" then
			return folder
		end
		return nil
	end
	local refused: { [string]: number } = {} -- "folder reason" -> models kept that would otherwise have gone
	local function may(model: Model, folder: string, cosmetic: boolean): boolean
		local at = flat(model:GetPivot().Position)
		if
			(at - hill).Magnitude <= KEEP_SPOT
			or (at - square).Magnitude <= KEEP_SPOT
			or toSegment(at, hill, CLOCK_TOWER) <= SIGHT_HALF
		then
			return false
		end
		local why = inUse(model, cosmetic)
		if why then
			local key = `{folder} {why}`
			refused[key] = (refused[key] or 0) + 1
		end
		return why == nil
	end
	local report: { string } = {}
	local function take(label: string, models: { Model })
		local parts = 0
		for _, model in models do
			for _, d in model:GetDescendants() do
				if d:IsA("BasePart") then
					parts += 1
				end
			end
			if not dry then
				archiveModel(model, archive)
			end
		end
		table.insert(report, `{label} {#models} models/{parts} parts`)
	end

	for _, name in { "FoliageClusters", "KitDress" } do
		local folder = owned("OpenWorld", name)
		if folder then
			take(
				`{name} far trees`,
				farTrees(units(folder), hill, function(model)
					return may(model, name, true)
				end)
			)
		end
	end

	local greybox = owned("SpawnHub", "LandmarkGreybox")
	if greybox then
		local ground = RaycastParams.new()
		ground.FilterType = Enum.RaycastFilterType.Include
		ground.FilterDescendantsInstances = { workspace.Terrain }
		local function eye(x: number, z: number): Vector3
			local hit = workspace:Raycast(Vector3.new(x, 600, z), Vector3.new(0, -900, 0), ground)
			return Vector3.new(x, (if hit then hit.Position.Y else 0) + 6, z)
		end
		-- the hill, two places on the gate street, the square
		local eyes = { HILL_EYE, eye(-420, 0), eye(-290, 0), Vector3.new(0, 52, 130) }
		local hidden = {}
		for _, model in units(greybox) do
			if may(model, "LandmarkGreybox", false) and unseen(model, eyes, eye, hidden) then
				table.insert(hidden, model)
			end
		end
		take("LandmarkGreybox unseen", hidden)
	end

	for _, name in DENSE do
		local folder = owned("SpawnHub", name)
		if folder then
			local list = units(folder)
			local seen: { [string]: number } = {}
			for _, model in list do
				seen[model.Name] = (seen[model.Name] or 0) + 1
			end
			local dressing = {}
			for _, model in list do
				local cf, size = model:GetBoundingBox()
				local at = flat(cf.Position)
				if
					math.max(size.X, size.Y, size.Z) <= SMALL
					and seen[model.Name] >= REPEATED
					and math.floor(at.X + at.Y) % 2 == 0
					and toSegment(at, hill, Vector2.zero) > WALK_HALF
					and toSegment(at, Vector2.zero, square) > WALK_HALF
					and may(model, name, true)
				then
					table.insert(dressing, model)
				end
			end
			take(`{name} dressing`, dressing)
		end
	end

	-- outside both arrival circles, off the sight line and off the walk from the hill to the square
	local function clear(at: Vector2): boolean
		return (at - hill).Magnitude > KEEP_SPOT
			and (at - square).Magnitude > KEEP_SPOT
			and toSegment(at, hill, CLOCK_TOWER) > SIGHT_HALF
			and toSegment(at, hill, Vector2.zero) > WALK_HALF
			and toSegment(at, Vector2.zero, square) > WALK_HALF
	end
	local terraces = owned("SpawnHub", "Terraces")
	if terraces then
		table.insert(report, `Terraces {plainTerraces(terraces, archive, dry, clear)} kit walls and fences`)
	end

	-- every other road lantern (and its light) goes
	local dressed = owned("OpenWorld", "KitDress")
	if dressed then
		local lanterns = {}
		for _, model in units(dressed) do
			local at = flat(model:GetPivot().Position)
			if model.Name == "BiomeStoneLantern" and math.floor(at.X + at.Y) % 2 == 0 and clear(at) then
				table.insert(lanterns, model)
			end
		end
		take("KitDress road lanterns", lanterns)
	end

	-- a ball costs hundreds of triangles; a lantern that small (1.8 studs) reads the same as a cube
	local hub = map:FindFirstChild("SpawnHub")
	local balls = 0
	for _, folder in if hub then hub:GetChildren() else {} do
		for _, d in if owned("SpawnHub", folder.Name) == folder then folder:GetDescendants() else {} do
			if d:IsA("Part") and d.Name == "Lantern" and d.Shape == Enum.PartType.Ball and d.Size.X <= LANTERN then
				balls += 1
				if not dry then
					d.Shape = Enum.PartType.Block
					d:SetAttribute("TriCutBall", true)
				end
			end
		end
	end
	table.insert(report, `SpawnHub {balls} lantern balls to cubes`)
	for key, count in refused do
		table.insert(report, `kept {key} x{count}`)
	end
	return `TriCut cut{if dry then " (dry)" else ""}: {table.concat(report, "; ")}`
end

local function uncut(Kit: any, map: Instance): number
	local archive = Kit.folder(Kit.folder(game:GetService("ServerStorage"), "MapArchive"), "TriCutDeep")
	local moved = 0
	for _, model in archive:GetChildren() do
		local home = model:FindFirstChild("ArchivedFrom") :: ObjectValue?
		if home and home.Value then
			model.Parent = home.Value
			home:Destroy()
			moved += 1
		end
	end
	local hub = map:FindFirstChild("SpawnHub")
	local terraces = hub and hub:FindFirstChild("Terraces")
	if terraces then
		for _, d in terraces:GetDescendants() do
			if d.Name == "TriCutCap" then
				d:Destroy()
			elseif d:IsA("BasePart") and d:GetAttribute("TriCutShown") then
				d.Transparency = 1
				d.CastShadow = false
				d:SetAttribute("TriCutShown", nil)
			end
		end
	end
	for _, d in if hub then hub:GetDescendants() else {} do
		if d:IsA("Part") and d:GetAttribute("TriCutBall") then
			d.Shape = Enum.PartType.Ball
			d:SetAttribute("TriCutBall", nil)
		end
	end
	return moved
end

return function(Kit: any, mode: string?, how: string?): string
	assert(
		mode == nil or mode == "revert" or mode == "far" or mode == "cut" or mode == "uncut",
		`TriCut: unknown mode {mode}`
	)
	local map = workspace:FindFirstChild("Map") :: Instance
	if mode == "cut" then
		return cut(Kit, map, how == "dry")
	elseif mode == "uncut" then
		return `TriCut uncut: {uncut(Kit, map)} models back`
	end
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
	-- The kit's lone oaks and boulders out in the meadow also leave the lower tiers' view, as other far trees do.
	local kit = map:FindFirstChild("KitDress", true)
	local oaks = kit and kit:FindFirstChild("Trees")
	local owner = kit and (kit:GetAttribute("Owner") or (kit.Parent :: Instance):GetAttribute("Owner"))
	if oaks and owner == "jackon-jn" then
		if mode == "revert" then
			CollectionService:RemoveTag(oaks, "FarCullPlants")
		else
			CollectionService:AddTag(oaks, "FarCullPlants")
		end
	end
	local plants = thin(Kit, map, mode)
	if mode == "revert" then
		plants += uncut(Kit, map)
	elseif mode == "far" then
		local open = map:FindFirstChild("OpenWorld")
		local clusters = open and open:FindFirstChild("FoliageClusters")
		if open and clusters and (clusters:GetAttribute("Owner") or open:GetAttribute("Owner")) == "jackon-jn" then
			local archive = Kit.folder(Kit.folder(game:GetService("ServerStorage"), "MapArchive"), "TriCut")
			local hill: Vector2 = Kit.shared("HubLayout").HILL.at
			local trees = farTrees(units(clusters), hill, function(model)
				return inUse(model, true) == nil
			end)
			for _, model in trees do
				archiveModel(model, archive)
				plants += 1
			end
		end
	end
	return `TriCut{if mode == "revert" then " reverted" else ""}: {folders} folders, {parts} parts, {plants} plants`
end
