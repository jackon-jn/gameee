--!strict
-- What a look falls back to when an ability draws nothing of its own: one drawing per shape (cast, hit, burst, zone...),
-- told apart per type by FLAVOR (particles, marks, line texture, small pictures, material) and the type's colours.
-- Type files (Looks/<Type>) draw the signature moments and may call these for the rest: Default.burst(fx).
local Paint = require(script.Parent.Paint)

type Fx = Paint.Fx
type Flavor = {
	puff: string, -- sparks of a blow
	soft: string, -- what hangs in the air after it
	mark: string, -- on the ground (Art.MARK)
	strip: string, -- texture of lines and trails (Art.STRIP)
	bits: string?, -- small pictures that tumble
	bitColor: string?, -- palette entry for them
	material: Enum.Material,
	clear: number, -- see-through share of solid pieces
	rise: number, -- 1: its particles climb, -1: they fall
}

local function flavor(
	puff: string,
	soft: string,
	mark: string,
	strip: string,
	bits: string?,
	material: Enum.Material,
	clear: number,
	rise: number,
	bitColor: string?
): Flavor
	return {
		puff = puff,
		soft = soft,
		mark = mark,
		strip = strip,
		bits = bits,
		bitColor = bitColor,
		material = material,
		clear = clear,
		rise = rise,
	}
end

local M = Enum.Material
local FLAVOR: { [string]: Flavor } = {
	Fire = flavor("ember", "smoke", "scorch", "flame", "ember", M.CrackedLava, 0, 1),
	Water = flavor("drop", "mist", "ripple", "water", "bubble", M.Glass, 0.4, -1),
	Ice = flavor("star", "mist", "frost", "ray", "snow", M.Glacier, 0.15, -1),
	Lightning = flavor("streak", "mote", "scorch", "lightning", "spark", M.Neon, 0.2, 1),
	Wind = flavor("mote", "mist", "ripple", "wind", "leaf", M.Glass, 0.7, 1),
	Earth = flavor("dust", "dust", "crack", "ray", nil, M.Slate, 0, -1),
	Nature = flavor("mote", "mote", "flowers", "vine", "petal", M.Grass, 0, 1, "accent"),
	Light = flavor("star", "halo", "runes", "ray", "star", M.Neon, 0.35, 1),
	Shadow = flavor("mote", "smoke", "shadow", "smoke", "feather", M.SmoothPlastic, 0.15, 1, "deep"),
	Time = flavor("mote", "halo", "runes", "energy", "cog", M.Metal, 0.1, 1),
	Space = flavor("star", "halo", "stars", "energy", "star", M.SmoothPlastic, 0.2, -1),
	Stars = flavor("star", "mote", "stars", "stars", "star", M.Neon, 0.3, -1, "accent"),
	Spirit = flavor("mote", "mist", "runes", "smoke", "ghost", M.ForceField, 0.3, 1),
	Blood = flavor("drop", "mote", "ripple", "ribbon", "petal", M.Glass, 0.25, -1),
	Sound = flavor("streak", "mote", "ripple", "sound", "note", M.SmoothPlastic, 0.2, 1, "accent"),
	Illusion = flavor("mote", "mist", "flowers", "ribbon", "butterfly", M.ForceField, 0.3, 1, "accent"),
	Mirrors = flavor("star", "halo", "frost", "ray", "shard", M.Glass, 0.25, -1, "core"),
	Ink = flavor("drop", "smoke", "ink", "ink", "page", M.SmoothPlastic, 0.05, -1, "core"),
	Threads = flavor("streak", "mote", "runes", "thread", "knot", M.Fabric, 0, 1),
	Metal = flavor("streak", "dust", "crack", "chain", "shard", M.Metal, 0, -1),
	Poison = flavor("mote", "smoke", "poison", "smoke", "bubble", M.Glass, 0.3, 1, "accent"),
}

local Default = {}

-- The flavour of the type a look belongs to. For type files that want to stay in style.
local function of(fx: Fx): Flavor
	return FLAVOR[fx.kind] or FLAVOR.Light
end
Default.of = of

local UP = Vector3.yAxis

local function bits(fx: Fx, at: Vector3, amount: number, speed: number?, area: number?)
	local style = of(fx)
	if style.bits then
		fx:flutter(style.bits, {
			at = at,
			amount = amount,
			speed = speed or 12,
			area = area or 0.5,
			up = if style.rise > 0 then 9 else 5,
			fall = if style.rise > 0 then 4 else 16,
			color = (fx.c :: any)[style.bitColor or "accent"],
		})
	end
end
Default.bits = bits

local function heart(fx: Fx): Vector3
	return Paint.where(fx.target or fx.caster) or fx.at
end

-- The caster ------------------------------------------------------------------------------------------------------------

-- The hand lights, a small circle opens toward the aim, dust or drops leave the feet.
function Default.cast(fx: Fx)
	local style = of(fx)
	local hand = fx:hand()
	fx:sigil({ at = hand + fx.dir * 1.6, dir = fx.dir, size = 4.2, time = 0.4, spin = 160, alpha = 0.2 })
	fx:puff("glow", { at = hand, amount = 1, scale = 0.9 })
	fx:puff(style.puff, { at = hand, amount = 6, scale = 0.7, dir = fx.dir })
	fx:ribbon(function(k)
		local a = k * 5
		return hand + Vector3.new(math.cos(a) * 1.4, math.sin(a) * 0.9 - 0.4 + k, math.sin(a) * 1.4)
	end, { time = 0.24, width = 0.4, life = 0.18, strip = style.strip })
	fx:voice("cast")
end

-- Power drawn in while the key is held; the core in the hand grows.
function Default.charge(fx: Fx)
	local style = of(fx)
	fx:sigil({ on = fx.caster, offset = Vector3.new(0, -2.8, 0), size = 9, spin = 50 })
	fx:stream("mote", { on = fx.caster, rate = 22, area = 5, inward = true, height = 5 })
	fx:stream(style.puff, { on = fx.caster, rate = 10, area = 1 })
	fx:light({ on = fx.caster, range = 12 })
	fx:hum(nil, 0.8)
end

function Default.release(fx: Fx)
	Default.cast(fx)
	fx:ring({ at = fx:hand(), dir = fx.dir, from = 0.4, to = 3.4, time = 0.22, color = fx.c.core })
end

function Default.again(fx: Fx)
	fx:puff("glow", { at = fx:hand(), amount = 1 })
	fx:ring({ at = fx:hand(), from = 2.4, to = 0.3, time = 0.18 })
	fx:voice("cast", { pitch = 1.08 })
end

-- Blows -----------------------------------------------------------------------------------------------------------------

function Default.hit(fx: Fx)
	local damage = fx.data.damage or 10
	local from = fx.data.from
	local dir = if typeof(from) == "Vector3" and (fx.at - from).Magnitude > 0.5 then (fx.at - from).Unit else nil
	fx:strike({ size = if damage >= 26 then 2 else 1, dir = dir, puff = of(fx).puff })
	if damage >= 14 then
		bits(fx, fx.at, 4, 14)
	end
end

function Default.heal(fx: Fx)
	local at = heart(fx)
	fx:puff("mote", { at = at, amount = 12, area = 2, color = fx.c.accent, speed = { 2, 5 } })
	fx:ring({ at = at - UP * 2.6, from = 0.5, to = 3.2, time = 0.45, drift = UP * 6, color = fx.c.core, thick = 0.15 })
	fx:puff("glow", { at = at, amount = 1, scale = 1.2 })
	fx:sound("heal", { at = at, volume = 0.8 })
end

function Default.mend(fx: Fx)
	local on = fx.target or fx.caster
	fx:aura({ target = on, time = fx.time, color = fx.c.accent, fill = 0.9, line = 0.5 })
	fx:stream("mote", { on = on, rate = 9, time = fx.time, area = 2, height = 1, color = fx.c.accent })
	fx:sound("heal", { volume = 0.6 })
end

-- Shapes ----------------------------------------------------------------------------------------------------------------

function Default.burst(fx: Fx)
	local style, r = of(fx), fx.radius
	local big = r >= 9
	local ground = Paint.ground(fx.at)
	fx:puff("glow", { amount = 1, scale = r * 0.35, color = fx.c.core })
	fx:ball({ from = r * 0.2, to = r * 0.7, time = 0.16, color = fx.c.core })
	fx:puff("streak", { amount = 10 + r, scale = 0.7 + r * 0.06, color = fx.c.accent })
	fx:puff(style.puff, { amount = 12 + r * 2, scale = 0.8 + r * 0.06 })
	fx:ring({ at = ground + UP * 0.4, from = r * 0.25, to = r * 1.15, time = 0.34, color = fx.c.main })
	fx:after(0.05, function()
		fx:ring({ at = ground + UP * 0.8, from = r * 0.2, to = r * 0.85, time = 0.3, color = fx.c.core, thick = 0.2 })
		fx:puff(style.soft, { amount = 5 + r * 0.5, scale = 0.7 + r * 0.08, area = r * 0.5, color = fx.c.deep })
	end)
	if (fx.at - ground).Magnitude < 8 then
		fx:mark(style.mark, { at = ground, size = r * 2, time = 2.2 })
	end
	bits(fx, fx.at, if big then 12 else 6, r * 2.4)
	fx:shake(if big then 0.32 else 0.18, fx.at)
	fx:voice(if big then "big" else "hit")
	if big then
		fx:light({ range = 26 })
	end
end

function Default.cone(fx: Fx)
	local style, r = of(fx), fx.radius
	local arc = math.deg(math.acos(math.clamp(fx.data.angle or 0.5, -1, 1))) * 2
	if (fx.data.angle or 0) > 1 then
		arc = fx.data.angle
	end
	for i, share in { 0.45, 0.75, 1 } do
		fx:after((i - 1) * 0.045, function()
			fx:slash({
				radius = r * share,
				arc = math.clamp(arc, 40, 170),
				tilt = (i - 2) * 9,
				back = i == 2,
				width = r * 0.14,
				strip = style.strip,
				color = if i == 3 then fx.c.accent else fx.c.main,
			})
		end)
	end
	fx:puff(style.puff, { amount = 22, dir = fx.dir, spread = arc * 0.4, scale = 0.7 + r * 0.05 })
	fx:puff(style.soft, { amount = 7, dir = fx.dir, spread = arc * 0.35, scale = 1, color = fx.c.deep })
	fx:shake(0.14, fx.at)
	fx:voice("hit")
end

function Default.line(fx: Fx)
	local style = of(fx)
	local from: Vector3 = if typeof(fx.data.from) == "Vector3" then fx.data.from else fx.at
	local to, width = fx.to, math.max(fx.radius, 1)
	fx:beam(from, to, { width = width * 1.6, time = 0.32, strip = style.strip, grow = 0.05, flow = 4 })
	fx:puff("glow", { at = from, amount = 1, scale = 1 + width * 0.3 })
	local steps = math.clamp(math.floor((to - from).Magnitude / 6), 2, 9)
	for i = 1, steps do
		fx:after(i * 0.018, function()
			fx:puff(style.puff, { at = from:Lerp(to, i / steps), amount = 4, scale = 0.8 })
		end)
	end
	fx:ring({ at = to, dir = fx.dir, from = 0.4, to = 2 + width, time = 0.24, color = fx.c.core })
	fx:shake(0.14, from)
	fx:voice("hit", { at = from })
end

-- What flies ------------------------------------------------------------------------------------------------------------

function Default.shot(fx: Fx)
	local style = of(fx)
	local size = fx.data.size or fx.radius
	local part = fx.part
	fx:flat("glow", { on = part, face = true, size = size * 3.2, color = fx.c.main, glow = 2.2 })
	fx:flat("glint", { on = part, face = true, size = size * 2.2, color = fx.c.core, spin = 420, glow = 2.5 })
	local last = part.Position
	fx:ribbon(function()
		last = if part.Parent then part.Position else last
		return last
	end, { time = math.min(fx.time, 6), width = size * 1.5, life = 0.24, strip = style.strip })
	fx:stream(style.puff, { rate = 26, scale = 0.6 + size * 0.15, dir = -fx.dir, spread = 25 })
	fx:light({ on = part, range = 9 })
end

function Default.turn(fx: Fx)
	fx:ring({ dir = fx.dir, from = 0.3, to = 2, time = 0.18, color = fx.c.core, thick = 0.15 })
	fx:puff("star", { amount = 4 })
end

function Default.shotEnd(fx: Fx)
	local style = of(fx)
	fx:puff("glow", { amount = 1, scale = 1.1, color = fx.c.core })
	fx:puff(style.puff, { amount = 8, scale = 0.8 })
	fx:ring({ from = 0.3, to = 2.4, time = 0.2, dir = fx.dir, thick = 0.15 })
end

-- What stays ------------------------------------------------------------------------------------------------------------

function Default.zone(fx: Fx)
	local style, r = of(fx), fx.radius
	local lift = if fx.target or fx.data.host then Vector3.new(0, -2.7, 0) else Vector3.new(0, 0.15, 0)
	fx:sigil({ on = fx.part, offset = lift, size = r * 2, spin = 24, alpha = 0.25 })
	fx:ring({ from = r * 0.2, to = r, time = 0.3, color = fx.c.core })
	fx:stream(style.puff, { rate = 8 + r, area = r * 0.9, offset = CFrame.new(lift) })
	fx:stream(style.soft, { rate = 3 + r * 0.4, area = r * 0.8, color = fx.c.deep, offset = CFrame.new(lift) })
	fx:every(1, nil, function()
		if fx.alive then
			fx:ring({ from = r * 0.5, to = r, time = 0.6, thick = 0.12, alpha = { 0.7, 0.6, 1 } })
		end
	end)
	fx:hum()
	fx:onEnd(function()
		fx:ring({ from = r, to = r * 0.3, time = 0.3 })
		fx:puff(style.puff, { amount = 10, area = r * 0.8 })
	end)
end

function Default.trap(fx: Fx)
	local style, r = of(fx), math.min(fx.radius, 6)
	fx:sigil({ on = fx.part, offset = UP * 0.12, size = r * 1.6, alpha = 0.45, spin = 18 })
	fx:ring({ from = r, to = 0.5, time = fx.data.arm or 0.5, thick = 0.15 })
	fx:every(1.4, nil, function()
		if fx.alive then
			fx:puff("star", { amount = 2, area = r * 0.5 })
		end
	end)
	fx:sound("trap_set", { volume = 0.7 })
	fx:onEnd(function(how)
		if how then
			fx:puff(style.puff, { amount = 18, scale = 1.2 })
			fx:ring({ from = 0.6, to = fx.radius, time = 0.25, color = fx.c.core })
			fx:sound("trap_go")
		end
	end)
end

-- Pieces of the type's own material rise one after the other along the wall.
function Default.wall(fx: Fx)
	local style = of(fx)
	local size: Vector3 = if typeof(fx.data.size) == "Vector3" then fx.data.size else Vector3.new(10, 7, 1.5)
	local pieces = math.clamp(math.floor(size.X / 2.4), 3, 8)
	local width = size.X / pieces
	local frame = CFrame.lookAlong(fx.at, fx.dir)
	for i = 1, pieces do
		local x = (i - (pieces + 1) / 2) * width
		local tall = size.Y * (1 - 0.14 * math.abs(i - (pieces + 1) / 2) / pieces * 2 - 0.08 * (i % 2))
		fx:after(math.abs(x) * 0.012, function()
			local foot = frame * CFrame.new(x, 0, 0)
			fx:solid({
				cf = foot * CFrame.new(0, (tall - size.Y) / 2, 0) * CFrame.Angles(0, math.rad((i % 3 - 1) * 8), 0),
				size = Vector3.new(width * 1.04, tall, size.Z),
				material = style.material,
				alpha = style.clear,
				rise = 0.16,
			})
			fx:puff(style.soft, { at = foot.Position - UP * size.Y * 0.45, amount = 3, scale = 0.8, color = fx.c.deep })
		end)
	end
	fx:puff(style.puff, { amount = 14, area = size.X / 2 })
	fx:shake(0.14, fx.at)
	fx:voice("cast", { at = fx.at, pitch = 0.92 })
	fx:onEnd(function(how)
		fx:shatter({
			amount = if how == "break" then 18 else 9,
			color = fx.c.main,
			material = style.material,
			alpha = style.clear,
			area = size.X / 2,
			speed = if how == "break" then 26 else 9,
		})
		fx:sound(if how == "break" then "guard_break" else "stomp", { volume = 0.7 })
	end)
end

function Default.minion(fx: Fx)
	local style, r = of(fx), math.max(fx.radius, 2)
	fx:flat("ghost", { on = fx.part, face = true, size = r * 1.8, color = fx.c.main, bob = 0.35 })
	fx:flat("glow", { on = fx.part, face = true, size = r * 3, color = fx.c.deep, glow = 1, alpha = 0.4 })
	fx:stream(style.puff, { rate = 10, scale = 0.6 })
	fx:light({ on = fx.part, range = 10 })
	fx:ring({ from = 0.4, to = r * 1.6, time = 0.35 })
	fx:puff(style.soft, { amount = 8, scale = 1.1, color = fx.c.deep })
	fx:sound("summon", { volume = 0.8 })
	fx:onEnd(function()
		fx:puff(style.puff, { amount = 14 })
		bits(fx, fx.at, 6)
		fx:sound("vanish", { volume = 0.6 })
	end)
end

function Default.link(fx: Fx)
	local style = of(fx)
	fx:beam(fx.data.a, fx.data.b, { width = 0.7, strip = style.strip, flow = 2, sag = 0.6, wave = 0.2, taper = false })
	fx:sound("snap", { volume = 0.5 })
	fx:onEnd(function(how)
		fx:puff(style.puff, { amount = 10 })
		if how then
			fx:sound("snap")
		end
	end)
end

-- Movement --------------------------------------------------------------------------------------------------------------

function Default.dash(fx: Fx)
	local style = of(fx)
	fx:rush({ time = math.max(fx.time, 0.18), puff = style.puff })
	fx:ring({ at = fx.at, dir = fx.dir, from = 0.5, to = 3.4, time = 0.22, color = fx.c.core, thick = 0.2 })
	fx:puff(
		style.soft,
		{ at = Paint.ground(fx.at), amount = 6, dir = -fx.dir + UP * 0.4, spread = 30, color = fx.c.deep }
	)
	if fx.mine then
		fx:lines(0.18)
		fx:lens(4, 0.08)
	end
	fx:sound("dash")
end

function Default.blink(fx: Fx)
	local style = of(fx)
	local from: Vector3 = if typeof(fx.data.from) == "Vector3" then fx.data.from else fx.at
	local to: Vector3 = if typeof(fx.data.at) == "Vector3" then fx.data.at else fx.at
	fx:ghost({ at = CFrame.lookAlong(from, fx.dir), time = 0.45, drift = UP * 2 })
	fx:puff(style.soft, { at = from, amount = 8, color = fx.c.deep })
	fx:ribbon(function(k)
		return from:Lerp(to, k) + UP * math.sin(k * math.pi) * 1.2
	end, { time = 0.12, width = 1.4, life = 0.25, strip = style.strip })
	fx:ring({ at = to, from = 3, to = 0.4, time = 0.2, color = fx.c.core })
	fx:puff(style.puff, { at = to, amount = 14 })
	bits(fx, from, 6)
	fx:sound("appear", { at = to, volume = 0.8 })
end

-- On a body -------------------------------------------------------------------------------------------------------------

function Default.guard(fx: Fx)
	local on = fx.target or fx.caster
	fx:aura({ target = on, color = fx.c.main, edge = fx.c.core, fill = 0.88, line = 0.1 })
	fx:sigil({ on = on, offset = fx.dir * 0.4 - UP * 2.75, size = 7, spin = 60, alpha = 0.2 })
	fx:dome({ at = Paint.ground(fx.at), from = 1.4, to = 4, time = 0.3, glass = true, alpha = { 0.1, 0.4, 1 } })
	fx:sound("guard_up", { volume = 0.8 })
	fx:onEnd(function(how)
		if how then
			fx:shatter({ amount = 12, size = 0.5, material = of(fx).material, alpha = of(fx).clear, speed = 18 })
			fx:sound("guard_break", { volume = 0.8 })
		else
			fx:puff("mote", { amount = 8, area = 2 })
		end
	end)
end

function Default.buff(fx: Fx)
	local style, on = of(fx), fx.target or fx.caster
	fx:aura({ target = on, fill = 0.92, line = 0.25, pulse = 1 })
	fx:stream(style.puff, { on = on, rate = 12, area = 1.6, height = 4, scale = 0.7 })
	fx:spiral({ on = on, from = 3, to = 1.6, up = 5, turns = 2, time = 0.5, width = 0.6, strip = style.strip })
	fx:sound("buff", { volume = 0.8 })
	fx:onEnd(function()
		fx:puff("mote", { amount = 8, area = 2 })
	end)
end

-- A guard took a blow.
function Default.blocked(fx: Fx)
	local from = fx.data.from
	local way = if typeof(from) == "Vector3" and (from - fx.at).Magnitude > 0.5 then (from - fx.at).Unit else fx.dir
	local at = fx.at + way * 2
	fx:ring({ at = at, dir = way, from = 0.5, to = 2.8, time = 0.2, color = fx.c.core, thick = 0.15 })
	fx:puff("streak", { at = at, amount = 8, dir = way, spread = 70 })
	fx:sound("guard_hit", { at = at, volume = 0.7 })
end

-- Statuses at their peak ------------------------------------------------------------------------------------------------

-- Time: what was owed comes due.
function Default.debt(fx: Fx)
	fx:flat("cog", { face = true, size = 6, from = 1.4, time = 0.45, spin = -500, color = fx.c.main })
	fx:strike({ size = 2, puff = "mote" })
end

function Default.frozen(fx: Fx)
	local on = fx.target or fx.caster
	fx:aura({ target = on, time = fx.time, color = fx.c.main, edge = fx.c.core, fill = 0.35, line = 0 })
	fx:mark("frost", { at = Paint.ground(fx.at), size = 9, time = 1.6 })
	fx:puff("mist", { amount = 8, area = 2 })
	fx:puff("star", { amount = 8, area = 2 })
	fx:voice("big", { volume = 0.7 })
	fx:after(fx.time, function()
		fx:shatter({ at = Paint.where(on), amount = 14, size = 0.6, material = M.Glacier, alpha = 0.2 })
		fx:sound("glass_small", { volume = 0.7 })
	end)
end

function Default.poisoned(fx: Fx)
	local on = fx.target or fx.caster
	fx:aura({ target = on, time = fx.time, color = fx.c.main, edge = fx.c.deep, fill = 0.8, line = 0.5, pulse = 1.5 })
	fx:stream("mote", { on = on, rate = 12, time = fx.time, area = 1.6, height = 3, color = fx.c.accent })
	fx:flat("circlePoison", { at = Paint.ground(fx.at) + UP * 0.15, size = 8, time = 1.2, spin = 40 })
	fx:voice("big", { volume = 0.7 })
end

function Default.jump(fx: Fx)
	local from = Paint.where(fx.data.from) or fx.at
	fx:bolt(from, fx.at, { width = 0.7, time = 0.2, forks = 1 })
	fx:puff("star", { amount = 6 })
	fx:voice("hit", { volume = 0.7 })
end

function Default.react(fx: Fx)
	fx:ring({ from = 4, to = 0.3, time = 0.14, color = fx.c.accent })
	fx:puff("glow", { amount = 1, scale = 2, color = fx.c.core })
	fx:puff("streak", { amount = 14, color = fx.c.accent, scale = 1.1 })
	fx:sound("react", { volume = 0.9 })
end

return Default
