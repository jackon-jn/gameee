--!strict
-- A mount's body as one skinned mesh for all its coats, given its bones here, since a mesh made in a running game comes
-- without them. Where the bones lie is in the table that the model's Blender script writes (art/mounts).
local AssetService = game:GetService("AssetService")

local TURN = CFrame.Angles(0, math.pi, 0) -- an uploaded mesh looks back along +Z
local REST = CFrame.fromOrientation(-math.pi / 2, -math.pi, 0) -- how every bone lies in it
local SPACE = TURN:Inverse() * REST -- from a bone's own axes to the animal's
local SPACE_BACK = SPACE:Inverse()

export type Skeleton = {
	middle: Vector3,
	size: Vector3,
	bones: { { name: string, parent: string, at: Vector3 } },
}
export type Bones = { [string]: Bone }
export type Kind = {
	-- Fetches the mesh the first time. Yields; true once it is there.
	load: () -> boolean,
	-- One in this coat, standing at the origin and facing -Z; nil until the mesh is loaded.
	build: (coat: string) -> (Model?, Bones),
}

local Skinned = {}

local function make(name: string, id: string, skeleton: Skeleton): MeshPart
	local mesh = AssetService:CreateMeshPartAsync(
		Content.fromUri(id),
		{ CollisionFidelity = Enum.CollisionFidelity.Box, RenderFidelity = Enum.RenderFidelity.Automatic }
	)
	mesh.Name = name
	mesh.Size = skeleton.size
	mesh.Anchored, mesh.Massless = true, true
	mesh.CanCollide, mesh.CanQuery, mesh.CanTouch = false, false, false
	mesh.CFrame = CFrame.new(skeleton.middle) * TURN
	local bones: Bones = {}
	local at: { [string]: Vector3 } = {}
	for _, info in skeleton.bones do
		local bone = Instance.new("Bone")
		bone.Name = info.name
		if info.parent == "" then
			bone.CFrame = TURN * CFrame.new(info.at - skeleton.middle) * SPACE
			bone.Parent = mesh
		else
			bone.CFrame = SPACE_BACK * CFrame.new(info.at - at[info.parent]) * SPACE
			bone.Parent = bones[info.parent]
		end
		bones[info.name], at[info.name] = bone, info.at
	end
	return mesh
end

function Skinned.kind(name: string, id: string, skeleton: Skeleton): Kind
	local template: MeshPart? = nil
	local loading = false

	local function load(): boolean
		while loading do -- one fetch for every rider that waits
			task.wait(0.1)
		end
		if not template then
			loading = true
			local ok, result = pcall(make, name, id, skeleton)
			loading = false
			if ok then
				template = result
			else
				warn(`[Mount] The mesh of the {name} did not load: {result}`)
			end
		end
		return template ~= nil
	end

	local function build(coat: string): (Model?, Bones)
		local bones: Bones = {}
		if not template then
			return nil, bones
		end
		local mesh = template:Clone()
		mesh.TextureID = coat
		local model = Instance.new("Model")
		model.Name = name
		mesh.Parent = model
		model.PrimaryPart = mesh
		for _, bone in mesh:GetDescendants() do
			if bone:IsA("Bone") then
				bones[bone.Name] = bone
			end
		end
		return model, bones
	end

	return { load = load, build = build }
end

-- Turns the joints by `pose`, each in the animal's own axes: X to its right, Y up, -Z ahead.
function Skinned.pose(bones: Bones, pose: { [string]: CFrame })
	for name, turn in pose do
		local bone = bones[name]
		if bone then
			bone.Transform = SPACE_BACK * turn * SPACE
		end
	end
end

return Skinned
