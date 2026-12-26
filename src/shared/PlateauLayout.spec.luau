--!strict
-- Headless spec for the plateau table and height function (`lune run test`).
local Plateau = require(script.Parent.PlateauLayout)

local function height(x: number, z: number): number
	return (Plateau.apply(x, z, Plateau.FLOOR))
end

-- The steepest rise over run along a straight line, sampled every 4 studs.
local function steepest(ax: number, az: number, bx: number, bz: number): number
	local n = math.ceil(math.sqrt((bx - ax) ^ 2 + (bz - az) ^ 2) / 4)
	local worst, previous = 0, height(ax, az)
	for i = 1, n do
		local h = height(ax + (bx - ax) * i / n, az + (bz - az) * i / n)
		worst = math.max(worst, math.abs(h - previous) / (math.sqrt((bx - ax) ^ 2 + (bz - az) ^ 2) / n))
		previous = h
	end
	return worst
end

return function()
	for i = 2, #Plateau.WADI do
		local a, b = Plateau.WADI[i - 1], Plateau.WADI[i]
		assert(steepest(a.X, a.Z, b.X, b.Z) <= 0.35, `the river bed is walkable on leg {i - 1}`)
	end
	for i, scarp in Plateau.SCARPS do
		local x = scarp.line[1].X
		for j = 2, #scarp.line do -- the line's x at the pass
			local a, b = scarp.line[j - 1], scarp.line[j]
			if scarp.passZ > a.Y and scarp.passZ <= b.Y then
				x = a.X + (b.X - a.X) * (scarp.passZ - a.Y) / (b.Y - a.Y)
			end
		end
		assert(steepest(x - 120, scarp.passZ, x + 120, scarp.passZ) <= 0.35, `pass {i} is walkable`)
	end
	assert(steepest(2230, -500, 2460, -500) > 2, "away from its pass a scarp is a cliff")

	local height0, water = Plateau.apply(Plateau.OASIS.X, Plateau.OASIS.Y, 300)
	assert(water and water > height0, "the oasis holds water")

	-- the pool: water lies over its floor, it is longer than wide and no circle, and nothing that grows stands in it
	local function reach(angle: number): number
		local d = 0
		while
			d < 120
			and Plateau.pool(Plateau.OASIS.X + math.cos(angle) * d, Plateau.OASIS.Y + math.sin(angle) * d) < 1
		do
			d += 1
		end
		return d
	end
	local long = math.atan2(Plateau.POOL_AXIS.Y, Plateau.POOL_AXIS.X)
	assert(
		reach(long) + reach(long + math.pi) > 1.2 * (reach(long + math.pi / 2) + reach(long - math.pi / 2)),
		"long pool"
	)
	for x = -90, 90, 6 do
		for z = -90, 90, 6 do
			local h, level = Plateau.apply(Plateau.OASIS.X + x, Plateau.OASIS.Y + z, 300)
			assert(not level or level >= h - 1.01, `water over ground at {x}, {z}`)
		end
	end
	for i, palm in Plateau.PALMS do
		assert(Plateau.pool(Plateau.OASIS.X + palm[1], Plateau.OASIS.Y + palm[2]) > 1.05, `palm {i} is dry`)
		assert(palm[3] <= 34, `palm {i} height`)
	end
	for i, herb in Plateau.HERBS do
		for k = 0, 15 do
			local at = herb.at + Vector2.new(math.cos(k * math.pi / 8), math.sin(k * math.pi / 8)) * herb.radius
			assert(Plateau.pool(at.X, at.Y) > 1, `herb spot {i} is dry`)
		end
	end

	-- the needle's top is seen from Ashford past the rocks at the mouth
	local ashford, needle = Plateau.ROAD_FROM, Plateau.MESA
	for s = 0.05, 0.8, 0.005 do
		local at = ashford:Lerp(needle, s)
		assert(height(at.X, at.Y) < 77 + (Plateau.MESA_Y - 77) * s, `the needle is hidden at {at.X}, {at.Y}`)
	end

	-- no straight step at the two ends of its box: 4 studs apart the ground differs by no more than a slope
	for _, edge in { 1870, 1950, 3500, 3580 } do
		for z = -1700, 1700, 4 do
			local west = (Plateau.apply(edge - 2, z, 41.5))
			local east = (Plateau.apply(edge + 2, z, 41.5))
			assert(math.abs(east - west) <= 2, `a step of {east - west} at {edge}, {z}`)
		end
	end

	-- outside its box the old ground comes back untouched
	for x = -4000, 4000, 250 do
		for z = -4000, 4000, 250 do
			if x <= 1870 or x >= 3580 or math.abs(z) > 1700 then
				local h, pool, mine = Plateau.apply(x, z, 41.5)
				assert(h == 41.5 and pool == nil and not mine, `untouched at {x}, {z}`)
			end
		end
	end

	for i, rock in Plateau.ROCKS do
		assert(Plateau.weight(rock.at.X, rock.at.Y) > 0.9, `rock {i} is on the plateau`)
		local dir = (Plateau.WAY_TO - rock.at).Unit
		local worst, previous = 0, height(rock.at.X, rock.at.Y)
		for d = 4, rock.r * 0.5 + (rock.y - Plateau.FLOOR) / Plateau.WAY_SLOPE, 4 do
			local at = rock.at + dir * d
			local h = height(at.X, at.Y)
			-- ground rising again past the rock itself is another rock ahead: the walker is down by then
			if d > rock.r * 1.5 + 12 and h - previous > 3 then
				break
			end
			worst, previous = math.max(worst, math.abs(h - previous) / 4), h
		end
		assert(worst <= 1.2, `rock {i} way down steepness {worst}`)
		local w = Plateau.weight(rock.at.X, rock.at.Y) -- the plateau fades in at its edge
		assert(
			height(rock.at.X, rock.at.Y) >= Plateau.FLOOR + (rock.y - Plateau.FLOOR) * w - 0.01,
			`rock {i} keeps its top: no other way down cuts it`
		)
	end

	-- the mark between the arch and the oasis: its top is seen from both, over the ground
	local tree = Vector2.new(0, 0)
	for _, landmark in Plateau.LANDMARKS do
		if landmark.id == "DeadTree" then
			tree = landmark.at
		end
	end
	for _, from in { Vector2.new(2420, 280), Vector2.new(2850, 20) } do
		local eye, top = height(from.X, from.Y) + 5, height(tree.X, tree.Y) + 28
		for s = 0.05, 0.95, 0.025 do
			local at = from:Lerp(tree, s)
			assert(height(at.X, at.Y) < eye + (top - eye) * s, `the dead tree is hidden from {from}`)
		end
	end

	for i = 2, #Plateau.LANDMARKS do
		local a, b = Plateau.LANDMARKS[i - 1], Plateau.LANDMARKS[i]
		assert((a.at - b.at).Magnitude <= 23 * 60, `{a.id} to {b.id} is at most a minute`)
	end
	for _, landmark in Plateau.LANDMARKS do
		assert(Plateau.weight(landmark.at.X, landmark.at.Y) > 0.9, `{landmark.id} is on the plateau`)
	end

	local a, b, c = Plateau.SEA_STACKS[1], Plateau.SEA_STACKS[2], Plateau.SEA_STACKS[3]
	for _, stack in Plateau.SEA_STACKS do
		assert(stack.at.X >= 3440 and stack.at.X <= 3920, "a sea stack stands in the shore band")
	end
	assert(a.over ~= b.over and b.over ~= c.over and a.over ~= c.over, "unlike heights")
	local ab, ac = b.at - a.at, c.at - a.at
	assert(math.abs(ab.X * ac.Y - ab.Y * ac.X) > 5000, "the sea stacks are not in one row")
end
