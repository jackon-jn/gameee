--!strict
-- What a hunter follows (docs/MVP-SPEC.md, "The hunt"): anything tagged HuntSign with the attributes Site (a beacon site's
-- id) and Order (1 nearest the hub, up to ChronicleHunt.SIGNS). Where the map has none yet, this puts plain ones at
-- ChronicleHunt's spots: the beast's prints, or the cart it broke. They stand all the time, hunted or not.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Rules = require(ReplicatedStorage.Shared.ChronicleHunt)
local WorldLayout = require(ReplicatedStorage.Shared.WorldLayout)

local TAG = "HuntSign"
local MUD = Color3.fromRGB(46, 38, 31)
local OAK = Color3.fromRGB(98, 74, 50)
local OLD_OAK = Color3.fromRGB(74, 58, 43)
local SACK = Color3.fromRGB(150, 128, 92)

export type Sign = { order: number, at: Vector3, look: string? }

local HuntSigns = {}

-- The signs of one site, in no order.
function HuntSigns.of(site: string): { Sign }
	local signs: { Sign } = {}
	for _, inst in CollectionService:GetTagged(TAG) do
		local order, look = inst:GetAttribute("Order"), inst:GetAttribute("Look")
		if inst:IsA("PVInstance") and inst:GetAttribute("Site") == site and type(order) == "number" then
			table.insert(signs, {
				order = order,
				at = inst:GetPivot().Position,
				look = if type(look) == "string" then look else nil,
			})
		end
	end
	return signs
end

-- The bare ground at x, z, turned so that -Z runs along `way` and +Y stands on the slope.
local function ground(at: Vector2, way: Vector2): CFrame?
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { workspace.Terrain }
	params.IgnoreWater = true
	local hit = workspace:Raycast(Vector3.new(at.X, 1400, at.Y), Vector3.new(0, -1600, 0), params)
	if not hit then
		return nil
	end
	local level = Vector3.new(way.X, 0, way.Y)
	return CFrame.lookAlong(hit.Position, level - hit.Normal * level:Dot(hit.Normal), hit.Normal)
end

-- Terrain grass grows taller than a print is deep and hides it, so the ground under a foot is mud.
local function trample(foot: CFrame)
	local centre, reach = (foot * CFrame.new(0, 0, -1)).Position, Vector3.new(3, 4, 3)
	local region = Region3.new(centre - reach, centre + reach):ExpandToGrid(4)
	for _, material in { Enum.Material.Grass, Enum.Material.LeafyGrass } do
		workspace.Terrain:ReplaceMaterial(region, 4, material, Enum.Material.Mud)
	end
end

local function part(parent: Instance, size: Vector3, at: CFrame, color: Color3, material: Enum.Material): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.Size = size
	p.CFrame = at
	p.Color = color
	p.Material = material
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

-- Four prints, left and right in turn: a pad and three claws, each on its own bit of ground.
local function tracks(model: Model, at: Vector2, way: Vector2)
	local across = Vector2.new(-way.Y, way.X)
	for i = 0, 3 do
		local foot = ground(at + way * (i * 7 - 10) + across * (if i % 2 == 0 then 2.4 else -2.4), way)
		if foot then
			trample(foot)
			local prints = {
				{ size = Vector3.new(2.6, 0.14, 2.4), at = foot },
				{ size = Vector3.new(0.5, 0.14, 1.9), at = foot * CFrame.new(0, 0, -2.3) },
				{ size = Vector3.new(0.5, 0.14, 1.7), at = foot * CFrame.new(-1.2, 0, -2) * CFrame.Angles(0, 0.4, 0) },
				{ size = Vector3.new(0.5, 0.14, 1.7), at = foot * CFrame.new(1.2, 0, -2) * CFrame.Angles(0, -0.4, 0) },
			}
			for _, print in prints do
				local mark = part(model, print.size, print.at, MUD, Enum.Material.Mud)
				mark.CanCollide = false
				mark.CanTouch = false
				mark.CanQuery = false
				mark.CastShadow = false
			end
		end
	end
end

-- A cart on its side of the road: the bed down at one corner, a wheel still on, one lying off, the load spilt.
local function cart(model: Model, base: CFrame)
	local bed = base * CFrame.new(0, 1.5, 0) * CFrame.Angles(0.1, 0.5, 0.26)
	local wood = Enum.Material.WoodPlanks
	part(model, Vector3.new(4.6, 0.4, 7.4), bed, OAK, wood)
	part(model, Vector3.new(0.3, 1.5, 7.4), bed * CFrame.new(-2.2, 0.9, 0), OLD_OAK, wood)
	part(model, Vector3.new(0.3, 1.5, 3.1), bed * CFrame.new(2.2, 0.9, 2.1), OLD_OAK, wood)
	part(model, Vector3.new(4.6, 1.5, 0.3), bed * CFrame.new(0, 0.9, 3.6), OLD_OAK, wood)
	part(model, Vector3.new(0.35, 0.35, 4.2), bed * CFrame.new(-1.4, -0.1, -5.6), OLD_OAK, Enum.Material.Wood)
	part(model, Vector3.new(0.35, 0.35, 1.7), bed * CFrame.new(1.4, -0.1, -4.4), OLD_OAK, Enum.Material.Wood)
	local on = part(model, Vector3.new(0.45, 3.6, 3.6), bed * CFrame.new(-2.7, 0, 1.4), OLD_OAK, Enum.Material.Wood)
	on.Shape = Enum.PartType.Cylinder
	local off = base * CFrame.new(5.4, 0.35, -2.6) * CFrame.Angles(0, 0.7, math.pi / 2 - 0.08)
	part(model, Vector3.new(0.45, 3.6, 3.6), off, OLD_OAK, Enum.Material.Wood).Shape = Enum.PartType.Cylinder
	part(
		model,
		Vector3.new(1.7, 1.1, 2.4),
		base * CFrame.new(3.6, 0.5, 2.8) * CFrame.Angles(0, 1.1, 0),
		SACK,
		Enum.Material.Fabric
	)
	part(
		model,
		Vector3.new(1.6, 1, 2.2),
		base * CFrame.new(4.9, 0.45, 4.4) * CFrame.Angles(0, 0.2, 0),
		SACK,
		Enum.Material.Fabric
	)
end

function HuntSigns.build()
	local folder = Instance.new("Folder")
	folder.Name = "HuntSigns"
	for _, site in WorldLayout.WILD_SITES do
		local hunted = Rules.SITES[site.id]
		if not hunted then
			continue
		end
		local placed: { [number]: boolean } = {}
		for _, sign in HuntSigns.of(site.id) do
			placed[sign.order] = true
		end
		for order, sign in hunted.signs do
			if placed[order] then
				continue
			end
			local onward = hunted.signs[order + 1]
			local way = ((if onward then onward.at else site.at) - sign.at).Unit
			local base = ground(sign.at, way)
			if not base then
				warn(`[Journal] hunt sign {order} of {site.id} has no ground under it`)
				continue
			end
			local model = Instance.new("Model")
			model.Name = `{site.id}{order}`
			if sign.look == "Cart" then
				cart(model, base)
			else
				tracks(model, sign.at, way)
			end
			model.WorldPivot = base
			model:SetAttribute("Site", site.id)
			model:SetAttribute("Order", order)
			model:SetAttribute("Look", sign.look)
			model:AddTag(TAG)
			model.Parent = folder
		end
	end
	folder.Parent = workspace
end

return HuntSigns
