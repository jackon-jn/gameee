--!strict
-- What the powers of the recipe-tree weapons look like (Shared.WeaponPowers): the burst that goes off every few hits,
-- its bolts and links, the last blow of a combo, and the moment a weapon is drawn. The myth of a weapon is never a
-- picture beside the fight: remade weapons show it in one way of their own (Spirits: a 3D creature), the others still let
-- the skin of the slash (Skins) loose.
-- Painted strokes when they are ready, plain rings of light when not. Timings match Server.Systems.Combat.Powers.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local WeaponPowers = require(ReplicatedStorage.Shared.WeaponPowers)
local WeaponStyles = require(ReplicatedStorage.Shared.WeaponStyles)

local SlashPath = require(ReplicatedStorage.Shared.SlashPath)

local Kit = require(script.Parent.Parent.FireballFx.Kit)
local Feel = require(script.Parent.Parent.Feel)
local Beasts = require(script.Parent.Beasts)
local Cinema = require(script.Parent.Cinema)
local Shows = require(script.Parent.Shows)
local Skins = require(script.Parent.Skins)
local Spirits = require(script.Parent.Spirits)
local Strokes = require(script.Parent.Strokes)

local Powers = {}

local arc, stab, burst, amount = Strokes.arc, Strokes.stab, Strokes.burst, Strokes.amount
local EMBER, WISP = Strokes.EMBER, Strokes.WISP
local rad = math.rad

local WAVE_SPEED = 50 -- studs per second
local PULL_TIME = 0.35 -- seconds until a pull strikes
local CUTS_BREAK = 0.9 -- seconds the cuts hang in the air until they break, unless the burst has its own `land` (server: same)
-- the crow flies out of one, one cuts once, the serpent winds down; Pangu parts the world
local CROW, ONI, SNAKE, MONKEY, TWINS = "samjogo", "doji", "quetz", "wukong", "moye"

-- A circle lying on the ground whose first side is `look`.
local function flat(center: Vector3, look: Vector3): CFrame
	local ahead = Vector3.new(look.X, 0, look.Z)
	ahead = if ahead.Magnitude > 1e-3 then ahead.Unit else Vector3.zAxis
	return CFrame.fromMatrix(center, ahead, -ahead:Cross(Vector3.yAxis), Vector3.yAxis)
end

-- A ring of `radius` running out along the ground.
local function groundRing(id: string, center: Vector3, look: Vector3, radius: number, scale: number, delay: number)
	local style = WeaponStyles.DATA[id]
	local band = WeaponStyles.band(style.tier)
	local floor = Kit.ground(center) + Vector3.new(0, 0.5, 0)
	if Strokes.ready(id) then
		local frame = flat(floor, look)
		for i = 0, 1 do
			arc(id, "body", function()
				return frame
			end, {
				radius = radius * 0.8,
				sweep = rad(235),
				width = 0.3,
				head = 0.2,
				life = 0.62,
				delay = delay,
				tilt = CFrame.Angles(0, 0, math.pi * i),
				grow = 0.3,
			})
		end
		if band >= 2 then
			local lifted = frame + Vector3.new(0, 1.4, 0)
			arc(id, "strands", function()
				return lifted
			end, {
				radius = radius * 0.7,
				sweep = rad(340),
				width = 0.4,
				head = 0.25,
				life = 0.7,
				delay = delay + 0.05,
				grow = 0.45,
			})
		end
	else
		task.delay(delay, Kit.shape, "ring", {
			cframe = CFrame.new(floor),
			from = Vector3.new(2, 0.4, 2),
			to = Vector3.new(radius * 2, 0.15, radius * 2),
			color = style.glow,
			life = 0.45,
			alpha = { 0.3, 1 },
		})
	end
	task.delay(delay, function()
		Kit.flash(center, style.glow, 10 + band * 3)
		for i = 1, 4 do
			local turn = CFrame.new(floor) * CFrame.Angles(0, rad(90 * i), rad(-62))
			Kit.shoot(EMBER, turn, style.glow, amount(3 * band, scale), 12, 30)
		end
	end)
end

-- The myth in the attack ------------------------------------------------------------------------------------------

-- A bird with a trail of embers that bursts apart where its flight ends.
local function flyBird(id: string, from: Vector3, bend: Vector3, to: Vector3, scale: number, f: Strokes.Flight)
	local style = WeaponStyles.DATA[id]
	local function path(k: number): (Vector3, Vector3)
		local s = 1 - (1 - k) ^ 1.5 -- off the blade fast, then it soars
		local at = from:Lerp(bend, s):Lerp(bend:Lerp(to, s), s)
		local way = (bend - from):Lerp(to - bend, s)
		-- its breast lifts, so the wings stand open to the eye behind it
		return at, way.Unit + Vector3.new(0, 1.1, 0)
	end
	Strokes.fly(id, path, f)
	for i = 1, 5 do
		task.delay((f.delay or 0) + f.life * i / 7, function()
			local at = path(i / 7)
			Kit.burst(EMBER, CFrame.new(at), style.glow, f.span * 0.12, amount(5, scale))
		end)
	end
	task.delay((f.delay or 0) + f.life * 0.8, function()
		local at = path(0.8)
		Kit.burst(EMBER, CFrame.new(at), style.glow, f.span * 0.16, amount(16, scale))
	end)
end

-- The skin runs once round the wielder, open toward the camera behind.
local function wear(id: string, center: () -> CFrame, radius: number, life: number, delay: number, run: number?)
	Strokes.skin(id, center, {
		radius = radius,
		sweep = rad(250),
		head = 0.24,
		life = life,
		delay = delay,
		grow = 0.25,
		run = run,
		wide = 0.8,
	})
end

-- A thrust that is the bird itself, wings half closed, from `from` along `dir`.
function Powers.dart(id: string, from: Vector3, dir: Vector3, length: number, span: number, life: number)
	Strokes.fly(id, function(k)
		return from + dir * length * (1 - (1 - k) ^ 2.2), dir + Vector3.new(0, 0.5, 0)
	end, { span = span, life = life, beats = 1.6, unfold = 0.35 })
end

-- Bats, moths and sun crows leave the blade one by one, curve out and dive through the foe.
local DIVE: { [string]: number } = { xibalba = 6, butterfly = 5, houyi = 6, kama = 5, stymph = 5 } -- wingspan
local function dive(id: string, from: Vector3, at: Vector3, index: number)
	local way = at - from
	local side = way:Cross(Vector3.yAxis)
	side = if side.Magnitude > 1e-3 then side.Unit else Vector3.xAxis
	local lean = ((index * 0.618) % 1 - 0.5) * 2 -- the golden cut: no two fly alike
	local bend = from + way * 0.45 + side * lean * 8 + Vector3.new(0, 4 + (index % 3) * 2, 0)
	local away = at + way.Unit * 5 + Vector3.new(0, 5, 0) - side * lean * 4
	Strokes.fly(id, function(k)
		if k > 0.5 then -- through the foe and up again
			local s = (k - 0.5) / 0.5
			return at:Lerp(away, s) - Vector3.new(0, s * (1 - s) * 5, 0), (away - at).Unit + Vector3.yAxis
		end
		local s = (k / 0.5) ^ 1.3
		local spot = from:Lerp(bend, s):Lerp(bend:Lerp(at, s), s)
		return spot, (bend - from):Lerp(at - bend, s).Unit + Vector3.new(0, 0.9, 0)
	end, { span = DIVE[id], life = 0.7, beats = 4, unfold = 0.2 })
end

-- Heaven and earth part at `at`: one white seam, the clear half opens and rises, the heavy half sinks and spreads.
local function part(id: string, at: Vector3, look: Vector3, size: number, delay: number, scale: number)
	local style = WeaponStyles.DATA[id]
	local ground = Kit.ground(at)
	stab(id, ground - Vector3.yAxis * 2, Vector3.yAxis, size * 2.2, size * 0.16, 0.07, 0.6, delay)
	for i = -1, 1, 2 do -- heaven: two halves of the sky swing open and up
		local frame = flat(at + Vector3.new(0, size * 0.12, 0), look)
			* CFrame.Angles(rad(62), 0, 0)
			* CFrame.Angles(0, rad(30 * i), 0)
		for j = 0, 1 do
			arc(id, "body", function()
				return frame
			end, {
				radius = size * (0.85 - j * 0.2),
				sweep = rad(150),
				width = 0.3 - j * 0.1,
				head = 0.12,
				life = 0.75,
				delay = delay + 0.05 * j,
				fly = Vector3.new(0, size * (0.7 + j * 0.25), 0) + look * size * 0.3,
				grow = 0.45,
			})
		end
	end
	local sky = flat(at + Vector3.new(0, size * 0.2, 0), look) * CFrame.Angles(rad(58), 0, 0)
	Strokes.skin(id, function()
		return sky
	end, {
		radius = size,
		sweep = rad(170),
		head = 0.14,
		life = 1,
		delay = delay + 0.04,
		fly = Vector3.new(0, size * 0.45, 0) + look * size * 0.4,
		grow = 0.3,
	})
	local earth = flat(ground + Vector3.new(0, 0.7, 0), look)
	Strokes.skin(id, function()
		return earth
	end, { radius = size * 0.9, sweep = rad(300), head = 0.2, life = 0.95, delay = delay + 0.06, grow = 0.35 })
	groundRing(id, at, look, size, scale, delay)
	task.delay(delay, function()
		Kit.flash(at, style.glow, size * 1.6)
		Kit.burst(EMBER, CFrame.new(at), style.glow, 1.4, amount(34, scale))
		Feel.shake(0.5, at, 60)
	end)
end

-- The egg before the world: threads of light close round `center` from every side.
local function shell(id: string, center: () -> CFrame, radius: number, count: number, delay: number, life: number)
	for i = 1, count do
		arc(id, "strands", center, {
			radius = radius,
			sweep = rad(290),
			width = 0.4,
			head = 0.22,
			life = life,
			delay = delay + (i - 1) * 0.06,
			tilt = CFrame.Angles(rad(35 + i * 137.5), rad(i * 61), 0),
			grow = -0.35,
		})
	end
end

-- One clean cut across the world at `at`: a white line, a breath, then what was above it slides off what was below.
local function sever(id: string, at: Vector3, look: Vector3, size: number, delay: number, hold: number, scale: number)
	local style = WeaponStyles.DATA[id]
	local along = (look:Cross(Vector3.yAxis) + Vector3.new(0, 0.3, 0)).Unit
	stab(id, at - along * size * 1.3, along, size * 2.6, size * 0.07, 0.05, hold + 0.35, delay)
	for i = -1, 1, 2 do
		local frame = flat(at, look) * CFrame.Angles(rad(28), 0, rad(-17 * i))
		local slide = along * size * 0.45 * i + Vector3.new(0, size * 0.3 * i, 0)
		arc(id, "body", function()
			return frame
		end, {
			radius = size * 0.8,
			sweep = rad(165),
			width = 0.2,
			head = 0.06,
			life = 0.6,
			delay = delay + hold,
			fly = slide + look * size * 0.4,
			grow = 0.25,
		})
	end
	task.delay(delay + hold, function()
		Kit.flash(at, style.glow, size)
		Kit.burst(EMBER, CFrame.new(at), style.glow, 1.1, amount(28, scale))
		Feel.shake(0.35, at, 60)
	end)
end

local SHOW: { [string]: (string, WeaponPowers.Burst, Vector3, Vector3, number) -> () } = {}

function SHOW.ring(id, power, at, look, scale)
	groundRing(id, at, look, power.radius, scale, 0)
	local frame = flat(at, look)
	for i = 0, 1 do -- it opens round the wielder and runs out with the ring
		wear(id, function()
			return frame
		end, power.radius * (0.55 + i * 0.3), 0.8, i * 0.1, if i == 0 then 0.12 else -0.12)
	end
	if power.heal then
		for i = 1, 3 do -- light climbs round the one it heals
			local rung = flat(at + Vector3.new(0, i * 1.5 - 3, 0), look)
			arc(id, "body", function()
				return rung
			end, {
				radius = 3.6 - i * 0.4,
				sweep = rad(280),
				width = 0.26,
				head = 0.3,
				life = 0.8,
				delay = 0.1 * i,
				tilt = CFrame.Angles(0, 0, i * 2.1),
			})
		end
	end
end

function SHOW.wave(id, power, at, look, scale)
	local style = WeaponStyles.DATA[id]
	local band = WeaponStyles.band(style.tier)
	local life = power.radius / WAVE_SPEED + 0.3
	local size = (power.width or 8) * 0.7
	local start = at + look * 3
	if Strokes.ready(id) then
		-- Raised to face back and banked: a flat crescent is only a thin line to the camera behind the wielder.
		local function banked(degrees: number): CFrame
			return flat(start, look) * CFrame.Angles(rad(degrees), 0, 0) * CFrame.Angles(0, rad(-50), 0)
		end
		local fly = look * WAVE_SPEED
		local function crescent(kind: any, frame: CFrame, radius: number, delay: number)
			arc(id, kind, function()
				return frame
			end, {
				radius = radius,
				sweep = rad(140), -- its points must not reach back to the camera
				width = 0.5,
				head = 0.1,
				life = life,
				delay = delay,
				fly = fly,
				grow = 0.3,
			})
		end
		crescent("body", banked(18), size * 1.2, 0)
		-- the myth flies on the wave: a wing to each side, a pike, a boat under sail
		local own = Skins.OF[id]
		for i = 0, if band >= 2 and not (own and own.follow) then 1 else 0 do
			local lift = banked(if i == 0 then 18 else -24)
			Strokes.skin(id, function()
				return lift
			end, {
				radius = size * 1.35,
				sweep = rad(150),
				head = 0.16,
				life = life * 1.15,
				delay = i * 0.05,
				fly = fly,
				grow = 0.3,
				wide = 1.15,
				lean = 0.5,
			})
		end
		if band >= 2 then
			crescent("body", banked(-24), size * 1.1, 0.04)
			crescent("strands", banked(18), size * 1.5, 0.06)
		end
		if band >= 3 then
			crescent("body", flat(start, look), size * 1.3, 0.09)
		end
	else
		Kit.shape("ring", {
			cframe = CFrame.lookAt(start, start + look) * CFrame.Angles(math.pi / 2, 0, 0),
			from = Vector3.new(size, 0.4, size),
			to = Vector3.new(size * 2, 0.3, size * 2),
			color = style.glow,
			life = life,
			alpha = { 0.3, 0.4, 1 },
			drift = look * WAVE_SPEED,
		})
	end
	Kit.flash(start, style.glow, 10 + band * 3)
	local out = CFrame.lookAt(start, start + look) * CFrame.Angles(-math.pi / 2, 0, 0)
	Kit.shoot(EMBER, out, style.glow, amount(8 * band, scale), 25, 60)
	Kit.shoot(WISP, out, style.deep, amount(3 * band, scale), 15, 40)
end

-- The strikes come as "Bolt" and "Link"; this is the turn of the blade that lets them go.
function SHOW.rain(id, _, at, look, scale)
	local style = WeaponStyles.DATA[id]
	local over = flat(at + Vector3.new(0, 0.5, 0), look)
	wear(id, function()
		return over
	end, 6, 0.8, 0, 0.15)
	for i = 0, 1 do
		arc(id, "strands", function()
			return over
		end, {
			radius = 5 + i * 1.5,
			sweep = rad(250),
			width = 0.4,
			head = 0.2,
			life = 0.7,
			delay = i * 0.08,
			grow = 0.5,
		})
	end
	Kit.flash(at, style.glow, 16)
	Kit.burst(EMBER, over, style.glow, 1, amount(12, scale))
end
SHOW.chain = SHOW.rain

function SHOW.pull(id, power, at, look, scale)
	local style = WeaponStyles.DATA[id]
	local center = at + look * 4
	if Strokes.ready(id) then
		for i = 0, 2 do -- arms of a whirlpool closing in
			local frame = flat(center + Vector3.new(0, i * 0.8 - 1.4, 0), look)
			arc(id, if i == 2 then "strands" else "body", function()
				return frame
			end, {
				radius = power.radius,
				sweep = rad(210),
				width = 0.35,
				head = PULL_TIME * 0.6,
				life = PULL_TIME + 0.15,
				tilt = CFrame.Angles(0, 0, i * math.pi * 2 / 3),
				grow = -0.75,
			})
		end
		local skin = Skins.OF[id]
		if skin and skin.follow then -- the serpent runs round its prey, then its jaws shut
			local round = flat(center + Vector3.new(0, 0.6, 0), look)
			Strokes.coil(id, round, power.radius * 0.8, 3, 0.9, 3 + WeaponStyles.DATA[id].tier * 0.35, 0.95, 0)
			Strokes.bite(id, function()
				return center + Vector3.new(0, 1, 0)
			end, power.radius * 0.8, PULL_TIME - 0.1)
		else
			local round = flat(center, look)
			Strokes.skin(id, function()
				return round
			end, {
				radius = power.radius,
				sweep = rad(300),
				head = PULL_TIME * 0.6,
				life = PULL_TIME + 0.25,
				grow = -0.7,
				run = 0.5,
			})
		end
	else
		Kit.shape("ring", {
			cframe = CFrame.new(Kit.ground(center) + Vector3.new(0, 0.4, 0)),
			from = Vector3.new(power.radius * 2, 0.2, power.radius * 2),
			to = Vector3.new(2, 0.4, 2),
			color = style.glow,
			life = PULL_TIME,
			alpha = { 0.8, 0.2 },
		})
	end
	burst(id, center, nil, power.radius * 0.6, 0.45, PULL_TIME)
	groundRing(id, center, look, power.radius * 0.7, scale, PULL_TIME)
end

-- The feathered serpent comes down round `center`: three rings of its body, each lower and wider than the last.
local function descend(id: string, center: Vector3, look: Vector3, radius: number, time: number)
	for i = 0, 2 do
		local ring = flat(center + Vector3.new(0, 7 - i * 3.2, 0), look) * CFrame.Angles(rad(10), i * 2.1, rad(8))
		Strokes.skin(id, function()
			return ring
		end, {
			radius = radius * (0.6 + i * 0.2),
			sweep = rad(280),
			head = time * 0.45,
			life = time + 0.2 - i * 0.05,
			delay = i * time * 0.22,
			run = 0.6,
			grow = -0.1,
		})
	end
end

-- The staff of the Monkey King, grown to a tower `tall` studs high, comes down on `at` after `delay` and stands there.
local function pillar(id: string, at: Vector3, tall: number, thick: number, delay: number, scale: number)
	local style = WeaponStyles.DATA[id]
	local foot = Kit.ground(at)
	task.delay(delay, function()
		Strokes.lance(id, foot + Vector3.yAxis * tall, -Vector3.yAxis, tall, thick, 0.12, 0.7, 1)
		task.wait(0.1) -- it lands
		Kit.burst(EMBER, CFrame.new(foot), style.glow, thick * 0.2, amount(thick * 3, scale))
		Feel.shake(0.08 * thick, foot, 60)
	end)
	groundRing(id, foot, Vector3.zAxis, thick * 1.5, scale, delay + 0.1)
end

-- The two swords that became dragons circle `center` against each other, `turns` rings each, closing in until they meet
-- after `time`.
local function circling(id: string, center: () -> CFrame, radius: number, turns: number, time: number, delay: number)
	for i = 0, turns * 2 - 1 do
		local pair = i // 2
		-- the second one is the first turned over: it runs the other way round
		local place = CFrame.new(0, pair * 1.6, 0) * CFrame.Angles(rad(10), 0, if i % 2 == 0 then 0 else math.pi)
		Strokes.skin(id, function()
			return center() * place
		end, {
			radius = radius * (1 - pair * 0.25),
			sweep = rad(270),
			head = time * 0.45,
			life = time * 0.75,
			delay = delay + pair * time * 0.3,
			run = 0.5,
			grow = -0.35,
		})
	end
end

-- Broken stones thrown up and out of `floor`; they fall, turn and shrink away.
local function scatter(id: string, floor: Kit.Floor, count: number, speed: number)
	for _ = 1, count do
		local rock = Spirits.stone(id)
		if not rock then
			return
		end
		local big = 0.4 + math.random() ^ 2 * 1.1
		local size = Vector3.new(big, big * (0.7 + math.random() * 0.5), big)
		local turn = math.random() * math.pi * 2
		local out = Vector3.new(math.cos(turn), 0, math.sin(turn))
		local velocity = out * speed * (0.3 + math.random() * 0.4)
			+ Vector3.new(0, speed * (0.6 + math.random() * 0.5), 0)
		local spin = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 14
		local from = floor.position + out * 4
		rock.Color = floor.color:Lerp(Color3.new(1, 1, 1), 0.15 + math.random() * 0.2)
		rock.Size = size
		rock.CFrame = CFrame.new(from)
		rock.Parent = Kit.folder()
		local t = 0
		local step: RBXScriptConnection
		step = RunService.RenderStepped:Connect(function(dt)
			t += dt
			if t >= 1.3 then
				step:Disconnect()
				rock:Destroy()
				return
			end
			rock.Size = size * math.min((1.3 - t) / 0.4, 1)
			rock.CFrame = CFrame.new(from + velocity * t - Vector3.new(0, 35 * t * t, 0))
				* CFrame.Angles(spin.X * t, spin.Y * t, spin.Z * t)
		end)
	end
end

-- The world holds its breath: cuts too fast to follow cross the whole field one after another and hang there (three of
-- them land as "Bolt"). Then they all break at once.
local CUTS = 13
local ONI_SIZE = 4.6 -- the demon head: about 17 studs from chin to flame
function SHOW.cuts(id, power, at, look, scale)
	local style = WeaponStyles.DATA[id]
	local side = look:Cross(Vector3.yAxis)
	local center = at + look * 9 + Vector3.new(0, 1.5, 0)
	if id == ONI then
		-- one cut; it opens a beat late, and the demon king comes down out of the sky and swallows what is left
		local land = power.land or CUTS_BREAK
		sever(id, center, look, power.radius * 0.8, 0.3, 0.35, scale)
		Spirits.engulf(id, center, look, ONI_SIZE, land, style.glow, scale)
		groundRing(id, center, look, power.radius * 0.8, scale, land)
		task.delay(land, function()
			local floor = Kit.floor(center)
			if floor then
				scatter(id, floor, amount(16, scale), 38)
				Kit.mark(floor, Kit.T.crack, 24, 2.5)
			end
			Kit.flash(center, style.glow, 40)
			Kit.burst(EMBER, CFrame.new(center), style.glow, 1.3, amount(40, scale))
			Feel.shake(0.8, center, 80)
		end)
		return
	end
	if id == TWINS then
		local river = flat(center, look)
		circling(id, function()
			return river
		end, power.radius * 0.75, 2, CUTS_BREAK, 0)
		Strokes.bite(id, function()
			return center + Vector3.new(0, 2.5, 0)
		end, 15, CUTS_BREAK - 0.1)
		groundRing(id, center, look, power.radius * 0.8, scale, CUTS_BREAK)
		return
	end
	if id == MONKEY then -- one staff, then many: a ring of pillars falls, and the one that held the sea falls last
		for i = 0, 4 do
			local turn = CFrame.Angles(0, i * rad(144), 0):VectorToWorldSpace(look)
			pillar(id, center + turn * power.radius * 0.45, 17, 3, 0.1 + i * 0.12, scale)
		end
		pillar(id, center, 30, 8, CUTS_BREAK - 0.1, scale)
		return
	end
	if id == SNAKE then -- it winds down out of the sky round its prey, ring by ring
		descend(id, center, look, power.radius * 0.6, CUTS_BREAK)
		Strokes.bite(id, function()
			return center + Vector3.new(0, 2, 0)
		end, 15, CUTS_BREAK - 0.1)
		groundRing(id, center, look, power.radius * 0.8, scale, CUTS_BREAK)
		return
	end
	if id ~= CROW then
		local egg = flat(center + Vector3.new(0, 1.5, 0), look)
		shell(id, function()
			return egg
		end, 8, 9, 0, 0.55)
		part(id, center, look, power.radius * 0.85, CUTS_BREAK, scale)
		return
	end
	local dice = Random.new()
	for i = 1, CUTS do
		local start = 0.12 + (i / CUTS) ^ 0.7 * 0.55 -- they come faster and faster
		local lean = i * 2.4 -- the golden turn: no two cuts lie alike
		local along = (
			side * math.cos(lean)
			+ Vector3.yAxis * math.sin(lean) * 0.55
			+ look * dice:NextNumber(-0.5, 0.5)
		).Unit
		local long = dice:NextNumber(24, 40)
		local through = center
			+ side * dice:NextNumber(-5, 5)
			+ look * dice:NextNumber(-3, 7)
			+ Vector3.new(0, dice:NextNumber(-1, 4), 0)
		stab(
			id,
			through - along * long / 2,
			along,
			long,
			dice:NextNumber(0.7, 1.5),
			0.06,
			CUTS_BREAK + 0.12 - start,
			start
		)
	end
	groundRing(id, at, look, power.radius, scale, CUTS_BREAK)
	-- dawn: the crow leaves the blade and flies through the breaking cuts
	flyBird(
		id,
		at + look * 2,
		at + look * 12 + Vector3.new(0, 1, 0),
		at + look * 26 + Vector3.new(0, 13, 0),
		scale,
		{ span = 24, life = 1.2, delay = CUTS_BREAK - 0.08, beats = 1.4, unfold = 0.2, grow = 0.3 }
	)
	for i = -1, 1, 2 do -- its wings sweep the field on both sides
		local wing = flat(at + look * 3, look) * CFrame.Angles(rad(24 * i), 0, 0) * CFrame.Angles(0, rad(-35), 0)
		Strokes.skin(id, function()
			return wing
		end, {
			radius = 14,
			sweep = rad(165),
			head = 0.14,
			life = 0.8,
			delay = CUTS_BREAK,
			fly = look * 26,
			grow = 0.35,
		})
	end
	-- the last cut: one clean crescent across everything
	local frame = flat(at + look * 4, look) * CFrame.Angles(rad(28), 0, 0) * CFrame.Angles(0, rad(-40), 0)
	for i = 0, 1 do
		arc(id, "body", function()
			return frame
		end, {
			radius = 15 - i * 2,
			sweep = rad(165),
			width = 0.34 - i * 0.12,
			head = 0.09,
			life = 0.6,
			delay = CUTS_BREAK - 0.03 + i * 0.05,
			fly = look * 30,
			grow = 0.35,
		})
	end
	task.delay(CUTS_BREAK, function()
		Kit.flash(center, style.glow, 26)
		Kit.burst(EMBER, CFrame.new(center), style.glow, 1.5, amount(40, scale))
		Feel.shake(0.7, at, 70)
	end)
end

local function bolt(id: string, blade: Vector3, at: Vector3, index: number, scale: number)
	local style = WeaponStyles.DATA[id]
	local band = WeaponStyles.band(style.tier)
	local turn = rad(137.5 * index)
	-- lightning falls from the sky, the rest leaves the blade
	local from = if style.pattern == "bolt" then at + Vector3.new(math.cos(turn) * 3, 20, math.sin(turn) * 3) else blade
	local way = at - from
	if not Strokes.ready(id) then
		local trail = Kit.trail(from, style.glow, 1.2, 0.25)
		TweenService:Create(trail, TweenInfo.new(0.1), { Position = at }):Play()
		task.delay(0.12, Kit.dropTrail, trail)
	elseif id == CROW then
		-- three talons rake the foe
		local rake = Vector3.new(math.cos(turn) * 0.7, -1.2, math.sin(turn) * 0.7).Unit
		local apart = rake:Cross(workspace.CurrentCamera.CFrame.LookVector)
		apart = if apart.Magnitude > 1e-3 then apart.Unit else Vector3.xAxis
		for i = -1, 1 do
			local long = if i == 0 then 21 else 16
			stab(id, at + apart * i * 2 - rake * long * 0.6, rake, long, 1.9, 0.07, 0.36, 0.03 * (i + 1))
		end
	elseif id == ONI then -- one thin cut through the foe
		local cut = Vector3.new(math.cos(turn), math.sin(turn) * 0.6, math.sin(turn)).Unit
		stab(id, at - cut * 9, cut, 18, 0.9, 0.05, 0.4, 0)
	elseif id == TWINS then -- they pass through the foe from both sides
		local pass = Vector3.new(math.cos(turn), 0.25, math.sin(turn)).Unit
		stab(id, at - pass * 8, pass, 16, 1.6, 0.07, 0.4, 0)
		stab(id, at + pass * 8, -pass, 16, 1.6, 0.07, 0.4, 0.05)
	elseif id == MONKEY then
		stab(id, at + Vector3.new(0, 15, 0), -Vector3.yAxis, 17, 2, 0.08, 0.42, 0)
	elseif id == SNAKE then -- a plume of wind falls through the foe
		local fall = Vector3.new(math.cos(turn) * 0.5, -1, math.sin(turn) * 0.5).Unit
		stab(id, at - fall * 14, fall, 18, 2.4, 0.08, 0.42, 0)
	elseif DIVE[id] then
		dive(id, blade, at, index)
	else
		stab(id, from, way.Unit, way.Magnitude, 1.6 + band * 0.5, 0.07, 0.34, 0)
	end
	burst(id, at, nil, 2.6 + band * 0.7, 0.36, 0.06)
	Kit.flash(at, style.glow, 10)
	Kit.burst(EMBER, CFrame.new(at), style.glow, 1, amount(4 + band * 2, scale))
end

local function link(id: string, from: Vector3, to: Vector3, scale: number)
	local style = WeaponStyles.DATA[id]
	local way = to - from
	if way.Magnitude < 0.5 then
		return
	end
	if Strokes.ready(id) then
		stab(id, from, way.Unit, way.Magnitude, 1.6, 0.08, 0.36, 0)
	else
		local trail = Kit.trail(from, style.glow, 0.7, 0.25)
		TweenService:Create(trail, TweenInfo.new(0.1), { Position = to }):Play()
		task.delay(0.12, Kit.dropTrail, trail)
	end
	burst(id, to, nil, 2.4, 0.34, 0.06)
	Kit.burst(EMBER, CFrame.new(to), style.glow, 1, amount(6, scale))
end

-- One Combat.Cast of a recipe-tree weapon: "Burst" (a = where the wielder stands, b = where they look), "Bolt" (a =
-- where it lands, b.Y = which one) or "Link" (from a to b).
function Powers.power(caster: Model, id: string, kind: string, a: Vector3, b: Vector3, scale: number)
	local data = WeaponPowers.DATA[id]
	local own = Shows.OF[id]
	if not data then
		return
	elseif own then
		if own[kind] then
			own[kind](id, a, b, scale)
		end
	elseif kind == "Bolt" then
		local root = caster:FindFirstChild("HumanoidRootPart")
		bolt(id, if root and root:IsA("BasePart") then root.Position else a + Vector3.new(0, 20, 0), a, b.Y, scale)
	elseif kind == "Link" then
		link(id, a, b, scale)
	elseif kind == "Burst" then
		local look = Vector3.new(b.X, 0, b.Z)
		look = if look.Magnitude > 1e-3 then look.Unit else Vector3.zAxis
		SHOW[data.burst.kind](id, data.burst, a, look, scale)
		local band = WeaponStyles.band(WeaponStyles.DATA[id].tier)
		if band == 4 then
			if data.burst.kind == "cuts" then
				local land = data.burst.land or CUTS_BREAK
				Cinema.lens(caster, 9, land, 13)
				task.delay(land, function()
					Cinema.lines(caster, WeaponStyles.DATA[id].glow, 0.45)
				end)
			else
				Cinema.flash(caster, WeaponStyles.DATA[id].glow, 1)
			end
		end
	end
end

-- The last blow of a combo lets the myth loose (Skins.OF.last): the wielder dives as the bird, jaws shut on the foe, the
-- seven gates open all round. `swing` is the stroke that does it.
local LAST: { [string]: (BasePart, string, SlashPath.Path, number, number) -> () } = {}

function LAST.dive(root, id, _, size)
	Strokes.fly(id, function(k)
		local look = root.CFrame.LookVector
		return root.Position + look * (0.5 + k * 5) + Vector3.new(0, 2.6 - k * 2.4, 0), look + Vector3.new(0, 1 - k, 0)
	end, { span = 5 + size * 2.6, life = 0.6, beats = 1.7, unfold = 0.22, fold = 0.3 })
end

function LAST.bite(root, id, swing, size)
	Strokes.bite(id, function()
		return root.Position + root.CFrame.LookVector * math.min(swing.radius, 7) + Vector3.new(0, 0.6, 0)
	end, 4 + size * 1.9, 0.03)
end

function LAST.ring(root, id, _, size)
	wear(id, function()
		return flat(root.Position + Vector3.new(0, 0.4, 0), root.CFrame.LookVector) * CFrame.Angles(0, rad(-14), 0)
	end, 4.5 + size * 1.3, 0.75 + size * 0.08, 0.04, 0.12)
end

function LAST.swarm(root, id, swing, size)
	local count = math.min(Beasts.OF[id].count, 3 + size)
	local look, from = root.CFrame.LookVector, root.Position + Vector3.new(0, 0.8, 0)
	for i = 1, count do -- the slash falls apart into wings
		local side = (i - (count + 1) / 2) / count * 2
		local way = CFrame.Angles(0, -side * 1.1, 0):VectorToWorldSpace(look)
		local start = from + way * math.min(swing.radius, 6)
		local rise = Vector3.new(0, 2 + (i * 0.618 % 1) * 5, 0)
		Strokes.fly(id, function(k)
			return start + way * k * 11 + rise * k * k, way + Vector3.new(0, 0.9, 0)
		end, { span = 2.6 + size * 0.5, life = 0.75 + i % 3 * 0.1, delay = 0.03 * i, beats = 5, unfold = 0.25 })
	end
end

function LAST.quake(root, id, swing, size, scale)
	local look = root.CFrame.LookVector
	local at = root.Position + look * math.min(swing.radius, 6)
	local frame = flat(Kit.ground(at) + Vector3.new(0, 0.8, 0), look)
	wear(id, function()
		return frame
	end, 3.5 + size * 1.6, 0.8 + size * 0.08, 0.08)
	groundRing(id, at, look, 3 + size * 1.8, scale, 0.06)
end

function Powers.finisher(char: Model, root: BasePart, id: string, swing: SlashPath.Path, scale: number)
	local style, skin = WeaponStyles.DATA[id], Skins.OF[id]
	if skin and skin.last then
		LAST[skin.last](root, id, swing, WeaponStyles.band(style.tier), scale)
	end
	if WeaponStyles.band(style.tier) < 4 then
		return
	end
	local look = root.CFrame.LookVector
	local from = root.Position + look * 4 + Vector3.new(0, 1, 0)
	task.delay(0.05, function()
		Cinema.lines(char, style.glow, 0.35)
		Cinema.lens(char, 0, 0.01, 8)
	end)
	if id == ONI then
		sever(id, from + look * 5, look, 9, 0.02, 0.1, scale)
		return
	end
	if id == TWINS then
		local place = flat(from + look * 6, look)
		circling(id, function()
			return place
		end, 8, 1, 0.6, 0)
		return
	end
	if id == MONKEY then
		pillar(id, from + look * 9, 22, 6, 0, scale)
		return
	end
	if id == SNAKE then
		descend(id, from + look * 8, look, 6, 0.3)
		return
	end
	if id ~= CROW then
		part(id, from + look * 4, look, 9, 0.04, scale)
		return
	end
	local frame = flat(from, look) * CFrame.Angles(rad(62), 0, 0) * CFrame.Angles(0, rad(-35), 0)
	arc(id, "body", function()
		return frame
	end, {
		radius = 11,
		sweep = rad(150),
		width = 0.36,
		head = 0.08,
		life = 0.55,
		delay = 0.04,
		fly = look * 42,
		grow = 0.3,
	})
	Strokes.skin(id, function()
		return frame
	end, { radius = 12, sweep = rad(160), head = 0.12, life = 0.7, delay = 0.05, fly = look * 42, grow = 0.3 })
	Kit.shoot(
		EMBER,
		CFrame.lookAt(from, from + look) * CFrame.Angles(-math.pi / 2, 0, 0),
		style.glow,
		amount(20, scale),
		25,
		55
	)
end

-- Whoever holds `handle`.
local function wielder(handle: BasePart): Model?
	local at: Instance? = handle
	while at and at ~= workspace do
		if at:IsA("Model") and at:FindFirstChildOfClass("Humanoid") then
			return at
		end
		at = at.Parent
	end
	return nil
end

-- `count` tongues of fire run round the wielder from `radius` studs away, closing in and up, into the blade.
local function gather(
	root: BasePart,
	handle: BasePart,
	color: Color3,
	seconds: number,
	radius: number,
	count: number,
	scale: number
)
	local units: { Kit.Unit } = {}
	for _ = 1, count do
		table.insert(units, Kit.stream(Spirits.FLAME, root.CFrame, color, 0.42, 46 * scale))
	end
	local t = 0
	local step: RBXScriptConnection
	step = RunService.RenderStepped:Connect(function(dt)
		t += dt
		local k = t / seconds
		if k >= 1 or not (root.Parent and handle.Parent) then
			step:Disconnect()
			for _, unit in units do
				Kit.finish(unit)
			end
			return
		end
		local into = math.clamp((k - 0.7) / 0.3, 0, 1) ^ 2
		for i, unit in units do
			local turn = i / count * math.pi * 2 + k * math.pi * 3
			local far = radius * (1 - 0.45 * k)
			local at = root.Position + Vector3.new(math.cos(turn) * far, -2.6 + 2.8 * k, math.sin(turn) * far)
			unit.attachment.WorldCFrame = CFrame.new(at:Lerp(handle.Position, into))
		end
	end)
end

-- Stones break out of the ground round the wielder, hang there turning, and are thrown outward after `seconds`.
local function lift(id: string, root: BasePart, seconds: number, count: number)
	local floor = Kit.floor(root.Position)
	if not floor then
		return
	end
	type Stone = { rock: MeshPart, turn: number, far: number, tall: number, spin: Vector3, late: number, size: Vector3 }
	local stones: { Stone } = {}
	for i = 1, count do
		local rock = Spirits.stone(id)
		if not rock then
			break
		end
		local big = 0.5 + math.random() ^ 2 * 1.3
		rock.Color = floor.color:Lerp(Color3.new(1, 1, 1), 0.15 + math.random() * 0.2)
		rock.Parent = Kit.folder()
		table.insert(stones, {
			rock = rock,
			turn = i / count * math.pi * 2 + math.random() * 0.4,
			far = 5 + math.random() * 3.5,
			tall = 0.8 + math.random() * 4,
			spin = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 5,
			late = math.random() * 0.35,
			size = Vector3.new(big, big * (0.7 + math.random() * 0.5), big),
		})
	end
	local t = 0
	local step: RBXScriptConnection
	step = RunService.RenderStepped:Connect(function(dt)
		t += dt
		local out = math.max(t - seconds, 0) / 0.5
		if out >= 1 then
			step:Disconnect()
			for _, stone in stones do
				stone.rock:Destroy()
			end
			return
		end
		for _, stone in stones do
			local up = 1 - (1 - math.clamp((t - stone.late) / 0.6, 0, 1)) ^ 3
			local turn = stone.turn + t * 0.9
			local far = stone.far + 16 * (1 - (1 - out) ^ 2)
			local tall = -0.8 + stone.tall * up + 0.8 * up + math.sin(t * 5 + stone.turn * 3) * 0.15
			local spin = stone.spin * (t + out * 2)
			stone.rock.Size = stone.size * (1 - out)
			stone.rock.CFrame = CFrame.new(
				floor.position + Vector3.new(math.cos(turn) * far, tall, math.sin(turn) * far)
			) * CFrame.Angles(spin.X, spin.Y, spin.Z)
		end
	end)
end

-- A legendary drawn again: light runs up the blade and one clean arc of it opens round the hand (0.4 s).
function Powers.draw(id: string, handle: BasePart, scale: number)
	local style = WeaponStyles.DATA[id]
	if not (style and WeaponStyles.band(style.tier) == 4 and Strokes.ready(id)) then
		return
	end
	local function blade(): CFrame
		return handle.CFrame
	end
	Strokes.blade(id, blade, style.reach, 1.5, 0.12, 0.42, 0)
	arc(id, "strands", function()
		return handle.CFrame * CFrame.new(0, style.reach * 0.4, 0) * CFrame.Angles(rad(70), 0, 0)
	end, { radius = 2.4, sweep = rad(250), width = 0.35, head = 0.14, life = 0.4, delay = 0.05, grow = 0.5 })
	Kit.burst(EMBER, handle.CFrame * CFrame.new(0, style.reach * 0.5, 0), style.glow, 0.8, amount(12, scale))
	-- and round the wielder: a ring under the feet, a stroke round the body, and fire that runs in to the blade
	local char = wielder(handle)
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not (root and root:IsA("BasePart")) then
		return
	end
	local look = root.CFrame.LookVector
	groundRing(id, root.Position, look, 8, scale, 0.08)
	wear(id, function()
		return flat(root.Position - Vector3.new(0, 0.8, 0), root.CFrame.LookVector)
	end, 4.2, 0.45, 0.04)
	if id == ONI then
		local floor = Kit.floor(root.Position)
		if floor then
			Kit.mark(floor, Kit.T.crack, 11, 0.8, style.glow)
			Kit.fling(floor, amount(6, scale), 20, 0.5)
		end
		gather(root, handle, style.glow, 0.45, 5, 3, scale)
		Kit.flash(root.Position, style.glow, 18)
	end
end

-- A legendary drawn for the first time (1.5 s): the cut opens a beat late and light gathers into the hand, a line
-- of dawn runs up the blade, the crow's wings open out of it, and as they fold back into the steel the light breaks out.
-- The demon cutter waits at the hip while red light leaks out of it, and is drawn in one cut. The feathered serpent climbs its staff.
-- The staff of the Monkey King grows up to the clouds and is small again. Two dragons leave the twin swords and return.
-- The axe of the giant is born in the egg instead: it closes round the blade, and cracks into sky and ground.
local WINGS, SNAP = 0.6, 1.35 -- seconds

-- Light that leaks from the mouth of a scabbard, more and more of it, for `seconds`.
local function leak(handle: BasePart, color: Color3, seconds: number, scale: number)
	local sparks = Kit.stream(EMBER, handle.CFrame, color, 0.6, 30 * scale)
	local smoke = Kit.stream(WISP, handle.CFrame, color, 0.5, 9 * scale)
	local light = Instance.new("PointLight")
	light.Color, light.Shadows, light.Range = color, false, 9
	light.Parent = handle
	local began = os.clock()
	while os.clock() - began < seconds and handle.Parent do
		local k = (os.clock() - began) / seconds
		light.Brightness = 6 * k * k * (0.8 + 0.2 * math.sin(k * 60))
		sparks.attachment.WorldCFrame = handle.CFrame
		smoke.attachment.WorldCFrame = handle.CFrame
		sparks.rate = (8 + 50 * k * k) * scale
		task.wait()
	end
	light:Destroy()
	Kit.finish(sparks)
	Kit.finish(smoke)
end
local function summon(char: Model, root: BasePart, id: string, handle: BasePart, scale: number)
	local style = WeaponStyles.DATA[id]
	local function middle(): CFrame
		return handle.CFrame * CFrame.new(0, style.reach * 0.55, 0)
	end
	Cinema.lens(char, 6, WINGS, 9)
	for i = 0, 3 do -- threads of light closing in on the blade
		arc(id, "strands", middle, {
			radius = 8,
			sweep = rad(260),
			width = 0.45,
			head = 0.2,
			life = 0.5,
			delay = i * 0.08,
			tilt = CFrame.Angles(rad(60 + i * 40), rad(i * 50), 0),
			grow = -0.85,
		})
	end
	Strokes.blade(id, function()
		return handle.CFrame
	end, style.reach, 3.2, 0.2, SNAP - WINGS + 0.25, WINGS - 0.12)
	if id == CROW then
		Strokes.fly(id, function()
			local at = middle()
			return at.Position, at.UpVector
		end, { span = 19, life = SNAP - WINGS + 0.2, delay = WINGS, beats = 0.9, unfold = 0.22, fold = 0.35 })
	elseif id == ONI then
		-- the ground splits and stones hang in the air; the demon king rises before the wielder and roars; the draw takes
		-- his head, and his fire runs round the wielder into the blade
		local look = flat(root.Position, root.CFrame.LookVector).RightVector -- the first side of a flat circle
		local face = root.Position + look * 13
		task.spawn(leak, handle, style.glow, SNAP, scale)
		Spirits.behead(id, Kit.ground(face), look, 4.2, SNAP, style.glow, scale)
		sever(id, face + Vector3.new(0, 1.6, 0), look, 9, SNAP - 0.05, 0.1, scale)
		lift(id, root, SNAP, amount(14, scale))
		gather(root, handle, style.glow, SNAP - 0.05, 7.5, 4, scale)
		for i = 0, 2 do
			wear(id, function()
				return flat(root.Position + Vector3.new(0, i * 0.8 - 2, 0), root.CFrame.LookVector)
			end, 5.5 - i * 0.6, 0.6, 0.25 + i * 0.3)
		end
		local floor = Kit.floor(root.Position)
		if floor then
			Kit.mark(floor, Kit.T.crack, 15, SNAP + 0.8, style.glow)
		end
		Feel.shake(0.25, root.Position, 60)
		task.delay(SNAP, function()
			if not root.Parent then
				return
			end
			local under = Kit.floor(root.Position)
			if under then
				Kit.mark(under, Kit.T.crack, 26, 2.2, style.glow)
			end
			groundRing(id, root.Position, look, 20, scale, 0.1)
			Kit.flash(root.Position, style.glow, 40)
			Feel.shake(0.6, root.Position, 80)
			gather(root, handle, style.glow, 0.6, 9, 5, scale)
		end)
	elseif id == TWINS then
		circling(id, function() -- one dragon out of each sword, round the hands and back into the steel
			return flat(root.Position + root.CFrame.LookVector * 2.5, root.CFrame.LookVector)
		end, 5, 2, SNAP - WINGS + 0.1, WINGS - 0.2)
	elseif id == MONKEY then
		task.delay(WINGS, function() -- it grows out of the hand up to the clouds, and is small again
			local at = handle.CFrame
			Strokes.lance(id, at.Position - at.UpVector * 3, at.UpVector, 24, 4, 0.22, 0.75, 1)
		end)
		for i = 0, 1 do -- his cloud
			wear(id, function()
				return flat(Kit.ground(root.Position) + Vector3.new(0, 0.8 + i * 0.7, 0), root.CFrame.LookVector)
			end, 5 - i * 1.4, 0.9, WINGS - 0.3 + i * 0.14)
		end
	elseif id == SNAKE then
		for i = 0, 2 do -- the serpent climbs the staff
			Strokes.skin(id, function()
				return middle() * CFrame.new(0, i * 1.7 - 2.4, 0) * CFrame.Angles(rad(12), i * 2.1, 0)
			end, {
				radius = 3.6 - i * 0.5,
				sweep = rad(290),
				head = 0.24,
				life = 0.8,
				delay = WINGS - 0.25 + i * 0.16,
				grow = -0.1,
			})
		end
	else
		shell(id, middle, 5, 5, WINGS - 0.1, SNAP - WINGS)
		part(id, root.Position + root.CFrame.LookVector * 2, root.CFrame.LookVector, 9, SNAP, scale)
	end
	task.delay(WINGS, function()
		Kit.flash(handle.Position, style.glow, 26)
		Kit.burst(EMBER, middle(), style.glow, 1.4, amount(34, scale))
	end)
	task.delay(SNAP, function()
		if not handle.Parent then
			return
		end
		Cinema.lines(char, style.glow, 0.35)
		burst(id, middle().Position, nil, 6, 0.4, 0)
		groundRing(id, root.Position, root.CFrame.LookVector, 12, scale, 0)
		Kit.burst(EMBER, middle(), style.glow, 1, amount(26, scale))
	end)
end

local REVEAL_WAIT = 3 -- seconds the painted strokes may take before the reveal goes on without them

-- A weapon seen for the first time, held by `handle`: its light climbs the wielder and its myth runs once round them.
function Powers.reveal(char: Model, id: string, handle: BasePart, scale: number, began: () -> ())
	task.spawn(function()
		local style = WeaponStyles.DATA[id]
		local waited = 0
		while not (Strokes.ready(id) and Spirits.ready(id)) and waited < REVEAL_WAIT do
			waited += task.wait(0.1)
		end
		local root = char:FindFirstChild("HumanoidRootPart")
		if not (char.Parent and handle.Parent and root and root:IsA("BasePart")) then
			return
		end
		began()
		if WeaponStyles.band(style.tier) == 4 then
			summon(char, root, id, handle, scale)
			return
		end
		local band = WeaponStyles.band(style.tier)
		wear(id, function()
			return flat(root.Position + Vector3.new(0, 0.3, 0), root.CFrame.LookVector)
		end, 3.6 + band * 0.5, 0.9, 0, 0.2)
		if band >= 2 then
			Strokes.blade(id, function()
				return handle.CFrame
			end, style.reach, 1 + band * 0.3, 0.16, 0.6, 0.1)
		end
		burst(id, handle.Position, nil, 1.6 + band * 0.7, 0.45, 0.25)
		Kit.flash(root.Position, style.glow, 8 + band * 2)
		Kit.burst(EMBER, CFrame.new(root.Position), style.glow, 1, amount(8 * band, scale))
	end)
end

return Powers
