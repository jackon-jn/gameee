--!strict
-- The pair of demon arms that belongs to a wielder: they float beside the shoulders, repeat every punch a moment after
-- it, stand in front as a gate while blocking, and fold away behind the back. All places below are in the space of the
-- wielder's body: x to the right, y up, z backwards, written for the right arm and mirrored for the left.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Client = script.Parent.Parent.Parent
local Feel = require(Client.Feel)
local ViewAngle = require(Client.ViewAngle)

local Arms = require(script.Parent.Arms)
local Force = require(script.Parent.Force)
local Stage = require(script.Parent.Stage)

local Worn = {}

local SIZE = 1.05
local GROWN = 0.7 -- how much larger they are as a gate: it must be seen past the wielder's back
local ECHO = 0.09 -- seconds between the wielder's fist and the demon's
local LOST = 0.3 -- seconds without a sign from the weapon until the arms go
local FLOOR = -2.9 -- the ground, in body space
local VEIL = 0.1
local HIGH = 3.3 -- how high a raised fist hangs before the wielder's own eyes (they are at 1.5)
local WIDE = 2.9 -- how far beside the target each fist of the smash lands
local SHINE = 4.2 -- brightness of the lights they carry

local v = Vector3.new

-- One pose on the way of an arm. `aim`: `at` is measured from the point that is struck, for the front of the fist.
-- `how`: "in" gathers speed, "out" loses it, "line" is even, else soft at both ends. `event`: what happens when it is reached.
type Key = {
	t: number,
	at: Vector3,
	way: Vector3,
	back: Vector3,
	curl: number,
	how: string?,
	aim: boolean?,
	event: ((arm: Arms.Arm, frame: CFrame) -> ())?,
	gust: number?, -- the air it tears on the way to this key: how much
	grow: number?, -- how large the arm is here, 1 its own size
}
type Track = { keys: { Key }, start: number, speed: number, from: CFrame, curl: number, grow: number, done: number }
type Side = { side: number, arm: Arms.Arm?, track: Track?, pose: CFrame, curl: number, grow: number }

export type Rig = {
	char: Model,
	root: BasePart,
	scale: number,
	seen: number, -- when the weapon last spoke
	goal: number,
	shown: number, -- 0 folded behind the back, 1 there
	quick: number, -- seconds they need to unfold
	gate: number, -- 0 at rest, 1 closed in front
	pushed: number, -- a hit on the gate
	struck: number, -- the hand that caught it: 1 right, -1 left
	broken: number, -- the clock until which there is no gate
	kept: number, -- the clock until which the first draw or a struck gate keeps them out
	lights: { PointLight },
	lag: Vector3, -- how far they trail behind the body
	last: Vector3,
	sides: { Side },
	target: Model?,
	point: Vector3?, -- where the present blow lands, in the world
	alive: boolean,
}

local rigs: { [Model]: Rig } = {}

local UP = Vector3.yAxis

local function own(rig: Rig): boolean
	return rig.char == Players.LocalPlayer.Character
end

local function mirror(at: Vector3, side: number): Vector3
	return v(at.X * side, at.Y, at.Z)
end

local function look(side: number, at: Vector3, way: Vector3, back: Vector3): CFrame
	return Arms.look(mirror(at, side), mirror(way, side), mirror(back, side))
end

local function sizeOf(rig: Rig): number
	return SIZE * math.clamp(rig.root.Size.Y / 2, 0.8, 2)
end

local function bodyFrame(rig: Rig): CFrame
	if own(rig) and ViewAngle.first() then -- the head leans far in a blow: the view is what counts
		local eye = workspace.CurrentCamera.CFrame
		local flat = eye.LookVector * v(1, 0, 1)
		if flat.Magnitude > 0.05 then
			return CFrame.lookAlong(eye.Position - v(0, 1.5, 0), flat.Unit)
		end
	end
	local ahead = rig.root.CFrame.LookVector * v(1, 0, 1)
	return CFrame.lookAlong(rig.root.Position, if ahead.Magnitude > 0.05 then ahead.Unit else -Vector3.zAxis)
end

-- The struck point in body space.
local function aimOf(rig: Rig, body: CFrame): Vector3
	local target = rig.target
	if target and target.Parent then
		local middle, size = Force.box(target)
		local flat = (middle - body.Position) * v(1, 0, 1)
		local reach = math.max(flat.Magnitude - math.min(size.X, size.Z) * 0.35, 2.4)
		local y = math.clamp(body.Position.Y + 0.6, middle.Y - size.Y * 0.4, middle.Y + size.Y * 0.4)
		rig.point = body.Position + (if flat.Magnitude > 0.1 then flat.Unit else body.LookVector) * reach
		rig.point = v((rig.point :: Vector3).X, y, (rig.point :: Vector3).Z)
	end
	local point = rig.point
	return if point then body:PointToObjectSpace(point) else v(0, 0.5, -7)
end

local function rest(side: number, breath: number): CFrame
	local beat = math.sin(breath + side)
	return look(side, v(3.5 + 0.1 * beat, 1.75 + 0.22 * beat, 0.7), v(-0.16, 1, -0.42 + 0.05 * beat), v(0.5, 0.25, 1))
end

-- Before the wielder's own eyes they hover at both edges of the view, claws towards the enemy.
local function eyesRest(side: number, breath: number): CFrame
	local beat = math.sin(breath + side)
	return look(side, v(5.3 + 0.1 * beat, 0.5 + 0.18 * beat, -5.6), v(-0.3, 0.75, -0.6), v(0.45, 0.6, 0.7))
end

local GATE_WAY, GATE_BACK = v(-0.1, 1, -0.08), v(0.12, 0, 1)

local function gate(side: number, pushed: number, first: boolean): CFrame
	-- two open hands side by side: before the wielder's own eyes they stand further out, with a gap to look through
	local at = if first then v(2.3, -0.8, -4.8) else v(2, 0.3, -2.5)
	return look(
		side,
		at + v(0.25 * pushed, 0, 1.1 * pushed),
		GATE_WAY + v(0, 0, 0.45 * pushed),
		GATE_BACK * v(-1, 1, -1)
	)
end

local function eased(u: number, how: string?): number
	if how == "in" then
		return u ^ 2.6
	elseif how == "out" then
		return 1 - (1 - u) ^ 3
	elseif how == "line" then
		return u
	end
	return u * u * (3 - 2 * u)
end

local function drop(rig: Rig)
	rig.alive = false
	for _, light in rig.lights do
		if light.Parent then
			light.Parent:Destroy()
		end
	end
	if rigs[rig.char] == rig then
		rigs[rig.char] = nil
	end
	for _, one in rig.sides do
		if one.arm then
			Arms.drop(one.arm)
			one.arm = nil
		end
	end
end

-- Where a track has the arm now, how closed its hand is and how large it is; nil when it is over.
local function follow(
	rig: Rig,
	one: Side,
	track: Track,
	body: CFrame,
	aim: Vector3,
	first: boolean
): (CFrame?, number, number)
	local now = (os.clock() - track.start) * track.speed
	local size = sizeOf(rig)
	local before, since, curl, grow = track.from, 0, track.curl, track.grow
	for i, key in track.keys do
		local large = key.grow or 1
		local at, way = mirror(key.at, one.side), mirror(key.way, one.side)
		if first and key.aim and key.at.Y > -2 then -- the forearm comes in from the side, beside the view
			way = way.Unit - v(0.35 * one.side, 0, 0)
		end
		if key.aim then
			at += aim - way.Unit * Arms.KNUCKLES * size * large
		end
		if first then -- the eyes stand between the arms: a blow comes in from the edge of the view, not out of the head
			if key.aim then
				at += v(0.8 * one.side, if key.at.Y < -2 then 0 else 0.5, 0)
			else
				at += v(1.4 * one.side, 0, -math.max(key.at.Z + 3, 0))
				if at.Y > HIGH then -- raised fists hang in the upper part of the view and are seen to fall
					at = v(at.X, HIGH, math.min(at.Z, -6.5))
				end
			end
		end
		local goal = Arms.look(at, way, mirror(key.back, one.side))
		if now < key.t then
			if key.gust and track.done < i - 0.5 then
				track.done = i - 0.5
				Force.gust(function()
					return if one.arm and rig.alive then one.arm.frame else nil
				end, size * large, (key.t - since) / track.speed, key.gust)
			end
			local u = eased((now - since) / (key.t - since), key.how)
			return before:Lerp(goal, u), curl + (key.curl - curl) * u, grow + (large - grow) * u
		end
		if track.done < i then
			track.done = i
			if key.event and one.arm then
				key.event(one.arm, body * goal)
			end
		end
		before, since, curl, grow = goal, key.t, key.curl, large
	end
	return nil, 0, 1
end

local function step(rig: Rig, dt: number)
	local now = os.clock()
	if now - rig.seen > LOST or not rig.root:IsDescendantOf(workspace) then
		rig.goal = 0
		if rig.shown <= 0.01 or not rig.root:IsDescendantOf(workspace) then
			return drop(rig)
		end
	end
	rig.shown = math.clamp(rig.shown + dt / (if rig.goal > 0 then rig.quick else -0.45), 0, 1)
	if rig.shown <= 0.01 and rig.goal == 0 then
		for _, one in rig.sides do
			if one.arm then
				Arms.drop(one.arm)
				one.arm, one.track = nil, nil
			end
		end
		return
	end
	local first = own(rig) and ViewAngle.first()
	local body = bodyFrame(rig)
	local size = sizeOf(rig)

	-- they trail a little behind a moving body
	local moved = body.Position - rig.last
	rig.last = body.Position
	if moved.Magnitude < 20 then
		rig.lag -= moved * 0.5
	end
	rig.lag *= math.exp(-9 * dt)
	if rig.lag.Magnitude > 1.1 then
		rig.lag = rig.lag.Unit * 1.1
	end

	local closed = rig.char:GetAttribute("Blocking") == true and now > rig.broken
	rig.gate = math.clamp(rig.gate + dt / (if closed then 0.1 else -0.22), 0, 1)
	rig.pushed *= math.exp(-8 * dt)
	local aim = aimOf(rig, body)
	local out = Stage.ease(rig.shown, 0, 1)
	for i, light in rig.lights do
		-- the third hangs over the wielder's own head: enough to read it, not to bleach it
		light.Brightness = SHINE * Stage.dusk() * out * (if i > 2 then 0.55 else 1)
		-- the first two go where the arms go, so that a striking arm is not a black one
		local one = rig.sides[i]
		if one and one.arm then
			local lamp = light.Parent :: Attachment
			lamp.WorldPosition = one.arm.frame * v(-1.3 * one.side, 0, 0) + UP * 1.6
			-- low over the ground it would only paint the grass orange
			light.Brightness *= math.clamp((lamp.WorldPosition.Y - rig.root.Position.Y - FLOOR - 4.6) / 1.4, 0, 1)
			for _, part in one.arm.parts do
				Stage.burn(part)
			end
		end
	end
	for _, one in rig.sides do
		if not one.arm then
			one.arm = Arms.make(one.side, math.max(rig.scale, 0.5))
			one.pose = look(one.side, v(1.2, -0.4, 1.5), v(0.1, -1, 0.3), v(0, 0, 1))
		end
		local arm = one.arm
		if not arm then
			continue -- the model is not loaded yet
		end
		local pose, curl, veil = rest(one.side, now * 2.1), 0.25 + 0.12 * math.sin(now * 1.3 + one.side), VEIL
		if first then
			pose = eyesRest(one.side, now * 2.1)
		end
		pose = CFrame.new(body:VectorToObjectSpace(rig.lag)) * pose
		if rig.gate > 0 then
			local u = eased(rig.gate, "out")
			pose, curl =
				pose:Lerp(gate(one.side, rig.pushed * (if one.side == rig.struck then 1.7 else 0.4), first), u),
				curl + (-0.7 - curl) * u
			veil = VEIL + 0.05 * u
		end
		local track, grow = one.track, 1
		if track then
			local way, close, large = follow(rig, one, track, body, aim, first)
			if way then
				pose, curl, veil, grow = way, close, VEIL, large
			else -- the way back is the same path every time: from the last key to rest
				local final = track.keys[#track.keys].t / track.speed
				local home = Stage.ease(now - track.start - final, 0, 0.34)
				pose, curl = one.pose:Lerp(pose, 0.08 + 0.92 * home), one.curl + (curl - one.curl) * home
				grow = one.grow + (1 - one.grow) * home
				if home >= 1 then
					one.track = nil
				end
			end
		end
		one.pose, one.curl, one.grow = pose, curl, grow
		if rig.shown < 1 and not track then
			local folded = look(one.side, v(1.1, -0.6, 1.3), v(0.15, -1, 0.35), v(0.1, 0, 1))
			pose = folded:Lerp(pose, out)
		end
		local world = body * pose
		-- before the wielder's own eyes the poses keep out of the way; a camera close behind may stand in an arm
		local hidden = not first
			and own(rig)
			and not (Stage.clear(world.Position, 3) and Stage.clear(world * v(0, -2 * size, 0), 3))
		Arms.pose(
			arm,
			world,
			size
				* grow
				* (if one.track then 0.45 + 0.55 * out else out)
				* (1 + GROWN * (if one.track then 0 else rig.gate)),
			curl,
			veil,
			hidden,
			dt
		)
	end
end

function Worn.of(char: Model, root: BasePart, scale: number): Rig
	local known = rigs[char]
	if known and known.alive and known.root == root then
		return known
	end
	if known then
		drop(known)
	end
	local function side(which: number): Side
		return { side = which, pose = CFrame.new(), curl = 0, grow = 1 }
	end
	local rig: Rig = {
		char = char,
		root = root,
		scale = scale,
		seen = os.clock(),
		goal = 0,
		shown = 0,
		quick = 0.3,
		gate = 0,
		pushed = 0,
		struck = 1,
		broken = 0,
		kept = 0,
		-- high and short: one goes with each arm, one stands over the wielder; they hardly reach the grass
		lights = {
			Stage.light(root, v(3, 4, 0), 5.5),
			Stage.light(root, v(-3, 4, 0), 5.5),
			Stage.light(root, v(0, 5, 0.6), 6.4),
		},
		lag = Vector3.zero,
		last = root.Position,
		sides = { side(1), side(-1) },
		alive = true,
	}
	rigs[char] = rig
	local link: RBXScriptConnection
	link = RunService.PreRender:Connect(function(dt)
		if rig.alive then
			step(rig, dt)
		else
			link:Disconnect()
		end
	end)
	return rig
end

function Worn.get(char: Model): Rig?
	return rigs[char]
end

-- Sends one arm (1 right, -1 left) along `keys`.
local function send(rig: Rig, which: number, keys: { Key }, speed: number)
	for _, one in rig.sides do
		if one.side == which then
			one.track = {
				keys = keys,
				start = os.clock(),
				speed = speed,
				from = one.pose,
				curl = one.curl,
				grow = one.grow,
				done = 0,
			}
		end
	end
end

type Worn = { step: (dt: number, goal: number, power: number) -> (), drop: () -> () }

-- A gauntlet as its wielder's own eyes see it: smaller, with the demon's forearm in the cuff (the wielder's arm is not
-- drawn there), and gone while the demon's own hands are the guard.
local EYES = 0.7 -- its size there
local FORE, SEAT = 0.8, v(0, -1.05, 0) -- the forearm against the gauntlet, and where its wrist sits in the cuff
type Cuff = {
	part: BasePart,
	weld: Weld,
	offset: CFrame,
	middle: Vector3,
	full: Vector3,
	sleeve: { Sleeve },
	seat: CFrame, -- where the weld has it without `keep`
	there: number, -- 1 solid, 0 gone
	moved: Vector3, -- by `keep`, as the eye sees it
}
type Sleeve = { piece: Stage.Piece, size: number, wrist: Vector3, weld: Weld, seat: CFrame }

local function cuffs(models: { Model }): { Cuff }
	local list: { Cuff } = {}
	for i, model in models do
		for _, part in model:GetChildren() do
			local middle, held = part:GetAttribute("Middle") :: Vector3?, part:FindFirstChildWhichIsA("Weld")
			if not (part:IsA("BasePart") and middle and held) then
				continue
			end
			local cuff: Cuff = {
				part = part,
				weld = held,
				offset = held.C0 * CFrame.new(-middle),
				middle = middle,
				full = part.Size,
				sleeve = {},
				seat = held.C0,
				there = 1,
				moved = Vector3.zero,
			}
			local seats: { { name: string, size: number, seat: Vector3 } } = {
				{ name = "Tail", size = 1, seat = Vector3.zero },
				{ name = if i == 1 then "Arm" else "ArmL", size = FORE, seat = SEAT },
			}
			for _, one in seats do
				local piece = Stage.take(one.name)
				if piece then
					local weld = Instance.new("Weld")
					weld.Part0, weld.Part1, weld.Parent = held.Part0, piece.part, piece.part
					piece.part.Anchored, piece.part.Transparency = false, 1
					piece.part.Parent = model.Parent
					table.insert(
						cuff.sleeve,
						{ piece = piece, size = one.size, wrist = one.seat, weld = weld, seat = CFrame.identity }
					)
				end
			end
			table.insert(list, cuff)
		end
	end
	return list
end

local function fit(cuff: Cuff, size: number)
	cuff.part.Size = cuff.full * size
	cuff.seat = cuff.offset * CFrame.new(cuff.middle * size)
	cuff.weld.C0 = cuff.seat
	for _, one in cuff.sleeve do
		one.seat = cuff.offset * CFrame.new(one.wrist * size) * Stage.at(one.piece, CFrame.identity, one.size * size)
	end
end

-- How far a gauntlet at `at` moves to stay in the wielder's own view: never beside or behind the eye, where only shreds
-- of it would show; arms thrown up over the head stay in the upper corners, beside the demon's fists.
local NEAREST = 2.5
local function keep(at: Vector3, side: number): Vector3
	local eye = workspace.CurrentCamera.CFrame
	local seen = eye:PointToObjectSpace(at)
	local z = math.min(seen.Z, -NEAREST)
	local raised = math.clamp(seen.Y / z / -0.4, 0, 1)
	local x = math.clamp(seen.X, 0.8 * z, -0.8 * z)
	x += (-1.05 * z * side - x) * raised
	local held = v(x, math.clamp(seen.Y, 0.75 * z, -0.4 * z), z)
	return held - seen
end

-- On the back the two lie side by side, flat, knuckles down (the common place for a blade would let them float beside
-- the head). Torso space, for the right one.
local LIE = { at = v(0.66, -0.42, 1), way = v(-0.2, -1, 0.04), back = v(0.12, 0, 1), seconds = 0.2 }
type Lying = { step: (dt: number, on: boolean) -> (), home: () -> BasePart? }

local function lying(torso: BasePart, models: { Model }): Lying
	type One = { part: BasePart, weld: Weld, home: BasePart?, seat: CFrame, place: CFrame }
	local list: { One } = {}
	for i, model in models do
		for _, part in model:GetChildren() do
			local middle, held = part:GetAttribute("Middle") :: Vector3?, part:FindFirstChildWhichIsA("Weld")
			if part:IsA("BasePart") and middle and held then
				local place = look(if i == 1 then 1 else -1, LIE.at, LIE.way, LIE.back) * CFrame.new(middle)
				table.insert(list, { part = part, weld = held, home = held.Part0, seat = held.C0, place = place })
			end
		end
	end
	local laid = 0
	return {
		home = function()
			return if list[1] then list[1].home else nil
		end,
		step = function(dt, on)
			local was = laid
			laid = math.clamp(laid + (if on then dt else -dt) / LIE.seconds, 0, 1)
			for _, one in list do
				local home = one.home
				if laid <= 0 or not home then
					if was > 0 then
						one.weld.Part0, one.weld.C0 = home, one.seat
					end
					continue
				end
				if was <= 0 then
					one.seat, one.weld.Part0 = one.weld.C0, torso
				end
				local from = torso.CFrame:Inverse() * home.CFrame * one.seat
				one.weld.C0 = if laid >= 1 then one.place else from:Lerp(one.place, eased(laid))
			end
		end,
	}
end

-- The copies that are worn on the back while the weapon is in the bag.
function Worn.lie(root: BasePart, models: { Model })
	local weld = root:FindFirstChildWhichIsA("Weld")
	local torso = weld and weld.Part0
	local all = if torso then lying(torso, models) else nil
	return {
		step = function(dt: number, _goal: number, _power: number)
			if all then
				all.step(dt, true)
			end
		end,
		drop = function() end,
	}
end

function Worn.wear(char: Model, root: BasePart, scale: number, models: { Model }): Worn
	local list: { Cuff } = if char == Players.LocalPlayer.Character then cuffs(models) else {}
	local was = false
	local torso = char:FindFirstChild("Torso")
	local bed = if torso and torso:IsA("BasePart") then lying(torso, models) else nil
	return {
		step = function(dt, goal, _power)
			local rig = Worn.of(char, root, scale)
			for _, model in models do
				for _, part in model:GetChildren() do
					if part:IsA("BasePart") then
						Stage.burn(part)
					end
				end
			end
			local now = os.clock()
			rig.seen, rig.goal = now, if now < rig.kept then 1 else goal
			if bed and torso and torso:IsA("BasePart") then -- behind the body: it is being put away
				local hand = bed.home()
				bed.step(dt, goal <= 0 and hand ~= nil and (torso.CFrame:Inverse() * hand.CFrame).Z > 0.3)
			end
			local first = #list > 0 and ViewAngle.first()
			if first ~= was then
				was = first
				for _, cuff in list do
					fit(cuff, if first then EYES else 1)
					cuff.part.Transparency = 0
					for _, one in cuff.sleeve do
						one.piece.part.Transparency = 1
					end
				end
			end
			if first then
				for _, cuff in list do
					local host = cuff.weld.Part0
					if not host or host == torso then -- `lying` has it on the back
						continue
					end
					local by = keep((host.CFrame * cuff.seat).Position, if cuff == list[1] then 1 else -1)
					cuff.moved = cuff.moved:Lerp(by, 1 - math.exp(-22 * dt))
					local shift = CFrame.new(
						host.CFrame:VectorToObjectSpace(workspace.CurrentCamera.CFrame:VectorToWorldSpace(cuff.moved))
					)
					cuff.weld.C0 = shift * cuff.seat
					cuff.there = math.clamp(cuff.there + (if rig.gate > 0.3 then -dt else dt) / 0.05, 0, 1)
					local veil = 1 - cuff.there
					cuff.part.Transparency = veil
					for _, one in cuff.sleeve do
						one.weld.C0 = shift * one.seat
						one.piece.part.Transparency = veil
						one.piece.part.LocalTransparencyModifier = cuff.part.LocalTransparencyModifier
					end
				end
			end
		end,
		drop = function()
			for _, cuff in list do
				for _, one in cuff.sleeve do
					one.piece.part:Destroy()
				end
			end
			local rig = rigs[char]
			if rig then
				rig.goal = 0 -- they fold away by themselves
			end
		end,
	}
end

-- What the arms are to strike in this blow.
function Worn.aim(char: Model, target: Model)
	local rig = rigs[char]
	if rig then
		rig.target = target
	end
end

-- The blows -----------------------------------------------------------------------------------------------------------

-- `turn`: the lean of the claw marks, in degrees.
local function landing(rig: Rig, size: number, turn: number): (Arms.Arm, CFrame) -> ()
	return function(arm, _frame)
		local met = rig.target
		local frame = arm.frame
		local at = frame * v(0, Arms.KNUCKLES * arm.size, 0)
		local out = frame.UpVector
		if met and met.Parent then
			-- The claw marks go across the target's shoulder on this arm's side, at the height of its chest: from behind
			-- the wielder's own body and head hide the middle of a target.
			local body = bodyFrame(rig)
			local there = body:PointToObjectSpace(at)
			local first = own(rig) and ViewAngle.first()
			local mark = body * v(arm.side * (if first then 0.9 else 2.3), 0.4, there.Z) - at
			Force.contact(at, out, size, rig.scale, turn, mark)
			Force.flash(met, 0.16)
			if own(rig) then
				Feel.shake(0.16 * size, at, 40)
			end
		else -- the air alone
			Force.crown(at, out, size * 0.7)
		end
	end
end

-- A straight punch that lands at `t`, from `high` studs above the shoulder.
local function straight(rig: Rig, t: number, wind: number, size: number, high: number, turn: number): { Key }
	return {
		{
			t = t - wind,
			at = v(2.1, 2.3 + high, 1.4),
			way = v(-0.1, -0.15, -1),
			back = v(0.3, 1, 0),
			curl = 1,
			how = "out",
		},
		{
			t = t,
			at = v(0.45, 0.35 + high * 0.3, 0),
			way = v(-0.2, -0.04 - high * 0.12, -1),
			back = v(0, 1, 0),
			curl = 1,
			how = "in",
			aim = true,
			gust = 3,
			event = landing(rig, size, turn),
		},
		{
			t = t + 0.07,
			at = v(0.4, 0.3, -0.35),
			way = v(-0.2, -0.05, -1),
			back = v(0, 1, 0),
			curl = 1,
			how = "out",
			aim = true,
		},
		{ t = t + 0.2, at = v(2.4, 1.1, -3.4), way = v(-0.1, 0.2, -1), back = v(0.3, 1, 0), curl = 0.3 },
	}
end

-- An arm swings flat from behind its own side (90 degrees is beside, 0 ahead) through the target, `low` studs lower,
-- and comes home the way it went, round the outside.
local function sweep(rig: Rig, t0: number, t1: number, reach: number, low: number, turn: number): { Key }
	local keys: { Key } = {}
	local steps = 7
	for i = 0, steps do
		local a = math.rad(125 - 165 * i / steps)
		local out = v(math.sin(a), 0, -math.cos(a))
		local along = v(-math.cos(a), 0, -math.sin(a))
		table.insert(keys, {
			t = t0 + (t1 - t0) * (i / steps) ^ 0.8,
			at = out * reach + v(0, 0.35 + 0.5 * math.cos(a) - low, 0),
			way = out * 0.75 + along * 0.8,
			back = v(0, 1, 0),
			curl = 1,
			how = "line",
			gust = if i > 1 and i < 6 then 3 else nil,
			event = if i == 5 then landing(rig, 1.25, turn) else nil,
			grow = 1 + 0.2 * math.sin(i / steps * math.pi),
		})
	end
	table.insert(keys, {
		t = t1 + 0.22,
		at = v(3.5, 0.7 - low * 0.5, -3.4),
		way = v(0.1, 0.25, -1),
		back = v(0.3, 1, 0),
		curl = 0.3,
	})
	return keys
end

local function eruption(rig: Rig, size: number): (Arms.Arm, CFrame) -> ()
	return function(_, frame)
		Force.crack(frame.Position, 4.5 * size, 1.4)
		Force.shards(frame.Position, UP, 5 * rig.scale, 24, size)
	end
end

-- Every blow of the combo, a moment after the wielder's own. `hits`: seconds at which the wielder's fists land.
function Worn.punch(char: Model, blow: number, hits: { number }, speed: number)
	local rig = rigs[char]
	if not rig then
		return
	end
	rig.target, rig.point = nil, nil
	local t = hits[1] + ECHO
	if blow == 1 then
		send(rig, -1, straight(rig, t, 0.12, 0.95, 0.2, 38), speed)
	elseif blow == 2 then
		send(rig, 1, straight(rig, t, 0.12, 1.05, 0.6, -38), speed)
	elseif blow == 3 then -- both arms close on the target from the sides, one behind the other
		send(rig, 1, sweep(rig, t - 0.2, t + 0.06, 5, 0, -72), speed)
		send(rig, -1, sweep(rig, t - 0.14, t + 0.12, 4.6, 0.9, 72), speed)
	elseif blow == 4 then -- out of the ground beside the target, up under the chin
		send(rig, -1, {
			{
				t = t - 0.2,
				at = v(2.8, FLOOR - 2, -3.5),
				way = v(-0.1, -1, -0.4),
				back = v(0, 0.3, -1),
				curl = 1,
				how = "in",
			},
			{
				t = t - 0.1,
				at = v(2.7, -4.4, 0.6),
				way = v(-0.12, 1, -0.2),
				back = v(0, 0.2, -1),
				curl = 1,
				aim = true,
				event = eruption(rig, 1),
			},
			{
				t = t,
				at = v(1.5, 0.4, 0.3),
				way = v(-0.35, 1, -0.12),
				back = v(0, 0.1, -1),
				curl = 1,
				how = "in",
				aim = true,
				gust = 3,
				event = landing(rig, 1.2, 8),
				grow = 1.25,
			},
			{
				t = t + 0.14,
				at = v(1.3, 4.6, 0.6),
				way = v(-0.1, 1, 0.1),
				back = v(0, -0.1, -1),
				curl = 1,
				how = "out",
				aim = true,
				grow = 1.25,
			},
			{ t = t + 0.3, at = v(2.6, 4.2, -1), way = v(-0.1, 1, -0.2), back = v(0.4, 0, 1), curl = 0.2 },
		}, speed)
	elseif blow == 5 then -- both fists, from above into the ground left and right of the target
		for _, side in { 1, -1 } do
			send(rig, side, {
				{
					t = t - 0.24,
					at = v(2, 6.2, 0.4),
					way = v(-0.25, 1, 0.35),
					back = v(0.3, 0.3, 1),
					curl = 1,
					how = "out",
				},
				{
					t = t - 0.12,
					at = v(2, 7, 0.6),
					way = v(-0.2, 1, 0.5),
					back = v(0.2, 0.4, 1),
					curl = 1,
					grow = 1.3,
				},
				{
					t = t,
					at = v(WIDE, -3.2, 0),
					way = v(-0.1, -1, -0.45),
					back = v(0.1, 0.4, -1),
					curl = 1,
					how = "in",
					aim = true,
					gust = 5,
					grow = 1.6,
					event = if side == 1 then Worn.quake(rig, 1.35) else nil,
				},
				{
					t = t + 0.26,
					at = v(WIDE, -3.35, 0),
					way = v(-0.1, -1, -0.4),
					back = v(0.1, 0.4, -1),
					curl = 1,
					aim = true,
					grow = 1.6,
				},
				{ t = t + 0.46, at = v(3.4, 0.4, -2.8), way = v(0, 0.4, -1), back = v(0.4, 1, 0.3), curl = 0 },
			}, speed)
		end
	else -- the wielder's own part of the storm: right, left, right, left, right, then the overhand
		local right, left = {}, {}
		local low = own(rig) and ViewAngle.first() -- from below, so that the head of the target stays free
		for i, hit in hits do
			local high = if low then -1.6 else 0.2 + 0.5 * (i % 3)
			for _, key in straight(rig, hit + 0.06, 0.09, 0.8, high, 30 - 60 * (i % 2)) do
				table.insert(if i % 2 == 1 then right else left, key)
			end
		end
		table.sort(right, function(a: Key, b: Key)
			return a.t < b.t
		end)
		table.sort(left, function(a: Key, b: Key)
			return a.t < b.t
		end)
		send(rig, 1, right, speed)
		send(rig, -1, left, speed)
	end
end

-- The ground breaks where both fists came down.
function Worn.quake(rig: Rig, size: number): (Arms.Arm, CFrame) -> ()
	return function(_, _frame)
		local body = bodyFrame(rig)
		local aim = aimOf(rig, body)
		local at = body * v(aim.X, FLOOR, aim.Z)
		Force.ground(at, size, rig.scale, 2.2)
		for _, side in { 1, -1 } do
			local right = body.RightVector * side
			local fist = at + right * WIDE
			Force.crack(fist, 5 * size, 2)
			Force.shards(fist + v(0, 0.6, 0), UP + right * 0.5, 7 * rig.scale, 34, 1.4)
			Force.embers(fist, UP + right * 0.6, 12 * rig.scale, 1.2)
			for i = 0, 1 do -- fangs run outwards from each fist, the second larger
				local out = (right + body.LookVector * (0.3 + 0.4 * i)).Unit
				task.delay(0.05 * i, function()
					Force.fangs(fist + out * (1.8 + 2.7 * i), math.atan2(out.X, out.Z), 1.05 + 0.45 * i, 0.75)
				end)
			end
		end
		local target = rig.target
		if target and target.Parent then
			Force.star((Force.box(target)), 2)
			Force.flash(target, 0.25)
		end
		if own(rig) then
			Feel.shake(0.7, at, 50)
		end
	end
end

-- Showing them -------------------------------------------------------------------------------------------------------

-- The same before the wielder's own eyes: claws up left and right, shut to fists in the view, flung open to its edges.
local function risen(rig: Rig, formed: number): { Key }
	local function key(t: number, at: Vector3, way: Vector3, curl: number, how: string?): Key
		return { t = t, at = at, way = way, back = v(0.3, 0, 1), curl = curl, how = how }
	end
	local up = key(0.1, v(1.8, -5, -6), UP, 1, "in")
	up.event = eruption(rig, 0.8)
	return {
		up,
		key(0.3, v(1.7, -0.5, -6), v(0.1, 1, -0.1), -0.9, "out"),
		key(0.55, v(1.6, -0.35, -5.9), v(-0.02, 1, -0.05), -0.4),
		key(0.78, v(0.5, -0.9, -5.4), v(-0.12, 1, -0.15), 1),
		key(formed - 0.06, v(0.35, -0.85, -5.4), v(-0.12, 1, -0.15), 1),
		key(formed + 0.12, v(2.8, 0.2, -6), v(0.4, 1, -0.2), -1, "out"),
		key(formed + 0.4, v(3, 0.2, -5.8), v(0.2, 1, -0.4), -0.5),
	}
end

-- The first draw: the arms tear out of the ground on both sides, reach over the shoulders and close round the wielder's
-- fists; at `formed` they fling open and the gauntlets are on.
function Worn.rise(char: Model, root: BasePart, scale: number, formed: number)
	local rig = Worn.of(char, root, scale)
	local first = own(rig) and ViewAngle.first()
	rig.seen, rig.goal, rig.quick, rig.shown = os.clock(), 1, 0.05, 0.5
	rig.kept = os.clock() + formed + 0.5
	for _, side in { 1, -1 } do
		for _, one in rig.sides do
			one.pose =
				look(one.side, if first then v(3, FLOOR - 4.4, -6) else v(3, FLOOR - 4.4, -0.8), UP, v(0.3, 0, 1))
			one.curl = 1
		end
		send(
			rig,
			side,
			if first
				then risen(rig, formed)
				else {
					{
						t = 0.1,
						at = v(3, FLOOR - 1.6, -0.8),
						way = v(0, 1, 0),
						back = v(0.3, 0, 1),
						curl = 1,
						how = "in",
						event = eruption(rig, 1.1),
					},
					{
						t = 0.34,
						at = v(3.3, 2.6, -0.7),
						way = v(0.12, 1, -0.15),
						back = v(0.4, 0, 1),
						curl = -0.9,
						how = "out",
					},
					{ t = 0.5, at = v(3.2, 2.9, -0.4), way = v(0.05, 1, -0.1), back = v(0.4, 0, 1), curl = -0.5 },
					{
						t = 0.78,
						at = v(1.6, 0.85, -1.1),
						way = v(-0.12, -0.12, -1),
						back = v(0.25, 1, 0),
						curl = 0.55,
					},
					{
						t = formed - 0.06,
						at = v(1.45, 0.75, -1.2),
						way = v(-0.12, -0.12, -1),
						back = v(0.25, 1, 0),
						curl = 0.8,
					},
					{
						t = formed + 0.12,
						at = v(4.3, 2.3, -0.6),
						way = v(0.55, 0.85, -0.2),
						back = v(0.5, -0.2, 1),
						curl = -1,
						how = "out",
					},
					{
						t = formed + 0.4,
						at = v(4.2, 2.2, -0.4),
						way = v(0.4, 0.9, -0.2),
						back = v(0.5, -0.1, 1),
						curl = -0.6,
					},
				},
			1
		)
	end
end

function Worn.unfold(char: Model, root: BasePart, scale: number)
	local rig = Worn.of(char, root, scale)
	rig.seen, rig.goal, rig.quick = os.clock() + 0.3, 1, 0.3
end

-- The gate was struck: "blockHit", "parry" or "guardBreak".
function Worn.struck(char: Model, kind: string)
	local rig = rigs[char]
	if not rig then
		return
	end
	if rig.shown < 0.5 then -- struck while the weapon is still on the back: the arms are there at once
		rig.quick, rig.shown = 0.05, 0.5
	end
	rig.goal, rig.kept = 1, math.max(rig.kept, os.clock() + 0.6)
	local body = bodyFrame(rig)
	local at, ahead = body * v(0, 0.9, -3), body.LookVector
	local first = own(rig) and ViewAngle.first()
	local far = if first then -5.6 else -4.4 -- where the palms strike
	if kind == "guardBreak" then -- thrown wide apart
		rig.broken = os.clock() + 0.9
		for _, side in { 1, -1 } do
			send(rig, side, {
				{
					t = 0.12,
					at = v(4.8, 1.8, 0.4),
					way = v(1, 0.6, 0.2),
					back = v(0.3, -0.6, 1),
					curl = -1,
					how = "out",
				},
				{ t = 0.55, at = v(4.4, 0.2, 0.8), way = v(0.7, 0.2, 0.1), back = v(0.4, -0.4, 1), curl = -0.3 },
			}, 1)
		end
		Force.shards(at, UP, 12 * rig.scale, 26, 1.2)
		Force.embers(at, UP, 16 * rig.scale, 1)
	elseif kind == "parry" then -- both palms strike out and throw the blow back
		rig.broken = os.clock() + 0.35
		for _, side in { 1, -1 } do
			send(rig, side, {
				{
					t = 0.07,
					at = v(1.3, 0.2, far),
					way = v(-0.15, 1, -0.1),
					back = v(-0.1, 0, 1),
					curl = -1,
					how = "out",
				},
				{ t = 0.22, at = v(1.5, 0.2, far + 0.4), way = v(-0.1, 1, -0.1), back = v(-0.1, 0, 1), curl = -0.8 },
			}, 1)
		end
		local front = body * v(0, 0.9, far)
		Force.crown(front, ahead, if first then 1.2 else 2)
		Force.star(front + body.RightVector * 1.6 + v(0, 0.8, 0), 1.3)
		Force.embers(front, ahead, 18 * rig.scale, 1)
		Force.shards(front, ahead, 8 * rig.scale, 34, 1)
	else
		rig.pushed, rig.struck = 1, -rig.struck -- one hand catches it and is driven back, the next time the other
		local palm = body * v(rig.struck * (if first then 1.9 else 1.5), 1.3, if first then -4.9 else -3.1)
		Force.crown(palm, ahead, 1.2)
		Force.star(palm, 0.9)
		Force.shards(palm, ahead + v(0, 0.7, 0), 12 * rig.scale, 26, 1.1)
		Force.embers(palm, ahead, 14 * rig.scale, 1)
	end
end

return Worn
