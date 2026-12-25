--!strict
-- The two big moments of the Inkdragon: the ink that lets the sword appear, and the dragon the strokes run together into.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Client = script.Parent.Parent.Parent
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Cinema = require(Client.WeaponFx.Cinema)
local Dragon = require(script.Parent.Dragon)
local Feel = require(Client.Feel)
local Ink = require(script.Parent.Ink)
local Kit = require(Client.FireballFx.Kit)
local Sight = require(script.Parent.Sight)
local ViewAngle = require(Client.ViewAngle)
local WeaponPowers = require(Shared.WeaponPowers)

local Show = {}

local rad = math.rad
local UP = Vector3.yAxis

local RISE = 0.25 -- the strokes have run together: the dragon comes out
local BLOW = (WeaponPowers.DATA.Inkdragon.burst :: any).storm.delay :: number

-- The body of `target` that is seen: a creature's is drawn by the client.
function Show.body(target: Model): Model
	local link = target:FindFirstChild("ClientBody")
	return if link
			and link:IsA("ObjectValue")
			and link.Value
			and link.Value:IsA("Model")
		then link.Value :: Model
		else target
end

-- How tall it is, next to a fighter (1).
function Show.size(target: Model): number
	return math.clamp(Show.body(target):GetExtentsSize().Y / 5, 1, 2.4)
end

local function bend(a: Vector3, b: Vector3, c: Vector3): Ink.Path
	return function(s)
		return a * (1 - s) ^ 2 + b * (2 * s * (1 - s)) + c * s ^ 2
	end
end

-- `at`: the floor under the middle of the caught ones.
function Show.storm(root: BasePart, char: Model, at: Vector3, caught: { Model })
	local feet = root.Position - UP * 3
	local way = (at - feet) * Vector3.new(1, 0, 1)
	local far = math.max(way.Magnitude, 5)
	way = if way.Magnitude > 0.5 then way.Unit else root.CFrame.LookVector
	local here = CFrame.lookAlong(Vector3.new(feet.X, math.min(feet.Y, at.Y + 2), feet.Z), way)
	local big = 1
	for _, target in caught do
		big = math.max(big, Show.size(target))
	end

	local first = ViewAngle.first()
	local thin = if first then 0.3 else 1 -- right before the eye the enemy stays in sight
	if first then
		Ink.clear()
	end
	-- the floor under them turns to ink
	for i = 1, 6 do
		local a = i * 2.4
		task.delay(0.04 * i, Ink.blot, at + Vector3.new(math.cos(a), 0, math.sin(a)) * (3 + i), 5 + i % 3 * 1.5, 1.9)
	end
	-- two strokes swirl in on them, like the halves of a whirlpool
	for i = 0, 1 do
		Ink.stroke({
			path = function(s)
				local a = i * math.pi + s * rad(200)
				local r = 7.5 - s * 4
				return at + Vector3.new(math.cos(a) * r, 0.4 + s * 1.4, math.sin(a) * r)
			end,
			count = 4,
			width = 1.4 * thin,
			draw = 0.3,
			wet = BLOW - 0.4,
			dry = 0.5,
			inner = at,
		})
	end

	-- every stroke of the combo comes back, and they run together beside the fighter
	local aside = if first then -10 else -6.5 - 4 * (big - 1) -- in first person it rises further from the eye
	local spring = here * Vector3.new(aside, 0.4, if first then -2 else 2)
	for i = 1, 6 do
		local a = rad(i * 60 + 15)
		local from = here * Vector3.new(math.cos(a) * 7, 0.5 + i % 2 * 1.5, math.sin(a) * 6 - 2)
		if (from - spring).Magnitude < 3 then
			continue -- it would only go up and straight back down, and hang there like a hook
		end
		local over = (from + spring) / 2 + UP * (2 + i % 3 * 1.6)
		task.delay((i - 1) * 0.025, Ink.stroke, {
			path = bend(from, over, spring + UP * 2),
			count = 4,
			width = 1.7 * thin,
			draw = 0.2,
			wet = 0.02,
			dry = 0.22,
			drops = 3,
		})
	end
	Ink.blot(spring, 9, 1.8)

	local r = 5.5 * math.min(big, 1.5) -- round a giant it must not come back as far as the camera
	local curve = Dragon.curve({
		here * Vector3.new(aside, -3, 3),
		here * Vector3.new(aside - 1, 5, 2),
		here * Vector3.new(aside + 3, 9.5, -1),
		here * Vector3.new(if first then -6 else -3.5 * (big - 1), 7, -far * 0.55),
		here * Vector3.new(0.5, 3 * big, -far),
		here * Vector3.new(r * 0.6, 3, -far - r),
		here * Vector3.new(r * 1.2, 5.5, -far),
		here * Vector3.new(0, 8, -far + math.min(r * 0.7, far * 0.4)),
		here * Vector3.new(-r, 10.5, -far - r * 0.2),
		here * Vector3.new(0, 16, -far - r * 0.4),
	})
	local scale = (0.9 + 0.2 * big) * (if first then 0.6 else 1)
	task.delay(RISE, function()
		Kit.play("ink_dragon", spring)
		Kit.play("ink_wave", at)
		Feel.shake(0.3, spring, 60)
		Ink.splash(spring, UP, 1.6, 14)
		local bitten = false
		Dragon.swim({
			curve = curve,
			scale = scale,
			seconds = BLOW - RISE,
			power = 1.1,
			gape = function(k)
				-- wide open on its way, shut on the enemy
				return if k < 0.44 then math.min(k * 4, 1) * rad(38) else math.max(1 - (k - 0.44) * 9, 0.12) * rad(38)
			end,
			step = function(neck, k)
				if k > 0.44 and not bitten then
					bitten = true
					Ink.splash(neck.Position, neck.LookVector, 1.4, 14)
					Feel.shake(0.25, neck.Position, 50)
				end
			end,
		})
	end)

	task.delay(BLOW, function()
		-- the bite: one flash, every old stroke goes, and the dragon runs apart into ink by itself
		Kit.play("ink_burst", at)
		Kit.play("ink_boom", at)
		Ink.clear()
		local mid = at + UP * 2.5 * big
		Ink.star(mid, rad(24), (if first then 5 else 9) * big, 0.3)
		for _, target in caught do
			Ink.struck(Show.body(target), 0.85, Show.size(target))
		end
		-- thin strokes curl away from it, like a brush shaken out; in first person only to the sides
		local turn = math.random() * math.pi
		for i = 1, if first then 3 else 6 do
			local a = if first then math.atan2(-way.Z, -way.X) + rad(i * 90 - 180) else turn + rad(i * 60)
			local high = (0.8 + i % 3 * 2.2) * big
			local far0, far1 = (if first then 4 else 1.6) * big, (8 + i % 2 * 2.5) * big
			Ink.stroke({
				path = function(s)
					local b = a + s * rad(95)
					local out = far0 + (far1 - far0) * s
					return mid + Vector3.new(math.cos(b) * out, high * s * s - 1.2 * (1 - s), math.sin(b) * out)
				end,
				count = 4,
				width = (1 + i % 3 * 0.3) * thin,
				draw = 0.14,
				wet = 0.05,
				dry = 0.4,
				drops = 4,
			})
		end
		Ink.splash(mid, UP, (if first then 0.8 else 1.4) * big, if first then 16 else 34)
		Ink.blot(at, 9, 2)
		Feel.shake(0.7, at, 80)
		Cinema.lens(char, 3, 0.05, 6)
	end)
end

-- The first draw: ink climbs round the fighter, a small dragon runs along it into the empty hand, one stroke is pulled
-- where the blade will be, and what stays is the sword. Before the own eyes only the dragon and that one stroke.
function Show.reveal(root: BasePart, hand: BasePart)
	local function body(): CFrame
		return root.CFrame * CFrame.new(0, -3, 0)
	end
	local first = Sight.own(root.Parent :: Model)
	local function drawn(): CFrame
		return Sight.at(hand)
	end
	Ink.blot(root.Position, 10, 2.4)
	if first then
		-- the finished sword turns once before the eye, then goes down to the hand
		task.delay(0.6, function()
			local from = os.clock()
			Sight.hold(hand, function()
				local k = math.clamp((os.clock() - from - 0.2) / 1.2, 0, 1)
				return CFrame.new(1.5, -2.2, -4.6)
					* CFrame.Angles(0, 0, rad(20))
					* CFrame.Angles(0, rad(50 * (1 - k) ^ 2), 0)
			end, function()
				return os.clock() - from < 1.6
			end)
		end)
	end
	if not first then
		-- two strokes wind up at a distance and stay open at the back, so that the fighter is seen the whole time
		for i = 0, 1 do
			task.delay(i * 0.14, Ink.stroke, {
				path = function(s: number)
					local a = rad(50 + i * 180) + s * rad(260)
					local r = 5.4 - 0.8 * s
					return Vector3.new(math.cos(a) * r, 0.3 + s * (5.4 + i * 1.6), math.sin(a) * r)
				end,
				count = 6,
				width = 1.05,
				draw = 0.6,
				wet = 0.2,
				dry = 0.55,
				frame = body,
				inner = Vector3.new(0, 4, 0),
				drops = 9,
			})
		end
	end
	task.delay(if first then 0.78 else 0.9, function()
		Ink.stroke({
			path = function(s)
				return Vector3.new(-0.55 * s * s, -1.4 + s * 7.4, 0)
			end,
			count = 4,
			width = if first then 0.9 else 1.6,
			draw = if first then 0.12 else 0.2,
			wet = if first then 0.05 else 0.25, -- the sword takes shape inside it
			dry = if first then 0.25 else 0.4,
			frame = drawn,
			drops = if first then 3 else 10,
		})
		Ink.splash(drawn() * Vector3.new(0, 3, 0), drawn().UpVector, if first then 0.4 else 0.8, 10)
	end)
	-- the dragon dives into the hand, where it becomes the blade (the hand's sword is seen from 0.9 s on)
	local points = {}
	if first then
		points = {
			Vector3.new(-9, 1, -11),
			Vector3.new(-4.5, 5.6, -10),
			Vector3.new(1, 5.2, -8),
			Vector3.new(3.4, 3.8, -6.5),
			Vector3.new(1.6, 2.6, -4.6),
		}
	else
		for i = 0, 8 do
			local s = i / 8
			local a = rad(-90 + 450 * s)
			points[i + 1] = Vector3.new(
				math.cos(a) * (4.2 - 0.8 * s),
				0.6 + 7.4 * math.sin(s * rad(140)),
				math.sin(a) * 4.2 * (1 - s ^ 6)
			)
		end
	end
	task.delay(if first then 0.05 else 0.12, function()
		Dragon.swim({
			curve = Dragon.curve(points),
			frame = body,
			scale = if first then 0.24 else 0.36,
			seconds = if first then 0.85 else 1.15,
			sink = true,
			gape = function(k)
				return rad(30) * (1 - k)
			end,
			done = function()
				Ink.splash(drawn() * Vector3.new(0, 1.2, 0), drawn().UpVector, if first then 0.4 else 0.7, 10)
				Kit.flash(drawn() * Vector3.new(0, 2, 0), Ink.GLOW, 7)
			end,
		})
	end)
end

return Show
