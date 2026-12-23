--!strict
local CloudAtmosphereConfig = require(script.Parent.CloudAtmosphereConfig)
local Realms = require(script.Parent.Realms)

local GRAVITY = 196.2

return function()
	for _, isle in Realms.ISLES do
		assert(isle.at.Magnitude + isle.radius < Realms.SKY_REACH, `{isle.id} leaves the reach`)
		assert(isle.y + 100 < Realms.SKY_TOP and isle.y > CloudAtmosphereConfig.CLOUD_TOP_Y + 200, `{isle.id} height`)
	end
	for i, lift in Realms.LIFTS do
		-- each lift ends over one isle: through its hole, or just off its rim
		local over: Realms.Isle? = nil
		for _, isle in Realms.ISLES do
			local gap = (isle.at - lift.at).Magnitude
			local clear = if isle.hole then gap + lift.radius <= isle.hole else gap >= isle.radius + lift.radius
			if isle.y + Realms.HOVER_OVER == lift.hover then
				if clear and gap - lift.radius - isle.radius < 6 then
					over = isle
				end
			end
		end
		assert(over, `lift {i} ends at no isle`)
		-- a ride from the ground reaches the hover, stays inside and gets there in half a minute
		local at = Vector3.new(lift.at.X + lift.radius * 0.9, lift.base + 3, lift.at.Y)
		local top, seconds = 0, 0
		while at.Y < lift.hover - 1 and seconds < 40 do
			assert(Realms.liftAt(at) == lift, `lift {i} lost its rider at y {at.Y}`)
			local v = Realms.ride(lift, at, Vector3.new(16, 0, 0), 0) -- walking outward all the way
			if at.Y > lift.hover - 2 then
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
			math.abs(Realms.ride(lift, Vector3.new(lift.at.X, lift.hover, lift.at.Y), Vector3.zero, 0).Y) < 1,
			`lift {i} does not hover`
		)
		assert(i > 1 or top >= CloudAtmosphereConfig.BREACH.fullSpeed, "the column is too slow for the full breach")
	end
	-- a rider who holds forward the whole way up still lands on the isle, not under it
	for i, lift in Realms.LIFTS do
		local isle = Realms.ISLES[if i == 1 then 1 else 3]
		local way = if isle.hole then Vector2.xAxis else (isle.at - lift.at).Unit
		local walk = Vector3.new(way.X, 0, way.Y) * 16
		for _, hz in { 60, 30, 20 } do -- the client writes the speed once a frame and gravity pulls until the next
			local at = Vector3.new(lift.at.X, lift.hover - 40, lift.at.Y) + walk.Unit * lift.radius * 0.7
			local fall = GRAVITY / hz
			local v = Vector3.zero
			local function onIsle(): boolean
				local d = (Vector2.new(at.X, at.Z) - isle.at).Magnitude
				return if isle.hole then d >= isle.hole else d <= isle.radius
			end
			for _ = 1, hz * 10 do
				if onIsle() then
					break
				end
				local riding = Realms.liftAt(at)
				if riding then
					v = Realms.ride(riding, at, walk, fall / 2)
				end
				at += (v - Vector3.yAxis * fall / 2) / hz
				v = Vector3.new(walk.X, v.Y - fall, walk.Z)
			end
			assert(onIsle() and at.Y - 3 > isle.y, `lift {i} at {hz} FPS leaves its rider under the isle ({at.Y - 3})`)
		end
	end
	for _, chest in Realms.CHESTS do
		assert(chest.gold > 0 and chest.gold <= 200, `{chest.id} gold in range`)
	end
	assert(Realms.liftAt(Vector3.new(0, 40, 0)) == nil, "the hub has no lift")

	assert(Realms.fallCap(3000, nil) == 300 and Realms.fallCap(100, nil) == 60, "fall with no ground found")
	assert(Realms.fallCap(100, 1) == 40 and Realms.fallCap(100, 399) == 300, "fall near the ground")

	for _, isle in Realms.ISLES do
		local top = Vector3.new(isle.at.X, isle.y, isle.at.Y)
		assert(Realms.wards(top), `{isle.id} is warded`)
		for _, side in { Vector3.xAxis, -Vector3.xAxis, Vector3.zAxis, -Vector3.zAxis } do
			assert(Realms.halcyonShare(top + side * isle.radius) == 1, `{isle.id} is in the warm light`)
		end
	end
	assert(Realms.wards(Vector3.new(400, 30, -700)), "the foot of the column is warded")
	assert(not Realms.wards(Vector3.new(0, 40, 0)), "the hub is not warded")
	assert(Realms.WARD_ENDS < Realms.ISLES[1].y - 400, "the ward cannot end where it starts")
	-- the whole fall home keeps its ward, even where the ground streams in late; bobbing at the bottom does not
	local y, low, seconds, speed = Realms.ISLES[1].y - 400, Realms.ISLES[1].y - 400, 0, 0
	while y > 40 do
		for _ = 1, 15 do
			local gap = y - 30
			speed = math.min(speed + GRAVITY / 60, Realms.fallCap(y, if gap <= 60 then gap else nil))
			y -= speed / 60
		end
		seconds += 0.25
		assert(y <= 40 or Realms.stillFalling(y, low, 0.25), `the ward ends in mid-fall at y {y}`)
		low = math.min(low, y)
	end
	assert(seconds < Realms.WARD_LONGEST - 5, `the fall takes {seconds} s`)
	assert(not Realms.stillFalling(low + 1, low, 0.25), "a character that bobs up and down has landed")
	assert(Realms.halcyonShare(Vector3.new(400, 40, -700)) == 0, "no warm light on the ground")
	assert(Realms.halcyonShare(Vector3.new(-3000, 5900, 0)) == 0, "no warm light far off in the sky")

	local box = Realms.UNDERWORLD
	assert(Realms.underworldShare(box.centre) == 1, "inside")
	assert(Realms.underworldShare(box.centre + Vector3.new(0, box.size.Y, 0)) == 0, "outside")
	assert(box.centre.Y + box.size.Y / 2 < -300, "under y -300 the map and the weather count it as underground")
end
