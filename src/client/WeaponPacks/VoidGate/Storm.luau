--!strict
-- The summon of the Void Gate. A door opens under the enemy and holds it, seven more stand up round it, and the one blade
-- cuts out of all of them: by twos and threes, then out of every door at once. Each cut stays open as a slit full of
-- stars until all of them shut together.
local Players = game:GetService("Players")

local Client = script.Parent.Parent.Parent
local Kit = require(Client.FireballFx.Kit)
local ViewAngle = require(Client.ViewAngle)

local Doors = require(script.Parent.Doors)
local Dust = require(script.Parent.Dust)
local Stage = require(script.Parent.Stage)
local Voice = require(script.Parent.Voice)

local Storm = {}

local ALL, SHUTS = 0.95, 1.1 -- seconds: the blade comes out of every door; everything shuts (`delay` of the storm)
local LAST = 0.5 -- seconds after that: the door under the enemy
local BEATS = { 0.36, 0.54, 0.72 } -- `beats` of the storm in Shared.WeaponPacks.VoidGate
local OUT = { { 1, 7 }, { 2, 6 }, { 3, 4, 5 } } -- the doors the blade comes out of at each beat: from the ground up
local LEAD = 0.1 -- from the door to the middle
local DOORS = 7
local SPAN = 98 -- degrees from the top door to the lowest ones: the doors stand in an arch behind the enemy
local HOOK = math.atan2(-Doors.TIP.Y, -Doors.TIP.Z) -- how far the tip of a blade lies below the way out of its door
local OTHERS = 3 -- further enemies in the storm that get a door of their own
local rad = math.rad

-- A door stands up behind `foe`, seen from `at`, and `wait` seconds later the blade comes out of it.
local function other(foe: Model, at: Vector3, wait: number)
	if not foe.Parent then
		return
	end
	local heart, box = Dust.box(foe)
	local k = math.clamp(math.max(box.Y, box.X, box.Z) / 5, 1, 2)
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
	end, 1.3 * k, 1)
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
	local wide = math.max(size.X, size.Z)
	local k = math.clamp(math.max(size.Y / 5, wide / 5), 1, 2.2)
	local giant = wide > 9
	local ring = if giant then 8.4 else math.max(wide / 2 + 2.8 * k, 5.8 * k) -- from the middle to a door
	local eyes = char == Players.LocalPlayer.Character and ViewAngle.first()
	local root = char.PrimaryPart
	local way = if root then heart - root.Position else Vector3.zAxis
	way = Vector3.new(way.X, 0, way.Z)
	local ahead = if way.Magnitude > 0.1 then way.Unit else Vector3.zAxis
	local side = ahead:Cross(Vector3.yAxis)
	local floor = Kit.ground(heart, size.Y + 6) + Vector3.new(0, 0.25, 0)
	if giant then -- behind its broad body nobody would see the arch: it stands on the side of the wielder
		heart -= ahead * math.clamp(way.Magnitude - 4.5, 0, wide / 2 - 1)
	end
	Voice.storm(heart, BEATS, ALL, SHUTS)

	-- under its feet
	local below = CFrame.lookAlong(floor, Vector3.yAxis, side)
	Doors.open(function()
		return below
	end, 3.4 * k, SHUTS + LAST, 8) -- the last one to shut
	Dust.haze(floor + Vector3.new(0, 0.6, 0), 1.3 * k, math.ceil(6 * scale))
	Dust.star(heart, 1.1 * k, nil, 0)

	-- the arch: evenly spaced, so that the wielder sees every door, and the enemy free in the middle. Every blade hooks
	-- upward out of its door and down into the enemy.
	local blade = ring / Doors.TIP.Magnitude
	local doors: { CFrame } = {}
	for i = 1, DOORS do
		local a = rad(SPAN * (2 * (i - 1) / (DOORS - 1) - 1))
		local out = (side * math.sin(a) + Vector3.yAxis * math.cos(a) + ahead * (if giant then -0.35 else 0.7)).Unit
		local climbs = (Vector3.yAxis * math.sin(math.abs(a)) - side * math.cos(a) * (if a < 0 then -1 else 1))
		local door = CFrame.lookAlong(heart + out * ring, -out, climbs - ahead * 0.55) * CFrame.Angles(HOOK, 0, 0)
		doors[i] = door
		local starts = 0.04 + 0.035 * i
		task.delay(starts, function()
			local seen = Doors.toEye(door)
			Doors.open(function()
				return seen
			end, (if giant then 1.75 else 2.5) * k, SHUTS - starts, 4) -- gaps, so that a giant is seen between them
		end)
	end

	-- the blades stay in the enemy until everything shuts, and at the end all of them go deeper together
	local function strike(i: number, beat: number)
		local door = doors[i]
		Doors.thrust(function()
			return door
		end, blade, SHUTS - beat + LEAD + 0.06, ALL - beat)
		task.wait(LEAD * 0.6)
		Doors.through(heart, door.LookVector, (if eyes then 3.6 else 5.8) * k, 1.2)
	end
	for n, beat in BEATS do
		task.delay(beat - LEAD, function()
			for _, i in OUT[n] do
				task.spawn(strike, i, beat)
			end
		end)
		task.delay(beat, function()
			Dust.star(heart + side * (if n % 2 == 0 then 1 else -1) * 0.8 * k, 0.8 * k, side, math.ceil(10 * scale))
			if main then
				Dust.flash(main, false)
			end
		end)
	end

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
		-- all those cuts at once: the great cut, alone in the air and on this side of the body, which would else hide it
		local near = heart + Vector3.new(0, 0.5 * k, 0)
		local seen = workspace.CurrentCamera.CFrame
		near += (seen.Position - near).Unit * 1.8 * k
		-- across the view, or a watcher at the side would see only half of its width
		Doors.through(near, seen.RightVector + Vector3.new(0, 0.6, 0), (if eyes then 5 else 11) * k, 1, 0.16, true)
		if main then
			Dust.flash(main, true)
		end
		Dust.star(heart, (if eyes then 2 else 3.2) * k, nil, 0)
		Dust.burst(heart, 32 * k, math.ceil(80 * scale), 1.5 * k)
		for i, door in doors do
			Doors.splinters(door.Position, -door.LookVector, math.ceil(4 * math.max(scale, 0.6)), 19 * k, i % 2 == 0)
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
