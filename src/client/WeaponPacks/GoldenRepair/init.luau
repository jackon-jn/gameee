--!strict
-- The Golden Repair on screen: a hit breaks the porcelain head, its shards fly through the foe, and gold light pulls them
-- back through it into the axe. The full axe closes a great vase round its foes (docs/anims/goldenrepair.md).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Client = script.Parent.Parent
local Body = require(script.Body)
local Feel = require(Client.Feel)
local Kit = require(Client.FireballFx.Kit)
local Shards = require(script.Shards)
local Shapes = require(script.Shapes)
local Souls = require(Client.WeaponFx.Souls)
local Vase = require(script.Vase)
local ViewAngle = require(Client.ViewAngle)
local WeaponAnims = require(ReplicatedStorage.Shared.WeaponAnims)
local WeaponModels = require(Client.WeaponModels)
local Wave = require(script.Wave)
require(script.Sounds)

type Held = { char: Model, root: BasePart, left: BasePart?, scale: number }

local HEAD = Vector3.new(1.35, 3.6, 0) -- the middle of the edge, in the space of the haft
local GOLD, LIGHT, DOTS, smooth = Shards.GOLD, Body.LIGHT, Body.GOLD, Body.smooth
local FLAT = Vector3.new(1, 0, 1)
-- For each blow: how many shards leave the head, and how long they are away.
local BREAKS: { { amount: number, life: number } } = {
	{ amount = 3, life = 0.4 },
	{ amount = 5, life = 0.52 },
	{ amount = 11, life = 0.66 },
	{ amount = 11, life = 0.6 },
	{ amount = 11, life = 0.7 },
}
local GROUND = 4 -- the blow that breaks the head on the ground

local STAR: Kit.Spec = {
	texture = Kit.T.impactStar,
	size = { 1.6, 3, 1.2 },
	life = { 0.09, 0.12 },
	speed = { 0, 0 },
	rot = { 0, 360 },
	emission = 0.85,
	brightness = 1.5,
	shades = { 0.45, 0 },
	alpha = { 0, 0.1, 1 },
	zOffset = 1.2,
}
local SPARK: Kit.Spec = { -- short strokes of gold
	texture = Kit.T.dot,
	size = { 0.24, 0.3, 0.08 },
	life = { 0.16, 0.32 },
	speed = { 24, 52 },
	spread = 26,
	accel = Vector3.new(0, -40, 0),
	drag = 3,
	orient = Enum.ParticleOrientation.VelocityParallel,
	stretch = 1.6,
	emission = 0.7,
	brightness = 1.8,
	shades = { 0.35, 0, -0.3 },
	alpha = { 0, 0, 0.5 },
}
local PUFF: Kit.Spec = { -- white dust of the broken glaze
	texture = Kit.T.smokeToon,
	size = { 0.8, 2.6, 3.4 },
	life = { 0.35, 0.6 },
	speed = { 5, 12 },
	spread = 70,
	drag = 4,
	rot = { 0, 360 },
	emission = 0,
	brightness = 1,
	tint = Shards.WHITE,
	alpha = { 0.45, 0.65, 1 },
}

local function between(a: number, b: number): number
	return a + (b - a) * math.random()
end

-- Whether this is the player's own weapon, seen through their own eyes.
local function mine(held: Held): boolean
	return held.char == Players.LocalPlayer.Character and ViewAngle.first()
end

local function count(n: number, scale: number): number
	return math.max(1, math.round(n * scale))
end

-- `sounds` of a role, so that its loudest moment falls `at` seconds from now.
local function sound(role: string, on: Vector3 | BasePart, at: number, peak: number, pitch: number?, volume: number?)
	task.delay(math.max(at - peak, 0), function()
		Kit.play(role, on, { pitch = pitch, volume = volume })
	end)
end

local function flat(way: Vector3, other: Vector3): Vector3
	way *= FLAT
	return if way.Magnitude > 0.1 then way.Unit else other
end

-- The head breaks on the ground: its shards plough ahead, stand still, and are torn back with the axe.
local function plough(held: Held, state: Body.State, life: number)
	local ahead = flat(held.char:GetPivot().LookVector, Vector3.zAxis)
	local floor = Kit.floor(held.root.CFrame * HEAD + Vector3.yAxis * 2)
	if not floor then
		return
	end
	local ground = floor.position
	local right = ahead:Cross(Vector3.yAxis)
	local close = mine(held)
	for i, shard in state.shards do
		local side = ((i * 5) % 11 - 5) / 5
		local far = between(5, 8.5) * (1 - 0.35 * math.abs(side))
		local stop = ground + ahead * far + right * (side * 4.2)
		local lie = CFrame.new(stop + Vector3.yAxis * 0.35)
			* CFrame.Angles(0, i * 1.7, 0)
			* CFrame.Angles(0.35 + 0.2 * math.sin(i), 0, 0)
		local start = shard.part.CFrame
		Body.send(state, shard, 0, life, 0.58, function(k, _, seat)
			local out = 1 - (1 - math.min(k / 0.34, 1)) ^ 3
			local at = start:Lerp(lie, out) + Vector3.yAxis * (0.9 * math.sin(out * math.pi))
			local back = math.clamp((k - 0.58) / 0.42, 0, 1) ^ 1.6
			return at:Lerp(seat, back) + Vector3.yAxis * (1.8 * math.sin(back * math.pi)), 1
		end)
		if i % 2 == 1 then
			Shards.throw({
				at = ground + ahead * (far * 0.4) + right * (side * 1.6) + Vector3.yAxis * 0.3,
				way = ahead * 13 + right * (side * 7) + Vector3.yAxis * 11,
				loose = 5,
				amount = count(2, held.scale),
				size = if close then 0.4 else 0.55,
				life = 1,
				floor = ground.Y,
			})
		end
	end
	Kit.burst(
		PUFF,
		Kit.facing(ground + ahead + Vector3.yAxis * 0.4, (ahead + Vector3.yAxis * 0.4).Unit),
		Shards.WHITE,
		if close then 0.6 else 1,
		count(8, held.scale)
	)
	Kit.shoot(SPARK, Kit.facing(ground + Vector3.yAxis * 0.4, (ahead + Vector3.yAxis * 0.6).Unit), GOLD, 12, 26, 60)
	Kit.flash(ground + Vector3.yAxis * 1.5, LIGHT, 11)
	Feel.shake(0.35, ground, 40)
end

local function swing(held: Held, step: number, clip: WeaponAnims.Clip, speed: number, full: boolean)
	local state, window = Body.of(held.root), clip.trail
	if not state or not window then
		return
	end
	state.busy = os.clock() + ((clip.gap or WeaponAnims.length(clip)) + 0.12) / speed
	state.speed = speed
	state.token += 1
	local token = state.token
	local close = mine(held)
	local size = (if step >= GROUND then 1.25 elseif step == 3 then 1.05 else 1.1) + 0.15 * state.power
	Wave.cut({
		root = held.root,
		head = HEAD,
		from = window[1] / speed,
		to = window[2] / speed,
		size = size * (if close then 0.72 else 1),
		glow = 0.7 + 0.5 * state.power,
		crumbs = count(if close then 4 else 9, held.scale),
		close = close,
		alive = function()
			return state.token == token
		end,
		moved = function(_, move)
			state.way = move.Unit
		end,
	})
	if step == GROUND and not full then
		task.delay((clip.hit or 0.4) / speed, function()
			if held.root.Parent and state.token == token then
				plough(held, state, BREAKS[GROUND].life / speed)
			end
		end)
	end
end

local function hit(held: Held, target: Model, at: Vector3, step: number, _stab: boolean, heavy: boolean)
	local state = Body.of(held.root)
	local away = flat(at - held.char:GetPivot().Position, Vector3.zAxis)
	local close = mine(held)
	local right = away:Cross(Vector3.yAxis)
	local way = if state then state.way else right
	local lean = way:Dot(right)
	lean = if lean < 0 then math.min(lean, -0.7) else math.max(lean, 0.7) -- past the wielder, so that it is seen
	local size = Souls.bodyOf(target):GetExtentsSize()
	local deep = math.min(math.max(size.X, size.Z) / 2, 7) -- from the middle of the foe to its far side
	local tall = math.clamp(size.Y / 5.5, 1, 3)
	local blow = BREAKS[math.clamp(step, 1, #BREAKS)]
	local speed = if state then math.max(state.speed, 0.5) else 1

	if state and step ~= GROUND then
		local life = blow.life / speed
		local sent = 0
		local first = (state.token * 3) % #state.shards
		for n = 1, #state.shards do
			if sent >= blow.amount then
				break
			end
			-- in the order of a comb, so that the gaps are spread over the head
			local shard = state.shards[(first + n * 4) % #state.shards + 1]
			local fan = (sent - (blow.amount - 1) / 2) / math.max(blow.amount - 1, 1) -- -0.5 to 0.5
			local start = shard.part.CFrame
			local out = away * (deep + between(2.4, 4))
				+ right * ((lean * 1.6 + fan * (if blow.amount > 5 then 9 else 5)) * math.sqrt(tall))
				+ Vector3.yAxis * (way.Y * 2 + between(-0.4, 1.4) - fan * lean * 1.5)
			local spin = Shards.turned()
			if
				Body.send(state, shard, 0, life, 0.52, function(k, _, seat)
					-- in with the blow, still for a moment behind the foe, then back through it on a thread of gold
					local gone = 1 - (1 - math.min(k / 0.36, 1)) ^ 3
					local there = at + out + Vector3.yAxis * (0.3 * k)
					local pos = start.Position:Lerp(at, gone):Lerp(at:Lerp(there, gone), gone)
					local turn = start.Rotation:Lerp(spin, math.min(gone + 0.2 * k, 1))
					local back = math.clamp((k - 0.52) / 0.48, 0, 1) ^ 1.8
					pos = pos:Lerp(at, back):Lerp(at:Lerp(seat.Position, back), back)
					return turn:Lerp(seat.Rotation, back) + pos, 1 + 0.25 * math.sin(k * math.pi)
				end)
			then
				sent += 1
			end
		end
		if sent > 0 then -- the shards come back: a second, golden cut from behind
			task.delay(life * 0.8, function()
				local toward = Kit.facing(at, (Vector3.yAxis * 0.35 - away + right * between(-0.4, 0.4)).Unit)
				if not close then
					Kit.shoot(SPARK, toward, GOLD, count(5 + sent, held.scale), 20, 48)
				end
				Kit.burst(DOTS, toward, GOLD, 1.3 * math.sqrt(tall), count(4 + sent, held.scale))
				Kit.play("goldenrepair_pull", at, { volume = if sent > 5 then 1 else 0.7, pitch = 1.06 - 0.01 * sent })
			end)
		end
	end

	local out = (right * lean + away * (if close then 0.7 else 0.1) + Vector3.yAxis * 0.45).Unit
	Shards.throw({
		at = at + out * 0.5,
		way = out * (if heavy then 24 else 19),
		loose = if close then 5 else 9,
		amount = count(if heavy then 13 else 9, held.scale * (if close then 0.6 else 1)),
		size = (if heavy then 0.62 else 0.5) * (if close then 0.5 else math.sqrt(tall)),
		life = 0.8,
	})
	Kit.burst(STAR, CFrame.new(at), GOLD, (if heavy then 1.15 else 0.85) * (if close then 0.33 else math.sqrt(tall)), 1)
	if heavy then
		Kit.flash(at, LIGHT, 11)
	end
	if not close then
		Kit.burst(PUFF, Kit.facing(at, out), Shards.WHITE, (if heavy then 0.6 else 0.42) * math.sqrt(tall), 3)
	end
end

local function storm(held: Held, at: Vector3, caught: { Model })
	local power = (require(ReplicatedStorage.Shared.WeaponPacks.GoldenRepair) :: any).powers.burst.storm
	local blast, state = power.delay, Body.of(held.root)
	local close = mine(held)
	local function head(): Vector3
		return if held.root.Parent then held.root.CFrame * HEAD else at
	end
	-- the nearest foe stands in the great vase, the next two in smaller ones
	local foes: { { at: Vector3, tall: number, wide: number } } = {}
	for _, one in caught do
		local size = Souls.bodyOf(one):GetExtentsSize()
		local floor = Kit.floor(one:GetPivot().Position + Vector3.yAxis)
		if floor then
			table.insert(foes, { at = floor.position, tall = size.Y, wide = math.max(math.min(size.X, size.Z), 2) })
		end
	end
	table.sort(foes, function(a, b)
		return (a.at - at).Magnitude < (b.at - at).Magnitude
	end)
	if #foes == 0 then
		local floor = Kit.floor(at + Vector3.yAxis * 2)
		if not floor then
			return
		end
		foes[1] = { at = floor.position, tall = 5.5, wide = 2 }
	end
	if state then
		local to = os.clock() + blast + Vase.HOME
		state.vase = { at = at, to = to }
		for i, shard in state.shards do
			if shard.to < os.clock() then
				shard.from = os.clock()
			end
			shard.to = to - 0.1 + 0.014 * i
		end
		task.delay(blast + Vase.HOME, function()
			if state.vase and state.vase.to <= os.clock() + 0.02 then
				state.vase = nil
				state.flush = 1.5
				Kit.flash(head(), LIGHT, 10)
				Kit.burst(DOTS, CFrame.new(head()), GOLD, if close then 1 else 1.6, count(18, held.scale))
			end
		end)
	end
	local middle = foes[1].at
	for i, foe in foes do
		if i > 3 or i > 1 and held.scale < 0.5 then
			break
		end
		local size =
			math.clamp(math.max((foe.tall + 1.6) / Vase.TALL, foe.wide / 2.6), if i == 1 then 1.35 else 1.1, 4.5)
		local look = flat(held.char:GetPivot().Position - foe.at, Vector3.zAxis)
		Vase.build({
			frame = CFrame.lookAlong(foe.at, look),
			size = size,
			burst = blast,
			beats = power.beats,
			from = head,
			full = i == 1,
		})
		task.delay(blast, function()
			local heart = foe.at + Vector3.yAxis * (0.45 * Vase.TALL * size)
			Shards.throw({
				at = heart,
				way = Vector3.new(0, 12, 0),
				loose = if close then 16 else 30,
				amount = count(if i == 1 then 26 else 9, held.scale),
				size = if close then 0.5 else 0.8,
				life = 1.5,
				floor = foe.at.Y,
			})
			Kit.burst(PUFF, CFrame.new(heart), Shards.WHITE, 1.2 * size, count(9, held.scale))
			if i == 1 then
				Kit.burst(STAR, CFrame.new(heart), GOLD, if close then 1 else 1.7 * size, 1)
				Kit.shoot(SPARK, CFrame.new(heart), GOLD, count(30, held.scale), 40, 100)
				Kit.flash(heart, LIGHT, 20)
			end
		end)
		-- the plates pass through the foe on their way home
		task.delay(blast + 0.42, function()
			local heart = foe.at + Vector3.yAxis * (0.45 * Vase.TALL * size)
			local toward = Kit.facing(heart, (head() - heart + Vector3.yAxis).Unit)
			Kit.burst(DOTS, toward, GOLD, 2, count(16, held.scale))
			if not close then
				Kit.shoot(SPARK, toward, GOLD, count(16, held.scale), 30, 70)
			end
		end)
	end
	Kit.flash(middle + Vector3.yAxis * 2, LIGHT, 14)
	Shards.throw({
		at = middle + Vector3.yAxis * 0.4,
		way = Vector3.new(0, 20, 0),
		loose = 14,
		amount = count(12, held.scale),
		size = if close then 0.4 else 0.6,
		life = 1.2,
		floor = middle.Y,
	})
	Feel.shake(0.5, middle, 60)
	sound("goldenrepair_slam", middle, 0, 0)
	sound("goldenrepair_break_heavy", middle, 0.03, 0)
	sound("goldenrepair_build", middle, 0.05, 0)
	for i, wait in power.beats do
		task.delay(wait, function()
			Feel.shake(0.15 + 0.1 * i, middle, 50)
			Kit.play("goldenrepair_set", middle, { pitch = 0.9 + 0.12 * i, volume = 1.2 })
		end)
	end
	sound("goldenrepair_seam", middle, blast, blast - 0.35)
	sound("goldenrepair_burst", middle, blast, 0.02)
	sound("goldenrepair_boom", middle, blast, 0.02)
	sound("goldenrepair_pull", middle, blast + 0.42, 0.1, 0.8, 1.3)
	sound("goldenrepair_set", held.root, blast + Vase.HOME, 0, 0.8, 1.4)
	task.delay(blast, Feel.shake, 1, middle, 90)
end

-- The block --------------------------------------------------------------------------------------------------------

type Wall = { jobs: { Shards.Job }, shock: number, kind: string?, since: number, loose: number }
local walls: { [Model]: Wall } = {}
local WALL = Vector3.new(1.75, 1.08, 1.5) -- times the vase: wide, not higher than its owner
local OPEN = 0.24 -- share by which the plates stand off from each other
local PARRY, FALL = 0.62, 0.8 -- seconds the plates fly out and back, seconds they lie on the ground

local function around(char: Model, close: boolean): CFrame?
	local root = char:FindFirstChild("HumanoidRootPart") or char.PrimaryPart
	if not root or not root:IsA("BasePart") then
		return nil
	end
	local look =
		flat(if close then workspace.CurrentCamera.CFrame.LookVector else root.CFrame.LookVector, Vector3.zAxis)
	return CFrame.lookAlong(root.Position - Vector3.yAxis * 3 + look * (if close then 2 else 0.6), look)
end

-- The front half of the vase stands before the player while they block, its gold seams open.
local function raise(held: Held)
	local char = held.char
	local old = walls[char]
	if old then
		for _, job in old.jobs do
			job.life = 0
		end
	end
	local wall: Wall = { jobs = {}, shock = 0, kind = nil, since = 0, loose = 0 }
	walls[char] = wall
	local clock, ended = 0, nil :: number?
	local close = mine(held)
	local place = around(char, close)
	local leader = true
	local index = 0
	for _, list in { Vase.plates, Vase.seams } do
		for _, name in list do
			if string.sub(name, -1) ~= "F" then
				continue
			end
			local shape = Shapes[name]
			local plate = list == Vase.plates
			-- a hole to look through
			if close and shape.middle.Y > 3.2 and (not plate or math.abs(shape.middle.X) < 0.9) then
				continue
			end
			index += 1
			local i, leads = index, leader
			leader = false
			local front = if shape.middle.Z > 0 then CFrame.Angles(0, math.pi, 0) else CFrame.identity
			local seat = front * CFrame.new(shape.middle * WALL * (if plate then 1 + OPEN * 0.5 else 1))
			local spin = Shards.turned()
			local fan = ((i * 5) % 9 - 4) / 4
			local wait = 0.03 * i % 0.12
			local job = Shards.show(name, 0, 600, function(part, _, dt)
				if leads then
					clock += dt
					wall.shock = math.max(wall.shock - dt * 3.2, 0)
					if wall.kind then
						wall.since += dt
						if wall.kind == "parry" and wall.since > PARRY then
							wall.kind, wall.since = nil, 0
						end
					end
					if not ended then
						place = around(char, close) or place
						if
							wall.kind == "guardBreak"
							or not char.Parent
							or clock > 0.5 and not char:GetAttribute("Blocking") and not wall.kind
						then
							ended = clock
						end
					elseif clock - ended > (if wall.kind == "guardBreak" then FALL else 0.2) then
						for _, one in wall.jobs do
							one.life = 0
						end
						if walls[char] == wall then
							walls[char] = nil
						end
					end
				end
				if not place then
					return
				end
				local up = Shards.spring((clock - wait) / 0.14)
				local at = place * seat
				local size, lit = math.max(up, 0.01), 0.6 + 2 * wall.shock
				at -= Vector3.yAxis * (3 * (1 - up))
				if wall.kind == "parry" and plate then
					-- all plates fly at the attacker and are called back
					local out = math.sin(math.clamp(wall.since / PARRY, 0, 1) ^ 0.7 * math.pi)
					local far = place:VectorToWorldSpace(Vector3.new(fan * 3.4, 0.4 + 0.5 * math.sin(i), -9))
					at = at:Lerp(at * spin, out * 0.5).Rotation + at.Position + far * out
					lit = 1.6
				elseif wall.kind == "guardBreak" then
					local t = wall.since
					local drop = place * Vector3.new(seat.X * 1.6, 0.2, seat.Z - 1.5 - (i % 3))
					local down = math.clamp(t / 0.28, 0, 1) ^ 1.6
					at = at.Rotation:Lerp(CFrame.Angles(1.5, i, 0), down) + at.Position:Lerp(drop, down)
					size *= 1 - smooth((t - 0.5) / 0.28)
					lit = 0.5 * (1 - down)
				elseif plate and wall.loose == i then
					-- the blow knocks one plate loose, and the gold draws it back
					at = (at * CFrame.Angles(0.7 * wall.shock, 0.5 * wall.shock, 0))
						+ place.LookVector * (-0.9 * math.sin(wall.shock * math.pi))
				end
				if ended and wall.kind ~= "guardBreak" then
					local k = math.clamp((clock - ended) / 0.18, 0, 1)
					at = at.Rotation + at.Position:Lerp(held.root.CFrame * HEAD, k * k)
					size *= 1 - 0.9 * k
				end
				part.Size = shape.size * WALL * math.max(size, 0.01)
				part.CFrame = at
				Shards.glow(part, lit)
				part.Transparency = if clock < wait or size < 0.03 then 1 else 0
			end)
			if job then
				table.insert(wall.jobs, job)
			end
		end
	end
end

local function block(held: Held, kind: string, _mine: boolean)
	local wall, place = walls[held.char], around(held.char, mine(held))
	if not place then
		return
	end
	local at = place * Vector3.new(0, 3, -3)
	local parry = kind == "parry"
	local out = Kit.facing(at, (place.LookVector + Vector3.yAxis * 0.4).Unit)
	if wall then
		wall.shock = 1
		wall.loose = math.random(1, 8)
		if kind ~= "blockHit" then
			wall.kind, wall.since = kind, 0
		end
	end
	Shards.throw({
		at = at,
		way = out.UpVector * (if parry then 22 else 10),
		loose = 9,
		amount = count(if parry then 12 else 6, held.scale),
		size = if mine(held) then 0.3 else 0.5,
		life = 0.8,
	})
	if kind == "guardBreak" then
		Kit.play("goldenrepair_break_heavy", at)
		return
	end
	Kit.shoot(SPARK, out, GOLD, count(if parry then 18 else 8, held.scale), 25, 60)
	Kit.flash(at, LIGHT, if parry then 13 else 8)
	Kit.play("goldenrepair_block", at, { pitch = if parry then 1.12 else 1 })
	if parry then
		Kit.burst(STAR, CFrame.new(at), GOLD, if mine(held) then 0.5 else 1.2, 1)
		Kit.play("goldenrepair_break", at)
		sound("goldenrepair_pull", at, 0.45, 0.1)
	end
end

task.spawn(function()
	Shards.load()
	local parts: { BasePart } = {}
	WeaponModels.load("GoldenRepair")
	local model = WeaponModels.attach("GoldenRepair", Instance.new("Part"), CFrame.new(), Instance.new("Folder"))
	if model then
		for _, part in model:GetDescendants() do
			if part:IsA("BasePart") then
				table.insert(parts, part)
			elseif part:IsA("Weld") then
				part:Destroy()
			end
		end
	end
	Shards.warm(parts)
end)

return {
	eyes = true,
	wear = function(held: Held, model: Model)
		return Body.wear(held.char, held.root, held.scale, model)
	end,
	reveal = function(held: Held)
		Body.forge(held.char, held.root, mine(held))
		if held.char == Players.LocalPlayer.Character then
			task.delay(Body.THROWN, Feel.shake, 0.4)
			task.delay(Body.FINALE, Feel.shake, 0.35)
		end
	end,
	back = function(model: Model)
		return Body.rest(model)
	end,
	draw = function(held: Held)
		-- the head comes over the shoulder open and shuts
		local state = Body.of(held.root)
		if not state then
			return
		end
		for i, shard in state.shards do
			local out = shard.rest.Position - Body.RING
			Body.send(state, shard, 0, 0.3 + 0.012 * i, 0.3, function(k, _, seat)
				local open = 1 - smooth(k)
				local turn = CFrame.Angles(0.5 * open * math.sin(i), 0.5 * open, 0)
				return (seat * turn) + seat:VectorToWorldSpace(shard.rest:VectorToObjectSpace(out)) * (0.55 * open), 1
			end)
		end
		task.delay(0.36, function()
			state.flush = 1.2
		end)
	end,
	swing = swing,
	hit = hit,
	storm = storm,
	raise = raise,
	block = block,
	voice = {
		swing = function(held: Held, step: number, clip: WeaponAnims.Clip, heavy: boolean, speed: number)
			local at = (clip.hit or 0.3) / speed
			local slow = math.clamp(0.9 + 0.1 * speed, 0.85, 1.12) -- a slow axe sounds bigger
			if heavy or step == 3 then
				sound("goldenrepair_swing_heavy", held.root, at, 0.3, slow)
			else
				sound("goldenrepair_swing", held.root, at, 0.16, slow * (1.02 - 0.03 * (step % 3)))
			end
			sound("goldenrepair_gleam", held.root, at + 0.04, 0.12, slow, if heavy then 1 else 0.7)
			if step == GROUND then
				sound("goldenrepair_slam", held.root, at, 0, slow, 0.7)
				sound("goldenrepair_break_heavy", held.root, at + 0.02, 0, slow, 0.7)
				sound("goldenrepair_pull", held.root, at + 0.42 / speed, 0.1, 0.95, 0.9)
			end
		end,
		hit = function(at: Vector3, step: number, heavy: boolean, _last: boolean)
			Kit.play("goldenrepair_hit", at, { volume = if heavy then 1.2 else 1, pitch = if heavy then 0.86 else 1 })
			local role = if heavy or step == 3 then "goldenrepair_break_heavy" else "goldenrepair_break"
			Kit.play(role, at, { pitch = 1.04 - 0.03 * (step % 3) })
		end,
		reveal = function(held: Held)
			sound("goldenrepair_swing", held.root, Body.THROWN, 0.2)
			sound("goldenrepair_break_heavy", held.root, Body.THROWN, 0)
			sound("goldenrepair_hit", held.root, Body.THROWN, 0, 0.85)
			sound("goldenrepair_seam", held.root, 0.42, 0, 1, 0.8)
			sound("goldenrepair_build", held.root, 0.86, 0)
			sound("goldenrepair_set", held.root, Body.FINALE, 0, 0.8, 1.4)
			sound("goldenrepair_pull", held.root, Body.FINALE, 0.1, 0.85)
		end,
		stow = function(root: BasePart, away: boolean)
			Kit.play("goldenrepair_set", root, { volume = 0.8, pitch = if away then 1.1 else 0.95 })
			if not away then
				Kit.play("goldenrepair_gleam", root, { volume = 0.7 })
			end
		end,
		raise = function(held: Held)
			Kit.play("goldenrepair_build", held.root, { volume = 0.7, pitch = 1.15 })
		end,
	},
}
