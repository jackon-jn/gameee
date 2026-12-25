--!strict
-- The Dark Star while it is held: the plates of its head stand further open and more caught splinters circle it with every
-- blow, the ring of fire turns faster, crystal dust comes loose along its claws and falls into the hole, and a few grains
-- run down the arm that carries it. Three shards hover over the other shoulder and are drawn toward the hole. A stopped
-- blow knocks the hammer and its wielder back. Also the star dust behind a swing, and the first draw, when the head is built round
-- a new-born hole.
local Players = game:GetService("Players")

local Client = script.Parent.Parent.Parent
local Shared = game:GetService("ReplicatedStorage").Shared
local AnimSets = require(Shared.AnimSets)
local Feel = require(Client.Feel)
local Kit = require(Client.FireballFx.Kit)
local MoveAnims = require(Shared.MoveAnims)
local SoulKit = require(Client.WeaponFx.SoulKit)
local WeaponModels = require(Client.WeaponModels)

local ViewAngle = require(Client.ViewAngle)
local Gravity = require(script.Parent.Gravity)

local Worn = {}

local HEAD = Gravity.HEAD
local GOLD, PALE, VIOLET, MAGENTA = Gravity.GOLD, Gravity.PALE, Gravity.VIOLET, Gravity.MAGENTA
-- the first draw, in seconds: the hole lights, the plates come in one after the other, the last one is in, the ground
local LIT, FIRST, APART, FLIGHT, FORMED, LANDED, SHOWN = 0.14, 0.2, 0.075, 0.28, 0.93, 1.07, 1.14
local TAKEN = 0.8 -- first person: from here on the finished hammer goes from before the eyes to the hand
local ORDER = { "FrontLow", "TailLow", "FrontMid", "TailMid", "FrontTop", "TailTop", "Crown" }
local HUNGER = 6 -- seconds until the head has forgotten its last blow
local CAUGHT = 4 -- splinters in its orbit when it is full

export type Held = { char: Model, root: BasePart, left: BasePart?, scale: number }
type State = {
	eaten: number, -- 0..1, how much the hole has swallowed
	at: number, -- os.clock() of the last blow
	kick: number, -- the plates are knocked apart, settles by itself
	raised: number, -- os.clock() of the last block
	model: Model?, -- the hammer in the hand
	cut: number, -- 0 no swing, 1 a swing, more: a mighty one
	reel: Reel?, -- a blow is knocking the wielder back
}
-- `from` the blow, `stop` the next swing takes over (os.clock())
type Reel = { broken: boolean, from: number, stop: number }

local states: { [Model]: State } = setmetatable({}, { __mode = "k" }) :: any

local function stateOf(char: Model): State
	local s = states[char]
	if not s then
		s = { eaten = 0, at = -99, kick = 0, raised = -99, model = nil, cut = 0 }
		states[char] = s
	end
	return s
end

function Worn.eat(char: Model, share: number)
	local s = stateOf(char)
	s.eaten, s.at = share, os.clock()
end

function Worn.kick(char: Model, amount: number)
	local s = stateOf(char)
	s.kick = math.max(s.kick, amount)
end

function Worn.raise(char: Model)
	stateOf(char).raised = os.clock()
end

-- The guard has caught a blow: hammer and body are knocked back. `broken`: the hammer is thrown aside, the body staggers.
function Worn.reel(char: Model, broken: boolean)
	stateOf(char).reel = { broken = broken, from = os.clock(), stop = math.huge }
end

local function jointsOf(char: Model): { [string]: Motor6D }
	local list: { [string]: Motor6D } = {}
	for _, parent in { "HumanoidRootPart", "Torso" } do
		local part = char:FindFirstChild(parent)
		if part then
			for _, joint in part:GetChildren() do
				if joint:IsA("Motor6D") then
					list[joint.Name] = joint
				end
			end
		end
	end
	return list
end

-- Turns a joint about its own pivot, on top of the pose it has this frame.
local function add(joint: Motor6D?, turn: CFrame)
	if joint then
		joint.Transform = AnimSets.toTransform(joint.C0, turn) * joint.Transform
	end
end

local function armOf(joints: { [string]: Motor6D }): CFrame
	local at = CFrame.identity
	for _, name in { "RootJoint", "Right Shoulder" } do
		local joint = joints[name]
		if joint then
			at = at * joint.C0 * joint.Transform * joint.C1:Inverse()
		end
	end
	return at
end

local BODY: { [string]: string } =
	{ RootJoint = "Root", Neck = "Head", ["Left Hip"] = "LeftHip", ["Right Hip"] = "RightHip" }
local BLOCK_SECONDS, BROKEN_SECONDS = 0.3, 1.3

-- What the sourced clip `name` does to the body until `t`, `share` of it.
local function lend(joints: { [string]: Motor6D }, name: string, t: number, share: number)
	local first: any, now: any = MoveAnims.sample(name, 0), MoveAnims.sample(name, t)
	for joint, part in BODY do
		add(joints[joint], CFrame.new():Lerp(now[part] * first[part]:Inverse(), share))
	end
end

-- Both hands are on the shaft, so both shoulders turn alike about the line through them, and the grip holds.
local function heave(joints: { [string]: Motor6D }, up: number)
	add(joints["Left Shoulder"], CFrame.Angles(up, 0, 0))
	add(joints["Right Shoulder"], CFrame.Angles(up, 0, 0))
end

-- First person: the head stands low at the left of the view, so the wielder sees who strikes.
local function duck(joints: { [string]: Motor6D }, low: number)
	add(joints.RootJoint, CFrame.new(0, -0.8 * low, 0) * CFrame.Angles(0, 0.8 * low, 0))
	heave(joints, -0.62 * low)
end

-- `ducked`: only in first person, how low the guard stands. There a blow drives the hammer further down and to the left,
-- away from the eye; from outside it is thrown up.
local function knock(joints: { [string]: Motor6D }, reel: Reel, now: number, ducked: number?): boolean
	local t = now - reel.from
	local seconds = if reel.broken then BROKEN_SECONDS else BLOCK_SECONDS
	if t >= seconds or now >= reel.stop + 0.12 then
		return false
	end
	local rise = if reel.broken then 0.1 else 0.05
	local hold = if reel.broken then 0.5 else 0.08
	local hit = Gravity.ease(t / rise) * (1 - Gravity.ease((t - hold) / (seconds - hold)))
	hit *= 1 - math.clamp((now - reel.stop) / 0.12, 0, 1)
	if ducked and reel.broken then
		-- The guard is gone at once, so the blow takes over its height; the way back to the hand leads below the view.
		local down = if t < hold then 1 + 0.35 * hit else 1.35 * hit
		duck(joints, math.max(down - ducked, 0))
		add(joints.RootJoint, CFrame.new(0, -2 * math.sin(math.pi * math.clamp((t - 0.35) / 0.6, 0, 1)), 0))
	elseif ducked then
		duck(joints, 0.35 * hit)
	elseif reel.broken then
		lend(joints, "guardBreak", t / seconds * MoveAnims.length("guardBreak"), hit)
		add(joints.RootJoint, CFrame.Angles(0, -0.75 * hit, 0))
		heave(joints, 0.95 * hit)
	else
		lend(joints, "hurt1", 0.1 + t, 0.6 * hit)
		heave(joints, 0.6 * hit)
	end
	return true
end

-- The head sheds star dust from `from` to `to` seconds from now, more of it with more `might`.
function Worn.cut(char: Model, from: number, to: number, might: number)
	local s = stateOf(char)
	if s.reel then
		s.reel.stop = math.min(s.reel.stop, os.clock())
	end
	task.delay(from, function()
		s.cut = might
		task.delay(to - from, function()
			s.cut = 0
		end)
	end)
end

-- Where a plate goes when the head opens, in studs at its widest.
local OPEN: { [string]: Vector3 } = {
	FrontTop = Vector3.new(0.3, 0.26, 0),
	FrontMid = Vector3.new(0.42, 0, 0),
	FrontLow = Vector3.new(0.3, -0.26, 0),
	TailTop = Vector3.new(-0.2, 0.2, 0),
	TailMid = Vector3.new(-0.28, 0, 0),
	TailLow = Vector3.new(-0.2, -0.18, 0),
	Crown = Vector3.new(0, 0.22, 0),
}

type Plate = { weld: Weld, home: CFrame, out: Vector3, seed: number }

local function platesOf(model: Model): ({ Plate }, Weld?, CFrame)
	local list: { Plate } = {}
	local disc: Weld?, discHome = nil, CFrame.identity
	for _, part in model:GetChildren() do
		local weld = part:FindFirstChildWhichIsA("Weld")
		if weld then
			local out = OPEN[part.Name]
			if part.Name == "Disc" then
				disc, discHome = weld, weld.C0
			elseif out then
				table.insert(list, { weld = weld, home = weld.C0, out = out, seed = #list * 1.7 })
			end
		end
	end
	return list, disc, discHome
end

local function spin(disc: Weld?, home: CFrame, angle: number)
	if disc then
		disc.C0 = CFrame.new(HEAD) * Gravity.turned(angle) * CFrame.new(-HEAD) * home
	end
end

-- On the back: only the ring of fire turns, slowly.
function Worn.back(model: Model): SoulKit.Worn
	local _, disc, home = platesOf(model)
	local clock = 0
	return {
		step = function(dt: number)
			clock += dt
			spin(disc, home, clock * 0.7)
		end,
		drop = function() end,
	}
end

local RIVER: Kit.Spec = { -- star dust the head leaves behind in a swing
	texture = Kit.T.dot,
	size = { 0.34, 0.22, 0 },
	life = { 0.25, 0.6 },
	speed = { 0, 5 },
	spread = 180,
	drag = 3,
	emission = 1,
	brightness = 2.6,
	shades = { 0.5, 0, -0.2 },
	alpha = { 0, 0.1, 1 },
}

local GRAIN: Kit.Spec = { -- comes loose from a claw of the head and falls into the hole
	texture = Kit.T.dot,
	size = { 0.1, 0.26, 0.2, 0.04 },
	life = { 1, 1.4 },
	speed = { 1.3, 1.9 },
	spread = 14,
	emission = 0.55, -- not all light: by day it has to stand out from pale grass
	brightness = 2,
	shades = { 0, 0.3 },
	alpha = { 0.3, 0, 0, 0.3 },
	zOffset = 0.9, -- on the plate, not inside it
	locked = true,
}
local VEIL: Kit.Spec = { -- a torn shred of violet gas drawn along with it
	texture = "rbxassetid://13013256540",
	grid = Enum.ParticleFlipbookLayout.Grid4x4,
	size = { 0.5, 1, 0.5 },
	life = { 0.7, 1.1 },
	speed = { 0.9, 1.5 },
	spread = 20,
	rot = { 0, 360 },
	rotSpeed = { -60, 60 },
	emission = 0.5,
	brightness = 1.3,
	alpha = { 1, 0.5, 1 },
	locked = true,
}
local TRICKLE: Kit.Spec = { -- runs down the arm
	texture = Kit.T.dot,
	size = { 0.06, 0.2, 0.04 },
	life = { 0.6, 1.1 },
	speed = { 0.1, 0.5 },
	spread = 180,
	accel = Vector3.new(0, -2.5, 0),
	emission = 1,
	brightness = 2.4,
	alpha = { 0.2, 0, 0.5 },
}

-- The three shards over the left shoulder, in the space of the torso, and their sizes.
local SHARDS = { Vector3.new(-1.9, 1.95, 0.4), Vector3.new(-1.15, 2.6, 0.8), Vector3.new(-2.6, 1.25, 0.8) }
local SHARD_SIZES = { 0.46, 0.3, 0.36 }

function Worn.wear(held: Held, model: Model): SoulKit.Worn
	local char, handle = held.char, held.root
	local arm = char:FindFirstChild("Right Arm")
	local plates, disc, discHome = platesOf(model)

	local fall = Gravity.fall(2, 0.55, VIOLET)
	stateOf(char).model = model
	local loose: { Instance } = {}
	local grains: { ParticleEmitter }, veils: { ParticleEmitter } = {}, {}
	for i, plate in plates do
		local at = Instance.new("Attachment")
		local spot = plate.home.Position
		local way = (HEAD - spot).Unit
		at.CFrame = Kit.facing(spot - way * 0.5, way) -- from the tip of the claw
		at.Parent = handle
		table.insert(loose, at)
		for list, spec in { [grains] = GRAIN, [veils] = VEIL } :: { [{ ParticleEmitter }]: Kit.Spec } do
			local e = Kit.emitter(spec, if spec == VEIL then VIOLET elseif i % 2 == 0 then GOLD else VIOLET, 1)
			e.Rate, e.Enabled, e.Parent = 0, true, at
			table.insert(list, e)
		end
	end
	local trickle: ParticleEmitter?
	if arm and arm:IsA("BasePart") then
		local at = Instance.new("Attachment")
		at.Position, at.Parent = Vector3.new(0, -0.5, 0), arm
		local e = Kit.emitter(TRICKLE, GOLD, 1)
		e.Rate, e.Enabled, e.Parent = 0, true, at
		trickle = e
		table.insert(loose, at)
	end
	local chips: { { part: BasePart, size: Vector3, show: number } } = {}
	for i = 1, CAUGHT do
		local part = Gravity.chip(i, 0.32)
		if part then
			table.insert(chips, { part = part, size = part.Size, show = 0 })
		end
	end
	local joints, root = jointsOf(char), char:FindFirstChild("HumanoidRootPart")
	local shards: { { part: BasePart, size: Vector3, home: Vector3 } } = {}
	for i, home in SHARDS do
		local part = Gravity.chip(i, SHARD_SIZES[i], "TailMid") -- the violet crystals, not the dark iron
		if part then
			part.Transparency = 1
			table.insert(shards, { part = part, size = part.Size, home = home })
		end
	end
	local drawn = 0 -- grains owed to the thread between the shards and the hole
	local mouth = Instance.new("Attachment")
	mouth.Position, mouth.Parent = HEAD, handle
	local dust = Kit.emitter(RIVER, GOLD, 1)
	dust.Rate, dust.Enabled, dust.Parent = 0, true, mouth

	local level, open, angle, clock, shield, low = 0, 0, 0, 0, 0, 0
	local worn = {}

	function worn.step(dt: number, goal: number, power: number, pose: SoulKit.Pose?)
		clock += dt
		local now, s = os.clock(), stateOf(char)
		level += math.clamp(goal - level, -dt / 0.4, dt / 0.3)
		s.kick = math.max(s.kick - dt / 0.4, 0)
		if now - s.at > HUNGER then
			s.eaten = math.max(s.eaten - dt * 0.6, 0)
		end
		local full = math.max(s.eaten, 0.7 * math.clamp(power, 0, 1))
		local holding = now - s.raised < 0.35 or (char:GetAttribute("Blocking") == true and now - s.raised < 60)
		shield += ((if holding and goal > 0 then 1 else 0) - shield) * (1 - math.exp(-dt * 16))

		local steel = if pose then pose.at else handle.CFrame
		local eyes = char == Players.LocalPlayer.Character and ViewAngle.first()
		-- Down faster than the arms rise, up slower than they fall: the hammer never crosses the view.
		local guard = if eyes and holding and goal > 0 then 1 else 0
		low += (guard - low) * (1 - math.exp(-dt * (if guard > low then 45 else 7)))
		if not eyes or low < 0.01 then
			low = 0
		end
		if pose and root and (s.reel or low > 0) then
			local was = armOf(joints)
			if low > 0 then
				duck(joints, low)
			end
			if s.reel and not knock(joints, s.reel, now, if eyes then low else nil) then
				s.reel = nil
			end
			local base = (root :: BasePart).CFrame
			steel = base * armOf(joints) * was:Inverse() * base:Inverse() * steel
		end
		local heart = steel * HEAD
		local want = (0.12 + 0.6 * full) * level + 0.55 * shield
		open += (want - open) * (1 - math.exp(-dt * 9))
		angle += dt * (1.6 + 5 * full + 9 * shield + 12 * s.kick)
		spin(disc, discHome, angle)

		for _, plate in plates do
			local breath = 0.05 * math.sin(clock * 1.9 + plate.seed) * level
			plate.weld.C0 = CFrame.new(plate.out * (open + breath * 2 + s.kick * 1.1)) * plate.home
		end

		-- what falls into it
		fall.part.CFrame = CFrame.new(heart)
		fall.dust.Rate = level * (16 + 34 * full + 50 * shield)
		fall.lines.Rate = level * (2 + 12 * full + 34 * shield) * held.scale
		for i, e in grains do
			e.Rate = level * ((if eyes then 5 else 8) + 4 * full + 12 * shield + 24 * s.kick)
			veils[i].Rate = level * (2.2 + 2.5 * full + 4 * shield)
		end
		if trickle then
			trickle.Rate = level * (9 + 8 * full)
		end

		-- the shards over the shoulder lean toward the hole and lose their dust to it
		local joint = joints.RootJoint
		if joint and root and #shards > 0 then
			local back = (root :: BasePart).CFrame * joint.C0 * joint.Transform * joint.C1:Inverse()
			local hide = eyes
			for i, shard in shards do
				local sway = Vector3.new(0, 0.14 * math.sin(clock * 1.5 + i * 2.1), 0.08 * math.cos(clock * 1.1 + i))
				local spot = back * (shard.home + sway)
				local way = heart - spot
				spot += way.Unit * 0.35 * math.max(shield, s.kick)
				shard.part.Transparency = if level > 0.03 and not hide then 0 else 1
				shard.part.Size = shard.size * math.max(level, 0.05)
				shard.part.CFrame = Kit.facing(spot, way.Unit) * CFrame.Angles(0, clock * 0.6 + i, math.pi / 2) -- tips trail
			end
			drawn += dt * level * (if hide then 0 else 7 + 9 * full)
			if drawn >= 1 then
				drawn -= 1
				local shard = shards[math.random(#shards)]
				Gravity.stream(shard.part.Position, heart, if math.random() < 0.5 then GOLD else MAGENTA, 1)
			end
		end

		-- the splinters it has caught
		for i, chip in chips do
			local on = if full * CAUGHT >= i - 0.4 then level else 0
			chip.show += (on - chip.show) * (1 - math.exp(-dt * 8))
			local seen = chip.show > 0.03
			chip.part.Transparency = if seen then 0 else 1
			if seen then
				local a = angle * 0.55 + i * 2 * math.pi / CAUGHT
				local wide = 1.75 + 0.2 * (i % 2) + 1.6 * (1 - chip.show)
				local spot = steel
					* CFrame.new(HEAD)
					* CFrame.Angles(0.35 * (i % 2) - 0.15, 0, 0.3)
					* Vector3.new(math.cos(a) * wide, 0.2 * math.sin(a * 2), math.sin(a) * wide)
				chip.part.CFrame = CFrame.new(spot) * CFrame.Angles(clock * 1.3 + i, clock * 1.7, i)
				chip.part.Size = chip.size * math.max(chip.show, 0.05)
			end
		end

		local cutting = s.cut > 0 and level > 0.3
		dust.Rate = if cutting then 130 * s.cut * math.max(held.scale, 0.5) else 0
	end

	local dropped = false
	function worn.drop()
		if dropped then
			return
		end
		dropped = true
		fall.dust.Rate, fall.lines.Rate, dust.Rate = 0, 0, 0
		for _, chip in chips do
			chip.part:Destroy()
		end
		for _, shard in shards do
			shard.part:Destroy()
		end
		for _, list in { grains, veils } do
			for _, e in list do
				e.Rate = 0
			end
		end
		if trickle then
			trickle.Rate = 0
		end
		task.delay(0.6, function() -- the last grains end by themselves
			mouth:Destroy()
			fall.part:Destroy()
			for _, at in loose do
				at:Destroy()
			end
		end)
	end
	model.Destroying:Connect(worn.drop) -- Combat takes the model away without a word to its aura
	return worn
end

-- The first draw. The shaft is there from the start; a star lights at its top and becomes the hole, and the plates of the
-- head come round the wielder one after the other and lock, the crown last. Then the thing has its weight. The game
-- fades the real hammer in late, so what forms here is a copy that is gone when the real one is there.
function Worn.reveal(held: Held)
	local char, handle = held.char, held.root
	local s = stateOf(char)
	s.eaten, s.at = 0, -99
	local hub = Kit.part("Forming")
	hub.Size, hub.CFrame, hub.Parent = Vector3.one * 0.1, handle.CFrame, Kit.folder()
	local copy = WeaponModels.attach(Gravity.ID, hub, CFrame.identity, Kit.folder())
	local plates: { [string]: Plate } = {}
	if copy then
		for _, plate in platesOf(copy) do
			local part = plate.weld.Part1 :: BasePart
			plates[part.Name] = plate
		end
		for _, part in copy:GetChildren() do
			if part:IsA("BasePart") then
				part.Transparency = if part.Name == "Staff" then 0 else 1
			end
		end
	end
	local hole = Gravity.hole()
	local fall = Gravity.fall(7, 0.45, VIOLET)
	local turned, shock, locked, lit, closed, landed = 0, 0, 0, false, false, false

	Gravity.run(SHOWN, function(dt, k, t)
		local camera = workspace.CurrentCamera
		if camera and ViewAngle.first() then -- the wearer sees it form before their eyes, then it goes to the hand
			local ahead = camera.CFrame * CFrame.new(0.9, -3.1, -4.9) * CFrame.Angles(-0.25, 0.5, -0.2)
			hub.CFrame = ahead:Lerp(handle.CFrame, Gravity.ease((t - TAKEN) / (LANDED - 0.15 - TAKEN)))
		else
			hub.CFrame = handle.CFrame
		end
		local form = s.model and s.model:FindFirstChild("Form")
		if form and form:IsA("BasePart") then
			form.Transparency = if k < 1 then 1 else 0 -- the shared light would give the whole outline away
		end
		local heart = hub.CFrame * HEAD
		if t > LIT and not lit then
			lit = true
			Gravity.spark(hub, PALE, 0.8)
		end
		turned += dt * (8 + 10 * k)
		local grown = Gravity.ease((t - LIT) / 0.25)
		hole.place(heart, math.max(grown * (1.5 - 0.5 * math.clamp((t - 0.6) / 0.3, 0, 1)), 0.05), turned, grown)
		fall.part.CFrame = CFrame.new(heart)
		fall.lines.Rate = if t > LIT and t < 0.8 then 46 else 0
		fall.dust.Rate = if t > LIT and t < 0.8 then 110 else 0

		shock *= math.exp(-dt * 16)
		for i, name in ORDER do
			local plate = plates[name]
			local come = math.clamp((t - FIRST - APART * (i - 1)) / FLIGHT, 0, 1)
			if plate and come > 0 then
				local part = plate.weld.Part1 :: BasePart
				local far = 1 - come ^ 1.7
				part.Transparency = if come > 0.12 then 0 else 1
				local way = CFrame.new(plate.out.Unit * far * 5.5 - Vector3.new(0, far * 2.2, 0))
				local lean = CFrame.new(plate.home.Position)
					* CFrame.Angles(far * 2.2, far * (1 + plate.seed), far * 1.4)
					* CFrame.new(-plate.home.Position)
				plate.weld.C0 = CFrame.new(HEAD)
					* CFrame.Angles(0, far * 3.6, 0)
					* way
					* CFrame.new(-HEAD + (if far == 0 then plate.out * shock else Vector3.zero))
					* lean
					* plate.home
				if come == 1 and locked < i then -- it bites: the others jump, a spark at the joint
					locked, shock = i, 0.8
					local joint = hub.CFrame * plate.home.Position
					if i < #ORDER then
						Gravity.spark(hub, if i % 2 == 0 then MAGENTA else GOLD, 0.6, plate.home.Position)
					end
					Gravity.splinters(joint, joint - heart, 0.9, 2, 14, 0.22)
				end
			end
		end

		if t >= FORMED and not closed then
			closed = true
			s.kick, s.eaten, s.at = 0.7, 0.5, os.clock() - HUNGER + 1
			Gravity.spark(handle, GOLD, 0.8) -- the head is on its way down: the light goes with it
			Kit.flash(heart, VIOLET, 9)
		end
		if t >= LANDED and not landed then
			landed = true
			Kit.burst(Gravity.NEBULA, CFrame.new(heart), VIOLET, 0.6, 5)
			local floor = Kit.floor(heart + Vector3.new(0, 2, 0))
			if floor then
				Kit.crater(floor, 2.8, 7, 2, false)
				Kit.mark(floor, Kit.T.crack, 7, 1.6, MAGENTA, 0.25)
				Gravity.fling(floor, 9, 18, 0.5)
				Gravity.lift(floor, 5, 3, 0.4, function()
					return handle.CFrame * HEAD
				end)
			end
			Feel.shake(0.6, heart, 40)
		end
	end, function()
		hole.drop()
		hub:Destroy()
		if copy then
			copy:Destroy()
		end
		task.delay(0.6, fall.part.Destroy, fall.part)
	end)
end

-- Every later draw: the hole breathes in once and the plates snap open.
function Worn.draw(held: Held)
	local heart = held.root.CFrame * HEAD
	Worn.kick(held.char, 0.7)
	Gravity.gulp(heart, 3.6, 0.22, VIOLET, 14)
	task.delay(0.2, function()
		Gravity.star(held.root.CFrame * HEAD, PALE, 1.1)
	end)
end

return Worn
