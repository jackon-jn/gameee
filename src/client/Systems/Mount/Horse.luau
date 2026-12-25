--!strict
-- The horse's body: one skinned mesh for every coat (art/mounts/horse.py), given its bones here, since a mesh made in a
-- running game comes without them. The legs run as every four-legged creature's do (Shared.Quadruped).
local AssetService = game:GetService("AssetService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local HorseBones = require(ReplicatedStorage.Shared.HorseBones)
local MountConfig = require(ReplicatedStorage.Shared.MountConfig)
local Quadruped = require(ReplicatedStorage.Shared.Quadruped)

local MESH = "rbxassetid://114415891775125"
-- Quadruped's stride for these two speeds looks right at the horse's own trot and gallop, which are much faster.
local TROT_AS, GALLOP_AS = 10.9, 30

local TURN = CFrame.Angles(0, math.pi, 0) -- the uploaded mesh looks back along +Z
local REST = CFrame.fromOrientation(-math.pi / 2, -math.pi, 0) -- how every bone lies in it
local SPACE = TURN:Inverse() * REST -- from a bone's own axes to the horse's
local SPACE_BACK = SPACE:Inverse()

-- A rear, on top of the standing pose: how far each joint turns at its height, in radians. The hind legs' turns are
-- worked out for Look's tilt, so the hooves stay flat on the ground.
local REAR: { [string]: number } = {
	Neck = -0.25,
	Head = -0.2,
	HipL = -0.84,
	KneeL = -0.52,
	HockL = 0.85,
	ToeL = -0.1,
	HipR = -0.68,
	KneeR = -0.59,
	HockR = 0.86,
	ToeR = -0.2,
	ShoulderL = 0.35,
	ElbowL = 1.1,
	WristL = -1.4,
	ShoulderR = 0.7,
	ElbowR = 0.7,
	WristR = -1.2,
}
local PAW_AT = 9 -- radians a second the fore legs beat the air with
local PAW_BY = 0.25

export type Body = { model: Model, bones: { [string]: Bone }, phase: number, down: { boolean } }

local Horse = {}

local template: MeshPart? = nil
local loading = false

local function make(): MeshPart
	local mesh = AssetService:CreateMeshPartAsync(
		Content.fromUri(MESH),
		{ CollisionFidelity = Enum.CollisionFidelity.Box, RenderFidelity = Enum.RenderFidelity.Automatic }
	)
	mesh.Name = "Horse"
	mesh.Size = HorseBones.size
	mesh.Anchored, mesh.Massless = true, true
	mesh.CanCollide, mesh.CanQuery, mesh.CanTouch = false, false, false
	mesh.CFrame = CFrame.new(HorseBones.middle) * TURN
	local bones: { [string]: Bone } = {}
	local at: { [string]: Vector3 } = {}
	for _, info in HorseBones.bones do
		local bone = Instance.new("Bone")
		bone.Name = info.name
		if info.parent == "" then
			bone.CFrame = TURN * CFrame.new(info.at - HorseBones.middle) * SPACE
			bone.Parent = mesh
		else
			bone.CFrame = SPACE_BACK * CFrame.new(info.at - at[info.parent]) * SPACE
			bone.Parent = bones[info.parent]
		end
		bones[info.name], at[info.name] = bone, info.at
	end
	return mesh
end

-- Fetches the mesh the first time. Yields; true once it is there.
function Horse.load(): boolean
	while loading do -- one fetch for every rider that waits
		task.wait(0.1)
	end
	if not template then
		loading = true
		local ok, result = pcall(make)
		loading = false
		if ok then
			template = result
		else
			warn(`[Mount] The horse's mesh did not load: {result}`)
		end
	end
	return template ~= nil
end

-- A horse in this coat, standing at the origin and facing -Z; nil until the mesh is loaded.
function Horse.build(coat: string): Body?
	if not template then
		return nil
	end
	local mesh = template:Clone()
	mesh.TextureID = coat
	local model = Instance.new("Model")
	model.Name = "Horse"
	mesh.Parent = model
	model.PrimaryPart = mesh
	local bones: { [string]: Bone } = {}
	for _, bone in mesh:GetDescendants() do
		if bone:IsA("Bone") then
			bones[bone.Name] = bone
		end
	end
	return { model = model, bones = bones, phase = 0, down = { true, true, true, true } }
end

-- One frame of the legs, neck and tail at `speed`. `rear`: 0 on four legs to 1 at its height; `leap`: 0 on the ground
-- to 1 in a jump. Returns how many hooves came down.
function Horse.pose(body: Body, row: MountConfig.Mount, speed: number, rear: number, leap: number, dt: number): number
	local trot, gallop = row.trot, row.gallop
	local as = if speed <= trot
		then TROT_AS * speed / trot
		else math.map(math.min(speed, gallop), trot, gallop, TROT_AS, GALLOP_AS)
	body.phase = Quadruped.advance(body.phase, as, dt)
	local clock = os.clock()
	local pose = Quadruped.pose(HorseBones.bones, { speed = as, phase = body.phase, clock = clock, leap = leap })
	if rear > 0 then
		for name, angle in REAR do
			pose[name] *= CFrame.Angles(angle * rear, 0, 0)
		end
		local paw = PAW_BY * rear * math.sin(clock * PAW_AT)
		pose.ShoulderL *= CFrame.Angles(paw, 0, 0)
		pose.ShoulderR *= CFrame.Angles(-paw, 0, 0)
	end
	for name, bone in body.bones do
		local turn = pose[name]
		if turn then
			bone.Transform = SPACE_BACK * turn * SPACE
		end
	end

	local steps = 0
	for leg in Quadruped.LEGS do
		local _, _, _, down = Quadruped.foot(leg, body.phase, as)
		if down and not body.down[leg] then
			steps += 1
		end
		body.down[leg] = down
	end
	return steps
end

return Horse
