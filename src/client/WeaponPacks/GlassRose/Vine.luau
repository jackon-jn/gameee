--!strict
-- A thorn stem of green glass that grows along any curve, link by link, and cracks from its root to its tip.
local Client = script.Parent.Parent.Parent
local Kit = require(Client.FireballFx.Kit)
local ViewAngle = require(Client.ViewAngle)

local Glass = require(script.Parent.Glass)
local Stage = require(script.Parent.Stage)

local Vine = {}

local rng = Random.new()

export type Curve = (u: number) -> Vector3 -- 0 the root, 1 the tip
type Link = { piece: Stage.Piece, roll: number, frame: CFrame, size: Vector3 }
export type Vine = {
	links: { [number]: Link },
	amount: number,
	thick: number,
	gone: number, -- links that have cracked away, from the root
}

function Vine.make(amount: number, thick: number): Vine
	return { links = {}, amount = amount, thick = thick, gone = 0 }
end

-- Lays the stem along `curve`, grown to `grown` (0..1).
function Vine.lay(vine: Vine, curve: Curve, grown: number)
	local n = vine.amount
	local last = math.clamp(math.ceil(grown * n), 0, n)
	local from = curve(vine.gone / n)
	local near = ViewAngle.first() -- there the cut end of the stem would look like a log: a tip turned round closes it
	for i = vine.gone + 1, n do
		local link = vine.links[i]
		if i > last or grown <= 0 then
			if link then
				Stage.give(link.piece)
				vine.links[i] = nil
			end
			continue
		end
		local tip = i == last
		local root = near and not tip and i == vine.gone + 1
		local name = if tip or root then "StemTip" else "Stem"
		if not link or link.piece.name ~= name then
			if link then
				Stage.give(link.piece)
			end
			local piece = Stage.take(name)
			if not piece then
				return
			end
			local new: Link = {
				piece = piece,
				roll = i * 2.4 + rng:NextNumber(-0.4, 0.4),
				frame = CFrame.new(),
				size = Vector3.one,
			}
			link = new
			vine.links[i] = new
		end
		local to = curve(if tip then grown else i / n)
		local way = to - from
		if way.Magnitude > 0.02 then
			-- thinner toward the tip; the links overlap a little, so that no joint opens
			local thick = vine.thick * (1.15 - 0.45 * i / n)
			link.size = Vector3.new(thick, way.Magnitude * (if tip then 1.25 else 1.12), thick)
			link.frame = (if root then Kit.facing(to, -way.Unit) else Kit.facing(from, way.Unit))
				* CFrame.Angles(0, link.roll, 0)
			local part = link.piece.part
			part.CFrame = Stage.stretch(link.piece, link.frame, link.size)
			part.Transparency = Glass.veil(to)
		end
		from = to
	end
end

-- Cracks the first `amount` links that still stand; they fly along `push`.
function Vine.crack(vine: Vine, amount: number, push: Vector3, life: number)
	for _ = 1, amount do
		if vine.gone >= vine.amount then
			return
		end
		vine.gone += 1
		local link = vine.links[vine.gone]
		if link then
			vine.links[vine.gone] = nil
			local at = link.frame.Position
			Stage.give(link.piece)
			for _ = 1, 2 do
				Glass.shard(at, push * rng:NextNumber(0.5, 1.1) + rng:NextUnitVector() * 5, {
					size = vine.thick * rng:NextNumber(0.4, 0.7),
					life = life,
				})
			end
			Glass.spill(at, push, 4, 60, Stage.GLOW)
		end
	end
end

function Vine.drop(vine: Vine)
	for i, link in vine.links do
		Stage.give(link.piece)
		vine.links[i] = nil
	end
	vine.gone = vine.amount
end

return Vine
