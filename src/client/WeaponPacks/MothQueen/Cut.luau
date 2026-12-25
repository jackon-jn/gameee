--!strict
-- A slash of the Moth Queen: the wing of a moth, in nine panes between its veins. The panes light up one after the other
-- along the way of the blade, stand for a moment as one wing, and come apart outward; dust and a moth are left.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SlashPath = require(ReplicatedStorage.Shared.SlashPath)

local Dust = require(script.Parent.Dust)
local Stage = require(script.Parent.Stage)
local Swarm = require(script.Parent.Swarm)
local Wings = require(script.Parent.Wings)

local Cut = {}

local rad = math.rad
local PANES = 9
local HALF = 1.24 -- radians from the middle of the wing to the middle of its last pane
local HEAD = 0.09 -- seconds from the first pane to the last
local STAND = 0.15 -- then the first one leaves
local LIFE = 0.42
local rng = Random.new()

-- A wing of panes: `frame()` is its middle with X out to the enemy, Y along the way of the blade and Z its normal.
function Cut.wing(frame: () -> CFrame, radius: number, moths: number, fly: Vector3?)
	local panes: { Stage.Piece } = {}
	local spins: { Vector3 } = {}
	for i = 1, PANES do
		local pane = Stage.take(`Pane{i}`)
		if not pane then
			return
		end
		pane.part.Transparency = 1
		panes[i] = pane
		spins[i] = Vector3.new(rng:NextNumber(-3, 3), rng:NextNumber(-3, 3), rng:NextNumber(-3, 3))
	end
	local held = frame()
	local spilled = false
	local push = fly or Vector3.zero
	Stage.run(LIFE, function(t)
		if t < HEAD + 0.03 then
			held = frame() -- it goes with the blade while it is drawn, then stays where it cut
		end
		local base = CFrame.fromMatrix(held.Position + push * t, -held.YVector, -held.ZVector, held.XVector)
		for i, pane in panes do
			local born = t - (i - 1) / PANES * HEAD
			if born <= 0 then
				continue
			end
			local along = (i - 5) / 4 * HALF
			local out = Vector3.new(-math.sin(along), 0, math.cos(along)) -- from the hub to this pane
			local grown = 0.75 + 0.25 * math.min(born / 0.05, 1)
			local gone = math.clamp((t - STAND - i * 0.008) / (LIFE - STAND - 0.09), 0, 1)
			local at = base
			local size = radius * grown
			if gone > 0 then
				local spin = spins[i] * gone * 0.5
				local mid = pane.middle * size
				at = base
					* CFrame.new(mid + out * gone * (2 - gone) * radius * 0.3)
					* CFrame.Angles(spin.X, spin.Y, spin.Z)
					* CFrame.new(-mid * (1 - gone))
				size *= 1 - gone
			end
			pane.part.CFrame = Stage.at(pane, at, size)
			pane.part.Transparency = if gone < 1 then 0 else 1
		end
		if not spilled and t > STAND then
			spilled = true
			for i = 1, PANES, 2 do
				local along = (i - 5) / 4 * HALF
				local way = base:VectorToWorldSpace(Vector3.new(-math.sin(along), 0, math.cos(along)))
				Dust.spill(base.Position + way * radius * 0.9, way * 12 + push * 0.4, 5, 50)
				if (i + 1) / 2 <= moths then
					Swarm.add(
						rng:NextNumber(0.55, 0.8),
						Swarm.away(base.Position + way * radius * 0.85, way * 9 + push * 0.3, rng:NextNumber(0.6, 1))
					)
				end
			end
		end
	end, function()
		for _, pane in panes do
			Stage.give(pane)
		end
	end)
end

-- `frame` (an arc's plane, its middle along X) turned as little as needed to be seen by the one who fights, as in WeaponFx:
-- the middle at most AHEAD off the way they face, and never edge-on to the camera behind (`open`: 0 edge-on, 1 full).
local AHEAD = rad(8)
local VIEW = Vector3.new(0, -0.3, -0.95).Unit
local function shown(frame: CFrame, open: number): CFrame
	local ahead = frame:VectorToObjectSpace(Vector3.new(0, 0.15, -1))
	local off = math.atan2(ahead.Y, ahead.X)
	frame *= CFrame.Angles(0, 0, off - math.clamp(off, -AHEAD, AHEAD))
	local seen = frame.ZVector:Dot(VIEW)
	local axis = frame.ZVector:Cross(VIEW)
	if math.abs(seen) >= open or axis.Magnitude < 1e-3 then
		return frame
	end
	local turn = math.asin(open) - math.asin(math.abs(seen))
	return CFrame.fromAxisAngle(axis.Unit, if seen < 0 then -turn else turn) * frame
end

-- The slash of one stroke. `path` is read for the torso `body`, which leans and twists with the blow; what is seen from
-- behind is judged from the upright `root`.
function Cut.arc(root: BasePart, body: BasePart, path: SlashPath.Path, grow: number, moths: number)
	local radius = math.clamp(path.radius * grow, 4.2, 5.6)
	local aim = shown(root.CFrame:ToObjectSpace(body.CFrame * path.frame), 0.8)
	local flat = math.abs(aim.ZVector.Y) > 0.75
	local at = aim.Position
	at += Vector3.new(-(at.X + aim.XVector.X * radius) * 0.85, 0, if flat then 0 else -1.8) -- a steep one stays off the camera
	aim = CFrame.new(Vector3.new(at.X, math.clamp(at.Y, -0.5, 1.2), math.min(at.Z, 0))) * aim.Rotation
	Cut.wing(function()
		return root.CFrame * aim
	end, radius, moths)
end

-- A stab: a moth of light shoots ahead along `way` with its wings folding back, and comes apart.
function Cut.stab(from: Vector3, way: Vector3, reach: number, size: number)
	local set = Wings.make()
	if not set then
		return
	end
	local side = way:Cross(Vector3.yAxis)
	side = if side.Magnitude > 0.01 then side.Unit else Vector3.xAxis
	local face = CFrame.fromMatrix(from, side, way) -- +Y ahead
	if face.ZVector.Y > 0 then -- its back to the sky
		face = CFrame.fromMatrix(from, -side, way)
	end
	face *= CFrame.Angles(rad(-38), 0, 0) -- and a little to the wielder, who would see only its edge
	local spilled = 0
	local life = 0.36
	Stage.run(life, function(t)
		local run = 1 - (1 - math.min(t / 0.2, 1)) ^ 2
		local gone = Stage.ease(t, 0.2, life)
		local at = face + way * reach * (run + t * 0.4)
		Wings.pose(set, at, {
			size = size * (0.5 + 0.5 * math.min(t / 0.06, 1)) * (1 - gone * 0.8),
			fold = 12 + 50 * run + gone * 20,
			droop = -12 + 50 * run,
			spread = -10,
			veil = 0,
		})
		if t > 0.12 and spilled < 5 and t > 0.12 + spilled * 0.04 then
			spilled += 1
			Wings.points(set, function(point)
				Dust.spill(point, way * -7 + Vector3.new(0, 2, 0), 4, 70)
			end)
		end
	end, function()
		Wings.drop(set)
	end)
end

return Cut
