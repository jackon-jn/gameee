--!strict
-- The Dark Star while it is held: the plates of its head stand further open and more caught splinters circle it with every
-- blow, the ring of fire turns faster, crystal dust comes loose along its claws and falls into the hole, and a few grains
-- run down the arm that carries it. Also the star dust behind a swing, and the first draw, when the head is built round
-- a new-born hole.
local Client = script.Parent.Parent.Parent
local Feel = require(Client.Feel)
local Kit = require(Client.FireballFx.Kit)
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
}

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

-- The head sheds star dust from `from` to `to` seconds from now, more of it with more `might`.
function Worn.cut(char: Model, from: number, to: number, might: number)
	local s = stateOf(char)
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
	size = { 0.05, 0.2, 0.14, 0.03 },
	life = { 0.6, 1 },
	speed = { 1.1, 2 },
	spread = 24,
	emission = 0.9,
	brightness = 2.4,
	shades = { 0, 0.4 },
	alpha = { 0.3, 0, 0.2 },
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
	alpha = { 1, 0.62, 1 },
	locked = true,
}
local TRICKLE: Kit.Spec = { -- runs down the arm
	texture = Kit.T.dot,
	size = { 0.04, 0.13, 0.03 },
	life = { 0.6, 1.1 },
	speed = { 0.1, 0.5 },
	spread = 180,
	accel = Vector3.new(0, -2.5, 0),
	emission = 1,
	brightness = 2.4,
	alpha = { 0.2, 0, 0.5 },
}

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
		at.CFrame = Kit.facing(spot, (HEAD - spot).Unit)
		at.Parent = handle
		table.insert(loose, at)
		for list, spec in { [grains] = GRAIN, [veils] = VEIL } :: { [{ ParticleEmitter }]: Kit.Spec } do
			local e = Kit.emitter(spec, if spec == VEIL then VIOLET elseif i % 2 == 0 then GOLD else MAGENTA, 1)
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
	local mouth = Instance.new("Attachment")
	mouth.Position, mouth.Parent = HEAD, handle
	local dust = Kit.emitter(RIVER, GOLD, 1)
	dust.Rate, dust.Enabled, dust.Parent = 0, true, mouth

	local level, open, angle, clock, shield = 0, 0, 0, 0, 0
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
		fall.dust.Rate = level * (10 + 34 * full + 50 * shield)
		fall.lines.Rate = level * (2 + 12 * full + 34 * shield) * held.scale
		for i, e in grains do
			e.Rate = level * (5 + 9 * full + 26 * shield + 30 * s.kick)
			veils[i].Rate = level * (1.5 + 2.5 * full + 4 * shield)
		end
		if trickle then
			trickle.Rate = level * (4 + 5 * full)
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

	function worn.drop()
		fall.dust.Rate, fall.lines.Rate, dust.Rate = 0, 0, 0
		for _, chip in chips do
			chip.part:Destroy()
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
