--!strict
-- Grounds what swap_hub placed. The hub greybox was built for ground at y 0 and the terrain was later raised (1.8 to 2
-- in the market and yard, 4 in the forge quarter), and the frontier pylons and some waystones sat sunk in slopes.
-- Each kit model outside the Forge (swap_hub floors that one itself) moves up or down until no point of its base
-- floats: the centre and corners of its base are raycast to the ground and the model sinks EMBED below the lowest.
-- Parts that belong to a model (its sibling parts in a folder holding only it: stall goods, hidden prompt parts,
-- beacons, the brazier flame) move with it. The yard's dummies and fence, built for the same old ground, go up too.
-- On a steep slope that would bury a plinth on the uphill side, the model rises until SINK of it is buried there,
-- and a footing block of the plinth's own stone fills down to the ground on the low side (terrain fill is too coarse:
-- 4-stud voxels overshot by up to 2.4 and buried the plinth again). Footings are remade on every run.
-- Run once after swap_hub through Studio MCP execute_luau in Edit; returns what moved and by how much.

local KITS = {
	MarketStall_A = true,
	HayBale_A = true,
	WeaponRack_A = true,
	Trough_A = true,
	LightningRod_A = true,
	Brazier_A = true,
	NoticeBoard_A = true,
	Waystone_A = true,
	FrontierPylon_A = true,
	Tent_A = true,
}
local EMBED = 0.1
local SINK = { Waystone_A = 0.6, FrontierPylon_A = 1.5 } -- most of the bottom step (1 tall) or plinth (2 tall) buried
local PLINTH = { Waystone_A = "Cobble", FrontierPylon_A = "DarkStone" } -- the kit part a footing copies its look from
local FENCE_EMBED = 0.2 -- posts are driven in

local map = (workspace :: any).Map
local yard = map.SpawnHub.TrainingYard

type Unit = {
	label: string,
	move: { PVInstance },
	points: { Vector3 },
	embed: number,
	dy: number?,
	sink: number?,
	base: CFrame?, -- bottom centre of the model's box
	size: Vector3?,
}
local units: { Unit } = {}
local ignore: { Instance } = {}

-- the centre (unless it has no floor) and corners of a box's bottom face
local function basePoints(cf: CFrame, size: Vector3, centre: boolean): { Vector3 }
	local points = {}
	for _, o in { { 0.4, 0.4 }, { -0.4, 0.4 }, { 0.4, -0.4 }, { -0.4, -0.4 } } do
		table.insert(points, cf:PointToWorldSpace(Vector3.new(o[1] * size.X, -size.Y / 2, o[2] * size.Z)))
	end
	if centre then
		table.insert(points, cf:PointToWorldSpace(Vector3.new(0, -size.Y / 2, 0)))
	end
	return points
end

-- A plinth's whole rim, corners and edge middles, and its centre: the box is the plinth, so its edge is what shows a gap.
local function rimPoints(cf: CFrame, size: Vector3): { Vector3 }
	local points = {}
	for i = -1, 1 do
		for j = -1, 1 do
			table.insert(points, cf:PointToWorldSpace(Vector3.new(i * size.X / 2, -size.Y / 2, j * size.Z / 2)))
		end
	end
	return points
end

-- A tent is two canvas sheets with no floor between: what meets the ground is the canvas's two long bottom edges
-- (its stakes and poles reach past them), sampled at five points each.
local function canvasPoints(m: Model): { Vector3 }
	local canvas = m:FindFirstChild("Canvas") :: BasePart
	local s = canvas.Size
	local points = {}
	for _, t in { -0.5, -0.25, 0, 0.25, 0.5 } do
		for _, side in { 0.5, -0.5 } do
			local o = if s.X >= s.Z then Vector3.new(t * s.X, 0, side * s.Z) else Vector3.new(side * s.X, 0, t * s.Z)
			table.insert(points, canvas.CFrame:PointToWorldSpace(o - Vector3.new(0, s.Y / 2, 0)))
		end
	end
	return points
end

for _, d in map:GetDescendants() do
	if d:GetAttribute("Footing") then
		d:Destroy()
	end
end

for _, m in map:GetDescendants() do
	local kit = m:GetAttribute("KitAsset")
	if not (m:IsA("Model") and type(kit) == "string" and KITS[kit]) then
		continue
	end
	local parent = m.Parent :: Instance
	local kitsHere = 0
	for _, c in parent:GetChildren() do
		if c:GetAttribute("KitAsset") then
			kitsHere += 1
		end
	end
	local move: { PVInstance } = { m }
	if kitsHere == 1 then
		for _, c in parent:GetChildren() do
			if c:IsA("BasePart") then
				table.insert(move, c)
			end
		end
	end
	local cf, size = m:GetBoundingBox()
	table.insert(units, {
		label = `{kit}@{parent.Name}`,
		move = move,
		points = if kit == "Tent_A"
			then canvasPoints(m)
			elseif PLINTH[kit] then rimPoints(cf, size)
			else basePoints(cf, size, true),
		embed = EMBED,
		sink = SINK[kit],
		base = cf * CFrame.new(0, -size.Y / 2, 0),
		size = size,
	})
end

for _, d in yard:GetChildren() do
	if d:IsA("Model") and not d:GetAttribute("KitAsset") then
		local cf, size = d:GetBoundingBox()
		table.insert(
			units,
			{ label = `{d.Name}@TrainingYard`, move = { d }, points = basePoints(cf, size, true), embed = EMBED }
		)
	end
end
-- each post is grounded on its own (one was already raised); a rail rides with the post nearest its middle
local posts: { [BasePart]: Unit } = {}
local rails: { BasePart } = {}
for _, p in yard:GetChildren() do
	if p:IsA("BasePart") and p.Name == "FencePost" then
		local bottom = p.Position - Vector3.new(0, p.Size.Y / 2, 0)
		posts[p] = { label = "FencePost", move = { p }, points = { bottom }, embed = FENCE_EMBED }
		table.insert(units, posts[p])
	elseif p:IsA("BasePart") and p.Name == "FenceRail" then
		table.insert(rails, p)
		table.insert(ignore, p)
	end
end

-- rays pass through hidden and non-colliding parts and through everything that is about to move
for _, d in map:GetDescendants() do
	if d:IsA("BasePart") and (d.Transparency >= 0.9 or not d.CanCollide) then
		table.insert(ignore, d)
	end
end
for _, u in units do
	for _, inst in u.move do
		table.insert(ignore, inst)
	end
end
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.FilterDescendantsInstances = ignore
local terrainOnly = RaycastParams.new()
terrainOnly.FilterType = Enum.RaycastFilterType.Include
terrainOnly.FilterDescendantsInstances = { workspace.Terrain }

local log = {}
for _, u in units do
	local lo, hi = math.huge, -math.huge
	for _, p in u.points do
		local hit = workspace:Raycast(p + Vector3.new(0, 15, 0), Vector3.new(0, -60, 0), params) -- under roofs and boughs
		if hit then
			lo = math.min(lo, hit.Position.Y - p.Y)
		end
		-- how deep the base is buried is a terrain question: a part over a corner is a clash, not buried ground
		local soil = workspace:Raycast(p + Vector3.new(0, 15, 0), Vector3.new(0, -60, 0), terrainOnly)
		if soil then
			hi = math.max(hi, soil.Position.Y - p.Y)
		end
	end
	if lo == math.huge then
		table.insert(log, `{u.label} NO GROUND`)
		continue
	end
	local dy = lo - u.embed
	local base, size = u.base, u.size
	if u.sink and base and size and hi - dy > u.sink + 0.05 then
		dy = hi - u.sink
		local model = u.move[1]
		local kit = model:GetAttribute("KitAsset") :: string
		local look: BasePart? = nil
		for _, c in model:GetDescendants() do
			if c:IsA("BasePart") and (c.Name == PLINTH[kit] or c.Name:sub(-#PLINTH[kit] - 1) == "_" .. PLINTH[kit]) then
				look = c
			end
		end
		local top, bottom = base.Y + dy, base.Y + lo - 1
		local shows = top - (base.Y + lo)
		if shows < 0.25 then -- no gap to fill: a footing that thin would only lie flush with the grass
			u.dy = dy
			for _, inst in u.move do
				inst:PivotTo(inst:GetPivot() + Vector3.new(0, dy, 0))
			end
			table.insert(log, string.format("%s %+.2f (%d), no footing (%.2f)", u.label, dy, #u.move, shows))
			continue
		end
		local footing = Instance.new("Part")
		footing.Name = "Footing"
		footing:SetAttribute("Footing", true)
		footing.Anchored = true
		footing.Size = Vector3.new(size.X + 0.8, top - bottom, size.Z + 0.8) -- a 0.4 step out from the plinth
		footing.CFrame = base.Rotation + Vector3.new(base.X, (top + bottom) / 2, base.Z)
		if look then
			footing.Material, footing.MaterialVariant, footing.Color = look.Material, look.MaterialVariant, look.Color
		end
		footing.Parent = model.Parent
		table.insert(log, string.format("%s footing %.1f tall at the low side", u.label, shows))
	end
	u.dy = dy
	for _, inst in u.move do
		inst:PivotTo(inst:GetPivot() + Vector3.new(0, dy, 0))
	end
	if u.label ~= "FencePost" then
		table.insert(log, string.format("%s %+.2f (%d)", u.label, dy, #u.move))
	end
end
local postDys = {}
for _, u in posts do
	table.insert(postDys, string.format("%+.2f", u.dy or 0))
end
table.insert(log, "FencePost " .. table.concat(postDys, " "))
for _, r in rails do
	local nearest, gap = nil :: Unit?, math.huge
	for p, u in posts do
		local d = Vector2.new(p.Position.X - r.Position.X, p.Position.Z - r.Position.Z).Magnitude
		if d < gap then
			nearest, gap = u, d
		end
	end
	local dy = nearest and nearest.dy or 0
	r.Position += Vector3.new(0, dy, 0)
	table.insert(log, string.format("FenceRail %+.2f", dy))
end
return table.concat(log, "\n")
