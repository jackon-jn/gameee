--!strict
-- The drawn weapon models: uploaded meshes and pictures (made by the scripts in art/<weapon>, owned by the group), built once on
-- this client and copied for every hand and back. When they cannot be loaded, `load` returns false and the caller keeps
-- a plain stand-in.
-- Model space: grip at the origin, blade along +Y, front -Z, studs.
local AssetService = game:GetService("AssetService")
local ContentProvider = game:GetService("ContentProvider")

local WeaponModels = {}

-- One mesh: `middle` is where its centre sits in model space (read it from the uploaded model: Roblox turns a .glb half
-- a turn, so the front of what Blender shows is -Z here), `veil` how see-through it is. Its skin is the
-- SurfaceAppearance of the same name in `<weapon>.model.json`: a running game may only make skins from EditableImages,
-- which the live place blocks, so skins are stored and copied. A piece with a `color` has no skin. `scale` sizes a piece
-- without a new upload. `bones`: a ribbon, `middle` its knot; its joints hang along it, `<name>00` at the knot.
type Piece = {
	name: string,
	mesh: number,
	middle: Vector3,
	veil: number,
	scale: number?,
	color: Color3?,
	material: Enum.Material?,
	bones: number?,
	hand: string?, -- "left" or "right": only on that one of a pair (nil: on both)
}

local SAND = Color3.fromRGB(255, 158, 58)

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
	SunSpear = {
		{ name = "Staff", mesh = 123812312436213, middle = Vector3.new(-0.0133, 0.2005, 0), veil = 0 },
		{ name = "BladeRight", mesh = 89612912279592, middle = Vector3.new(0.2911, 3.5358, 0), veil = 0 },
		{ name = "BladeLeft", mesh = 73937695777713, middle = Vector3.new(-0.2999, 3.723, 0), veil = 0 },
		{ name = "Ring", mesh = 80228770380535, middle = Vector3.new(0, 3.132, 0), veil = 0 },
		{
			name = "Glass",
			mesh = 111673536961834,
			middle = Vector3.new(0, 3.132, 0),
			veil = 0.72,
			color = Color3.fromRGB(255, 236, 205), -- not the Glass material: it hides the running sand behind it
		},
		{ name = "Heap", mesh = 70633437177645, middle = Vector3.new(0, 2.8898, 0), veil = 0, color = SAND },
		{ name = "Pool", mesh = 121028311344277, middle = Vector3.new(0, 3.2038, 0), veil = 0, color = SAND },
		{
			name = "Sun",
			mesh = 98920927542599,
			middle = Vector3.new(0, 3.3573, 0),
			veil = 0,
			color = Color3.fromRGB(255, 205, 110),
			material = Enum.Material.Neon,
		},
		{
			name = "SwirlLow",
			mesh = 72682998548244,
			middle = Vector3.new(0.0784, 2.8903, -0.0664),
			veil = 0,
			color = SAND,
		},
		{
			name = "SwirlHigh",
			mesh = 132649572267413,
			middle = Vector3.new(-0.1103, 3.8014, 0.0156),
			veil = 0,
			color = SAND,
		},
		{ name = "RibbonLong", mesh = 110188842511983, middle = Vector3.new(0.06, 1.45, 0), veil = 0, bones = 12 },
		{ name = "RibbonShort", mesh = 97440377451031, middle = Vector3.new(-0.06, 1.45, 0), veil = 0, bones = 9 },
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

-- The pieces of `id` and the folder of their skins: here, or in its pack (client WeaponPacks, `Pieces` and `Skins`).
local function modelOf(id: string): ({ Piece }?, Instance?)
	if MODELS[id] then
		return MODELS[id], script:FindFirstChild(id)
	end
	local pack = script.Parent.WeaponPacks:FindFirstChild(id)
	local pieces = pack and pack:FindFirstChild("Pieces")
	if not (pack and pieces) then
		return nil, nil
	end
	return (require :: any)(pieces) :: { Piece }, pack:FindFirstChild("Skins")
end

local function make(piece: Piece, skins: Instance?): MeshPart
	local part = AssetService:CreateMeshPartAsync(
		Content.fromAssetId(piece.mesh),
		{ CollisionFidelity = Enum.CollisionFidelity.Box }
	)
	if piece.color then
		part.Color, part.Material = piece.color, piece.material or Enum.Material.SmoothPlastic
	else
		local skin = (skins :: Instance):FindFirstChild(piece.name) :: Instance
		skin:Clone().Parent = part
	end
	for i = 0, (piece.bones or 0) - 1 do
		local bone = Instance.new("Bone")
		bone.Name = string.format("%s%02d", piece.name, i)
		local down = part.Size.Y * (0.5 - i / ((piece.bones :: number) - 1))
		bone.CFrame = CFrame.new(0, down, 0) * CFrame.Angles(0, math.pi, 0)
		bone.Parent = part
	end
	part.Name = piece.name
	local scale = piece.scale or 1
	part.Size *= scale
	part.Transparency = piece.veil
	part:SetAttribute("Veil", piece.veil)
	part:SetAttribute("Hand", piece.hand)
	part:SetAttribute("Middle", piece.middle * scale)
	part.CanCollide, part.CanTouch, part.CanQuery, part.Massless = false, false, false, true
	part.CastShadow = piece.color == nil and piece.name ~= "Tendrils"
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
	local model, skins = modelOf(id)
	if built[id] or not model then
		return built[id] ~= nil
	end
	building[id] = true
	local ok, result = pcall(function(): { MeshPart }
		local parts: { MeshPart }, left, fault = {}, #model, nil :: any
		for i, piece in model do -- all at once: one after the other took seconds after a cold start
			task.spawn(function()
				local made, part = pcall(make, piece, skins)
				if made then
					parts[i] = part
				else
					fault = part
				end
				left -= 1
			end)
		end
		while left > 0 do
			task.wait()
		end
		assert(not fault, fault)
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

-- A copy of a loaded weapon (or `only` some of its pieces) welded to `root` at `offset`, inside a Model named "Look"
-- under `parent`. `only` as "left" or "right" leaves out the pieces of the other hand.
function WeaponModels.attach(
	id: string,
	root: BasePart,
	offset: CFrame,
	parent: Instance,
	only: ({ [string]: boolean } | string)?
): Model?
	local pieces = built[id]
	if not pieces then
		return nil
	end
	local look = Instance.new("Model")
	look.Name = "Look"
	for _, piece in pieces do
		if type(only) == "table" and not only[piece.Name] then
			continue
		end
		local hand = piece:GetAttribute("Hand")
		if type(only) == "string" and hand and hand ~= only then
			continue
		end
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
