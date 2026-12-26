--!strict
-- What lives on the wielder of the Void Gate while the scythe is held: light on the cutting edge that lets star points
-- fall, a frame that opens further with every hit, a stone that turns, and a small golden door round the left wrist. For
-- the block the same door stands before the body as high as a man: an eye with two lids, half shut.
local Client = script.Parent.Parent.Parent
local Kit = require(Client.FireballFx.Kit)
local SoulKit = require(Client.WeaponFx.SoulKit)
local ViewAngle = require(Client.ViewAngle)

local Doors = require(script.Parent.Doors)
local Dust = require(script.Parent.Dust)
local Stage = require(script.Parent.Stage)

local Worn = {}

local rad = math.rad
local GATE = 2.3 -- size of the block's door: 5.7 studs high
local HINGE = 0.69 -- from the middle of the door to the hinge of a lid
local HALF = 52 -- degrees a lid stands open while the eye is half shut
local PASSES = 0.8 -- seconds of the way from the back to the hand
local ASIDE = 24 -- degrees from the middle of the view: there the scythe hides nobody
local COLUMN = 0.45 -- and below the eye, where the body of the enemy is: to the side for each stud ahead
local FRESH = 0.15 -- and the first of them, in which it has to be hidden for real
local LOST = 0.3 -- seconds without a sign from the look until all of it goes

type Gate = { frame: Stage.Piece, left: Stage.Piece, right: Stage.Piece, sky: Stage.Piece }
type Loose = { weld: Weld, home: CFrame, way: Vector3 }
type Rig = {
	char: Model,
	root: BasePart,
	model: Model,
	scale: number,
	seen: number, -- when the look last spoke
	goal: number,
	power: number,
	shown: number, -- 0 hidden, 1 there
	loose: { Loose }, -- the shards of the frame
	orb: Weld?,
	orbHome: CFrame,
	band: Stage.Piece?,
	gate: Gate?,
	open: number, -- the block's door: 0 a line, 1 open
	lids: number, -- degrees
	bend: number, -- a hit on it
	raised: number, -- the clock when the guard went up
	parried: number, -- the clock until which the lids stand wide open
	broken: number, -- the clock until which there is no door
	drawn: number, -- the clock when it last came off the back
	apart: boolean, -- another scythe is shown to its owner's eyes in its place (the opening in first person)
	alive: boolean,
}

local rigs: { [Model]: Rig } = {}

local function torsoOf(char: Model): BasePart?
	local torso = char:FindFirstChild("Torso") or char:FindFirstChild("UpperTorso") or char.PrimaryPart
	return if torso and torso:IsA("BasePart") then torso else nil
end

local function own(rig: Rig): boolean
	return rig.char == game:GetService("Players").LocalPlayer.Character
end

local function dropGate(rig: Rig)
	local gate = rig.gate
	if gate then
		for _, piece in { gate.frame, gate.left, gate.right, gate.sky } do
			Stage.give(piece)
		end
		rig.gate = nil
	end
end

-- On its way from the back to the hand the scythe swings past the eyes: what comes too close to them is not drawn.
local function clearEyes(
	solid: { BasePart },
	handle: BasePart,
	at: CFrame?,
	fresh: boolean,
	much: number,
	least: number
)
	local eye = workspace.CurrentCamera.CFrame.Position
	-- the parts still stand where they were a frame ago, and the draw begins with a jump from the back
	local moved = if at then at * handle.CFrame:Inverse() else CFrame.identity
	for _, part in solid do
		local rel, half = (moved * part.CFrame):PointToObjectSpace(eye), part.Size / 2
		local far = (rel - rel:Max(-half):Min(half)).Magnitude
		local hidden = math.clamp((least - far) / 1.5, 0, 1) * much
		part.LocalTransparencyModifier = math.max(part.LocalTransparencyModifier, hidden)
		if fresh then -- the camera script clears the modifier of new parts once
			local veil = (part:GetAttribute("Veil") :: number?) or 0
			part.Transparency = veil + (1 - veil) * hidden
		end
	end
end

-- In a blow each piece of the scythe fades while it crosses the middle of one's own view, or it would hide who is struck.
-- The others stay, so that an edge of the blade is seen at the side.
local function clearView(solid: { BasePart }, handle: BasePart, at: CFrame?, seen: { [BasePart]: number }, dt: number)
	local eye = workspace.CurrentCamera.CFrame
	local moved = if at then at * handle.CFrame:Inverse() else CFrame.identity
	for _, part in solid do
		local goal = 0
		local place, long = moved * part.CFrame, part.Size.Y / 2
		for i = -6, 6 do -- close: the haft passes near the eye, where a third of a stud is many degrees
			local rel = eye:PointToObjectSpace(place * Vector3.new(0, long / 6 * i, 0))
			local off = math.deg(math.atan2(Vector3.new(rel.X, rel.Y, 0).Magnitude, -rel.Z))
			goal = math.max(goal, math.clamp((ASIDE + 4 - off) / 4, 0, 1))
			if rel.Z < -0.1 and rel.Y < -0.25 * rel.Z and rel.Y > 1.1 * rel.Z then
				goal = math.max(goal, math.clamp((COLUMN + 0.1 + math.abs(rel.X) / rel.Z) / 0.1, 0, 1))
			end
		end
		-- gone at once, since a blow crosses the view in two frames, and back a little slower, or it would flicker
		local was = seen[part] or 0
		local now = if goal > was then goal else was + (goal - was) * (1 - math.exp(-22 * dt))
		seen[part] = now
		part.LocalTransparencyModifier = math.max(part.LocalTransparencyModifier, if now > 0.97 then 1 else now)
	end
end

local function drop(rig: Rig)
	rig.alive = false
	if rigs[rig.char] == rig then
		rigs[rig.char] = nil
	end
	dropGate(rig)
	if rig.band then
		Stage.give(rig.band)
		rig.band = nil
	end
end

local function takeGate(): Gate?
	local frame, left, right, sky = Stage.take("Gate"), Stage.take("LidLeft"), Stage.take("LidRight"), Stage.take("Sky")
	return if frame and left and right and sky then { frame = frame, left = left, right = right, sky = sky } else nil
end

-- Where the block's door stands: before the body, whose torso is turned aside in the guard; in first person it is the
-- eye one looks through, close by and smaller, so that whoever strikes stands behind it.
local EYE = 0.5
local function gateAt(rig: Rig, torso: BasePart): (CFrame, number)
	if own(rig) and ViewAngle.first() then
		return workspace.CurrentCamera.CFrame * CFrame.new(0, -0.2, -2.7), EYE
	end
	return (rig.char.PrimaryPart or torso).CFrame * CFrame.new(0, 0.1, -2.3), 1
end

local function stepGate(rig: Rig, torso: BasePart, dt: number)
	local now = os.clock()
	local up = (rig.char:GetAttribute("Blocking") == true or now - rig.raised < 0.35 or now < rig.parried)
		and now > rig.broken
	local function toward(value: number, goal: number, speed: number): number
		return value + (goal - value) * (1 - math.exp(-speed * dt))
	end
	rig.open = toward(rig.open, if up then 1 else 0, if up then 24 else 18)
	rig.bend = toward(rig.bend, 0, 7)
	-- the eye opens while the door does, and closes with it
	rig.lids = toward(rig.lids, if now < rig.parried then 128 elseif up then HALF else 0, if up then 20 else 10)
	if rig.open < 0.05 then
		dropGate(rig)
		return
	end
	local gate = rig.gate or takeGate()
	rig.gate = gate
	if not gate then
		return
	end
	local mine = own(rig)
	local stands, small = gateAt(rig, torso)
	local at = stands * CFrame.new(0, 0, 0.3 * rig.bend * small) * CFrame.Angles(rad(5 * rig.bend), 0, 0)
	local size = GATE * small * (1 - 0.03 * rig.bend)
	local eyes = small < 1
	local wide, high = math.max(rig.open, 0.05), 0.4 + 0.6 * rig.open
	local veil = if mine then 0.22 else 0
	gate.frame.part.CFrame = Stage.stretch(gate.frame, at, Vector3.new(wide, high, 1) * size)
	gate.frame.part.Transparency = veil
	-- the wielder has to see who strikes: for them the night is thin
	gate.sky.part.CFrame = Stage.stretch(gate.sky, at, Vector3.new(1.08 * wide, 1.04 * high, 0.7) * size)
	gate.sky.part.Transparency = if eyes then 0.86 elseif mine then 0.6 else 0.1
	local turn = rad(rig.lids - 26 * rig.bend)
	for side, lid in { [-1] = gate.left, [1] = gate.right } do
		local hinge = Vector3.new(side * HINGE * size * wide, 0, 0)
		local frame = at
			* CFrame.new(hinge)
			* CFrame.Angles(0, side * turn, 0) -- toward the wielder: outside they would stand in the attacker
			* CFrame.new(-side * HINGE * size, 0, 0)
		lid.part.CFrame = Stage.stretch(lid, frame, Vector3.new(1, high, 1) * size)
		lid.part.Transparency = math.max(if eyes then 0.45 elseif mine then 0.2 else 0, 1 - rig.open * 1.6)
	end
end

local function step(rig: Rig, dt: number)
	local now = os.clock()
	local torso = torsoOf(rig.char)
	if now - rig.seen > LOST or not rig.root.Parent or not torso then
		drop(rig)
		return
	end
	rig.shown += (rig.goal - rig.shown) * (1 - math.exp(-9 * dt))
	stepGate(rig, torso, dt)

	-- the frame opens with the power, and breathes
	local breath = 0.05 * math.sin(now * 1.9)
	for i, shard in rig.loose do
		local far = 0.05 + breath * (if i == 1 then 1 else -1) + 0.38 * rig.power
		shard.weld.C0 = shard.home * CFrame.new(shard.way * far) * CFrame.Angles(0, 0, 0.22 * rig.power * shard.way.X)
	end
	if rig.orb then
		rig.orb.C0 = rig.orbHome * CFrame.Angles(0, now * (0.8 + 3 * rig.power) % (2 * math.pi), 0)
	end

	local arm = rig.char:FindFirstChild("Left Arm") or rig.char:FindFirstChild("LeftLowerArm")
	if rig.shown > 0.05 and arm and arm:IsA("BasePart") then
		local band = rig.band or Stage.take("Band")
		rig.band = band
		if band then
			band.part.CFrame = Stage.at(
				band,
				arm.CFrame * CFrame.new(0, -arm.Size.Y * 0.28, 0) * CFrame.Angles(0, rad(-90), 0),
				arm.Size.X * 1.22
			)
			band.part.Transparency = 1 - math.min(rig.shown * 1.3, 1)
		end
	elseif rig.band then
		Stage.give(rig.band)
		rig.band = nil
	end
end

function Worn.wear(char: Model, root: BasePart, scale: number, model: Model): SoulKit.Worn
	local emitters: { { emitter: ParticleEmitter, part: BasePart, rate: number, more: number } } = {}
	for i = 1, 6 do
		local part = model:FindFirstChild(`Blade{i}`)
		if part and part:IsA("BasePart") then
			local edge = Dust.edge()
			edge.Parent = part
			table.insert(emitters, { emitter = edge, part = part, rate = 11, more = 6 })
			if i % 2 == 1 then
				local fall = Dust.trickle()
				fall.Shape = Enum.ParticleEmitterShape.Box
				fall.Parent = part
				table.insert(emitters, { emitter = fall, part = part, rate = 3, more = 5 })
			end
		end
	end
	for _, one in emitters do
		one.emitter.Rate, one.emitter.Enabled = 0, true
	end
	local loose: { Loose } = {}
	local shards: { [string]: Vector3 } = { ShardA = Vector3.new(-0.9, 0.45, 0), ShardB = Vector3.new(-0.9, -0.3, 0) }
	for name, way in shards do
		local part = model:FindFirstChild(name)
		local weld = part and part:FindFirstChildOfClass("Weld")
		if weld then
			table.insert(loose, { weld = weld, home = weld.C0, way = way })
		end
	end
	local stone = model:FindFirstChild("Orb")
	local orb = stone and stone:FindFirstChildOfClass("Weld")

	local solid: { BasePart } = {}
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			table.insert(solid, part)
		end
	end

	local known = rigs[char]
	if known then
		drop(known)
	end
	local rig: Rig = {
		char = char,
		root = root,
		model = model,
		scale = scale,
		seen = os.clock(),
		goal = 0,
		power = 0,
		shown = 0,
		loose = loose,
		orb = orb,
		orbHome = if orb then orb.C0 else CFrame.new(),
		band = nil,
		gate = nil,
		open = 0,
		lids = 0,
		bend = 0,
		raised = 0,
		parried = 0,
		broken = 0,
		drawn = 0,
		apart = false,
		alive = true,
	}
	rigs[char] = rig
	local link: RBXScriptConnection
	link = game:GetService("RunService").PreRender:Connect(function(dt)
		if rig.alive then
			step(rig, dt)
		else
			link:Disconnect()
		end
	end)
	local fresh = false -- parts are hidden for real
	local crossing: { [BasePart]: number } = {} -- how far each piece has faded before the eye
	local head = model:FindFirstChild("Head")
	local lamp = Instance.new("PointLight") -- at night one has to find the scythe between two doors
	lamp.Color, lamp.Range, lamp.Brightness, lamp.Shadows = Stage.GLOW, 8, 0, false
	lamp.Parent = head
	return {
		step = function(dt, goal, power, pose)
			rig.seen, rig.goal = os.clock(), goal
			rig.power += (power - rig.power) * (1 - math.exp(-6 * dt))
			for _, one in emitters do
				local there = one.part.Transparency < 1 and one.part.LocalTransparencyModifier < 0.5
				one.emitter.Rate = if there then goal * (one.rate + one.more * power) * math.max(scale, 0.5) else 0
			end
			lamp.Brightness = if head and head:IsA("BasePart") and head.Transparency < 1 then 0.9 * goal else 0
			local age = os.clock() - rig.drawn
			if rig.apart then
				for _, part in solid do
					part.LocalTransparencyModifier = 1
				end
			elseif (age < PASSES or rig.open > 0.05) and own(rig) and ViewAngle.first() then
				-- behind the block's door the haft would cross half the view
				local much = if age < PASSES then 1 else math.min(rig.open, 1)
				clearEyes(solid, root, if pose then pose.at else nil, age < FRESH, much, 5)
				fresh = fresh or age < FRESH
				table.clear(crossing)
			elseif own(rig) and ViewAngle.first() then
				clearView(solid, root, if pose then pose.at else nil, crossing, dt)
			else
				table.clear(crossing)
			end
			if fresh and age >= FRESH then
				fresh = false
				for _, part in solid do
					part.Transparency = (part:GetAttribute("Veil") :: number?) or 0
				end
			end
		end,
		drop = function()
			drop(rig)
		end,
	}
end

-- The scythe in the hand of `char`, for the doors it goes through.
function Worn.model(char: Model): Model?
	local rig = rigs[char]
	return if rig and rig.model.Parent then rig.model else nil
end

function Worn.drawn(char: Model)
	local rig = rigs[char]
	if rig then
		rig.drawn = os.clock()
	end
end

function Worn.raise(char: Model)
	local rig = rigs[char]
	if rig then
		rig.raised, rig.apart = os.clock(), false
	end
end

function Worn.standIn(char: Model, on: boolean)
	local rig = rigs[char]
	if rig then
		rig.apart = on
	end
end

function Worn.standsIn(char: Model): boolean
	local rig = rigs[char]
	return rig ~= nil and rig.apart
end

-- The eye of the bracelet answers: a light on the wrist.
function Worn.blink(char: Model)
	local rig = rigs[char]
	if rig and rig.band then
		Dust.star(rig.band.part.Position, 0.45, nil, 0)
	end
end

-- A door beside whoever struck at `char`; what went into the eye comes out there.
local function answer(rig: Rig, at: Vector3, ahead: Vector3, blade: boolean)
	local root = rig.char.PrimaryPart
	if not root then
		return
	end
	local foe = Doors.foe(root, 14)
	local heart, size = at + ahead * 4, Vector3.new(4, 5, 2)
	if foe then
		heart, size = Dust.box(foe)
	end
	local k = math.clamp(size.Y / 5, 1, 2.4)
	local side = ahead:Cross(Vector3.yAxis)
	local way = (-side * 0.75 - ahead * 0.55 - Vector3.new(0, 0.15, 0)).Unit
	local far = math.max(3.4 * k, math.max(size.X, size.Z) / 2 + 1.2 * k)
	local out = way:Cross(ahead).Unit
	out = if out.Y < 0 then -out else out
	local frame = CFrame.lookAlong(heart - way * far + out * (if blade then 1.4 * k else 0), way, out)
	if blade then
		Doors.exit(function()
			return frame
		end, k, 1.1, true)
	else
		Doors.open(function()
			return frame
		end, 0.95 * k, 0.26)
		task.delay(0.09, function()
			Dust.spill(frame.Position, way * 30, math.ceil(14 * rig.scale), 14)
		end)
	end
end

-- What the eye does when it was struck: "blockHit", "parry" or "guardBreak".
function Worn.struck(char: Model, kind: string)
	local rig = rigs[char]
	local torso = torsoOf(char)
	if not rig or not torso then
		return
	end
	local ahead = (char.PrimaryPart or torso).CFrame.LookVector
	ahead = Vector3.new(ahead.X, 0, ahead.Z).Unit
	local stands, small = gateAt(rig, torso)
	local at = stands.Position
	if kind == "guardBreak" then -- the lids crack, the rim splinters, the door is only a seam
		rig.broken = os.clock() + 1
		rig.bend = 1
		Doors.splinters(at, -ahead * 0.4 + Vector3.new(0, 0.5, 0), math.ceil(16 * math.max(rig.scale, 0.6)), 26)
		Dust.burst(at, 20, math.ceil(34 * rig.scale), 1.1)
	elseif kind == "parry" then -- the lids snap open and the blade comes out beside the attacker
		rig.parried = os.clock() + 0.42
		Dust.star(at, 1.5 * small, ahead, math.ceil(16 * rig.scale)) -- in first person it is right before the eye
		Kit.flash(at, Stage.LIGHT, 14 * small)
		answer(rig, at, ahead, true)
	else
		rig.bend = 1
		-- the blow ends on the outer side of the eye
		Dust.star(at + ahead * 0.5, 1.5 * small, ahead, math.ceil(10 * rig.scale))
		Doors.splinters(at + ahead * 0.5, ahead + Vector3.new(0, 0.4, 0), 4, 15)
		answer(rig, at, ahead, false)
	end
end

return Worn
