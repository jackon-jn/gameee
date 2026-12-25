--!strict
-- The Dawnbreaker: a snapped greatsword whose missing half floats before it as nine shards of light. Its cuts are panes
-- that light up along the swing and shatter; every blow draws the shards nearer, and the last one is struck with the
-- whole blade. That cut stays open in the air, cracks twice, and the sun rises out of it. Shards.luau moves the blade,
-- Panes.luau the light it throws. How it plays: docs/anims/dawnbreaker.md.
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

local LAST = 6 -- the blow of the whole blade
local LIGHT, DAWN = Shards.LIGHT, Shards.DAWN
local NEAR = { 0.3, 0.45, 0.6, 0.75, 0.88, 1 } -- how whole the blade is in each blow
-- The crescent of each blow, seen from the body. `at` is where its thickest place passes, `run` the way of the cut on the
-- screen of the player (degrees, 0 to the right, 90 up); it bulges to the right of that way and `lean` ahead.
local CUTS = {
	{ at = Vector3.new(-0.6, 0.9, -4.2), run = 222, lean = 0.55, size = 7 },
	{ at = Vector3.new(0.6, -0.5, -4.2), run = 36, lean = 0.55, size = 7.2 },
	{ at = Vector3.new(0, 0.7, -5), run = 184, lean = 0.68, size = 8 },
	{ at = Vector3.new(0, -2, -4.4), run = 4, lean = 0.45, size = 9 },
	{ at = Vector3.new(-1.1, 1, -4.6), run = 266, lean = 0.3, size = 8, twin = true },
	{ at = Vector3.new(-0.8, 1.4, -5), run = 225, lean = 0.45, size = 11.5 },
}
local RINGS = { 1, 2, 3, 4, 5, 6, 7, 8, 9, 1, 2, 3, 4, 5, 6, 7, 8, 9 }
local BEATS, DAWNS = { 0.5, 0.8 }, 1.15 -- of the summon: WeaponPacks.Dawnbreaker, burst.storm

local Pack = {}

local wholes: { [Model]: boolean } = setmetatable({}, { __mode = "k" }) :: any

-- The crescent of blow `step`: +Y to its thickest place, the cut runs along +X. `side` -1 is its mirror image.
local function seatOf(step: number, side: number): (CFrame, number)
	local cut = CUTS[step] or CUTS[1]
	local eyes = ViewAngle.first()
	local size = cut.size * (if eyes then 0.75 else 1)
	local run = math.rad(cut.run)
	local along = Vector3.new(math.cos(run), math.sin(run), 0)
	local out = Vector3.new(along.Y, -along.X, 0) * side * math.sqrt(1 - cut.lean ^ 2) - Vector3.zAxis * cut.lean
	local at = cut.at * Vector3.new(side, 1, 1) - Vector3.zAxis * (if eyes then 1.5 else 0)
	return CFrame.fromMatrix(at - out * size * 0.8, along, out), size
end

local function rootOf(char: Model): BasePart?
	local root = char:FindFirstChild("HumanoidRootPart") or char.PrimaryPart
	return if root and root:IsA("BasePart") then root else nil
end

-- How much larger than a person `target` is.
local function sizeOf(target: Model): number
	return math.clamp(target:GetExtentsSize().Y / 5.5, 0.8, 2.6)
end

local function star(at: Vector3, color: Color3, scale: number)
	Kit.burst(SoulKit.STAR, CFrame.new(at), color, scale, 1)
end

-- Before the last cut a broken ring of light closes round the body and runs into the blade.
local function closeRing(root: BasePart, seconds: number)
	local count = Panes.COUNT
	Panes.play("Slash", RINGS, seconds, function(i: number, t: number)
		local k = t / seconds
		local shut = k ^ 1.6
		local wide = 6.2 - 4.7 * shut
		local half = Vector3.new(wide, wide, wide)
		local round = CFrame.Angles(math.rad(-62), 0, 0) -- flat round the body, its far side raised for the camera
			* CFrame.Angles(0, 0, -2 * k - 7 * k ^ 3 + (if i > count then math.pi else 0))
		local shown = math.min(t / 0.12, 1) * (1 - math.clamp((k - 0.88) / 0.12, 0, 1))
		local middle = Panes.middle((i - 1) % count + 1, half)
		local lie = CFrame.fromAxisAngle(Vector3.new(-middle.Y, middle.X, 0).Unit, 0.7) -- like a crown: no side sees it edge-on
		return root.CFrame * CFrame.new(0, 0.4 + 0.8 * shut, 0) * round * CFrame.new(middle) * lie,
			Vector3.new(wide * 0.95, wide * 0.8, wide / 5) * shown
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
	Shards.pull(char, if full then 1 else (NEAR[step] or 0.3), ((if last then last.to else 0.5) + 0.2) / speed)
	if full and last then
		closeRing(root, last.from / speed)
	end
	local heavy = step >= LAST - 1
	local cut = CUTS[step] or CUTS[1]
	if cut.twin and last then
		-- the overhead slam splits the ground in front of the body
		task.delay(last.to / speed, function()
			local floor = root.Parent and Kit.floor(root.CFrame * Vector3.new(0, 0, -5))
			if floor then
				Kit.crater(floor, 3.4, 5, 2.2, true)
				Kit.fling(floor, math.ceil(5 * held.scale), 24, 0.6)
				Kit.mark(floor, Kit.T.crack, 9, 2.2, LIGHT, 0.3)
			end
		end)
	end
	for _, stroke in strokes do
		for side = 1, if cut.twin then -1 else 1, -2 do
			task.delay(math.max(stroke.from / speed - 0.02, 0), function()
				if root.Parent == nil then
					return
				end
				local seat, size = seatOf(step, side)
				local head = math.clamp((stroke.to - stroke.from) / speed, 0.08, 0.15)
				Panes.cut(function()
					return root.CFrame * seat
				end, {
					skin = if full then "Dawn" else "Slash",
					size = Vector3.new(size, size, size),
					head = head,
					hold = if full then 0.16 elseif heavy then 0.1 else 0.06,
					life = if full then 0.6 elseif heavy then 0.45 else 0.34,
					speed = if heavy then 20 else 14,
				})
				task.delay(head * 0.6, function()
					local amount = math.ceil((if heavy then 14 else 8) * held.scale)
					local edge = root.CFrame * seat * CFrame.new(0, size * 0.8, 0) * CFrame.Angles(0, 0, -math.pi / 2)
					Kit.shoot(SoulKit.LINES, edge, if full then DAWN else LIGHT, amount, 20, 44)
				end)
			end)
		end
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
	local eyes = if ViewAngle.first() then 0.55 else 1
	star(front + Vector3.new(0, 0.9 * size, 0), color, (if heavy then 1.6 else 1.15) * size * eyes)
	local throw = Kit.facing(front, (away + Vector3.new(0, 0.55, 0)).Unit)
	Kit.shoot(SoulKit.LINES, throw, color, math.ceil((if heavy then 16 else 9) * held.scale), 24, 50)
	Panes.splinters(
		throw,
		if whole then "Dawn" else "Slash",
		if heavy then 10 else 6,
		if heavy then 30 else 24,
		1.1,
		1.5 * size
	)
end

-- The sun: a rim of nine panes that stands up out of the ground and long rays between them. `size` is its radius.
local function sunrise(ground: CFrame, size: number, seconds: number)
	local rim = Vector3.new(size, size, size / 6)
	Panes.play("Dawn", Panes.ALL, seconds, function(i: number, t: number)
		local up = 1 - (1 - math.min(t / 0.12, 1)) ^ 3
		local k = math.clamp((t - 0.24) / (seconds - 0.24), 0, 1)
		local middle = Panes.middle(i, rim)
		local out = middle.Unit
		local drift = out * k * (2 - k) * size * 0.8
		local fall = Vector3.new(0, -k * k * size * 0.35, 0)
		return ground * CFrame.new(middle * (0.35 + 0.65 * up) + drift + fall) * CFrame.Angles(
			k * (i % 3 - 1) * 2.4,
			k * (i % 2 - 0.5) * 3,
			k * (5 - i) * 0.3
		),
			rim * (0.4 + 0.6 * up) * (1 - k) ^ 0.8
	end)
	Panes.play("Dawn", { 2, 8, 2, 8, 2, 8, 2 }, 0.42, function(i: number, t: number)
		local lean = math.rad((i - 4) * 25 + (if i % 2 == 0 then 6 else -4))
		local grow = 1 - (1 - math.min(t / 0.1, 1)) ^ 2
		local thin = 1 - math.clamp((t - 0.12) / 0.3, 0, 1)
		local long = size * (if i % 2 == 0 then 2.3 else 1.7) * grow
		return ground * CFrame.Angles(0, 0, -lean) * CFrame.new(0, size * 0.5 + long * 0.35, 0),
			Vector3.new(size * 0.34 * thin, long * 1.6, 2 * thin)
	end)
end

function Pack.storm(held: Shards.Held, at: Vector3, caught: { Model })
	local char, root = held.char, rootOf(held.char)
	if not root then
		return
	end
	local size = 1
	for _, body in caught do
		size = math.max(size, sizeOf(body))
	end
	size = math.min(size, 2.2)
	local flat = (at - root.Position) * Vector3.new(1, 0, 1)
	local away = if flat.Magnitude > 1 then flat.Unit else root.CFrame.LookVector
	-- seen from the player: X to the right, Y up, the cut stands across the way
	local ground = CFrame.lookAt(at, at + away)
	local heart = at + Vector3.new(0, 3 * size, 0)
	local floor = Kit.floor(at + Vector3.new(0, 2, 0))

	-- the cut stays open, slanted as it was struck, and is torn a little wider at each beat
	local cut = CFrame.new(heart) * ground.Rotation * CFrame.Angles(0, 0, math.rad(38)) * CFrame.new(0, -4.6 * size, 0)
	local wide = Vector3.new(6.4, 6.4, 1.6) * size
	Panes.play("Dawn", Panes.ALL, DAWNS, function(i: number, t: number)
		local torn = 0
		for _, beat in BEATS do
			local since = t - beat
			if since > 0 then
				torn += 0.09 + 0.2 * math.exp(-since * 14)
			end
		end
		local gather = math.clamp((t - (DAWNS - 0.16)) / 0.16, 0, 1) ^ 2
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
			Panes.play("Slash", Panes.ALL, DAWNS - 0.1, function(i: number, t: number)
				local k = t / (DAWNS - 0.1)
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
	for _, beat in BEATS do
		task.delay(beat, function()
			Sounds.play("dawn_crack", heart, 0.8)
			Panes.splinters(CFrame.new(heart), "Dawn", 6, 20, math.pi, 1.6 * size)
		end)
	end
	Sounds.play("dawn_rise", heart, 0.9)

	task.delay(DAWNS, function()
		Shards.burst(char, 1)
		star(heart, DAWN, 2.6 * size)
		Kit.flash(heart, DAWN, 26)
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
		local behind = root.CFrame * CFrame.new(0, -2.6, 1.8)
		sunrise(behind, 5.4, 0.8)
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
Pack.eyes = true
Pack.voice = Sounds.voice

return Pack
