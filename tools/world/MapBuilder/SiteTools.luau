--!strict
-- What the landmark builders of the environment pass share (SealCrystal, SwampTrail, HorizonPillars): ground height,
-- kit models scaled per axis, eight-sided posts from two blocks, a photo spot, and an archive for what they take away.
local V3 = Vector3.new
local storage = game:GetService("ServerStorage")

return function(Kit: any): any
	local Site = {}

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { workspace.Terrain }
	params.IgnoreWater = true
	local H = (require :: any)(script.Parent.WorldHeight)(Kit)
	Site.H = H

	function Site.ground(x: number, z: number): number
		local hit = workspace:Raycast(V3(x, 900, z), V3(0, -1800, 0), params)
		return if hit then hit.Position.Y else (H.sample(x, z))
	end

	-- the lowest ground on a ring, so nothing wide floats on a slope
	function Site.footing(x: number, z: number, r: number): number
		local y = Site.ground(x, z)
		for k = 0, 7 do
			local a = k * math.pi / 4
			y = math.min(y, Site.ground(x + math.cos(a) * r, z + math.sin(a) * r))
		end
		return y
	end

	-- An area of ours, emptied: folder `name` in Workspace.Map.<area>.
	function Site.folder(area: string, name: string): Folder
		local root = Kit.area(area, "jackon-jn")
		assert(root:GetAttribute("Owner") == "jackon-jn", `{name}: the area {area} belongs to someone else`)
		local folder = Kit.folder(root, name)
		Kit.clear(folder)
		return folder
	end

	function Site.model(parent: Instance, name: string, persistent: boolean?): Model
		local m = Kit.model(parent, name)
		m.ModelStreamingMode = if persistent then Enum.ModelStreamingMode.Persistent else Enum.ModelStreamingMode.Atomic
		return m
	end

	function Site.kit(name: string): Model
		local src: Instance? = nil
		for _, kit in { "GameeeKit", "AevKit", "HubHeroKit", "FoliageKit", "EnvKit" } do
			local folder = storage:FindFirstChild(kit)
			src = src or (folder and folder:FindFirstChild(name))
		end
		assert(src and src:IsA("Model"), `no kit asset {name}`)
		return src
	end

	-- The size of a mesh of assets/blender/env_kit.py that EnvKit has taken in. nil: it still waits for its upload, and
	-- the builder makes the shape from Parts.
	function Site.mesh(name: string): Vector3?
		local folder = storage:FindFirstChild("EnvKit")
		local piece = folder and folder:FindFirstChild(name)
		if not piece then
			return nil
		end
		local _, size = (piece :: Model):GetBoundingBox()
		return size
	end

	-- A kit model standing on `cf` (its bottom centre), each part scaled by `s`; `tint` recolours by part.
	function Site.place(parent: Instance, name: string, cf: CFrame, s: Vector3, tint: ((BasePart) -> ())?): Model
		local m = Site.kit(name):Clone()
		local box, size = m:GetBoundingBox()
		local base = CFrame.new(box.Position - V3(0, size.Y / 2, 0))
		for _, p in m:GetDescendants() do
			if p:IsA("BasePart") then
				local rel = base:ToObjectSpace(p.CFrame)
				local axes = rel.Rotation:VectorToObjectSpace(s)
				p.Size *= V3(math.abs(axes.X), math.abs(axes.Y), math.abs(axes.Z))
				p.CFrame = cf * CFrame.new(rel.Position * s) * rel.Rotation
				p.Anchored = true
				if tint then
					tint(p)
				end
			end
		end
		m.WorldPivot = cf
		m.Parent = parent
		Kit.flush(20)
		return m
	end

	-- An eight-sided post round `cf`: two crossed blocks, 24 triangles where a cylinder has 96.
	function Site.post(parent: Instance, name: string, w: number, h: number, cf: CFrame, look: string, solid: boolean?)
		Kit.part(parent, name, V3(w, h, w), cf, look, solid)
		Kit.part(parent, name, V3(w, h, w) * 0.985, cf * CFrame.Angles(0, math.pi / 4, 0), look, false)
	end

	-- A flat stone that offers photo mode, lying on the slope.
	function Site.photo(parent: Instance, x: number, z: number, label: string)
		local ground = Site.ground
		local side = V3(6, ground(x + 3, z) - ground(x - 3, z), 0).Unit
		local ahead = V3(0, ground(x, z + 3) - ground(x, z - 3), 6).Unit
		local cf = CFrame.fromMatrix(V3(x, ground(x, z) + 0.1, z), side, ahead:Cross(side).Unit)
		Kit.tag(Kit.part(parent, "PhotoSpot", V3(6, 0.3, 6), cf, "HStone", false), "PhotoSpot", { Label = label })
	end

	-- Names of what already stands within `r` of `at`, apart from the ground and `own`: for the builder's report.
	function Site.touching(at: Vector3, r: number, own: Instance): string
		local names = {}
		for _, part in workspace:GetPartBoundsInRadius(at, r) do
			local model = part:FindFirstAncestorWhichIsA("Model")
			local name = if model and model ~= workspace then model.Name else part.Name
			if part ~= workspace.Terrain and not part:IsDescendantOf(own) and not table.find(names, name) then
				table.insert(names, name)
			end
		end
		return table.concat(names, ",")
	end

	-- What a builder takes away waits in ServerStorage.MapArchive.<name>; restore() puts all of it back.
	function Site.archive(name: string): { put: (Instance) -> (), restore: () -> number }
		local folder = Kit.folder(Kit.folder(storage, "MapArchive"), name)
		local archive = {}
		function archive.put(model: Instance)
			local home = Instance.new("ObjectValue")
			home.Name, home.Value, home.Parent = "ArchivedFrom", model.Parent, model
			model.Parent = folder
		end
		-- A piece whose own builder has made it again since is dropped: two of them would stand in one place. One whose
		-- old parent is gone has no place to go back to: it stays here.
		function archive.restore(): number
			local back = 0
			for _, model in folder:GetChildren() do
				local home = model:FindFirstChild("ArchivedFrom") :: ObjectValue
				local parent = home.Value
				local again = false
				for _, other in if parent then parent:GetChildren() else {} do
					if other.Name == model.Name and other:IsA("PVInstance") then
						local apart = other:GetPivot().Position - (model :: PVInstance):GetPivot().Position
						again = again or apart.Magnitude < 1
					end
				end
				if again then
					model:Destroy()
				elseif parent and parent:IsDescendantOf(game) then
					home:Destroy()
					model.Parent = parent
					back += 1
				end
			end
			return back
		end
		return archive
	end

	return Site
end
