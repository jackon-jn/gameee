--!strict
-- How a sea mount moves: along the surface, under it, and out of it in a leap. It steers the rider's own root as
-- Land.luau does. Numbers of one mount: its row in Shared.MountConfig.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Land = require(script.Parent.Land)
local MountConfig = require(ReplicatedStorage.Shared.MountConfig)
local SurfConfig = require(ReplicatedStorage.Shared.SurfConfig)
local depthAt = require(ReplicatedStorage.Shared.WaterDepth)

local SPRING = 12 -- per second, pulls the mount to the surface, or up from the floor
local PUSH = 160 -- studs a second gained up or down in a second
local MAX_VERTICAL = 60 -- studs a second the spring may ask for
local BOB = 0.25 -- studs it rides up and down on the surface
local AT_SURFACE = 1.5 -- studs around the water line that count as the surface
local PLUNGE = 25 -- studs a second down that a leap ends with, unless the rider dives on
local PROBE = 2 -- studs under the water line from where the surface is looked for
local FALL = 80 -- studs under a leap in which the surface is looked for
local NOSE = 8 -- studs from the rider to the snout
local BRAKE = 0.1 -- seconds ahead a wall is felt for
local CLEAR = 5.5 -- studs from the water line of the mount to the floor under it: 3 under its belly
local HEAD_ROOM = 3 -- studs over the rider's root
local PIER = 5 -- studs over the water in which land and piers count as shallow, as for the surfing page
local SLOW_AHEAD = 0.3 -- seconds ahead a shore slows the mount
local SHORE_SPEED, SHORE_BRAKE = 16, 200 -- the speed a shore is met at, and the braking to it a second
local LEAN, MAX_LEAN = 0.12, 0.45 -- radians of roll per radian a second of turning, and the most
local PITCH_FROM, MAX_PITCH = 25, 0.9 -- forward speed the nose is tilted against at least; radians

local Water = {}

local water = RaycastParams.new()
water.FilterType = Enum.RaycastFilterType.Include
water.FilterDescendantsInstances = { workspace.Terrain }

-- Height of the water the mount is in or falls toward, or nil over land.
local function surfaceAt(pos: Vector3, seat: number): number?
	local low = pos - Vector3.new(0, seat + PROBE, 0)
	local over = depthAt(low)
	if over then
		return low.Y + over
	end
	local hit = workspace:Raycast(pos, Vector3.new(0, -FALL, 0), water)
	return if hit and hit.Material == Enum.Material.Water then hit.Position.Y else nil
end

-- True where the water is not deep enough for the mount: a shore, a reef or a pier.
local function shallow(r: Land.Ride, at: Vector3, surface: number): boolean
	local from = Vector3.new(at.X, surface + PIER, at.Z)
	local hit = workspace:Raycast(from, Vector3.new(0, -PIER - MountConfig.WATER_DEPTH, 0), r.solid)
	return hit ~= nil and hit.Instance.Anchored -- a boat is a wall, not a shore
end

local function wallAhead(r: Land.Ride, pos: Vector3): RaycastResult?
	local reach = r.heading * (NOSE + r.speed * BRAKE)
	for _, up in { 0, -r.row.seat - 1 } do -- the rider, the mount
		local hit = workspace:Raycast(pos + Vector3.new(0, up, 0), reach, r.solid)
		if hit and hit.Normal.Y < MountConfig.STEEP then
			return hit
		end
	end
	return nil
end

-- The lowest the root may be here: over the floor under the mount and under its snout, but never out of the water.
local function lowest(r: Land.Ride, pos: Vector3, surface: number): number
	local reach = Vector3.new(0, -r.row.seat - CLEAR - MAX_VERTICAL * BRAKE, 0)
	local low = -math.huge
	for _, ahead in { 0, NOSE } do
		local hit = workspace:Raycast(pos + r.heading * ahead, reach, r.solid)
		if hit then
			low = math.max(low, hit.Position.Y + CLEAR + r.row.seat)
		end
	end
	return math.min(low, surface + r.row.seat)
end

-- One frame of the ride. Returns why the mount goes no further, as the rider reads it, or nil.
function Water.step(r: Land.Ride, held: Land.Held, dt: number): string?
	local row, pos = r.row, r.root.Position
	local surface = surfaceAt(pos, row.seat)
	local out = if surface then pos.Y - row.seat - surface else math.huge -- studs out of the water; under it negative
	local dive, rise = held.dive and not held.stopped, held.rise and not held.stopped
	if r.hopping and r.vy < 0 and out <= 0 then
		r.hopping = false
		r.vy = if dive then r.vy else math.max(r.vy, -PLUNGE)
	end
	r.onGround = out <= AT_SURFACE and not r.hopping
	if r.onGround and dive then
		r.diving = true
	elseif out > -AT_SURFACE and not rise then
		r.diving = false
	end

	local was = r.heading
	local wish = Land.wish(r, held)
	if r.onGround then
		local wanted = if wish == Vector3.zero then 0 else MountConfig.topSpeed(row, held.gallop)
		r.speed = MountConfig.nextSpeed(row, r.speed, wanted, dt)
	end
	r.heading = SurfConfig.steer(was, wish, MountConfig.maxTurn(row, r.speed, dt))
	local wall = wallAhead(r, pos)
	if wall then
		Land.meet(r, wall, NOSE)
	end

	local tooShallow = `Too shallow for the {row.short:lower()}`
	local climb: number
	if surface and r.onGround then
		if out > -MountConfig.WATER_DEPTH then
			local ashore = wish:Dot(r.heading) > 0.7 and shallow(r, pos + r.heading * NOSE, surface)
			if ashore or shallow(r, pos, surface) then
				return tooShallow
			elseif shallow(r, pos + r.heading * (NOSE + r.speed * SLOW_AHEAD), surface) then
				r.speed = math.max(math.min(r.speed, SHORE_SPEED), r.speed - SHORE_BRAKE * dt)
			end
		end
		if r.diving and rise and not dive and out + r.vy * dt >= -AT_SURFACE then
			Water.jump(r) -- a breach
			climb = r.vy
		else
			local wanted = 0
			if not r.diving then
				wanted = math.clamp((BOB * math.sin(os.clock() * 2) - out) * SPRING, -MAX_VERTICAL, MAX_VERTICAL)
			elseif dive ~= rise then
				wanted = (row.dive or 0) * (if dive then -1 else 1)
			end
			r.vy += math.clamp(wanted - r.vy, -PUSH * dt, PUSH * dt)
			local low = lowest(r, pos, surface)
			if pos.Y + r.vy * dt < low then
				r.vy = math.max(r.vy, math.min((low - pos.Y) * SPRING, MAX_VERTICAL))
			end
			if r.vy > 0 and workspace:Raycast(pos, Vector3.new(0, HEAD_ROOM + r.vy * BRAKE, 0), r.solid) then
				r.vy = 0
			end
			climb = r.vy
		end
	else
		r.vy -= workspace.Gravity * dt
		climb = r.vy + workspace.Gravity * dt / 2 -- the step's mean, so a slow phone leaps as high
		if r.vy < 0 and workspace:Raycast(pos, Vector3.new(0, -row.seat - 1, 0), r.solid) then
			return tooShallow -- it came down on land
		end
	end

	local turn = math.atan2(was.X * r.heading.Z - was.Z * r.heading.X, was:Dot(r.heading)) / dt
	local pitch = math.clamp(math.atan2(climb, math.max(r.speed, PITCH_FROM)), -MAX_PITCH, MAX_PITCH)
	r.ao.CFrame = CFrame.lookAlong(Vector3.zero, r.heading)
		* CFrame.Angles(pitch, 0, 0)
		* CFrame.Angles(0, 0, -math.clamp(turn * LEAN, -MAX_LEAN, MAX_LEAN))
	r.lv.VectorVelocity = r.heading * r.speed + Vector3.new(0, climb, 0)
	return nil
end

function Water.rear(_: Land.Ride): boolean
	return false
end

-- A leap from the surface. Under water the same button, held, goes up: see step.
function Water.jump(r: Land.Ride)
	if r.onGround and r.root.Position.Y - r.row.seat > (surfaceAt(r.root.Position, r.row.seat) or 0) - AT_SURFACE then
		r.diving = false
		Land.leap(r)
	end
end

return Water
