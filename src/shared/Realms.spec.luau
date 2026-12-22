--!strict
local CloudAtmosphereConfig = require(script.Parent.CloudAtmosphereConfig)
local Realms = require(script.Parent.Realms)

return function()
	for _, isle in Realms.ISLES do
		assert(isle.at.Magnitude + isle.radius < Realms.SKY_REACH, `{isle.id} leaves the reach`)
		assert(isle.y + 100 < Realms.SKY_TOP and isle.y > CloudAtmosphereConfig.CLOUD_TOP_Y + 200, `{isle.id} height`)
	end
	for i, lift in Realms.LIFTS do
		-- each lift ends over one isle: through its hole, or just off its rim
		local ends = false
		for _, isle in Realms.ISLES do
			local gap = (isle.at - lift.at).Magnitude
			local clear = if isle.hole then gap + lift.radius <= isle.hole else gap >= isle.radius + lift.radius
			if isle.y + Realms.HOVER_OVER == lift.hover then
				ends = ends or (clear and gap - lift.radius - isle.radius < 6)
			end
		end
		assert(ends, `lift {i} ends at no isle`)
		-- a ride from the ground reaches the hover, stays inside and gets there in half a minute
		local at = Vector3.new(lift.at.X + lift.radius * 0.9, lift.base + 3, lift.at.Y)
		local top, seconds = 0, 0
		while at.Y < lift.hover - 1 and seconds < 40 do
			assert(Realms.liftAt(at) == lift, `lift {i} lost its rider at y {at.Y}`)
			local v = Realms.ride(lift, at, Vector3.new(16, 0, 0)) -- walking outward all the way
			if at.Y > lift.hover - 12 then
				v = Vector3.new(0, v.Y, 0)
			end
			top = math.max(top, v.Y)
			at += v / 60
			seconds += 1 / 60
			if at.Y < lift.base + 20 then
				at = Vector3.new(lift.at.X + lift.radius * 0.9, at.Y, lift.at.Y)
			end
		end
		assert(seconds < 30, `lift {i} takes {seconds} s`)
		assert(
			math.abs(Realms.ride(lift, Vector3.new(lift.at.X, lift.hover, lift.at.Y), Vector3.zero).Y) < 1,
			`lift {i} does not hover`
		)
		assert(i > 1 or top >= CloudAtmosphereConfig.BREACH.fullSpeed, "the column is too slow for the full breach")
	end
	assert(Realms.liftAt(Vector3.new(0, 40, 0)) == nil, "the hub has no lift")

	assert(Realms.fallCap(3000, nil) == 220 and Realms.fallCap(100, nil) == 60, "fall with no ground found")
	assert(Realms.fallCap(100, 1) == 40 and Realms.fallCap(100, 399) == 220, "fall near the ground")

	local box = Realms.UNDERWORLD
	assert(Realms.underworldShare(box.centre) == 1, "inside")
	assert(Realms.underworldShare(box.centre + Vector3.new(0, box.size.Y, 0)) == 0, "outside")
	assert(box.centre.Y + box.size.Y / 2 < -300, "under y -300 the map and the weather count it as underground")
end
