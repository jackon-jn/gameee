--!strict
-- Fire you hold: a small sun on a braided leash, gathered the way the held weapon calls it (Casting.STYLES `from`), then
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
type Held = {
	ball: any,
	leash: any,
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
local EMBER = Color3.fromRGB(255, 84, 14) -- a paler one turns lime on lit ground
local SOOT = Color3.fromRGB(24, 16, 14)
local DUST = Color3.fromRGB(150, 135, 115)
local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)
local REACH = 5.5 -- studs the leash stretches to in the spin of bare hands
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

-- The foot of the leash, and the point the sun hangs at (before it circles) for a sun of `size` studs.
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
	return hand, hand + UP * (size * 0.5 + 1.5), 1.1
end

-- A white ring that races out from `from` to `to` studs, lying in `frame`, and its black twin two frames later.
function Forge.ring(frame: CFrame, from: number, to: number, life: number)
	for layer, color in { WHITE_HOT, SOOT } do
		task.delay((layer - 1) * Sun.TWIN_LATE, function()
			local wide = if layer == 2 then 1.1 else 1
			Kit.shape("ring", {
				cframe = frame,
				from = Vector3.new(from * wide, 0.3, from * wide),
				to = Vector3.new(to * wide, 0.1, to * wide),
				color = color,
				material = if layer == 2 then Enum.Material.SmoothPlastic else nil,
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
	ball.body.Transparency = 0.55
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
		sun.leash.host:Destroy()
		if sun.slung then
			Kit.dropTrail(sun.slung.ribbon)
			Kit.dropTrail(sun.slung.thread)
		end
	end
end

-- It goes out: a breath of thin black smoke.
function Forge.out(caster: Model)
	local sun = suns[caster]
	if sun then
		Kit.burst(Sun.SMOKE, CFrame.new(sun.at), SOOT, sun.diameter * 0.5, 4)
		Kit.burst(Sun.SPARKS, CFrame.new(sun.at), YELLOW, 0.4, 5)
		drop(caster)
	end
end

function Forge.take(fx: Fx, grow: number, life: number)
	local caster = fx.caster
	drop(caster)
	local from = Casting.style(select(2, Weapons.held(caster))).from
	local foot, at = hold(caster, from, Sun.SMALL * Sun.HELD)
	suns[caster] = {
		ball = Forge.newBall(at),
		leash = Sun.newLeash(),
		at = foot,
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
	local foot, at = hold(caster, sun.from, swell)
	local pivot = caster:GetPivot()
	if slung.lob then
		local head = pivot.Position + UP * (3 + swell * 0.5)
		at = if sun.from == "hand" then head else at:Lerp(head, 0.35 * math.sin(u * math.pi))
	elseif sun.from == "hand" then
		-- it follows the arm's line on a stretched leash: high behind the caster, low in front
		local arm = (foot - pivot.Position) * FLAT
		local out = if arm.Magnitude > 0.3 then arm.Unit else pivot.LookVector
		at = pivot.Position + out * (1.6 + (REACH - 1.6) * math.sin(math.min(u * 1.5, 1) * math.pi / 2) + swell * 0.5)
		at += UP * (1.2 - out:Dot(pivot.LookVector))
	elseif sun.from == "beside" or sun.from == "ground" then
		local back = math.sin(u * math.pi) * 1.6
		at += pivot.LookVector * (u * u * 4 - back)
	end
	at = slung.from:Lerp(at, math.min(age / 0.08, 1))
	sun.at = at
	gone[caster] = { at = at, when = now }
	Sun.placeBall(sun.ball, at, swell, nil)
	Sun.placeLeash(sun.leash, foot, at, 1.1 + 0.5 * u)
	slung.ribbon.Position = at
	slung.thread.Position = at
end

local function step(dt: number)
	local now = os.clock()
	for caster, sun in suns do
		local humanoid = caster:FindFirstChildOfClass("Humanoid")
		if not caster.Parent or not humanoid or humanoid.Health <= 0 or now - sun.born > sun.life then
			Forge.out(caster)
		elseif sun.slung then
			sling(caster, sun, now)
		else
			local age = now - sun.born
			local grown = math.clamp(age / sun.grow, 0, 1)
			local stage = math.min(math.floor(grown * 3 + 0.001), 3)
			local throb = if stage >= 3 then 1 + 0.07 * math.sin(now * 22) else 1
			local size = Sun.SMALL + (Sun.FULL - Sun.SMALL) * (stage / 3 + (grown * 3 - stage) / 3 * 0.35)
			sun.diameter = size * throb * Sun.HELD * math.min(age / 0.15, 1)
			sun.angle += dt * (7 + 5 * grown)
			local foot, centre, wide = hold(caster, sun.from, sun.diameter)
			wide *= 0.6 + 0.6 * grown
			local angle = sun.angle
			local orbit = Vector3.new(math.cos(angle), math.sin(angle + 1) * 0.3, math.sin(angle)) * wide
			sun.at = sun.at:Lerp(centre + orbit, math.min(age / 0.2, 1))
			Sun.placeBall(sun.ball, sun.at, math.max(sun.diameter, 0.1), nil)
			Sun.placeLeash(sun.leash, foot, sun.at, 0.55 + 0.45 * grown)
			if stage > sun.stage then
				sun.stage = stage
				pop(caster, sun)
			end
			if now >= sun.nextDraw then
				sun.nextDraw = now + (if grown < 1 then 0.06 else 0.16)
				Sun.drawIn(sun.at, sun.diameter)
			end
		end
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

-- A big landing: white-hot in the middle, solid fire thrown out round it, black smoke over that, rings and a crater.
-- No see-through domes: in daylight they read as flat orange discs.
function Forge.blast(at: Vector3, radius: number)
	local ground = Kit.ground(at)
	Forge.explode(ground + UP * 1.5, radius / 3, nil)
	Kit.burst(Sun.STAR, CFrame.new(ground + UP * 2), YELLOW, radius / 3, 1)
	for index = 1, 5 do
		local angle = index / 5 * math.pi * 2 + math.random() * 0.5
		local out = Vector3.new(math.cos(angle), 0, math.sin(angle)) * radius * 0.55
		task.delay(0.02 * index, function()
			Kit.burst(Sun.BURST, CFrame.new(ground + out + UP * radius * 0.18), EMBER, radius / 5, 1)
		end)
		task.delay(0.12 + 0.03 * index, function()
			Kit.burst(Sun.BLACK, CFrame.new(ground + out * 0.7 + UP * radius * 0.3), SOOT, radius / 9, 1)
		end)
	end
	Forge.ring(CFrame.new(ground + UP * 0.3), radius * 0.8, radius * 2.6, 0.35)
	Kit.burst(Sun.SPARKS, Kit.facing(ground + UP, UP), YELLOW, 1.4, 24)
	local floor = Kit.floor(at)
	if floor and (floor.position - at).Magnitude < 6 then
		Kit.crater(floor, radius * 0.5, 12, 4, false)
		Kit.fling(floor, 9, 38, radius * 0.035)
		Kit.mark(floor, Kit.T.scorch, radius * 2.4, 6, nil, 0.1)
	end
	if Kit.nearMe(at, 30) then
		Feel.impactFrame()
	end
	if Kit.nearMe(at, 45) then
		Feel.shake(0.9)
	end
	Kit.play("fire_explosion_big", at)
	Kit.play("bass_boom", at)
end

Forge.burn = Sun.burnField

function Forge.start()
	RunService.RenderStepped:Connect(step)
end

return Forge
