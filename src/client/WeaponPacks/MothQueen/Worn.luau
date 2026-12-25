--!strict
-- What lives on the wielder of the Moth Queen while the daggers are held: small wings folded low between the shoulders,
-- one moth near the hand, dust falling from the blades. The same four wings open wide for a lunge, a dash and the draw,
-- and close in front as a cloak for the block.
local Client = script.Parent.Parent.Parent
local Kit = require(Client.FireballFx.Kit)
local SoulKit = require(Client.WeaponFx.SoulKit)
local ViewAngle = require(Client.ViewAngle)

local Dust = require(script.Parent.Dust)
local Stage = require(script.Parent.Stage)
local Swarm = require(script.Parent.Swarm)
local Wings = require(script.Parent.Wings)

local Worn = {}

local SMALL = 0.42 -- size of the folded wings
local CLOAK = 0.92
local DASH = 42 -- studs a second: faster than any run
local LOST = 0.3 -- seconds without a sign from the look until all of it goes

type Rig = {
	char: Model,
	root: BasePart,
	scale: number,
	seen: number, -- when the look last spoke
	goal: number,
	shown: number, -- 0 hidden, 1 there
	open: number, -- 0 folded, 1 spread wide
	size: number, -- of the spread wings
	spread: number, -- the clock until which they stay open
	since: number, -- the clock when they opened
	cloak: number, -- 0 on the back, 1 closed in front
	raised: number, -- the clock when the guard went up
	guard: boolean,
	bend: number, -- a hit on the cloak
	broken: number, -- the clock until which there is no cloak
	set: Wings.Set?,
	moth: boolean,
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

local function companion(rig: Rig)
	rig.moth = true
	Swarm.add(
		0.62,
		Swarm.orbit(function()
			if not rig.alive or rig.shown < 0.3 or rig.goal == 0 or not rig.root.Parent then
				rig.moth = false
				return nil
			end
			return rig.root.Position + Vector3.new(0, 0.5, 0)
		end, 1.7, 0, 2.6)
	)
end

local function drop(rig: Rig)
	rig.alive = false
	if rigs[rig.char] == rig then
		rigs[rig.char] = nil
	end
	local set = rig.set
	if set then
		if rig.shown > 0.3 then
			Wings.points(set, function(at)
				Dust.spill(at, Vector3.zero, 4)
			end)
		end
		Wings.drop(set)
		rig.set = nil
	end
end

local function step(rig: Rig, dt: number)
	local now = os.clock()
	local torso = torsoOf(rig.char)
	if now - rig.seen > LOST or not rig.root.Parent or not torso then
		drop(rig)
		return
	end
	local first = own(rig) and ViewAngle.first()
	local velocity = torso.AssemblyLinearVelocity
	local pace = Vector3.new(velocity.X, 0, velocity.Z).Magnitude
	if pace > DASH and now > rig.spread then
		Worn.spread(rig.char, 0.3, 0.8)
	end

	local held = rig.char:GetAttribute("Blocking") == true
	rig.guard = held or now - rig.raised < 0.35
	local up = rig.guard and now > rig.broken
	local wide = now < rig.spread
	local function toward(value: number, goal: number, speed: number): number
		return value + (goal - value) * (1 - math.exp(-speed * dt))
	end
	rig.shown = toward(
		rig.shown,
		if up or (rig.goal > 0 and not first) or wide then 1 else 0,
		if first and not up then 8 else 14
	)
	rig.cloak = toward(rig.cloak, if up then 1 else 0, if up then 26 else 16)
	local before = rig.open
	local haste = rig.char:GetAttribute("AttackSpeed")
	local folds = 7 * (if typeof(haste) == "number" then math.clamp(haste, 0.7, 2.5) else 1)
	rig.open = toward(rig.open, if wide and not up then 1 else 0, if wide then 30 else folds)
	rig.bend = toward(rig.bend, 0, 6)
	if before > 0.75 and rig.open <= 0.75 and not wide and rig.set then -- they let go of their dust as they fold
		Wings.points(rig.set, function(at)
			Dust.spill(at, velocity * 0.3 + Vector3.new(0, 2, 0), math.ceil(7 * rig.scale), 120)
		end)
	end

	if rig.shown < 0.04 then
		if rig.set then
			Wings.drop(rig.set)
			rig.set = nil
		end
		return
	end
	local set = rig.set or Wings.make()
	rig.set = set
	if not set then
		return
	end
	if not rig.moth and rig.goal > 0 and rig.shown > 0.5 then
		companion(rig)
	end

	-- on the back: they breathe, lift with the pace, and beat when they open
	local lift = math.min(pace / 24, 1)
	local breath = math.sin(now * 1.7) * 3
	local since = now - rig.since - 0.1
	local beat = if since > 0 and since < 0.36 then math.sin(since / 0.36 * math.pi) ^ 2 else 0 -- once
	local o, c = rig.open, if first then 1 else rig.cloak -- the eyes see only what is in front of them
	local size = SMALL + (rig.size - SMALL) * o
	size += (CLOAK * (1 + 0.5 * rig.bend) - size) * c -- a blow makes the cloak flare past the body, so its owner sees it too
	local fold = (56 - 14 * lift + breath) * (1 - o) + (6 + 46 * beat) * o
	local droop = (52 - 22 * lift) * (1 - o) + (-4 + 14 * beat) * o
	local spread = -12 * (1 - o) + 6 * o
	-- in front: hung from the shoulders and closed like the wings of a resting moth, the eyes of the wings side by side
	-- in first person: opened low before the eyes like a shield, so that the enemy stays in view above them
	fold += ((if first then -20 else -18) + 44 * rig.bend - fold) * c
	droop += ((if first then 10 else 104) - 14 * rig.bend - droop) * c
	spread += ((if first then 0 else 20) - spread) * c
	-- a lunge bends the chest forward: the open wings stay upright, so that they are seen from behind
	local root = rig.char.PrimaryPart
	local turned = if root then torso.CFrame.Rotation:Lerp(root.CFrame.Rotation, o) else torso.CFrame.Rotation
	local back = CFrame.new(torso.Position)
		* turned
		* CFrame.new(0, 0.35 + 0.35 * o, 0.56 + 0.2 * o)
		* CFrame.Angles(0, math.pi, 0)
	local front = torso.CFrame
		* (if first then CFrame.new(0, -0.9, -3.6 + 0.5 * rig.bend) else CFrame.new(0, 1.65, -1.55 + 0.5 * rig.bend))
	if first and o > 0.02 and not up then -- a lunge: the wings stand open at both sides of the view
		front = front:Lerp(torso.CFrame * CFrame.new(0, 0.6, -0.8), o)
		fold += (50 - fold) * o
		droop += (-8 - droop) * o
		size += (1.1 - size) * o
	end
	local at = if c < 0.02 then back elseif c > 0.98 then front else back:Lerp(front, c)
	local veil = 1 - rig.shown
	if c > 0.05 and own(rig) then -- the wielder has to see who strikes
		veil = math.max(veil, 0.3 * c)
	end
	Wings.pose(set, at, {
		size = size,
		fold = fold,
		droop = droop,
		spread = spread,
		veil = veil,
		hind = 0.05 + 0.07 * c,
	})
end

local function rigOf(char: Model, root: BasePart, scale: number): Rig
	local known = rigs[char]
	if known and known.alive and known.root == root then
		return known
	end
	if known then
		drop(known)
	end
	local rig: Rig = {
		char = char,
		root = root,
		scale = scale,
		seen = os.clock(),
		goal = 0,
		shown = 0,
		open = 0,
		size = 1,
		spread = 0,
		since = 0,
		cloak = 0,
		raised = 0,
		guard = false,
		bend = 0,
		broken = 0,
		set = nil,
		moth = false,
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
	return rig
end

local function sheds(root: BasePart, model: Model): ParticleEmitter
	local box = Kit.part("Edge")
	box.Anchored, box.Massless = false, true
	box.Size = Vector3.new(0.9, 3, 0.2)
	box.CFrame = root.CFrame * CFrame.new(-0.2, 1.5, 0)
	local weld = Instance.new("WeldConstraint")
	weld.Part0, weld.Part1, weld.Parent = root, box, box
	local emitter = Dust.trickle()
	emitter.Shape = Enum.ParticleEmitterShape.Box
	emitter.Rate = 0
	emitter.Enabled = true
	emitter.Parent = box
	box.Parent = model
	return emitter
end

function Worn.wear(
	char: Model,
	root: BasePart,
	left: BasePart?,
	scale: number,
	model: Model,
	second: Model?
): SoulKit.Worn
	local emitters = { sheds(root, model) }
	if left and second then
		table.insert(emitters, sheds(left, second))
	end
	return {
		step = function(_, goal, power)
			local rig = rigOf(char, root, scale)
			rig.seen, rig.goal = os.clock(), goal
			for _, emitter in emitters do
				emitter.Rate = goal * (7 + 9 * power) * math.max(scale, 0.5)
			end
		end,
		drop = function()
			local rig = rigs[char]
			if rig then
				drop(rig)
			end
		end,
	}
end

-- Opens the wings wide for `seconds`.
function Worn.spread(char: Model, seconds: number, size: number)
	local rig = rigs[char]
	if rig then
		local now = os.clock()
		if now > rig.spread then
			rig.since = now
		end
		rig.spread, rig.size = now + seconds, size
	end
end

function Worn.raise(char: Model)
	local rig = rigs[char]
	if rig then
		rig.raised = os.clock()
	end
end

-- Where the wings are now, for moths to leave from.
function Worn.points(char: Model): { Vector3 }
	local rig, list = rigs[char], {}
	if rig and rig.set then
		Wings.points(rig.set, function(at)
			table.insert(list, at)
		end)
	end
	return list
end

-- What the cloak does when it was struck: "blockHit", "parry" or "guardBreak".
function Worn.struck(char: Model, kind: string)
	local rig = rigs[char]
	local torso = torsoOf(char)
	if not rig or not torso then
		return
	end
	local ahead = torso.CFrame.LookVector
	local at = torso.Position + ahead * 2.2 + Vector3.new(0, 0.6, 0)
	if kind == "guardBreak" then -- the wings come apart into moths that flee
		rig.broken = os.clock() + 1
		if own(rig) and ViewAngle.first() then
			rig.bend = 1 -- torn aside before the eyes
		else
			rig.shown = 0
		end
		for i = 1, 22 do
			local turn = i / 22 * math.pi * 2
			local way = torso.CFrame:VectorToWorldSpace(
				Vector3.new(math.cos(turn) * (7 + i % 3 * 3), math.sin(turn) * 7 + 2, 3)
			)
			Swarm.add(0.8, Swarm.away(at + way * 0.12, way, 0.9 + 0.2 * (i % 4)))
		end
		Dust.burst(at, 20, math.ceil(40 * rig.scale), 1.2)
	elseif kind == "parry" then -- they snap open and throw their light back
		rig.broken = os.clock() + 0.45
		Worn.spread(char, 0.4, 1.05)
		Dust.star(at, 1.3, ahead, math.ceil(18 * rig.scale))
		Dust.spill(at, ahead * 34, math.ceil(46 * rig.scale), 55)
		Kit.flash(at, Stage.GLOW, 16)
	else
		rig.bend = 1
		if rig.set then -- the blow is beaten out of the wings as dust
			Wings.points(rig.set, function(point)
				Dust.spill(point, ahead * 12 + Vector3.new(0, 3, 0), math.ceil(7 * rig.scale), 70)
			end)
		end
		Dust.spill(at, ahead * 18, math.ceil(22 * rig.scale), 75)
		for i = -1, 1 do
			local way = ahead * 6 + torso.CFrame.RightVector * i * 9 + Vector3.new(0, 4, 0)
			Swarm.add(0.7, Swarm.away(at + way * 0.1, way, 0.9))
		end
	end
end

return Worn
