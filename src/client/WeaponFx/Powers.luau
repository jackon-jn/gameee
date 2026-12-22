--!strict
-- What the powers of the recipe-tree weapons look like (Shared.WeaponPowers): the burst that goes off every few hits,
-- its bolts and links, the finisher of a legendary, and the moment a weapon is first drawn. Painted strokes when they
-- are ready, plain rings of light when not. Timings match Server.Systems.Combat.Powers.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local WeaponPowers = require(ReplicatedStorage.Shared.WeaponPowers)
local WeaponStyles = require(ReplicatedStorage.Shared.WeaponStyles)

local Kit = require(script.Parent.Parent.FireballFx.Kit)
local Feel = require(script.Parent.Parent.Feel)
local Cinema = require(script.Parent.Cinema)
local Strokes = require(script.Parent.Strokes)

local Powers = {}

local arc, stab, burst, amount = Strokes.arc, Strokes.stab, Strokes.burst, Strokes.amount
local EMBER, WISP = Strokes.EMBER, Strokes.WISP
local rad = math.rad

local WAVE_SPEED = 50 -- studs per second
local PULL_TIME = 0.35 -- seconds until a pull strikes
local CUTS_BREAK = 0.9 -- seconds the cuts hang in the air until they break (server: CUTS_BREAK)
local LEGEND = "samjogo"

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

-- The creatures of the myths ------------------------------------------------------------------------------------------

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

-- What a weapon calls on top of its burst (Beasts.OF).
local MYTH: { [string]: (string, WeaponPowers.Burst, Vector3, Vector3, number) -> () } = {}

-- The bird flies out with the wave, wing beside wing.
local function withWave(span: number)
	return function(id: string, power: WeaponPowers.Burst, at: Vector3, look: Vector3, scale: number)
		local far = at + look * (power.radius + 4)
		local over = at + look * power.radius * 0.5 + Vector3.new(0, 5, 0) -- above the wave and the foe
		flyBird(id, at + look * 3 + Vector3.new(0, 1, 0), over, far + Vector3.new(0, 11, 0), scale, {
			span = span,
			life = 1.2,
			beats = 2,
			unfold = 0.22,
			grow = 0.25,
		})
	end
end
MYTH.firebird = withWave(14)
MYTH.simurgh = withWave(18)
MYTH.tengu = withWave(18)

-- The lightning bird opens its wings over the field, and its strikes fall from them.
function MYTH.impundulu(id, _, at, look, scale)
	local over = at + look * 9 + Vector3.new(0, 7, 0)
	flyBird(id, over - Vector3.new(0, 7, 0), over, over + Vector3.new(0, 3, 0), scale, {
		span = 19,
		life = 1.3,
		beats = 1.5,
		unfold = 0.3,
		grow = 0.15,
	})
end

-- The moon eater runs once round its prey and closes on it.
function MYTH.bakunawa(id, power, at, look, scale)
	local center = at + look * 4
	local frame = flat(center + Vector3.new(0, 0.8, 0), look)
	Strokes.coil(id, frame, power.radius * 0.95, 3.2, 1.25, 6.5, 1.15, 0)
	-- then it leaps out of the ground across the whole view, over the prey, and dives back in
	local side = look:Cross(Vector3.yAxis)
	Strokes.swim(id, function(u)
		local high = math.sin(math.clamp(u, -0.2, 1.2) * math.pi) * 14 - 2
		return at + look * 9 + side * (u - 0.5) * 24 + Vector3.new(0, high, 0)
	end, 0.8, 7.5, 1.25, PULL_TIME)
	for i = -1, 1, 2 do
		Kit.burst(EMBER, CFrame.new(at + look * 9 + side * 11 * i), WeaponStyles.DATA[id].glow, 2, amount(14, scale))
	end
end

function MYTH.keris(id, power, at, look)
	local frame = flat(at + look * 4 + Vector3.new(0, 0.6, 0), look)
	Strokes.coil(id, frame, power.radius * 0.85, 2.6, 1.1, 4.6, 0.95, 0)
end

-- Stands a sign up `ahead` studs in front and `high` over the feet, facing the eye behind the wielder.
local function stand(id: string, at: Vector3, look: Vector3, ahead: number, high: number, f: Strokes.Sign)
	Strokes.sign(id, CFrame.lookAlong(at + look * ahead + Vector3.new(0, high, 0), look), f)
end

function MYTH.anansi(id, power, at, look)
	local center = Kit.ground(at + look * 4) + Vector3.new(0, 0.7, 0)
	Strokes.sign(id, flat(center, look), { radius = power.radius, life = 0.7, spin = 0.5 })
	stand(id, at, look, 7, 1, { radius = power.radius * 0.6, life = 0.7, delay = 0.05, spin = 0.5 })
end

-- The bronze giant looks up out of the ground he shook.
function MYTH.talos(id, _, at, look)
	stand(id, at, look, 9, 0, { radius = 5, life = 0.9, rise = 5 })
end

-- The caught sun is hauled down out of the sky.
function MYTH.maui(id, _, at, look)
	stand(id, at, look, 12, 13, { radius = 6, life = 1, rise = -8, spin = -2.5 })
end

function MYTH.sickle(id, _, at, look)
	stand(id, at, look, 10, 0, { radius = 6.5, life = 1.1, rise = 4 })
end

-- The pike breaks out of the river it brings.
function MYTH.pike(id, power, at, look)
	local side = look:Cross(Vector3.yAxis)
	Strokes.swim(id, function(u)
		local high = math.sin(math.clamp(u, -0.2, 1.2) * math.pi) * 8 - 1.5
		return at + look * (5 + u * power.radius * 0.35) + side * (u - 0.5) * 20 + Vector3.new(0, high, 0)
	end, 0.5, 14, 1.1, 0, 0.035)
end

-- Two drums, struck one after the other.
function MYTH.leigong(id, _, at, look)
	local side = look:Cross(Vector3.yAxis)
	for i = -1, 1, 2 do
		stand(id, at + side * 6 * i, look, 9, 5, {
			radius = 4.6,
			life = 0.8,
			delay = if i < 0 then 0 else 0.18,
			spin = 1.6 * i,
			swell = 0.25,
		})
	end
end

-- The boat of the sun sails on ahead with the wave.
function MYTH.barque(id, _, at, look)
	stand(id, at, look, 12, 4, { radius = 10, life = 1.4, delay = 0.1, rise = 5, swell = 0.15 })
end

function MYTH.ygg(id, _, at, look)
	stand(id, at, look, 11, 0, { radius = 9, life = 1.5, rise = 7 })
end

function MYTH.caladbolg(id, power, at, look)
	stand(id, at, look, power.radius * 0.4, 3, { radius = 13, life = 1.3, rise = 2, swell = 0.2 })
end

-- The seer's wheel turns on the ground and opens before her.
function MYTH.volva(id, _, at, look)
	local floor = Kit.ground(at) + Vector3.new(0, 0.7, 0)
	Strokes.sign(id, flat(floor, look), { radius = 9, life = 1.2, spin = 1.2 })
	stand(id, at, look, 9, 6, { radius = 5, life = 1.1, delay = 0.1, spin = -1.2 })
end

-- The goddess steps out and it is morning.
function MYTH.cave(id, _, at, look)
	stand(id, at, look, 14, 0, { radius = 9, life = 1.5, rise = 8, spin = 0.8, swell = 0.1 })
end

-- Both guardians roar, one on each side.
function MYTH.hfist(id, _, at, look)
	local side = look:Cross(Vector3.yAxis)
	for i = -1, 1, 2 do
		local spot = at + side * 7 * i
		stand(id, spot, look, 10, 3, { radius = 5.5, life = 1.2, rise = 2.5, swell = 0.35 })
	end
end

-- The fire giant rises behind the wall of fire.
function MYTH.surtr(id, _, at, look)
	stand(id, at, look, 18, 0, { radius = 13, life = 1.6, rise = 10, swell = 0.1 })
end

-- Bats, moths and suns dive on the foe one by one.
local DIVE: { [string]: number } = { xibalba = 8, butterfly = 6.5, houyi = 7.5 } -- wingspan
local function dive(id: string, at: Vector3, index: number)
	local turn = 2.4 * index
	local from = at + Vector3.new(math.cos(turn) * 9, 11, math.sin(turn) * 9)
	local bend = at + Vector3.new(math.cos(turn + 1.4) * 7, 6, math.sin(turn + 1.4) * 7)
	local away = at + Vector3.new(math.cos(turn + 3) * 9, 8, math.sin(turn + 3) * 9)
	Strokes.fly(id, function(k)
		if k > 0.45 then -- through the foe and up again
			local s = (k - 0.45) / 0.55
			return at:Lerp(away, s) - Vector3.new(0, s * (1 - s) * 8, 0), (away - at).Unit + Vector3.yAxis
		end
		local s = (k / 0.45) ^ 1.5
		local spot = from:Lerp(bend, s):Lerp(bend:Lerp(at, s), s)
		return spot, (bend - from):Lerp(at - bend, s).Unit + Vector3.new(0, 0.9, 0)
	end, { span = DIVE[id], life = 0.8, beats = 4, unfold = 0.1 })
end

local SHOW: { [string]: (string, WeaponPowers.Burst, Vector3, Vector3, number) -> () } = {}

function SHOW.ring(id, power, at, look, scale)
	groundRing(id, at, look, power.radius, scale, 0)
	burst(id, at, nil, power.radius * 0.55, 0.4, 0)
	if power.heal then
		for i = 1, 3 do -- light climbs round the one it heals
			local frame = flat(at + Vector3.new(0, i * 1.5 - 3, 0), look)
			arc(id, "body", function()
				return frame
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
		if band >= 2 then
			crescent("body", banked(-24), size * 1.1, 0.04)
			crescent("strands", banked(18), size * 1.4, 0.06)
		end
		if band >= 3 then
			crescent("body", flat(start, look), size * 1.3, 0.09)
			crescent("strands", banked(-24), size * 1.35, 0.1)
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

-- The strikes come as "Bolt" and "Link"; this only opens the sky over the wielder.
function SHOW.rain(id, _, at, look, scale)
	local style = WeaponStyles.DATA[id]
	local over = flat(at + Vector3.new(0, 5, 0), look)
	for i = 0, 1 do
		arc(id, "strands", function()
			return over
		end, {
			radius = 4.5 + i * 1.5,
			sweep = rad(330),
			width = 0.4,
			head = 0.2,
			life = 0.7,
			delay = i * 0.08,
			tilt = CFrame.Angles(0, 0, i * math.pi),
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

-- The world holds its breath: cuts too fast to follow cross the whole field one after another and hang there (three of
-- them land as "Bolt"). Then they all break at once.
local CUTS = 13
function SHOW.cuts(id, power, at, look, scale)
	local style = WeaponStyles.DATA[id]
	local side = look:Cross(Vector3.yAxis)
	local center = at + look * 9 + Vector3.new(0, 1.5, 0)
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
	-- dawn: the sun crow rises through the breaking cuts and opens its wings over the field
	local rise = at + look * 13
	flyBird(
		id,
		rise - Vector3.new(0, 3, 0),
		rise + Vector3.new(0, 7, 0),
		rise + look * 9 + Vector3.new(0, 15, 0),
		scale,
		{
			span = 27,
			life = 1.7,
			delay = CUTS_BREAK - 0.02,
			beats = 1.1,
			unfold = 0.22,
			grow = 0.3,
		}
	)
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

local function bolt(id: string, at: Vector3, index: number, scale: number)
	local style = WeaponStyles.DATA[id]
	local band = WeaponStyles.band(style.tier)
	local lean = if style.pattern == "bolt" then 3 else 9 -- lightning drops straight, the rest slants in
	local turn = rad(137.5 * index)
	local from = at + Vector3.new(math.cos(turn) * lean, 20, math.sin(turn) * lean)
	local way = at - from
	if not Strokes.ready(id) then
		local trail = Kit.trail(from, style.glow, 1.2, 0.25)
		TweenService:Create(trail, TweenInfo.new(0.1), { Position = at }):Play()
		task.delay(0.12, Kit.dropTrail, trail)
	elseif id == LEGEND then
		-- three talons rake the foe
		local rake = Vector3.new(math.cos(turn) * 0.7, -1.2, math.sin(turn) * 0.7).Unit
		local apart = rake:Cross(workspace.CurrentCamera.CFrame.LookVector)
		apart = if apart.Magnitude > 1e-3 then apart.Unit else Vector3.xAxis
		for i = -1, 1 do
			local long = if i == 0 then 21 else 16
			stab(id, at + apart * i * 2 - rake * long * 0.6, rake, long, 1.9, 0.07, 0.36, 0.03 * (i + 1))
		end
	elseif DIVE[id] then
		dive(id, at, index)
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
	if not data then
		return
	elseif kind == "Bolt" then
		bolt(id, a, b.Y, scale)
	elseif kind == "Link" then
		link(id, a, b, scale)
	elseif kind == "Burst" then
		local look = Vector3.new(b.X, 0, b.Z)
		look = if look.Magnitude > 1e-3 then look.Unit else Vector3.zAxis
		SHOW[data.burst.kind](id, data.burst, a, look, scale)
		if MYTH[id] and Strokes.ready(id) then
			MYTH[id](id, data.burst, a, look, scale)
		end
		local band = WeaponStyles.band(WeaponStyles.DATA[id].tier)
		if band == 4 then
			if data.burst.kind == "cuts" then
				Cinema.hush(caster, CUTS_BREAK)
				Cinema.lens(caster, 9, CUTS_BREAK, 13)
				task.delay(CUTS_BREAK, function()
					Cinema.impact(caster)
					Cinema.lines(caster, WeaponStyles.DATA[id].glow, 0.45)
				end)
			else
				Cinema.flash(caster, WeaponStyles.DATA[id].glow, 1)
			end
		end
	end
end

-- The last blow of a legendary's combo: a tall crescent leaves the blade, and the sun crow flies with it.
function Powers.finisher(char: Model, root: BasePart, id: string, scale: number)
	if id ~= LEGEND then
		return
	end
	local style = WeaponStyles.DATA[id]
	local look = root.CFrame.LookVector
	local from = root.Position + look * 4 + Vector3.new(0, 1, 0)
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
	-- the sun crow leaves the blade with it
	flyBird(id, from, from + look * 16, from + look * 30 + Vector3.new(0, 13, 0), scale, {
		span = 15,
		life = 1.15,
		delay = 0.06,
		beats = 2,
		unfold = 0.2,
		grow = 0.35,
	})
	Kit.shoot(
		EMBER,
		CFrame.lookAt(from, from + look) * CFrame.Angles(-math.pi / 2, 0, 0),
		style.glow,
		amount(20, scale),
		25,
		55
	)
	task.delay(0.05, function()
		Cinema.impact(char)
		Cinema.lines(char, style.glow, 0.35)
		Cinema.lens(char, 0, 0.01, 8)
	end)
end

local REVEAL_WAIT = 3 -- seconds the painted strokes may take before the reveal goes on without them

-- A weapon seen for the first time: rings of its light climb the wielder and break open overhead.
function Powers.reveal(char: Model, id: string, scale: number)
	task.spawn(function()
		local style = WeaponStyles.DATA[id]
		local waited = 0
		while not Strokes.ready(id) and waited < REVEAL_WAIT do
			waited += task.wait(0.1)
		end
		local root = char:FindFirstChild("HumanoidRootPart")
		if not (char.Parent and root and root:IsA("BasePart")) then
			return
		end
		local band = WeaponStyles.band(style.tier)
		for i = 1, band do
			arc(id, "body", function()
				return flat(root.Position + Vector3.new(0, i * 1.7 - 3.4, 0), root.CFrame.LookVector)
			end, {
				radius = 3 + band * 0.3,
				sweep = rad(270),
				width = 0.24,
				head = 0.26,
				life = 0.7,
				delay = 0.09 * (i - 1),
				tilt = CFrame.Angles(0, 0, i * 2.4),
			})
		end
		local top = root.Position + Vector3.new(0, 4.5, 0)
		burst(id, top, nil, 2.5 + band, 0.5, 0.09 * band + 0.1)
		Kit.flash(root.Position, style.glow, 10 + band * 3)
		Kit.burst(EMBER, CFrame.new(root.Position), style.glow, 1, amount(8 * band, scale))
		if id == LEGEND then
			-- one cut from the ground to the sky, and the field answers
			local foot = root.Position - Vector3.new(0, 3, 0) + root.CFrame.LookVector * 3
			stab(id, foot, Vector3.yAxis, 42, 3.4, 0.12, 0.7, 0.45)
			flyBird(id, foot, foot + Vector3.new(0, 9, 0), foot + Vector3.new(0, 20, 0), scale, {
				span = 17,
				life = 1.6,
				delay = 0.55,
				beats = 1.3,
				unfold = 0.25,
				grow = 0.2,
			})
			groundRing(id, root.Position, root.CFrame.LookVector, 14, scale, 0.5)
			task.delay(0.5, function()
				Cinema.lines(char, style.glow, 0.4)
				Cinema.lens(char, 0, 0.01, 7)
			end)
		end
	end)
end

return Powers
