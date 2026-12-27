--!strict
-- The ivy on one face of the arrival wall, for ArrivalGrey and for the step that swaps the old leaves on a finished map.
-- Three stems that climb from the foot and lean, each a thin vine under small turned clumps that overlap, widest where
-- it spreads under the top, with a tip that hangs from the crown. Big flat pieces read as zigzag paint from the hill,
-- loose ones as paper. `at` is the wall piece's frame on the ground (outer face at x -4), `flip` -1 mirrors it.
local V3 = Vector3.new

-- z at the foot, z at the top, height as a share of the wall's, clumps
local STEMS = { { -12, -16, 0.6, 9 }, { -9, -8, 0.92, 14 }, { -3, 0, 0.5, 8 } }

return function(Kit: any, into: Instance, at: CFrame, top: number, flip: number, tones: { Color3 })
	local rng = Random.new(math.round(math.abs(at.Z)))
	local count = 0
	local function leaf(size: Vector3, y: number, z: number, turn: number)
		local cf = at * CFrame.new(-4 - rng:NextNumber(0.2, 0.8), y, z * flip) * CFrame.Angles(turn * flip, 0, 0)
		cf *= CFrame.Angles(0, 0, rng:NextNumber(-0.12, 0.12))
		local part = Kit.part(into, "LeafMass", size, cf, "CreamPlaster", false)
		part.CanTouch, part.CastShadow = false, false
		part.Color = tones[1 + count * 5 % #tones]
		count += 1
	end
	for _, stem in STEMS do
		local from, to, high, clumps = stem[1], stem[2], top * stem[3], stem[4]
		leaf(V3(0.6, high, 2.2), high / 2, (from + to) / 2, math.atan2(to - from, high))
		for n = 1, clumps do
			local share = (n - 0.5) / clumps
			local wide = 1.2 + 2.6 * math.sin(math.pi * math.min(share ^ 1.6 + 0.12, 1)) -- how far the clumps stray
			local size = rng:NextNumber(3.2, 5.2) * (if share > 0.9 then 0.7 else 1)
			local z = from + (to - from) * share + rng:NextNumber(-wide, wide)
			leaf(V3(0.9, size * 1.3, size), 1 + share * high, z, rng:NextNumber(0, math.pi))
		end
		leaf(V3(0.7, 8, 1.6), high * 0.72 - 5, to - 3.4, 0.1)
	end
end
