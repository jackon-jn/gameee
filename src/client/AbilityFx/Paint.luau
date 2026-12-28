--!strict
-- The toolkit every ability look is drawn with. A look is a function that gets an `Fx` and calls its methods:
--   fx:ring{ to = 12 }   fx:puff("ember", { amount = 20 })   fx:slash{ radius = 7 }   fx:sound("fire_hit")
-- `fx.part` is an invisible part that follows what the look belongs to (a flying shot, a zone, a wall, a body), so
-- things put on it move by themselves. A lasting look (zone, shot, guard, buff...) is cleaned up when the server ends
-- it; use fx:onEnd for the goodbye. Everything here is decoration: it never changes the game.
local DebrisService = game:GetService("Debris")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Cinema = require(script.Parent.Parent.WeaponFx.Cinema)
local Feel = require(script.Parent.Parent.Feel)
local Kit = require(script.Parent.Parent.FireballFx.Kit)
local Art = require(script.Parent.Art)
local Books = require(script.Parent.Books)

local Paint = {}

local WHITE = Color3.new(1, 1, 1)
local BLACK = Color3.new(0, 0, 0)
local TAU = math.pi * 2
local player = Players.LocalPlayer

-- Colours --------------------------------------------------------------------------------------------------------------

-- core: nearly white heart; main: what you name the type by; deep: shadows and edges; accent: the surprise.
export type Palette = { core: Color3, main: Color3, deep: Color3, accent: Color3 }

local function palette(core: string, main: string, deep: string, accent: string): Palette
	return {
		core = Color3.fromHex(core),
		main = Color3.fromHex(main),
		deep = Color3.fromHex(deep),
		accent = Color3.fromHex(accent),
	}
end

Paint.PALETTE = {
	Fire = palette("fff1c4", "ff7a2e", "b3230f", "ffc94a"),
	Water = palette("e6fbff", "3fa9f5", "1450a8", "7ff0e0"),
	Ice = palette("ffffff", "74d2ff", "3a78dc", "d9c9ff"),
	Lightning = palette("efe6ff", "7a4dff", "2c1296", "ffd42e"),
	Wind = palette("f4fff4", "3fdc9c", "128a74", "d4ff8a"),
	Earth = palette("ffe9c2", "c98d4a", "6b4426", "ffbe55"),
	Nature = palette("f6ffd6", "7ed957", "2c7a3f", "ff9ec4"),
	Light = palette("fff0b0", "ffb81f", "c96a08", "ff9fc0"),
	Shadow = palette("cdb8ff", "6a4bd0", "17102e", "ff5f8f"),
	Time = palette("ffe9a0", "e89a14", "6e3d0c", "2fc4d4"),
	Space = palette("d9c8ff", "6a3dff", "160c44", "ff5fd2"),
	Stars = palette("ffffff", "6c93ff", "2433a8", "ffe07a"),
	Spirit = palette("f2ffff", "58e8c4", "15808c", "d8b8ff"),
	Blood = palette("ffd9dc", "e23a4e", "7d1030", "ffb27a"),
	Sound = palette("ffffff", "ff9d5c", "c0457a", "7fd8ff"),
	Illusion = palette("fff0ff", "e58cff", "7a3fd0", "7dffe4"),
	Mirrors = palette("eafaff", "5fc0f5", "2c5fb8", "ff9fe4"),
	Ink = palette("f4efe2", "3a3550", "0d0b14", "d8412f"),
	Threads = palette("ffd0da", "f5305f", "a8204f", "ffd88a"),
	Metal = palette("ffffff", "a3b8d6", "4a5d80", "ffb45c"),
	Poison = palette("f3ffd0", "a6e03a", "5a2c86", "d66bff"),
} :: { [string]: Palette }

function Paint.colors(kind: string): Palette
	return Paint.PALETTE[kind] or Paint.PALETTE.Light
end

-- Particles by name ------------------------------------------------------------------------------------------------------

local T = Kit.T
local GLOW = T.dot
-- How much light adds up on what is behind it. Full glow turns every colour white in front of a sunny field.
local GLOW_SHARE = 0.35
local MAX_GLOW = 1.35 -- pictures: brighter than this and the bloom eats the colour

-- Strong colours may glow; near-white ones only burn out into a blank shape.
local function brightest(color: Color3): number
	local _, saturation = color:ToHSV()
	return 0.95 + (MAX_GLOW - 0.95) * math.min(1, saturation * 1.6)
end
local function soft(spec: any): Kit.Spec
	spec.texture = spec.texture or GLOW
	spec.speed = spec.speed or { 4, 14 }
	spec.brightness = if spec.brightness then math.max(1, spec.brightness * 0.55) else nil
	spec.emission = if spec.emission then spec.emission * 0.6 else nil
	return spec
end

-- Sizes in studs at scale 1. `shades`: how the colour runs over life, + toward white, - toward black.
Paint.PUFF = {
	ember = soft({
		size = { 0.28, 0.2, 0 },
		life = { 0.35, 0.9 },
		speed = { 8, 24 },
		drag = 4,
		accel = Vector3.new(0, 6, 0),
		emission = 1,
		brightness = 5,
		shades = { 0.75, 0.2, 0 },
		alpha = { 0, 0, 0.4 },
	}),
	mote = soft({
		size = { 0, 0.3, 0.22, 0 },
		life = { 0.8, 1.8 },
		speed = { 0.6, 2.5 },
		drag = 1,
		accel = Vector3.new(0, 1.5, 0),
		emission = 1,
		brightness = 3.5,
		shades = { 0.7, 0.2, 0.2, 0 },
		alpha = { 0.2, 0, 0.2, 1 },
	}),
	glow = soft({
		size = { 1.2, 2.6, 0.4 },
		life = { 0.12, 0.2 },
		speed = { 0, 0 },
		emission = 1,
		brightness = 4,
		shades = { 0.9, 0.35 },
		alpha = { 0.3, 0.5, 1 },
		zOffset = 1,
	}),
	halo = soft({
		size = { 2, 3 },
		life = { 0.5, 0.8 },
		speed = { 0, 0.5 },
		emission = 1,
		brightness = 1.4,
		shades = { 0.2, 0 },
		alpha = { 1, 0.72, 1 },
	}),
	streak = soft({
		texture = T.emberStreak,
		size = { 0.7, 0.5, 0 },
		life = { 0.14, 0.32 },
		speed = { 40, 95 },
		drag = 9,
		orient = Enum.ParticleOrientation.VelocityParallel,
		emission = 1,
		brightness = 4,
		shades = { 0.9, 0.3, 0 },
		alpha = { 0, 0.1, 1 },
	}),
	mist = soft({
		texture = T.smoke,
		size = { 1, 2.6, 3.4 },
		life = { 0.6, 1.2 },
		speed = { 2, 7 },
		drag = 3,
		rot = { 0, 360 },
		rotSpeed = { -50, 50 },
		emission = 0.5,
		brightness = 1.2,
		shades = { 0.2, 0, -0.2 },
		alpha = { 1, 0.6, 1 },
	}),
	smoke = soft({
		texture = T.smokeToon,
		size = { 1.2, 2.6, 3.2 },
		life = { 0.7, 1.3 },
		speed = { 2, 8 },
		drag = 3,
		rot = { 0, 360 },
		rotSpeed = { -30, 30 },
		accel = Vector3.new(0, 3, 0),
		emission = 0.1,
		brightness = 1,
		shades = { 0, -0.2, -0.4 },
		alpha = { 0.25, 0.45, 1 },
	}),
	flame = soft({
		texture = T.fireBurst,
		size = { 1.2, 2.2, 1.4 },
		life = { 0.35, 0.65 },
		speed = { 3, 10 },
		drag = 3,
		rot = { -20, 20 },
		accel = Vector3.new(0, 8, 0),
		emission = 0.8,
		brightness = 2.4,
		shades = { 0.6, 0.1, -0.4 },
		alpha = { 0, 0.1, 1 },
	}),
	-- fire that flies: tumbling bursts that melt into one body (`fire` stands like a candle and breaks into teardrops)
	jet = soft({
		texture = T.fireBurst,
		size = { 0.7, 2.6, 4 },
		life = { 0.35, 0.55 },
		speed = { 8, 14 },
		drag = 1,
		rot = { 0, 360 },
		rotSpeed = { -160, 160 },
		spread = 10,
		emission = 0.7,
		brightness = 2.2,
		shades = { 0.65, 0, -0.55 },
		alpha = { 0.05, 0.2, 1 },
	}),
	fire = soft({
		texture = T.flameLoop,
		size = { 0.8, 1.8, 0.6 },
		life = { 0.45, 0.8 },
		speed = { 1.5, 4 },
		accel = Vector3.new(0, 7, 0),
		spread = 14,
		rot = { -12, 12 },
		flipbook = false,
		emission = 0.8,
		brightness = 2.2,
		shades = { 0.55, 0.1, -0.35 },
		alpha = { 0.6, 0.05, 1 },
	}),
	drop = soft({
		size = { 0.3, 0.26, 0.1 },
		life = { 0.4, 0.8 },
		speed = { 10, 26 },
		drag = 1,
		accel = Vector3.new(0, -70, 0),
		emission = 0.5,
		brightness = 2,
		shades = { 0.6, 0.1 },
		alpha = { 0, 0, 0.5 },
	}),
	dust = soft({
		texture = T.smoke,
		size = { 0.8, 2.2, 2.8 },
		life = { 0.5, 1 },
		speed = { 4, 14 },
		drag = 5,
		rot = { 0, 360 },
		emission = 0,
		brightness = 1,
		shades = { 0.25, 0.1 },
		alpha = { 0.5, 0.65, 1 },
	}),
	star = soft({
		texture = Art.IMAGE.glint,
		size = { 0, 0.55, 0 },
		life = { 0.4, 1.1 },
		speed = { 1, 6 },
		drag = 3,
		rot = { -20, 20 },
		emission = 1,
		brightness = 5,
		shades = { 0.8, 0.2 },
		alpha = { 0, 0, 0 },
	}),
	-- Hand-drawn, in their own colours (Books). Big and solid: they shrink away or burn out, they never fade.
	blaze = {
		texture = T.flameLoop,
		book = { "flame", "fire" },
		size = { 0.8, 3, 2, 0 },
		life = { 0.3, 0.6 },
		speed = { 2, 6 },
		accel = Vector3.new(0, 9, 0),
		spread = 20,
		rot = { -14, 14 },
		orient = Enum.ParticleOrientation.FacingCameraWorldUp,
		alpha = { 0, 0 },
	},
	boom = {
		texture = T.fireBurst,
		book = { "burst", "fire" },
		size = { 1.2, 3, 3.4 },
		life = { 0.35, 0.6 },
		speed = { 4, 16 },
		drag = 4,
		rot = { 0, 360 },
		alpha = { 0, 0 },
	},
	soot = {
		texture = T.smokeToon,
		book = { "smoke", "soot" },
		size = { 1.4, 3.4, 4 },
		life = { 0.7, 1.4 },
		speed = { 3, 10 },
		drag = 3,
		rot = { 0, 360 },
		rotSpeed = { -30, 30 },
		accel = Vector3.new(0, 4, 0),
		tint = Color3.fromHex("2a1512"),
		alpha = { 0, 0, 0.1, 1 },
		zOffset = -1,
	},
	cloud = {
		texture = T.smokeToon,
		book = { "smoke", "ash" },
		size = { 1.2, 3, 3.6 },
		life = { 0.6, 1.2 },
		speed = { 3, 12 },
		drag = 4,
		rot = { 0, 360 },
		accel = Vector3.new(0, 2, 0),
		tint = Color3.fromHex("c4bab2"),
		alpha = { 0, 0, 0.2, 1 },
	},
} :: { [string]: Kit.Spec }

-- The frame loop: everything that changes over time -----------------------------------------------------------------------------

-- step(k, dt, age): k runs 0..1 over `time` (stays 0 when time is infinite). Return true to end early.
type Job = { age: number, time: number, step: (number, number, number) -> boolean?, done: (() -> ())? }
local jobs: { Job } = {}
local MAX_JOBS = 420

local function run(time: number, step: (number, number, number) -> boolean?, done: (() -> ())?): Job?
	if #jobs >= MAX_JOBS and time < math.huge then -- what lasts (a flying shot's mover) is never refused
		if done then
			done()
		end
		return nil
	end
	local job: Job = { age = 0, time = math.max(time, 0.03), step = step, done = done }
	step(0, 0, 0)
	table.insert(jobs, job)
	return job
end
Paint.run = run

local function frame(dt: number)
	for i = #jobs, 1, -1 do
		local job = jobs[i]
		job.age += dt
		local k = if job.time == math.huge then 0 else math.min(1, job.age / job.time)
		local ok, stop = pcall(job.step, k, dt, job.age)
		if not ok then
			warn("[AbilityFx]", stop)
		end
		if not ok or stop or k >= 1 then
			jobs[i] = jobs[#jobs]
			jobs[#jobs] = nil
			if job.done then
				local fine, err = pcall(job.done :: any)
				if not fine then
					warn("[AbilityFx]", err)
				end
			end
		end
	end
end

-- A closed curve for sizes and strengths: 0 at both ends, quick up, slow down.
local function swell(k: number): number
	return math.sin(math.pi * k ^ 0.6)
end
Paint.swell = swell

local function out(k: number): number
	return 1 - (1 - k) ^ 3
end
Paint.out = out

-- The Fx object ------------------------------------------------------------------------------------------------------------------

export type Place = Vector3 | BasePart | Model | Attachment | (() -> Vector3?)

type Fields = {
	caster: Model,
	mine: boolean, -- the local player cast it
	name: string, -- ability
	kind: string, -- type (or the reaction's name)
	look: string,
	id: number,
	at: Vector3, -- where it is (starts)
	to: Vector3,
	dir: Vector3, -- unit
	radius: number,
	time: number, -- seconds it is meant to last (0: a moment)
	target: Model?,
	data: { [string]: any }, -- all the server sent
	c: Palette,
	part: BasePart, -- follows the thing; see the header
	lasting: boolean, -- ends when the server says so
	alive: boolean,
	how: string?, -- why it ended: "break", "go" or nil
	scale: number, -- particle amounts: less far away and on weak devices
	ends: { (string?) -> () },
}

local Fx = {}
Fx.__index = Fx
export type Fx = typeof(setmetatable({} :: Fields, Fx))

function Paint.new(fields: Fields): Fx
	return setmetatable(fields, Fx)
end

function Fx.onEnd(fx: Fx, fn: (how: string?) -> ())
	if fx.alive then
		table.insert(fx.ends, fn)
	else
		fn(fx.how)
	end
end

function Fx.stop(fx: Fx, how: string?)
	if not fx.alive then
		return
	end
	fx.alive = false
	fx.how = how
	for _, fn in fx.ends do
		task.spawn(fn, how)
	end
	local part = fx.part
	task.delay(2.5, function()
		part:Destroy()
	end)
end

-- Runs `fn` after `seconds` if the look still lives (a momentary look always does).
function Fx.after(fx: Fx, seconds: number, fn: () -> ())
	task.delay(seconds, function()
		if fx.alive or not fx.lasting then
			fn()
		end
	end)
end

-- Runs `fn(k, dt, age)` every frame for `time` seconds (default: as long as the look lasts).
function Fx.each(fx: Fx, time: number?, fn: (k: number, dt: number, age: number) -> boolean?, done: (() -> ())?)
	local lasts = time == nil
	run(if time then time elseif fx.lasting then math.huge else math.max(fx.time, 0.5), function(k, dt, age)
		if lasts and fx.lasting and not fx.alive then
			return true
		end
		return fn(k, dt, age)
	end, done)
end

-- Calls `fn(i)` `times` times with `gap` seconds between (stops when the look ends). `times` nil: until it ends.
function Fx.every(fx: Fx, gap: number, times: number?, fn: (i: number) -> ())
	task.spawn(function()
		local i = 0
		while (fx.alive or not fx.lasting) and i < (times or if fx.lasting then math.huge else 8) do
			i += 1
			fn(i)
			task.wait(gap)
		end
	end)
end

-- Where a place is now. A Model gives its middle.
function Paint.where(place: Place?): Vector3?
	if place == nil then
		return nil
	elseif typeof(place) == "Vector3" then
		return place
	elseif type(place) == "function" then
		return (place :: () -> Vector3?)()
	elseif typeof(place) == "Instance" then
		if place:IsA("BasePart") then
			return place.Position
		elseif place:IsA("Attachment") then
			return place.WorldPosition
		elseif place:IsA("Model") then
			local root = place:FindFirstChild("HumanoidRootPart") or place.PrimaryPart
			return if root then (root :: BasePart).Position else place:GetPivot().Position
		end
	end
	return nil
end

-- A hand of a body (R6 arm end), for effects that start in the hands. side: 1 right (default), -1 left, 0 between.
function Paint.hand(body: Model, side: number?): Vector3
	return Kit.hand(body, side == 0, side) or Paint.where(body) or Vector3.zero
end

function Fx.hand(fx: Fx, side: number?): Vector3
	return Paint.hand(fx.caster, side)
end

-- The ground under a point.
function Paint.ground(at: Vector3): Vector3
	return Kit.ground(at)
end

-- Follow what: nil gives fx.part.
local function host(fx: Fx, on: any): BasePart
	if on == nil then
		return fx.part
	elseif on:IsA("Model") then
		return (on:FindFirstChild("HumanoidRootPart") or on.PrimaryPart or fx.part) :: BasePart
	end
	return on
end

-- Particles -----------------------------------------------------------------------------------------------------------------------------

export type PuffOptions = {
	at: Vector3?, -- default fx.at
	amount: number?, -- default 12
	scale: number?, -- size and speed; default 1
	color: Color3?, -- default the type's main colour
	dir: Vector3?, -- they leave this way (default up)
	spread: number?, -- degrees round `dir`; default the preset's (mostly all ways)
	speed: { number }?, -- slowest, fastest
	area: number?, -- born anywhere in a flat disc of this radius
	life: { number }?,
	accel: Vector3?,
	texture: string?,
	inward: boolean?, -- with `area`: they fly to the middle
}

local function specOf(preset: string, o: any): Kit.Spec
	local spec: any = Paint.PUFF[preset] or Paint.PUFF.mote
	if o.spread or o.speed or o.life or o.accel or o.texture then
		spec = table.clone(spec)
		spec.spread = o.spread or spec.spread
		spec.speed = o.speed or spec.speed
		spec.life = o.life or spec.life
		spec.accel = o.accel or spec.accel
		spec.texture = o.texture or spec.texture
	end
	return spec
end

local function count(fx: Fx, amount: number): number
	return math.max(1, math.floor(amount * fx.scale + 0.5))
end

-- One burst of particles. Presets: Paint.PUFF (ember mote glow halo streak mist smoke flame fire drop dust star).
function Fx.puff(fx: Fx, preset: string, o: PuffOptions?)
	local options: any = o or {}
	local spec = specOf(preset, options)
	local at: Vector3 = options.at or fx.at
	local frame0 = Kit.facing(at, options.dir or Vector3.yAxis)
	local color = options.color or fx.c.main
	local amount = count(fx, options.amount or 12)
	if not options.area then
		return Kit.burst(spec, frame0, color, options.scale or 1, amount)
	end
	local part = Kit.part("Area")
	part.Size = Vector3.new(options.area * 2, 0.2, options.area * 2)
	part.CFrame = frame0
	local emitter = Kit.emitter(spec, color, options.scale or 1)
	emitter.Shape = Enum.ParticleEmitterShape.Cylinder
	emitter.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	if options.inward then
		emitter.ShapeInOut = Enum.ParticleEmitterShapeInOut.Inward
		emitter.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
	end
	emitter.Parent = part
	emitter:Emit(amount)
	DebrisService:AddItem(part, spec.life[2] + 0.2)
	return nil
end

export type StreamOptions = PuffOptions & {
	on: (BasePart | Model)?, -- default fx.part
	rate: number?, -- a second; default 20
	time: number?, -- default as long as the look lasts
	offset: CFrame?,
	height: number?, -- with `area`: how tall the place they are born in is
}

-- Particles that keep coming, riding a part.
function Fx.stream(fx: Fx, preset: string, o: StreamOptions?): ParticleEmitter
	local options: any = o or {}
	local on = host(fx, options.on)
	local emitter = Kit.emitter(specOf(preset, options), options.color or fx.c.main, options.scale or 1)
	emitter.Rate = math.max(1, (options.rate or 20) * fx.scale)
	local holder: Instance
	if options.area or options.height then
		local part = Kit.part("Area")
		local r = options.area or 1
		part.Size = Vector3.new(r * 2, options.height or 0.2, r * 2)
		emitter.Shape = Enum.ParticleEmitterShape.Cylinder
		emitter.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
		if options.inward then
			emitter.ShapeInOut = Enum.ParticleEmitterShapeInOut.Inward
			emitter.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
		end
		local offset = options.offset or CFrame.new()
		run(math.huge, function()
			if not part.Parent or not on.Parent then
				return true
			end
			part.CFrame = CFrame.new(on.Position) * offset
			return nil
		end)
		holder = part
	else
		local attachment = Instance.new("Attachment")
		attachment.CFrame = options.offset or CFrame.new()
		attachment.Parent = on
		holder = attachment
	end
	emitter.Parent = holder
	emitter.Enabled = true
	local function finish()
		emitter.Enabled = false
		DebrisService:AddItem(holder, emitter.Lifetime.Max + 0.1)
	end
	if options.time then
		task.delay(options.time, finish)
		if fx.lasting then
			fx:onEnd(finish)
		end
	elseif fx.lasting then
		fx:onEnd(finish)
	else
		task.delay(math.max(fx.time, 0.5), finish)
	end
	return emitter
end

-- Rings, domes and balls of light ----------------------------------------------------------------------------------------------------------

export type ShapeOptions = {
	at: Vector3?,
	from: number?, -- radius at the start (default a quarter of `to`)
	to: number?, -- radius at the end (default fx.radius)
	time: number?, -- default 0.4
	color: Color3?,
	alpha: { number }?,
	dir: Vector3?, -- its axis; default up
	thick: number?, -- ring height in studs
	drift: Vector3?,
	spin: number?,
	glass: boolean?, -- see-through force field instead of light
}

local function shape(fx: Fx, kind: string, o: ShapeOptions?, tall: (number) -> number, base: boolean?)
	local options: any = o or {}
	local to = options.to or math.max(fx.radius, 1)
	local from = options.from or to / 4
	local color: Color3 = options.color or fx.c.main
	-- Balls and domes are a clear coloured shell round a small bright heart, never one solid lump.
	local shell = kind ~= "ring" and not options.glass
	if shell then
		Kit.shape(kind, {
			cframe = Kit.facing(options.at or fx.at, options.dir or Vector3.yAxis),
			from = Vector3.new(from * 1.5, tall(from) * 0.75, from * 1.5),
			to = Vector3.new(to * 1.3, tall(to) * 0.65, to * 1.3),
			color = color:Lerp(fx.c.core, 0.75),
			life = (options.time or 0.4) * 0.6,
			alpha = { 0.35, 0.7, 1 },
			drift = options.drift,
			base = base,
		})
	end
	Kit.shape(kind, {
		cframe = Kit.facing(options.at or fx.at, options.dir or Vector3.yAxis),
		from = Vector3.new(from * 2, options.thick or tall(from), from * 2),
		to = Vector3.new(to * 2, options.thick or tall(to), to * 2),
		color = color,
		life = options.time or 0.4,
		alpha = options.alpha or if shell then { 0, 0.3, 1 } else { 0.15, 0.4, 1 },
		material = if options.glass or shell then Enum.Material.ForceField else nil,
		drift = options.drift,
		spin = options.spin,
		base = base,
	})
end

-- A ring that opens (or closes, when `from` is bigger).
function Fx.ring(fx: Fx, o: ShapeOptions?)
	shape(fx, "ring", o, function(r)
		return math.clamp(r * 0.12, 0.15, 1)
	end)
end

function Fx.dome(fx: Fx, o: ShapeOptions?)
	shape(fx, "dome", o, function(r)
		return r * 1.1
	end, true)
end

function Fx.ball(fx: Fx, o: ShapeOptions?)
	shape(fx, "ball", o, function(r)
		return r * 2
	end)
end

-- Flat painted pictures ----------------------------------------------------------------------------------------------------------------------

export type FlatOptions = {
	at: Vector3?,
	on: (BasePart | Model)?, -- rides this (position only); pass fx.part for a moving zone or shot
	offset: Vector3?,
	dir: Vector3?, -- the way the picture faces; default up (lies on the ground)
	face: boolean?, -- faces the camera, upright
	size: number?, -- width in studs (default twice fx.radius)
	tall: number?, -- height / width, default 1
	from: number?, -- starting size share, default 0.3
	time: number?, -- default: as long as the look lasts, else 0.8
	spin: number?, -- degrees a second
	turn: number?, -- starting turn in degrees
	color: Color3?,
	glow: number?, -- brightness, default 1.6
	alpha: number?, -- transparency when fully there, default 0.05
	fadeIn: number?, -- seconds, default 0.15
	fadeOut: number?, -- seconds, default 0.35
	bob: number?, -- studs up and down
	mirror: boolean?,
	double: boolean?, -- seen from both sides
}

local MAX_FLATS = 90
local flats = 0

-- A painted picture on a flat part: circles, ground marks, creatures, slashes (names: Art.draw).
function Fx.flat(fx: Fx, picture: string, o: FlatOptions?): BasePart?
	if flats >= MAX_FLATS then
		return nil
	end
	local options: any = o or {}
	flats += 1
	local part = Kit.part("Flat")
	local decals = {}
	for i, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
		if i == 1 or options.double or options.face then
			local decal = Instance.new("Decal")
			decal.Face = face
			decal.Transparency = 1
			local color: Color3 = options.color or fx.c.main
			local glow = math.min(options.glow or MAX_GLOW, brightest(color))
			decal.Color3 = Color3.new(color.R * glow, color.G * glow, color.B * glow)
			Art.draw(decal, picture)
			decal.Parent = part
			table.insert(decals, decal)
		end
	end
	local size = options.size or math.max(fx.radius, 1) * 2
	local tall, from = options.tall or 1, options.from or 0.3
	local fadeIn, fadeOut, clear = options.fadeIn or 0.15, options.fadeOut or 0.35, options.alpha or 0.05
	local lasts = options.time == nil and fx.lasting
	local time = options.time or if fx.lasting then math.huge else 0.8
	local on: BasePart? = if options.on then host(fx, options.on) else nil
	local at: Vector3 = options.at or if on then on.Position else fx.at
	local offset: Vector3 = options.offset or Vector3.zero
	local dir: Vector3 = options.dir or Vector3.yAxis
	local ending: number? = nil
	run(time, function(_, _, age)
		if ending == nil and lasts and not fx.alive then
			ending = age
		end
		local left = if ending then fadeOut - (age - ending) elseif time < math.huge then time - age else 1
		if left <= 0 or not part.Parent then
			return true
		end
		if on and on.Parent then
			at = on.Position
		end
		local grown = from + (1 - from) * out(math.min(1, age / (fadeIn + 0.1)))
		part.Size = Vector3.new(size * grown, size * tall * grown, 0.05)
		local here = at + offset + Vector3.new(0, (options.bob or 0) * math.sin(age * 3), 0)
		local turn = math.rad((options.turn or 0) + (options.spin or 0) * age)
		local cf: CFrame
		if options.face then
			local camera = workspace.CurrentCamera
			local eye = if camera then camera.CFrame.Position else here + Vector3.zAxis
			local look = (eye - here) * Vector3.new(1, 0.35, 1)
			cf = CFrame.lookAlong(here, if look.Magnitude > 0.1 then look.Unit else Vector3.zAxis)
		else
			local up = if math.abs(dir.Y) > 0.95 then Vector3.zAxis else Vector3.yAxis
			cf = CFrame.lookAlong(here, dir, up)
		end
		part.CFrame = cf * CFrame.Angles(0, if options.mirror then math.pi else 0, turn)
		local seen = math.min(1, age / fadeIn, left / fadeOut)
		for _, decal in decals do
			decal.Transparency = 1 - (1 - clear) * seen
		end
		return nil
	end, function()
		flats -= 1
		part:Destroy()
	end)
	return part
end

-- Drawn moving pictures ---------------------------------------------------------------------------------------------------------------------

export type CardOptions = {
	ink: string?, -- Books.INK, default "fire"
	at: Vector3?,
	on: (BasePart | Model)?, -- rides this
	offset: Vector3?,
	size: number?, -- width in studs (default twice fx.radius)
	tall: number?, -- height in studs (default from the picture)
	stand: boolean?, -- `at` is where it stands, not its middle; it grows up from there and sinks back
	aim: Vector3?, -- the tip of the picture points this way (a comet's tail); it stays turned to the camera
	trail: boolean?, -- with `on`: the tip points back along its flight
	move: Vector3?, -- how far it drifts in its time
	dir: Vector3?, -- lies flat, facing this way (UP = on the ground) instead of facing the camera
	time: number?, -- default: one run of the picture, or as long as the look lasts
	wait: number?, -- seconds before it shows
	fps: number?, -- default 24
	from: number?, -- starting size share, default 0.4
	grow: number?, -- share it grows by over its time (0.3 = 30 % bigger at the end)
	fadeOut: number?, -- seconds, default 0.2
	turn: number?,
	spin: number?, -- degrees a second
	mirror: boolean?,
	alpha: number?,
	glow: number?, -- brightness, default 1.3
	back: number?, -- studs behind its place, seen from the camera
}

local MAX_CARDS = 130
local cards = 0

-- One big drawn picture that plays its frames: flame, column (loops), burst, smoke, wave, slash, spark (once).
function Fx.card(fx: Fx, name: string, o: CardOptions?)
	local options: any = o or {}
	if options.wait then
		local later = table.clone(options)
		later.wait = nil
		fx:after(options.wait, function()
			fx:card(name, later)
		end)
		return
	end
	local book = if cards < MAX_CARDS then Books.get(name, options.ink or "fire") else nil
	if not book then
		return
	end
	cards += 1
	local total, fps = book.cols * book.rows, options.fps or 24
	local wide = options.size or math.max(fx.radius, 1) * 2
	local high = options.tall or wide * book.high / book.wide
	local lasts = options.time == nil and fx.lasting and book.loop
	local time = options.time or if lasts then math.huge elseif book.loop then 0.8 else total / fps
	local fadeOut = math.min(options.fadeOut or if book.loop then 0.25 else 0.1, time)
	local from, grow, clear = options.from or 0.4, options.grow or 0, options.alpha or 0
	local on: BasePart? = if options.on then host(fx, options.on) else nil
	local at: Vector3 = options.at or if on then on.Position else fx.at
	local offset: Vector3 = options.offset or Vector3.zero
	local dir: Vector3? = options.dir
	local first = if book.loop then math.random(0, total - 1) else 0

	local part = Kit.part("Card")
	part.Size = Vector3.one * 0.05
	part.CFrame = CFrame.new(at + offset)
	local label = Instance.new("ImageLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.ImageContent = Content.fromObject(book.image)
	label.ImageRectSize = Vector2.new(if options.mirror then -book.wide else book.wide, book.high)
	local gui: any = Instance.new(if dir then "SurfaceGui" else "BillboardGui")
	gui.LightInfluence = 0
	gui.Brightness = options.glow or if options.ink == "ash" or options.ink == "soot" then 0.9 else 1.3
	gui.ClipsDescendants = false
	if dir then
		gui.Face = Enum.NormalId.Front
		gui.CanvasSize = Vector2.new(book.wide, book.high)
	else
		gui.SizeOffset = Vector2.new(0, if options.stand then 0.5 else 0)
	end
	label.Parent = gui
	gui.Parent = part
	local double = if dir and math.abs(dir.Y) < 0.95 then gui:Clone() else nil
	if double then
		double.Face = Enum.NormalId.Back
		double.Parent = part
	end
	local shown = -1
	local ending: number? = nil
	local aim: Vector3? = options.aim
	local thin = 0 -- how far a card right in front of the camera is cleared
	run(time, function(k, _, age)
		if ending == nil and lasts and not fx.alive then
			ending = age
		end
		local left = if ending then fadeOut - (age - ending) elseif time < math.huge then time - age else 1
		if left <= 0 or not part.Parent then
			return true
		end
		if on and on.Parent then
			local flown = on.Position - at
			if options.trail and flown.Magnitude > 0.02 then
				aim = if aim then aim:Lerp(-flown.Unit, 0.4) else -flown.Unit
			end
			at = on.Position
		end
		-- a longer time than the picture has slows its frames down
		local step = if book.loop
			then math.floor(age * fps + first) % total
			else math.min(total - 1, math.floor(k * total))
		if step ~= shown then
			shown = step
			local x = step % book.cols * book.wide + (if options.mirror then book.wide else 0)
			local rect = Vector2.new(x, step // book.cols * book.high)
			label.ImageRectOffset = rect
			if double then
				double.ImageLabel.ImageRectOffset = rect
			end
		end
		local rise = out(math.min(1, age / 0.14))
		local share = (from + (1 - from) * rise) * (1 + grow * out(k))
		local sink = math.min(1, left / fadeOut)
		local w, h = wide * share, high * share
		if options.stand then -- flames sink back into the ground, they do not fade
			w, h = w * (0.4 + 0.6 * sink), h * sink
		elseif book.loop then
			w, h = w * sink, h * sink
		else
			label.ImageTransparency = 1 - (1 - clear) * sink * (1 - thin)
			if double then
				double.ImageLabel.ImageTransparency = label.ImageTransparency
			end
		end
		local here = at + offset + if options.move then options.move * out(k) else Vector3.zero
		local turn = (options.turn or 0) + (options.spin or 0) * age
		if dir then
			local up = if math.abs(dir.Y) > 0.95 then Vector3.zAxis else Vector3.yAxis
			part.Size = Vector3.new(w, h, 0.05)
			part.CFrame = CFrame.lookAlong(here, dir, up) * CFrame.Angles(0, 0, math.rad(turn))
			return nil
		end
		local camera = workspace.CurrentCamera
		if camera then
			if not book.loop then
				local near = (here - camera.CFrame.Position).Magnitude
				thin = 1 - math.clamp((near - 3) / math.max(w * 0.4, 1), 0, 1)
			end
			if options.back then
				here += (here - camera.CFrame.Position).Unit * options.back
			end
			if aim and aim.Magnitude > 0.01 then
				-- the tail as the camera sees it: shorter when it flies straight away
				local flat = camera.CFrame:VectorToObjectSpace(aim.Unit)
				local length = Vector2.new(flat.X, flat.Y).Magnitude
				turn += math.deg(math.atan2(flat.X, flat.Y))
				h *= math.max(0.6, length)
				local view = camera.CFrame
				local side = view.RightVector * flat.X + view.UpVector * flat.Y
				here += (if length > 0.05 then side.Unit else view.UpVector) * h * 0.24
			end
		end
		part.CFrame = CFrame.new(here)
		label.Rotation = turn
		gui.Size = UDim2.fromScale(w, h)
		return nil
	end, function()
		cards -= 1
		part:Destroy()
	end)
end

-- The type's own magic circle. Lies on the ground, or pass dir = fx.dir to stand it in front of a hand.
function Fx.sigil(fx: Fx, o: FlatOptions?)
	local options: any = table.clone((o or {}) :: any)
	options.spin = options.spin or 40
	options.double = true
	if not options.dir then
		options.at = Kit.ground(options.at or fx.at) + Vector3.new(0, 0.12, 0)
		options.offset = options.offset or if options.on then Vector3.new(0, -2.8, 0) else nil
	end
	fx:flat(options.picture or ("circle" .. (if Paint.PALETTE[fx.kind] then fx.kind else "Light")), options)
end

-- A mark on the ground: crack scorch frost ripple ink shadow flowers stars runes poison.
function Fx.mark(fx: Fx, name: string, o: FlatOptions?)
	local options: any = table.clone((o or {}) :: any)
	options.at = Kit.ground(options.at or fx.at) + Vector3.new(0, 0.06 + math.random() * 0.05, 0)
	options.time = options.time or if fx.lasting then nil else 2.5
	options.turn = options.turn or math.random(0, 359)
	options.glow = options.glow or 1
	fx:flat("mark" .. string.upper(string.sub(name, 1, 1)) .. string.sub(name, 2), options)
end

-- A figure of light (hound, bird, hand...) that faces the camera.
function Fx.figure(fx: Fx, name: string, o: FlatOptions?): BasePart?
	local options: any = table.clone((o or {}) :: any)
	options.face = true
	options.glow = options.glow or 2
	return fx:flat("figure" .. string.upper(string.sub(name, 1, 1)) .. string.sub(name, 2), options)
end

export type FlutterOptions = {
	at: Vector3?,
	amount: number?, -- default 8
	size: number?, -- studs, default 0.6
	area: number?, -- born in a disc of this radius, default 1
	speed: number?, -- outward studs a second, default 10
	up: number?, -- upward studs a second, default 6
	dir: Vector3?, -- extra push
	fall: number?, -- gravity, default 10
	swirl: number?, -- turns round the middle a second
	time: number?, -- default 1.4
	color: Color3?,
	glow: number?,
	inward: boolean?, -- they gather at `at`
}

-- Small flat pictures that tumble through the air: petal leaf feather shard star note page snow butterfly...
function Fx.flutter(fx: Fx, picture: string, o: FlutterOptions?)
	local options: any = o or {}
	local at: Vector3 = options.at or fx.at
	local color: Color3 = options.color or fx.c.main
	local wanted = options.glow or MAX_GLOW
	for _ = 1, count(fx, options.amount or 8) do
		if flats >= MAX_FLATS then
			return
		end
		flats += 1
		local part = Kit.part("Flutter")
		local size = (options.size or 0.6) * (0.7 + math.random() * 0.6)
		part.Size = Vector3.new(size, size, 0.05)
		local tint = color:Lerp(fx.c.core, math.random() * 0.3)
		local glow = math.min(wanted, brightest(tint))
		for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
			local decal = Instance.new("Decal")
			decal.Face = face
			decal.Color3 = Color3.new(tint.R * glow, tint.G * glow, tint.B * glow)
			Art.draw(decal, picture)
			decal.Parent = part
		end
		local angle, r = math.random() * TAU, (options.area or 1) * math.sqrt(math.random())
		local way = Vector3.new(math.cos(angle), 0, math.sin(angle))
		local speed = (options.speed or 10) * (0.5 + math.random() * 0.7)
		local up = (options.up or 6) * (0.5 + math.random() * 0.8)
		local time = (options.time or 1.4) * (0.7 + math.random() * 0.5)
		local fall, swirl, push = options.fall or 10, (options.swirl or 0) * TAU, options.dir or Vector3.zero
		local turn = Vector3.new(math.random() * 6 - 3, math.random() * 6 - 3, math.random() * 6 - 3)
		local spun = CFrame.Angles(math.random() * TAU, math.random() * TAU, 0)
		run(time, function(k, _, age)
			local travel = speed * (1 - math.exp(-2.5 * age)) / 2.5
			local reach = if options.inward then (r + speed * 0.4) * (1 - k ^ 1.5) else r + travel
			local flat = CFrame.Angles(0, swirl * age, 0):VectorToWorldSpace(way) * reach
			local high = if options.inward
				then up * (1 - k) * 0.5
				else math.max(-3, up * (1 - math.exp(-2 * age)) / 2 - fall * age * age * 0.12)
			part.CFrame = CFrame.new(at + flat + push * age + Vector3.new(0, high, 0))
				* spun
				* CFrame.Angles(turn.X * age, turn.Y * age, turn.Z * age)
			for _, decal in part:GetChildren() do
				(decal :: Decal).Transparency = math.max(0, k * 4 - 3)
			end
			return nil
		end, function()
			flats -= 1
			part:Destroy()
		end)
	end
end

-- Strokes of light ------------------------------------------------------------------------------------------------------------------------------

local function newTrail(
	part: BasePart,
	width: number,
	life: number,
	color: ColorSequence,
	strip: string,
	bright: number
)
	local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
	a0.Position, a1.Position = Vector3.new(0, width / 2, 0), Vector3.new(0, -width / 2, 0)
	local trail = Instance.new("Trail")
	trail.Attachment0, trail.Attachment1 = a0, a1
	trail.Texture = strip
	trail.TextureMode = Enum.TextureMode.Stretch
	trail.LightInfluence = 0
	trail.LightEmission = GLOW_SHARE
	trail.Brightness = bright * 0.45
	trail.Lifetime = life
	trail.MinLength = 0.05
	-- closes to a point at both ends
	trail.WidthScale = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.15),
		NumberSequenceKeypoint.new(0.18, 1),
		NumberSequenceKeypoint.new(1, 0),
	})
	trail.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.5, 0.15),
		NumberSequenceKeypoint.new(1, 1),
	})
	trail.Color = color
	a0.Parent, a1.Parent, trail.Parent = part, part, part
	return trail
end

export type RibbonOptions = {
	time: number?, -- seconds to draw it, default 0.3
	width: number?, -- studs, default 1
	life: number?, -- seconds each piece stays, default 0.3
	color: Color3?,
	tail: Color3?, -- colour at the old end, default the deep colour
	strip: string?, -- Art.STRIP name, default "ray"
	flat: Vector3?, -- the stroke lies in the plane with this normal (else it faces the camera)
	bright: number?,
	core: boolean?, -- a thin white heart (default yes)
	puff: string?, -- particles left along the way
	rate: number?,
	ease: boolean?, -- fast start, soft end
}

-- A brush stroke: `path(k)` gives where the tip is for k 0..1. Swooshes, spirals, dragons, orbits.
function Fx.ribbon(fx: Fx, path: (k: number) -> Vector3, o: RibbonOptions?)
	local options: any = o or {}
	local time, life = options.time or 0.3, options.life or 0.3
	local width = options.width or 1
	local color: Color3 = options.color or fx.c.main
	local part = Kit.part("Ribbon")
	part.Position = path(0)
	local strip = Art.STRIP[options.strip or "ray"]
	local shade = ColorSequence.new(color:Lerp(WHITE, 0.1), options.tail or fx.c.deep)
	local trails = { newTrail(part, width, life, shade, strip, options.bright or 2.5) }
	if options.core ~= false then
		table.insert(
			trails,
			newTrail(part, width * 0.26, life * 0.7, ColorSequence.new(fx.c.core:Lerp(color, 0.35), color), T.ray, 3)
		)
	end
	for _, trail in trails do
		trail.FaceCamera = options.flat == nil
	end
	if options.puff then
		local stream: StreamOptions = { on = part, rate = options.rate or 40, time = time, color = color }
		fx:stream(options.puff, stream)
	end
	local last = part.Position
	local bound = fx.lasting and fx.alive and time > 1 -- a flying shot's trail ends with the shot
	run(time, function(k)
		if bound and not fx.alive then
			return true
		end
		local at = path(if options.ease then out(k) else k)
		if options.flat then
			local move = at - last
			if move.Magnitude > 0.01 then
				part.CFrame = CFrame.lookAt(at, at + move, move:Cross(options.flat))
			end
		else
			part.Position = at
		end
		last = at
		return nil
	end, function()
		for _, trail in trails do
			trail.Enabled = false
		end
		DebrisService:AddItem(part, life + 0.1)
	end)
end

export type SlashOptions = RibbonOptions & {
	at: Vector3?, -- middle of the swing, default fx.at
	dir: Vector3?, -- the way it opens, default fx.dir
	radius: number?, -- default 6
	arc: number?, -- degrees, default 150
	tilt: number?, -- degrees round `dir`: 0 flat, 90 straight up; default 25
	back: boolean?, -- swings right to left
	rise: number?, -- moves up while it swings
}

-- A crescent cut in front of `at`.
function Fx.slash(fx: Fx, o: SlashOptions?)
	local options: any = table.clone((o or {}) :: any)
	local at: Vector3 = options.at or fx.at
	local dir: Vector3 = options.dir or fx.dir
	local radius, arc = options.radius or 6, math.rad(options.arc or 150)
	local side = if options.back then -1 else 1
	local cf = CFrame.lookAlong(at, dir, if math.abs(dir.Y) > 0.95 then Vector3.zAxis else Vector3.yAxis)
		* CFrame.Angles(0, 0, math.rad(options.tilt or 25) * side)
	options.time = options.time or 0.14
	options.width = options.width or radius * 0.3
	options.life = options.life or 0.22
	fx:ribbon(function(k)
		local a = (k - 0.5) * arc * side
		return (cf * CFrame.new(math.sin(a) * radius, (options.rise or 0) * k, -math.cos(a) * radius)).Position
	end, options)
end

-- A spiral round an axis. up: height gained; turns; from/to: radius at start and end.
function Fx.spiral(
	fx: Fx,
	o: RibbonOptions & {
		at: Vector3?,
		on: (BasePart | Model)?,
		from: number?,
		to: number?,
		up: number?,
		turns: number?,
		phase: number?,
		axis: Vector3?,
	}
)
	local on = if o.on then host(fx, o.on) else nil
	local at = o.at or fx.at
	local r0, r1 = o.from or fx.radius, o.to or fx.radius
	local basis = Kit.facing(Vector3.zero, o.axis or Vector3.yAxis)
	fx:ribbon(function(k)
		local a = ((o.phase or 0) + (o.turns or 1.5) * k) * TAU
		local r = r0 + (r1 - r0) * k
		local middle = if on and on.Parent then on.Position else at
		return middle + basis:VectorToWorldSpace(Vector3.new(math.cos(a) * r, (o.up or 0) * k, math.sin(a) * r))
	end, o)
end

-- Beams ---------------------------------------------------------------------------------------------------------------------------------------------

local function newBeam(parent: Instance, a: Attachment, b: Attachment, color: ColorSequence, strip: string): Beam
	local beam = Instance.new("Beam")
	beam.Attachment0, beam.Attachment1 = a, b
	beam.FaceCamera = true
	beam.LightInfluence = 0
	beam.LightEmission = GLOW_SHARE
	beam.Brightness = 1.15
	beam.Texture = strip
	beam.TextureMode = Enum.TextureMode.Stretch
	beam.Segments = 12
	beam.Color = color
	beam.Parent = parent
	return beam
end

export type BeamOptions = {
	width: number?, -- default 0.6
	time: number?, -- default as long as the look lasts, else 0.3
	color: Color3?,
	strip: string?,
	sag: number?, -- studs the middle hangs down (negative: arches up)
	wave: number?, -- studs the middle swings
	flow: number?, -- texture speed
	alpha: number?,
	taper: boolean?, -- closes to a point at both ends (default yes)
	grow: number?, -- seconds to reach from a to b, default 0.1
}

-- A band of light between two places; it follows them.
local CLOTH = { ribbon = true, stars = true } -- painted cloth: no line of light down the middle

function Fx.beam(fx: Fx, a: Place, b: Place, o: BeamOptions?)
	local options: any = o or {}
	local part = Kit.part("Beam")
	part.CFrame = CFrame.new()
	local points = {}
	for i = 1, 3 do
		points[i] = Instance.new("Attachment")
		points[i].Parent = part
	end
	local color: Color3 = options.color or fx.c.main
	local strip = Art.STRIP[options.strip or "ray"]
	local width, clear = options.width or 0.6, options.alpha or 0.05
	local tip = if options.taper == false then width else 0
	local beams = {}
	local shares: { number } = if options.strip and CLOTH[options.strip] then { 1 } else { 1, 0.3 }
	for pass, share in shares do
		local shade = ColorSequence.new(if pass == 1 then color else fx.c.core:Lerp(color, 0.2))
		local first = newBeam(part, points[1], points[2], shade, if pass == 1 then strip else T.ray)
		local second = newBeam(part, points[2], points[3], shade, if pass == 1 then strip else T.ray)
		first.Width0, first.Width1 = tip * share, width * share
		second.Width0, second.Width1 = width * share, tip * share
		first.TextureSpeed, second.TextureSpeed = options.flow or 1, options.flow or 1
		if pass == 2 then
			first.Brightness, second.Brightness = 2, 2
		end
		table.insert(beams, first)
		table.insert(beams, second)
	end
	local lasts = options.time == nil and fx.lasting
	local time = options.time or if fx.lasting then math.huge else 0.3
	local ending: number? = nil
	local grow = options.grow or 0.1
	run(time, function(_, _, age)
		if ending == nil and lasts and not fx.alive then
			ending = age
		end
		local p, q = Paint.where(a), Paint.where(b)
		local left = if ending then 0.2 - (age - ending) elseif time < math.huge then time - age else 1
		if left <= 0 or not p or not q then
			return true
		end
		q = p:Lerp(q, math.min(1, age / math.max(grow, 0.01)))
		local wave = if options.wave then math.sin(age * 9) * options.wave else 0
		local middle = (p + q) / 2 + Vector3.new(0, wave - (options.sag or 0), 0)
		points[1].WorldPosition, points[2].WorldPosition, points[3].WorldPosition = p, middle, q
		local bend = (q - p) / 4
		if bend.Magnitude > 0.01 and (options.sag or options.wave) then
			-- the two halves meet smoothly in the middle
			points[2].WorldCFrame = CFrame.lookAlong(middle, bend.Unit) * CFrame.Angles(0, math.pi / 2, 0)
			for i, beam in beams do
				if i % 2 == 1 then
					beam.CurveSize1 = bend.Magnitude
				else
					beam.CurveSize0 = bend.Magnitude
				end
			end
		end
		local fade = clear + (1 - clear) * (1 - math.min(1, left / 0.15))
		for _, beam in beams do
			beam.Transparency = NumberSequence.new(fade)
		end
		return nil
	end, function()
		part:Destroy()
	end)
end

-- A pillar of light standing on `at`.
function Fx.pillar(
	fx: Fx,
	o: { at: Vector3?, tall: number?, width: number?, time: number?, color: Color3?, strip: string? }?
)
	local options: any = o or {}
	local at = Kit.ground(options.at or fx.at)
	local time = options.time or 0.5
	local part = Kit.part("Pillar")
	part.CFrame = CFrame.new()
	local a, b = Instance.new("Attachment"), Instance.new("Attachment")
	a.Parent, b.Parent = part, part
	a.WorldPosition, b.WorldPosition = at, at + Vector3.new(0, 1, 0)
	local color: Color3 = options.color or fx.c.main
	local beams = {
		newBeam(part, a, b, ColorSequence.new(color), Art.STRIP[options.strip or "energy"]),
		newBeam(part, a, b, ColorSequence.new(fx.c.core), T.ray),
	}
	local width, tall = options.width or 3, options.tall or 28
	run(time, function(k)
		b.WorldPosition = at + Vector3.new(0, tall * out(math.min(1, k * 4)), 0)
		local wide = width * (if k < 0.15 then out(k / 0.15) else (1 - (k - 0.15) / 0.85) ^ 0.7)
		for i, beam in beams do
			local w = wide * (if i == 1 then 1 else 0.4)
			beam.Width0, beam.Width1 = w, w * 0.8
			beam.Transparency = NumberSequence.new(0.05 + 0.5 * k, 1)
		end
		return nil
	end, function()
		part:Destroy()
	end)
end

-- Points of a jagged line from a to b that is still at both ends.
local function jagged(a: Vector3, b: Vector3, sway: number, pieces: number, seed: number): { Vector3 }
	local dir = b - a
	if dir.Magnitude < 0.05 then
		return { a, b }
	end
	local side = dir:Cross(if math.abs(dir.Unit.Y) > 0.9 then Vector3.xAxis else Vector3.yAxis).Unit
	local up = side:Cross(dir).Unit
	local points = {}
	for i = 0, pieces do
		local t = i / pieces
		local pin = 4 * t * (1 - t)
		local x = (math.noise(t * 9, seed, 0) * 2 + (math.random() - 0.5) * 0.6) * sway * pin
		local y = (math.noise(t * 9, seed, 50) * 2 + (math.random() - 0.5) * 0.6) * sway * pin
		points[i + 1] = a + dir * t + side * x + up * y
	end
	return points
end

export type BoltOptions = {
	width: number?, -- default 0.7
	sway: number?, -- studs, default a tenth of the length
	time: number?, -- default 0.22
	color: Color3?,
	forks: number?, -- default 1
	flicker: boolean?, -- draws itself again a few times (default yes)
}

-- Lightning between two places.
function Fx.bolt(fx: Fx, a: Place, b: Place, o: BoltOptions?)
	local options: any = o or {}
	local part = Kit.part("Bolt")
	part.CFrame = CFrame.new()
	local color: Color3 = options.color or fx.c.main
	local width = options.width or 0.7
	local forks = if fx.scale < 0.5 then 0 else options.forks or 1
	local PIECES = 9
	-- each line: attachments and beams, reused at every flicker
	local lines = {}
	for line = 0, forks do
		local thin = if line == 0 then 1 else 0.5
		local points, beams = {}, {}
		for i = 1, PIECES + 1 do
			points[i] = Instance.new("Attachment")
			points[i].Parent = part
		end
		for i = 1, PIECES do
			-- a dark sheath, the color, a pale core: without the sheath a bolt disappears against a bright sky
			for pass, share in { 1.6, 0.85, 0.3 } do
				local shade = ColorSequence.new(if pass == 1 then fx.c.deep elseif pass == 2 then color else fx.c.core)
				local beam = newBeam(part, points[i], points[i + 1], shade, GLOW)
				beam.Texture = "" -- a solid line: bends of a textured one show gaps
				beam.Segments = 1
				local function wide(k: number): number
					return width * thin * share * (0.25 + 0.75 * math.sin(math.pi * k)) * 0.8
				end
				beam.Width0, beam.Width1 = wide((i - 1) / PIECES), wide(i / PIECES)
				beam.Brightness = if pass == 3 then 3 else 1.3
				beam.LightEmission = if pass == 1 then 0 else beam.LightEmission
				beam.ZOffset = pass * 0.05
				table.insert(beams, beam)
			end
		end
		lines[line + 1] = { points = points, beams = beams }
	end
	local due = 0
	run(options.time or 0.22, function(k, _, age)
		if age >= due then
			due = if options.flicker == false then math.huge else age + 0.045
			local p, q = Paint.where(a), Paint.where(b)
			if not p or not q then
				return true
			end
			local sway = options.sway or (q - p).Magnitude / 10
			local main = jagged(p, q, sway, PIECES, math.random() * 100)
			for line, entry in lines do
				local points = main
				if line > 1 then
					local start = main[math.random(3, math.max(3, #main - 3))] or p
					local away = (q - p).Magnitude * (0.15 + math.random() * 0.2)
					local way = (q - p).Unit
						+ Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 1.6
					points = jagged(start, start + way * away, sway * 0.4, PIECES, math.random() * 100)
				end
				for i, point in entry.points do
					point.WorldPosition = points[i] or q
				end
			end
		end
		for _, entry in lines do
			for _, beam in entry.beams do
				beam.Transparency = NumberSequence.new(k * k)
			end
		end
		return nil
	end, function()
		part:Destroy()
	end)
end

-- Bodies ---------------------------------------------------------------------------------------------------------------------------------------------

local MAX_AURAS = 14
local auras = 0

-- An outline and a glow over a whole body.
function Fx.aura(
	fx: Fx,
	o: {
		target: Model?,
		time: number?,
		color: Color3?,
		edge: Color3?,
		fill: number?,
		line: number?,
		pulse: number?,
	}?
)
	local options: any = o or {}
	local target: Model = options.target or fx.target or fx.caster
	if auras >= MAX_AURAS then
		return
	end
	auras += 1
	local light = Instance.new("Highlight")
	light.Adornee = target
	light.DepthMode = Enum.HighlightDepthMode.Occluded
	light.FillColor = options.color or fx.c.main
	light.OutlineColor = options.edge or fx.c.core
	light.FillTransparency, light.OutlineTransparency = 1, 1
	light.Parent = Kit.folder()
	local fill, line = options.fill or 0.65, options.line or 0.1
	local lasts = options.time == nil and fx.lasting
	local time = options.time or if fx.lasting then math.huge else 0.35
	local ending: number? = nil
	run(time, function(_, _, age)
		if ending == nil and lasts and not fx.alive then
			ending = age
		end
		local left = if ending then 0.25 - (age - ending) elseif time < math.huge then time - age else 1
		if left <= 0 or not target.Parent then
			return true
		end
		local seen = math.min(1, age / 0.08, left / 0.25)
		if options.pulse then
			seen *= 0.75 + 0.25 * math.sin(age * TAU * options.pulse)
		end
		light.FillTransparency = 1 - (1 - fill) * seen
		light.OutlineTransparency = 1 - (1 - line) * seen
		return nil
	end, function()
		auras -= 1
		light:Destroy()
	end)
end

export type GhostOptions = {
	of: Model?, -- default the caster
	at: CFrame?, -- where it stands, default where the body is
	time: number?, -- default 0.4
	color: Color3?,
	alpha: number?, -- default 0.35
	drift: Vector3?, -- studs a second
	grow: number?, -- size at the end, default 1
	real: boolean?, -- keeps the body's own colours
	material: Enum.Material?,
}

-- A still copy of a body in one colour: afterimages, doubles, ash outlines.
function Fx.ghost(fx: Fx, o: GhostOptions?)
	local options: any = o or {}
	local body: Model = options.of or fx.caster
	local root = body:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end
	local move = if options.at then (options.at :: CFrame) * root.CFrame:Inverse() else CFrame.new()
	local pieces = {}
	for _, piece in body:GetDescendants() do
		if
			#pieces < 16
			and piece:IsA("BasePart")
			and piece ~= root
			and piece.Transparency < 0.9
			and not piece:FindFirstAncestorWhichIsA("Tool")
		then
			piece.Archivable = true
			local copy = piece:Clone()
			copy:ClearAllChildren()
			local mesh = piece:FindFirstChildOfClass("SpecialMesh")
			if mesh then
				local shape0 = mesh:Clone()
				if not options.real then
					shape0.TextureId = ""
				end
				shape0.Parent = copy
			end
			copy.Anchored, copy.CanCollide, copy.CanQuery, copy.CanTouch = true, false, false, false
			copy.CastShadow = false
			if not options.real then
				copy.Material = options.material or Enum.Material.Neon
				copy.Color = options.color or fx.c.main
				if copy:IsA("MeshPart") then
					copy.TextureID = ""
				end
			end
			copy.CFrame = move * piece.CFrame
			copy.Parent = Kit.folder()
			table.insert(pieces, { part = copy, from = copy.CFrame, size = copy.Size })
		end
	end
	local middle = (move * root.CFrame).Position
	local alpha, grow, drift = options.alpha or 0.6, options.grow or 1, options.drift or Vector3.zero
	run(options.time or 0.4, function(k, _, age)
		for _, piece in pieces do
			piece.part.Transparency = alpha + (1 - alpha) * k * k
			if grow ~= 1 or drift ~= Vector3.zero then
				local s = 1 + (grow - 1) * out(k)
				piece.part.CFrame = piece.from + (piece.from.Position - middle) * (s - 1) + drift * age
				piece.part.Size = piece.size * s
			end
		end
		return nil
	end, function()
		for _, piece in pieces do
			piece.part:Destroy()
		end
	end)
end

-- Afterimages and a ribbon while a body moves.
function Fx.rush(
	fx: Fx,
	o: { of: Model?, time: number?, color: Color3?, ghosts: number?, width: number?, puff: string? }?
)
	local options: any = o or {}
	local body: Model = options.of or fx.caster
	local time = options.time or math.max(fx.time, 0.2)
	local ghosts = options.ghosts or 3
	for i = 1, ghosts do
		task.delay(time * (i - 1) / ghosts, function()
			fx:ghost({ of = body, color = options.color, time = 0.32, alpha = 0.45 })
		end)
	end
	fx:ribbon(function()
		return Paint.where(body) or fx.at
	end, { time = time, width = options.width or 2.4, life = 0.28, color = options.color, puff = options.puff })
end

-- Solid things ----------------------------------------------------------------------------------------------------------------------------------------

export type SolidOptions = {
	cf: CFrame?, -- its middle
	at: Vector3?, -- or: stands on the ground here
	size: Vector3?,
	color: Color3?,
	material: Enum.Material?, -- default Slate
	round: boolean?, -- a ball
	column: boolean?, -- a round column (size.Y tall)
	alpha: number?, -- default 0
	time: number?, -- default as long as the look lasts, else 1.5
	rise: number?, -- seconds it takes to come up out of the ground, default 0.15
	sink: number?, -- seconds to go, default 0.3
	on: BasePart?, -- rides this part with `cf` as offset
	spin: number?, -- degrees a second
}

local MAX_SOLIDS = 110
local solids = 0

-- A block, ball or column: ice walls, stone, metal plates, glass.
function Fx.solid(fx: Fx, o: SolidOptions): BasePart?
	if solids >= MAX_SOLIDS then
		return nil
	end
	solids += 1
	local part = Kit.part("Solid") :: Part
	local size = o.size or Vector3.new(2, 4, 1)
	part.Color, part.Material = o.color or fx.c.main, o.material or Enum.Material.Slate
	part.Transparency = o.alpha or 0
	local tip = CFrame.new()
	if o.round then
		part.Shape = Enum.PartType.Ball
	elseif o.column then
		part.Shape = Enum.PartType.Cylinder
		tip = CFrame.Angles(0, 0, math.pi / 2)
	end
	local cf = o.cf or CFrame.new((o.at or Kit.ground(fx.at)) + Vector3.new(0, size.Y / 2, 0))
	local lasts = o.time == nil and fx.lasting
	local time = o.time or if fx.lasting then math.huge else 1.5
	local rise, sink = o.rise or 0.15, o.sink or 0.3
	local ending: number? = nil
	run(time, function(_, _, age)
		if ending == nil and lasts and not fx.alive then
			ending = age
			if fx.how == "break" then
				return true
			end
		end
		local left = if ending then sink - (age - ending) elseif time < math.huge then time - age else 9
		if left <= 0 then
			return true
		end
		local up = math.min(out(math.min(1, age / math.max(rise, 0.01))), left / sink)
		local real = Vector3.new(size.X, math.max(0.05, size.Y * up), size.Z)
		if o.round then
			real = size * math.max(0.02, up)
		end
		part.Size = if o.column then Vector3.new(real.Y, real.X, real.Z) else real
		local base = if o.on and o.on.Parent then o.on.CFrame * (o.cf or CFrame.new()) else cf
		if not o.round then
			base *= CFrame.new(0, (real.Y - size.Y) / 2, 0)
		end
		part.CFrame = base * CFrame.Angles(0, math.rad(o.spin or 0) * age, 0) * tip
		return nil
	end, function()
		solids -= 1
		part:Destroy()
	end)
	return part
end

-- Pieces that fly apart and fade.
function Fx.shatter(
	fx: Fx,
	o: {
		at: Vector3?,
		amount: number?,
		size: number?,
		speed: number?,
		color: Color3?,
		material: Enum.Material?,
		area: number?,
		alpha: number?,
		time: number?,
		dir: Vector3?,
	}?
)
	local options: any = o or {}
	local at: Vector3 = options.at or fx.at
	local floor = Kit.ground(at).Y
	for _ = 1, count(fx, options.amount or 10) do
		if solids >= MAX_SOLIDS then
			return
		end
		solids += 1
		local part = Kit.part("Shard")
		local s = (options.size or 0.7) * (0.5 + math.random())
		part.Size = Vector3.new(s, s * (0.35 + math.random() * 0.4), s * (0.5 + math.random() * 0.6))
		part.Color = (options.color or fx.c.main):Lerp(if math.random() < 0.5 then fx.c.core else fx.c.deep, 0.25)
		part.Material = options.material or Enum.Material.Slate
		local alpha = options.alpha or 0
		part.Transparency = alpha
		local a, up = math.random() * TAU, 0.3 + math.random() * 0.9
		local v = (Vector3.new(math.cos(a), up, math.sin(a)) + (options.dir or Vector3.zero))
			* (options.speed or 16)
			* (0.5 + math.random() * 0.7)
		local area = options.area or 0.6
		local from = at + Vector3.new(math.random() - 0.5, math.random() * 0.5, math.random() - 0.5) * 2 * area
		local spin = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 16
		run((options.time or 0.8) * (0.7 + math.random() * 0.6), function(k, _, age)
			local p = from + v * age + Vector3.new(0, -45 * age * age, 0)
			p = Vector3.new(p.X, math.max(p.Y, floor + s * 0.2), p.Z)
			part.CFrame = CFrame.new(p) * CFrame.Angles(spin.X * age, spin.Y * age, spin.Z * age)
			part.Transparency = alpha + (1 - alpha) * math.max(0, k * 2 - 1)
			return nil
		end, function()
			solids -= 1
			part:Destroy()
		end)
	end
end

-- Broken ground: slabs that tip up round a spot and stones that fly.
function Fx.crater(fx: Fx, o: { at: Vector3?, radius: number?, amount: number?, time: number?, slabs: boolean? }?)
	local options: any = o or {}
	local floor = Kit.floor(options.at or fx.at)
	if floor then
		Kit.crater(
			floor,
			options.radius or fx.radius,
			count(fx, options.amount or 9),
			options.time or 1.6,
			options.slabs ~= false
		)
		Kit.fling(floor, count(fx, 6), 26, 1)
	end
end

-- Light, sound, camera -------------------------------------------------------------------------------------------------------------------------------------

function Fx.light(
	fx: Fx,
	o: {
		at: Vector3?,
		on: (BasePart | Model)?,
		range: number?,
		time: number?,
		color: Color3?,
		power: number?,
	}?
)
	local options: any = o or {}
	if options.on == nil and not options.time then
		return Kit.flash(options.at or fx.at, options.color or fx.c.main:Lerp(fx.c.core, 0.45), options.range or 16)
	end
	if fx.scale < 0.5 then
		return nil
	end
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness =
		options.color or fx.c.main:Lerp(fx.c.core, 0.45), options.range or 14, 0
	light.Shadows = false
	light.Parent = host(fx, options.on)
	local power = options.power or 1.1
	local fade: number? = nil
	run(options.time or math.huge, function(k, _, age)
		if fade == nil and not options.time and (not fx.alive or not fx.lasting and age > math.max(fx.time, 0.5)) then
			fade = age
		end
		light.Brightness = power * (if fade then 1 - (age - fade) / 0.3 else math.min(1, age / 0.15, (1 - k) * 4))
		return (fade ~= nil and age - fade >= 0.3) or not light.Parent
	end, function()
		light:Destroy()
	end)
	return nil
end

-- One sound at a time per role and place, at most two of the same at once.
local playing: { [string]: { number } } = {}

-- A sound role from SoundBank (or Kit), at fx.at. Quieter for what others cast.
function Fx.sound(fx: Fx, role: string, o: { at: Vector3?, volume: number?, pitch: number? }?)
	local options: any = o or {}
	local now, list = os.clock(), playing[role] or {}
	playing[role] = list
	for i = #list, 1, -1 do
		if now - list[i] > 0.3 then
			table.remove(list, i)
		end
	end
	if #list >= 2 or (#list > 0 and now - list[#list] < 0.07) then
		return
	end
	table.insert(list, now)
	local volume = (options.volume or 1) * (if fx.mine or fx.target == player.Character then 1 else 0.6)
	Kit.play(role, options.at or fx.at, { volume = volume, pitch = options.pitch })
end

-- The type's own sound: "cast", "hit", "big" or "loop".
function Fx.voice(fx: Fx, what: string, o: { at: Vector3?, volume: number?, pitch: number? }?)
	fx:sound(string.lower(fx.kind) .. "_" .. what, o)
end

-- A quiet loop that rides fx.part until the look ends.
function Fx.hum(fx: Fx, role: string?, volume: number?)
	if not fx.lasting then
		return
	end
	local handle = Kit.loop(role or (string.lower(fx.kind) .. "_loop"), fx.part, { volume = (volume or 1) * 0.8 })
	fx:onEnd(function()
		handle:stop(0.3)
	end)
end

-- Is the local player part of this (caster or target)?
function Fx.close(fx: Fx): boolean
	return fx.mine or (fx.target ~= nil and fx.target == player.Character)
end

-- Camera shake, weaker with distance. 0.15 small, 0.4 heavy, 0.7 the biggest there is.
function Fx.shake(fx: Fx, amount: number, at: Vector3?)
	Feel.shake(amount, at or fx.at, 60)
end

-- A tiny freeze of the fighters on a heavy hit.
function Fx.freeze(fx: Fx, seconds: number)
	if fx:close() then
		local models = { fx.caster }
		if fx.target then
			table.insert(models, fx.target)
		end
		Feel.hitstop(math.min(seconds, 0.09), models)
	end
end

-- Screen effects: only for the caster. Use them for the strongest moments, not for every cast.
local lastScreen = 0
local function screenFree(fx: Fx): boolean
	if not fx.mine or os.clock() - lastScreen < 1 then
		return false
	end
	lastScreen = os.clock()
	return true
end

-- One short anime impact frame.
function Fx.impact(fx: Fx)
	if screenFree(fx) then
		Cinema.impact(fx.caster)
	end
end

function Fx.lines(fx: Fx, seconds: number?)
	if fx.mine then
		Cinema.lines(fx.caster, fx.c.core, seconds or 0.25)
	end
end

-- The view pulls in a little and kicks back out.
function Fx.lens(fx: Fx, pull: number?, hold: number?, kick: number?)
	if fx.mine then
		Cinema.lens(fx.caster, pull or 4, hold or 0.15, kick or 5)
	end
end

function Fx.tint(fx: Fx, color: Color3?, strength: number?)
	if screenFree(fx) then
		Cinema.flash(fx.caster, color or fx.c.main, strength or 0.2)
	end
end

-- Ready-made moments -----------------------------------------------------------------------------------------------------------------------------------------

-- A blow landing, in the order an animator draws it: flash, streaks, ring, leftovers. size 1 light, 2 heavy, 3 finisher.
function Fx.strike(fx: Fx, o: { at: Vector3?, size: number?, dir: Vector3?, puff: string?, sound: string? }?)
	local options: any = o or {}
	local at, size = options.at or fx.at, options.size or 1
	fx:puff("glow", { at = at, amount = 1, scale = 0.7 + size * 0.7, color = fx.c.core:Lerp(fx.c.main, 0.5) })
	fx:puff(
		"streak",
		{ at = at, amount = 5 + size * 4, scale = 0.7 + size * 0.25, dir = options.dir, color = fx.c.accent }
	)
	fx:puff(options.puff or "ember", { at = at, amount = 6 + size * 5, scale = 0.8 + size * 0.2 })
	if size >= 2 then
		fx:ring({
			at = at,
			from = 0.5,
			to = 2.5 + size * 2,
			time = 0.28,
			dir = options.dir,
			color = fx.c.core:Lerp(fx.c.main, 0.5),
			thick = 0.2,
		})
		fx:shake(0.12 * size, at)
	end
	if size >= 3 then
		fx:light({ at = at, range = 22 })
		fx:impact()
	end
	fx:sound(options.sound or (string.lower(fx.kind) .. (if size >= 3 then "_big" else "_hit")), { at = at })
end

-- Light drawn into a place before something big: motes fly in, a ring closes.
function Fx.gather(fx: Fx, o: { at: Vector3?, radius: number?, time: number?, color: Color3?, puff: string? }?)
	local options: any = o or {}
	local at, radius, time = options.at or fx.at, options.radius or 5, options.time or 0.35
	fx:ring({
		at = at,
		from = radius,
		to = 0.4,
		time = time,
		color = options.color,
		alpha = { 1, 0.4, 0.2 },
		thick = 0.15,
	})
	for i = 1, count(fx, 6) do
		local way = Vector3.new(math.random() - 0.5, math.random() * 0.7 - 0.1, math.random() - 0.5).Unit
		local bend = way:Cross(Vector3.yAxis) * radius * 0.4 * (if i % 2 == 0 then 1 else -1)
		fx:ribbon(function(k)
			return at + way * radius * (1 - k) + bend * math.sin(k * math.pi)
		end, {
			time = time * (0.7 + math.random() * 0.3),
			width = 0.35,
			life = 0.15,
			color = options.color,
			core = false,
		})
	end
end

function Paint.start()
	Books.warm()
	RunService.PreRender:Connect(frame)
end

Paint.BLACK, Paint.WHITE = BLACK, WHITE

return Paint
