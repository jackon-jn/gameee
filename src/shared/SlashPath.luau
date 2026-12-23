--!strict
-- Reads the shape of an attack out of its animation clip: the arc the blade tip draws (a flat circle piece) or, when the
-- blade hardly turns, the line it stabs along. Pure math in Torso space (-Z is forward), for Client.WeaponFx.
local MoveAnims = require(script.Parent.MoveAnims)
local WeaponAnims = require(script.Parent.WeaponAnims)

local SlashPath = {}

export type Path = {
	thrust: boolean,
	frame: CFrame, -- arc: origin = centre, X = middle of the swing, Y = where it moves; thrust: -Z = the stab
	radius: number, -- arc: centre to tip; thrust: length of the stab
	sweep: number, -- radians the blade turns
	from: number, -- seconds into the clip
	to: number,
}

local STEPS = 24
local THRUST_SWEEP = math.rad(50) -- a blade that turns less than this stabs

function SlashPath.thrust(from: Vector3, to: Vector3, start: number, stop: number): Path
	return {
		thrust = true,
		frame = CFrame.lookAt(from, to),
		radius = (to - from).Magnitude,
		sweep = 0,
		from = start,
		to = stop,
	}
end

export type Stroke = { from: number, to: number, side: number }

-- Every stroke of a clip: when the blade cuts and which hand's (1 right, -1 left).
function SlashPath.strokes(clip: WeaponAnims.Clip): { Stroke }
	if not clip.trail then
		return {}
	end
	local list = { { from = clip.trail[1], to = clip.trail[2], side = if clip.left then -1 else 1 } }
	if clip.more then
		for _, more in clip.more do
			table.insert(list, { from = more[1], to = more[2], side = more[4] or 1 })
		end
	end
	return list
end

-- The path of one stroke of `clip` (its first without `stroke`) for a blade of `length` studs, or nil when the clip has
-- no swing. `wrist` as in WeaponAnims.tip.
function SlashPath.read(clip: WeaponAnims.Clip, length: number, stroke: Stroke?, wrist: number?): Path?
	local window = if stroke then { stroke.from, stroke.to } else clip.trail
	local side = if stroke then stroke.side else 1
	if not window then
		return nil
	end
	local hands, blades = table.create(STEPS + 1) :: { Vector3 }, table.create(STEPS + 1) :: { Vector3 }
	for i = 0, STEPS do
		local time = window[1] + (window[2] - window[1]) * i / STEPS
		if clip.body then
			local grip = MoveAnims.grip(MoveAnims.sample(clip.body, time))
			hands[i + 1] = grip.Position
			blades[i + 1] = (grip * CFrame.new(0, length, 0)).Position
			continue
		end
		local row = WeaponAnims.sample(clip.keys, time)
		hands[i + 1] = WeaponAnims.tip(row, 0, side, wrist)
		blades[i + 1] = WeaponAnims.tip(row, length, side, wrist)
	end
	local turned = 0
	for i = 1, STEPS do
		local a, b = (blades[i] - hands[i]).Unit, (blades[i + 1] - hands[i + 1]).Unit
		turned += math.acos(math.clamp(a:Dot(b), -1, 1))
	end
	local last = STEPS + 1
	if turned < THRUST_SWEEP then
		return SlashPath.thrust(hands[1], blades[last], window[1], window[2])
	end
	-- the circle's centre sits between the body and the hands, so the arc wraps the fighter
	local center = Vector3.zero
	for _, hand in hands do
		center += hand / last * 0.5
	end
	local normal, sweep, radius = Vector3.zero, 0, 0
	for i = 1, STEPS do
		local a, b = blades[i] - center, blades[i + 1] - center
		normal += a:Cross(b)
		radius = math.max(radius, a.Magnitude, b.Magnitude)
	end
	if normal.Magnitude < 1e-3 then
		return SlashPath.thrust(hands[1], blades[last], window[1], window[2])
	end
	normal = normal.Unit
	local function flat(v: Vector3): Vector3
		local f = v - normal * v:Dot(normal)
		return if f.Magnitude > 1e-3 then f.Unit else Vector3.zero
	end
	local first = flat(blades[1] - center)
	local middle = Vector3.zero
	for i = 1, STEPS do
		local a, b = flat(blades[i] - center), flat(blades[i + 1] - center)
		sweep += math.atan2(a:Cross(b):Dot(normal), a:Dot(b))
	end
	middle = CFrame.fromAxisAngle(normal, sweep / 2):VectorToWorldSpace(first)
	if middle.Magnitude < 0.5 then
		return SlashPath.thrust(hands[1], blades[last], window[1], window[2])
	end
	return {
		thrust = false,
		frame = CFrame.fromMatrix(center, middle, normal:Cross(middle), normal),
		radius = radius,
		sweep = sweep,
		from = window[1],
		to = window[2],
	}
end

-- Head and tail of a slash (0..1 along its arc) `t` seconds after it starts: the head shoots out and eases to a stop,
-- the tail leaves later and catches up exactly there, so the slash closes to a point instead of being cut off.
function SlashPath.ends(t: number, head: number, life: number): (number, number)
	local h = 1 - math.max(1 - t / head, 0) ^ 2.4
	local delay = head * 0.35
	local tail = math.clamp((t - delay) / (life - delay), 0, 1) ^ 1.7
	return h, math.min(tail, h)
end

return SlashPath
