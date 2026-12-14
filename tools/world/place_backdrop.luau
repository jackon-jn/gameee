--!strict
-- Places the far backdrop from ServerStorage.GameeeKit into Map.Wilds.Backdrop: a ring of Mountain_A-E about 2000
-- studs from the play area's middle, and Ridge_A/B closer in where the terrain horizon is low (the north side).
-- Scenery only: no collision, queries, touch or shadows, and Persistent so streaming (target radius 1024) never
-- drops it. Also sets the static kit landmarks (bridge, statues, rune isles) to SLIM. Run once through Studio MCP
-- execute_luau in Edit.

local KIT = game:GetService("ServerStorage"):WaitForChild("GameeeKit")
local wilds = (workspace :: any).Map.Wilds
assert(not wilds:FindFirstChild("Backdrop"), "backdrop already placed")

local MIDDLE = Vector3.new(72, 0, -264) -- middle of the Wilds boundary walls
local MOUNTAINS = { "Mountain_A", "Mountain_B", "Mountain_C", "Mountain_D", "Mountain_E" }
local rng = Random.new(1084)

local folder = Instance.new("Folder")
folder.Name = "Backdrop"

local function place(name: string, angle: number, radius: number, y: number, scale: number, yaw: number)
	local m = (KIT:FindFirstChild(name) :: Model):Clone()
	m:SetAttribute("KitAsset", name)
	if scale ~= 1 then
		m:ScaleTo(scale)
	end
	local at = MIDDLE + Vector3.new(math.sin(angle) * radius, y, -math.cos(angle) * radius)
	m:PivotTo(CFrame.new(at) * CFrame.Angles(0, yaw, 0))
	for _, p in m:GetDescendants() do
		if p:IsA("BasePart") then
			p.CanCollide = false
			p.CanQuery = false
			p.CanTouch = false
			p.CastShadow = false
		end
	end
	m.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	m.Parent = folder
end

-- Far ring: 12 mountains, angle 0 is north (-Z).
for i = 0, 11 do
	local angle = math.rad(i * 30 + rng:NextNumber(-8, 8))
	place(
		MOUNTAINS[i % #MOUNTAINS + 1],
		angle,
		rng:NextNumber(1900, 2300),
		-80,
		rng:NextNumber(1.0, 1.35),
		rng:NextNumber(0, 2 * math.pi)
	)
end

-- Near ridges on the low north horizon, long side facing the play area.
for _, deg in { -40, 0, 40 } do
	local angle = math.rad(deg)
	place(if deg == 0 then "Ridge_A" else "Ridge_B", angle, 1350, -40, 1, -angle)
end

folder.Parent = wilds

-- Static kit landmarks (no lights, no NightGlow) get SLIM stand-ins when streamed out.
local CS = game:GetService("CollectionService")
for _, d in (workspace :: any).Map:GetDescendants() do
	local k = d:GetAttribute("KitAsset")
	if d:IsA("Model") and (k == "Bridge_A" or k == "Statue_A" or k == "FloatIsle_B") then
		local static = true
		for _, c in d:GetDescendants() do
			if c:IsA("Light") or CS:HasTag(c, "NightGlow") then
				static = false
			end
		end
		if static then
			d.LevelOfDetail = Enum.ModelLevelOfDetail.SLIM
		end
	end
end
game:GetService("ChangeHistoryService"):SetWaypoint("Place far backdrop")
return string.format("backdrop pieces %d", #folder:GetChildren())
