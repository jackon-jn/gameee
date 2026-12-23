--!strict
-- Guide trail toward the suggested next waystone (docs/MVP-SPEC.md, "Open-world pass"): near an attuned stone, a few
-- warm motes run along the ground toward the nearest stone not yet attuned in an open region.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Frontier = require(ReplicatedStorage.Shared.Frontier)
local OpenWorld = require(ReplicatedStorage.Shared.OpenWorld)
local WorldLayout = require(ReplicatedStorage.Shared.WorldLayout)
local ZoneDiscovery = require(ReplicatedStorage.Shared.ZoneDiscovery)

local GUIDE = OpenWorld.GUIDE
local REFRESH = 0.25
local MOTE_SIZE = 0.6
local MOTE_LIFT = 2 -- studs above the ground
local MOTE_COLOR = Color3.fromRGB(255, 205, 110)

local player = Players.LocalPlayer
local stones: { { id: string, x: number, z: number } } = {}
local sites: { [string]: { x: number, z: number } } = {}
for _, stone in WorldLayout.WAYSTONES do
	if stone.layer == "Overworld" then
		table.insert(stones, { id = stone.id, x = stone.at.X, z = stone.at.Y })
		sites[stone.id] = { x = stone.at.X, z = stone.at.Y }
	end
end

local targetId: string? = nil
local motes: { Part } = {}
local folder: Folder? = nil
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
local origin: Vector3? = nil -- start of the trail (the attuned stone), nil while hidden
local direction = Vector3.zero -- unit vector (flat) toward the target
local connection: RBXScriptConnection? = nil

local function stonePosition(id: string): Vector3
	local site = sites[id]
	local y = 0
	for _, part in CollectionService:GetTagged("Waystone") do
		if part:IsA("BasePart") and part:GetAttribute("WaystoneId") == id then
			return part.Position
		end
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		y = root.Position.Y -- not streamed in: the player's height is the nearest guess
	end
	return Vector3.new(site.x, y, site.z)
end

local function ensureMotes(): Folder
	if folder and folder.Parent then
		return folder
	end
	local made = Instance.new("Folder")
	made.Name = "WayGuideMotes"
	made.Parent = workspace.CurrentCamera
	folder = made
	table.clear(motes)
	for i = 1, GUIDE.motes do
		local mote = Instance.new("Part")
		mote.Name = `Mote{i}`
		mote.Anchored = true
		mote.CanCollide = false
		mote.CanQuery = false
		mote.CanTouch = false
		mote.CastShadow = false
		mote.Material = Enum.Material.Neon
		mote.Color = MOTE_COLOR
		mote.Shape = Enum.PartType.Ball
		mote.Size = Vector3.one * MOTE_SIZE
		mote.Transparency = 1
		mote.Parent = made
		motes[i] = mote
	end
	return made
end

local function frame()
	local start = origin
	if not start then
		return
	end
	local now = os.clock()
	local character = player.Character
	params.FilterDescendantsInstances =
		{ motes[1] and motes[1].Parent or workspace.CurrentCamera, character or workspace.CurrentCamera }
	for i, mote in motes do
		local t = ((now / GUIDE.period) + (i - 1) / GUIDE.motes) % 1
		local flat = start + direction * (t * GUIDE.length)
		local hit = workspace:Raycast(flat + Vector3.new(0, 60, 0), Vector3.new(0, -160, 0), params)
		local y = if hit then hit.Position.Y else flat.Y
		mote.Position = Vector3.new(flat.X, y + MOTE_LIFT, flat.Z)
		mote.Transparency = 1 - math.sin(t * math.pi) * 0.85 -- fades in and out along the run
	end
end

local function setVisible(start: Vector3?, toward: Vector3?)
	if start and toward then
		local flat = Vector3.new(toward.X - start.X, 0, toward.Z - start.Z)
		if flat.Magnitude > 1 then
			ensureMotes()
			origin, direction = start, flat.Unit
			if not connection then
				connection = RunService.RenderStepped:Connect(frame)
			end
			return
		end
	end
	origin = nil
	if connection then
		connection:Disconnect()
		connection = nil
		for _, mote in motes do
			mote.Transparency = 1
		end
	end
end

local function refresh()
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not (root and root:IsA("BasePart")) then
		targetId = nil
		setVisible(nil, nil)
		return
	end
	local x, z = root.Position.X, root.Position.Z
	local attuned = ZoneDiscovery.decode(player:GetAttribute("WaystonesUnlocked"))
	attuned.Hub = true
	targetId = (
		OpenWorld.nearest(stones, x, z, function(id)
			return not attuned[id]
				and Frontier.isOpen(Frontier.regionAt(sites[id].x, sites[id].z), Frontier.CURRENT_WEEK)
		end)
	)
	local homeId, homeDistance = OpenWorld.nearest(stones, x, z, function(id)
		return attuned[id] == true
	end)
	if targetId and homeId and homeDistance <= GUIDE.range then
		setVisible(stonePosition(homeId), stonePosition(targetId))
	else
		setVisible(nil, nil)
	end
end

local WayGuide = {}

-- The suggested stone's WaystoneId (nearest Overworld stone not yet attuned in an open region), or nil.
function WayGuide.target(): string?
	return targetId
end

function WayGuide.start()
	task.spawn(function()
		while true do
			refresh()
			task.wait(REFRESH)
		end
	end)
end

return WayGuide
