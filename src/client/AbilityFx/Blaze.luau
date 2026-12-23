--!strict
-- The big layers of fire: tongues, soot and embers that ride something, the sky that turns warm, and an impact built in
-- order: flash, dark cut, rings and streaks, a body of fire that keeps growing, smoke, then ash. Built on Forge and Kit.
local Lighting = game:GetService("Lighting")
local TweenService = game:GetService("TweenService")

local FireballFx = script.Parent.Parent.FireballFx
local Feel = require(FireballFx.Feel)
local Kit = require(FireballFx.Kit)
local Flames = require(script.Parent.Flames)
local Forge = require(script.Parent.Forge)

type Rider = { unit: Kit.Unit, angle: number, kind: string }
export type Wake = { units: { Kit.Unit } }

local WHITE_HOT = Color3.fromRGB(255, 248, 215)
local YELLOW = Color3.fromRGB(255, 205, 70)
local ORANGE = Color3.fromRGB(255, 110, 30)
local SOOT = Color3.fromRGB(24, 16, 14)
local UP = Vector3.yAxis
local T = Kit.T
local Sun = Forge.Sun

local TONGUE: Kit.Spec = {
	texture = T.flameLoop,
	size = { 5, 8, 2.5 },
	life = { 0.45, 0.7 },
	speed = { 7, 13 },
	spread = 18,
	rot = { -20, 20 },
	emission = 0.6,
	brightness = 3,
	shades = { 0.5, 0, -0.55 },
	alpha = { 0, 0.1, 1 },
	flipbook = false,
}
local SOOT_ROLL: Kit.Spec = {
	texture = T.smoke,
	size = { 6, 11, 14 },
	life = { 1.1, 1.6 },
	speed = { 2, 5 },
	spread = 40,
	rot = { 0, 360 },
	rotSpeed = { -25, 25 },
	emission = 0,
	brightness = 1,
	shades = { 0.1, 0, 0 },
	alpha = { 0.45, 0.6, 1 },
	zOffset = -3,
}
local RAIN: Kit.Spec = {
	texture = T.dot, -- the streak picture is a wedge: large, it reads as a flying triangle
	stretch = 1.6,
	size = { 0.6, 0.45, 0 },
	life = { 0.9, 1.5 },
	speed = { 20, 45 },
	spread = 25,
	accel = Vector3.new(0, -30, 0),
	emission = 1,
	brightness = 4,
	shades = { 0.3, 0, -0.4 },
	orient = Enum.ParticleOrientation.VelocityParallel,
}
-- flame torn off something that flies
local TORN: Kit.Spec = {
	texture = T.flameLoop,
	size = { 1.3, 1.7, 0.3 },
	life = { 0.22, 0.42 },
	speed = { 1, 7 },
	spread = 30,
	rot = { 0, 360 },
	rotSpeed = { -300, 300 },
	emission = 0.6,
	brightness = 2.6,
	shades = { 0.4, 0, -0.5 },
	alpha = { 0, 0.1, 1 },
	flipbook = false,
}
local DRAG: Kit.Spec = {
	texture = T.smoke,
	size = { 0.9, 1.7, 2.3 },
	life = { 0.5, 0.9 },
	speed = { 0, 2 },
	rot = { 0, 360 },
	rotSpeed = { -60, 60 },
	emission = 0,
	brightness = 1,
	shades = { 0.1, 0, 0 },
	alpha = { 0.4, 0.6, 1 },
	zOffset = -1,
}
local STREAK: Kit.Spec = {
	texture = T.dot, -- the streak picture is a wedge: large, it reads as a flying triangle
	stretch = 1.6,
	size = { 0.7, 0.45, 0 },
	life = { 0.25, 0.55 },
	speed = { 60, 150 },
	spread = 80,
	drag = 7,
	emission = 1,
	brightness = 6,
	shades = { 0.6, 0.1, -0.4 },
	orient = Enum.ParticleOrientation.VelocityParallel,
}
local EMBER_RISE: Kit.Spec = {
	texture = T.dot,
	size = { 0.35, 0.25, 0 },
	life = { 0.9, 2 },
	speed = { 8, 30 },
	spread = 65,
	drag = 1.6,
	accel = Vector3.new(0, 5, 0),
	emission = 1,
	brightness = 5,
	shades = { 0.5, 0, -0.4 },
}
-- free explosion sheet by aehser (docs/CREDITS.md)
local BOOM: Kit.Spec = {
	texture = Kit.T.boom,
	size = { 2, 3.4, 4.2 },
	life = { 0.7, 1 },
	speed = { 1, 4 },
	rot = { 0, 360 },
	emission = 0.35,
	brightness = 2.4,
	shades = { 0.5, 0.1, -0.5 },
	alpha = { 0, 0.05, 0.4, 1 },
	zOffset = 2,
}
local ASH: Kit.Spec = {
	texture = T.dot,
	size = { 0.22, 0.2, 0 },
	life = { 2, 3 },
	speed = { 2, 6 },
	spread = 180,
	accel = Vector3.new(0, -3, 0),
	drag = 1,
	emission = 0.5,
	brightness = 2,
	shades = { 0.1, -0.3, -0.8 },
}

local Blaze = {}

-- Riders: fire on a ring -------------------------------------------------------------------------------------------------------

-- `share` 1: the big ring in the sky.
function Blaze.riders(at: Vector3, share: number): { Rider }
	local riders: { Rider } = {}
	local function add(kind: string, spec: Kit.Spec, amount: number, color: Color3, rate: number)
		for i = 1, amount do
			local unit = Kit.stream(spec, CFrame.new(at), color, share, rate)
			table.insert(riders, { unit = unit, angle = i / amount * math.pi * 2, kind = kind })
		end
	end
	add("tongue", TONGUE, 9, ORANGE, 9)
	add("soot", SOOT_ROLL, 5, SOOT, 3)
	add("rain", RAIN, 4, ORANGE, 14)
	return riders
end

function Blaze.ride(riders: { Rider }, centre: Vector3, radius: number, turn: number)
	for _, rider in riders do
		local angle = rider.angle + turn
		local out = Vector3.new(math.cos(angle), 0, math.sin(angle))
		local at = centre + out * radius
		rider.unit.attachment.WorldCFrame = if rider.kind == "rain"
			then Kit.facing(centre + out * radius * 0.6, -UP)
			elseif rider.kind == "soot" then Kit.facing(at + UP * 3, out + UP)
			else Kit.facing(at, out * 0.7 + UP)
	end
end

function Blaze.unride(riders: { Rider })
	for _, rider in riders do
		Kit.finish(rider.unit)
	end
end

-- A wake: flame, soot and sparks torn off something that burns through the air ---------------------------------------------------------------

function Blaze.wake(at: Vector3, size: number, thick: number): Wake
	local frame = CFrame.new(at)
	return {
		units = {
			Kit.stream(TORN, frame, ORANGE, size, 55 * thick),
			Kit.stream(DRAG, frame, SOOT, size, 26 * thick),
			Kit.stream(Sun.SPARKS, frame, YELLOW, math.sqrt(size) * 0.8, 28 * thick),
		},
	}
end

function Blaze.follow(wake: Wake, at: Vector3, dir: Vector3)
	for _, unit in wake.units do
		unit.attachment.WorldCFrame = Kit.facing(at, -dir)
	end
end

function Blaze.endWake(wake: Wake)
	for _, unit in wake.units do
		Kit.finish(unit)
	end
end

-- The sky ----------------------------------------------------------------------------------------------------------------------

type Mood = { TintColor: Color3, Brightness: number, Saturation: number, Contrast: number }
local NEUTRAL: Mood = { TintColor = Color3.new(1, 1, 1), Brightness = 0, Saturation = 0, Contrast = 0 }
local MOODS: { [string]: Mood } = {
	neutral = NEUTRAL,
	warm = { TintColor = Color3.fromRGB(255, 222, 190), Brightness = 0.02, Saturation = 0.15, Contrast = 0.1 },
	blast = { TintColor = Color3.fromRGB(255, 236, 200), Brightness = 0.22, Saturation = 0.1, Contrast = 0.2 },
	ashen = { TintColor = Color3.fromRGB(226, 214, 210), Brightness = 0, Saturation = -0.25, Contrast = 0.06 },
}
local grade: ColorCorrectionEffect? = nil
local moodId = 0

-- Every screen near turns to `mood` in `seconds`, and back by itself after `hold`.
function Blaze.sky(mood: string, seconds: number, hold: number?)
	local effect: ColorCorrectionEffect
	if grade and grade.Parent then
		effect = grade
	else
		effect = Instance.new("ColorCorrectionEffect")
		effect.Name = "BlazeSky"
		effect.Parent = Lighting
		grade = effect
	end
	moodId += 1
	local id = moodId
	TweenService:Create(effect, TweenInfo.new(seconds, Enum.EasingStyle.Sine), MOODS[mood] :: any):Play()
	if hold then
		task.delay(hold, function()
			if moodId == id then
				Blaze.sky("neutral", 0.9)
			end
		end)
	end
end

-- Impacts -----------------------------------------------------------------------------------------------------------------------------------

-- Something big lands. `power` 0.5: a small stone, 1: a body or a full ball, 1.6: the end of a great ability.
function Blaze.impact(spot: Vector3, radius: number, power: number)
	local at = Kit.ground(spot + UP * 2)
	local big = power >= 0.9
	local fire = radius * math.max(1, power) -- the fire of a mighty one towers; its rings still show the true reach
	-- 0: the flash
	Kit.flash(at + UP * 3, ORANGE, math.min(18 + radius * 2.4, 58))
	Kit.burst(Sun.STAR, CFrame.new(at + UP * 2), WHITE_HOT, radius * 0.45, if big then 2 else 1)
	Kit.burst(STREAK, Kit.facing(at + UP, UP), YELLOW, 0.6 + 0.35 * power, math.floor(26 * power))
	-- solid tongues of fire thrown up and out, a second crown turned and later in a mighty one
	for i = 0, if big then 1 else 0 do
		task.delay(0.08 * i, function()
			local frame = CFrame.new(at) * CFrame.Angles(0, math.random() * 6.28, 0)
			local wide = Vector3.new(1.15 - 0.35 * i, 1 + 0.7 * i, 1.15 - 0.35 * i) * fire
			Flames.play("burst", frame, wide * 0.55, wide, 0.42 + 0.06 * power)
		end)
	end
	Kit.burst(EMBER_RISE, Kit.facing(at + UP, UP), ORANGE, 0.8 + 0.4 * power, math.floor(30 * power))
	-- 0.05: rings race out, each later and wider
	for i = 1, if big then 3 else 1 do
		task.delay(0.04 + 0.07 * (i - 1), function()
			Forge.ring(CFrame.new(at + UP * (0.3 + 0.4 * i)), radius * 0.7, radius * (1.8 + 0.9 * i), 0.26 + 0.08 * i)
		end)
	end
	-- 0-0.4: a body of fire that keeps growing upward
	for i = 0, if big then 3 else 1 do
		task.delay(0.03 + 0.06 * i, function()
			local side = CFrame.Angles(0, i * 2.4, 0).LookVector * fire * 0.3
			Kit.burst(BOOM, CFrame.new(at + side + UP * fire * (0.3 + 0.32 * i)), ORANGE, fire * (0.36 - 0.04 * i), 2)
		end)
	end
	Kit.burst(Sun.PILLAR, Kit.facing(at, UP), ORANGE, fire / 7, math.floor(12 * power))
	-- after that the smoke climbs out of it, and what is left burns
	for i = 1, math.floor(5 * power) do
		task.delay(0.16 + 0.12 * i, function()
			Kit.burst(DRAG, CFrame.new(at + UP * i * fire * 0.34), SOOT, fire * (0.24 + 0.03 * i), 3)
		end)
	end
	local floor = Kit.floor(at + UP)
	if floor then
		Kit.crater(floor, radius * 0.6, if big then 14 else 7, 3 + 2 * power, power > 1)
		Kit.fling(floor, math.floor(9 * power), 30 + 14 * power, 0.35 + radius * 0.02)
		Kit.mark(floor, T.scorch, radius * 2.5, 7, nil, 0.1)
		Kit.mark(floor, T.crack, radius * 2.2, 3 + 2 * power, ORANGE, 0.05)
	end
	if big then
		task.delay(0.3, function()
			Kit.burst(ASH, CFrame.new(at + UP * radius * 1.5), ORANGE, 1 + radius * 0.05, math.floor(26 * power))
		end)
	end
	-- the screen
	if Kit.nearMe(at, 22 + radius) and big then
		Feel.impactFrame()
		Feel.shake(math.min(0.8 * power, 1.4))
		Feel.shakeAlong(-UP, 0.6 * power)
		Feel.tilt(if math.random() < 0.5 then -4 * power else 4 * power, 0.45)
		Feel.vignette(ORANGE, 0.6, 0.4)
	elseif Kit.nearMe(at, 80) then
		Feel.shake(0.35 * power)
	end
end

-- The whole landing with its sound.
function Blaze.blast(at: Vector3, radius: number, power: number, role: string?)
	Forge.explode(Kit.ground(at) + UP * 1.5, radius / 3, nil)
	Blaze.impact(at, radius, power)
	Kit.play(role or "ember_blast", at)
end

-- A shot leaves: a flash, rings of pushed air behind it, a burning wake for as long as it flies.
function Blaze.launch(fx: any, size: number)
	local from, dir = fx.part.Position, fx.dir
	Kit.flash(from, ORANGE, 24)
	Kit.burst(STREAK, Kit.facing(from, dir), YELLOW, 0.5, 14)
	Kit.burst(TORN, Kit.facing(from, -dir), ORANGE, size, 8)
	-- a crown of fire kicks out behind it; its open side (+Y) looks back
	local back = Kit.facing(from, -dir) * CFrame.Angles(-math.pi / 2, 0, 0)
	Flames.play("burst", back, Vector3.one * size * 0.5, Vector3.one * size, 0.26)
	if fx.mine then
		Feel.zoomKick(-7, 0.22)
		Feel.shake(0.3)
	end
	local wake = Blaze.wake(from, size, 1.2)
	local nextRing = 0
	fx:each(nil, function(_, _, age)
		local at = fx.part.Position
		Blaze.follow(wake, at, fx.dir)
		if age >= nextRing and nextRing < 0.4 then
			nextRing = age + 0.09
			Forge.ring(Kit.facing(at, fx.dir), size * 1.2, size * 4.5, 0.24)
		end
		return nil
	end)
	fx:onEnd(function()
		Blaze.endWake(wake)
	end)
end

return Blaze
