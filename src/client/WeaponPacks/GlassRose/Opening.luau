--!strict
-- How the Glass Rose comes into the hands. The first time two thorn stems break out of the ground, wind up round the
-- wielder and carry a bud to each hand; the buds open, burst, and their shards stop, turn and shoot together into two
-- blades. Later only a handful of shards closes into each blade.
local Client = script.Parent.Parent.Parent
local ViewAngle = require(Client.ViewAngle)
local Kit = require(Client.FireballFx.Kit)

local Flower = require(script.Parent.Flower)
local Glass = require(script.Parent.Glass)
local Stage = require(script.Parent.Stage)
local Vine = require(script.Parent.Vine)

local Opening = {}

export type Held = { char: Model, root: BasePart, left: BasePart?, scale: number }

local rng = Random.new()

local GROWN, OPEN, BURST, FORMED, CRACK = 0.55, 0.6, 0.9, 1.1, 1.16
local LONG = { 3.4, 2.7 } -- studs of blade, right and left
local KINDS = { "Splinter", "SplinterClear", "Splinter" }

type Fly = { piece: Stage.Piece, from: Vector3, out: Vector3, along: number, spin: CFrame, late: number }

local function hands(held: Held): { BasePart }
	return if held.left then { held.root, held.left :: BasePart } else { held.root }
end

-- Shards that hang round a hand from `start` and lie down along its blade until `stop`.
local function gather(hand: BasePart, long: number, amount: number, reach: number, start: number, stop: number)
	local flies: { Fly } = {}
	local centre = hand.Position
	for i = 1, amount do
		local piece = Stage.take(KINDS[i % 3 + 1])
		if piece then
			local out = rng:NextUnitVector() * reach * rng:NextNumber(0.6, 1)
			piece.part.Transparency = 1
			table.insert(flies, {
				piece = piece,
				from = centre,
				out = out,
				along = 0.35 + (i - 0.5) / amount * (long - 0.35),
				spin = CFrame.Angles(rng:NextNumber(-3, 3), rng:NextNumber(-3, 3), rng:NextNumber(-3, 3)),
				late = rng:NextNumber(0, 0.3),
			})
		end
	end
	Stage.run(stop + 0.02, function(t)
		if not hand.Parent or t < start then
			return
		end
		for _, fly in flies do
			local u = math.clamp((t - start) / (stop - start), 0, 1)
			local thrown = 1 - (1 - math.clamp(u / 0.4, 0, 1)) ^ 3 -- out fast, then it stops in the air
			local back = Stage.ease(u, 0.45 + fly.late * 0.6, 0.85 + fly.late * 0.5)
			local goal = hand.CFrame * CFrame.new(0, fly.along, 0) * CFrame.Angles(0, fly.along * 2.4, 0)
			local air = hand.Position + fly.out * thrown
			local turn = (hand.CFrame.Rotation * fly.spin):Lerp(goal.Rotation, back)
			local frame = CFrame.new(air:Lerp(goal.Position, back * back)) * turn
			local size = 0.8 + 0.45 * thrown -- long splinters: side by side they are the blade
			fly.piece.part.CFrame = Stage.at(fly.piece, frame, size)
			-- the own body and view may be close: a shard right before the eye is see-through
			fly.piece.part.Transparency = Glass.veil(frame.Position) * (if ViewAngle.first() then 1 else 0.6)
			Stage.shine(fly.piece, 1 + 1.6 * back)
		end
	end, function()
		for _, fly in flies do
			Stage.shine(fly.piece, 1)
			Stage.give(fly.piece)
		end
	end)
end

-- The mould of a new blade: one long crystal round it that bursts off in splinters.
local function mould(hand: BasePart, long: number, life: number)
	local piece = Stage.take("Splinter")
	if not piece then
		return
	end
	piece.part.Transparency = 1
	Stage.run(life, function(t)
		if hand.Parent then
			local u = t / life
			local frame = hand.CFrame * CFrame.new(0, 0.2 + long * 0.5, 0)
			piece.part.CFrame = Stage.stretch(piece, frame, Vector3.new(4.6, long * 1.12, 2.6) * (0.9 + 0.2 * u))
			piece.part.Transparency = math.max(Glass.veil(frame.Position), 0.35)
			Stage.shine(piece, 1 + 3 * u)
		end
	end, function()
		Stage.shine(piece, 1)
		Stage.give(piece)
		if not hand.Parent then
			return
		end
		for i = 1, 7 do
			local at = (hand.CFrame * CFrame.new(0, 0.3 + long * i / 7.5, 0)).Position
			local out = hand.CFrame:VectorToWorldSpace(Vector3.new(if i % 2 == 0 then 1 else -1, 0.5, 0)).Unit
			Glass.splinter(
				at,
				out * rng:NextNumber(9, 16),
				rng:NextNumber(0.45, 0.8),
				{ life = 0.4, fall = 24, drag = 3 }
			)
		end
	end)
end

-- A small light runs from the guard to the point.
local function run(hand: BasePart, long: number)
	local spark: Kit.Spec = {
		texture = "rbxassetid://13711999895", -- a twinkle; round dots would stand in a row at night
		size = { 2.6, 1.5, 0 },
		life = { 0.06, 0.08 },
		speed = { 0, 0 },
		emission = 1,
		brightness = 2.4,
		shades = { 0.8, 0.3 },
		alpha = { 0, 0.2, 1 },
		zOffset = 0.4,
	}
	-- close to his own eyes the full light would hide the blade it runs along
	local unit = Kit.stream(spark, hand.CFrame, Stage.GLOW, if ViewAngle.first() then 0.35 else 1, 45)
	Stage.run(0.2, function(t)
		if hand.Parent then
			unit.attachment.WorldPosition = (hand.CFrame * CFrame.new(0, 0.4 + (long - 0.4) * t / 0.2, 0)).Position
		end
	end, function()
		Kit.finish(unit)
		if hand.Parent then
			Glass.star((hand.CFrame * CFrame.new(0, long, 0)).Position, 0.9)
		end
	end)
end

function Opening.first(held: Held)
	local body = held.char.PrimaryPart
	if not body then
		return
	end
	-- a great rose opens on the ground, the wielder in its heart; it breaks with the buds
	local below = Kit.ground(body.Position, 9)
	local crash = Flower.open(
		CFrame.lookAt(below, below + body.CFrame.LookVector * Vector3.new(1, 0, 1)),
		{ size = 1.45, room = 1.6, inner = 3, stop = BURST }
	)
	task.delay(BURST, crash)
	local list = hands(held)
	for k, hand in list do
		local side = if k == 1 then 1 else -1
		local vine = Vine.make(16, 1.1)
		local function curve(u: number): Vector3
			-- round the person once and a half, wider in the middle so that arms and cape stay clear, then to the hand
			local flat = body.CFrame
			local angle = side * (1.1 + u * math.pi * 1.9)
			local wide = 2.3 + 0.9 * math.sin(u * math.pi)
			local ring = flat * Vector3.new(math.sin(angle) * wide, -3 + 5.4 * u, -math.cos(angle) * wide)
			local grip = (hand.CFrame * CFrame.new(0, -0.5, 0)).Position
			return ring:Lerp(grip, Stage.ease(u, 0.72, 1))
		end
		local foot = Kit.ground(curve(0) + Vector3.new(0, 3, 0), 9)
		Glass.spill(foot, Vector3.new(0, 17, 0), 14 * held.scale, 45, Stage.GLOW)
		for _ = 1, 4 do
			Glass.shard(
				foot,
				rng:NextUnitVector() * 6 + Vector3.new(0, 11, 0),
				{ size = 0.4, life = 0.6, floor = foot.Y }
			)
		end
		local bud, bloom = Stage.take("Bud"), Stage.take("Bloom")
		if bloom then
			bloom.part.Transparency = 1
		end
		local gone = 0
		Stage.run(1.5, function(t)
			if not hand.Parent or not body.Parent then
				return
			end
			local grown = Stage.ease(t, 0, GROWN) * 0.97 + 0.03
			if t < CRACK then
				Vine.lay(vine, curve, grown)
			else
				local due = math.floor(math.clamp((t - CRACK) / 0.22, 0, 1) * 16)
				if due > gone then
					Vine.crack(vine, due - gone, Vector3.new(0, 3, 0), 0.5)
					gone = due
				end
			end
			local tip = curve(math.min(grown, 1))
			local way = if t < GROWN - 0.1 then tip - curve(math.max(grown - 0.06, 0)) else hand.CFrame.UpVector
			way = if way.Magnitude > 0.01 then way.Unit else Vector3.yAxis
			local place = Kit.facing(
				tip:Lerp((hand.CFrame * CFrame.new(0, 0.35, 0)).Position, Stage.ease(t, GROWN - 0.1, GROWN + 0.05)),
				way
			)
			local open = Stage.ease(t, OPEN, OPEN + 0.24)
			if bud then
				bud.part.CFrame = Stage.at(bud, place, 1.15 * (1 - open * 0.7))
				bud.part.Transparency = if open > 0.5 or t > BURST then 1 else Glass.veil(place.Position)
			end
			if bloom then
				local wide = 1.5 * (0.3 + 0.7 * open)
				bloom.part.CFrame = Stage.stretch(
					bloom,
					place * CFrame.Angles(0, open * 1.6, 0),
					Vector3.new(wide, 1.5 * (1.5 - 0.5 * open), wide)
				)
				bloom.part.Transparency = if open < 0.1 or t > BURST then 1 else Glass.veil(place.Position)
				Stage.shine(bloom, 1 + 2 * Stage.ease(t, BURST - 0.16, BURST))
			end
		end, function()
			Vine.drop(vine)
			for _, piece in { bud, bloom } do
				if piece then
					Stage.shine(piece, 1)
					Stage.give(piece)
				end
			end
		end)
		gather(hand, LONG[k], 18, 2.6, BURST, FORMED)
		task.delay(FORMED - 0.06, mould, hand, LONG[k], 0.2)
		task.delay(BURST, function()
			if hand.Parent then
				Glass.star(hand.Position, 0.8)
				Glass.spill(hand.Position, nil, 12 * held.scale)
				Glass.light(hand.Position, 9)
			end
		end)
		task.delay(FORMED - 0.02, function()
			if hand.Parent then
				run(hand, LONG[k])
				Glass.glints((hand.CFrame * CFrame.new(0, 1.4, 0)).Position, 9, 8 * held.scale)
			end
		end)
	end
end

-- The wind-up of Full Bloom: shards rush in from all round to both daggers.
function Opening.charge(held: Held)
	for k, hand in hands(held) do
		gather(hand, LONG[k], 14, 4.2, 0, 0.36)
	end
end

function Opening.again(held: Held)
	for k, hand in hands(held) do
		gather(hand, LONG[k], 10, 2.2, 0, 0.27)
		task.delay(0.2, mould, hand, LONG[k], 0.13)
		task.delay(0.25, function()
			if hand.Parent then
				run(hand, LONG[k])
				Glass.spill((hand.CFrame * CFrame.new(0, 1.2, 0)).Position, nil, 5 * held.scale)
			end
		end)
	end
end

return Opening
