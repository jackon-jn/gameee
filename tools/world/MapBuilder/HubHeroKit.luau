--!strict
-- Hub hero mesh kit (Edit-mode only): assemble() splits a raw Blender import in ServerStorage.HubHeroRaw into one
-- Model per asset under ServerStorage.HubHeroKit (same method as tools/world/aev_assemble.luau), place() clones one
-- into the map at a CFrame and optional scale. Parts are named after the Blender material suffix and get their look
-- from Kit.LOOKS. Decor stays non-colliding; set `solid` suffixes (walls, roofs, statues) get convex collision.
local AssetService = game:GetService("AssetService")
local SS = game:GetService("ServerStorage")

local HubHeroKit = {}

local GLOWS: { [string]: boolean } = { HRune = true, HGlass = true }

export type KitSpec = {
	ref: string, -- reference MeshPart name in the raw import
	centre: Vector3, -- bounding-box centre of the reference mesh in GLB space (printed by the Blender script)
	origins: { [string]: number }, -- asset name -> x offset of its build origin in the Blender scene
	solid: { [string]: boolean }?, -- asset name -> keeps collision
	looks: { [string]: string }?, -- suffix -> name in Kit.LOOKS, where the two differ
}

local function outFolder(): Folder
	local f = SS:FindFirstChild("HubHeroKit")
	if f and f:IsA("Folder") then
		return f
	end
	local new = Instance.new("Folder")
	new.Name = "HubHeroKit"
	new.Parent = SS
	return new
end

-- Asset names are shared by every kit: a kit that reuses one gives a `prefix` for its Models. Returns a short report.
function HubHeroKit.assemble(Kit: any, src: Instance, spec: KitSpec, prefix: string?): string
	local out = outFolder()
	local refPart = src:FindFirstChild(spec.ref, true) :: MeshPart
	assert(refPart and refPart:IsA("MeshPart"), "missing reference mesh " .. spec.ref)
	local rot = refPart.CFrame.Rotation
	-- the importer bakes a 180 deg Y turn into the mesh data, so GLB space is the part frame turned back
	local glbRot = rot * CFrame.Angles(0, math.pi, 0)
	local frame = CFrame.new(refPart.Position - glbRot * spec.centre) * glbRot
	local models: { [string]: Model } = {}
	local built, missing = 0, {}
	for _, p in src:GetDescendants() do
		if not p:IsA("MeshPart") then
			continue
		end
		local asset, suffix = string.match(p.Name, "^(.+)_([^_]+)$")
		local origin = asset and spec.origins[asset]
		local look = suffix and Kit.LOOKS[spec.looks and spec.looks[suffix] or suffix]
		if not (asset and suffix and origin and look) then
			table.insert(missing, p.Name)
			continue
		end
		local model = models[asset]
		if not model then
			local name = (prefix or "") .. asset
			local old = out:FindFirstChild(name)
			if old then
				old:Destroy()
			end
			local fresh = Instance.new("Model")
			fresh.Name = name
			models[asset] = fresh
			model = fresh
		end
		local c = p:Clone()
		c.Name = suffix
		local offset = frame:PointToObjectSpace(p.Position) - Vector3.new(origin, 0, 0)
		c.CFrame = CFrame.new(offset) * (glbRot:Inverse() * p.CFrame.Rotation)
		c.Anchored = true
		c.Material = look.material
		c.MaterialVariant = look.variant or ""
		c.Color = look.color
		local solid = spec.solid ~= nil and spec.solid[asset] == true
		if solid then
			c:ApplyMesh(AssetService:CreateMeshPartAsync(Content.fromUri(c.MeshId), {
				CollisionFidelity = Enum.CollisionFidelity.Hull,
			}))
		end
		c.CanCollide = solid
		c.CanTouch = false
		c.CastShadow = not (GLOWS[suffix] or c.Size.Magnitude < 6)
		c.Parent = model
		built += 1
	end
	local names = {}
	for _, model in models do
		model.WorldPivot = CFrame.identity
		model.Parent = out
		table.insert(names, model.Name)
	end
	table.sort(names)
	return string.format("%d meshes in %s; unmatched: %s", built, table.concat(names, ","), table.concat(missing, ","))
end

-- Assembles every group of a kit from raw/<group> and adds the invisible collision boxes of its <Kit>Collision.json.
function HubHeroKit.assembleAll(
	Kit: any,
	raw: Instance,
	kits: { [string]: KitSpec },
	collision: { [string]: { any } },
	prefix: string?
): string
	local out = {}
	for group, spec in kits do
		local src = raw:FindFirstChild(group)
		assert(src, `{raw.Name}: no {group} import`)
		table.insert(out, `{group}: {HubHeroKit.assemble(Kit, src, spec, prefix)}`)
		Kit.flush()
	end
	local boxes = 0
	for asset, list in collision do
		local model = outFolder():FindFirstChild((prefix or "") .. asset)
		assert(model, `{raw.Name}: collision for missing asset {asset}`)
		for _, b in list do
			local p = Instance.new("Part")
			p.Name = b.name
			p.Size = Vector3.new(b.sx, b.sy, b.sz)
			p.CFrame = CFrame.new(b.cx, b.cy, b.cz)
				* CFrame.Angles(0, math.rad(b.yawDeg), 0)
				* CFrame.Angles(math.rad(b.pitchDeg), 0, 0)
			p.Anchored = true
			p.Transparency = 1
			p.CastShadow = false
			p.CanTouch = false
			p:SetAttribute("Collision", true)
			p.Parent = model
			boxes += 1
		end
	end
	table.insert(out, `{boxes} collision boxes`)
	return table.concat(out, "; ")
end

function HubHeroKit.has(name: string): boolean
	return outFolder():FindFirstChild(name) ~= nil
end

-- Clone asset `name` into `parent` at `cf` (a model-space origin), scaled per axis. Returns the new Model.
function HubHeroKit.place(name: string, parent: Instance, cf: CFrame, scale: Vector3?, newName: string?): Model
	local src = outFolder():FindFirstChild(name)
	assert(src and src:IsA("Model"), "HubHeroKit: no asset " .. name)
	local s = scale or Vector3.one
	local m = src:Clone()
	m.Name = newName or name
	for _, p in m:GetChildren() do
		if p:IsA("BasePart") then
			local rel = p.CFrame
			p.Size = p.Size * s
			p.CFrame = cf * (CFrame.new(rel.Position * s) * rel.Rotation)
		end
	end
	m.WorldPivot = cf -- so GetPivot and the Studio move tools work from the kit origin
	m.Parent = parent
	return m
end

return HubHeroKit
