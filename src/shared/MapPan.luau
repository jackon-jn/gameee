--!strict
-- How the held map slides under a finger, one axis at a time (studs, limits centred on 0): it follows a drag, resists
-- more and more past its edge, glides on after a release and eases back inside. No engine calls.
local MapPan = {}

local FRICTION = 4.5 -- per second: a glide keeps about 1% of its speed after one second
local EDGE_FRICTION = 16 -- the same, past the edge
local RETURN = 11 -- per second: how fast the map eases back to its edge
local STILL = 1 -- studs per second under which a glide has ended

-- Where a drag of `by` takes a centre at `at`; it never gets further than `slack` past the limit.
function MapPan.drag(at: number, by: number, limit: number, slack: number): number
	local over = math.abs(at) - limit
	if over > 0 and at * by > 0 then
		by *= math.max(0, 1 - over / slack)
	end
	return math.clamp(at + by, -limit - slack, limit + slack)
end

-- One frame of a released map: the new centre and speed.
function MapPan.glide(at: number, speed: number, limit: number, dt: number): (number, number)
	local inside = math.clamp(at, -limit, limit)
	local outside = at ~= inside
	speed *= math.exp(-dt * (if outside then EDGE_FRICTION else FRICTION))
	if math.abs(speed) < STILL then
		speed = 0
	end
	at += speed * dt
	if outside then
		at = inside + (at - inside) * math.exp(-dt * RETURN)
		if math.abs(at - inside) < STILL then
			at = inside
		end
	end
	return at, speed
end

return MapPan
