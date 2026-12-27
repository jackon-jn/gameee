--!strict
-- Closed loops run on the ground (Running Fire): when a path meets itself, and what lies inside. Height is ignored.
local Loop = {}

local FLAT = Vector3.new(1, 0, 1)

local function near(a: Vector3, b: Vector3, p: Vector3): number
	a, b, p = a * FLAT, b * FLAT, p * FLAT
	local ab = b - a
	local k = if ab.Magnitude > 0.01 then math.clamp((p - a):Dot(ab) / ab:Dot(ab), 0, 1) else 0
	return (a + ab * k - p).Magnitude
end
Loop.near = near

-- A flat direction turned towards another by at most `most` radians.
function Loop.turn(from: Vector3, to: Vector3, most: number): Vector3
	local angle = math.atan2(from:Cross(to).Y, from:Dot(to))
	return CFrame.Angles(0, math.clamp(angle, -most, most), 0):VectorToWorldSpace(from)
end

-- The last point of the path touches an older stretch: returns the loop, without the tail before it. `skip`: the
-- newest stretches, which always touch.
function Loop.closed(points: { Vector3 }, reach: number, skip: number): { Vector3 }?
	local last = points[#points]
	for i = 1, #points - skip - 1 do
		if near(points[i], points[i + 1], last) <= reach then
			return table.move(points, i + 1, #points, 1, {})
		end
	end
	return nil
end

function Loop.inside(points: { Vector3 }, p: Vector3): boolean
	local inside = false
	local b = points[#points]
	for _, a in points do
		if (a.Z > p.Z) ~= (b.Z > p.Z) and p.X < (b.X - a.X) * (p.Z - a.Z) / (b.Z - a.Z) + a.X then
			inside = not inside
		end
		b = a
	end
	return inside
end

-- Middle and length around.
function Loop.measure(points: { Vector3 }): (Vector3, number)
	local sum, around = Vector3.zero, 0
	local b = points[#points]
	for _, a in points do
		sum += a
		around += ((a - b) * FLAT).Magnitude
		b = a
	end
	return sum / #points, around
end

return Loop
