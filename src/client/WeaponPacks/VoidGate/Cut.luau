--!strict
-- The cuts of the Void Gate: a slit in space, drawn along the way of the blade. The night sky with its stars stands in it
-- for a blink, then it closes like a seam from both ends to its middle. Modelled moment by moment (art/voidgate): eight
-- pieces, shown one after the other; `Cut` is a crescent, `Ring` almost a whole turn.
local Dust = require(script.Parent.Dust)
local Stage = require(script.Parent.Stage)

local Cut = {}

local MOMENTS = { 0.03, 0.03, 0.055, 0.06, 0.035, 0.035, 0.035, 0.04 } -- seconds each one is seen
local FOLLOWS = 3 -- moments during which it goes with the wielder; then it stays where it cut
local TEARS = 5 -- the first moment that is closing

local OPEN = 0.15 -- seconds until it stands wide open

local life = 0
for _, length in MOMENTS do
	life += length
end

-- Shows the moments of `name`; `place` puts the present one into the world (t: seconds at normal speed).
-- With `stay` the slit stands open for that many seconds before it closes.
local function play(
	name: string,
	rate: number,
	stay: number,
	place: (piece: Stage.Piece, moment: number, t: number) -> ()
)
	local reel = Stage.reel(name, #MOMENTS)
	local at = CFrame.new(workspace.CurrentCamera.CFrame.Position + Vector3.yAxis * 40) -- where the unused ones wait
	Stage.run(life / rate + stay, function(real)
		local t = real * rate
		if t > OPEN then
			t = OPEN + math.max(t - OPEN - stay * rate, 0)
		end
		local now, ends = #MOMENTS, 0
		for i, length in MOMENTS do
			ends += length
			if t < ends then
				now = i
				break
			end
		end
		local piece = Stage.show(reel, now, at)
		if piece then
			place(piece, now, t)
			at = piece.part.CFrame
		end
	end, function()
		for _, piece in reel do
			Stage.give(piece)
		end
	end)
end

-- A slit round `frame()`: X out to the enemy, Y along the way of the blade, Z its normal.
function Cut.slash(frame: () -> CFrame, radius: number, rate: number, whole: boolean?, stay: number?)
	local held = frame()
	local torn = TEARS - 1
	play(if whole then "Ring" else "Cut", rate, stay or 0, function(piece, moment, t)
		if moment <= FOLLOWS then
			held = frame()
		end
		local base = CFrame.fromMatrix(held.Position, -held.YVector, -held.ZVector, held.XVector)
		piece.part.CFrame = Stage.at(piece, base, radius * (0.96 + 0.1 * t / life))
		if moment > torn then -- the seam closes from both ends: points fall out where it has just shut
			torn = moment
			for side = -1, 1, 2 do
				local a = side * 0.95 * (1 - (moment - TEARS) / (#MOMENTS - TEARS + 1))
				local out = held.XVector * math.cos(a) + held.YVector * math.sin(a)
				Dust.spill(held.Position + out * radius * 0.95, out * 5, 2, 40)
			end
		end
	end)
end

return Cut
