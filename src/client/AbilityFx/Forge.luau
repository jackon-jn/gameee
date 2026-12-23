--!strict
-- Fire you hold: a small sun that energy streams into and fills up, gathered the way the held weapon calls it (Casting.STYLES `from`), then
-- slung and gone as a comet. Built from the pieces of the Leashed Sun (FireballFx). Local and cosmetic.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Casting = require(ReplicatedStorage.Shared.Abilities.Casting)
local Weapons = require(ReplicatedStorage.Shared.Weapons)

local FireballFx = script.Parent.Parent.FireballFx
local Feel = require(FireballFx.Feel)
local Kit = require(FireballFx.Kit)
local Sun = require(FireballFx.LeashedSun).Pieces
local Paint = require(script.Parent.Paint)

type Fx = Paint.Fx
type Mote = { part: Part, born: number, life: number, out: Vector3, axis: Vector3, size: number }
type Held = {
	ball: any,
	motes: { Mote },
	pulse: number, -- 1 when a mote has just gone in, falls to 0
	at: Vector3,
	diameter: number,
	from: string,
	born: number,
	grow: number, -- seconds until it is full
	life: number, -- seconds until it goes by itself, should the server's word get lost
	stage: number,
	angle: number,
	nextDraw: number,
	slung: { at: number, time: number, lob: boolean, from: Vector3, ribbon: Part, thread: Part }?,
}

local WHITE_HOT = Color3.fromRGB(255, 248, 215)
local YELLOW = Color3.fromRGB(255, 205, 70)
local ORANGE = Color3.fromRGB(255, 110, 30)
local AMBER = Color3.fromRGB(255, 150, 45) -- small glowing bits: YELLOW turns lime on them
local EMBER = Color3.fromRGB(255, 84, 14) -- a paler one turns lime on lit ground
local SOOT = Color3.fromRGB(24, 16, 14)
local DUST = Color3.fromRGB(150, 135, 115)
local UP = Vector3.yAxis
local MOTES = 14 -- bits of energy on their way into one sun at a time
local WAIT = 0.35 -- seconds a slung sun waits for the server's shot before it goes
local JOIN = 0.12 -- seconds a comet takes from where the sun was to its real flight

local Forge = { Sun = Sun, at = nil :: Vector3? } -- `at`: the middle of the landing circle while it shows
local suns: { [Model]: Held } = {}
local gone: { [Model]: { at: Vector3, when: number } } = setmetatable({}, { __mode = "k" }) :: any -- where a slung sun was last

-- The ground circle -----------------------------------------------------------------------------------------------------------

local disc: Part? = nil
local edge: { Part } = {}
local EDGE = 28

-- This player's own landing circle: a faint glow and a burning edge. Call each frame; nil hides it.
function Forge.circle(at: Vector3?, radius: number?)
	Forge.at = at
	if not at then
		if disc then
			disc:Destroy()
			disc = nil
			for _, piece in edge do
				piece:Destroy()
			end
			table.clear(edge)
		end
		return
	end
	local made: Part = disc or Kit.part("LandingCircle")
	if not disc then
		made.Shape = Enum.PartType.Cylinder
		made.Material = Enum.Material.Neon
		made.Color = ORANGE
		made.Transparency = 0.94
		disc = made
		for _ = 1, EDGE do
			local piece = Kit.part("LandingEdge")
			piece.Material = Enum.Material.Neon
			piece.Color = EMBER
			piece.Transparency = 0.1 -- parts start invisible
			table.insert(edge, piece)
		end
	end
	local r = radius or 5
	made.Size = Vector3.new(0.12, r * 2, r * 2)
	made.CFrame = CFrame.new(at + UP * 0.12) * CFrame.Angles(0, 0, math.pi / 2)
	local turn = os.clock() * 0.6
	local wide = math.max(0.4, (workspace.CurrentCamera.CFrame.Position - at).Magnitude * 0.014) -- still seen from far
	for index, piece in edge do
		local frame = CFrame.new(at + UP * 0.16) * CFrame.Angles(0, turn + index / EDGE * math.pi * 2, 0)
		piece.Size = Vector3.new(wide, 0.12, r * math.pi * 2 / EDGE * 1.05)
		piece.CFrame = frame * CFrame.new(r, 0, 0)
	end
end

-- Where each weapon holds it ---------------------------------------------------------------------------------------------------

local function mark(caster: Model, name: string): Vector3?
	local tool = caster:FindFirstChildOfClass("Tool")
	local handle = tool and tool:FindFirstChild("Handle")
	local at = handle and handle:FindFirstChild(name)
	if at and at:IsA("Attachment") then
		return at.WorldPosition
	end
	return if handle and handle:IsA("BasePart") then handle.Position else nil
end

-- Where the energy comes from, the point a sun of `size` studs hangs at, and how wide it circles there.
local function hold(caster: Model, from: string, size: number): (Vector3, Vector3, number)
	local pivot = caster:GetPivot()
	local hand = Kit.hand(caster, false) or pivot.Position
	if from == "blade" then -- runs up the blade and sits on its point
		local tip = mark(caster, "Tip") or hand
		return mark(caster, "Base") or hand, tip + UP * size * 0.2, 0.25
	elseif from == "tip" then
		local tip, inner = mark(caster, "Tip") or hand, mark(caster, "TipIn") or hand
		local out = tip - inner
		return inner, tip + (if out.Magnitude > 0.05 then out.Unit else UP) * size * 0.35, 0.1
	elseif from == "head" then
		local tip = mark(caster, "Tip") or hand
		return tip, tip, 0.9 + size * 0.5
	elseif from == "ground" then -- out of the ground beside the planted blade
		local beside: Vector3 = pivot:PointToWorldSpace(Vector3.new(2.6, 0, -2.4))
		local foot = Kit.ground(beside)
		return foot, foot + UP * (2.6 + size * 0.5), 0.4
	elseif from == "beside" then -- floats on its own over the open book
		local book = mark(caster, "Tip") or hand
		return book, pivot:PointToWorldSpace(Vector3.new(-2.6, 2.4 + size * 0.3, -1)), 0.3
	end
	-- just off the palm, never over the chest: on along the arm, up and a little ahead
	local shoulder = pivot:PointToWorldSpace(Vector3.new(1.5, 1, 0))
	local along = hand - shoulder
	local off = (if along.Magnitude > 0.1 then along.Unit else pivot.LookVector) + UP * 1.3 + pivot.LookVector * 0.3
	return hand, hand + off.Unit * (size * 0.5 + 0.2), 0
end

-- A ring of fire that races out from `from` to `to` studs, lying in `frame`, and a wider, darker one two frames later.
-- Never white or black: fading, those two turn into a grey rail.
function Forge.ring(frame: CFrame, from: number, to: number, life: number)
	for layer, color in { AMBER, ORANGE } do
		task.delay((layer - 1) * Sun.TWIN_LATE, function()
			local wide = if layer == 2 then 1.1 else 1
			Kit.shape("ring", {
				cframe = frame,
				from = Vector3.new(from * wide, 0.3, from * wide),
				to = Vector3.new(to * wide, 0.1, to * wide),
				color = color,
				life = life,
				alpha = { if layer == 2 then 0.3 else 0, 1 },
			})
		end)
	end
end

-- White inside and mostly flame: three hard shells in daylight read as a painted target.
function Forge.newBall(at: Vector3): any
	local ball = Sun.newBall(at)
	ball.core.Color = WHITE_HOT
	ball.body.Transparency = 0.35
	for _, ember in ball.embers do
		ember.Color = AMBER
	end
	ball.rim.Transparency = 0.93
	local light = ball.body:FindFirstChildOfClass("PointLight")
	if light then
		light.Color, light.Brightness = Color3.fromRGB(255, 190, 110), 0.8
	end
	return ball
end

-- The sun ----------------------------------------------------------------------------------------------------------------------

local function drop(caster: Model)
	local sun = suns[caster]
	if sun then
		suns[caster] = nil
		Sun.freeBall(sun.ball)
		for _, mote in sun.motes do
			mote.part:Destroy()
		end
		if sun.slung then
			Kit.dropTrail(sun.slung.ribbon)
			Kit.dropTrail(sun.slung.thread)
		end
	end
end

-- It goes out: a breath of thin black smoke.
-- Returns where it was.
function Forge.out(caster: Model): Vector3?
	local sun = suns[caster]
	if sun then
		Kit.burst(Sun.SMOKE, CFrame.new(sun.at), SOOT, sun.diameter * 0.5, 4)
		Kit.burst(Sun.SPARKS, CFrame.new(sun.at), YELLOW, 0.4, 5)
		drop(caster)
	end
	return sun and sun.at
end

function Forge.take(fx: Fx, grow: number, life: number)
	local caster = fx.caster
	drop(caster)
	local from = Casting.style(select(2, Weapons.held(caster))).from
	local foot, at = hold(caster, from, Sun.SMALL * Sun.HELD)
	suns[caster] = {
		ball = Forge.newBall(at),
		motes = {},
		pulse = 0,
		at = at,
		diameter = 0.2,
		from = from,
		born = os.clock(),
		grow = grow,
		life = life,
		stage = 0,
		angle = 0,
		nextDraw = 0,
		slung = nil,
	}
	Kit.play("fire_ignite", foot, { volume = 0.6 })
	if from == "ground" then
		Kit.burst(Sun.PUFF, CFrame.new(foot), DUST, 1, 6)
		Kit.burst(Sun.SPARKS, CFrame.new(foot), YELLOW, 0.8, 12)
	end
end

-- The body starts to throw (or lob) it: `time` seconds until it leaves.
function Forge.sling(fx: Fx, time: number, lob: boolean)
	local caster = fx.caster
	local sun = suns[caster]
	if not sun or sun.slung then
		return
	end
	sun.slung = {
		at = os.clock(),
		time = math.max(time, 0.05),
		lob = lob,
		from = sun.at,
		ribbon = Kit.trail(sun.at, ORANGE, sun.diameter * 0.6, 0.22),
		thread = Kit.trail(sun.at, WHITE_HOT, sun.diameter * 0.25, 0.16),
	}
	local root = fx.caster.PrimaryPart
	if root then
		Kit.play("fire_whoosh", root, { pitch = if lob then 0.95 else 1.2, volume = 0.7 })
		if sun.from == "hand" or sun.from == "ground" then
			Kit.burst(Sun.PUFF, CFrame.new(Kit.ground(root.Position)), DUST, 1.2, 7)
		end
	end
end

-- One of its three steps of growth: a pop, and at the last a white ring with its black twin.
local function pop(caster: Model, sun: Held)
	local at, step = sun.at, sun.stage
	Kit.burst(Sun.STAR, CFrame.new(at), YELLOW, 0.4 + 0.3 * step, 1)
	Kit.burst(Sun.SPARKS, CFrame.new(at), YELLOW, 0.6, 6 + 4 * step)
	Kit.play("fire_ignite", at, { pitch = 0.9 + 0.15 * step, volume = 0.35 })
	if step < 3 then
		return
	end
	Kit.flash(at, ORANGE, 18)
	if caster == Players.LocalPlayer.Character then
		Feel.shake(0.15)
	end
	local wide = Sun.FULL * Sun.HELD
	Forge.ring(CFrame.new(at) * CFrame.Angles(math.pi / 2, 0, 0), wide, wide * 3, 0.25)
end

local function sling(caster: Model, sun: Held, now: number)
	local slung = sun.slung :: any
	local age = now - slung.at
	if age > slung.time + WAIT then
		drop(caster)
		return
	end
	local u = math.min(age / slung.time, 1)
	local swell = sun.diameter * (1 + (1 / Sun.HELD - 1) * u)
	local _, at = hold(caster, sun.from, swell)
	local pivot = caster:GetPivot()
	if sun.from == "hand" then
		if not Kit.arm(caster, 1) then -- no arm to swing it: it draws back and whips forward by itself
			local swing = if u < 0.45
				then -2.2 * math.sin(u / 0.45 * math.pi / 2)
				else -2.2 + 6 * ((u - 0.45) / 0.55) ^ 2
			at += pivot.LookVector * swing + UP * (1.4 * math.sin(u * math.pi))
		end
	elseif slung.lob then
		at = at:Lerp(pivot.Position + UP * (3 + swell * 0.5), 0.35 * math.sin(u * math.pi))
	elseif sun.from == "beside" or sun.from == "ground" then
		local back = math.sin(u * math.pi) * 1.6
		at += pivot.LookVector * (u * u * 4 - back)
	end
	at = slung.from:Lerp(at, math.min(age / 0.08, 1))
	sun.at = at
	gone[caster] = { at = at, when = now }
	Sun.placeBall(sun.ball, at, swell, nil)
	slung.ribbon.Position = at
	slung.thread.Position = at
end

-- Energy streams in from all round and fills the sun: glowing motes that spiral into it and sparks off the palm under it.
local function feed(sun: Held, source: Vector3, grown: number, now: number)
	if now < sun.nextDraw then
		return
	end
	local filling = grown < 1
	sun.nextDraw = now + (if filling then 0.05 else 0.18)
	Sun.drawIn(sun.at, sun.diameter)
	if filling then
		Sun.drawIn(sun.at, sun.diameter)
		Kit.burst(Sun.SPARKS, Kit.facing(source, sun.at - source), YELLOW, 0.3, 1)
	end
	if #sun.motes < MOTES then
		local mote = Kit.part("Energy")
		mote.Shape = Enum.PartType.Ball
		mote.Material = Enum.Material.Neon
		mote.Color = if math.random() < 0.4 then AMBER else ORANGE
		mote.Transparency = 0
		local out = Random.new():NextUnitVector()
		table.insert(sun.motes, {
			part = mote,
			born = now,
			life = 0.38 + math.random() * 0.2,
			out = out,
			axis = out:Cross(Random.new():NextUnitVector()).Unit,
			size = 0.16 + math.random() * 0.2,
		})
	end
end

local function placeMotes(sun: Held, now: number)
	for index = #sun.motes, 1, -1 do
		local mote = sun.motes[index]
		local u = (now - mote.born) / mote.life
		if u >= 1 then
			mote.part:Destroy()
			table.remove(sun.motes, index)
			sun.pulse = 1 -- the sun swells a little with each one it takes in
		else
			local far = sun.diameter * 0.3 + (2.6 + sun.diameter * 0.3) * (1 - u * u)
			local turned = CFrame.fromAxisAngle(mote.axis, u * u * 3.5) * mote.out
			local size = mote.size * math.min(u * 5, 1) * (1.2 - 0.5 * u)
			mote.part.Size = Vector3.new(size, size, size)
			mote.part.Position = sun.at + turned * far
		end
	end
end

local function step(dt: number)
	local now = os.clock()
	for caster, sun in suns do
		local humanoid = caster:FindFirstChildOfClass("Humanoid")
		if not caster.Parent or not humanoid or humanoid.Health <= 0 or now - sun.born > sun.life then
			Forge.out(caster)
			continue
		end
		placeMotes(sun, now)
		if sun.slung then
			sling(caster, sun, now)
			continue
		end
		local age = now - sun.born
		local grown = math.clamp(age / sun.grow, 0, 1)
		local stage = math.min(math.floor(grown * 3 + 0.001), 3)
		local throb = if stage >= 3 then 1 + 0.05 * math.sin(now * 22) else 1
		-- a thin shell is there almost at once; the light inside it is what fills up
		local shell = Sun.SMALL + (Sun.FULL - Sun.SMALL) * (0.3 + 0.7 * grown)
		sun.pulse = math.max(sun.pulse - dt * 7, 0)
		sun.diameter = shell * throb * Sun.HELD * (1 - (1 - math.min(age / 0.3, 1)) ^ 3)
		sun.angle += dt * (7 + 5 * grown)
		local source, centre, wide = hold(caster, sun.from, sun.diameter)
		local orbit = Vector3.new(math.cos(sun.angle), math.sin(sun.angle + 1) * 0.3, math.sin(sun.angle)) * wide
		sun.at = centre + orbit
		Sun.placeBall(sun.ball, sun.at, math.max(sun.diameter, 0.1), nil)
		local core = math.max(sun.diameter, 0.1) * (0.12 + 0.4 * grown + 0.08 * sun.pulse)
		sun.ball.core.Size = Vector3.new(core, core, core)
		if stage > sun.stage then
			sun.stage = stage
			pop(caster, sun)
		end
		feed(sun, source, grown, now)
	end
end

-- In flight --------------------------------------------------------------------------------------------------------------------

-- A burning ball of `diameter` studs on fx.part, with a flame ribbon and a white thread behind it, until the look ends.
function Forge.comet(fx: Fx, diameter: number)
	local caster = fx.caster
	local was = gone[caster]
	gone[caster] = nil
	drop(caster)
	local start = fx.part.Position
	local off = if was and os.clock() - was.when < 0.2 then was.at - start else Vector3.zero
	if off.Magnitude > 14 then
		off = Vector3.zero
	end
	local ball = Forge.newBall(start + off)
	local ribbon = Kit.trail(start + off, ORANGE, diameter * 1.1, 0.3)
	local thread = Kit.trail(start + off, WHITE_HOT, diameter * 0.45, 0.2)
	Kit.burst(Sun.STAR, CFrame.new(start + off), YELLOW, 0.4 + diameter * 0.2, 1)
	Kit.burst(Sun.SPARKS, Kit.facing(start + off, fx.dir), YELLOW, 0.8, 10)
	local nextShed = 0
	fx:each(nil, function(_, _, age)
		local at = fx.part.Position + off * math.max(0, 1 - age / JOIN)
		Sun.placeBall(ball, at, diameter * (1 + 0.05 * math.sin(age * 40)), fx.dir)
		ribbon.Position = at
		thread.Position = at
		if age >= nextShed then
			nextShed = age + 0.05
			Kit.burst(Sun.SPARKS, Kit.facing(at, -fx.dir), YELLOW, 0.5, 1)
		end
		return nil
	end)
	fx:onEnd(function()
		Sun.freeBall(ball)
		Kit.dropTrail(ribbon)
		Kit.dropTrail(thread)
	end)
end

Forge.explode = Sun.explode

Forge.burn = Sun.burnField

function Forge.start()
	RunService.RenderStepped:Connect(step)
end

return Forge
