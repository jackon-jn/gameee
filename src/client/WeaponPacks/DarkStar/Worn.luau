--!strict
-- The Dark Star while it is held: the plates of its head stand further open and more caught splinters circle it with every
-- blow, the ring of fire turns faster, star dust falls into the hole, and a small ring of light goes round the arm.
-- Also the river of light behind a swing, and the first draw, when the head gathers round a new-born hole.
local Client = script.Parent.Parent.Parent
local Feel = require(Client.Feel)
local Kit = require(Client.FireballFx.Kit)
local ViewAngle = require(Client.ViewAngle)
local SoulKit = require(Client.WeaponFx.SoulKit)

local Gravity = require(script.Parent.Gravity)

local Worn = {}

local HEAD = Gravity.HEAD
local GOLD, PALE, VIOLET, MAGENTA, DEEP = Gravity.GOLD, Gravity.PALE, Gravity.VIOLET, Gravity.MAGENTA, Gravity.DEEP
local FORMED = 1.08 -- seconds into the first draw at which the head closes: the motion lets it drop there
local HUNGER = 6 -- seconds until the head has forgotten its last blow
local CAUGHT = 4 -- splinters in its orbit when it is full

export type Held = { char: Model, root: BasePart, left: BasePart?, scale: number }
type State = {
	eaten: number, -- 0..1, how much the hole has swallowed
	at: number, -- os.clock() of the last blow
	kick: number, -- the plates are knocked apart, settles by itself
	raised: number, -- os.clock() of the last block
	form: number, -- os.clock() of the first draw
	cut: number, -- 0 no swing, 1 a swing, more: a mighty one
}

local states: { [Model]: State } = setmetatable({}, { __mode = "k" }) :: any

local function stateOf(char: Model): State
	local s = states[char]
	if not s then
		s = { eaten = 0, at = -99, kick = 0, raised = -99, form = -99, cut = 0 }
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

-- The head draws its river of light from `from` to `to` seconds from now, `might` wide.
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

-- `out`: how far past the middle of the head this layer runs, so that the bright one is the edge of the cut.
local function river(handle: BasePart, width: number, out: number, colors: ColorSequence, life: number, light: number)
	local a, b, trail = Instance.new("Attachment"), Instance.new("Attachment"), Instance.new("Trail")
	trail.Attachment0, trail.Attachment1, trail.FaceCamera = a, b, true
	trail.Texture, trail.TextureMode = Kit.T.flameStrip, Enum.TextureMode.Stretch
	trail.Color, trail.Lifetime, trail.MinLength = colors, life, 0.05
	trail.LightEmission, trail.LightInfluence, trail.Brightness = light, 0, if light > 0 then 2.4 else 1
	trail.WidthScale = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.7),
		NumberSequenceKeypoint.new(0.2, 1),
		NumberSequenceKeypoint.new(1, 0),
	})
	trail.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, if light > 0 then 0 else 0.5), -- the dark layer must not hide the bright ones
		NumberSequenceKeypoint.new(0.6, if light > 0 then 0.15 else 0.6),
		NumberSequenceKeypoint.new(1, 0.9),
	})
	trail.Enabled = false
	a.Parent, b.Parent, trail.Parent = handle, handle, handle
	return { trail = trail, a = a, b = b, width = width, out = out }
end

function Worn.wear(held: Held, model: Model): SoulKit.Worn
	local char, handle = held.char, held.root
	local arm = char:FindFirstChild("Right Arm")
	local plates, disc, discHome = platesOf(model)

	local fall = Gravity.fall(2, 0.55, VIOLET)
	local orbit = Gravity.ring(2, GOLD, MAGENTA, 0.8)
	local cuff = Gravity.ring(2, GOLD, VIOLET, 0.85)
	local chips: { { part: BasePart, size: Vector3, show: number } } = {}
	for i = 1, CAUGHT do
		local part = Gravity.chip(i, 0.32)
		if part then
			table.insert(chips, { part = part, size = part.Size, show = 0 })
		end
	end
	local rivers = {
		river(handle, 6, 0, ColorSequence.new(DEEP, VIOLET), 0.62, 0),
		river(handle, 4.8, 0.2, ColorSequence.new(MAGENTA, VIOLET), 0.56, 0.8),
		river(handle, 1.7, 1.5, ColorSequence.new(PALE, GOLD), 0.48, 0.9),
	}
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

		-- the first draw: the plates come in on a spiral and slam shut round the hole
		local forming = now - s.form
		local far = if forming < FORMED then 1 - math.clamp((forming - 0.6) / (FORMED - 0.6), 0, 1) ^ 2 else 0
		for _, plate in plates do
			local breath = 0.05 * math.sin(clock * 1.9 + plate.seed) * level
			local move = plate.out * (open + breath * 2 + s.kick * 1.1)
			local at = CFrame.new(move) * plate.home
			if far > 0 then
				local turn = CFrame.Angles(0, far * (2.4 + 0.4 * plate.seed), 0)
				local lean = CFrame.Angles(far * 1.4, far * plate.seed, far * 0.9)
				at = CFrame.new(HEAD) * turn * CFrame.new(plate.out * far * 14 - HEAD) * at * lean
			end
			plate.weld.C0 = at
		end

		-- what falls into it
		fall.part.CFrame = CFrame.new(heart)
		fall.dust.Rate = level * (10 + 34 * full + 50 * shield)
		fall.lines.Rate = level * (2 + 12 * full + 34 * shield) * held.scale
		local tilt = steel * CFrame.Angles(math.rad(66), 0, math.rad(20))
		local round = if shield > 0.05 then tilt:Lerp(Gravity.toEye(heart), shield * 0.8) else tilt
		orbit.place(
			round.Rotation + heart,
			1.55 + 0.35 * open + 0.5 * shield,
			angle * 0.7,
			level * math.clamp(0.2 + 0.7 * full + shield, 0, 0.95),
			0.22 + 0.3 * full + 0.3 * shield,
			0.12
		)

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

		if arm and arm:IsA("BasePart") then
			cuff.place(
				arm.CFrame * CFrame.new(0, -0.35, 0) * CFrame.Angles(0.25, 0, 0.12),
				0.84,
				clock * 2.6,
				level * 0.75,
				0.16
			)
		end

		local cutting = s.cut > 0 and level > 0.3
		for _, r in rivers do
			if cutting and not r.trail.Enabled then
				local might = s.cut * (if ViewAngle.first() then 0.7 else 1)
				local middle, half = HEAD + Vector3.yAxis * r.out * might, Vector3.yAxis * r.width / 2 * might
				r.a.Position, r.b.Position = middle + half, middle - half
			end
			r.trail.Enabled = cutting
		end
		dust.Rate = if cutting then 130 * s.cut * math.max(held.scale, 0.5) else 0
	end

	function worn.drop()
		local from = level
		fall.dust.Rate, fall.lines.Rate, dust.Rate = 0, 0, 0
		for _, chip in chips do
			chip.part:Destroy()
		end
		for _, r in rivers do
			r.trail:Destroy()
			r.a:Destroy()
			r.b:Destroy()
		end
		Gravity.run(0.3, function(_, k)
			orbit.place(CFrame.new(fall.part.Position), 1.55 * (1 - k), angle + 3 * k, from * 0.4 * (1 - k), 0.25)
			if arm and arm:IsA("BasePart") then
				cuff.place(arm.CFrame * CFrame.new(0, -0.35, 0), 0.84, 3 * k, from * 0.7 * (1 - k), 0.16)
			end
		end, function()
			orbit.drop()
			cuff.drop()
			mouth:Destroy()
			fall.part:Destroy()
		end)
	end
	return worn
end

-- The first draw. The empty fist goes up; a star lights over it, goes dark and becomes the hole, light falls to it from
-- all round, the crystal comes in and closes, and then the thing has its weight.
function Worn.reveal(held: Held)
	local char, handle = held.char, held.root
	local s = stateOf(char)
	s.form, s.eaten, s.at = os.clock(), 0, -99
	local hole = Gravity.hole()
	local fall = Gravity.fall(8, 0.5, VIOLET)
	local round = Gravity.ring(4, GOLD, VIOLET, 0.75)
	local turned = 0
	local lit = false
	Gravity.run(FORMED, function(dt, k, t)
		local heart = handle.CFrame * HEAD
		local grown = Gravity.ease((t - 0.2) / 0.3)
		local shut = math.clamp((t - 0.75) / (FORMED - 0.75), 0, 1) ^ 2
		turned += dt * (6 + 16 * k)
		if t > 0.12 and not lit then
			lit = true
			Gravity.star(heart, PALE, 1.5)
		end
		hole.place(heart, math.max(grown * (2.3 - 1.3 * shut), 0.05), turned, if t > 0.2 then 1 - shut ^ 6 else 0)
		fall.part.CFrame = CFrame.new(heart)
		fall.lines.Rate = if t > 0.15 and t < 0.85 then 90 else 0
		fall.dust.Rate = if t > 0.1 and t < 0.85 then 150 else 0
		local flat = CFrame.new(heart) * CFrame.Angles(0.3, 0, 0.22)
		round.place(flat, 5.4 - 4 * shut - 1.6 * k, turned * 0.5, grown * (1 - shut), 0.8 - 0.4 * k, 0.3)
	end, function()
		hole.drop()
		round.drop()
		task.delay(0.6, function()
			fall.part:Destroy()
		end)
		local heart = handle.CFrame * HEAD
		s.kick, s.eaten, s.at = 0.9, 0.5, os.clock() - HUNGER + 1
		Gravity.star(heart, PALE, 2.4)
		Gravity.rays(heart, 9, 6, 0.9, 0.32)
		Gravity.wave(CFrame.new(heart) * CFrame.Angles(0.2, 0, 0.15), 6.5, 1.1, 0.42, GOLD, VIOLET)
		Kit.burst(Gravity.NEBULA, CFrame.new(heart), VIOLET, 0.8, 7)
		Kit.burst(Gravity.TWINKLE, CFrame.new(heart), GOLD, 0.8, 10)
		Kit.flash(heart, VIOLET, 14)
		Feel.shake(0.35, heart, 40)
		task.delay(0.16, function() -- it falls to the ground before the feet
			local floor = Kit.floor(handle.CFrame * HEAD + Vector3.new(0, 2, 0))
			if floor then
				Kit.crater(floor, 2.6, 6, 2.5, false)
				Kit.mark(floor, Kit.T.crack, 6, 2.5, MAGENTA, 0.3)
				Kit.fling(floor, 6, 16, 0.4)
				Feel.shake(0.5, floor.position, 40)
			end
		end)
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
