--!strict
-- Puts the landmark kit meshes (art/plaza_centre, art/vistas_built, art/vistas_wild) into their greybox
-- placeholders: the Models whose KitAsset attribute names one of LANDMARKS and that are still greybox (every other
-- KitAsset model already holds its kit meshes). The placeholder keeps its name, tags, attributes and streaming mode;
-- the mesh goes in as a child Model "Kit".
-- Vistas (tag Skyline): the greybox stays, hidden, in a child Folder "Impostor" that Ambience/Skyline.luau draws at
-- low graphics quality. The mesh is scaled to the greybox height, its base on the greybox's base. The volcano mesh
-- sits on the terrain crater instead, and its impostor moves there with it (the greybox ribbons are dropped).
-- Plaza pieces: the greybox goes to ServerStorage.GreyboxBackup.<asset>; its lights move to invisible anchors.
-- Run once through Studio MCP execute_luau in Edit; a placeholder that already has a Kit is skipped.

local SS = game:GetService("ServerStorage")

local CRATER = Vector3.new(2150, 400, -2350) -- continent_terrain's cone: crater centre at the crater floor
local POOL_TOP = 16 -- the kit's magma pool top above the crater floor
local LANDMARKS = {
	NarratorAltar = true,
	BloodlinePedestal = true,
	Vista_SolarianCitadel = true,
	Vista_CyberSpire = true,
	Vista_NoctisCastle = true,
	Vista_HarbourLighthouse = true,
	Vista_WorldTree = true,
	Vista_DraconicVolcano = true,
	Vista_AstralRift = true,
}

local function bounds(parts: { BasePart }): (Vector3, Vector3)
	local lo, hi = Vector3.one * math.huge, -Vector3.one * math.huge
	for _, p in parts do
		local cf, half = p.CFrame, p.Size / 2
		local ext = Vector3.new(
			math.abs(cf.XVector.X) * half.X + math.abs(cf.YVector.X) * half.Y + math.abs(cf.ZVector.X) * half.Z,
			math.abs(cf.XVector.Y) * half.X + math.abs(cf.YVector.Y) * half.Y + math.abs(cf.ZVector.Y) * half.Z,
			math.abs(cf.XVector.Z) * half.X + math.abs(cf.YVector.Z) * half.Y + math.abs(cf.ZVector.Z) * half.Z
		)
		lo = lo:Min(cf.Position - ext)
		hi = hi:Max(cf.Position + ext)
	end
	return lo, hi
end

local function partsOf(root: Instance): { BasePart }
	local list = {}
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(list, d)
		end
	end
	return list
end

local kit = SS:WaitForChild("GameeeKit")
local backup: Instance = SS:FindFirstChild("GreyboxBackup") or Instance.new("Folder")
backup.Name = "GreyboxBackup"
backup.Parent = SS
local report = {}

for _, model in workspace:GetDescendants() do
	local name = model:GetAttribute("KitAsset")
	if typeof(name) ~= "string" or not LANDMARKS[name] or not model:IsA("Model") or model:FindFirstChild("Kit") then
		continue
	end
	assert(not model:FindFirstChildWhichIsA("MeshPart", true), model:GetFullName() .. " already holds meshes")
	local asset: string = name
	local source = kit:FindFirstChild(asset)
	if not (source and source:IsA("Model")) then
		continue
	end
	local greybox = partsOf(model)
	local lo, hi = bounds(greybox)
	local mesh = source:Clone()
	mesh.Name = "Kit"
	local vista = model:HasTag("Skyline")
	local base: Vector3
	if asset == "Vista_DraconicVolcano" then
		base = CRATER
		local magma: BasePart? = nil
		for _, p in greybox do
			if p.Material == Enum.Material.Neon and (magma == nil or p.Size.X > magma.Size.X) then
				magma = p
			end
		end
		assert(magma, "volcano greybox has no magma ball")
		local shift = CRATER + Vector3.yAxis * POOL_TOP - magma.Position
		local kept: { BasePart } = {}
		for _, p in greybox do
			if p:IsA("Part") and p.Shape == Enum.PartType.Block then -- lava ribbons that ran down the old summit
				p:SetAttribute("From", p:GetFullName())
				p.Parent = backup
			else
				p.CFrame += shift
				table.insert(kept, p)
			end
		end
		greybox = kept
		model.WorldPivot = CFrame.new(CRATER)
	else
		local pivot = model:GetPivot().Position
		base = Vector3.new(pivot.X, lo.Y, pivot.Z)
		if vista then
			local _, top = bounds(partsOf(mesh)) -- the kit pivot is its base centre at the origin
			mesh:ScaleTo((hi.Y - lo.Y) / top.Y)
		end
	end
	mesh:PivotTo(CFrame.new(base))
	for _, p in partsOf(mesh) do
		p.Anchored = true
		if vista then
			p.CanCollide = false
			p.CanQuery = false
			p.CanTouch = false
			p.CastShadow = false
			if p:IsA("MeshPart") then
				p.RenderFidelity = Enum.RenderFidelity.Precise -- Automatic shows the coarsest LOD past 500 studs
			end
		end
	end

	if vista then
		mesh.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
		local folder = Instance.new("Folder")
		folder.Name = "Impostor"
		for _, p in greybox do
			p:SetAttribute("Transparency", p.Transparency)
			p.Transparency = 1
			p.CanCollide = false
			p.CanQuery = false
			p.CanTouch = false
			p.CastShadow = false
			p.Parent = folder
		end
		folder.Parent = model
	else
		local old = Instance.new("Folder")
		old.Name = asset
		old.Parent = backup
		for _, light in model:GetDescendants() do
			if light:IsA("Light") and light.Parent and light.Parent:IsA("BasePart") then
				local anchor = Instance.new("Part")
				anchor.Name = "LightAnchor"
				anchor.Size = Vector3.one
				anchor.CFrame = light.Parent.CFrame
				anchor.Anchored = true
				anchor.Transparency = 1
				anchor.CanCollide = false
				anchor.CanQuery = false
				anchor.CanTouch = false
				anchor.CastShadow = false
				anchor.Parent = model
				light.Parent = anchor
			end
		end
		for _, p in greybox do
			p:SetAttribute("From", p:GetFullName())
			p.Parent = old
		end
	end
	mesh.Parent = model

	local mlo, mhi = bounds(partsOf(mesh))
	table.insert(
		report,
		string.format(
			"%s: greybox %s..%s, mesh %s..%s, scale %.3f",
			asset,
			tostring(lo:Floor()),
			tostring(hi:Floor()),
			tostring(mlo:Floor()),
			tostring(mhi:Floor()),
			mesh:GetScale()
		)
	)
end

game:GetService("ChangeHistoryService"):SetWaypoint("Swap landmarks to kit meshes")
return table.concat(report, "\n")
