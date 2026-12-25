--!strict
-- The summon of the Void Gate. A door opens under the enemy and holds it, seven more stand up round it, and the one blade
-- cuts out of all of them: by twos and threes, then out of every door at once. Each cut stays open as a slit full of
-- stars until all of them shut together.
local Client = script.Parent.Parent.Parent
local Kit = require(Client.FireballFx.Kit)

local Cut = require(script.Parent.Cut)
local Doors = require(script.Parent.Doors)
local Dust = require(script.Parent.Dust)
local Stage = require(script.Parent.Stage)
local Voice = require(script.Parent.Voice)

local Storm = {}

local ALL, SHUTS = 0.95, 1.1 -- seconds: the blade comes out of every door; everything shuts (`delay` of the storm)
local LAST = 0.5 -- seconds after that: the door under the enemy
local BEATS = { 0.36, 0.54, 0.72 } -- `beats` of the storm in Shared.WeaponPacks.VoidGate
local OUT = { { 1, 5 }, { 3, 6 }, { 2, 4, 7 } } -- the doors the blade comes out of at each beat
local LEAD = 0.1 -- from the door to the middle
local DOORS = 7
local AWAY, GIANT = 142, 112 -- degrees: the ring is open toward the wielder, so that the enemy is seen; wider at a giant
local OTHERS = 3 -- further enemies in the storm that get a door of their own
local rad = math.rad

-- A door stands up behind `foe`, seen from `at`, and `wait` seconds later the blade comes out of it.
local function other(foe: Model, at: Vector3, wait: number)
	if not foe.Parent then
		return
	end
	local heart, box = Dust.box(foe)
	local k = math.clamp(box.Y / 5, 1, 1.7)
	local out = Vector3.new(heart.X - at.X, 0, heart.Z - at.Z)
	out = if out.Magnitude > 0.1 then out.Unit else Vector3.xAxis
	local from = heart + out * (math.max(box.X, box.Z) / 2 + 1.8 * k) + Vector3.new(0, 1.1 * k, 0)
	local door = CFrame.lookAlong(from, (heart - from).Unit) * CFrame.Angles(0, 0, rad(28))
	local seen = Doors.toEye(door)
	Doors.open(function()
		return seen
	end, 2 * k, wait + 0.35, 3)
	task.wait(wait)
	Doors.blade(function()
		return door
	end, 1.3 * k, 1, 90)
	task.wait(LEAD)
	if foe.Parent then
		Dust.flash(foe, true)
		Dust.star(heart, 1.2 * k, -out, 10)
	end
end

function Storm.call(char: Model, at: Vector3, caught: { Model }, scale: number)
	local main = caught[1]
	local heart, size = at + Vector3.new(0, 2.6, 0), Vector3.new(4, 5, 2)
	if main and main.Parent then
		local _, box = Dust.box(main)
		size = box
		heart = at + Vector3.new(0, math.clamp(box.Y / 2, 2, 5.5), 0) -- at a giant: as high as the wielder sees
	end
	local k = math.clamp(size.Y / 5, 1, 1.7)
	local ring = math.max(math.max(size.X, size.Z) / 2 + 3.2 * k, 5.6 * k)
	local root = char.PrimaryPart
	local way = if root then heart - root.Position else Vector3.zAxis
	way = Vector3.new(way.X, 0, way.Z)
	local ahead = if way.Magnitude > 0.1 then way.Unit else Vector3.zAxis
	local side = ahead:Cross(Vector3.yAxis)
	local away = if k > 1.3 then GIANT else AWAY
	local floor = Kit.ground(heart, size.Y + 6) + Vector3.new(0, 0.25, 0)
	Voice.storm(heart, BEATS, ALL, SHUTS)

	-- under its feet
	local below = CFrame.lookAlong(floor, Vector3.yAxis, side)
	Doors.open(function()
		return below
	end, 3.4 * k, SHUTS + LAST, 8) -- the last one to shut
	Dust.haze(floor + Vector3.new(0, 0.6, 0), 1.3 * k, math.ceil(6 * scale))
	Dust.star(heart, 1.1 * k, nil, 0)

	-- round it: high and low by turns, each leaning its own way
	local doors: { CFrame } = {}
	for i = 1, DOORS do
		local a = rad(-away + 2 * away * (i - 1) / (DOORS - 1))
		local out = ahead * math.cos(a) + side * math.sin(a)
		local lift = (if i % 2 == 0 then 2.9 else 0.5) * k
		local from = heart + out * ring + Vector3.new(0, lift, 0)
		local look = (heart - from).Unit
		local lean = rad(if i % 2 == 0 then -34 else 28)
		local door = CFrame.lookAlong(from, look) * CFrame.Angles(0, 0, lean) * CFrame.new(0, 0.9 * k, 0)
		doors[i] = door
		local starts = 0.04 + 0.035 * i
		task.delay(starts, function()
			local seen = Doors.toEye(door)
			Doors.open(function()
				return seen
			end, 2.4 * k, SHUTS + 0.1 - starts, 4) -- the last blades are drawn in first
		end)
	end

	local function strike(i: number, stay: number)
		local door = doors[i]
		Doors.blade(function()
			return door
		end, 1.6 * k, 1.1, 84)
		-- the slit it leaves runs through the middle of the enemy
		local lies = CFrame.lookAlong(heart, door.LookVector, door.YVector)
		Doors.slit(function()
			return lies * CFrame.new(0, 1.2 * k, 2.6 * k)
		end, 5.8 * k, 1.2, false, stay)
	end
	for n, beat in BEATS do
		task.delay(beat - LEAD, function()
			for _, i in OUT[n] do
				strike(i, SHUTS - beat - 0.12)
			end
		end)
		task.delay(beat, function()
			Dust.star(heart + side * (if n % 2 == 0 then 1 else -1) * 0.8 * k, 0.8 * k, side, math.ceil(10 * scale))
			if main then
				Dust.flash(main, false)
			end
		end)
	end

	-- out of every door
	task.delay(ALL - LEAD, function()
		for _, door in doors do
			Doors.blade(function()
				return door
			end, 1.5 * k, 1, 90)
		end
		local flat = CFrame.fromMatrix(heart, ahead, side) * CFrame.Angles(rad(12), 0, 0)
		Cut.slash(function()
			return flat
		end, ring * 1.05, 1, true, 0.02)
	end)
	task.delay(ALL, function()
		if main then
			Dust.flash(main, true)
		end
		Kit.flash(heart, Stage.LIGHT, 13 * k)
	end)

	-- one door behind everyone else who is caught
	for n = 2, math.min(#caught, OTHERS + 1) do
		task.delay(0.12 * (n - 1), function()
			other(caught[n], at, ALL - LEAD - 0.12 * (n - 1))
		end)
	end

	-- shut
	task.delay(SHUTS, function()
		Dust.star(heart, 1.7 * k, nil, 0)
		Dust.burst(heart, 26 * k, math.ceil(60 * scale), 1.4 * k)
		for i, door in doors do
			Doors.splinters(door.Position, -door.LookVector, math.ceil(3 * math.max(scale, 0.6)), 15 * k, i % 2 == 0)
		end
		task.wait(0.2) -- what is left goes down into the last door, and it snaps shut
		Doors.splinters(
			floor + Vector3.new(0, 0.5, 0),
			Vector3.yAxis,
			math.ceil(14 * math.max(scale, 0.6)),
			24 * k,
			true
		)
		task.wait(LAST - 0.2)
		Dust.star(floor + Vector3.new(0, 1.2, 0), 1.5 * k, side, math.ceil(14 * scale))
		Dust.spill(floor, Vector3.new(0, 16, 0), math.ceil(24 * scale), 60)
	end)
end

return Storm
