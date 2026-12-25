--!strict
-- The drawn weapon models: uploaded meshes and pictures (made by art/soulsword/make.sh, owned by the group), built once on
-- this client and copied for every hand and back. When they cannot be loaded, `load` returns false and the caller keeps
-- a plain stand-in.
-- Model space: grip at the origin, blade along +Y, front +Z, studs.
local AssetService = game:GetService("AssetService")
local ContentProvider = game:GetService("ContentProvider")

local WeaponModels = {}

-- One mesh: `middle` is where its centre sits in model space (read it from the uploaded model: Roblox turns a .glb half
-- a turn, so the front of what Blender shows is -Z here), `veil` how see-through it is. Its skin is the
-- SurfaceAppearance of the same name in `<weapon>.model.json`: a running game may only make skins from EditableImages,
-- which the live place blocks, so skins are stored and copied. `scale` sizes a piece without a new upload.
type Piece = { name: string, mesh: number, middle: Vector3, veil: number, scale: number? }

local MODELS: { [string]: { Piece } } = {
	SoulSword = {
		{
			name = "Blade",
			mesh = 91145763554461,
			middle = Vector3.new(0.0323, 3.2496, 0),
			veil = 0.14,
		},
		{
			name = "Hilt",
			mesh = 103903564433859,
			middle = Vector3.new(0.0797, 0.3026, 0),
			veil = 0,
		},
		{
			name = "Tendrils",
			mesh = 84217189233109,
			middle = Vector3.new(0.0897, 3.4033, -0.0293),
			veil = 0,
		},
	},
	SoulCrown = {
		{
			name = "Crown",
			mesh = 119053916202496,
			middle = Vector3.new(0.0139, 0.4748, -0.0313),
			veil = 0,
			scale = 0.75,
		},
	},
}

local built: { [string]: { MeshPart } } = {}
local building: { [string]: boolean } = {}

local function make(id: string, piece: Piece): MeshPart
	local part = AssetService:CreateMeshPartAsync(
		Content.fromAssetId(piece.mesh),
		{ CollisionFidelity = Enum.CollisionFidelity.Box }
	)
	local skins = script:FindFirstChild(id) :: Instance
	local skin = skins:FindFirstChild(piece.name) :: Instance
	skin:Clone().Parent = part
	part.Name = piece.name
	local scale = piece.scale or 1
	part.Size *= scale
	part.Transparency = piece.veil
	part:SetAttribute("Veil", piece.veil)
	part:SetAttribute("Middle", piece.middle * scale)
	part.CanCollide, part.CanTouch, part.CanQuery, part.Massless = false, false, false, true
	part.CastShadow = piece.name ~= "Tendrils"
	return part
end

-- Whether `id` can be shown right now without waiting.
function WeaponModels.ready(id: string): boolean
	return built[id] ~= nil
end

-- Builds a weapon once. Yields. False when there is no such model or it could not be loaded.
function WeaponModels.load(id: string): boolean
	while next(building) do -- one at a time, so two never fill the memory together
		task.wait()
	end
	local model = MODELS[id]
	if built[id] or not model then
		return built[id] ~= nil
	end
	building[id] = true
	local ok, result = pcall(function(): { MeshPart }
		local parts = {}
		for _, piece in model do
			table.insert(parts, make(id, piece))
		end
		ContentProvider:PreloadAsync(parts) -- a mesh is grey until its picture is there
		return parts
	end)
	building[id] = nil
	if ok then
		built[id] = result
	else
		warn(`[WeaponModels] {id}: {result}`)
	end
	return ok
end

-- A copy of a loaded weapon welded to `root` at `offset`, inside a Model named "Look" under `parent`.
function WeaponModels.attach(id: string, root: BasePart, offset: CFrame, parent: Instance): Model?
	local pieces = built[id]
	if not pieces then
		return nil
	end
	local look = Instance.new("Model")
	look.Name = "Look"
	for _, piece in pieces do
		local copy = piece:Clone()
		local at = offset * CFrame.new(piece:GetAttribute("Middle") :: Vector3)
		copy.Anchored = false
		copy.CFrame = root.CFrame * at
		local weld = Instance.new("Weld")
		weld.Part0, weld.Part1, weld.C0 = root, copy, at
		weld.Parent = copy
		copy.Parent = look
	end
	look.Parent = parent
	return look
end

return WeaponModels
