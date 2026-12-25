--!strict
-- The giant rose of the Glass Rose: rings of petals, each petal in three chunks, that open one after the other, stand,
-- crack and fly apart. Full Bloom opens it round everyone it holds; the first draw opens one round the wielder.
local Client = script.Parent.Parent.Parent
local Kit = require(Client.FireballFx.Kit)

local Glass = require(script.Parent.Glass)
local Stage = require(script.Parent.Stage)

local Flower = {}

local rng = Random.new()

-- From the inside: petals, lean outward, studs from the middle, length, when it opens (0..1 of the time until it breaks),
-- colour: a dark heart, a light edge.
local RINGS = {
	{ count = 3, lean = 0.25, far = 0.1, long = 1, open = 0.1, color = Color3.fromRGB(128, 16, 52) },
	{ count = 5, lean = 0.6, far = 0.2, long = 1.6, open = 0.2, color = Color3.fromRGB(176, 36, 84) },
	{ count = 6, lean = 0.95, far = 0.28, long = 2.2, open = 0.32, color = Color3.fromRGB(228, 78, 128) },
	{ count = 7, lean = 1.3, far = 0.34, long = 2.7, open = 0.44, color = Color3.fromRGB(255, 138, 176) },
}
local CHUNKS = { "PetalA", "PetalB", "PetalC" }

export type Open = {
	size: number,
	room: number, -- studs round the middle that stay free for a body
	inner: number, -- the first ring that is there: 1 for all of them
	stop: number, -- seconds until it breaks
}
type Chunk = { piece: Stage.Piece, ring: number, yaw: number, apart: Vector3 }

-- Opens at `base`, along its Y axis. The result breaks it.
function Flower.open(base: CFrame, open: Open): () -> ()
	local size, stop = open.size, open.stop
	local chunks: { Chunk } = {}
	for r = open.inner, #RINGS do
		local ring = RINGS[r]
		for i = 1, ring.count do
			for _, name in CHUNKS do
				local piece = Stage.take(name)
				if piece then
					piece.part.Transparency = 1
					Stage.tint(piece, ring.color)
					table.insert(chunks, {
						piece = piece,
						ring = r,
						yaw = 2 * math.pi * i / ring.count + r,
						apart = piece.middle + rng:NextUnitVector() * 0.25,
					})
				end
			end
		end
	end
	local spin = rng:NextNumber(0, 6)
	local live = true
	Stage.run(stop + 0.1, function(t)
		if not live then
			return
		end
		-- a slow turn while it opens, none while it stands still; then the cracks
		local u = t / stop
		local turn = spin + 0.7 * Stage.ease(u, 0.2, 0.82)
		local crack = Stage.ease(u, 0.89, 1) * 0.09
		for _, chunk in chunks do
			local ring = RINGS[chunk.ring]
			local grown = Stage.ease(u, ring.open, ring.open + 0.2)
			if grown <= 0 then
				continue
			end
			local over = 1 + 0.09 * math.sin(math.clamp((u - ring.open) / 0.29, 0, 1) * math.pi)
			local far = math.max(ring.far * size, open.room * (0.55 + 0.15 * chunk.ring))
			local yaw = chunk.yaw + turn + (1 - grown) * 0.9
			local frame = base
				* CFrame.Angles(0, yaw, 0)
				* CFrame.new(0, -0.1 * size, -far * grown)
				* CFrame.Angles(-(ring.lean * grown * over), 0, 0)
			local long = ring.long * size * (0.25 + 0.75 * grown)
			local part = chunk.piece.part
			part.CFrame = Stage.at(chunk.piece, frame * CFrame.new(chunk.apart * crack * size), long)
			part.Transparency = Glass.veil(part.Position, part.Size.Y)
			Stage.shine(chunk.piece, 0.3 + 0.9 * (1 - Stage.ease(u, ring.open + 0.08, ring.open + 0.32)) + crack * 14)
		end
	end)
	return function()
		live = false
		local middle = base.Position
		local floor = Kit.ground(middle + Vector3.new(0, 2, 0), 40).Y + 0.06
		for i, chunk in chunks do
			local at = chunk.piece.part.Position
			local out = (at - middle) * Vector3.new(1, 0.35, 1)
			out = if out.Magnitude > 0.1 then out.Unit else Vector3.yAxis
			local slow = i % 7 == 0 -- a few petals only turn slowly down
			Glass.release(
				chunk.piece,
				if slow
					then out * 7 + Vector3.new(0, 9, 0)
					else out * rng:NextNumber(16, 36) + Vector3.new(0, rng:NextNumber(6, 20), 0),
				{
					life = if slow then 1.5 else rng:NextNumber(0.7, 1.05),
					fall = if slow then 11 else 52,
					drag = if slow then 2 else 1.3,
					spin = if slow then 3 else 9,
					floor = floor,
				}
			)
		end
	end
end

return Flower
