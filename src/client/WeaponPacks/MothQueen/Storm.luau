--!strict
-- The summon of the Moth Queen. The dust on the enemy lights up, moths spiral in and close over the whole body in
-- three shells, it goes quiet, the queen unfolds behind it and closes her wings round it, and the dive tears both open.
local Weapons = require(game:GetService("ReplicatedStorage").Shared.Weapons)

local Client = script.Parent.Parent.Parent
local Kit = require(Client.FireballFx.Kit)

local Cut = require(script.Parent.Cut)
local Dust = require(script.Parent.Dust)
local Shroud = require(script.Parent.Shroud)
local Stage = require(script.Parent.Stage)
local Swarm = require(script.Parent.Swarm)
local Voice = require(script.Parent.Voice)
local Wings = require(script.Parent.Wings)
local Worn = require(script.Parent.Worn)

local Storm = {}

local BLOW = 1.3 -- `delay` of the storm in Shared.WeaponPacks.MothQueen
local ENDS = 2
local UNFOLDS = 0.84 -- the queen appears
local SHELLS = { 0.24, 0.32, 0.4 } -- when the shells close; from 0.52 on nothing of the body is seen
local rng = Random.new()
local ease = Stage.ease

-- Every bite of the swarm would hold the wielder's clip still for a moment, and the dive would come after its blow.
local stops = Weapons.DATA.MothQueen.hitstop
local STOP = stops[6]
stops[6] = 0

-- A place on the skin of `part`, for a moth to sit: head up, back outward.
local function perch(part: BasePart): CFrame
	local size = part.Size
	local onSide = rng:NextNumber() < size.Z / (size.X + size.Z)
	local out = if onSide then Vector3.xAxis else Vector3.zAxis
	if rng:NextNumber() < 0.5 then
		out = -out
	end
	local half = size * 0.46
	local at =
		Vector3.new(rng:NextNumber(-half.X, half.X), rng:NextNumber(-half.Y, half.Y), rng:NextNumber(-half.Z, half.Z))
	at = if onSide
		then Vector3.new(out.X * (size.X / 2 + 0.12), at.Y, at.Z)
		else Vector3.new(at.X, at.Y, out.Z * (size.Z / 2 + 0.12))
	return CFrame.lookAlong(at, out) * CFrame.Angles(0, 0, rng:NextNumber(-0.9, 0.9))
end

-- Moths that come from `from`, circle `target` ever closer, sit on it and are thrown off by the blow.
local function cover(target: Model, from: { Vector3 }, amount: number, big: number, start: number)
	local parts = Dust.partsOf(target, 8)
	if #parts == 0 then
		return
	end
	local _, box = Dust.box(target)
	local wide = math.max(box.X, box.Z) * 0.5 + 2
	for i = 1, amount do
		local part = parts[if i % 3 == 0 then 1 else (i - 1) % #parts + 1] -- the largest one most
		local seat = perch(part)
		local wait = 0.02 + 0.32 * (i / amount)
		local flight = rng:NextNumber(0.38, 0.46)
		local spin = rng:NextNumber(3.4, 5) * (if i % 4 == 0 then -1 else 1)
		local origin = from[(i - 1) % #from + 1] + rng:NextUnitVector() * 1.2
		local thrown: Vector3? = nil
		local way = Vector3.zero
		task.delay(wait, function()
			Swarm.add(rng:NextNumber(1.35, 2) * big, function(age)
				if not part.Parent then
					return nil, 0
				end
				local clock = os.clock() - start
				if clock > BLOW + 0.02 then
					if not thrown then
						local at = (part.CFrame * seat).Position
						thrown = at
						local out = at - part.Position + rng:NextUnitVector() * 0.6
						way = (Vector3.new(out.X, 0, out.Z).Unit + Vector3.new(0, 0.45, 0)) * rng:NextNumber(14, 34)
					end
					local t = clock - BLOW
					if t > 0.7 + (i % 7) * 0.09 then
						return nil, 0
					end
					local run = (1 - math.exp(-3 * t)) / 3
					return CFrame.new(thrown :: Vector3 + way * run + Vector3.new(0, 3 * t * t, 0)), 0
				end
				local sit = part.CFrame * seat
				local u = math.clamp(age / flight, 0, 1)
				local middle = Vector3.new(part.Position.X, sit.Y, part.Position.Z)
				-- in polar steps from where it began to where it sits, with a turn round the body on the way
				local a, b = origin - middle, sit.Position - middle
				local far, near = Vector3.new(a.X, 0, a.Z).Magnitude, Vector3.new(b.X, 0, b.Z).Magnitude
				local from0, to0 = math.atan2(a.Z, a.X), math.atan2(b.Z, b.X)
				local w = u * u * (3 - 2 * u)
				local turn = to0 + (from0 - to0) * (1 - w) + spin * (1 - u) * u * 2
				local r = far + (math.min(wide, far) - far) * math.min(u * 2, 1)
				r += (near - r) * ease(u, 0.45, 1)
				local at = middle + Vector3.new(math.cos(turn) * r, a.Y * (1 - w), math.sin(turn) * r)
				return if u < 1 then CFrame.new(at) * sit.Rotation else sit, ease(u, 0.82, 1)
			end)
		end)
	end
end

-- The queen: behind the enemy, facing the wielder over it.
local function queen(middle: () -> Vector3, ahead: Vector3, size: Vector3, scale: number)
	local height = math.clamp(size.Y, 4, 70)
	local body, set = Stage.take("RoyalQueen"), Wings.make("Royal")
	if not (body and set) then
		if body then
			Stage.give(body)
		end
		if set then
			Wings.drop(set)
		end
		return
	end
	body.part.Transparency = 1
	local big = (if height < 15 then math.max(height / 5, 0.9) else 3 + (height - 15) / 12) * 2.15 -- a giant gets a bigger queen, not a huge one
	local clear = math.max(size.X, size.Z) / 2 -- she stands behind the body, never in it
	local born = UNFOLDS
	local poured = 0
	Stage.run(ENDS - born, function(age, dt)
		local t = age + born
		local unfold = ease(t, born, born + 0.2)
		local close = ease(t, born + 0.24, BLOW - 0.04)
		local torn = ease(t, BLOW, BLOW + 0.12)
		local leave = ease(t, BLOW + 0.25, ENDS)
		local beat = math.sin((t - BLOW) * 5) * torn
		local span = big * (0.25 + 0.75 * unfold)
		local lean = 0.5 * close * (1 - torn) -- she bows over it
		local at = middle()
			+ Vector3.new(0, height * 0.8 + 1.8 + leave * height * 0.7, 0)
			+ ahead * (math.max(big * 1.1, clear + big * 0.35) + big * 1.2 * torn)
		local frame = CFrame.lookAlong(at, ahead) * CFrame.Angles(lean, 0, 0)
		local veil = math.max(1 - unfold * 1.4, 0.12 + 0.88 * leave ^ 1.5)
		local part = body.part
		part.CFrame = Stage.at(body, frame, span * 0.95)
		part.Transparency = veil
		Wings.pose(set, frame * CFrame.new(0, 0.35 * span, -0.1 * span), {
			size = span,
			fold = 62 * (1 - unfold) + 4 * unfold - 74 * close * (1 - torn) + (18 + 24 * beat) * torn,
			droop = 40 * (1 - unfold) - 6 * unfold + 16 * close * (1 - torn),
			spread = 4,
			veil = veil,
		})
		if t > BLOW + 0.2 and t < ENDS - 0.15 then -- she thins out upward
			poured += 26 * scale * dt * leave
			if poured > 1 then
				poured -= 1
				Wings.points(set, function(point)
					Dust.spill(point, Vector3.new(0, 6, 0), 3, 60)
				end)
			end
		end
	end, function()
		Stage.give(body)
		Wings.drop(set)
	end)
end

function Storm.call(char: Model, at: Vector3, caught: { Model }, scale: number)
	local start = os.clock()
	local root = char.PrimaryPart
	local main = caught[1]
	local size = Vector3.new(4, 5, 2)
	if main then
		local _, box = Dust.box(main)
		size = box
	end
	local height = math.clamp(size.Y, 4, 20)
	local place = at + Vector3.new(0, height / 2, 0)
	local function middle(): Vector3
		if main and main.Parent then
			place = Dust.box(main)
		end
		return place
	end
	local way = middle() - (if root then root.Position else at + Vector3.zAxis)
	way = Vector3.new(way.X, 0, way.Z)
	local ahead = if way.Magnitude > 0.1 then way.Unit elseif root then root.CFrame.LookVector else -Vector3.zAxis

	Voice.storm(place, UNFOLDS, BLOW)
	-- the dust lights up
	for _, target in caught do
		Dust.coat(target, 6, scale)
	end
	Dust.star(middle(), height / 5 * 1.2, ahead, math.ceil(16 * scale))
	task.delay(0.1, Worn.spread, char, 0.5, 1.1) -- then the wielder's own wings fold: the big pair is hers
	for i = 1, math.min(#caught, 2) do
		local target = caught[i]
		local at0, box = Dust.box(target)
		local wide = math.max(box.X, box.Z) / 2 + 0.5
		Shroud.close(function()
			if target.Parent then
				at0 = Dust.box(target)
			end
			return at0
		end, Vector3.new(wide, box.Y / 2 + 0.4, wide), if i == 1 then SHELLS else { 0.3 }, BLOW, 0)
	end

	-- the moths: out of the wings and out of the grass
	task.delay(0.12, function()
		local from = Worn.points(char)
		for i = 1, 8 do
			local turn = i / 8 * math.pi * 2
			table.insert(from, at + Vector3.new(math.cos(turn) * 7, 0.4, math.sin(turn) * 7))
		end
		if main then
			cover(main, from, 45, math.clamp(height / 5, 1, 3.2), start)
		end
		for i = 2, math.min(#caught, 5) do
			cover(caught[i], from, 9, 1, start)
		end
		if not main then
			for i = 1, 16 do
				task.delay(i * 0.03, function()
					local orbit = Swarm.orbit(middle, 2.2 + i % 3 * 0.6, i, 6)
					Swarm.add(0.9, function(age, dt)
						if os.clock() - start > BLOW + 0.1 then
							return nil, 0
						end
						return orbit(age, dt)
					end)
				end)
			end
		end
	end)

	task.delay(UNFOLDS, queen, middle, ahead, size, scale)

	task.delay(BLOW, function()
		stops[6] = STOP -- the time stands still for this hit alone
		task.delay(0.05, function()
			stops[6] = 0
		end)
		local heart = middle()
		local reach = math.max(height * 1.15, 6)
		-- the dive is a cross cut out of the shroud, one arm after the other
		local across = ahead:Cross(Vector3.yAxis)
		for side = -1, 1, 2 do
			local along = (across * side + Vector3.new(0, -1, 0)).Unit
			local frame = CFrame.fromMatrix(heart - ahead * reach * 0.75, ahead, along)
			task.delay(if side == 1 then 0.04 else 0, Cut.slash, function()
				return frame
			end, reach, 0.8, 2)
		end
		Dust.star(heart, height / 5 * 1.8, ahead, math.ceil(26 * scale))
		Dust.burst(heart, 40, math.ceil(120 * scale), height / 5 * 1.5)
		Kit.flash(heart, Stage.GLOW, 14)
		-- the beat runs out over the ground
		local floor = Kit.ground(heart, height + 6) + Vector3.new(0, 0.3, 0)
		local rays = math.ceil(18 * math.max(scale, 0.6))
		for i = 1, rays do
			local turn = i / rays * math.pi * 2
			local out = Vector3.new(math.cos(turn), 0.06, math.sin(turn))
			Dust.spill(floor + out * 2, out * 42, 5, 9)
		end
	end)
end

return Storm
