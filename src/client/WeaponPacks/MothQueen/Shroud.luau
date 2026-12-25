--!strict
-- A body closed in by moths: three shells of them, one over the other, that draw together round it, breathe and turn
-- against each other, and burst outward. The summon hides the enemy in it, the first draw hides the wielder.
local Stage = require(script.Parent.Stage)

local Shroud = {}

local HALF = Vector3.new(1.75, 2.75, 1.6) -- half the inside of a shell as it is modelled (art/mothqueen/build.py)
local COMES = 0.12 -- seconds a shell takes to draw together
local BURSTS = 0.32
local ease = Stage.ease

-- `middle`: where the body is; `half`: half its size; `starts`: when each shell comes; `opens`: when all burst. With `rises`
-- a shell climbs that many studs from below while it draws together.
function Shroud.close(middle: () -> Vector3, half: Vector3, starts: { number }, opens: number, rises: number)
	local fit = half / HALF
	local bursts = math.min(1, 5 / half.Y) -- round a big body it opens less wide, or it would fill the view
	for i, start in starts do
		task.delay(start, function()
			local piece = Stage.take(`Shroud{i}`)
			if not piece then
				return
			end
			local side = if i % 2 == 0 then -1 else 1
			local lasts = opens - start
			local comes = COMES + (if rises > 0 then 0.2 else 0)
			Stage.run(lasts + BURSTS, function(t)
				local near = ease(t, 0, comes)
				local out = math.max(t - lasts, 0) / BURSTS
				local far = 1 - (1 - math.min(out, 1)) ^ 2
				local breath = 1 + 0.04 * math.sin(t * 17 + i * 2.1)
				local size = (1.5 - 0.5 * near) * breath * (1 + (1.1 + 0.25 * i) * bursts * far)
				local turn = side * (1.2 * t + 0.9 * far) + i * 2.1
				local at = middle() + Vector3.new(0, 0.8 * far - rises * (1 - near), 0)
				piece.part.CFrame = Stage.stretch(piece, CFrame.new(at) * CFrame.Angles(0, turn, 0), fit * size)
				piece.part.Transparency = math.max(1 - near, 0.04, out ^ 1.5)
			end, function()
				Stage.give(piece)
			end)
		end)
	end
end

return Shroud
