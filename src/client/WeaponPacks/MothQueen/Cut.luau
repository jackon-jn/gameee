--!strict
-- The cuts of the Moth Queen: a thin crescent of wing membrane that is drawn along the way of the blade, stands bright for
-- a blink and tears into scales; and for a stab a dart of four folded wings. Both are modelled moment by moment
-- (art/mothqueen/build.py): eight pieces, shown one after the other.
local Dust = require(script.Parent.Dust)
local Stage = require(script.Parent.Stage)
local Swarm = require(script.Parent.Swarm)

local Cut = {}

local rad = math.rad
local MOMENTS = { 0.03, 0.03, 0.055, 0.06, 0.035, 0.035, 0.035, 0.04 } -- seconds each one is seen
local FOLLOWS = 3 -- moments during which it goes with the wielder; then it stays where it cut
local TEARS = 5 -- the first moment that has come apart
local rng = Random.new()

local life = 0
for _, length in MOMENTS do
	life += length
end

-- Shows the moments of `name`; `place` puts the present one into the world (t: seconds at normal speed).
local function play(name: string, rate: number, place: (piece: Stage.Piece, moment: number, t: number) -> ())
	local piece: Stage.Piece? = nil
	local moment = 0
	Stage.run(life / rate, function(real)
		local t = real * rate
		local now, ends = #MOMENTS, 0
		for i, length in MOMENTS do
			ends += length
			if t < ends then
				now = i
				break
			end
		end
		if now ~= moment then
			moment = now
			if piece then
				Stage.give(piece)
			end
			piece = Stage.take(`{name}{now}`)
		end
		if piece then
			place(piece, moment, t)
		end
	end, function()
		if piece then
			Stage.give(piece)
		end
	end)
end

-- A crescent round `frame()`: X out to the enemy, Y along the way of the blade, Z its normal.
function Cut.slash(frame: () -> CFrame, radius: number, rate: number, moths: number)
	local held = frame()
	local torn = TEARS - 1
	play("Slash", rate, function(piece, moment, t)
		if moment <= FOLLOWS then
			held = frame()
		end
		local base = CFrame.fromMatrix(held.Position, -held.YVector, -held.ZVector, held.XVector)
		piece.part.CFrame = Stage.at(piece, base, radius * (0.96 + 0.1 * t / life))
		if moment > torn then -- what tears off flies on along the cut, from its start to its point
			torn = moment
			local a = -0.9 + 1.8 * (moment - TEARS) / (#MOMENTS - TEARS)
			local out = held.XVector * math.cos(a) + held.YVector * math.sin(a)
			local on = held.YVector * math.cos(a) - held.XVector * math.sin(a)
			local at = held.Position + out * radius * 0.95
			Dust.spill(at, on * 13 + out * 4, 4, 28)
			if moment - TEARS < moths then
				Swarm.add(rng:NextNumber(0.5, 0.7), Swarm.away(at, on * 9 + out * 5, rng:NextNumber(0.5, 0.8)))
			end
		end
	end)
end

-- Where each stroke of the combo cuts, seen from behind the wielder. `way`: 1 to the right, -1 to the left; `roll`:
-- degrees its right end is raised; `pitch`: degrees its middle is raised, so that it is never edge-on to the camera;
-- `side`, `high`: its centre from the chest. The planes follow the measured strokes of the clips (docs/anims).
type Plane = { way: number, roll: number, pitch: number, radius: number, side: number, high: number }
local PLANES: { { Plane } } = {
	{ { way = -1, roll = 26, pitch = 26, radius = 4.7, side = 0.4, high = -0.9 } }, -- down to the left
	{
		{ way = 1, roll = 6, pitch = 24, radius = 4.6, side = 0, high = -1.1 }, -- flat
		{ way = -1, roll = -36, pitch = 28, radius = 4.9, side = -0.5, high = -0.9 }, -- up to the left
	},
	{
		{ way = -1, roll = -42, pitch = 28, radius = 5.4, side = -0.7, high = -0.9 }, -- the whirl, rising
		{ way = 1, roll = 14, pitch = 24, radius = 5.7, side = 0, high = -1.2 }, -- and flat, wider
	},
	{ -- both daggers cross
		{ way = -1, roll = 52, pitch = 34, radius = 4.9, side = 1.9, high = -0.9 },
		{ way = 1, roll = -52, pitch = 34, radius = 4.9, side = -1.9, high = -0.9 },
	},
}

-- The slash of stroke `index` in blow `step`. Judged from the upright `root`, not from the chest that twists with it.
function Cut.arc(root: BasePart, step: number, index: number, rate: number, moths: number)
	local planes = PLANES[step]
	local plane = if planes then planes[index] else nil
	if not plane then
		return
	end
	local turned = CFrame.new(plane.side, plane.high, 0) * CFrame.Angles(0, 0, rad(plane.roll))
	turned *= CFrame.Angles(rad(plane.pitch), 0, 0)
	local along = turned.XVector * plane.way
	local ahead = -turned.ZVector
	local aim = CFrame.fromMatrix(turned.Position, ahead, along)
	Cut.slash(function()
		return root.CFrame * aim
	end, plane.radius, rate, moths)
end

-- A stab: the dart shoots ahead of `body` along `way` and unwinds into scales behind it.
function Cut.stab(body: BasePart, way: Vector3, size: number, rate: number)
	local side = way:Cross(Vector3.yAxis)
	side = if side.Magnitude > 0.01 then side.Unit else Vector3.xAxis
	local up = way:Cross(side)
	local held = body.Position
	local torn = 1
	play("Dart", rate, function(piece, moment, t)
		if moment <= FOLLOWS + 1 then
			held = body.Position
		end
		local shot = 1 - (1 - math.min(t / 0.1, 1)) ^ 2
		local at = held + way * (1.6 + size * (0.2 + 0.32 * shot)) + Vector3.new(0, 0.1, 0)
		local frame = CFrame.fromMatrix(at, side, up, way) * CFrame.Angles(0, 0, t * 9)
		piece.part.CFrame = Stage.at(piece, frame, size)
		if moment > torn then
			torn = moment
			Dust.spill(at - way * size * 0.35, way * -9 + Vector3.new(0, 1, 0), 5, 40)
			if moment >= TEARS then
				Dust.spill(at + way * size * (0.12 * (moment - TEARS) - 0.1), way * 12, 4, 60)
			end
		end
	end)
end

return Cut
