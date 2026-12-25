--!strict
-- What moves on the one who holds Heaven's Harp: the strings follow the plucking hand and ring after it, a slow swell of
-- sound runs along them. Right click mutes them: a curtain of standing strings
-- between the body and the blow, which gives way where it is struck.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Client = script.Parent.Parent.Parent
local Kit = require(Client.FireballFx.Kit)
local SoulKit = require(Client.WeaponFx.SoulKit)
local ViewAngle = require(Client.ViewAngle)

local Bow = require(script.Parent.Bow)
local Rings = require(script.Parent.Rings)
local Stage = require(script.Parent.Stage)

local Worn = {}

-- Seconds of each blow between which the hand holds the strings (art/heavensharp/motion.py).
local PULLS: { { { number } } } = {
	{ { 0.06, 0.28 } },
	{ { 0.1, 0.3 } },
	{ { 0.3, 0.48 }, { 0.52, 0.68 } },
	{ { 0.32, 0.5 } },
	{ { 0.34, 0.78 } },
	{ { 0.3, 1.22 } },
}
-- Before the two heavy shots the sound gathers: seconds after the start at which a string swings from tip to tip of the bow.
local GATHER: { [number]: { number } } = { [5] = { 0.34 }, [6] = { 0.24, 0.5, 0.76 } }
local LOST = 0.3 -- seconds without a frame after which it is over
local SWELL = 1.7 -- seconds from one swell to the next
local BROKEN = 1
-- Through the own eyes the bow is held before the camera, for the arms are not to be seen: aside at rest, before the eye in a
-- shot, turned about the way of the shot by another angle for each blow.
local REST = CFrame.new(-1.75, -0.95, -3.1) * CFrame.Angles(0, 0, math.rad(-16)) * CFrame.Angles(0, math.rad(-58), 0)
local AIM = CFrame.new(-1.4, -0.8, -3.4)
local GRIP = CFrame.Angles(0, math.rad(-72), 0)
local SINK = 0.28 -- seconds in which it leaves the view downwards when it is put away, and comes back up
local BELOW = Vector3.new(-0.8, -5.5, 0)
local ROLLS = { 16, 34, 8, 26, 44, 12 } -- the upper end leans away from the target

type Pull = { from: number, to: number, rung: boolean }
type Rig = {
	char: Model,
	left: BasePart?,
	hand: BasePart,
	bow: Bow.Bow?,
	scale: number,
	seen: number,
	goal: number,
	power: number,
	pulls: { Pull },
	force: number, -- the strings are shown until then, though the bow is not
	shown: number,
	guard: number,
	raised: number,
	bend: number,
	flare: number,
	broken: number,
	open: number, -- how far the bow is turned about itself, so that its side is seen
	aim: number,
	up: boolean, -- it was there to be seen since it came to the hand
	low: number, -- 0..1, how far it has sunk out of the own view
	busy: number,
	roll: number,
	lyre: { frame: CFrame, wide: number, half: number, count: number }?, -- the block as it stands now
	hold: (() -> ())?, -- places the bow before the eye once this frame's joints are final
	motes: Kit.Unit?,
	parts: { [string]: Stage.Piece },
	alive: boolean,
}

local rigs: { [Model]: Rig } = {}

local MOTES: Kit.Spec = {
	texture = Kit.T.dot,
	size = { 0, 0.16, 0 },
	life = { 0.5, 0.9 },
	speed = { 0.2, 1.2 },
	emission = 1,
	brightness = 2.4,
	shades = { 0.6, 0 },
	alpha = { 0, 0, 1 },
}

local function torsoOf(char: Model): BasePart?
	local torso = char:FindFirstChild("Torso") or char.PrimaryPart
	return if torso and torso:IsA("BasePart") then torso else nil
end

-- Where the person looks, level. The torso turns away with every pose, the root part does not.
local function ahead(char: Model, torso: BasePart): Vector3
	local root = char.PrimaryPart or torso
	local look = root.CFrame.LookVector * Vector3.new(1, 0, 1)
	return if look.Magnitude > 0.1 then look.Unit else Vector3.zAxis
end

local function toward(value: number, goal: number, speed: number, dt: number): number
	return value + (goal - value) * (1 - math.exp(-speed * dt))
end

-- The world frame of the bow in the hand: Y along it, X toward the shooter.
function Worn.frame(char: Model): CFrame?
	local rig = rigs[char]
	if rig and rig.alive and rig.left and rig.left.Parent and rig.bow then
		return rig.left.CFrame * rig.bow.at
	end
	return nil
end

local function piece(rig: Rig, key: string, name: string, color: Color3?): Stage.Piece?
	if not rig.parts[key] then
		local new = Stage.take(name, color)
		if new then
			rig.parts[key] = new
		end
	end
	return rig.parts[key]
end

local function away(rig: Rig, key: string)
	local old = rig.parts[key]
	if old then
		rig.parts[key] = nil
		Stage.give(old)
	end
end

-- Through the own eyes the bow follows the view, not the body: the engine turns the body between two frames.
local function loose(rig: Rig, on: boolean)
	local left = rig.left
	local weld = left and left:FindFirstChildOfClass("Weld")
	if not (left and weld) or weld.Enabled ~= on then
		return
	end
	if on then
		weld.Enabled = false
		left.Anchored = true
	else
		left.Anchored = false
		weld.Enabled = true
	end
end

local function drop(rig: Rig)
	if not rig.alive then
		return
	end
	rig.alive = false
	loose(rig, false)
	if rigs[rig.char] == rig then
		rigs[rig.char] = nil
	end
	for key in table.clone(rig.parts) do
		away(rig, key)
	end
	if rig.motes then
		Kit.finish(rig.motes)
	end
	if rig.bow then
		Bow.drop(rig.bow)
	end
end

-- The block is a lyre held before the body: strong strings between two bars of ivory. `up` 0 to 1 opens it round `frame`,
-- whose back looks at the holder; `half` is half its height and `count` the number of its strings.
local CORDS = 7
local BAR = Color3.fromRGB(222, 204, 194)
local function lyre(rig: Rig, up: number, frame: CFrame, wide: number, half: number, count: number, shown: number)
	local yoke, foot = piece(rig, "yoke", "Yoke", BAR), piece(rig, "foot", "Yoke", BAR)
	if not (yoke and foot) then
		return
	end
	half *= up
	rig.lyre = { frame = frame, wide = wide, half = half, count = count }
	local by = Vector3.new(wide, 2.2, 2.6)
	yoke.part.CFrame = Stage.stretch(yoke, frame * CFrame.new(0, half, 0), by)
	foot.part.CFrame = Stage.stretch(foot, frame * CFrame.new(0, -half, 0) * CFrame.Angles(math.pi, 0, 0), by)
	yoke.part.Transparency, foot.part.Transparency = 1 - up * shown, 1 - up * shown
	for i = 1, CORDS do
		if i > count then
			away(rig, "cord" .. i)
			away(rig, "ink" .. i)
			continue
		end
		local bright, dark = piece(rig, "cord" .. i, "Strand1"), piece(rig, "ink" .. i, "Strand1", Stage.DEEP)
		if bright and dark then
			local place = (i - 1) / (count - 1) - 0.5
			local x = 0.72 * place * wide
			-- the ones in the middle take the blow
			local hurt = rig.bend * math.exp(-(place * 3.5) ^ 2)
			local swing = hurt * (0.3 + 0.7 * math.abs(math.sin(os.clock() * 34 + i)))
			local thick = wide / count * 0.38
			Stage.lay(
				{ bright = bright, dark = dark },
				frame * Vector3.new(x, -half, 0),
				frame * Vector3.new(x, half, 0),
				frame.ZVector,
				thick * (1 + 2.4 * swing),
				thick * (1 + 2.8 * hurt),
				0.9 * shown * up
			)
			bright.part.Color = Stage.GLOW:Lerp(Stage.PALE, rig.flare)
		end
	end
end

-- The guard breaks: the strings of the lyre snap in the middle, one after another from the inside out, and both halves whip
-- away and curl up on the bars, which fly apart.
local SNAP = 0.8 -- seconds until the last of it is gone
local function snap(rig: Rig, near: boolean, bits: number)
	local last = rig.lyre
	if not last then
		return
	end
	local yoke, foot = Stage.take("Yoke", BAR), Stage.take("Yoke", BAR)
	if not (yoke and foot) then
		return
	end
	local half, by = last.half, Vector3.new(last.wide, 2.2, 2.6)
	local held = workspace.CurrentCamera.CFrame:ToObjectSpace(last.frame)
	local ends: { { strand: Stage.Strand, x: number, side: number, down: number, at: number } } = {}
	for i = 1, last.count do
		local place = (i - 1) / (last.count - 1) - 0.5
		local x, at = 0.72 * place * last.wide, 0.03 + 0.22 * math.abs(place)
		for _, down in { 1, -1 } do
			local strand = Stage.strand(1)
			if strand then
				local side = if math.abs(place) < 0.01 then down else math.sign(place)
				table.insert(ends, { strand = strand, x = x, side = side, down = down, at = at })
			end
		end
		local broke = last.frame * Vector3.new(x, 0, 0)
		task.delay(at, function()
			Rings.dashes(broke, nil, 3, bits, Stage.GOLD)
			Rings.dashes(broke, nil, 2, bits)
		end)
	end
	Stage.run(SNAP, function(t)
		local frame = if near then workspace.CurrentCamera.CFrame * held else last.frame
		local off = 1 - (1 - t / SNAP) ^ 2
		local left = 1 - Stage.ease(t, SNAP * 0.6, SNAP)
		local top = frame * CFrame.new(0, half + 1.1 * off, 0.4 * off) * CFrame.Angles(0.5 * off, 0, 0.3 * off)
		local low = frame
			* CFrame.new(0, -half - 0.7 * off, 0.3 * off)
			* CFrame.Angles(math.pi - 0.4 * off, 0, 0.2 * off)
		yoke.part.CFrame, foot.part.CFrame = Stage.stretch(yoke, top, by), Stage.stretch(foot, low, by)
		yoke.part.Transparency, foot.part.Transparency = 1 - left, 1 - left
		for _, one in ends do
			local age = math.clamp((t - one.at) / 0.4, 0, 1)
			local loosed = 1 - (1 - age) ^ 3
			local turn = 2.7 * loosed + 0.25 * math.sin(age * 16) * (1 - age)
			local from = (if one.down > 0 then top else low) * Vector3.new(one.x, 0, 0)
			local on = -frame.UpVector * one.down
			local out = (frame.RightVector * one.side + frame.ZVector * 0.4).Unit
			local long = (half + 0.6 * off * (1 - loosed)) * (1 - 0.5 * loosed)
			Stage.lay(
				one.strand,
				from,
				from + (on * math.cos(turn) + out * math.sin(turn)) * long,
				on * math.sin(turn) - out * math.cos(turn),
				0.3,
				0.25 + 0.34 * long * loosed,
				left
			)
		end
	end, function()
		Stage.give(yoke)
		Stage.give(foot)
		for _, one in ends do
			Stage.cut(one.strand)
		end
	end)
end

local function curtain(rig: Rig, torso: BasePart, first: boolean, mine: boolean)
	local up = rig.guard
	if up < 0.03 then
		rig.lyre = nil
		if rig.parts.yoke then
			away(rig, "yoke")
			away(rig, "foot")
			for i = 1, CORDS do
				away(rig, "cord" .. i)
				away(rig, "ink" .. i)
			end
		end
	elseif first then
		local eye = workspace.CurrentCamera.CFrame
		lyre(rig, up, eye * CFrame.new(0, -0.25, -4 + 0.5 * rig.bend), 4.6, 1.75, 7, 1)
	else
		local look = ahead(rig.char, torso)
		local at = torso.Position + look * (2.5 - rig.bend * 0.9) + Vector3.yAxis * 0.1
		lyre(rig, up, CFrame.lookAt(at, at + look), 4.2, 2.6, 5, if mine then 0.85 else 1)
	end
end

local function step(rig: Rig, dt: number)
	local now = os.clock()
	local torso = torsoOf(rig.char)
	if now - rig.seen > LOST or not rig.hand.Parent or not torso then
		drop(rig)
		return
	end
	local mine = rig.char == Players.LocalPlayer.Character
	local first = mine and ViewAngle.first()
	local block = rig.char:GetAttribute("Blocking") == true or now - rig.raised < 0.35
	block = block and now > rig.broken and rig.goal > 0
	rig.guard = toward(rig.guard, if block then 1 else 0, if block then 24 else 15, dt)
	rig.bend = toward(rig.bend, 0, 7, dt)
	rig.flare = toward(rig.flare, 0, 6, dt)
	curtain(rig, torso, first, mine)

	-- a swell runs from one end of the strings to the other
	local frame = Worn.frame(rig.char)
	local swell = (now % SWELL) / SWELL
	local bow = rig.bow
	local loud = rig.shown * (1 - rig.guard)
	if frame and bow and loud > 0.5 and rig.goal > 0 then
		for i = 1, 2 do
			local belly = piece(rig, `swell{i}`, "Belly", if i == 2 then Stage.DEEP else nil)
			if belly then
				local place = swell * 2.1 - 1.05
				local open = math.sin(swell * math.pi) * (0.24 + 0.14 * rig.power)
				local at = frame * CFrame.new(0.27, place * 0.85, 0) * CFrame.Angles(math.pi / 2, 0, 0)
				local by = Vector3.new(open, open * 0.9, 0.95)
					* (if i == 2 then Vector3.new(1.3, 1.3, 1) else Vector3.one)
				belly.part.CFrame = Stage.stretch(belly, at, by)
				belly.part.Transparency = 1 - loud * math.sin(swell * math.pi) * (if i == 2 then 0.35 else 0.75)
			end
		end
		if not rig.motes then
			rig.motes = Kit.stream(MOTES, frame, Stage.GLOW, 1, 0)
		end
		local motes = rig.motes :: Kit.Unit
		motes.attachment.WorldCFrame = frame * CFrame.new(0.3, swell * 1.8 - 0.9, 0)
		motes.emitter.Rate = (5 + 9 * rig.power) * rig.scale
	else
		away(rig, "swell1")
		away(rig, "swell2")
		if rig.motes then
			rig.motes.emitter.Rate = 0
		end
	end
end

-- Called by the game each frame the weapon is out: `goal` 0 or 1 whether it is there to be seen.
function Worn.wear(char: Model, hand: BasePart, left: BasePart?, scale: number, second: Model?): SoulKit.Worn
	local old = rigs[char]
	if old then
		drop(old)
	end
	local rig: Rig = {
		char = char,
		left = left,
		hand = hand,
		bow = if left and second then Bow.new(second, left) else nil,
		scale = scale,
		seen = os.clock(),
		goal = 0,
		power = 0,
		pulls = {},
		force = 0,
		shown = 0,
		guard = 0,
		raised = 0,
		bend = 0,
		flare = 0,
		broken = 0,
		open = math.rad(-45),
		aim = 0,
		up = false,
		low = 0,
		busy = 0,
		roll = 0,
		lyre = nil,
		hold = nil,
		motes = nil,
		parts = {},
		alive = true,
	}
	rigs[char] = rig
	local link: RBXScriptConnection
	link = RunService.PreRender:Connect(function(dt)
		if rig.alive then
			local hold = rig.hold
			if hold then
				rig.hold = nil
				hold()
			end
			step(rig, dt)
		else
			link:Disconnect()
		end
	end)
	return {
		step = function(dt, goal, power)
			local now = os.clock()
			rig.seen, rig.goal, rig.power = now, goal, power
			local bow, torso = rig.bow, torsoOf(char)
			local weld = left and left:FindFirstChildOfClass("Weld")
			if left and not weld then
				for _, joint in left:GetJoints() do
					if joint:IsA("Weld") and joint.Part1 == left then
						weld = joint
					end
				end
			end
			if not (bow and torso and weld) then
				return
			end
			local handle = (weld :: Weld).C0
			local weight = 0
			for i = #rig.pulls, 1, -1 do
				local pull = rig.pulls[i]
				if now >= pull.to then
					if not pull.rung then
						pull.rung = true
						bow.ring = 1
					end
					table.remove(rig.pulls, i)
				elseif now >= pull.from then
					weight = math.clamp((now - pull.from) / 0.05, 0, 1)
				end
			end
			local broken = now < rig.broken
			-- the game hides the bow at once in the own view when it goes to the back: here it sinks out of the view first
			rig.up = rig.up or goal > 0
			local sinking = rig.up and goal <= 0
			rig.low = math.clamp(rig.low + (if sinking then dt else -dt) / SINK, 0, 1)
			sinking = sinking and rig.low < 1
			rig.shown =
				toward(rig.shown, if (goal > 0 or sinking or now < rig.force) and not broken then 1 else 0, 18, dt)
			local first = char == Players.LocalPlayer.Character and ViewAngle.first()
			local pick = hand.Parent and hand.Parent:FindFirstChild("Plectrum", true)
			if pick and pick:IsA("BasePart") then
				pick.LocalTransparencyModifier = if first then 1 else 0
			end
			if first then
				rig.aim = toward(rig.aim, if now < rig.busy then 1 else 0, if now < rig.busy then 24 else 7, dt)
				if sinking then
					for _, joint in bow.joints do
						local part = joint.weld.Part1
						if part then
							part.LocalTransparencyModifier = 0
						end
					end
				end
				local held = CFrame.new(BELOW * rig.low ^ 2)
					* REST:Lerp(AIM * CFrame.Angles(0, 0, rig.roll) * GRIP, rig.aim)
					* CFrame.new(-0.25 * bow.ring, 0, 0)
				rig.hold = function()
					if left and left.Parent then
						loose(rig, true)
						left.CFrame = workspace.CurrentCamera.CFrame
					end
					-- drawn a little to the side: straight at the eye the strings would be two thick bars
					Bow.step(bow, dt, held, held * Vector3.new(0.8, 0, -0.6), weight, rig.shown * 0.7)
				end
				return
			end
			loose(rig, false)
			local look = (char.PrimaryPart or torso).CFrame:VectorToObjectSpace(torso.CFrame.LookVector)
			local yaw = math.abs(math.atan2(-look.X, -look.Z)) / math.rad(60)
			local open = if char:GetAttribute("Blocking") == true then 0 else math.rad(-45 + 90 * math.clamp(yaw, 0, 1))
			rig.open = toward(rig.open, open, 14, dt)
			local reach = handle:PointToObjectSpace(torso.CFrame:PointToObjectSpace(hand.Position))
			Bow.step(bow, dt, handle:Inverse() * Bow.onArm(handle, rig.open), reach, weight, rig.shown)
		end,
		drop = function()
			drop(rig)
		end,
	}
end

-- Blow `blow` begins at `speed`.
function Worn.swing(char: Model, blow: number, speed: number)
	local rig, pulls = rigs[char], PULLS[blow]
	if rig and pulls then
		local now = os.clock()
		rig.pulls = {}
		rig.busy, rig.roll = now + pulls[#pulls][2] / speed + 0.22, math.rad(ROLLS[blow])
		for _, pull in pulls do
			table.insert(rig.pulls, { from = now + pull[1] / speed, to = now + pull[2] / speed, rung = false })
		end
		local gather: { number } = GATHER[blow] or {}
		for i, wait in gather do
			task.delay(wait / speed, function()
				Worn.chord(char, 2, 1.4 + 0.5 * i, 0.4 / speed, 0)
			end)
		end
	end
end

-- A chord played on the whole bow: `count` strings swing out from tip to tip, `gap` seconds apart and each a little further,
-- up to `reach` studs, and snap back within `life`.
function Worn.chord(char: Model, count: number, reach: number, life: number, gap: number)
	local small = if char == Players.LocalPlayer.Character and ViewAngle.first() then 0.4 else 1
	for i = 1, count do
		local strand = Stage.strand(i % 3 + 1)
		if not strand then
			return
		end
		local angle = math.pi / 2 + (i - 1) * math.pi * (if count % 2 == 0 then 1 + 1 / count else 2 / count)
		local far = reach * small * (0.5 + 0.5 * i / count)
		local starts = (i - 1) * gap
		Stage.run(starts + life, function(t)
			local frame, age = Worn.frame(char), t - starts
			if not frame or age < 0 then
				Stage.lay(strand, Vector3.zero, Vector3.zero, Vector3.yAxis, 0, 0, 0)
				return
			end
			local out = frame.RightVector * math.cos(angle) + frame.LookVector * math.sin(angle)
			local swing = Stage.ease(age, 0, 0.07) * Stage.ring(math.max(age - 0.07, 0), life - 0.07)
			local bend = far * Stage.ease(age, 0, 0.1) * (1 - Stage.ease(age, life * 0.45, life))
			Stage.lay(
				strand,
				frame * Vector3.new(0.3, 2.7, 0),
				frame * Vector3.new(0.3, -2.7, 0),
				out,
				far * 0.14 * swing,
				bend,
				1 - Stage.ease(age, life * 0.8, life)
			)
		end, function()
			Stage.cut(strand)
		end)
	end
end

-- The bow comes off the back: in the own view it rises from below.
function Worn.rise(char: Model)
	local rig = rigs[char]
	if rig then
		rig.up, rig.low = true, 1
	end
end

-- The strings are struck without a shot, `wait` seconds from now; `force` shows them that long though there is no bow yet.
function Worn.pluck(char: Model, wait: number, force: number?)
	local rig = rigs[char]
	if not rig then
		return
	end
	if force then
		rig.force = os.clock() + force
	end
	task.delay(wait, function()
		if rig.alive and rig.bow then
			rig.bow.ring = 1
		end
	end)
end

function Worn.raise(char: Model)
	local rig = rigs[char]
	if rig then
		rig.raised = os.clock()
		if rig.bow then
			rig.bow.ring = 0 -- muted
		end
	end
end

function Worn.struck(char: Model, kind: string)
	local rig, torso = rigs[char], torsoOf(char)
	if not (rig and torso) then
		return
	end
	local look = ahead(char, torso)
	local right = look:Cross(Vector3.yAxis)
	local at = torso.Position + look * 2.7 + Vector3.yAxis * 0.3
	local near = rig.char == Players.LocalPlayer.Character and ViewAngle.first()
	local bits = if near then 0.11 else 1 -- close to the eye they would be slabs
	if near then
		local eye = workspace.CurrentCamera.CFrame
		at = eye.Position + eye.LookVector * 6.5 - eye.UpVector * 1.5
	end
	if kind == "guardBreak" then
		rig.broken = os.clock() + BROKEN
		rig.guard = 0
		snap(rig, near, bits)
		local floor = Kit.floor(torso.Position)
		if floor and not near then
			Kit.fling(floor, 5, 24, 0.5)
		end
	elseif kind == "parry" then
		rig.flare, rig.bend = 1, 0.25
		Rings.dashes(at, look, 5, bits)
		Kit.flash(at, Stage.GLOW, if near then 7 else 16)
		-- the blow is thrown back as one great note: every string of the curtain leaps at the attacker
		local big = if near then 0.7 else 1
		for i = -2, 2 do
			local strand = Stage.strand(1)
			if strand then
				local out = (look + right * i * 0.26).Unit
				Stage.run(0.5, function(t)
					local x = t / 0.5
					local left = 1 - Stage.ease(x, 0.5, 1)
					-- the middle one leads
					local from = at + right * i * 0.8 * big + out * (9 - 0.9 * math.abs(i)) * (1 - (1 - x) ^ 2)
					local tall = Vector3.yAxis * (3 + x - 0.35 * math.abs(i)) * big
					local wide = (0.3 + 0.12 * math.cos(t * 40)) * left * big
					Stage.lay(
						strand,
						from - tall,
						from + tall,
						out,
						wide,
						(0.3 + 0.55 * math.min(x * 4, 1)) * left * big,
						1
					)
				end, function()
					Stage.cut(strand)
				end)
			end
		end
	else
		rig.bend, rig.flare = 1, 0.6
		if not near then
			Rings.open(Kit.facing(at, look), 2, 0.4, 2.6, 0.34, 1.2)
		end
		Rings.dashes(at, look, if near then 5 else 12, bits)
		Kit.flash(at, Stage.GLOW, if near then 4 else 9)
	end
end

return Worn
