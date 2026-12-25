--!strict
-- A cloth ribbon as a chain of points that hangs from a knot: it falls, trails behind whatever carries it, flutters in
-- the air it meets and gives way to the body. Pure; WeaponFx/SandKit bends the uploaded ribbons with it.
local Ribbon = {}

export type Ribbon = {
	points: { Vector3 }, -- world; the first is the knot, the second stands out from it
	speeds: { Vector3 },
	spacing: number,
	knot: CFrame,
	t: number, -- seconds, for the flutter
}

local GRAVITY = Vector3.new(0, -42, 0)
local AIR = 4.2 -- how strongly the air holds it, a second
local FOLLOW = 0.9 -- how much of a pull runs on down the ribbon
local STIFF = 0.012 -- how much it keeps straight on, a step
local STEP, MOST = 1 / 120, 6 -- seconds, steps a frame
local FAR = 8 -- studs in one frame: carried off, not moved
local FASTEST = 90 -- studs a second
local BREEZE = Vector3.new(1.1, 0, 0.7)
local BODY_AT, BODY = CFrame.new(0, -1, 0), Vector3.new(1.12, 2.1, 0.66) -- torso and legs, half sizes (Torso space)
local HEAD_AT, HEAD = Vector3.new(0, 1.5, 0), 0.78 -- studs (Torso space)
local SHAFT = 0.17

-- `knot`: where it is tied; +X is the way it leaves, +Y along the staff.
function Ribbon.new(count: number, spacing: number, knot: CFrame): Ribbon
	local points, speeds = {}, {}
	for i = 1, count do
		points[i] = knot.Position
			+ knot.RightVector * spacing * math.min(i - 1, 1.5)
			- Vector3.yAxis * spacing * math.max(i - 2.5, 0)
		speeds[i] = Vector3.zero
	end
	return { points = points, speeds = speeds, spacing = spacing, knot = knot, t = 0 }
end

local function unit(v: Vector3, other: Vector3): Vector3
	return if v.Magnitude > 1e-4 then v.Unit else other
end

-- Out of the body it hangs beside and off the shaft it is tied to.
local function clear(at: Vector3, knot: CFrame, torso: CFrame?): Vector3
	if torso then
		local body = torso * BODY_AT
		local p = body:PointToObjectSpace(at)
		local x, z = BODY.X - math.abs(p.X), BODY.Z - math.abs(p.Z)
		if x > 0 and z > 0 and math.abs(p.Y) < BODY.Y then
			at = body:PointToWorldSpace(
				if x < z
					then Vector3.new(BODY.X * (if p.X < 0 then -1 else 1), p.Y, p.Z)
					else Vector3.new(p.X, p.Y, BODY.Z * (if p.Z < 0 then -1 else 1))
			)
		end
		local head = torso:PointToWorldSpace(HEAD_AT)
		if (at - head).Magnitude < HEAD then
			at = head + unit(at - head, knot.LookVector) * HEAD
		end
	end
	local p = knot:PointToObjectSpace(at)
	local off = Vector3.new(p.X, 0, p.Z)
	if off.Magnitude < SHAFT then
		at = knot:PointToWorldSpace(unit(off, Vector3.xAxis) * SHAFT + Vector3.new(0, p.Y, 0))
	end
	return at
end

local function move(r: Ribbon, dt: number, knot: CFrame, torso: CFrame?)
	local points, speeds, spacing = r.points, r.speeds, r.spacing
	r.t += dt
	points[1] = knot.Position
	points[2] = knot.Position + knot:VectorToWorldSpace(Vector3.new(0.94, 0.34, 0)) * spacing
	local pulled: Vector3? = nil -- how far the point before was moved to keep the length
	for i = 3, #points do
		local before, last = points[i], points[i - 1]
		local wind = BREEZE * (1 + 0.6 * math.sin(r.t * 0.9 + knot.X * 0.05)) - speeds[i]
		local along = unit(last - points[i - 2], -Vector3.yAxis)
		local side = unit(along:Cross(knot.UpVector), knot.LookVector)
		-- waves run down it, higher in faster air
		local wave = math.sin(r.t * (5 + math.min(wind.Magnitude, 30) * 0.45) - i * 1.05)
		local push = side * wave * (2.5 + math.min(wind.Magnitude, 30) * 1.5)
		local free = before + speeds[i] * dt + (GRAVITY + wind * AIR + push) * dt * dt
		free = free:Lerp(last + along * spacing, STIFF)
		local at = last + unit(clear(free, knot, torso) - last, along) * spacing
		speeds[i] = (at - before) / dt
		if pulled and i > 3 then
			speeds[i - 1] -= pulled * (FOLLOW / dt)
		end
		pulled = at - free
		points[i] = at
	end
	for i = 3, #points do
		local speed = speeds[i].Magnitude
		if speed > FASTEST then
			speeds[i] *= FASTEST / speed
		end
	end
end

-- One frame. `torso`: whoever carries it, if anyone does.
function Ribbon.step(r: Ribbon, dt: number, knot: CFrame, torso: CFrame?)
	if (knot.Position - r.knot.Position).Magnitude > FAR then
		local fresh = Ribbon.new(#r.points, r.spacing, knot)
		r.points, r.speeds, r.knot = fresh.points, fresh.speeds, knot
	end
	dt = math.min(dt, 0.1)
	local steps = math.clamp(math.ceil(dt / STEP), 1, MOST)
	if dt > 1e-4 then
		for i = 1, steps do
			move(r, dt / steps, r.knot:Lerp(knot, i / steps), torso)
		end
	end
	r.knot = knot
end

-- Where each joint is: +X across the ribbon, -Y on along it.
function Ribbon.frames(r: Ribbon): { CFrame }
	local points = r.points
	local out = {}
	local across = r.knot:VectorToWorldSpace(Vector3.new(0, 0.75, -0.66)) -- shows its face to the front, not its edge
	for i = 1, #points do
		local down = if i < #points then points[i + 1] - points[i] else points[i] - points[i - 1]
		down = unit(down, -Vector3.yAxis)
		across = unit(across - down * across:Dot(down), r.knot.LookVector)
		local twist = 0.35 * math.sin(r.t * 1.3 - i * 0.5) * (i - 1) / #points
		local turned = across * math.cos(twist) + down:Cross(across) * math.sin(twist)
		out[i] = CFrame.fromMatrix(points[i], turned, -down)
	end
	return out
end

return Ribbon
