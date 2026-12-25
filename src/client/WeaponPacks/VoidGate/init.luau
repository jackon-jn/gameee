--!strict
-- The Void Gate on this client (idea and beats: docs/anims/voidgate.md). In every blow the blade goes into a door beside
-- its wielder and comes out of another one at the enemy; the sixth blow opens doors all round it.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local WeaponAnims = require(ReplicatedStorage.Shared.WeaponAnims)
local WeaponGuard = require(ReplicatedStorage.Shared.WeaponGuard)

local Client = script.Parent.Parent
local Kit = require(Client.FireballFx.Kit)
local ViewAngle = require(Client.ViewAngle)
local EyesHold = require(Client.Systems.Combat.EyesHold)
local Souls = require(Client.WeaponFx.Souls)

local Cut = require(script.Cut)
local Doors = require(script.Doors)
local Dust = require(script.Dust)
local Stage = require(script.Stage)
local Storm = require(script.Storm)
local Voice = require(script.Voice)
local Worn = require(script.Worn)

type Held = { char: Model, root: BasePart, left: BasePart?, scale: number }

local rad = math.rad
local rng = Random.new()
local OPENS = 0.14 -- seconds a door needs to stand open
local AHEAD = 6.5 -- studs: where the blow goes when nobody is there

-- The door beside the wielder: `at` the second the blade reaches it, its place and the way of the blade there (both in the
-- space of the root part, measured on the clips), how long the blade stays away. `far`: the second the other door opens.
type Near = { at: number, place: Vector3, way: Vector3, stays: number, far: number, size: number?, round: boolean? }
local NEAR: { Near } = {
	{
		at = 0.38,
		place = Vector3.new(-3.3, -0.1, -6.3),
		way = Vector3.new(-0.9, -0.1, 0.35),
		stays = 0.17,
		far = 0.31,
		size = 2.7,
	},
	{ at = 0.38, place = Vector3.new(2.3, 4, -2.8), way = Vector3.new(0.65, 0.3, 0.7), stays = 0.15, far = 0.31 },
	{ at = 0.18, place = Vector3.new(4.9, 3.3, 0.1), way = Vector3.new(0.3, -0.3, -0.8), stays = 0.24, far = 0.2 },
	{
		at = 0.54,
		place = Vector3.new(5.3, -0.4, -5),
		way = Vector3.new(0.7, -0.05, 0.7),
		stays = 0.22,
		far = 0.44,
		size = 3,
		round = true,
	},
	{ at = 0.76, place = Vector3.new(-3.6, 1.1, -5.4), way = Vector3.new(-0.3, -0.6, -0.6), stays = 0.24, far = 0.64 },
	{ at = 1.28, place = Vector3.new(0.9, 2.3, -5.1), way = Vector3.new(0.2, -0.75, -0.6), stays = 0.2, far = 0 },
}

-- The doors at the enemy, in its own space: `way` the blade comes out, `out` from the hand (right, up, away from the
-- wielder).
local FAR: { { { way: Vector3, out: Vector3, big: number? } } } = {
	{ { way = Vector3.new(-0.7, -0.3, -0.65), out = Vector3.new(0.6, 1.3, 0), big = 1.35 } },
	{ { way = Vector3.new(0.7, 0.5, -0.5), out = Vector3.new(0.45, -0.8, 0) } },
	{ { way = Vector3.new(0.6, -0.4, -0.7), out = Vector3.new(0.6, 0.8, 0) } },
	{
		{ way = Vector3.new(-0.95, 0, -0.3), out = Vector3.new(0, 0.5, 0.85) },
		{ way = Vector3.new(0.95, 0, -0.3), out = Vector3.new(0, 0.5, 0.85) },
	},
	{ { way = Vector3.new(-0.5, 0.45, -0.75), out = Vector3.new(0.75, 0.65, 0), big = 1.35 } },
	{},
}

-- The round cuts, leant toward the camera or they are wires: up for the one behind the wielder, down for their own eyes.
local FLAT = CFrame.fromMatrix(Vector3.zero, -Vector3.zAxis, Vector3.xAxis)
local TURN = CFrame.Angles(0, 0, rad(-7)) * FLAT -- the opening's
local CUT = CFrame.Angles(rad(24), 0, rad(-10)) * CFrame.new(0, -0.3, 0) * FLAT -- the fourth blow's
local EYES_CUT = CFrame.Angles(rad(-10), 0, rad(-10)) * CFrame.new(0, -0.6, 0) * FLAT

-- The cut through the enemy: how far it bows out, for a person.
local BOWS = { 4, 4, 4.4, 6.4, 8 }

local function mine(char: Model): boolean
	return char == Players.LocalPlayer.Character and ViewAngle.first()
end

local function rootOf(char: Model): BasePart?
	local root = char.PrimaryPart or char:FindFirstChild("Torso")
	return if root and root:IsA("BasePart") then root else nil
end

-- The near door of blow `step`, as a frame in the space of the root part.
local function nearOf(step: number): CFrame
	local near = NEAR[step]
	return CFrame.lookAlong(near.place, near.way, near.place + Vector3.new(0, 0, 1.5))
end

-- The far doors of blow `step`: round the enemy in front of `root`, or in the empty air there.
local function farOf(root: BasePart, step: number, rate: number)
	local foe = Doors.foe(root, 15)
	local look = root.CFrame.LookVector
	local ahead = Vector3.new(look.X, 0, look.Z).Unit
	local middle, size = root.Position + ahead * AHEAD, Vector3.new(3, 5, 2)
	local body: Model?, gap = nil, AHEAD
	if foe then
		body = Souls.bodyOf(foe)
		middle, size = Dust.box(foe)
		local flat = (middle - root.Position) * Vector3.new(1, 0, 1)
		ahead = if flat.Magnitude > 0.5 then flat.Unit else ahead
		gap = flat.Magnitude
	end
	local from = if body then body:GetPivot().Position else Vector3.zero
	local space = CFrame.fromMatrix(Vector3.zero, ahead:Cross(Vector3.yAxis), Vector3.yAxis)
	local wide = math.max(size.X, size.Z)
	local k = math.clamp(math.max(size.Y / 5, wide / 5), 1, 1.8) -- on a giant bigger ones would hide the wielder
	local giant = k > 1.3
	local half = wide / 2 -- to the side
	if giant and foe then -- its middle is deep inside: the blow lands on the side of it that the wielder sees
		local deep = Dust.half(foe, ahead)
		half = Dust.half(foe, space.XVector)
		middle += Vector3.new(0, math.min(size.Y / 2, 5) - size.Y / 2, 0)
		middle -= ahead * math.min(deep + 0.3, gap - 1.5) -- just before its skin, but not behind the wielder
	end
	-- before one's own eyes the doors stand further to the side, or they hide the enemy
	local eyes = mine(root.Parent :: Model)
	local small, off = if eyes then 0.75 else 1, if eyes then 1.35 else 1
	if foe then
		local cut = FAR[step][1].way * Vector3.new(1, 1, -1)
		local heart = middle - ahead * (if giant then 0.5 else wide / 2 + 0.4) + Vector3.new(0, 0.5 * k, 0)
		task.delay(0.08 / rate, function()
			local moved = if body and body.Parent then body:GetPivot().Position - from else Vector3.zero
			Doors.through(
				heart + moved,
				space:VectorToWorldSpace(cut),
				BOWS[step] * k * (if eyes then 0.5 else 1),
				rate
			)
		end)
	end
	for i, far in FAR[step] do
		-- `space` looks at the enemy, so away from the wielder is -Z. Before a giant the blade comes out toward the
		-- wielder, and all of it stays on this side of the skin.
		local way = space:VectorToWorldSpace(far.way * Vector3.new(1, 1, -1)).Unit
		local out = space:VectorToWorldSpace(far.out * Vector3.new(1, 1, -1))
		local reach = if math.abs(way.Y) > 0.7 then size.Y / 2 + 0.6 else wide / 2 + 2.3
		local high = Vector3.zero
		if giant then
			way = (way - ahead * way:Dot(ahead)).Unit
			reach = math.clamp(half, 3.4 * k, 6.5) -- at the edge of its body, or beside it
			high = Vector3.new(0, 2.5, 0) -- the blades cross above the wielder, not before them
			out -= ahead * out:Dot(ahead) -- or they swing outward, away from the giant
		end
		local scale = math.min(k, 1.25) * (far.big or 1) * small
		local place = middle + high - way * reach * off + out * 1.3 * k * off
		if giant then
			place -= ahead * math.max((place - middle):Dot(ahead), 0)
			way = (way - ahead * (if step == 4 then 1.2 else 0.75)).Unit
		end
		local at = CFrame.lookAlong(place, way, out)
		-- a door in the ground would hide the root of its blade
		at += Vector3.new(0, math.max(middle.Y - size.Y / 2 + 2.2 * scale - at.Y, 0), 0)
		at = Doors.toEye(at)
		if giant then -- the whole rim on this side of the skin
			local rim = 2.9 * scale * math.sqrt(math.max(1 - at.LookVector:Dot(ahead) ^ 2, 0))
			at -= ahead * math.max((at.Position - middle):Dot(ahead) + rim, 0)
		end
		task.delay((i - 1) * 0.07 / rate, Doors.exit, function(): CFrame
			return if body and body.Parent then at + (body:GetPivot().Position - from) else at
		end, scale, rate, foe == nil)
	end
end

-- The first draw: a door opens on the right, the scythe flies out of it, turning, and into a second one in front; it comes
-- out of a third above the head, goes once round its wielder and into the hand.
local FORMED = 1.1 -- seconds after which the real scythe is seen (Systems/Combat/Look)
local A = CFrame.lookAlong(Vector3.new(4.6, 0.6, 1.5), Vector3.new(-0.75, 0.12, -1))
local B = CFrame.lookAlong(Vector3.new(-2.6, 1.4, -7), Vector3.new(-0.75, 0.12, -1))
local C = CFrame.lookAlong(Vector3.new(-0.6, 6.4, 0.6), Vector3.new(0.3, -0.75, -0.6), Vector3.new(1, 0, 0))
local INTO, COMES, HAND = 0.46, 0.5, 0.86 -- seconds: gone into B, out of C, on its way to the hand
local THROUGH = 0.2

-- For the wielder's own eyes the third door stands to the right, far out in the view, and faces them. The scythe comes
-- out of it blade first and tips up into the hold in which it rests there, before the one in the hand can be seen.
local REST = CFrame.new(6.2, -3.4, -5.2) * CFrame.Angles(rad(-25), 0, rad(-8)) * CFrame.Angles(0, rad(120), 0)
local SIDE = CFrame.lookAlong(Vector3.new(9.5, 1.2, -11), Vector3.new(-0.35, -0.1, 1))
local RESTS, LONGEST = 0.95, 3 -- seconds: in its hold; and the last moment it waits for the real one

local function restNow(floor: number): CFrame
	local camera = workspace.CurrentCamera
	local rest = EyesHold.at(REST, camera.CFrame, camera.ViewportSize, camera.FieldOfView, Vector3.zero)
	local low = math.huge -- lifted off the ground like the real one, or it jumps when that takes over
	local solid: { Vector3 } = WeaponGuard.solid("VoidGate") or {}
	for _, point in solid do
		low = math.min(low, (rest * point).Y)
	end
	return rest + Vector3.yAxis * math.max(floor + 0.1 - low, 0)
end

local function sideNow(): CFrame
	return workspace.CurrentCamera.CFrame * SIDE
end

local function toRest(t: number, floor: number): CFrame
	local rest, door = restNow(floor), sideNow()
	local up, way = rest.UpVector, door.LookVector
	local tips = 1 - Stage.ease(t, COMES + 0.12, RESTS)
	local turn = CFrame.fromAxisAngle(up:Cross(way).Unit, math.acos(up:Dot(way)) * tips)
	local u = 1 - (1 - math.clamp((t - COMES) / (RESTS - COMES), 0, 1)) ^ 2
	return CFrame.new((door.Position - way * 7):Lerp(rest.Position, u)) * turn * rest.Rotation
end

local function flight(t: number): CFrame
	if t < INTO then
		local u = math.clamp((t - 0.1) / (INTO - 0.1), 0, 1)
		local way = B.Position - A.Position
		local at = A.Position - way.Unit * 5 + (way + way.Unit * 10) * u
		-- it lies on its side and turns like a thrown blade
		return CFrame.new(at)
			* CFrame.Angles(0, -u * 2.2 * math.pi, 0)
			* CFrame.Angles(rad(-82), 0, 0)
			* CFrame.new(0, -2, 0)
	end
	-- a turn round the wielder: down from the door, haft inward, blade first
	local u = math.clamp((t - COMES) / (HAND - COMES), 0, 1)
	local a = -u * 2 * math.pi
	local fall = Stage.ease(u, 0, 0.45)
	local r = 0.6 + 1.6 * math.sin(math.min(u * 1.3, 1) * math.pi / 2)
	return CFrame.new(0, 6.6 - 6 * fall, 0)
		* CFrame.Angles(0, a, 0)
		* CFrame.new(0, 0, -r)
		* CFrame.Angles(rad(-25 - 60 * fall), 0, 0)
end

local function reveal(held: Held)
	local root = rootOf(held.char)
	if not root then
		return
	end
	local body, eyes = root, mine(held.char)
	if eyes then
		Worn.standIn(held.char, true)
		task.delay(0.3, Doors.open, sideNow, 3, 0.75, 8)
	end
	for i, door in
		{
			{ frame = A, at = 0, size = 2.5, hold = 0.4 },
			{ frame = B, at = 0.12, size = 2.5, hold = 0.38 },
			{ frame = C, at = 0.36, size = 2.7, hold = 0.42 },
		}
	do
		if eyes and i == 3 then
			continue
		end
		task.delay(door.at, function()
			local leaned = body.CFrame:ToObjectSpace(Doors.toEye(body.CFrame * door.frame))
			Doors.open(function()
				return body.CFrame * leaned
			end, door.size, door.hold, 8)
		end)
	end
	local pieces: { Stage.Piece } = {}
	for _, name in Stage.SCYTHE do
		local piece = Stage.take(name)
		if piece then
			piece.part.Transparency = 1
			table.insert(pieces, piece)
		end
	end
	local rung, over = false, false
	Stage.run(if eyes then LONGEST else FORMED + 0.04, function(t)
		if over then
			for _, piece in pieces do
				piece.part.Transparency = 1
			end
			return
		end
		if not held.root.Parent or not body.Parent then
			return
		end
		local beside = eyes and t > INTO
		local frame = if beside then toRest(t, body.Position.Y - 3) else body.CFrame * flight(t)
		-- it waits until the real one has come up from the hand, or its owner does something else with it
		if
			beside
			and t > FORMED
			and (
				(held.root.Position - frame.Position).Magnitude < 0.25
				or not (Worn.standsIn(held.char) and mine(held.char))
				or t > LONGEST - 0.1
			)
		then
			-- the real one is drawn again only at its next step, so this one stays for one more frame
			over = true
			Worn.standIn(held.char, false)
			return
		end
		if not beside and t > HAND - 0.12 then
			frame = frame:Lerp(held.root.CFrame, Stage.ease(t, HAND - 0.12, FORMED - 0.1))
		end
		for _, piece in pieces do
			local place = Stage.at(piece, frame, 1)
			local rel = body.CFrame:PointToObjectSpace(place.Position)
			local seen = if beside
				then t > COMES and sideNow():PointToObjectSpace(place.Position).Z < -THROUGH
				elseif t < INTO then A:PointToObjectSpace(rel).Z < -THROUGH and B:PointToObjectSpace(rel).Z > THROUGH
				else t > COMES and (t > COMES + 0.16 or C:PointToObjectSpace(rel).Z < -THROUGH)
			-- its way round the wielder goes past the wielder's own eyes
			local gap = (place.Position - workspace.CurrentCamera.CFrame.Position).Magnitude
			local near = if eyes and not beside then math.clamp((6 - gap) / 2, 0, 1) else 0
			piece.part.Transparency = if seen then math.max(piece.veil, near) else 1
			piece.part.CFrame = place
		end
		if t > 0.62 and not rung then -- the turn round the wielder is one long cut
			rung = true
			Cut.slash(function()
				return body.CFrame * (if eyes then EYES_CUT else TURN)
			end, if eyes then 7.3 else 5.6, 0.9, not eyes)
		end
	end, function()
		Worn.standIn(held.char, false)
		for _, piece in pieces do
			Stage.give(piece)
		end
	end)
	task.delay(FORMED - 0.06, function()
		if held.root.Parent then
			local eye = (if eyes then restNow(body.Position.Y - 3) else held.root.CFrame) * Vector3.new(0.1, 4.05, 0)
			Dust.star(eye, 0.9, nil, 0)
			Dust.burst(eye, 13, math.ceil(26 * held.scale), 0.7)
			Worn.blink(held.char)
		end
	end)
	-- the last door shuts under the feet and takes the points back
	task.delay(FORMED - 0.1, function()
		if not body.Parent then
			return
		end
		local floor = Kit.ground(body.Position, 6) + Vector3.new(0, 0.2, 0)
		local flat = CFrame.lookAlong(floor, Vector3.yAxis, body.CFrame.RightVector)
		Doors.open(function()
			return flat
		end, 2.6, 0.3, 8)
		Dust.spill(floor, Vector3.new(0, 13, 0), math.ceil(14 * held.scale), 40)
		Doors.splinters(floor + Vector3.new(0, 0.4, 0), Vector3.yAxis, 9, 13, true)
	end)
end

local pack = {
	form = Stage.GLOW,
	rest = REST,

	wear = function(held: Held, model: Model, _second: Model?)
		return Worn.wear(held.char, held.root, held.scale, model)
	end,

	reveal = reveal,

	-- Every later draw: a door at the shoulder, and the haft is pulled out of it.
	draw = function(held: Held)
		Worn.drawn(held.char)
		local root = rootOf(held.char)
		if root then
			-- In first person the shoulder is behind the eye: there the door stands to the right, where the haft shows up.
			local eyes = mine(held.char)
			local door = if eyes
				then CFrame.lookAlong(Vector3.new(3.7, 0.9, -5.6), Vector3.new(-0.55, 0.1, 0.8))
				else CFrame.lookAlong(Vector3.new(1.1, 1.7, 0.9), Vector3.new(0.5, 0.6, -0.6))
			-- and it opens later, because the way over the shoulder is not seen
			task.delay(if eyes then 0.42 else 0, function()
				if root.Parent then
					Doors.open(function()
						return root.CFrame * door
					end, 1.35, if eyes then 0.3 else 0.2, 5)
				end
			end)
		end
	end,

	swing = function(held: Held, step: number, _clip: WeaponAnims.Clip, speed: number, _full: boolean)
		local near = NEAR[step]
		local root = rootOf(held.char)
		Worn.standIn(held.char, false)
		if not near or not root then
			return
		end
		local rate = math.clamp(speed, 0.75, 2)
		local place = nearOf(step)
		task.delay(math.max(near.at / speed - OPENS, 0), function()
			local model = Worn.model(held.char)
			if model and root.Parent then
				Doors.enter(root, model, place, OPENS, OPENS + near.stays / rate, near.size or 2.25)
			end
		end)
		-- the slit it cuts on its way there
		task.delay(math.max(near.at / speed - 0.1 / rate, 0), function()
			if not root.Parent then
				return
			end
			if near.round then
				local flat = if mine(held.char) then EYES_CUT else CUT
				Cut.slash(function()
					return root.CFrame * flat
				end, 7.3, rate)
			else
				Doors.slit(function()
					return root.CFrame * place
				end, if mine(held.char) then 3.8 else 5.4, rate, true)
			end
		end)
		if near.far > 0 then
			task.delay(near.far / speed, function()
				if root.Parent then
					farOf(root, step, rate)
				end
			end)
		end
	end,

	hit = function(held: Held, target: Model, at: Vector3, step: number, _stab: boolean, heavy: boolean)
		if step == 6 then -- the rest is the storm's
			local middle, size = Dust.box(target)
			local out = rng:NextUnitVector()
			Dust.spill(middle + out * size * 0.4, out * 16, math.ceil(8 * held.scale), 50)
			return
		end
		Dust.flash(target, heavy)
		-- the wielder stands between the camera and the blow: the star sits beside them, on the side the far blade comes from
		local root = rootOf(held.char)
		local side = if root then root.CFrame.RightVector else Vector3.xAxis
		local back = if root then root.CFrame.LookVector else Vector3.zAxis
		local from = if step % 2 == 0 then -1 else 1
		local much = if step == 5 then 2.4 elseif heavy or step == 4 then 1.9 else 1.4
		much *= if mine(held.char) then 0.6 else 1
		local seen = at + side * from * 1.3 - back * 0.4 + Vector3.new(0, 0.8, 0)
		local out = (-side * from + Vector3.new(0, rng:NextNumber(-0.2, 0.5), 0)).Unit
		Dust.star(seen, much, out, math.ceil((if heavy then 18 else 12) * held.scale))
		Dust.spill(seen, out * (if heavy then 27 else 20), math.ceil((if heavy then 16 else 9) * held.scale), 24)
		Doors.splinters(
			seen,
			out + Vector3.new(0, 0.5, 0),
			if heavy or step >= 4 then 8 else 4,
			if heavy then 24 else 17
		)
	end,

	storm = function(held: Held, at: Vector3, caught: { Model })
		Storm.call(held.char, at, caught, held.scale)
	end,

	raise = function(held: Held)
		Worn.raise(held.char)
	end,

	block = function(held: Held, kind: string, _mine: boolean)
		Worn.struck(held.char, kind)
		Voice.struck(held.root.Position, kind)
	end,

	voice = Voice,
}

task.delay(1, Stage.warm) -- after everything else that starts with the game
task.delay(1, Voice.warm)

return pack
