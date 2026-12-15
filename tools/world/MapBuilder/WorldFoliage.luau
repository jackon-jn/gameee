--!strict
-- Overworld foliage: clustered AevKit trees, rocks, bushes and tufts, placed from seeded noise (same result every
-- run), denser in forests (the SW forest around the well), never on roads, pads, water, steep ground or the hub.
-- One Model per 512 stud cell (Atomic streaming, SLIM level of detail), so distant clusters stream as one unit.
--   WorldFoliage "clear"          -- empties Workspace.Map.OpenWorld.FoliageClusters
--   WorldFoliage "rows a b"       -- cell rows a..b of 24 (north to south)
local CELL = 512
local CELLS = 24
local TREE_STRIDE = 48
local SMALL_STRIDE = 64

local TREES = { "OakA", "OakB", "OakC", "PineA", "BirchA" }
local PINES = { "PineA", "PineA", "OakB", "BirchA" }
local ROCKS = { "RockA", "RockB", "RockC" }
local BUSHES = { "BushA", "BushB" }

local function pick(list: { string }, rng: Random): string
	return list[rng:NextInteger(1, #list)]
end

return function(Kit: any, mode: string, a: number?, b: number?): string
	local H = require(script.Parent.WorldHeight)(Kit)
	local W = Kit.shared("WorldLayout")
	local area = Kit.area("OpenWorld", "jackon-jn")
	local root = Kit.folder(area, "FoliageClusters")
	Kit.folder(area, "POIs")
	Kit.folder(area, "BackgroundVista")
	if mode == "clear" then
		Kit.clear(root)
		return "foliage cleared"
	end

	local kit = game:GetService("ServerStorage"):WaitForChild("AevKit")
	local function place(parent: Model, name: string, x: number, y: number, z: number, scale: number, rng: Random)
		local src = kit:FindFirstChild(name)
		assert(src and src:IsA("Model"), `WorldFoliage: no AevKit model {name}`)
		local m = src:Clone()
		m:ScaleTo(scale)
		m:PivotTo(CFrame.new(x, y - 0.2 * scale, z) * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0))
		m.Parent = parent
	end

	-- Flat enough, dry, not hub / pad / road / the Golem's road, below the snow line.
	local function ok(x: number, z: number, margin: number): (boolean, number)
		if math.abs(x) > W.HALF - 80 or math.abs(z) > W.HALF - 80 or H.blocked(x, z, margin) then
			return false, 0
		end
		local h, liq = H.sample(x, z)
		if liq > h - 0.5 or h > 280 or H.circuitDistance(x, z) < 30 then
			return false, 0
		end
		local hx = H.sample(x + 8, z)
		local hz = H.sample(x, z + 8)
		if math.abs(hx - h) > 5 or math.abs(hz - h) > 5 then
			return false, 0
		end
		return true, h
	end

	assert(mode == "rows" and a and b, "WorldFoliage: mode clear | rows a b")
	local trees, rocks, bushes, tufts, instances = 0, 0, 0, 0, 0
	for row = math.max(a, 1), math.min(b, CELLS) do
		for col = 1, CELLS do
			local x0, z0 = -W.HALF + (col - 1) * CELL, -W.HALF + (row - 1) * CELL
			local rng = Random.new(row * 1009 + col * 31 + 7)
			local cluster = Instance.new("Model")
			cluster.Name = `Cluster_{col}_{row}`
			cluster.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
			pcall(function()
				cluster.LevelOfDetail = Enum.ModelLevelOfDetail.SLIM
			end)
			for ix = 0, CELL // TREE_STRIDE - 1 do
				for iz = 0, CELL // TREE_STRIDE - 1 do
					local x = x0 + ix * TREE_STRIDE + rng:NextNumber(0, TREE_STRIDE)
					local z = z0 + iz * TREE_STRIDE + rng:NextNumber(0, TREE_STRIDE)
					local forest = H.forest(x, z)
					if rng:NextNumber() < 0.012 + 0.13 * forest then
						local fine, h = ok(x, z, 14)
						if fine then
							local scale = if forest > 0.5 then rng:NextNumber(1.5, 2.4) else rng:NextNumber(1.1, 1.8)
							place(
								cluster,
								pick(if forest > 0.5 and rng:NextNumber() < 0.5 then PINES else TREES, rng),
								x,
								h,
								z,
								scale,
								rng
							)
							trees += 1
						end
					end
				end
			end
			for ix = 0, CELL // SMALL_STRIDE - 1 do
				for iz = 0, CELL // SMALL_STRIDE - 1 do
					local x = x0 + ix * SMALL_STRIDE + rng:NextNumber(0, SMALL_STRIDE)
					local z = z0 + iz * SMALL_STRIDE + rng:NextNumber(0, SMALL_STRIDE)
					local forest = H.forest(x, z)
					local r = rng:NextNumber()
					if r < 0.03 then
						local fine, h = ok(x, z, 6)
						if fine then
							place(cluster, pick(ROCKS, rng), x, h, z, rng:NextNumber(1.2, 3.2), rng)
							rocks += 1
						end
					elseif r < 0.03 + 0.03 + 0.04 * forest then
						local fine, h = ok(x, z, 6)
						if fine then
							place(cluster, pick(BUSHES, rng), x, h, z, rng:NextNumber(1.2, 2), rng)
							bushes += 1
						end
					elseif r < 0.1 + 0.07 * forest + 0.04 then
						local fine, h = ok(x, z, 4)
						if fine then
							place(cluster, "GrassTuft", x, h, z, rng:NextNumber(1.5, 3), rng)
							tufts += 1
						end
					end
				end
			end
			local n = #cluster:GetDescendants()
			if n > 0 then
				instances += n + 1
				cluster.Parent = root
			else
				cluster:Destroy()
			end
			task.wait()
		end
	end
	return `rows {a}-{b}: {trees} trees, {rocks} rocks, {bushes} bushes, {tufts} tufts, {instances} instances`
end
