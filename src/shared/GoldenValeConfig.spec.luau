--!strict
-- Headless spec for GoldenValeConfig (`lune run test`).
local GoldenValeConfig = require(script.Parent.GoldenValeConfig)
local WorldLayout = require(script.Parent.WorldLayout)

return function()
	local V = GoldenValeConfig
	local function lift(x: number, z: number): number
		return V.lift(x, z, WorldLayout)
	end

	-- every road point, pad edge and Golem post keeps its old ground
	for _, road in WorldLayout.ROADS do
		for i = 1, #road.points - 1 do
			for k = 0, 40 do
				local p = road.points[i]:Lerp(road.points[i + 1], k / 40)
				assert(lift(p.X, p.Y) == 0, `a road is lifted at {p.X}, {p.Y}`)
			end
		end
	end
	for _, pad in WorldLayout.PADS do
		for k = 0, 35 do
			local a = k * math.pi / 18
			local x, z = pad.c.X + math.cos(a) * pad.r, pad.c.Y + math.sin(a) * pad.r
			assert(lift(x, z) == 0, `pad {pad.id} is lifted`)
		end
	end

	-- the Golem walks its circuit through anything: flat ground, and nothing of ours within its 30 studs
	local circuit = WorldLayout.GOLEM.circuit
	for i, from in circuit do
		local to = circuit[i % #circuit + 1]
		for k = 0, 200 do
			local p = from:Lerp(to, k / 200)
			assert(lift(p.X, p.Y) == 0, `the Golem's path is lifted at {p.X}, {p.Y}`)
			for _, prop in V.PROPS do
				local gap = (Vector2.new(prop.x, prop.z) - p).Magnitude
				assert(gap > 30, `{prop.asset} at {prop.x}, {prop.z} stands in the Golem's path`)
			end
			for _, house in V.HOUSES do
				local dx = math.max(math.abs(house.x - p.X) - house.w / 2, 0)
				local dz = math.max(math.abs(house.z - p.Y) - house.d / 2, 0)
				assert(dx * dx + dz * dz > 900, `the house at {house.x}, {house.z} stands in the Golem's path`)
			end
		end
	end

	-- slopes stay runnable (25 degrees is 0.466) and the hills really rise
	local top, steep = 0, 0
	for x = -1500, -700, 8 do
		for z = -420, 860, 8 do
			local h = lift(x, z)
			local dx, dz = lift(x + 4, z) - h, lift(x, z + 4) - h
			top = math.max(top, h)
			steep = math.max(steep, math.sqrt(dx * dx + dz * dz) / 4)
		end
	end
	assert(steep < 0.47, `the steepest hill slope is {steep}`)
	assert(top > 25 and top < 60, `the highest hill is {top}`)
	assert(lift(0, 0) == 0 and lift(-560, 0) == 0, "the hub is untouched")

	for _, mill in V.WINDMILLS do
		assert(lift(mill.x, mill.z) > 17, `the windmill at {mill.x}, {mill.z} stands on a hill`)
	end
	-- the foot rocks are the biggest: 1.35 times `rock`, up to 8% more (GoldenVale.luau)
	assert(V.ARCH.half * 2 - V.ARCH.rock * 1.35 * 1.08 >= 40, "the arch leaves the 20-stud road and a rider room")
	assert(#V.WINDMILLS > 0 and V.LEAVES.runRate + V.LEAVES.rate <= 40, "leaf rate stays light")
end
