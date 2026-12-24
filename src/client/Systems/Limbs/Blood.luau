--!strict
-- Blood marks on the ground behind anyone walking on a broken limb. Looks only, from a fixed pool of parts.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Limbs = require(ReplicatedStorage.Shared.Limbs)

local RANGE = 100 -- studs from the camera
local REACH = 4.5 -- studs below the root that still count as standing
local HEAD = 2 -- studs above the root: a ray that starts under water never hits the surface, so swimmers would leave marks
local POOL, POOL_LOW = 32, 12
local COLOR = Color3.fromRGB(110, 14, 14)

type Mark = { part: Part, born: number, width: number }

local marks: { Mark } = {} -- oldest first
local lastAt: { [Player]: Vector3 } = {}
local folder: Folder? = nil
Players.PlayerRemoving:Connect(function(player)
	lastAt[player] = nil
end)

local Blood = {}

local function newPart(): Part
	local part = Instance.new("Part")
	part.Shape = Enum.PartType.Cylinder
	part.Material = Enum.Material.SmoothPlastic
	part.Color = COLOR
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
	return part
end

local function marksFolder(): Folder
	if folder then
		return folder
	end
	local made = Instance.new("Folder")
	made.Name = "BloodMarks"
	made.Parent = workspace
	folder = made
	return made
end

local function place(position: Vector3, normal: Vector3)
	local cap = if Players.LocalPlayer:GetAttribute("QualityTier") == "Performance" then POOL_LOW else POOL
	local mark: Mark? = nil
	while #marks >= cap do -- more than one turn only after the tier drops
		if mark then
			mark.part:Destroy()
		end
		mark = table.remove(marks, 1)
	end
	local used: Mark = mark or { part = newPart(), born = 0, width = 0 }
	used.born = os.clock()
	used.width = 0.45 + math.random() * 0.35
	used.part.Size = Vector3.new(0.1, used.width, used.width)
	-- A cylinder's axis is its X.
	used.part.CFrame = CFrame.lookAlong(position, normal) * CFrame.Angles(0, math.rad(90), 0)
	used.part.Parent = marksFolder()
	table.insert(marks, used)
end

function Blood.step(player: Player, character: Model)
	local broken = false
	for _, limb: Limbs.Limb in Limbs.ORDER do
		broken = broken or Limbs.read(character, limb) == "Broken"
	end
	if not broken then
		lastAt[player] = nil
		return
	end
	local root = character:FindFirstChild("HumanoidRootPart")
	local camera = workspace.CurrentCamera
	if
		not root
		or not root:IsA("BasePart")
		or not camera
		or (root.Position - camera.CFrame.Position).Magnitude > RANGE
		or character:GetAttribute("Ragdolled")
	then
		return
	end
	local last = lastAt[player]
	if last and ((root.Position - last) * Vector3.new(1, 0, 1)).Magnitude < Limbs.BLOOD_EVERY then
		return
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character }
	params.RespectCanCollide = true
	params.IgnoreWater = false
	local hit = workspace:Raycast(root.Position + Vector3.yAxis * HEAD, Vector3.yAxis * -(HEAD + REACH), params)
	if
		not hit
		or hit.Material == Enum.Material.Water
		or (hit.Instance ~= workspace.Terrain and not hit.Instance.Anchored)
	then
		return
	end
	lastAt[player] = root.Position
	place(hit.Position, hit.Normal)
end

function Blood.fade()
	local now = os.clock()
	for _, mark in marks do
		local left = Limbs.BLOOD_TIME - (now - mark.born)
		if left <= 0 then
			mark.part.Parent = nil
		elseif left < 1 then -- shrinks, not fades: transparency costs more on phones
			mark.part.Size = Vector3.new(0.1, mark.width * left, mark.width * left)
		end
	end
end

return Blood
