--!strict
-- The Dawnbreaker: a snapped greatsword whose missing half floats before it as nine shards of light. Its cuts are panes
-- that light up along the swing and shatter; every blow draws the shards nearer, and the last one is struck with the
-- whole blade. That cut stays open in the air, cracks twice, and the sun rises out of it. Shards.luau moves the blade,
-- Panes.luau the light it throws. How it plays: docs/anims/dawnbreaker.md.
local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SlashPath = require(ReplicatedStorage.Shared.SlashPath)
local WeaponAnims = require(ReplicatedStorage.Shared.WeaponAnims)

local Client = script.Parent.Parent
local Kit = require(Client.FireballFx.Kit)
local ViewAngle = require(Client.ViewAngle)
local SoulKit = require(Client.WeaponFx.SoulKit)

local Panes = require(script.Panes)
local Shards = require(script.Shards)
local Sounds = require(script.Sounds)

local TIP = table.clone(SoulKit.STAR)
TIP.locked = true

local LAST = 6 -- the blow of the whole blade
local LIGHT, DAWN = Shards.LIGHT, Shards.DAWN
local NEAR = { 0.3, 0.45, 0.6, 0.75, 0.88, 1 } -- how whole the blade is in each blow
-- The crescent of each blow, seen from the body. `at` is where its thickest place passes, `run` the way of the cut on the
-- screen of the player (degrees, 0 to the right, 90 up); it bulges to the right of that way and `lean` ahead. An `arch`
-- bulges to the left: the way round the body, seen from behind and above, where the middle of a low cut is not hidden.
local CUTS = {
	{ at = Vector3.new(0.2, 1.3, -6.4), run = 203, lean = 0.78, size = 9 },
	{ at = Vector3.new(2.2, 0.1, -5.6), run = 322, lean = 0.52, size = 7.5 },
	{ at = Vector3.new(3.2, 3.4, -4.4), run = 153, lean = 0.78, size = 7 },
	{ at = Vector3.new(0.6, 0.6, -5.6), run = 350, lean = 0.75, size = 8.5, arch = true },
	{ at = Vector3.new(1.2, 3.1, -5.2), run = 248, lean = 0.6, size = 7.2, slam = true },
	{ at = Vector3.new(1.8, 1.1, -6), run = 196, lean = 0.75, size = 10.5 },
}
local PIVOT = Vector3.new(0, 0.9, 0) -- the shoulders, about which the blade goes round
local BEATS, DAWNS = { 0.5, 0.8 }, 1.15 -- of the summon: WeaponPacks.Dawnbreaker, burst.storm

local Pack = {}

local wholes: { [Model]: boolean } = setmetatable({}, { __mode = "k" }) :: any
local uncut: { [Model]: boolean } = setmetatable({}, { __mode = "k" }) :: any -- the last cut is not through yet

-- The crescent of blow `step`: +Y to its thickest place, the cut runs along +X.
local function seatOf(step: number): (CFrame, number)
	local cut = CUTS[step] or CUTS[1]
	local eyes = ViewAngle.first()
	local size = cut.size * (if eyes then 0.75 else 1)
	local run = math.rad(cut.run)
	local along = Vector3.new(math.cos(run), math.sin(run), 0)
	local bulge = if cut.arch then -1 else 1
	local out = Vector3.new(along.Y, -along.X, 0) * bulge * math.sqrt(1 - cut.lean ^ 2) - Vector3.zAxis * cut.lean
	local at = cut.at - Vector3.zAxis * (if eyes then 1.5 else 0)
	return CFrame.fromMatrix(at - out * size * 0.8, along, out), size
end

-- How many panes of the crescent at `seat` the tip of the blade has passed, counted in the plane of the cut. Read off the
-- blade itself: its clip stands still in a hitstop and starts late after another pose, which no timer can know.
local function follow(held: Shards.Held, root: BasePart, seat: CFrame, size: number): () -> number
	local along = seat.XVector
	local function angle(p: Vector3): number
		local rel = p - PIVOT
		return math.atan2(rel:Dot(along), -rel.Z)
	end
	local places = table.create(Panes.COUNT) :: { number }
	for i = 1, Panes.COUNT do
		places[i] = angle(seat * Panes.middle(i, Vector3.one * size))
	end
	local before: number? = nil
	local count = 0
	return function()
		local now = angle(root.CFrame:PointToObjectSpace(held.root.CFrame * Vector3.new(0, 5, 0)))
		if before then
			local turned = (now - before + math.pi) % (2 * math.pi) - math.pi
			now = before + turned
			while turned > 0 and count < Panes.COUNT and now >= places[count + 1] do
				count += 1
			end
		elseif now > places[Panes.COUNT] then -- drawn back past the spine: it still has the whole way to go
			now -= 2 * math.pi
		end
		before = now
		return count
	end
end

local function rootOf(char: Model): BasePart?
	local root = char:FindFirstChild("HumanoidRootPart") or char.PrimaryPart
	return if root and root:IsA("BasePart") then root else nil
end

-- How much larger than a person `target` is.
local function sizeOf(target: Model): number
	return math.clamp(target:GetExtentsSize().Y / 5.5, 0.8, 2.6)
end

-- How deep `target` is from its skin to its middle; 0 for whoever is about as large as a person.
local function depthOf(target: Model): number
	if sizeOf(target) <= 1.6 then
		return 0
	end
	local box = target:GetExtentsSize()
	return math.min(box.X, box.Z) / 2
end

-- How far a cut `reach` studs ahead of `root` has to come back so that it is not drawn inside a giant.
local function inside(root: BasePart, reach: number): number
	local back = 0
	for _, foe in CollectionService:GetTagged("Enemy") do
		local place = if foe:IsA("Model") and foe:IsDescendantOf(workspace) then foe:GetPivot().Position else nil
		if place and (place - root.Position).Magnitude < 40 then
			local deep = depthOf(foe)
			local way = root.CFrame:PointToObjectSpace(place) * Vector3.new(1, 0, 1)
			if deep > 0 and way.Z < 0 and math.abs(way.X) < deep then
				back = math.max(back, reach - (-way.Z - deep - 1))
			end
		end
	end
	return math.min(back, reach - 2)
end

local function star(at: Vector3, color: Color3, scale: number)
	Kit.burst(SoulKit.STAR, CFrame.new(at), color, scale, 1)
end

-- A star that stays on the tip of the blade while it moves.
local function tipStar(held: Shards.Held, scale: number)
	local tip = Instance.new("Attachment")
	tip.Position = Vector3.new(0.13, 6, 0)
	local light = Kit.emitter(TIP, DAWN, scale)
	light.Parent, tip.Parent = tip, held.root
	light:Emit(1)
	Debris:AddItem(tip, 0.5)
end

-- Through the eyes the blade is out of view while it is swung back, so the pieces join in front of them: they fly in from
-- both sides, close to a small sun low in the view, and leave it one after the other to the right, where the blade comes
-- from.
local function rush(seconds: number)
	local wide = Vector3.new(1.25, 1.25, 1)
	Panes.play("Dawn", Panes.ALL, seconds, function(i: number, t: number)
		local camera = workspace.CurrentCamera
		if not camera then
			return nil, nil
		end
		local k = math.clamp((t - 0.02 * i) / (seconds - 0.45), 0, 1)
		local go = math.clamp((t - seconds + 0.14 + 0.02 * i) / 0.14, 0, 1) ^ 2
		local side = if i % 2 == 0 then 1 else -1
		local from = Vector3.new(side * (3 + 0.12 * i), 0.9 * math.sin(i * 2.1), -4)
		local home = Panes.middle(i, wide) + Vector3.new(0, -1.75, -3.2)
		local near = 1 - (1 - k) ^ 2.4
		return camera.CFrame * CFrame.new(from:Lerp(home, near):Lerp(Vector3.new(5, 0.4, -4), go)) * CFrame.Angles(
			0,
			(1 - near) * 3 * side,
			(1 - near) * i
		),
			wide * math.min(t * 10, 1)
	end)
end

-- Before the last cut the panes rise behind the body like a sun on the horizon and rush one after the other into the
-- blade, which is whole when the last one is in, after `seconds`.
local function crown(held: Shards.Held, root: BasePart, seconds: number)
	local wide, fly = Vector3.new(4.2, 4.2, 1), 0.13
	Panes.play("Dawn", Panes.ALL, seconds, function(i: number, t: number)
		local rise = math.clamp((t - 0.1 - 0.02 * math.abs(i - 5)) / 0.22, 0, 1)
		local up = 1 - (1 - rise) ^ 3
		local go = math.clamp((t - (seconds - fly - 0.03 * (Panes.COUNT - i))) / fly, 0, 1)
		local middle = Panes.middle(i, wide) * (0.8 + 0.3 * up)
		local at = root.CFrame * CFrame.new(middle.X, middle.Y - 2.4 + 2.4 * up, 1.4)
		return at:Lerp(held.root.CFrame * CFrame.new(0, 2 + 0.45 * i, 0), go ^ 2) * CFrame.Angles(0, 0, go * 2),
			wide * up * (1 - 0.7 * go)
	end)
end

function Pack.wear(held: Shards.Held, model: Model): SoulKit.Worn
	return Shards.wear(held, model)
end

function Pack.back(model: Model): SoulKit.Worn
	return Shards.back(model)
end

function Pack.swing(held: Shards.Held, step: number, clip: WeaponAnims.Clip, speed: number, full: boolean)
	local char, root = held.char, rootOf(held.char)
	if not root then
		return
	end
	wholes[char] = full
	local strokes = SlashPath.strokes(clip)
	local last = strokes[#strokes]
	uncut[char] = nil
	if full and last then
		-- thrown wide first, so that everyone sees them come together
		uncut[char] = true
		Shards.burst(char, 0.8)
		local join = (last.from - 0.04) / speed
		if ViewAngle.first() and char == Players.LocalPlayer.Character then
			rush((last.to - 0.08) / speed)
		else
			crown(held, root, join)
		end
		task.delay(math.max(join - 0.24, 0), Shards.pull, char, 1, 0.5)
		task.delay(join, function()
			if held.root.Parent and wholes[char] then
				Shards.join(char, (last.to - last.from) / speed + 0.45)
				tipStar(held, if ViewAngle.first() then 0.4 else 0.75)
				Sounds.play("dawn_crack", held.root, 0.5, 0.9)
			end
		end)
	else
		Shards.pull(char, NEAR[step] or 0.3, ((if last then last.to else 0.5) + 0.2) / speed)
	end
	local heavy = step >= LAST - 1
	local cut = CUTS[step] or CUTS[1]
	if cut.slam and last then
		-- the overhead slam splits the ground in front of the body
		task.delay(last.to / speed, function()
			local floor = root.Parent and Kit.floor(root.CFrame * Vector3.new(0, 0, inside(root, 5) - 5))
			if floor then
				Kit.crater(floor, 3.4, 5, 2.2, true)
				Kit.fling(floor, math.ceil(5 * held.scale), 24, 0.6)
				Kit.mark(floor, Kit.T.crack, 9, 2.2, LIGHT, 0.3)
			end
		end)
	end
	for _, stroke in strokes do
		local start = stroke.from / speed
		task.delay(start, function()
			if root.Parent == nil then
				return
			end
			local seat, size = seatOf(step)
			if cut.slam then
				seat += Vector3.zAxis * inside(root, -cut.at.Z)
			end
			local count, thrown = follow(held, root, seat, size), false
			Panes.cut(function()
				return root.CFrame * seat
			end, {
				skin = if full then "Dawn" else "Slash",
				size = Vector3.new(size, size, size),
				passed = function()
					local now = count()
					if now >= 5 and not thrown then
						thrown = true
						uncut[char] = nil
						local amount = math.ceil((if heavy then 14 else 8) * held.scale)
						local edge = root.CFrame
							* seat
							* CFrame.new(0, size * 0.8, 0)
							* CFrame.Angles(0, 0, -math.pi / 2)
						Kit.shoot(SoulKit.LINES, edge, if full then DAWN else LIGHT, amount, 20, 44)
					end
					return now
				end,
				latest = stroke.to / speed - start + 0.08,
				hold = if full then 0.16 elseif cut.slam then 0.03 else 0.06,
				life = if full then 0.6 elseif heavy then 0.45 else 0.34,
				speed = if cut.slam then 40 elseif heavy then 20 else 14,
				throw = if cut.slam then (root.CFrame.LookVector + Vector3.yAxis * 0.35).Unit else nil,
			})
		end)
	end
end

function Pack.hit(held: Shards.Held, target: Model, at: Vector3, step: number, _stab: boolean, heavy: boolean)
	local root = rootOf(held.char)
	if not root then
		return
	end
	local whole = step >= LAST and wholes[held.char] == true
	local color, size = if whole then DAWN else LIGHT, sizeOf(target)
	local away = (at - root.Position) * Vector3.new(1, 0, 1)
	away = if away.Magnitude > 0.1 then away.Unit else root.CFrame.LookVector
	local front = at - away * size
	-- through the eyes a full star would cover the head of whoever is hit
	local first = ViewAngle.first()
	local eyes = if first then 0.22 else 1
	local lift = if first then 0 else 0.9 * size
	star(front + Vector3.new(0, lift, 0), color, (if heavy then 1.6 else 1.15) * math.min(size, 1.4) * eyes)
	local throw = Kit.facing(front, (away + Vector3.new(0, 0.55, 0)).Unit)
	Kit.shoot(SoulKit.LINES, throw, color, math.ceil((if heavy then 16 else 9) * held.scale), 24, 50)
	Panes.splinters(
		throw,
		if whole then "Dawn" else "Slash",
		if heavy then 10 else 6,
		if heavy then 30 else 24,
		1.1,
		1.5 * size * (if first then 0.5 else 1)
	)
end

-- `frame` turned about its own height toward this client's camera, so that a flat shape in it is never seen edge-on. It
-- stays within 60 degrees of its own plane and always shows the camera its +Z side.
local function toward(frame: CFrame): CFrame
	local eye = frame:PointToObjectSpace(workspace.CurrentCamera.CFrame.Position)
	local side = math.atan2(eye.X, eye.Z)
	local base = if math.abs(side) > math.pi / 2 then math.pi * math.sign(side) else 0
	return frame * CFrame.Angles(0, base + math.clamp(side - base, -math.pi / 3, math.pi / 3), 0)
end

-- The sun: a rim of nine panes that stands up out of the ground and long rays between them. `size` is its radius.
-- `from`: where it stands in the turned frame.
local function sunrise(ground: CFrame, size: number, seconds: number, from: CFrame?)
	local turned: CFrame? = nil
	-- turned when it is first drawn: only then the camera is the one that sees it
	local function seat(): CFrame
		local frame = turned or toward(ground) * (from or CFrame.identity)
		turned = frame
		return frame
	end
	local rim = Vector3.new(size, size, size / 6)
	Panes.play("Dawn", Panes.ALL, seconds, function(i: number, t: number)
		local up = 1 - (1 - math.min(t / 0.12, 1)) ^ 3
		local k = math.clamp((t - 0.24) / (seconds - 0.24), 0, 1)
		local middle = Panes.middle(i, rim)
		local out = middle.Unit
		local drift = out * k * (2 - k) * size * 0.8
		-- its long feet stay where they stand and are gone first, or they would lie on the grass like poles
		local foot = math.clamp(1.6 - 2.7 * middle.Y / size, 0, 1)
		local fall = Vector3.new(0, -k * k * size * 0.35, 0)
		local tumble = k * (1 - foot)
		-- its ends bend toward the viewer, round whoever stands in it
		local bend = Vector3.new(0, 0, math.abs(middle.X) * 0.55)
		return seat() * CFrame.new((middle + bend) * (0.35 + 0.65 * up) + (drift + fall) * (1 - foot)) * CFrame.Angles(
			tumble * (i % 3 - 1) * 2.4,
			tumble * (i % 2 - 0.5) * 3 - middle.X / size * 0.6,
			tumble * (5 - i) * 0.3
		),
			rim * (0.4 + 0.6 * up) * math.max(1 - k * (1 + foot), 0) ^ 0.8
	end)
	Panes.play("Dawn", { 2, 8, 2, 8, 2, 8, 2 }, 0.42, function(i: number, t: number)
		local lean = math.rad((i - 4) * 12 + (if i % 2 == 0 then 5 else -3)) -- a fan that stays high above the grass
		local grow = 1 - (1 - math.min(t / 0.1, 1)) ^ 2
		local thin = 1 - math.clamp((t - 0.12) / 0.3, 0, 1)
		local long = size * (if i % 2 == 0 then 1.5 else 1.1) * grow
		return seat() * CFrame.Angles((i % 3 - 1) * 0.45, 0, -lean) * CFrame.new(0, size * 0.4 + long * 0.65, 0),
			Vector3.new(size * 0.34 * thin, long * 1.3, 2 * thin)
	end)
end

-- `late`: seconds of the summon that were spent waiting for the blade.
local function openCut(held: Shards.Held, at: Vector3, caught: { Model }, late: number)
	local char, root = held.char, rootOf(held.char)
	if not root then
		return
	end
	local size, deep = 1, 0
	for _, body in caught do
		size = math.max(size, sizeOf(body))
		deep = math.max(deep, depthOf(body))
	end
	local flat = (at - root.Position) * Vector3.new(1, 0, 1)
	local away = if flat.Magnitude > 1 then flat.Unit else root.CFrame.LookVector
	-- a giant's body would hide it all: there the cut opens before its skin, over the head of whoever struck it
	local giant = deep > 0
	if giant then
		at -= away * math.clamp(deep + 1, 0, math.max(flat.Magnitude - 2, 0))
	end
	-- through the eyes it is smaller and further out, so that whoever it holds can still be seen
	local first = ViewAngle.first()
	local small = if first then 0.65 else 1
	at += away * (if first and not giant then 2.5 else 0)
	size = math.min(size, 1.5) * small
	local dawns = DAWNS - late
	local eyes = if first then 0.35 else 1
	-- seen from the player: X to the right, Y up, the cut stands across the way
	local ground = CFrame.lookAt(at, at + away)
	local heart = at + Vector3.new(0, 3 * size + (if giant then 4 else 0), 0)
	local floor = Kit.floor(at + Vector3.new(0, 2, 0))

	-- the cut stays open, slanted as it was struck, and is torn a little wider at each beat
	local cut = CFrame.new(heart) * ground.Rotation * CFrame.Angles(0, 0, math.rad(38)) * CFrame.new(0, -4.6 * size, 0)
	local wide = Vector3.new(6.4, 6.4, 1.6) * size
	Panes.play("Dawn", Panes.ALL, dawns, function(i: number, t: number)
		local torn = 0
		for _, beat in BEATS do
			local since = t + late - beat
			if since > 0 then
				torn += 0.09 + 0.2 * math.exp(-since * 14)
			end
		end
		local gather = math.clamp((t - (dawns - 0.16)) / 0.16, 0, 1) ^ 2
		local middle = Panes.middle(i, wide)
		local core = Vector3.new(0, 4.6 * size, 0)
		local out = middle + (middle - core) * torn
		local shiver = math.sin(t * 60 + i * 2) * 0.05 * torn
		return cut * CFrame.new(out:Lerp(core, gather) + Vector3.new(0, 0, shiver)) * CFrame.Angles(
			torn * (i % 3 - 1) * 0.6,
			torn * (i % 2 - 0.5),
			gather * 2
		),
			wide * Vector3.new(1, 0.55 + 0.25 * torn, 1) * (1 - 0.85 * gather)
	end)
	-- light runs in over the ground from where nobody gets away
	if floor then
		local lying = CFrame.new(floor.position + floor.normal * 0.15)
		for round = 0, 1 do
			Panes.play("Slash", Panes.ALL, dawns - 0.1, function(i: number, t: number)
				local k = t / (dawns - 0.1)
				local far = (13 - 9 * k * k) * size
				local ring = Vector3.new(far, far, 0.8)
				return lying
					* CFrame.Angles(0, round * math.pi + k * 1.6, 0)
					* CFrame.Angles(-math.pi / 2, 0, 0)
					* CFrame.new(Panes.middle(i, ring)),
					ring * Vector3.new(0.8, 0.45 * math.min(t / 0.15, 1), 1)
			end)
		end
	end
	-- splinters of dawn go round everyone it holds, closer and closer
	for n = 1, math.min(#caught, 4) do
		local prey = rootOf(caught[n])
		if prey then
			local tall = math.min(sizeOf(caught[n]), 1.8) * small
			Panes.play("Dawn", { 3, 5, 7, 9, 5, 7 }, dawns, function(i: number, t: number)
				local k = t / dawns
				local round = i * 1.05 + t * (2 + 5 * k)
				local far = (3.4 - 1.9 * k * k) * tall
				local high = ((i % 3 - 1) * 1.5 + 0.3) * tall
				return CFrame.new(if giant then heart else prey.Position) * CFrame.Angles(0, round, 0) * CFrame.new(
					0,
					high,
					far
				) * CFrame.Angles(0.3, 0, 1.2 + k * 2),
					Vector3.new(2.2, 2.2, 0.8) * tall * math.min(t / 0.2, 1)
			end)
		end
	end
	for _, beat in BEATS do
		task.delay(math.max(beat - late, 0), function()
			Sounds.play("dawn_crack", heart, 0.8)
			Panes.splinters(CFrame.new(heart), "Dawn", 6, 20, math.pi, 1.6 * size)
		end)
	end
	Sounds.play("dawn_rise", heart, 0.9)

	task.delay(dawns, function()
		Shards.burst(char, 1)
		star(heart, DAWN, 2.6 * size * eyes)
		Kit.flash(heart, DAWN, 26 * eyes)
		sunrise(ground, 8.5 * size, 0.95)
		Panes.splinters(CFrame.new(heart), "Dawn", math.ceil(16 * held.scale), 46, 1.5, 2.2 * size)
		Kit.shoot(SoulKit.LINES, CFrame.new(heart), DAWN, math.ceil(40 * held.scale), 40, 90)
		if floor then
			Kit.crater(floor, 6.5 * size, 10, 3, true)
			Kit.fling(floor, math.ceil(9 * held.scale), 34, size)
			Kit.mark(floor, Kit.T.crack, 15 * size, 3, DAWN, 0.25)
			Kit.burst(SoulKit.PUFF, CFrame.new(floor.position), floor.color, 1.6 * size, math.ceil(12 * held.scale))
		end
		Sounds.play("dawn_break", heart, 1)
		Sounds.play("dawn_boom", heart, 1)
	end)
end

-- The cut stays open where the blade went through, so it waits for the blade; the sun still rises when the blow lands.
function Pack.storm(held: Shards.Held, at: Vector3, caught: { Model })
	task.spawn(function()
		local late = 0
		while uncut[held.char] and late < 0.5 do
			late += task.wait()
		end
		openCut(held, at, caught, late)
	end)
end

-- The first draw: panes whirl up round the owner and rush into the blade; behind them the horizon lights up and breaks.
function Pack.reveal(held: Shards.Held)
	local char, root = held.char, rootOf(held.char)
	if not root then
		return
	end
	Shards.form(char)
	for round = 0, 1 do
		Panes.play("Slash", Panes.ALL, 1.08, function(i: number, t: number)
			local k = math.clamp(t / 1.08, 0, 1)
			local angle = round * math.pi + i * 0.33 + t * (3 + 7 * k)
			local far = 5.2 - 3.6 * k ^ 3
			local high = -2.6 + (1.2 + 0.42 * i) * k * 1.5
			local gone = math.clamp((k - 0.85) / 0.15, 0, 1)
			local at = root.Position + Vector3.new(math.cos(angle) * far, high, math.sin(angle) * far)
			at = at:Lerp((held.root.CFrame * CFrame.new(0, 3.5, 0)).Position, gone)
			local come = math.min(t / 0.25, 1)
			return CFrame.lookAt(at, root.Position + Vector3.new(0, high, 0)) * CFrame.Angles(0, 0, 0.5 + k * 2),
				Vector3.new(4.2, 4.2, 1) * come * (1 - 0.8 * gone)
		end)
	end
	task.delay(1.1, function()
		if held.root.Parent == nil then
			return
		end
		Shards.pull(char, 1, 0.3)
		star((held.root.CFrame * CFrame.new(0, 3.6, 0)).Position, DAWN, 1.7)
		sunrise(root.CFrame, 5.4, 0.8, CFrame.new(0, -2.6, -1.8)) -- behind the owner for every camera
		Kit.shoot(SoulKit.LINES, root.CFrame, DAWN, math.ceil(22 * held.scale), 22, 46)
		local floor = Kit.floor(root.Position)
		if floor then
			Kit.burst(SoulKit.PUFF, CFrame.new(floor.position), Color3.new(1, 1, 1), 1, math.ceil(8 * held.scale))
		end
		task.delay(0.3, function()
			Shards.burst(char, 0.8)
		end)
	end)
end

function Pack.draw(held: Shards.Held)
	Shards.burst(held.char, 1)
	task.delay(0.18, function()
		if held.root.Parent then
			local edge = held.root.CFrame * CFrame.new(0, 3.6, 0)
			star(edge.Position, LIGHT, 0.6)
			Panes.splinters(edge, "Slash", 4, 12, 0.9, 1)
		end
	end)
end

function Pack.raise(held: Shards.Held)
	Shards.raise(held.char)
end

function Pack.block(held: Shards.Held, kind: string, _mine: boolean)
	local root = rootOf(held.char)
	if not root then
		return
	end
	local guard = root.CFrame * CFrame.new(0, 0.6, -2.6)
	if kind == "parry" then -- the sun comes up over the blade
		sunrise(guard * CFrame.new(0, -1.6, -0.6), 3.6, 0.6)
		star(guard.Position, DAWN, 1.1)
		Shards.burst(held.char, 0.5)
		Sounds.play("dawn_crack", guard.Position, 0.9)
		Sounds.play("dawn_boom", guard.Position, 0.45)
	elseif kind == "guardBreak" then
		Shards.burst(held.char, 1.6)
		star(guard.Position, LIGHT, 1.2)
		Panes.splinters(guard, "Slash", 22, 34, 1.6, 2.6)
		Sounds.play("dawn_break", guard.Position, 0.9)
	else
		Shards.burst(held.char, 0.3)
		star(guard.Position, LIGHT, 0.6)
		Panes.splinters(guard * CFrame.Angles(-math.pi / 2, 0, 0), "Slash", 5, 16, 1, 1.1)
		Sounds.play("dawn_block", guard.Position, 1)
	end
end

Pack.form = LIGHT
Pack.rest = CFrame.fromMatrix(
	Vector3.new(3.4, -2.9, -3.6),
	Vector3.new(0.929, 0.368, -0.044),
	Vector3.new(-0.281, 0.621, -0.732)
)
Pack.eyes = true
Pack.voice = Sounds.voice

return Pack
