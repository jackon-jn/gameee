--!strict
-- The Leviathan's Anchor: every swing drags a printed wave behind it, the blade is thrown on its chain and hauls the
-- enemies back, and the full weapon calls up the wave with the leviathan in it.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Client = script.Parent.Parent
local Beast = require(script.Beast)
local Crest = require(script.Crest)
local Feel = require(Client.Feel)
local Kit = require(Client.FireballFx.Kit)
local Souls = require(Client.WeaponFx.Souls)
local Swell = require(script.Swell)
local ViewAngle = require(Client.ViewAngle)
local Water = require(script.Water)
local WeaponAnims = require(ReplicatedStorage.Shared.WeaponAnims)
local WeaponModels = require(Client.WeaponModels)
local Worn = require(script.Worn)
require(script.Sounds)

type Held = { char: Model, root: BasePart, left: BasePart?, scale: number }

local ID = "LeviathansAnchor"
local EDGE = Vector3.new(0, 5, 0) -- the middle of the anchor's head, in the space of the hilt
local FLAT = Vector3.new(1, 0, 1)
local GLOW, LIGHT = Worn.FOAM, Color3.fromRGB(92, 104, 116) -- dim and nearly neutral: a teal light turns the grass green
local DROPS_EVERY = 3.4 -- studs of the way of the head
local THROWN = 20 -- studs that the blade flies
local WALL, WALL_SIZE = 3.4, 0.43 -- of the block: studs from the body, times the piece

local DROP: Kit.Spec = {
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
}

local function mine(held: Held): boolean
	return held.char == Players.LocalPlayer.Character and ViewAngle.first()
end

local function count(n: number, scale: number): number
	return math.max(1, math.round(n * scale))
end

-- Plays a sound so that its loudest moment, `peak` seconds after its start, falls on `at`.
local function sound(
	role: string,
	on: Vector3 | BasePart,
	at: number,
	peak: number,
	pitch: number?,
	volume: number?,
	still: (() -> boolean)?
)
	task.delay(math.max(at - peak, 0), function()
		if still and not still() then
			return
		end
		Kit.play("leviathansanchor_" .. role, on, { pitch = pitch, volume = volume })
	end)
end

-- The ground under the owner, looking where they look.
local function around(char: Model): CFrame?
	local root = char:FindFirstChild("HumanoidRootPart") or char.PrimaryPart
	if not root or not root:IsA("BasePart") then
		return nil
	end
	local look = root.CFrame.LookVector * FLAT
	local pos = root.Position - Vector3.yAxis * 3
	return if look.Magnitude > 0.05 then CFrame.lookAt(pos, pos + look) else nil
end

-- The anchor strikes the ground: a crown of water, a column and drops.
local function strike(at: Vector3, size: number, scale: number)
	local floor = Kit.floor(at + Vector3.yAxis * 2)
	if not floor then
		return
	end
	local frame = Water.frame(floor, 0)
	Water.splash(frame, size)
	Water.spout(frame, size * 0.55, 0.03)
	Water.throw({
		at = floor.position + floor.normal * 0.5,
		way = floor.normal * 24,
		loose = 13,
		amount = count(9, scale),
		size = 0.8 * size,
		floor = floor.position.Y - 0.5,
	})
	Kit.shoot(DROP, CFrame.new(floor.position), GLOW, count(16, scale), 26, 60)
	Kit.flash(floor.position + Vector3.yAxis * 2, LIGHT, 12)
end

local function swing(held: Held, step: number, clip: WeaponAnims.Clip, speed: number, full: boolean)
	local state, window = Worn.of(held.root), clip.trail
	if not state or not window then
		return
	end
	local root, close = held.root, mine(held)
	local from, to, hit = window[1] / speed, window[2] / speed, (clip.hit or window[2]) / speed
	local round = step == 4
	state.token += 1
	local token = state.token
	local function alive(): boolean
		return state.token == token and root.Parent ~= nil
	end
	local size = ((if clip.slam then 0.85 else 1) + 0.2 * state.power)
		* (if close then 0.75 elseif round then 0.9 else 1)
	local way = 0
	local function moved(at: Vector3, move: Vector3, out: Vector3)
		state.way = move.Unit
		way += move.Magnitude
		if way > DROPS_EVERY and not close then
			way = 0
			Water.throw({
				at = at + out * size,
				way = move.Unit * 12 + out * 9,
				loose = 6,
				amount = count(2, held.scale),
				size = 0.7,
				life = 0.7,
			})
		end
	end
	if step == 3 then -- thrown on its chain
		local place = around(held.char)
		local let = hit - 0.17 / speed
		Worn.cast(state, {
			from = let,
			land = hit + 0.02,
			pull = hit + 0.24 / speed,
			back = hit + 0.55 / speed,
			aim = function()
				local now = around(held.char) or place or root.CFrame
				return now * CFrame.new(0, 3, 0)
			end,
			far = THROWN,
			alive = alive,
			fly = function(tip)
				Crest.cut({
					at = tip,
					from = 0,
					to = hit + 0.02 - let,
					size = size,
					slim = 0.65, -- the flying anchor is seen before it
					close = false,
					alive = alive,
					moved = moved,
				})
			end,
			landed = function(at)
				strike(at, 1.2, held.scale)
			end,
			home = function()
				if held.char == Players.LocalPlayer.Character then
					Feel.shake(0.12)
				end
			end,
		})
		return
	end
	Crest.cut({
		at = function()
			return root.CFrame * CFrame.new(EDGE * held.scale)
		end,
		from = math.max(from - 0.07 / speed, 0),
		to = to + 0.04 / speed,
		size = size,
		slim = if round then 0.5 else nil, -- the ring of the full turn stays open: the fighter is seen in it
		close = close,
		alive = alive,
		moved = moved,
	})
	if round and not close then -- the sea turns with it
		local place = around(held.char)
		local floor = place and Kit.floor(place.Position + Vector3.yAxis * 2)
		if floor then
			Water.whirl(Water.frame(floor, 0), 1.1, from, to - from + 0.35, 7)
		end
	end
	if clip.slam and not full then
		task.delay(hit, function()
			if alive() then
				strike(root.CFrame * (EDGE * held.scale), 0.8, held.scale)
			end
		end)
	end
end

local function hit(held: Held, target: Model, at: Vector3, step: number, _stab: boolean, heavy: boolean)
	local close = mine(held)
	local body = target.PrimaryPart
	local away = ((if body then body.Position else at) - held.root.Position) * FLAT
	away = if away.Magnitude > 0.1 then away.Unit else Vector3.zAxis
	local right = away:Cross(Vector3.yAxis)
	local state = Worn.of(held.root)
	local way = if state then state.way else right
	local lean = way:Dot(right)
	lean = if math.abs(lean) < 0.8 then (if lean < 0 then -0.8 else 0.8) else lean
	-- past the outline of the player, so that it is seen from behind
	local out = (right * lean + away * (if close then 0.4 else -0.2) + Vector3.yAxis * (math.max(way.Y, 0) + 0.3)).Unit
	if step == 3 then -- the anchor hooks them and hauls them back
		out = (Vector3.yAxis - away * 0.8).Unit
	end
	if not close then -- before the own eyes a crown of water is an open tube: drops only
		local size = if heavy then 0.75 else 0.6
		Water.splash(Kit.facing(at + out * size, out), size, 0, 0.42)
	end
	Water.throw({
		at = at,
		way = out * 28 + Vector3.yAxis * 6,
		loose = 11,
		amount = count(if heavy then 9 else 6, held.scale),
		size = 0.75,
	})
	Kit.burst(STAR, CFrame.new(at), GLOW, (if heavy then 1 else 0.65) * (if close then 0.33 else 1), 1)
	Kit.shoot(
		DROP,
		Kit.facing(at, out),
		GLOW,
		count((if heavy then 18 else 14) // (if close then 2 else 1), held.scale),
		26,
		if heavy then 72 else 50
	)
	if heavy then
		Kit.flash(at, LIGHT, 11)
	end
end

-- { second, studs, studs a second }: the head of the beast on its way
local SWIM = { { 0, 0, 30 }, { 0.3, 11, 32 }, { 0.85, 27, 22 }, { 1.3, 44, 62 }, { 2.3, 106, 62 } }
local RISES = 0.18 -- seconds before it starts

local function travelled(age: number): number
	for i = 2, #SWIM do
		local a, b = SWIM[i - 1], SWIM[i]
		if age <= b[1] or i == #SWIM then
			local long = b[1] - a[1]
			local k = math.min((age - a[1]) / long, 1)
			local k2, k3 = k * k, k * k * k
			return (2 * k3 - 3 * k2 + 1) * a[2]
				+ (k3 - 2 * k2 + k) * long * a[3]
				+ (3 * k2 - 2 * k3) * b[2]
				+ (k3 - k2) * long * b[3]
		end
	end
	return 0
end

local function storm(held: Held, at: Vector3, caught: { Model })
	local floor = Kit.floor(at + Vector3.yAxis * 2) or { position = at, normal = Vector3.yAxis }
	local middle, close = floor.position, mine(held)
	local tall = 5.5
	for _, one in caught do
		local shown = Souls.bodyOf(one)
		if shown then
			tall = math.max(tall, shown:GetExtentsSize().Y)
		end
	end
	local wide = math.min(tall / 5.5, 4) ^ 0.6 -- a giant gets a wave that closes over its head
	local open = (held.root.Position - middle) * FLAT -- toward the owner: this side stays free
	open = if open.Magnitude > 0.5 then open.Unit else Vector3.zAxis
	local right = -open:Cross(Vector3.yAxis)
	-- it rises at the left behind the enemy and runs across the picture, only a little toward the owner: so the beast is
	-- seen from the side, beside its owner and not behind them
	local way = (right * 0.83 + open * 0.56).Unit
	local flat = CFrame.lookAlong(middle, way)
	local frame = Water.frame(floor, 0)
	local player = held.char == Players.LocalPlayer.Character

	Water.whirl(frame, 1.5 * wide, 0, 1.45, 5)
	Kit.flash(middle + Vector3.yAxis * 3, LIGHT, 18)
	Feel.shake(0.55, middle, 60)

	-- the wave
	local far, scale = 11 * wide, 0.98 * wide
	Swell.show(scale, 0.05, 1.9, function(age)
		local fall = math.clamp((age - 0.85) / 0.4, 0, 1)
		local gone = Water.smooth((age - 1.22) / 0.42)
		local up = Water.smooth(age / 0.6) * (1 - gone)
		if gone >= 1 then
			return nil, 0, 0
		end
		return flat * CFrame.new(0, 0, far - 3 * wide * fall),
			up,
			0.35 + 0.35 * math.min(age / 0.85, 1) + 1.7 * fall * fall
	end, 0.32) -- like glass: the beast is seen in it before it breaks out

	-- the beast in it
	local points = {}
	for _, p in
		{ { -26, -10 }, { -22, 2 }, { -15, 8.5 }, { -8, 10.5 }, { -2.5, 6.5 }, { -0.4, -2 }, { 0, -13 }, { 0, -26 } }
	do
		table.insert(points, (flat * CFrame.new(0, p[2] * wide, -p[1] * wide)).Position)
	end
	task.delay(RISES, function()
		local curve = Beast.curve(points)
		local whole = curve.length + Beast.LENGTH * wide
		local last = SWIM[#SWIM][1]
		Beast.swim({
			curve = curve,
			scale = wide,
			seconds = last - RISES,
			back = Vector3.yAxis,
			travel = function(k)
				return math.min(travelled(RISES + k * (last - RISES)) * wide, whole) / whole
			end,
			mouth = function(head)
				local s = head / wide
				return 0.15 + 0.75 * Water.smooth((s - 12) / 12) * (1 - Water.smooth((s - 42) / 5))
			end,
		})
	end)
	for i, second in { 0.35, 0.8 } do
		task.delay(second, function()
			Feel.shake(0.2 + 0.1 * i, middle, 60)
			local foot = flat * CFrame.new(0, 0, (if i == 1 then 22 else 8) * wide)
			Water.throw({
				at = foot.Position + Vector3.yAxis * (if i == 1 then 1 else 14 * wide),
				way = Vector3.yAxis * (if i == 1 then 30 else 6) + way * 14,
				loose = 14,
				amount = count(10, held.scale),
				size = 1,
			})
		end)
	end
	task.delay(1.28, function() -- it falls on them
		Kit.flash(middle + Vector3.yAxis * 4, LIGHT, 22)
		Feel.shake(1.1, middle, 90)
		-- the crown stands round them and a greater one behind them: never round the owner
		Water.splash(frame * CFrame.new(open * -1.5), 0.9 * wide, 0, 0.75)
		Water.splash(frame * CFrame.new(open * -8 * wide), 1.45 * wide, 0.05, 0.85)
		if not close then
			Kit.burst(STAR, CFrame.new(middle + Vector3.yAxis * 3), GLOW, 3, 1)
		end
		for i = 1, 5 do
			local turn = i * 1.257 + 0.5
			local foot = CFrame.new(middle) * CFrame.Angles(0, turn, 0) * CFrame.new(0, 0, 7.5 * wide)
			if (foot.Position - middle):Dot(open) < 2 * wide then -- not before the owner's eyes
				Water.spout(foot, (0.36 + 0.12 * (i % 2)) * wide, 0.03 * i, 0.04)
			end
		end
		Water.throw({
			at = middle + Vector3.yAxis * 2,
			way = Vector3.yAxis * 36,
			loose = 30,
			amount = count(26, held.scale),
			size = 1.2 * wide,
			life = 1.1,
			floor = middle.Y - 0.5,
		})
		Kit.shoot(DROP, CFrame.new(middle), GLOW, count(34, held.scale), 60, 150 * wide)
	end)
	task.delay(2.05, function() -- the fluke goes under last
		Water.splash(frame * CFrame.new(open * -2 * wide), 0.9 * wide, 0, 0.6)
		Water.whirl(frame, 1.2 * wide, 0, 0.8, 3)
		Feel.shake(0.35, middle, 60)
	end)
	sound("surge", middle, 0.05, 0)
	sound("call", middle, 0.15, 0)
	sound("wave", middle, 0.7, 0.2, 0.8, 1.2)
	sound("crash", middle, 1.28, 0.05)
	sound("boom", middle, 1.28, 0)
	sound("slam", middle, 2.05, 0.05, 1.05, 0.5)
	if player then
		sound("haul", held.root, 0.1, 0, 0.9, 0.7)
	end
end

local walls: { [Model]: { shock: number, burst: string? } } = {}

-- Breakwater: a small wave stands up before the owner, rolls outward, and stays while they block.
local function raise(held: Held)
	local char = held.char
	local wall = { shock = 0, burst = nil :: string? }
	walls[char] = wall
	local place = around(char)
	local close = mine(held)
	local size = WALL_SIZE * (if close then 0.62 else 1)
	local ended: number?
	Swell.show(size, 0.02, 600, function(age, dt)
		wall.shock = math.max(wall.shock - dt * 3.4, 0)
		if not ended then
			place = around(char) or place
			if
				walls[char] ~= wall
				or not char.Parent
				or wall.burst
				or age > 0.5 and not char:GetAttribute("Blocking")
			then
				ended = age
			end
		end
		local since = if ended then age - ended else 0
		local parry = wall.burst == "parry"
		if since > (if parry then 0.42 else 0.28) or not place then
			if walls[char] == wall then
				walls[char] = nil
				if parry and char:GetAttribute("Blocking") then
					raise(held) -- still blocking: the next wave stands up
				end
			end
			return nil, 0, 0
		end
		local up = Water.spring(age / 0.16) * (1 - 0.3 * wall.shock) + 0.03 * math.sin(age * 3.1)
		local roll = 0.95 + 0.12 * math.sin(age * 2.3) - 0.9 * wall.shock
		local ahead = WALL - 0.6 * wall.shock
		if ended then
			local k = since / (if parry then 0.42 else 0.28)
			if parry then -- it breaks over the enemy
				roll += 1.3 * k
				ahead += 6 * k
				up *= 1 - k ^ 3
			elseif wall.burst then -- broken: it falls back on its owner
				roll -= 1.5 * k
				ahead -= if close then 0 else 1.6 * k
				up *= 1 - k ^ 2
			else
				up *= 1 - Water.smooth(k)
			end
		end
		return place * CFrame.new(0, 0, -ahead), up, roll
	end)
	local state = Worn.of(held.root)
	if close and state then
		Worn.brace(state, function(age)
			local up = walls[char] == wall and not ended and (age < 0.5 or char:GetAttribute("Blocking") == true)
			return if up and mine(held) then wall.shock else nil
		end)
	end
	if place then
		local foot = place * CFrame.new(0, 0, -WALL)
		for side = -1, 1, 2 do
			Water.throw({
				at = foot * Vector3.new(side * 4.5, 0.5, 0),
				way = Vector3.yAxis * 17 + place.RightVector * (side * 7),
				loose = 5,
				amount = count(3, held.scale),
				size = 0.6,
			})
		end
	end
end

local function block(held: Held, kind: string, _mine: boolean)
	local wall, place = walls[held.char], around(held.char)
	if not place then
		return
	end
	local at = place * CFrame.new(0, 2.9, -WALL - 1)
	local out = Kit.facing(at.Position, (place.LookVector + Vector3.yAxis * 0.5).Unit)
	local parry = kind == "parry"
	if wall then
		wall.shock = 1
		if kind ~= "blockHit" then
			wall.burst = kind
		end
	end
	Water.throw({
		at = at.Position,
		way = out.UpVector * (if parry then 28 else 14),
		loose = 11,
		amount = count(if parry then 16 else 7, held.scale),
		size = if parry then 0.9 else 0.6,
	})
	local root = held.char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if held.char == Players.LocalPlayer.Character and root and not parry then -- the weight of the blow drives them back
		root.AssemblyLinearVelocity -= place.LookVector * (if kind == "guardBreak" then 32 else 16)
	end
	if kind == "guardBreak" then
		for side = -1, 1, 2 do
			Water.splash(place * CFrame.new(side * 2.6, 0, -WALL), 0.75, 0.03)
			Water.throw({
				at = place * Vector3.new(side * 2.2, 2.5, -WALL),
				way = place.RightVector * (side * 22) + Vector3.yAxis * 16 - place.LookVector * 8,
				loose = 9,
				amount = count(8, held.scale),
				size = 0.9,
			})
		end
		Feel.shake(0.6, at.Position, 30)
		sound("thump", at.Position, 0, 0, 0.8, 1)
		sound("slam", at.Position, 0, 0, 0.8, 0.5)
		return
	end
	Kit.shoot(DROP, out, GLOW, count(if parry then 20 else 8, held.scale), 25, 60)
	Kit.flash(at.Position, LIGHT, if parry then 13 else 8)
	sound("thump", at.Position, 0, 0, 1.1, 0.8)
	sound("hit", at.Position, 0, 0, if parry then 0.85 else 1)
	if parry then
		if not mine(held) then -- the wave breaks outward with a crown at both ends
			for side = -1, 1, 2 do
				Water.splash(place * CFrame.new(side * 3.6, 0, -WALL - 2.5), 0.62, 0.04)
			end
		end
		Kit.burst(STAR, at, GLOW, 1.1, 1)
		sound("slam", at.Position, 0, 0, 1.15, 0.7)
	end
end

task.spawn(function()
	Water.load()
	WeaponModels.load(ID)
	Water.warm()
	-- a skinned piece freezes the picture for a second the first time: here, as small as a grain
	Swell.show(0.004, 0, 4, function()
		return workspace.CurrentCamera.CFrame * CFrame.new(-1.8, -1, -6), 1, 0.4
	end)
	Beast.warm()
end)

return {
	eyes = true,
	rest = CFrame.fromMatrix(
		Vector3.new(3.4, -2.9, -3.8),
		Vector3.new(0.929, 0.368, -0.044),
		Vector3.new(-0.281, 0.621, -0.732)
	),
	wear = function(held: Held, model: Model)
		return Worn.wear(held.char, held.root, held.scale, model)
	end,
	reveal = function(held: Held)
		local state = Worn.of(held.root)
		if not state then
			return
		end
		local player = held.char == Players.LocalPlayer.Character
		if player then
			Feel.shake(0.3)
		end
		Worn.forge(held.char, state, mine(held), function(at)
			strike(at, 0.9, held.scale)
			Feel.shake(0.3, at, 40)
		end, function()
			if player then
				Feel.shake(0.55)
			end
		end)
	end,
	back = function(model: Model)
		return Worn.rest(model)
	end,
	draw = function(held: Held)
		local state = Worn.of(held.root)
		if state then
			state.flush = 1.3
			Kit.shoot(DROP, held.root.CFrame * CFrame.new(EDGE), GLOW, count(12, held.scale), 12, 26)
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
			local slow = math.clamp(0.9 + 0.1 * speed, 0.85, 1.12) -- a slow anchor sounds bigger
			-- a blow that is broken off, or passed by the next one, falls silent
			local state, token = Worn.of(held.root), nil :: number?
			task.defer(function()
				token = if state then state.token else nil
			end)
			local function still(): boolean
				return state == nil or token == nil or state.token == token
			end
			sound("swing", held.root, at, 0.2, slow * (if heavy then 0.88 else 1), if heavy then 1.15 else 1, still)
			sound("wave", held.root, at + 0.03, 0.2, slow, if heavy then 1 else 0.75, still)
			sound("chain", held.root, at - 0.1, 0.05, slow, 0.5, still)
			if step == 3 then
				sound("slam", held.root, at, 0, 1.2, 0.5, still)
				sound("haul", held.root, at + 0.24 / speed, 0, slow, 1, still)
			elseif clip.slam and (Worn.of(held.root) or { power = 0 }).power < 0.95 then
				sound("slam", held.root, at, 0, slow, 0.8, still)
			end
		end,
		hit = function(at: Vector3, _step: number, heavy: boolean, _last: boolean)
			sound("hit", at, 0, 0, if heavy then 0.86 else 1, if heavy then 1.2 else 0.9)
			sound("thump", at, 0, 0, if heavy then 0.9 else 1.1, if heavy then 1 else 0.7)
		end,
		reveal = function(held: Held)
			local on = held.root
			sound("surge", on, 0, 0)
			sound("haul", on, 0.12, 0)
			sound("chain", on, 0.36, 0, 0.9, 1.2)
			sound("chain", on, 0.66, 0, 0.85, 1.3)
			sound("call", on, 0.4, 0, 1.1, 0.5)
			sound("slam", on, 1.1, 0.05)
			sound("boom", on, 1.12, 0, 1.1, 0.7)
		end,
		stow = function(root: BasePart, away: boolean)
			sound("chain", root, 0, 0, if away then 1.15 else 1, 0.8)
			if not away then
				sound("wave", root, 0, 0, 1.1, 0.6)
			end
		end,
		raise = function(held: Held)
			sound("wave", held.root, 0, 0, 0.9, 0.9)
			sound("chain", held.root, 0, 0, 1, 0.6)
		end,
	},
}
