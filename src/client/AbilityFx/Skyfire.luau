--!strict
-- Fire from above: the burning ring that opens in the sky, what falls out of it, and the body that dives as a meteor.
-- Every bright shape has a black twin that comes a little late. Built on Forge and the pieces of the Leashed Sun.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Casting = require(ReplicatedStorage.Shared.Abilities.Casting)

local FireballFx = script.Parent.Parent.FireballFx
local Kit = require(FireballFx.Kit)
local Feel = require(FireballFx.Feel)
local Blaze = require(script.Parent.Blaze)
local Forge = require(script.Parent.Forge)
local Paint = require(script.Parent.Paint)

type Fx = Paint.Fx
type Hoop = { part: Part, attachments: { Attachment }, beams: { Beam } }
type Comet = { ball: any?, trails: { Part }, wake: Blaze.Wake? }

local WHITE_HOT = Color3.fromRGB(255, 248, 215)
local YELLOW = Color3.fromRGB(255, 205, 70)
local EMBER = Color3.fromRGB(255, 84, 14) -- circles on the ground: a paler one turns lime
local ORANGE = Color3.fromRGB(255, 110, 30)
local SOOT = Color3.fromRGB(24, 16, 14)
local DUST = Color3.fromRGB(150, 135, 115)
local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)
local ARC = 0.5523 -- how far a quarter circle's control points lie, as a share of its radius
local OWN_TAIL = 6 -- studs of fire a falling player sees behind their own body
local OPEN, CLOSE = 0.4, 0.35 -- seconds the ring takes to open and to fall shut
local SKY = Casting.SKY -- studs up to the ring
local WIDE = 1.5 -- the ring in the sky against its circle on the ground

local Sun = Forge.Sun

local Skyfire = {}

-- Pieces -----------------------------------------------------------------------------------------------------------------------

-- A lying circle of fire: four quarter arcs that always turn their width to the camera.
local function newHoop(texture: string, color: Color3, emission: number, brightness: number, speed: number): Hoop
	local part = Kit.part("Hoop")
	local attachments: { Attachment }, beams: { Beam } = {}, {}
	for index = 1, 4 do
		local attachment = Instance.new("Attachment")
		attachment.Parent = part
		attachments[index] = attachment
	end
	for index = 1, 4 do
		local beam = Instance.new("Beam")
		beam.Attachment0, beam.Attachment1 = attachments[index], attachments[index % 4 + 1]
		beam.FaceCamera = true
		beam.Segments = 18
		beam.Texture = texture
		beam.TextureMode = Enum.TextureMode.Wrap
		beam.TextureSpeed = speed
		beam.Color = ColorSequence.new(color)
		beam.LightEmission = emission
		beam.LightInfluence = 0
		beam.Brightness = brightness
		beam.Parent = part
		beams[index] = beam
	end
	return { part = part, attachments = attachments, beams = beams }
end

local function placeHoop(hoop: Hoop, centre: Vector3, radius: number, width: number, alpha: number, turn: number)
	hoop.part.CFrame = CFrame.new(centre)
	for index, attachment in hoop.attachments do
		local angle = (index - 1) * math.pi / 2 + turn
		local out = Vector3.new(math.cos(angle), 0, math.sin(angle))
		-- its X axis runs along the circle: a beam leaves and arrives along it
		attachment.CFrame = CFrame.fromMatrix(out * radius, Vector3.new(-out.Z, 0, out.X), UP)
	end
	local arc = radius * math.pi / 2
	for _, beam in hoop.beams do
		beam.CurveSize0, beam.CurveSize1 = radius * ARC, radius * ARC
		beam.Width0, beam.Width1 = width, width
		beam.TextureLength = math.max(arc / math.max(math.floor(arc / (width * 2.5) + 0.5), 1), 0.5)
		beam.Transparency = NumberSequence.new(math.clamp(alpha, 0, 1))
	end
end

-- Something that burns through the air: a ball if it has a size, a wide flame, a white thread in it and black behind it.
local function newComet(at: Vector3, width: number, life: number, ball: boolean): Comet
	local soot = Kit.trail(at, SOOT, width * 1.3, life * 1.5)
	local trail = soot:FindFirstChildOfClass("Trail")
	if trail then
		trail.LightEmission = 0
		trail.Color = ColorSequence.new(SOOT)
		trail.Transparency = NumberSequence.new(0.35, 1)
	end
	return {
		ball = if ball then Forge.newBall(at) else nil,
		wake = if ball then Blaze.wake(at, width, math.clamp(width / 3, 0.5, 1.4)) else nil,
		trails = { soot, Kit.trail(at, ORANGE, width, life), Kit.trail(at, WHITE_HOT, width * 0.4, life * 0.7) },
	}
end

local function placeComet(comet: Comet, at: Vector3, diameter: number, dir: Vector3)
	if comet.ball then
		Sun.placeBall(comet.ball, at, diameter, dir)
	end
	if comet.wake then
		Blaze.follow(comet.wake, at, dir)
	end
	for _, trail in comet.trails do
		trail.Position = at - dir * diameter * 0.3
	end
end

local function dropComet(comet: Comet)
	if comet.ball then
		Sun.freeBall(comet.ball)
	end
	if comet.wake then
		Blaze.endWake(comet.wake)
	end
	for _, trail in comet.trails do
		Kit.dropTrail(trail)
	end
end

-- The dark spot under something that falls: it closes in and darkens until the thing is there.
local function shadow(fx: Fx, at: Vector3, radius: number, time: number)
	local spot = Kit.part("Shadow")
	spot.Shape = Enum.PartType.Cylinder
	spot.Material = Enum.Material.SmoothPlastic
	spot.Color = SOOT
	local floor = Kit.ground(at + UP)
	fx:each(time, function(k)
		local wide = radius * 2 * (1.25 - 0.95 * k)
		spot.Size = Vector3.new(0.1, wide, wide)
		spot.CFrame = CFrame.new(floor + UP * 0.1) * CFrame.Angles(0, 0, math.pi / 2)
		spot.Transparency = 0.8 - 0.45 * k
		return nil
	end, function()
		spot:Destroy()
	end)
end

-- The ring in the sky ------------------------------------------------------------------------------------------------------------

-- Fire climbs from the caster to where the ring will open.
function Skyfire.flare(fx: Fx)
	local from = Kit.hand(fx.caster, false) or fx.at
	local flat = (fx.to - from) * FLAT
	local to = from + flat * math.min(1, 60 / math.max(flat.Magnitude, 1)) + UP * SKY
	local comet = newComet(from, 1.3, 0.35, true)
	Kit.burst(Sun.STAR, CFrame.new(from), YELLOW, 1, 1)
	Kit.burst(Sun.SPARKS, Kit.facing(from, UP), YELLOW, 0.8, 12)
	Forge.ring(CFrame.new(from), 1, 10, 0.25)
	Kit.play("fireball_launch", from, { volume = 0.5, pitch = 1.15 })
	local root, eye = fx.caster.PrimaryPart, workspace.CurrentCamera.CFrame
	if fx.mine and root then -- a glance up after the flare: that is where the ring opens
		local low = eye.Position - eye.LookVector * Vector3.new(2.5, 0, 2.5) -- never lower: that is inside a step
		Feel.shot(fx.caster, {
			{ t = 0, eye = eye.Position, focus = eye.Position + eye.LookVector * 30, fov = 70 },
			{ t = 0.2, eye = low, focus = root.Position:Lerp(to, 0.5), fov = 84 },
			{ t = 0.8, eye = low, focus = root.Position:Lerp(to, 0.8), fov = 82 },
		}, 0.95)
	end
	local was = from
	fx:each(0.5, function(k)
		local at = from:Lerp(to, k) + UP * math.sin(k * math.pi) * 10
		placeComet(comet, at, 1.4, if (at - was).Magnitude > 0.05 then (at - was).Unit else UP)
		was = at
		return nil
	end, function()
		dropComet(comet)
	end)
end

-- Opens with a snap, breathes, sheds embers, follows the aim, and falls shut when the look ends. For its own caster it
-- hangs over the ground circle (Forge.circle), which moves the way the server moves the real one.
function Skyfire.ring(fx: Fx)
	local ground = fx.at
	local up = ((fx.data.sky or (ground + UP * SKY)) :: Vector3) - ground
	local radius = fx.radius
	local black = newHoop(Kit.T.flameStrip, SOOT, 0, 1, 1.1)
	local body = newHoop(Kit.T.flameStrip, ORANGE, 0.75, 3, 1.6)
	local core = newHoop(Kit.T.ray, WHITE_HOT, 1, 6, 0)
	local brand = newHoop(Kit.T.flameStrip, EMBER, 0.5, 2.5, 0.4)
	local late = 0 -- the twin's scale, two frames behind
	local nextShed, nextHalo = 0, 0.6
	local near = Kit.nearMe(ground, 140)
	local riders = Blaze.riders(ground + up, 1)
	local function draw(scale: number, heat: number, age: number, dt: number)
		local sky, turn = ground + up, age * 0.5
		local wide = math.max(radius * WIDE * scale, 0.5)
		Blaze.ride(riders, sky, wide, turn)
		late += (scale - late) * math.min(1, dt / Sun.TWIN_LATE)
		placeHoop(core, sky, wide, 1.6 + 3 * heat, 0, turn)
		placeHoop(body, sky, wide, 7 + 4 * heat, 0.1, turn)
		placeHoop(black, sky + UP * 0.8, math.max(radius * WIDE * 1.1 * late, 0.5), 10, 0.3, turn)
		local glow = if fx.mine and fx.alive then 1 else 0.35 + 0.15 * math.sin(age * 9)
		placeHoop(brand, Kit.ground(ground + UP * 3) + UP * 0.25, radius, 0.7, glow, -turn)
	end
	Kit.play("fire_ignite", ground + up, { volume = 0.8, pitch = 0.7 })
	Kit.play("fire_whoosh", ground + up, { volume = 0.6, pitch = 0.75 })
	Kit.burst(Sun.STAR, CFrame.new(ground + up), YELLOW, 5, 1)
	Kit.flash(ground + up, ORANGE, 55)
	Forge.ring(CFrame.new(ground + up), radius, radius * 4.5, 0.4)
	Kit.shape("ball", {
		cframe = CFrame.new(ground + up),
		from = Vector3.one * 3,
		to = Vector3.one * 16,
		color = WHITE_HOT,
		life = 0.16,
		alpha = { 0, 1 },
	})
	Kit.play("bass_boom", ground + up, { volume = 0.5, pitch = 0.7 })
	if near then
		Blaze.sky("warm", 0.35, 8)
		Feel.shake(0.35)
	end
	local clock = 0
	fx:each(nil, function(_, dt, age)
		clock = age
		local goal = (fx.mine and Forge.at) or fx.data.goal
		if goal then
			ground = ground:Lerp(goal, 1 - math.exp(-10 * dt))
		end
		fx.at = ground
		local u = math.min(age / OPEN, 1) - 1
		local pop = 1 + 2.9 * u ^ 3 + 1.9 * u ^ 2
		draw(pop * (1 + 0.025 * math.sin(age * 7)), math.max(0, 1 - age / OPEN), age, dt)
		if age > nextShed then
			nextShed = age + 0.05 / fx.scale
			local a = math.random() * math.pi * 2
			local out = Vector3.new(math.cos(a), 0, math.sin(a))
			local at = ground + up + out * radius * WIDE
			local along = Vector3.new(-out.Z, 0.35, out.X)
			Kit.burst(Sun.FLAME, Kit.facing(at, along), ORANGE, 2.6, 1)
			if math.random() < 0.5 then
				Kit.burst(Sun.SPARKS, Kit.facing(at, -UP), YELLOW, 0.9, 1)
			end
		end
		if age > nextHalo then -- it beats: a halo leaves the ring
			nextHalo = age + 0.9
			Forge.ring(CFrame.new(ground + up), radius * WIDE * 2, radius * WIDE * 3.1, 0.5)
		end
		return nil
	end)
	fx:onEnd(function()
		fx:each(CLOSE, function(k, dt)
			draw(1 - k * k, k, clock + k * CLOSE, dt)
			return nil
		end, function()
			Blaze.unride(riders)
			for _, hoop in { black, body, core, brand } do
				hoop.part:Destroy()
			end
			Kit.burst(Sun.STAR, CFrame.new(ground + up), YELLOW, 4, 1)
		end)
	end)
end

-- A small meteor out of the ring's edge.
function Skyfire.stone(fx: Fx)
	local a = math.random() * math.pi * 2
	local from = (Paint.where(fx.data.from) or (fx.at + UP * SKY)) + Vector3.new(math.cos(a), 0, math.sin(a)) * 15
	local to, was = fx.at + UP, from
	local size = fx.radius * 0.36
	local comet = newComet(from, size * 1.1, 0.22, true)
	shadow(fx, fx.at, fx.radius, fx.time)
	Kit.play("whoosh_light", from, { volume = 0.35, pitch = 0.7 })
	fx:each(fx.time, function(k)
		local at = from:Lerp(to, k * (0.45 + 0.55 * k))
		placeComet(comet, at, size, if (at - was).Magnitude > 0.05 then (at - was).Unit else -UP)
		was = at
		return nil
	end, function()
		dropComet(comet)
	end)
end

function Skyfire.stoneHit(fx: Fx)
	local at = Kit.ground(fx.at + UP)
	Forge.explode(at + UP, fx.radius * 0.42, -UP)
	Blaze.impact(at, fx.radius, 0.5)
	Kit.play("fire_explosion_small", at, { volume = 0.45, pitch = 0.95 })
end

-- The ring's whole fire gathers into one ball and comes down. fx ends by itself when it lands.
function Skyfire.fall(fx: Fx)
	local ground = Kit.ground(fx.at + UP * 2)
	local from = Paint.where(fx.data.from) or (ground + UP * SKY)
	local size = fx.radius * 0.62
	local wait = CLOSE * 0.7
	local brand = newHoop(Kit.T.flameStrip, EMBER, 0.5, 2.5, 0.8)
	shadow(fx, ground, fx.radius, fx.time)
	local comet: Comet? = nil
	Kit.play("whoosh_heavy", from, { volume = 0.8, pitch = 0.55 })
	if fx.mine then -- the caster looks up, sees the ball leave the sky and follows it down
		local eye = workspace.CurrentCamera.CFrame
		local low = eye.Position - eye.LookVector * Vector3.new(3, 0, 3)
		Feel.shot(fx.caster, {
			{ t = 0, eye = eye.Position, focus = eye.Position + eye.LookVector * 30, fov = 70 },
			{ t = wait, eye = low, focus = ground:Lerp(from, 0.75), fov = 86 },
			{ t = wait + (fx.time - wait) * 0.55, eye = low, focus = ground:Lerp(from, 0.5), fov = 86 },
			{ t = fx.time, eye = low, focus = ground + UP * size * 0.6, fov = 80 },
			{ t = fx.time + 0.35, eye = eye.Position, focus = eye.Position + eye.LookVector * 30, fov = 70 },
		}, fx.time + 0.35)
	end
	fx:each(fx.time, function(k, _, age)
		placeHoop(brand, ground + UP * 0.3, fx.radius, 0.8 + 0.8 * k, 0.15 + 0.15 * math.sin(age * 24), age)
		if age < wait then
			return nil
		end
		local mine = comet
		if not mine then
			mine = newComet(from, size * 1.15, 0.4, true)
			comet = mine
			Kit.burst(Sun.STAR, CFrame.new(from), YELLOW, size, 1)
			Forge.ring(CFrame.new(from), size, size * 4, 0.3)
			if Kit.nearMe(ground, 60) then
				Feel.speedLines(fx.time - age, 0.5)
			end
		end
		local t = (age - wait) / (fx.time - wait)
		local at = from:Lerp(ground + UP * size * 0.3, t * t)
		placeComet(mine :: Comet, at, size * math.min(1, 0.3 + t * 3), -UP)
		Kit.burst(Sun.SPARKS, Kit.facing(at, UP), YELLOW, 1.4, 1)
		return nil
	end, function()
		if comet then
			dropComet(comet)
		end
		brand.part:Destroy()
		fx:stop()
	end)
end

-- The big one lands: the blast, a column of fire, a ring, and a stalk of black smoke.
function Skyfire.pour(fx: Fx)
	local at, r = Kit.ground(fx.at + UP * 2), fx.radius
	Kit.shape("ball", { -- a column of light, thin and gone at once
		cframe = CFrame.new(at + UP * 30),
		from = Vector3.new(r * 0.5, 70, r * 0.5),
		to = Vector3.new(0.4, 110, 0.4),
		color = WHITE_HOT,
		life = 0.3,
		alpha = { 0, 0.4, 1 },
	})
	Blaze.blast(at, r, 1.6)
	if Kit.nearMe(at, 140) then
		Blaze.sky("blast", 0)
		task.delay(0.07, Blaze.sky, "ashen", 0.45, 1.8)
		Feel.zoomKick(9, 0.5)
	end
	task.delay(0.22, function() -- the second blast, higher and wider
		Kit.burst(Sun.BURST, CFrame.new(at + UP * r * 0.9), ORANGE, r / 2.6, 2)
		Kit.burst(Sun.STAR, CFrame.new(at + UP * r * 0.9), YELLOW, r / 3, 1)
		Forge.ring(CFrame.new(at + UP * r * 0.9), r, r * 4, 0.4)
	end)
	Kit.play("ground_crack", at, { volume = 0.6 })
	task.delay(0.3, Kit.play, "rock_debris", at, { volume = 0.6 })
end

-- Burning ground nearby is drawn up into the ring.
function Skyfire.rise(fx: Fx)
	local from = Paint.where(fx.data.from) or fx.at
	local bend = Vector3.new(math.random() - 0.5, 0, math.random() - 0.5) * 16
	local comet = newComet(from, 1.8, 0.4, false)
	Kit.burst(Sun.SPARKS, Kit.facing(from, UP), YELLOW, 1, 8)
	fx:each(0.6, function(k)
		placeComet(comet, from:Lerp(fx.at, k * k) + bend * math.sin(k * math.pi), 1, UP)
		return nil
	end, function()
		dropComet(comet)
	end)
end

-- The dive ------------------------------------------------------------------------------------------------------------------------

local divers: { [Model]: { lit: boolean } } = {}

-- The blast that throws the body up.
function Skyfire.stamp(fx: Fx)
	local at, r = Kit.ground(fx.at + UP), fx.radius
	Forge.explode(at + UP, r * 0.35, UP)
	Kit.burst(Sun.BURST, CFrame.new(at + UP), ORANGE, r / 3, 2)
	Kit.burst(Sun.BLACK, CFrame.new(at + UP), SOOT, r / 7, 3)
	Forge.ring(CFrame.new(at + UP * 0.3), r * 0.6, r * 2.6, 0.32)
	Kit.burst(Sun.PILLAR, Kit.facing(at, UP), ORANGE, r / 5, 10)
	Kit.burst(Sun.PUFF, CFrame.new(at), DUST, 1.6, 12)
	local floor = Kit.floor(at + UP)
	if floor then
		Kit.crater(floor, r * 0.5, 9, 3, true)
		Kit.fling(floor, 6, 34, 0.4)
		Kit.mark(floor, Kit.T.crack, r * 1.8, 3, ORANGE, 0.15)
	end
	fx:shake(0.4, at)
	Kit.play("fire_explosion_small", at, { volume = 0.8, pitch = 0.85 })
	Kit.play("fireball_launch", at, { volume = 0.7, pitch = 0.8 })
end

-- A jet of fire behind the body all the way. Lit, a burning ball with the diver in it.
function Skyfire.dive(fx: Fx)
	local root = fx.caster.PrimaryPart
	if not root then
		return
	end
	local me = { lit = false }
	divers[fx.caster] = me
	-- the camera falls right behind its own diver: fire left in the air there would fly through it and fill the screen
	local mine = fx.caster == Players.LocalPlayer.Character
	local jet = newComet(root.Position - UP * 3, 4.5, 0.6, false)
	local fire: Comet? = nil
	local nextShed, nextDraw, nextHalo, rings, tipped, heat = 0, 0, 0, 0, false, 0.5
	local dir = UP
	fx:each(Casting.RISE + Casting.HOVER + 2.5, function(_, dt, age)
		if divers[fx.caster] ~= me or not root.Parent or fx.caster:GetAttribute("Diving") == nil and age > 1 then
			return true
		end
		local speed = root.AssemblyLinearVelocity
		if speed.Magnitude > 8 then
			dir = dir:Lerp(speed.Unit, math.min(1, dt * 14))
			dir = if dir.Magnitude > 0.05 then dir.Unit else speed.Unit
		end
		local at = root.Position
		placeComet(jet, at - dir * 2.6, 0, dir)
		if mine and tipped then
			for _, part in jet.trails do
				local trail = part:FindFirstChildOfClass("Trail")
				if trail then
					trail.Lifetime = math.clamp(OWN_TAIL / math.max(speed.Magnitude, 1), 0.03, 0.3)
				end
			end
		elseif age > nextShed then
			nextShed = age + 0.016 / fx.scale
			Kit.burst(Sun.FLAME, Kit.facing(at - dir * 3, -dir), ORANGE, 2, 1)
			Kit.burst(Sun.SPARKS, Kit.facing(at - dir * 3, -dir), YELLOW, 0.8, 1)
		end
		if rings == 0 and age > 0.16 then -- it breaks through one ring on the way up
			rings += 1
			Forge.ring(CFrame.lookAlong(at, dir, Vector3.xAxis) * CFrame.Angles(math.pi / 2, 0, 0), 2, 8, 0.22)
		end
		if not tipped and me.lit then
			tipped = true
			fx:lines(0.5)
			Kit.play("whoosh_heavy", root, { volume = 0.5, pitch = 0.8 })
		end
		if age > Casting.RISE and not me.lit then -- it hangs: fire is drawn in from all round and gathers under the feet
			if age > nextDraw then
				nextDraw = age + 0.05
				Sun.drawIn(at - UP * 3, 3)
				Kit.burst(Sun.SPARKS, Kit.facing(at - UP * 3, -UP), YELLOW, 0.6, 1)
			end
			if age > nextHalo then
				nextHalo = age + 0.7
				Forge.ring(CFrame.new(at - UP * 2), 9, 2, 0.45)
			end
		end
		if me.lit then -- the fire swallows the whole body
			local ball = fire
			if not ball then
				ball = newComet(at, 2.8, if mine then 0.05 else 0.3, true)
				fire = ball
			end
			heat += (6.4 - heat) * math.min(1, dt * 12)
			placeComet(ball :: Comet, at + dir * 1.6, heat, dir)
		end
		return nil
	end, function()
		dropComet(jet)
		if fire then
			dropComet(fire)
		end
	end)
end

function Skyfire.ignite(fx: Fx)
	local me, root = divers[fx.caster], fx.caster.PrimaryPart
	if not me or not root then
		return
	end
	me.lit = true
	if fx.caster ~= Players.LocalPlayer.Character then
		shadow(fx, fx.at, 12, fx.time) -- others see where it comes down
	else
		Feel.zoomKick(-16, fx.time + 0.35)
		Feel.vignette(ORANGE, fx.time + 0.2, 0.35)
	end
	Kit.burst(Sun.STAR, CFrame.new(root.Position), YELLOW, 3, 1)
	Kit.burst(Sun.SPARKS, Kit.facing(root.Position, UP), YELLOW, 1.4, 20)
	Kit.flash(root.Position, ORANGE, 30)
	Forge.ring(CFrame.new(root.Position), 4, 26, 0.4)
	fx:lines(fx.time)
	Kit.play("fire_ignite", root, { volume = 0.9, pitch = 0.8 })
end

function Skyfire.diveEnd(fx: Fx)
	divers[fx.caster] = nil
end

-- What is left where something big came down: a burning crater.
function Skyfire.crater(fx: Fx)
	local floor = Kit.floor(fx.at)
	if floor then
		Kit.crater(floor, fx.radius * 0.9, 10, fx.time, true)
		Kit.mark(floor, Kit.T.crack, fx.radius * 2.4, fx.time + 0.5, ORANGE, 0.1)
	end
	Forge.burn(fx.at, fx.radius, fx.time)
end

return Skyfire
