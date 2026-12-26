--!strict
-- The Magma Heart on screen: every swing throws a wave of lava that cools to stone in the air, every hit splashes, and
-- the full axe splits the ground and lets the lava shoot up (docs/anims/magmaheart.md).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Client = script.Parent.Parent
local Body = require(script.Body)
local Feel = require(Client.Feel)
local Kit = require(Client.FireballFx.Kit)
local Lava = require(script.Lava)
local Souls = require(Client.WeaponFx.Souls)
local ViewAngle = require(Client.ViewAngle)
local WeaponAnims = require(ReplicatedStorage.Shared.WeaponAnims)
local WeaponModels = require(Client.WeaponModels)
local Wave = require(script.Wave)
require(script.Sounds)

type Held = { char: Model, root: BasePart, left: BasePart?, scale: number }

local HEAD = Vector3.new(1.25, 3.9, 0) -- the middle of the edge, in the space of the haft
local GLOW, LIGHT, EMBER = Body.GLOW, Body.LIGHT, Body.EMBER
local FLAKE_EVERY = 3 -- studs of the way of the head
local FLAT = Vector3.new(1, 0, 1)
-- The bow of lava that leads into three of the blows, in the space of the body: seconds, start, bend.
local LEADS: { [number]: { from: number, bow: { Vector3 } } } = {
	[1] = { from = 0.3, bow = { Vector3.new(5.2, 1.2, 1.2), Vector3.new(4.8, 5.4, 2) } },
	[3] = { from = 0.27, bow = { Vector3.new(2.6, -1.4, 3.6), Vector3.new(7, -2.2, 0.4) } },
	[4] = { from = 0.5, bow = { Vector3.new(4.8, -0.6, 2.6), Vector3.new(2.2, 11.5, 2.6) } },
}
local WOUND, MOST_WOUND = 2.4, 6 -- seconds the cracks on a target glow, hits until they are at their widest

local DROP: Kit.Spec = { -- short drops of lava
	texture = Kit.T.dot,
	size = { 0.34, 0.42, 0.12 },
	life = { 0.22, 0.42 },
	speed = { 30, 60 },
	spread = 24,
	accel = Vector3.new(0, -60, 0),
	drag = 2.5,
	orient = Enum.ParticleOrientation.VelocityParallel,
	stretch = 1.3,
	emission = 0.7,
	brightness = 2,
	shades = { 0.15, -0.1, -0.5 },
	alpha = { 0, 0, 0.4 },
}
local STAR: Kit.Spec = {
	texture = Kit.T.impactStar,
	size = { 2, 3.4, 1.6 },
	life = { 0.09, 0.11 },
	speed = { 0, 0 },
	rot = { 0, 360 },
	emission = 0.9,
	brightness = 1.7,
	shades = { 0.05, -0.2 },
	alpha = { 0, 0.1, 1 },
	zOffset = 1.2,
}
local ASH: Kit.Spec = { -- dark flecks that drift down after the eruption
	texture = Kit.T.dot,
	size = { 0.1, 0.2, 0.14 },
	life = { 1.4, 2.6 },
	speed = { 6, 20 },
	spread = 60,
	accel = Vector3.new(0, -3, 0),
	drag = 2.2,
	emission = 0,
	brightness = 1,
	tint = Color3.new(0.16, 0.12, 0.13),
	alpha = { 0, 0.1, 1 },
}

local walls: { [Model]: { up: number, jobs: { Lava.Job }, shock: number, burst: string? } } = {}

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

-- The head bites into the ground: a gash that glows and closes, and stones.
local function gash(at: Vector3, size: number, scale: number)
	local floor = Kit.floor(at)
	if not floor then
		return
	end
	Lava.crack(Lava.frame(floor, between(0, 6.28)), size, 0.12, 2.4, 1)
	Lava.splash(Lava.frame(floor, between(0, 6.28)), size * 1.7, 1)
	Lava.throw({
		at = floor.position + Vector3.yAxis * 0.4,
		way = Vector3.new(0, 24, 0),
		loose = 14,
		amount = count(10, scale),
		size = 0.75,
		heat = 0.85,
		life = 1.4,
		floor = floor.position.Y,
	})
end

local function swing(held: Held, step: number, clip: WeaponAnims.Clip, speed: number, full: boolean)
	local state, window = Body.of(held.root), clip.trail
	if state then
		state.busy = os.clock() + ((clip.gap or WeaponAnims.length(clip)) + 0.12) / speed
	end
	if not state or not window then
		return
	end
	local from, to = window[1] / speed, window[2] / speed
	local power = state.power
	local heavy = clip.slam == true
	local close = mine(held)
	-- the spin passes before the camera
	local size = ((if heavy then 1.15 else 1) + 0.2 * power) * (if close then 0.75 elseif step == 5 then 0.85 else 1)
	local hot = 0.72 + 0.28 * power
	local root = held.root
	state.token += 1
	local token = state.token
	local way = 0
	local lead = if close then nil else LEADS[step] -- before the own eyes the bow would pass through the head
	local body = held.char:FindFirstChild("HumanoidRootPart")
	Wave.cut({
		root = root,
		head = HEAD,
		body = if body and body:IsA("BasePart") then body else nil,
		lead = if lead then lead.bow else nil,
		from = if lead then lead.from / speed else from,
		to = to,
		size = size,
		hot = hot,
		close = close,
		alive = function()
			return state.token == token
		end,
		moved = function(at, move, out)
			state.way = move.Unit
			way += move.Magnitude
			if way > FLAKE_EVERY and not close then
				way = 0
				Lava.throw({
					at = at + out * size,
					way = move.Unit * 12 + out * 9,
					loose = 6,
					amount = count(2, held.scale),
					size = 0.75,
					heat = hot * 0.8,
					life = 0.75,
					names = Lava.FLAKES,
				})
			end
		end,
	})
	if clip.slam and not full then
		task.delay((clip.hit or to) / speed, function()
			if root.Parent and state.token == token then
				gash(root.CFrame * HEAD + Vector3.yAxis, if step == 6 then 0.55 else 0.42, held.scale)
			end
		end)
	end
end

type Wound = { part: BasePart, frame: CFrame, count: number, last: number }
local wounds: { [Model]: Wound } = setmetatable({}, { __mode = "k" }) :: any

-- The skin of the target cracks where it was hit, and lava glows in it: wider and hotter with every blow.
local function crack(target: Model, at: Vector3, away: Vector3)
	local now, body = os.clock(), Souls.bodyOf(target)
	local wound = wounds[target]
	if wound and wound.part.Parent and now - wound.last < WOUND then
		wound.count = math.min(wound.count + 1, MOST_WOUND)
		wound.last = now
		return
	end
	local near, spot, best = nil :: BasePart?, at, math.huge
	for _, part in body:GetDescendants() do
		if part:IsA("BasePart") and part.Transparency < 0.9 then
			local point = part:GetClosestPointOnSurface(at)
			if (point - at).Magnitude < best then
				near, spot, best = part, point, (point - at).Magnitude
			end
		end
	end
	if not near then
		return
	end
	local part = near :: BasePart
	-- flat on the side of the body that faces the blow, a little above the skin
	local frame = Kit.facing(spot - away * 0.06, -away) * CFrame.Angles(0, between(0, 6.28), 0)
	local mark: Wound = { part = part, frame = part.CFrame:ToObjectSpace(frame), count = 1, last = now }
	wounds[target] = mark
	local tall = math.clamp(body:GetExtentsSize().Y / 5.5, 0.7, 3)
	local size = 0
	for _, name in { "CrackWide", "CrackHot" } do
		local core = name == "CrackHot"
		local job: Lava.Job?
		job = Lava.show(name, 0, 60, function(piece, _, dt)
			local old = os.clock() - mark.last
			if old > WOUND or not part.Parent or wounds[target] ~= mark then
				(job :: Lava.Job).life = 0
				piece.Transparency = 1
				return
			end
			if core then
				size += ((0.1 + 0.02 * mark.count) * tall - size) * math.min(dt * 22, 1)
			end
			local left = math.clamp((WOUND - old) / 0.5, 0, 1)
			local heat = (0.5 + 0.08 * mark.count) * (1 - 0.6 * old / WOUND) + 0.5 * math.max(1 - old / 0.25, 0)
			Lava.put(piece, part.CFrame * mark.frame, size, 0.6 * tall * left, size)
			Lava.heat(piece, if core then heat else heat * 0.5)
			piece.Transparency = 1 - left
		end)
	end
end

local function hit(held: Held, target: Model, at: Vector3, _step: number, stab: boolean, heavy: boolean)
	local state = Body.of(held.root)
	local away = (at - held.char:GetPivot().Position) * FLAT
	away = if away.Magnitude > 0.1 then away.Unit else Vector3.zAxis
	local close = mine(held) -- then nothing may fly into the eyes
	local way = if state then state.way else away -- the lava flies on where the blow went
	way = (way + away * (if close then 1.2 else 0.4) + Vector3.yAxis * 0.25)
	way = if way.Magnitude > 0.1 then way.Unit else away
	-- the splash leaves the body along the blow, always far enough to the side to be seen past the wielder
	local right = away:Cross(Vector3.yAxis)
	local lean = way:Dot(right)
	lean = if lean < 0 then math.min(lean, -0.8) else math.max(lean, 0.8)
	local out = right * lean + away * (if close then 0.4 else -0.2) + Vector3.yAxis * (math.max(way.Y, 0) + 0.3)
	out = out.Unit
	local size = (if stab then 0.3 elseif heavy then 1.5 else 1.4) * (if close then 0.45 else 1)
	crack(target, at, away)
	Lava.splash(Kit.facing(at + out * size, out) * CFrame.Angles(0, between(0, 6.28), 0), size, 1)
	if heavy or not close then -- flat flakes before the own eyes are only red ovals
		Lava.throw({
			at = at,
			way = out * (if heavy then 30 else 26) + Vector3.yAxis * 6,
			loose = if close then 4 else 8,
			amount = count(if heavy then 11 else 8, held.scale * (if close then 0.5 else 1)),
			size = (if heavy then 0.62 else 0.45) * (if close then 0.5 else 1),
			heat = 0.95,
			life = 0.8,
			names = if heavy then nil else Lava.FLAKES,
		})
	end
	if not stab then
		Kit.burst(STAR, CFrame.new(at), GLOW, (if heavy then 1 else 0.65) * (if close then 0.33 else 1), 1)
	end
	if not close then
		Kit.shoot(
			DROP,
			Kit.facing(at, out),
			GLOW,
			count(if heavy then 18 else 14, held.scale),
			26,
			if heavy then 72 else 50
		)
	end
	Kit.burst(EMBER, Kit.facing(at, way), GLOW, 1.3, count(if heavy then 12 else 6, held.scale))
	if heavy then
		Kit.flash(at, LIGHT, 11)
	end
end

local function storm(held: Held, at: Vector3, caught: { Model })
	local floor = Kit.floor(at + Vector3.yAxis * 2)
	if not floor then
		return
	end
	local scale, blast = held.scale, 1.25
	-- a giant asks for more: twice as high at 22 studs, but less wide, so that the wielder stays in sight
	local tall, half = 5.5, 0
	for _, one in caught do
		local size = Souls.bodyOf(one):GetExtentsSize()
		tall, half = math.max(tall, size.Y), math.max(half, size.X / 2, size.Z / 2)
	end
	half = math.min(half, 12)
	local big = math.sqrt(math.min(tall / 5.5, 4))
	local wide = math.sqrt(big)
	local frame = Lava.frame(floor, between(0, 6.28))
	local middle = floor.position
	local open = (held.char:GetPivot().Position - middle) * FLAT -- the side of the wielder and their camera stays free
	open = if open.Magnitude > 0.5 then open.Unit else Vector3.zero
	-- the ground splits, and columns stand round what will burst
	Kit.flash(middle + Vector3.yAxis * 2, LIGHT, 15)
	Lava.crack(frame, 1.41, 0.32, 4, 1, blast)
	Lava.splash(frame, 1.3, 1)
	Lava.throw({
		at = middle + Vector3.yAxis * 0.5,
		way = Vector3.new(0, 30, 0),
		loose = 20,
		amount = count(12, scale),
		size = 1,
		heat = 0.85,
		life = 1.7,
		floor = middle.Y,
	})
	Lava.rim({
		middle = middle,
		radius = 12.6,
		amount = if scale > 0.5 then 20 else 12,
		open = open,
		big = wide,
		from = 0.78,
		every = 0.022,
		blast = blast,
		sink = 2.7,
	})
	Feel.shake(0.55, middle, 60)
	sound("magmaheart_slam", middle, 0, 0)
	sound("magmaheart_crack", middle, 0.06, 0)
	sound("magmaheart_rubble", middle, 0.2, 0)

	-- the lava knocks from below, twice, under everyone who is held
	for i, wait in { 0.35, 0.8 } do
		task.delay(wait, function()
			Feel.shake(0.2 + 0.1 * i, middle, 50)
			for n = 1, 4 do
				local angle = n * 1.57 + i
				local spot = frame * CFrame.new(math.cos(angle) * 6.5, 0, math.sin(angle) * 6.5)
				Lava.gush(spot, between(0, 0.1), 0.26, 0.2 + 0.14 * i, 0.5)
			end
			for _, one in caught do
				local root = one.PrimaryPart
				local under = if root then Kit.floor(root.Position) else nil
				if under then
					Lava.gush(Lava.frame(under, between(0, 6.28)), 0, 0.42 * wide, (0.3 + 0.1 * i) * big, 0.5)
				end
			end
		end)
	end

	-- the eruption
	sound("magmaheart_roar", middle, blast, 0.2)
	sound("magmaheart_burst", middle, blast, 0.03)
	sound("magmaheart_gush", middle, blast + 0.05, 0)
	task.delay(blast, function()
		Kit.flash(middle + Vector3.yAxis * 5, LIGHT, 20)
		if not mine(held) then
			Kit.burst(STAR, CFrame.new(middle + Vector3.yAxis * 3), GLOW, 3.6, 1)
		end
		Feel.shake(1.1, middle, 90)
		Lava.gush(frame, 0, 1.05 * wide, 2 * big, 1.5)
		-- right before the own eyes its drops would be large flat blots
		Lava.splash(frame, (if mine(held) then 1.15 else 2.6) * wide, 1)
		for i = 1, 6 do
			local angle = i * 1.047 + 0.4
			local far = math.max(between(6, 9.5), half + between(0.5, 2)) -- outside the body, or it hides them
			local side = Vector3.new(math.cos(angle), 0, math.sin(angle))
			if frame:VectorToWorldSpace(side):Dot(open) > 0.45 then
				continue
			end
			local lean = CFrame.Angles(side.Z * 0.22, 0, -side.X * 0.22)
			Lava.gush(
				frame * CFrame.new(side * far) * lean,
				0.03 * i,
				between(0.42, 0.6) * wide,
				between(0.8, 1.25) * big,
				between(0.8, 1.1)
			)
		end
		Lava.throw({
			at = middle + Vector3.yAxis * 3,
			way = Vector3.new(0, 52 * wide, 0),
			loose = 26,
			amount = count(26, scale),
			size = 1.35,
			heat = 1,
			life = 2.3,
			floor = middle.Y,
		})
		local up = CFrame.new(middle + Vector3.yAxis * 2)
		Kit.shoot(DROP, up, GLOW, count(34, scale), 60, 150 * wide)
		Kit.burst(EMBER, up * CFrame.new(0, 8, 0), GLOW, 2.4, count(40, scale))
		Kit.burst(ASH, up * CFrame.new(0, 9, 0), GLOW, 1.6, count(36, scale))
	end)
end

-- The block --------------------------------------------------------------------------------------------------------

local ROWS = { { 8, 0.6 }, { 9, 1.78 }, { 8, 2.96 }, { 7, 4.14 } } -- tiles, height above the ground
local GAP = 4 -- the row with a gap in the middle, to look through
local TILE = 1.6 -- times the piece
local SPACE = math.rad(22)
local WALL = 3.4 -- studs from the body

local function around(char: Model): CFrame?
	local root = char:FindFirstChild("HumanoidRootPart") or char.PrimaryPart
	if not root or not root:IsA("BasePart") then
		return nil
	end
	local look = root.CFrame.LookVector * FLAT
	local pos = root.Position - Vector3.yAxis * 3
	return if look.Magnitude > 0.05 then CFrame.lookAt(pos, pos + look) else nil
end

-- A curved wall of basalt grows out of the ground and stands in front of the player while they block.
local raise: (held: Held) -> ()
function raise(held: Held)
	local char = held.char
	local old = walls[char]
	if old then
		for _, job in old.jobs do
			job.life = 0
		end
	end
	local wall = { up = 0, jobs = {} :: { Lava.Job }, shock = 0, burst = nil :: string? }
	walls[char] = wall
	local clock, ended = 0, nil :: number?
	local place, close = around(char), mine(held)
	local leader = true
	for r, row in ROWS do
		for i = 1, row[1] do
			if r == GAP and math.abs(i - (row[1] + 1) / 2) <= (if close then 1 else 0) then
				continue
			end
			local angle = (i - (row[1] + 1) / 2) * SPACE
			local local_ = CFrame.Angles(0, -angle, 0) * CFrame.new(0, row[2], -WALL)
			-- X of the tile up, Y (its thickness) outward
			local face = local_ * CFrame.fromMatrix(Vector3.zero, Vector3.yAxis, -Vector3.zAxis)
			local wait = 0.02 * math.abs(i - (row[1] + 1) / 2) + 0.03 * (r - 1)
			local fling = Vector3.new(between(-5, 5), between(3, 11), -between(8, 16))
			local wobble = Lava.turned()
			for _, hot in { true, false } do
				local leads = leader
				leader = false
				local job = Lava.show("Tile", 0, 600, function(part, _, dt)
					if leads then
						clock += dt
						wall.shock = math.max(wall.shock - dt * 3.4, 0)
						if not ended then
							place = around(char) or place
							if wall.burst or not char.Parent or clock > 0.5 and not char:GetAttribute("Blocking") then
								ended = clock
							end
						elseif wall.burst == "parry" and clock - ended > 0.4 and char:GetAttribute("Blocking") then
							raise(held) -- still blocking: the next wall grows (this one's stones are gone by now)
						elseif clock - ended > 0.6 then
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
					local up = Lava.spring((clock - wait) / 0.13)
					local since = if ended then clock - ended else 0
					local at = place * face
					local size, heat = TILE, 0.88 + 0.12 * wall.shock
					if wall.burst then -- broken: the tiles fly off
						local force = if wall.burst == "parry" then 1.5 else 0.45
						at = CFrame.new(at.Position)
							* CFrame.new(place:VectorToWorldSpace(fling * force * since))
							* CFrame.new(0, -30 * since * since, 0)
							* at.Rotation:Lerp(at.Rotation * wobble, math.min(since * 1.6, 1))
						size *= 1 - math.clamp((since - 0.22) / 0.2, 0, 1)
						heat = if wall.burst == "parry" then 1 - since else 0.3 - since
					else
						up *= 1 - math.clamp(since / 0.16, 0, 1) ^ 2
						at *= CFrame.new(0, -0.3 * wall.shock * math.sin(clock * 60 + i), 0)
					end
					local down = CFrame.new(0, -4 * (1 - up), 0)
					-- a thin sheet of lava between thick stones: it shows only in the joints, from both sides
					Lava.put(
						part,
						down * at,
						math.max(size * (if hot and not wall.burst then 1.06 else 0.97), 0.01), -- no red rim on a flying stone
						if hot then 0.3 else 0.9
					)
					Lava.heat(part, if hot then heat else 0.3 + 0.7 * wall.shock)
					part.Transparency = if up < 0.05 then 1 else 0
				end, hot)
				if job then
					table.insert(wall.jobs, job)
				end
			end
		end
	end
end

local function block(held: Held, kind: string, _mine: boolean)
	local wall, place = walls[held.char], around(held.char)
	if not place then
		return
	end
	local at = place * CFrame.new(0, 2.6, -WALL - 0.4)
	local out = Kit.facing(at.Position, (place.LookVector + Vector3.yAxis * 0.5).Unit)
	local parry = kind == "parry"
	if wall then
		wall.shock = 1
		if kind ~= "blockHit" then
			wall.burst = kind
		end
	end
	Lava.throw({
		at = at.Position,
		way = out.UpVector * (if parry then 26 else 12),
		loose = 10,
		amount = count(if parry then 14 else 6, held.scale),
		size = if parry then 0.7 else 0.5,
		heat = if kind == "guardBreak" then 0.3 else 0.9,
		life = 0.9,
	})
	if kind == "guardBreak" then
		Kit.play("magmaheart_crack", at.Position)
		return
	end
	Kit.shoot(DROP, out, GLOW, count(if parry then 20 else 8, held.scale), 25, 60)
	Kit.flash(at.Position, LIGHT, if parry then 13 else 8)
	Kit.play(if parry then "magmaheart_parry" else "magmaheart_block", at.Position)
	if parry then
		Lava.splash(out, 0.85, 1)
		Kit.burst(STAR, at, GLOW, 1.1, 1)
		Kit.play("magmaheart_hit_heat", at.Position)
	end
end

task.spawn(function()
	Lava.load()
	local parts: { BasePart } = {}
	WeaponModels.load("MagmaHeart")
	local model = WeaponModels.attach("MagmaHeart", Instance.new("Part"), CFrame.new(), Instance.new("Folder"))
	if model then
		for _, part in model:GetDescendants() do
			if part:IsA("BasePart") then
				table.insert(parts, part)
			elseif part:IsA("Weld") then
				part:Destroy()
			end
		end
	end
	Lava.warm(parts)
end)

return {
	eyes = true,
	wear = function(held: Held, model: Model)
		return Body.wear(held.char, held.root, held.scale, model)
	end,
	reveal = function(held: Held)
		Body.forge(held.char, held.root, mine(held))
		if held.char == Players.LocalPlayer.Character then
			Feel.shake(0.3)
			task.delay(1.16, Feel.shake, 0.55)
		end
	end,
	back = function(model: Model)
		return Body.rest(model)
	end,
	draw = function(held: Held)
		local state = Body.of(held.root)
		if state then
			state.flush, state.kick = 1.3, 0.8
			Kit.burst(EMBER, held.root.CFrame * CFrame.new(Body.HEART), GLOW, 1.2, count(14, held.scale))
		end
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
			if heavy then
				sound("magmaheart_swing_heavy", held.root, at, 0.31, slow)
			else
				sound("magmaheart_swing", held.root, at, 0.16, slow * (1 - 0.02 * (step % 3)))
			end
			sound("magmaheart_flame", held.root, at + 0.03, 0.16, slow, if heavy then 1.1 else 0.8)
			if clip.slam and not (step == 6 and (Body.of(held.root) or { power = 0 }).power > 0.95) then
				sound("magmaheart_slam", held.root, at, 0, slow, 0.7)
			end
		end,
		hit = function(at: Vector3, _step: number, heavy: boolean, _last: boolean)
			Kit.play(
				"magmaheart_hit_stone",
				at,
				{ volume = if heavy then 1.2 else 1, pitch = if heavy then 0.88 else 1 }
			)
			Kit.play("magmaheart_hit_heat", at, { volume = if heavy then 1.1 else 0.8 })
			if heavy then
				Kit.play("magmaheart_crack", at, { volume = 0.7 })
			end
		end,
		reveal = function(held: Held)
			Kit.play("magmaheart_crack", held.root)
			sound("magmaheart_scrape", held.root, 0.1, 0)
			sound("magmaheart_ignite", held.root, 0.42, 0.43)
			sound("magmaheart_rubble", held.root, 0.64, 0)
			sound("magmaheart_gush", held.root, 0.12, 0, 1.15, 0.5)
			sound("magmaheart_forge", held.root, 1.16, 1.1)
			sound("magmaheart_hit_stone", held.root, 1.16, 0, 0.8, 1.2)
		end,
		stow = function(root: BasePart, away: boolean)
			Kit.play("magmaheart_scrape", root, { volume = 0.6, pitch = if away then 1.3 else 1.5 })
			if not away then
				Kit.play("magmaheart_flame", root, { volume = 0.8 })
			end
		end,
		raise = function(held: Held)
			Kit.play("magmaheart_raise", held.root)
		end,
	},
}
