--!strict
-- How a storm (WeaponPowers `storm`) carries who it caught: dragged in, thrown up into the tornado, held there, driven
-- into the ground when the blow falls, and pinned for a moment. The server moves bodies with physics by these times
-- (Systems/Combat); each client moves the ones without physics by `pose` (WeaponFx/Sandstorm), so both agree.
local StormLift = {}

StormLift.PULL = 0.2 -- seconds in which they are dragged to the middle: too short to walk or dash out
StormLift.DRAG = 80 -- studs a second, the slowest they are dragged: well above any run or dash
StormLift.RISE = 0.3 -- seconds of the throw into the sky
StormLift.STAFF = StormLift.PULL + StormLift.RISE -- from then on the giant staff forms: they hang in the middle first
StormLift.HIGH = 16.5 -- studs above the floor, just out of the top of the tornado
StormLift.TURN = 0.2 -- seconds before the slam in which the body is laid on its back
StormLift.SLAM = 0.1 -- seconds from up there into the ground; it ends as the damage falls
StormLift.DOWN = 0.55 -- seconds they stay pinned
StormLift.UP = 0.3 -- seconds to stand up again
StormLift.RING = 2 -- studs from the middle, for all but the first

-- Is this one too strong to be caught, or moved by nobody? Such a target only takes the damage.
function StormLift.heavy(target: Model): boolean
	return target:HasTag("MiniBoss") or target:GetAttribute("BossId") ~= nil or target:GetAttribute("EcoCenter") ~= nil
end

-- Where the `i`th caught one hangs, from the middle: the first in the eye, where the blow falls, the others round it.
function StormLift.spot(i: number, count: number): Vector3
	if i == 1 then
		return Vector3.zero
	end
	local turn = (i - 2) / math.max(count - 1, 1) * math.pi * 2
	return Vector3.new(math.cos(turn), 0, math.sin(turn)) * StormLift.RING
end

-- The caught ones, nearest to the middle first, in the same order on every machine.
function StormLift.order(targets: { Model }, at: Vector3): { Model }
	local far: { [Model]: number } = {}
	for _, target in targets do
		far[target] = (target:GetPivot().Position - at).Magnitude
	end
	table.sort(targets, function(a, b)
		return far[a] < far[b]
	end)
	return targets
end

-- The floor under `at`, and how high above it there is room for a body.
function StormLift.room(at: Vector3, caught: { Model }): (Vector3, number)
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = caught :: { any }
	params.RespectCanCollide = true
	local below = workspace:Raycast(at + Vector3.new(0, 1, 0), Vector3.new(0, -40, 0), params)
	local ground = if below then below.Position else at - Vector3.new(0, 3, 0)
	local above = workspace:Raycast(ground + Vector3.new(0, 1, 0), Vector3.new(0, StormLift.HIGH + 3, 0), params)
	return ground, if above then math.max(above.Distance - 3, 3) else StormLift.HIGH
end

-- `t` seconds into a storm whose blow falls at `delay`: how far in (0 to 1), how high (0 to 1) and how flat on its back
-- (0 to 1) the body is. `held` (WeaponPowers.Storm): dragged in but not thrown.
function StormLift.pose(t: number, delay: number, held: string?): (number, number, number)
	local pull = math.clamp(t / StormLift.PULL, 0, 1)
	if held then
		return 1 - (1 - pull) ^ 2, 0, 0
	end
	local rise = math.clamp((t - StormLift.PULL) / StormLift.RISE, 0, 1)
	local fall = math.clamp((t - delay + StormLift.SLAM) / StormLift.SLAM, 0, 1)
	local up = math.clamp((t - delay - StormLift.DOWN) / StormLift.UP, 0, 1)
	return 1 - (1 - pull) ^ 2, (1 - (1 - rise) ^ 2) * (1 - fall), math.max(rise, fall) * (1 - up)
end

return StormLift
