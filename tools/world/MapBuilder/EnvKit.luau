--!strict
-- Takes in the meshes of assets/blender/env_kit.py after their import (steps in asset_manifest.json): checks them, gives
-- them their materials and colours, keeps them in ServerStorage.EnvKit, and runs the builders that use them, so each
-- shape made of Parts becomes its mesh. Without EnvKit those builders keep their Parts.
--   B("EnvKit")            after an import; some of the pieces is enough   (B = require(game.ServerStorage.WorldTools.MapBuilder:Clone()))
--   B("EnvKit", "revert")  puts the meshes away and builds the Parts again; B("EnvKit") brings them back
-- Env_MillbrookCottage only waits here: it is for the six MeshSlot models "MillbrookCottageSlot" of Millbrook.
local V3 = Vector3.new

type Piece = { size: Vector3, triangles: { [string]: number }, builder: string? }
-- size and triangles as asset_manifest.json has them; env_kit.py says so when they differ
local PIECES: { [string]: Piece } = {
	Env_ThinTree = {
		size = V3(4.99, 24.89, 5.17),
		triangles = { Trunk = 182, Needles = 430 },
		builder = "SwampTrail",
	},
	Env_Rib = {
		size = V3(11.48, 24.11, 2.86),
		triangles = { Bone = 178 },
		builder = "SwampTrail",
	},
	Env_RibBroken = {
		size = V3(11.54, 13.36, 2.86),
		triangles = { Bone = 178 },
		builder = "SwampTrail",
	},
	Env_Vertebra = {
		size = V3(8.78, 10.48, 8.8),
		triangles = { Bone = 130 },
		builder = "SwampTrail",
	},
	Env_BlossomStrand = {
		size = V3(4.47, 24.2, 2.53),
		triangles = { Blossom = 116 },
		builder = "WorldTreeBloom",
	},
	Env_CloverLeaf = {
		size = V3(10.79, 1.01, 10.2),
		triangles = { Clover = 112, Rim = 84, Line = 70 },
		builder = "SwampTrail",
	},
	Env_ChainLink = {
		size = V3(7.24, 2, 12.74),
		triangles = { Iron = 96 },
		builder = "SealCrystal",
	},
	Env_Butte = {
		size = V3(25.45, 21.48, 18.47),
		triangles = { Mauve = 1308 },
		builder = "HorizonPillars",
	},
	Env_MillbrookCottage = {
		size = V3(18.7, 22.5, 17.74),
		triangles = { Plaster = 20, Footing = 480, Timber = 812, Pane = 48, Thatch = 408, Straw = 188 },
	},
}

local function look(
	material: Enum.Material,
	r: number,
	g: number,
	b: number
): { material: Enum.Material, color: Color3 }
	return { material = material, color = Color3.fromRGB(r, g, b) }
end
local M = Enum.Material
local LOOKS = { -- as the Parts they replace; the builders vary the colour where their Parts do
	Trunk = look(M.Wood, 132, 116, 102),
	Needles = look(M.LeafyGrass, 56, 98, 66),
	Bone = look(M.Limestone, 176, 172, 148),
	Blossom = look(M.LeafyGrass, 232, 170, 214),
	Clover = look(M.SmoothPlastic, 40, 122, 76),
	Line = look(M.SmoothPlastic, 206, 255, 246),
	Rim = look(M.SmoothPlastic, 206, 255, 246),
	Iron = look(M.Metal, 26, 24, 32),
	Mauve = look(M.Sandstone, 132, 150, 205),
	-- the cottage, as Millbrook's finishes
	Plaster = look(M.Plaster, 246, 234, 208),
	Footing = look(M.Limestone, 174, 162, 144),
	Timber = look(M.WoodPlanks, 104, 76, 54),
	Pane = look(M.Glass, 52, 46, 40),
	Thatch = look(M.Fabric, 212, 138, 70),
	Straw = look(M.Fabric, 228, 178, 104),
}

return function(Kit: any, mode: string?): string
	assert(mode == nil or mode == "revert", "EnvKit: no mode | revert")
	local storage = game:GetService("ServerStorage")
	local archive = Kit.folder(storage, "MapArchive")
	local kit = storage:FindFirstChild("EnvKit")
	local away = archive:FindFirstChild("EnvKit")
	local here: { [string]: boolean } = {}

	local function takeIn(name: string, parts: { [string]: MeshPart }): Model
		local piece = PIECES[name]
		for suffix in piece.triangles do
			assert(parts[suffix], `EnvKit: {name} came without {name}_{suffix}: import its file again`)
		end
		local model = Instance.new("Model")
		model.Name = name
		for suffix, triangles in piece.triangles do
			local part, l = parts[suffix], (LOOKS :: any)[suffix]
			local solid = suffix == "Mauve" -- the cliffs; the builders add plain blocks where a mesh must stop a player
			part.Name = suffix
			part.Anchored = true
			part.Material, part.MaterialVariant, part.Color = l.material, "", l.color
			part.CanCollide, part.CanTouch, part.CanQuery = solid, false, solid
			pcall(function() -- Studio may refuse these to a script; it still works then
				local mesh = part :: any
				if not solid then
					mesh.CollisionFidelity = Enum.CollisionFidelity.Box
				end
				if suffix == "Mauve" or suffix == "Blossom" then -- seen from over 1,000 studs: keep the whole shape
					mesh.RenderFidelity = Enum.RenderFidelity.Precise
				end
			end)
			if suffix == "Pane" then
				Kit.tag(part, "NightGlow", { GlowColor = Kit.shared("GlowConfig").NIGHT_WINDOW })
			end
			part:SetAttribute("Tris", triangles) -- for Kit.tally
			part.Parent = model
		end
		local _, size = model:GetBoundingBox()
		local k = piece.size.Y / size.Y
		assert(
			(size * k - piece.size).Magnitude < 0.03 * piece.size.Magnitude,
			`EnvKit: {name} measures {size}, not {piece.size} at any scale: it was turned or squeezed in the import`
		)
		if math.abs(k - 1) > 0.01 then -- another unit in the import window
			model:ScaleTo(k)
		end
		return model
	end

	if mode == "revert" then
		assert(kit, "EnvKit: nothing to put away")
		for _, piece in kit:GetChildren() do
			here[piece.Name] = true
		end
		if away then
			away:Destroy()
		end
		kit.Parent = archive
	else
		if away and not kit then
			away.Parent = storage
		end
		local folder = Kit.folder(storage, "EnvKit")

		-- The importer makes a Model of each file, or a bare MeshPart: what counts is the mesh's own name.
		local found: { [string]: { [string]: MeshPart } } = {}
		local imported: { Instance } = {}
		for _, place in { workspace, storage } :: { Instance } do
			for _, top in place:GetChildren() do
				if string.sub(top.Name, 1, 4) == "Env_" then
					table.insert(imported, top)
					local parts = top:GetDescendants()
					table.insert(parts, top)
					for _, part in parts do
						local name, suffix = string.match(part.Name, "^(Env_%a+)_(%a+)$")
						if name and suffix and PIECES[name] and part:IsA("MeshPart") then
							found[name] = found[name] or {}
							found[name][suffix] = part
						end
					end
				end
			end
		end
		for name, parts in found do
			local model = takeIn(name, parts)
			local old = folder:FindFirstChild(name)
			if old then
				old:Destroy()
			end
			model.Parent = folder
		end
		for _, top in imported do
			top:Destroy()
		end
		for _, piece in folder:GetChildren() do
			here[piece.Name] = true
		end
		assert(
			next(here),
			"EnvKit: no Env_ mesh in Workspace or ServerStorage: import the files of asset_manifest.json"
		)
	end

	local report, done = {}, {}
	for name in here do
		local builder = PIECES[name].builder
		if builder and not done[builder] then
			done[builder] = true
			local built = (workspace :: any).Map.OpenWorld:FindFirstChild(builder)
			local all = builder == "HorizonPillars" and built and built:FindFirstChild("Butte2")
			local build = (require :: any)(script.Parent:FindFirstChild(builder))
			table.insert(report, `{builder}: {build(Kit, if all then "all" else nil)}`)
		end
	end
	local waiting = {}
	for name in PIECES do
		if not here[name] then
			table.insert(waiting, name)
		end
	end
	return `{if mode == "revert" then "Parts again" else "meshes in"}\n{table.concat(report, "\n")}`
		.. (if #waiting > 0 then `\nnot imported yet: {table.concat(waiting, ", ")}` else "")
end
