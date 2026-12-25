--!strict
-- What the wielder of the Fate Cards wears: the book that floats open beside the left hand, five cards that circle and
-- turn to their faces hit by hit, the card in the right hand, the eye at the brow, and the fan of cards that blocks.
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")

local Client = script.Parent.Parent.Parent
local Kit = require(Client.FireballFx.Kit)
local SoulKit = require(Client.WeaponFx.SoulKit)
local ViewAngle = require(Client.ViewAngle)

local Stage = require(script.Parent.Stage)

local Worn = {}

local BOOK = 0.8 -- size of the book
local CARD = 0.74 -- and of a card on its way round the body
local HAND = 0.7
local RADIUS = 2.55
local HINGE = 0.13 -- studs from the middle of the book to the hinge of a cover

-- Torso space: the closed book flat between the shoulders, its head up, its spine to one side.
local ON_BACK = CFrame.fromMatrix(Vector3.new(0.5, 0.15, 0.78), Vector3.zAxis, -Vector3.xAxis, -Vector3.yAxis)

type Slot = {
	name: string,
	piece: Stage.Piece?,
	born: number, -- clock at which it leaves the book
	turn: number, -- 0 shows its back, 1 its face
	open: boolean,
	flip: number, -- whole turns still to go
	at: CFrame,
}
type Rig = {
	char: Model,
	root: BasePart,
	left: BasePart?,
	scale: number,
	second: Model?,
	seen: number, -- last step of the look; without one the rig goes
	goal: number,
	shown: number,
	power: number,
	book: CFrame, -- in the space of the body's heading
	opens: number, -- clock at which the book opens
	open: number,
	slap: number, -- seconds since it opened
	stow: number,
	turn: number, -- of the ring of cards
	kick: number,
	slots: { Slot },
	hand: Stage.Piece?,
	holds: string, -- the name of the card in the hand
	drawn: number, -- which of the five comes next
	speed: number, -- of the attacks
	since: number, -- clock at which it slid there
	from: CFrame,
	fan: number,
	raised: number,
	bend: number,
	broken: number,
	brow: Stage.Piece?,
	block: Stage.Piece?,
	leaf: Stage.Piece?,
	leafed: number,
	light: Part?,
	lamp: PointLight?,
	rising: ParticleEmitter?,
	alive: boolean,
}

local rigs: { [Model]: Rig } = {}

local RISING: Kit.Spec = { -- light off the open pages
	texture = Kit.T.dot,
	size = { 0, 0.16, 0.12, 0 },
	life = { 0.6, 1.2 },
	speed = { 0.8, 2.2 },
	spread = 14,
	emission = 0.7,
	brightness = 1.9,
	shades = { 0.25, 0, -0.2 },
	alpha = { 0, 0.1, 1 },
}

local function torsoOf(char: Model): BasePart?
	local torso = char:FindFirstChild("Torso")
	return if torso and torso:IsA("BasePart") then torso else nil
end

local function own(rig: Rig): boolean
	local camera = workspace.CurrentCamera.CameraSubject
	return camera ~= nil and camera:IsDescendantOf(rig.char)
end

local function drop(rig: Rig)
	rig.alive = false
	if rigs[rig.char] == rig then
		rigs[rig.char] = nil
	end
	for _, slot in rig.slots do
		if slot.piece then
			Stage.give(slot.piece)
			slot.piece = nil
		end
	end
	for _, piece in { rig.hand or false, rig.brow or false, rig.block or false, rig.leaf or false } do
		if piece then
			Stage.give(piece :: Stage.Piece)
		end
	end
	rig.hand, rig.brow, rig.block, rig.leaf = nil, nil, nil, nil
	if rig.light then
		rig.light:Destroy()
		rig.light = nil
	end
end

-- Shows `piece` at `frame`; one without a size is moved out of sight. `veil`: how see-through it is.
local function put(piece: Stage.Piece?, frame: CFrame, size: number, veil: number?)
	if piece then
		piece.part.CFrame = if size > 0.02 then Stage.at(piece, frame, size) else CFrame.new(0, -400, 0)
		piece.part.Transparency = veil or 0
	end
end

-- The covers and pages of the held book, `open` 0..1.
local function shape(parts: { Instance }, root: BasePart, book: CFrame, open: number, wide: number)
	local at = root.CFrame:Inverse() * book
	for _, part in parts do
		local weld = part:FindFirstChildOfClass("Weld")
		local middle = part:GetAttribute("Middle")
		if not (part:IsA("BasePart") and weld and typeof(middle) == "Vector3") then
			continue
		end
		local full = part:GetAttribute("Full")
		if typeof(full) ~= "Vector3" then
			full = part.Size
			part:SetAttribute("Full", full)
		end
		local size = BOOK
		local fold = CFrame.new()
		local name = part.Name
		if name ~= "Spine" and name ~= "Ribbon" then
			local side = if name == "Front" or name == "PagesLeft" then -1 else 1
			local pages = name == "PagesLeft" or name == "PagesRight"
			if pages and open < 0.2 then
				size = 0.01 -- the closed block of pages stands in for them
			end
			local lift = side * ((1 - open) * (if pages then 72 else 90) + wide)
			fold = CFrame.new(side * HINGE * BOOK, 0, 0)
				* CFrame.Angles(0, 0, math.rad(lift))
				* CFrame.new(-side * HINGE * BOOK, 0, 0)
		end
		part.Size = (full :: Vector3) * size
		weld.C0 = at * fold * CFrame.new(middle * size)
	end
end

local function step(rig: Rig, dt: number)
	local now = os.clock()
	local torso, body = torsoOf(rig.char), rig.char.PrimaryPart
	if not torso or not body or now - rig.seen > 0.3 or not rig.root.Parent then
		drop(rig)
		return
	end
	local function near(rate: number): number
		return 1 - math.exp(-rate * dt)
	end
	local mine = own(rig)
	local first = mine and ViewAngle.first()
	local camera = workspace.CurrentCamera.CFrame
	rig.shown += math.clamp(rig.goal - rig.shown, -5 * dt, 7 * dt)
	local look = Vector3.new(body.CFrame.LookVector.X, 0, body.CFrame.LookVector.Z)
	local heading = CFrame.lookAlong(torso.Position, if look.Magnitude > 0.05 then look else -Vector3.zAxis)

	-- the book -------------------------------------------------------------------------------------------------------
	local wants = now >= rig.opens and rig.goal > 0
	if wants and rig.open < 0.05 then
		rig.slap = 0
	end
	rig.slap += dt
	rig.open += math.clamp((if wants then 1 else 0) - rig.open, -5 * dt, 9 * dt)
	rig.stow += ((if rig.goal > 0 or now < rig.opens then 0 else 1) - rig.stow) * near(10)
	local left = rig.left
	local book = heading * CFrame.new(-2.55, 0.55, -1.15)
	if left then
		local held = heading:PointToObjectSpace(left.Position)
		-- far enough out to be seen past the arm from behind
		local place = Vector3.new(-2.7, 0.6, -1.15):Lerp(held, 0.3)
		-- it never comes into the body, wherever the arm is
		place = Vector3.new(math.min(place.X, -2.2), math.clamp(place.Y, -0.5, 1.2), math.min(place.Z, -0.9))
		place += Vector3.new(0, 0.07 * math.sin(now * 2.1), 0)
		local tilt = CFrame.Angles(math.rad(34 + 2 * math.sin(now * 1.3)), 0, math.rad(4))
		local goal = CFrame.new(place) * tilt
		if first then
			goal = heading:ToObjectSpace(
				camera * CFrame.new(-1.75, -1.25, -3.1) * CFrame.Angles(math.rad(48), 0, math.rad(-4))
			)
			rig.book = goal
		end
		rig.book = rig.book:Lerp(goal, near(14))
		book = heading * rig.book
		if rig.stow > 0.02 then
			book = book:Lerp(torso.CFrame * ON_BACK, rig.stow)
		end
		local second = rig.second
		if second and second.Parent then
			-- thrown open, the covers swing past their place and back
			local wide = 14 * math.exp(-7 * rig.slap) * math.sin(rig.slap * 26) * rig.open
			shape(second:GetChildren(), left, book, rig.open, wide)
			local cover = second:FindFirstChild("Front")
			local steel = if cover and cover:IsA("BasePart") then 1 - cover.LocalTransparencyModifier else 1
			if first then -- close to the eye half faded covers are a ghost: there they are whole or not there
				for _, part in second:GetChildren() do
					if part:IsA("BasePart") then
						part.LocalTransparencyModifier = if steel > 0.5 then 0 else 1
					end
				end
			end
			put(rig.block, book, if rig.open < 0.2 and steel > 0.5 then BOOK else 0)
		end
	end
	-- each throw turns a page
	local over = (now - rig.leafed) / 0.34
	put(
		rig.leaf,
		book * CFrame.Angles(0, 0, math.rad(8 + 158 * Stage.ease(over, 0, 1))),
		if over < 1 and rig.open > 0.9 then BOOK * 0.96 else 0
	)
	if rig.light and rig.rising then
		rig.light.CFrame = book * CFrame.new(0, 0.35, 0)
		if rig.lamp then
			local day = Lighting.ClockTime > 6 and Lighting.ClockTime < 18.5
			rig.lamp.Brightness = (if day then 0.25 else 0.4) * rig.open * rig.shown
		end
		rig.rising.Rate = rig.open * rig.shown * (7 + 12 * rig.power) * math.max(rig.scale, 0.4)
	end

	-- the five cards ---------------------------------------------------------------------------------------------------
	local guards = rig.char:GetAttribute("Blocking") == true or now - rig.raised < 0.35
	if now < rig.broken then
		guards = false
	end
	rig.fan += ((if guards then 1 else 0) - rig.fan) * near(if guards then 26 else 11)
	rig.bend *= math.exp(-9 * dt)
	rig.kick *= math.exp(-4 * dt)
	rig.turn += dt * (0.75 + 5 * rig.kick)
	local full = rig.power > 0.97
	local radius = RADIUS + (if full then 0.35 else 0)
	local eyeward = Vector3.new(camera.LookVector.X, 0, camera.LookVector.Z)
	local toEye = CFrame.lookAlong(Vector3.zero, if eyeward.Magnitude > 0.05 then eyeward else Vector3.zAxis)
	local lies = math.floor(rig.power * 5 + 0.5)
	for i, slot in rig.slots do
		local out = (now - slot.born) / 0.38
		if out <= 0 or rig.shown < 0.02 then
			put(slot.piece, CFrame.new(), 0)
			slot.at = book
			slot.turn, slot.open = 0, false
			continue
		end
		local open = i <= lies
		if open ~= slot.open then
			slot.open = open
			if open and rig.goal > 0 then
				Stage.glitter(slot.at.Position, math.ceil(7 * rig.scale), if first then 0.5 else 1)
			end
		end
		slot.turn += math.clamp((if open then 1 else 0) - slot.turn, -6 * dt, 6 * dt)
		slot.flip = math.max(slot.flip - 3.2 * dt, 0)
		-- the ring: every card sways, but always shows this client's camera which side is up
		local a = rig.turn + i * math.pi * 0.4
		local ring = heading.Position
			+ Vector3.new(
				math.cos(a) * radius,
				0.55 + 0.22 * math.sin(now * 1.7 + i * 2) + (if full then 0.5 else 0),
				math.sin(a) * radius
			)
		local at = CFrame.new(ring)
			* toEye
			* CFrame.Angles(0, 0.45 * math.sin(a * 1 + i) + math.pi * slot.turn, 0.1 * math.sin(now + i))
		local size = CARD
		if first then -- a low row before the eye, so that the reading can be seen
			at = camera
				* CFrame.new(-0.55 + 0.42 * i, -1.32 + 0.03 * math.sin(now * 2 + i), -2.7)
				* CFrame.Angles(math.rad(-16), math.pi * slot.turn, 0)
			size = 0.3
		end
		if rig.fan > 0.01 then -- a hand of cards, held out to the attacker with the backs to them
			local lean = math.rad((3 - i) * (if first then 15 else 20))
			local pivot = if first
				then camera * CFrame.new(0.6, -2.75, -3.6 + 0.5 * rig.bend)
				else heading * CFrame.new(0.15, -2.1, -2.7 + 0.55 * rig.bend)
			local fan = pivot
				* CFrame.Angles(math.rad(-6 + 14 * rig.bend), 0, lean)
				* CFrame.new(0, 2.35, 0.07 * i)
				* CFrame.Angles(0, math.pi, 0)
			at = at:Lerp(fan, rig.fan)
			size += ((if first then 0.86 else 1.42) - size) * rig.fan
		end
		if slot.flip > 0 then
			at *= CFrame.Angles(0, slot.flip * math.pi * 2, 0)
		end
		if out < 1 then
			local k = Stage.ease(out, 0, 1)
			-- high over the shoulder, so that it is seen from behind too
			local rise = Vector3.new(0, (if first then 0.8 else 2.6) * math.sin(math.pi * k), 0)
			at = CFrame.new(book.Position:Lerp(at.Position, k) + rise)
				* book.Rotation:Lerp(at.Rotation, k)
				* CFrame.Angles(0, (1 - k) * math.pi * 2, 0)
			size *= (0.35 + 0.65 * k) * (1 + (if first then 0 else 0.7) * math.sin(math.pi * k))
		end
		slot.at = at
		put(slot.piece, at, size * rig.shown, if first and rig.fan > 0.3 then 0.35 else 0)
	end

	-- the card in the hand and the eye at the brow -------------------------------------------------------------------
	local wanted = if full then "Great" else Stage.CARDS[rig.drawn] -- the finished reading: the last card is drawn
	if rig.holds ~= wanted or not rig.hand then
		if rig.hand then
			Stage.give(rig.hand)
		end
		rig.hand, rig.holds = Stage.take(wanted), wanted
	end
	local hold = rig.root.CFrame * CFrame.new(0, 0.5, 0)
	local slid = math.clamp((now - rig.since) / 0.13, 0, 1)
	if now < rig.since then
		put(rig.hand, hold, 0)
	else
		put(rig.hand, rig.from:Lerp(hold, Stage.ease(slid, 0, 1)), HAND * rig.shown * (1 - rig.fan))
	end
	local head = rig.char:FindFirstChild("Head")
	if rig.brow and head and head:IsA("BasePart") then
		if first or rig.shown < 0.02 then
			put(rig.brow, head.CFrame, 0)
		else -- the lid opens as the reading fills
			local lid = 0.4 + 0.6 * rig.power
			rig.brow.part.CFrame = Stage.stretch(
				rig.brow,
				head.CFrame * CFrame.new(0, 0.36, -0.86 - 0.05 * rig.power),
				Vector3.new(0.85, 0.75 * lid, 1.2) * rig.shown
			)
		end
	end
end

local function rigOf(char: Model, root: BasePart, left: BasePart?, scale: number, second: Model?): Rig
	local known = rigs[char]
	if known and known.alive and known.root == root then
		return known
	end
	if known then
		drop(known)
	end
	local now = os.clock()
	local rig: Rig = {
		char = char,
		root = root,
		left = left,
		scale = scale,
		second = second,
		seen = now + 0.5,
		goal = 0,
		shown = 0,
		power = 0,
		book = CFrame.new(-2.55, 0.55, -1.15),
		opens = now,
		open = 0,
		slap = 9,
		stow = 0,
		turn = 0,
		kick = 0,
		slots = {},
		hand = Stage.take(Stage.CARDS[1]),
		holds = Stage.CARDS[1],
		drawn = 1,
		speed = 1,
		since = now + 0.5,
		from = root.CFrame,
		fan = 0,
		raised = 0,
		bend = 0,
		broken = 0,
		brow = Stage.take("Brow"),
		block = Stage.take("Block"),
		leaf = Stage.take("Leaf"),
		leafed = 0,
		alive = true,
	}
	for i, name in Stage.CARDS do
		rig.slots[i] = {
			name = name,
			piece = Stage.take(name),
			born = now + 0.2 + i * 0.04,
			turn = 0,
			open = false,
			flip = 0,
			at = root.CFrame,
		}
	end
	local light = Kit.part("Pages")
	light.Size = Vector3.new(1.5, 0.1, 1)
	local rising = Kit.emitter(RISING, Stage.GOLD, 1)
	rising.Shape = Enum.ParticleEmitterShape.Box
	rising.Rate, rising.Enabled = 0, true
	rising.Parent = light
	-- the open pages light the wielder and the cards round them
	local lamp = Instance.new("PointLight")
	lamp.Shadows, lamp.Color, lamp.Range, lamp.Brightness = false, Stage.GOLD, 13, 0
	lamp.Parent = light
	light.Parent = Kit.folder()
	rig.light, rig.rising, rig.lamp = light, rising, lamp
	for _, piece in { rig.hand or false, rig.brow or false, rig.block or false, rig.leaf or false } do
		if piece then
			(piece :: Stage.Piece).part.CFrame = CFrame.new(0, -400, 0)
		end
	end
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

function Worn.wear(char: Model, root: BasePart, left: BasePart?, scale: number, second: Model?): SoulKit.Worn
	rigOf(char, root, left, scale, second)
	return {
		step = function(_, goal, power)
			local rig = rigOf(char, root, left, scale, second)
			rig.seen, rig.goal, rig.power = os.clock(), goal, power
		end,
		drop = function()
			local rig = rigs[char]
			if rig and rig.root == root then
				drop(rig)
			end
		end,
	}
end

-- The copy on the back: the closed book flat between the shoulders. `twin` hangs where a left weapon would.
function Worn.back(root: BasePart, twin: Model?): SoulKit.Worn
	local parts = if twin then twin:GetChildren() else {}
	local block = Stage.take("Block")
	local welded: BasePart? = nil
	if block and twin then
		local part = block.part:Clone()
		Stage.give(block)
		part.Anchored, part.Massless, part.CanCollide = false, true, false
		part.Size = block.full * BOOK
		local weld = Instance.new("Weld")
		weld.Part0, weld.Part1, weld.Parent = root, part, part
		part.Parent = twin
		welded = part
	end
	return {
		step = function()
			local joint = root:FindFirstChildOfClass("Weld")
			local torso = joint and joint.Part0
			if not (joint and torso) then
				return
			end
			local out = math.clamp(joint.C0.Position.Z - 0.74, 0, 1.5)
			local book = torso.CFrame * CFrame.new(0, 0, out) * ON_BACK
			local first = parts[1]
			local hold = first and first:FindFirstChildOfClass("Weld")
			local base = hold and hold.Part0
			if base then
				shape(parts, base, book, 0, 0)
			end
			local weld = welded and welded:FindFirstChildOfClass("Weld")
			if weld and block then
				weld.C0 = root.CFrame:Inverse() * book * CFrame.new(block.middle * BOOK)
			end
		end,
		drop = function() end,
	}
end

-- The book stays closed for `wait` seconds, then opens and lets the five cards out.
function Worn.opens(char: Model, wait: number)
	local rig = rigs[char]
	if rig then
		local at = os.clock() + wait
		rig.opens, rig.open = at, 0
		rig.since = at + 0.3
		for i, slot in rig.slots do
			slot.born = at + 0.03 + i * 0.045
		end
	end
end

-- Lets go of the card in the hand: what it shows and where it was. The next one slides out of the ring, and the book
-- fills the gap.
function Worn.release(char: Model): (string, CFrame?)
	local rig = rigs[char]
	if not rig then
		return Stage.CARDS[1], nil
	end
	local now = os.clock()
	local name, at = rig.holds, rig.root.CFrame * CFrame.new(0, 0.5, 0)
	rig.drawn = rig.drawn % #Stage.CARDS + 1
	rig.kick, rig.leafed = 1, now
	local slot = rig.slots[rig.drawn]
	local wait = 0.12 / rig.speed
	rig.since, rig.from = now + wait, slot.at
	slot.born = math.max(slot.born, now + wait)
	return name, at
end

function Worn.rate(char: Model, speed: number)
	local rig = rigs[char]
	if rig then
		rig.speed = math.clamp(speed, 0.5, 2.5)
	end
end

-- Where the book is or will be.
function Worn.place(char: Model): Vector3?
	local rig, body = rigs[char], char.PrimaryPart
	local torso = torsoOf(char)
	if not rig or not body or not torso then
		return nil
	end
	return (CFrame.new(torso.Position) * body.CFrame.Rotation * rig.book).Position
end

export type Dealt = { name: string, at: CFrame }

-- The finished reading: all five cards leave the wielder, and closed ones come back after `wait` seconds.
function Worn.deal(char: Model, wait: number): { Dealt }
	local rig = rigs[char]
	local list: { Dealt } = {}
	local torso = torsoOf(char)
	for i, name in Stage.CARDS do
		local at = if rig then rig.slots[i].at elseif torso then torso.CFrame else CFrame.new()
		list[i] = { name = name, at = at }
		if rig then
			rig.slots[i].born = os.clock() + wait + i * 0.07
		end
	end
	if rig then
		rig.since = os.clock() + wait + 0.4
		rig.from = rig.slots[rig.drawn].at
	end
	return list
end

function Worn.raise(char: Model)
	local rig = rigs[char]
	if rig then
		rig.raised = os.clock()
	end
end

-- The fan was struck: "blockHit" turns one card over, "parry" the whole hand in a wave, "guardBreak" scatters them.
function Worn.struck(char: Model, kind: string)
	local rig = rigs[char]
	local torso = torsoOf(char)
	if not rig or not torso then
		return
	end
	local ahead = torso.CFrame.LookVector
	local at = torso.Position + ahead * 2.9 + Vector3.new(0, 0.3, 0)
	local small = if own(rig) and ViewAngle.first() then 0.5 else 1
	if kind == "guardBreak" then
		rig.broken, rig.fan = os.clock() + 1, 0
		for i, slot in rig.slots do
			local from, spin = slot.at, 7 + i
			local push = (ahead * 5 + torso.CFrame.RightVector * (3 - i) * -6 + Vector3.new(0, 9 - i, 0))
			Stage.fly(slot.name, 0.85, function(t)
				return CFrame.new(from.Position + push * t - Vector3.new(0, 16 * t * t, 0))
					* from.Rotation
					* CFrame.Angles(spin * t, spin * 0.7 * t, 0),
					1.2 * small * (1 - Stage.ease(t, 0.55, 0.85))
			end)
			slot.born = os.clock() + 0.85 + i * 0.05
		end
		Stage.leaf(at, ahead * 16, math.ceil(12 * rig.scale), 0.9, 1.1 * small)
	elseif kind == "parry" then
		rig.raised = os.clock() + 0.3
		for i, slot in rig.slots do
			task.delay((i - 1) * 0.035, function()
				slot.flip = 1
			end)
		end
		Stage.star(at, 1.1 * small, ahead, math.ceil(16 * rig.scale))
		Stage.leaf(at, ahead * 26, math.ceil(14 * rig.scale), 0.5, small)
		Kit.flash(at, Stage.GOLD, 14)
	else
		rig.bend = 1
		local slot = rig.slots[math.random(2, 4)]
		slot.flip = 1
		Stage.star(slot.at.Position + ahead * 0.4, 0.6 * small, ahead, math.ceil(8 * rig.scale))
		Stage.leaf(slot.at.Position, ahead * 12, math.ceil(5 * rig.scale), 0.8, 0.8 * small)
	end
end

return Worn
