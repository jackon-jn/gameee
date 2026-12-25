--!strict
-- A cloth ribbon as a chain of points that hangs from a knot: it falls, trails behind whatever carries it, flutters in
-- the air it meets and gives way to the body. Pure; WeaponFx/SandKit bends the uploaded ribbons with it.
local WeaponGuard = require(script.Parent.WeaponGuard)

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
local ROOM = 0.14 -- between a joint and the body: half of the cloth's width
local SHAFT = 0.17
local WAYS: { Vector3 } = {} -- all round
for x = -1, 1 do
	for y = -1, 1 do
		for z = -1, 1 do
			if x ~= 0 or y ~= 0 or z ~= 0 then
				table.insert(WAYS, Vector3.new(x, y, z).Unit)
			end
		end
	end
end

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

-- Off the shaft it is tied to.
local function offShaft(at: Vector3, knot: CFrame): Vector3
	local p = knot:PointToObjectSpace(at)
	local off = Vector3.new(p.X, 0, p.Z)
	if off.Magnitude < SHAFT then
		return knot:PointToWorldSpace(unit(off, Vector3.xAxis) * SHAFT + Vector3.new(0, p.Y, 0))
	end
	return at
end

-- One piece on from `last`, as near to `want` as the body allows.
local function lay(last: Vector3, want: Vector3, along: Vector3, spacing: number, body: { WeaponGuard.Block }): Vector3
	local first = last + unit(want - last, along) * spacing
	local at = first
	for _ = 1, 4 do
		local free = true
		for _, block in body do
			local push = WeaponGuard.push(at, block, ROOM)
			if push then
				at += push * 1.02
				free = false
			end
		end
		if free then
			return at
		end
		at = last + unit(at - last, along) * spacing
	end
	-- in a corner (an armpit, between the legs): the free way that is nearest to where it wanted to go
	local best, most = at, -math.huge
	for _, way in WAYS do
		local p = last + way * spacing
		local fit = way:Dot(first - last)
		for _, block in body do
			local push = WeaponGuard.push(p, block, ROOM)
			if push then
				fit -= 10 * push.Magnitude
			end
		end
		if fit > most then
			best, most = p, fit
		end
	end
	return best
end

local function move(r: Ribbon, dt: number, knot: CFrame, body: { WeaponGuard.Block })
	local points, speeds, spacing = r.points, r.speeds, r.spacing
	r.t += dt
	points[1] = knot.Position
	local out = knot:VectorToWorldSpace(Vector3.new(0.94, 0.34, 0))
	points[2] = lay(points[1], points[1] + out, out, spacing, body)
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
		local at = lay(last, offShaft(free, knot), along, spacing, body)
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

-- One frame. `body`: whoever carries it, if anyone does, limb by limb.
local NOBODY: { WeaponGuard.Block } = {}
function Ribbon.step(r: Ribbon, dt: number, knot: CFrame, body: { WeaponGuard.Block }?)
	if (knot.Position - r.knot.Position).Magnitude > FAR then
		local fresh = Ribbon.new(#r.points, r.spacing, knot)
		r.points, r.speeds, r.knot = fresh.points, fresh.speeds, knot
	end
	dt = math.min(dt, 0.1)
	local steps = math.clamp(math.ceil(dt / STEP), 1, MOST)
	if dt > 1e-4 then
		for i = 1, steps do
			move(r, dt / steps, r.knot:Lerp(knot, i / steps), body or NOBODY)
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
