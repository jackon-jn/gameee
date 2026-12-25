--!strict
-- How a land mount moves: over ground that is not too steep, up stairs, along walls, off ledges and in jumps. It steers
-- the rider's own root through the LinearVelocity and AlignOrientation that Mount hangs on it. Numbers of one mount:
-- its row in Shared.MountConfig.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AudioMix = require(ReplicatedStorage.Shared.AudioMix)
local MountConfig = require(ReplicatedStorage.Shared.MountConfig)
local Sounds = require(script.Parent.Parent.Parent.Sounds)
local SurfConfig = require(ReplicatedStorage.Shared.SurfConfig)

local SPRING = 12 -- per second, pulls the root toward the ride height
local MAX_VERTICAL = 90 -- studs a second the spring may ask for
local LEAN, MAX_LEAN = 0.05, 0.15 -- radians of roll per radian a second of turning, and the most
local WADE = 3.5 -- studs of water over the hooves that end the ride
local NOSE = 3.5 -- studs from the rider to the mount's nose
local STEP = 2.2 -- studs over the hooves: a wall is felt for from here, lower things are stepped on
local HEAD_ON = 0.8 -- how squarely a wall must be met to stop at it; at 45 degrees (0.71) the mount slides along
local BRAKE = 0.1 -- seconds ahead a wall is felt for
local STAIR = MountConfig.STEEP / math.sqrt(1 - MountConfig.STEEP ^ 2) -- studs the steepest climbable stair goes back per stud up

local Land = {}

export type Ride = {
	row: MountConfig.Mount,
	hum: Humanoid,
	root: BasePart,
	attach: Attachment,
	lv: LinearVelocity,
	ao: AlignOrientation,
	solid: RaycastParams, -- what a ray may hit: everything that collides but characters
	heading: Vector3,
	speed: number,
	vy: number,
	onGround: boolean,
	hopping: boolean,
	diving: boolean, -- a sea mount under the surface
	rearing: number, -- os.clock until which it stands on its hind legs
	lastPos: Vector3,
	charactersAt: number,
	conns: { RBXScriptConnection },
}
-- What the rider holds. `dive` and `rise` steer a sea mount; `stopped`: a menu or a scene has the keys.
export type Held = { gallop: boolean, lookBack: boolean, dive: boolean, rise: boolean, stopped: boolean }

local water = RaycastParams.new()
water.FilterType = Enum.RaycastFilterType.Include
water.FilterDescendantsInstances = { workspace.Terrain }

local function flat(v: Vector3): Vector3
	local f = Vector3.new(v.X, 0, v.Z)
	return if f.Magnitude > 0.01 then f.Unit else Vector3.zero
end

-- Where the rider steers to, or zero. Looking back, the mount holds its line.
function Land.wish(r: Ride, held: Held): Vector3
	local move = r.hum.MoveDirection
	if held.stopped or os.clock() < r.rearing or move.Magnitude < 0.1 then
		return Vector3.zero
	end
	return if held.lookBack then r.heading else flat(move)
end

-- Pulls up at a wall met head-on, with the nose just short of it, and slides along any other.
function Land.meet(r: Ride, wall: RaycastResult, nose: number)
	if -wall.Normal:Dot(r.heading) > HEAD_ON then
		r.speed = math.min(r.speed, math.max(0, wall.Distance - nose) / BRAKE)
	else
		local slide = flat(r.heading - wall.Normal * r.heading:Dot(wall.Normal))
		r.heading = if slide == Vector3.zero then r.heading else slide
	end
end

function Land.leap(r: Ride)
	r.onGround, r.hopping = false, true
	r.vy = r.row.jump
	local cry = r.row.sounds.jump
	Sounds.play(cry, r.root, AudioMix.CUES[cry].volume / 2)
end

-- The wall ahead, or nil. Each height looks twice, a stud apart: a stair's upper look goes deeper, a wall's does not.
local function wallAhead(r: Ride, pos: Vector3, reach: number): RaycastResult?
	local look = r.heading
	for _, up in { STEP - r.row.seat, 0 } do
		local low = workspace:Raycast(pos + Vector3.new(0, up, 0), look * reach, r.solid)
		if low and low.Normal.Y < MountConfig.STEEP then
			local high = workspace:Raycast(pos + Vector3.new(0, up + 1, 0), look * reach, r.solid)
			if high and high.Normal.Y < MountConfig.STEEP and high.Distance - low.Distance < STAIR then
				return low
			end
		end
	end
	return nil
end

-- True when more than WADE studs of water stand over the hooves.
local function tooDeep(pos: Vector3, seat: number): boolean
	local above = Vector3.new(0, 4, 0)
	local hit = workspace:Raycast(pos + above, -above - Vector3.new(0, seat, 0), water)
	return hit ~= nil and hit.Material == Enum.Material.Water and hit.Position.Y - (pos.Y - seat) > WADE
end

-- One frame of the ride. Returns why the mount goes no further, as the rider reads it, or nil.
function Land.step(r: Ride, held: Held, dt: number): string?
	local row, pos = r.row, r.root.Position
	if tooDeep(pos, row.seat) then
		return `Too deep for the {row.short:lower()}`
	end

	-- the ground: the seat is `row.seat` along its normal, so the hooves stay on a slope the mount leans with
	local hit = workspace:Raycast(pos, Vector3.new(0, -(row.seat / MountConfig.STEEP + 2), 0), r.solid)
	local normal = if hit then hit.Normal else Vector3.yAxis
	local target = if hit then hit.Position.Y + row.seat / math.max(normal.Y, MountConfig.STEEP) else 0
	local gap = if hit then pos.Y - target else math.huge
	if r.hopping and r.vy < 0 and gap <= 0.5 then
		r.hopping = false
	end
	r.onGround = gap <= 1.5 and not r.hopping

	local was = r.heading
	local wish = Land.wish(r, held)
	if r.onGround then
		local wanted = if wish == Vector3.zero then 0 else MountConfig.topSpeed(row, held.gallop)
		r.speed = MountConfig.nextSpeed(row, r.speed, wanted, dt)
	end
	r.heading = SurfConfig.steer(was, wish, MountConfig.maxTurn(row, r.speed, dt))

	local wall = wallAhead(r, pos, NOSE + r.speed * BRAKE)
	if wall then
		Land.meet(r, wall, NOSE)
	end

	local climb: number
	if r.onGround then
		local rise = -(normal.X * r.heading.X + normal.Z * r.heading.Z) / math.max(normal.Y, MountConfig.STEEP)
		r.vy = math.clamp((target - pos.Y) * SPRING + rise * r.speed, -MAX_VERTICAL, MAX_VERTICAL)
		climb = r.vy
	else
		r.vy -= workspace.Gravity * dt
		climb = r.vy + workspace.Gravity * dt / 2 -- the step's mean, so a slow phone jumps as high
		if hit and r.vy < 0 then
			climb = math.max(climb, -math.max(gap, 0) / dt) -- the last step of a fall ends on the ground, not in it
		end
	end

	local turn = math.atan2(was.X * r.heading.Z - was.Z * r.heading.X, was:Dot(r.heading)) / dt
	local up = if r.onGround then normal else Vector3.yAxis
	local along = r.heading - up * r.heading:Dot(up)
	r.ao.CFrame = CFrame.lookAlong(Vector3.zero, if along.Magnitude > 0.01 then along.Unit else r.heading, up)
		* CFrame.Angles(0, 0, -math.clamp(turn * LEAN, -MAX_LEAN, MAX_LEAN))
	r.lv.VectorVelocity = r.heading * r.speed + Vector3.new(0, climb, 0)
	local v, fall = r.root.AssemblyLinearVelocity, math.min(climb, 0)
	if hit and v.Y < fall then -- the push is limited: alone it would stop a fall a stud into the ground
		r.root.AssemblyLinearVelocity = Vector3.new(v.X, fall, v.Z)
	end
	return nil
end

-- Pulls up and stands on the hind legs. False when it cannot now.
function Land.rear(r: Ride): boolean
	local since = os.clock() - (r.rearing - MountConfig.REAR_TIME)
	if not r.onGround or since < MountConfig.REAR_COOLDOWN then
		return false
	end
	r.rearing = os.clock() + MountConfig.REAR_TIME
	return true
end

function Land.jump(r: Ride)
	if r.onGround and os.clock() >= r.rearing then
		Land.leap(r)
	end
end

return Land
