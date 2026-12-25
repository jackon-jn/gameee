--!strict
-- The four wings of a moth, moved about their roots: on the back of the wielder, closed in front of them as a cloak, on
-- the queen, and flying ahead as the shape of a stab.
local Stage = require(script.Parent.Stage)

local Wings = {}

local rad = math.rad
local NAMES = { "HindRight", "HindLeft", "ForeRight", "ForeLeft" }

export type Set = { { piece: Stage.Piece, side: number, fore: boolean } }
export type Shape = {
	size: number,
	fold: number, -- degrees each side leans to the back (below 0: to the front)
	droop: number, -- degrees the fore wings hang down
	veil: number, -- 0 seen, 1 gone
	spread: number?, -- degrees the hind wings swing out
	hind: number?, -- how far behind the fore pair (in sizes) the hind pair lies
}

-- `kind`: "Royal" for the wings of the queen herself.
function Wings.make(kind: string?): Set?
	local set: Set = {}
	for _, name in NAMES do
		local piece = Stage.take((kind or "") .. name)
		if not piece then
			Wings.drop(set)
			return nil
		end
		table.insert(
			set,
			{ piece = piece, side = if name:find("Right") then 1 else -1, fore = name:find("Fore") ~= nil }
		)
	end
	return set
end

function Wings.drop(set: Set)
	for _, wing in set do
		Stage.give(wing.piece)
	end
end

-- `frame`: where the wings meet; +Y to the head, -Z the back.
function Wings.pose(set: Set, frame: CFrame, shape: Shape)
	for _, wing in set do
		local side = wing.side
		local fold = rad(shape.fold * (if wing.fore then 1 else 0.8))
		local roll = if wing.fore then -rad(shape.droop) else rad(shape.spread or 0)
		-- the hind pair lies a little behind the fore pair, so the two never fight for one plane
		local root = frame * CFrame.new(0, 0, if wing.fore then 0 else -(shape.hind or 0.05) * shape.size)
		root *= CFrame.Angles(0, fold * side, 0) * CFrame.Angles(0, 0, roll * side)
		wing.piece.part.CFrame = Stage.at(wing.piece, root, shape.size)
		wing.piece.part.Transparency = shape.veil
	end
end

-- Points on the wings, for dust to leave from.
function Wings.points(set: Set, each: (at: Vector3) -> ())
	for _, wing in set do
		local part = wing.piece.part
		each((part.CFrame * CFrame.new(part.Size.X * 0.2 * wing.side, 0, 0)).Position)
	end
end

return Wings
