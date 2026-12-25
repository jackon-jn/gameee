--!strict
-- The head of the bull on its own (art/constellation/head.py): it opens the first draw, wakes in the sign over the
-- enemy and is the shield of the block. The points are where its stars sit.
local AssetService = game:GetService("AssetService")

local Client = script.Parent.Parent.Parent
local Kit = require(Client.FireballFx.Kit)

local Head = {}

local MESH = 127631638490983
local SIZE = Vector3.new(4.0194, 3.5623, 3.3376)
local TURN = CFrame.Angles(0, math.pi, 0) -- the import turns a model half round

-- At scale 1, from the middle; the face looks to -Z. Horn tip, horn, brow, cheek, muzzle and back up, then the eyes.
Head.POINTS = {
	Vector3.new(-1.4, 1.78, -1.66),
	Vector3.new(-2, 0.55, -1),
	Vector3.new(-0.7, 0, -0.5),
	Vector3.new(-0.5, -0.65, -0.85),
	Vector3.new(0, -1.5, -1.4),
	Vector3.new(0.5, -0.65, -0.85),
	Vector3.new(0.7, 0, -0.5),
	Vector3.new(2, 0.55, -1),
	Vector3.new(1.4, 1.78, -1.66),
	Vector3.new(-0.56, -0.38, -0.75),
	Vector3.new(0.56, -0.38, -0.75),
}

local template: MeshPart?

-- `at`: its middle, looking along -Z. `clear` 0 is fully there, 1 is gone. Nothing without a head (not loaded yet).
function Head.place(head: MeshPart?, at: CFrame, scale: Vector3, clear: number)
	if head then
		head.Transparency = math.clamp(clear, 0, 1)
		head.Size = SIZE * scale
		head.CFrame = at * TURN
	end
end

function Head.new(host: Instance): MeshPart?
	local head = template and template:Clone()
	if head then
		head.Transparency = 1
		head.Parent = host
	end
	return head
end

-- Loads it and shows it once, tiny and almost unseen, so that it has its skin when it is needed. Yields.
function Head.warm()
	local ok, part = pcall(AssetService.CreateMeshPartAsync, AssetService, Content.fromAssetId(MESH))
	if not ok then
		warn(`[Constellation] head: {part}`)
		return
	end
	part.Name = "Head"
	part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery = true, false, false, false
	part.CastShadow = false
	local skin = script.Parent:WaitForChild("Skins"):FindFirstChild("Body")
	if skin then
		skin:Clone().Parent = part
	end
	template = part
	local small = Head.new(Kit.folder())
	for _ = 1, 200 do
		Head.place(small, workspace.CurrentCamera.CFrame * CFrame.new(1, 1, -9), Vector3.one * 0.1, 0.98)
		task.wait(0.1)
	end
	if small then
		small:Destroy()
	end
end

return Head
