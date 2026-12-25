--!strict
-- Full Bloom. Both daggers go into the ground, thorn stems race to the target and bind it, a giant glass rose opens round
-- it petal by petal, everything stands still, and then all of it breaks at once. The clock starts with the hook
-- (0.4 s into the clip); the blow itself is at BLOW, as in Shared.WeaponPacks.GlassRose.
local Client = script.Parent.Parent.Parent
local Kit = require(Client.FireballFx.Kit)
local ViewAngle = require(Client.ViewAngle)

local Flower = require(script.Parent.Flower)
local Glass = require(script.Parent.Glass)
local Lance = require(script.Parent.Lance)
local Roses = require(script.Parent.Roses)
local Stage = require(script.Parent.Stage)
local Vine = require(script.Parent.Vine)

local Storm = {}

local rng = Random.new()

local STAB, BOUND, BLOW = 0.05, 0.24, 1.25

local LEAN = 1.25 -- how far the rose bows to the wielder: he looks into it, past his own shoulders

-- The giant rose behind a body that stands on `foot`, seen from `eye`: the body hangs in its heart.
local function flower(foot: Vector3, eye: Vector3, size: number, room: number, inner: number): () -> ()
	local way = (eye - foot) * Vector3.new(1, 0, 1)
	way = if way.Magnitude > 0.1 then way.Unit else Vector3.zAxis
	local root = foot + Vector3.new(0, 1.45 * size, 0) - way * (0.25 * size + room)
	return Flower.open(
		CFrame.lookAt(root, root + way) * CFrame.Angles(-LEAN, 0, 0),
		{ size = size, room = room, inner = inner, stop = BLOW }
	)
end

-- Three stems from the daggers along the ground to `target`, then up round it.
local function bind(
	from: Vector3,
	target: Model,
	size: number,
	room: number,
	high: number,
	lead: boolean
): { Vine.Vine }
	local vines: { Vine.Vine } = {}
	local amount = if lead then 3 else 1
	for k = 1, amount do
		local vine = Vine.make(if lead then 15 else 11, 1.25 * size)
		table.insert(vines, vine)
		local middle = Glass.box(target)
		local flat = (middle - from) * Vector3.new(1, 0, 1)
		local way = if flat.Magnitude > 0.1 then flat.Unit else Vector3.zAxis
		local side = Vector3.new(way.Z, 0, -way.X)
		local foot = Kit.ground(middle, high + 6)
		local bend = (k - (amount + 1) / 2) * 1.6 + (if lead then 0 else rng:NextNumber(-1, 1))
		local start = math.atan2(-way.X, -way.Z) + bend * 0.7
		local round = if k % 2 == 0 then -1 else 1
		local radius = room + 0.35 * size
		local function curve(u: number): Vector3
			if u < 0.4 then
				local v = u / 0.4
				local land = foot + Vector3.new(math.sin(start), 0, math.cos(start)) * radius
				local hump = (0.35 + math.abs(math.sin(v * math.pi * 2.5)) * 0.8) * size
				return from:Lerp(land, v) + side * bend * math.sin(v * math.pi) * 1.3 + Vector3.new(0, hump, 0)
			end
			local v = (u - 0.4) / 0.6
			local angle = start + round * v * math.pi * 2.3
			return foot
				+ Vector3.new(math.sin(angle), 0, math.cos(angle)) * radius * (1 - 0.12 * v)
				+ Vector3.new(0, v * high * 0.78, 0)
		end
		Stage.run(BLOW + 0.1, function(t)
			if vine.gone == 0 then
				Vine.lay(vine, curve, math.clamp((t - STAB) / (BOUND - STAB), 0, 1))
			end
		end)
	end
	return vines
end

-- The blow itself: a great star over the heart of the rose, and long thorns of light out of it to every side of the view,
-- a blink before the splinters are out.
local function rays(heart: Vector3, size: number, scale: number)
	local view = workspace.CurrentCamera.CFrame
	local eye = (view.Position - heart).Unit
	-- from his own eyes the wielder is so close that thick thorns would be all he sees: thin bright ones round an open middle
	local near = ViewAngle.first()
	local middle = heart + (eye * (if near then 0.4 else 1) + Vector3.new(0, 0.5, 0)) * size
	local peak = if near then heart + eye * 1.6 * size else middle -- before the body, not inside it
	Glass.star(peak, 4.2 * size)
	Glass.star(peak, 2.4 * size)
	local turn = rng:NextNumber(0, 0.5)
	for k = 1, 9 do
		local a = turn + k / 9 * 2 * math.pi
		local way = (view.RightVector * math.cos(a) + view.UpVector * math.sin(a) + eye * 0.1).Unit
		local long = (if k % 2 == 0 then 11 else 7.5) * size ^ 0.7
		local from = middle + way * (if near then 1.7 else 0.6) * size
		if near then
			Lance.stab(from, way, long * 0.7, 0.8, scale * 0.4, 0.9, 2.2)
			continue
		end
		Lance.stab(from, way, long, 2.4 * size ^ 0.5, scale * 0.6, 0.9)
		if k % 2 == 0 then -- a rose stem of light, not a star: thorns to both sides of the long ones
			for _, side in { -1, 1 } do
				local out = (way + way:Cross(eye) * side * 0.9).Unit
				Lance.stab(from + way * long * (0.36 + 0.1 * side), out, long * 0.36, 1.5 * size ^ 0.5, 0, 0.9, 0.6)
			end
		end
	end
end

-- `at` is the ground between those `caught`, nearest first; `scale` the share of particles.
function Storm.call(
	held: { char: Model, root: BasePart, left: BasePart?, scale: number },
	at: Vector3,
	caught: { Model }
)
	local body = held.char.PrimaryPart
	if not body then
		return
	end
	local scale = held.scale
	local look = body.CFrame.LookVector * Vector3.new(1, 0, 1)
	look = if look.Magnitude > 0.1 then look.Unit else Vector3.zAxis
	local stab = Kit.ground(body.Position + look * 1.8, 9)
	local ahead = CFrame.lookAlong(stab, look)
	-- the daggers go in with a crown of thorns, then the ground breaks open toward whom they hold
	task.delay(STAB, Lance.crown, ahead * CFrame.new(0, -0.4, 0), 0, 2.9, 7, 5.5, scale, 0.8)
	local first = caught[1]
	local to = if first then Glass.box(first) else at
	local flat = (to - stab) * Vector3.new(1, 0, 1)
	if flat.Magnitude > 1 then
		task.delay(0.1, Lance.furrow, CFrame.lookAlong(stab, flat.Unit), 6, flat.Magnitude, scale, 0.7)
	end

	task.delay(STAB, function() -- the daggers go in
		Glass.light(stab, 9)
		Glass.star(stab + Vector3.new(0, 0.5, 0), 0.9)
		Glass.spill(stab, Vector3.new(0, 24, 0), 18 * scale, 55)
		for _ = 1, 5 do
			Glass.shard(
				stab,
				look * 6 + rng:NextUnitVector() * 9 + Vector3.new(0, 12, 0),
				{ size = 0.5, life = 0.6, fall = 46, floor = stab.Y }
			)
		end
	end)

	-- from his own eyes the wielder stands so close that a full rose would hide everything else
	local wide = if ViewAngle.first() then 2 else 2.9
	type Hold = { target: Model, vines: { Vine.Vine }, crash: () -> (), size: number, high: number }
	local holds: { Hold } = {}
	for i, target in caught do
		if i > 5 then
			break
		end
		local _, box = Glass.box(target)
		local high = math.clamp(box.Y, 3.5, 24)
		-- a giant gets a larger one, but not so large that the player stands inside it
		local size = if high < 12 then math.max(high / 5, 0.85) else 2.4 + (high - 12) / 9
		if i > 1 then
			size *= 0.62
		end
		-- a long body needs its whole length free, or the petals stand in it
		local room = math.clamp(math.max(math.min(box.X, box.Z) * 0.55, math.max(box.X, box.Z) * 0.42), 0.7, 7)
		local middle = Glass.box(target)
		local base = Kit.ground(middle, high + 6)
		table.insert(holds, {
			target = target,
			vines = bind(stab, target, size, room, high, i == 1),
			crash = flower(base, body.Position, size * (if high < 12 then wide else 2), room, if i > 1 then 2 else 1),
			size = size,
			high = high,
		})
	end
	if #holds == 0 then -- nobody caught: it still opens where the daggers point
		local base = Kit.ground(at, 9)
		local crash = flower(base, body.Position, wide, 0.9, 1)
		task.delay(BLOW, function()
			crash()
			local heart = base + Vector3.new(0, 3, 0)
			Glass.light(heart, 16)
			rays(heart, 1.5, scale)
			Glass.spill(heart, nil, 34 * scale)
		end)
		return
	end

	task.delay(BOUND, function()
		for _, hold in holds do
			Glass.flash(hold.target, false)
		end
	end)
	Stage.run(BLOW, function(t)
		for _, hold in holds do
			Roses.swell(hold.target, 1 + 0.75 * Stage.ease(t, 0.3, 0.9))
		end
	end, function()
		for i, hold in holds do
			local heart = Glass.box(hold.target)
			hold.crash()
			for _, vine in hold.vines do
				Vine.crack(vine, vine.amount, Vector3.new(0, 14, 0), 0.7)
			end
			Roses.burst(hold.target, 1.3)
			Glass.flash(hold.target, true)
			rays(heart + Vector3.new(0, hold.high * 0.5, 0), hold.size, scale / i)
			Glass.spill(heart, nil, 30 * scale / i)
			Glass.glints(heart, 30, 22 * scale / i)
			if i == 1 then
				Glass.light(heart, 16)
				local ground = Kit.ground(heart, hold.high + 6) + Vector3.new(0, 0.3, 0)
				for k = 1, 8 do -- low over the ground to every side
					local a = k / 8 * 2 * math.pi
					Glass.needles(
						ground,
						Vector3.new(math.sin(a), 0.12, math.cos(a)),
						5 * scale,
						1.2 * math.min(hold.size, 2)
					)
				end
			end
		end
	end)
end

return Storm
