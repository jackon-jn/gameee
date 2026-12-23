--!strict
-- Sculpts the sky's cumulus clouds into ReplicatedStorage.SkyKit: heaps of balls joined into one mesh each, white on
-- top, periwinkle underneath, with a flat base. The client (CloudAtmosphereController) clones them; nothing is placed
-- in the world. Run in Edit; a rerun replaces the kit.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local WHITE = Color3.fromRGB(255, 253, 248)
local SHADE = Color3.fromRGB(176, 188, 232)
local SHAPES = 4
local BALLS = 15

local function ball(parent: Instance, size: number, at: Vector3, color: Color3): Part
	local p = Instance.new("Part")
	p.Shape = Enum.PartType.Ball
	p.Size = Vector3.one * size
	p.Position = at
	p.Color = color
	p.Material = Enum.Material.SmoothPlastic
	p.Anchored = true
	p.Parent = parent
	return p
end

return function(_Kit: any): string
	local kit = Instance.new("Folder")
	kit.Name = "SkyKit"
	local bench = Instance.new("Folder") -- unions need their parts in the DataModel
	bench.Name = "SkyCloudsBench"
	bench.Parent = game:GetService("ServerStorage")
	local out = {}
	for shape = 1, SHAPES do
		local rng = Random.new(100 + shape)
		local parts: { BasePart } = {}
		local peak = rng:NextNumber(-0.35, 0.35) -- where the tallest tower stands
		for i = 1, BALLS do
			local t = (i - 0.5) / BALLS * 2 - 1
			local swell = math.max(0.25, 1 - math.abs(t - peak) ^ 1.3)
			local size = 14 + 24 * swell * rng:NextNumber(0.75, 1.1)
			local at = Vector3.new(t * 46, size * 0.22 + swell * rng:NextNumber(2, 20), rng:NextNumber(-11, 11))
			table.insert(parts, ball(bench, size, at, WHITE))
			-- a darker twin, lower: only its underside shows
			if i % 2 == 0 then
				table.insert(parts, ball(bench, size * 1.02, at - Vector3.new(0, size * 0.2, 0), SHADE))
			end
		end
		local first = table.remove(parts, 1) :: BasePart
		local heap = first:UnionAsync(parts, Enum.CollisionFidelity.Box, Enum.RenderFidelity.Performance)
		heap.Parent = bench
		local floor = Instance.new("Part")
		floor.Size = Vector3.new(200, 40, 120)
		floor.Position = Vector3.new(0, -24, 0)
		floor.Color = SHADE
		floor.Anchored = true
		floor.Parent = bench
		local cloud = heap:SubtractAsync({ floor }, Enum.CollisionFidelity.Box, Enum.RenderFidelity.Performance)
		cloud.Name = `Cumulus{shape}`
		cloud.UsePartColor = false
		cloud.SmoothingAngle = 60
		cloud.Anchored = true
		cloud.CanCollide, cloud.CanQuery, cloud.CanTouch, cloud.CastShadow = false, false, false, false
		cloud.Parent = kit
		table.insert(out, `{cloud.Name} {(cloud :: any).TriangleCount} tris`)
	end
	bench:Destroy()
	local old = ReplicatedStorage:FindFirstChild("SkyKit")
	if old then
		old:Destroy()
	end
	kit.Parent = ReplicatedStorage
	return table.concat(out, ", ")
end
