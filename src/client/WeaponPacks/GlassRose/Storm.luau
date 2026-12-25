--!strict
-- Full Bloom. Both daggers go into the ground, thorn stems race to the target and bind it, a giant glass rose opens round
-- it petal by petal, everything stands still, and then all of it breaks at once. The clock starts with the hook
-- (0.4 s into the clip); the blow itself is at BLOW, as in Shared.WeaponPacks.GlassRose.
local Client = script.Parent.Parent.Parent
local Kit = require(Client.FireballFx.Kit)

local Glass = require(script.Parent.Glass)
local Roses = require(script.Parent.Roses)
local Stage = require(script.Parent.Stage)
local Vine = require(script.Parent.Vine)

local Storm = {}

local rng = Random.new()

local STAB, BOUND, STILL, BLOW = 0.05, 0.24, 1.02, 1.25
local GLOW = Stage.GLOW

-- The rings of the giant rose, from the inside: petals, lean outward, studs from its middle, length.
local RINGS = {
	{ count = 3, lean = 0.02, far = 0.12, long = 1.7, open = 0.34 },
	{ count = 5, lean = 0.24, far = 0.3, long = 2, open = 0.46 },
	{ count = 6, lean = 0.62, far = 0.42, long = 2.3, open = 0.58 },
	{ count = 7, lean = 1.02, far = 0.46, long = 2.4, open = 0.7 },
}
local CHUNKS = { "PetalA", "PetalB", "PetalC" }

type Chunk = { piece: Stage.Piece, ring: number, yaw: number, apart: Vector3 }

local function flower(base: Vector3, size: number, room: number, thin: boolean): () -> ()
	local chunks: { Chunk } = {}
	for r, ring in RINGS do
		if thin and r == 1 then
			continue
		end
		for i = 1, ring.count do
			for _, name in CHUNKS do
				local piece = Stage.take(name)
				if piece then
					piece.part.Transparency = 1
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
	Stage.run(BLOW + 0.1, function(t)
		if not live then
			return
		end
		-- a slow turn while it opens, none while it stands still; then the cracks
		local turn = spin + 0.7 * Stage.ease(t, 0.3, STILL)
		local crack = Stage.ease(t, BLOW - 0.13, BLOW) * 0.09
		for _, chunk in chunks do
			local ring = RINGS[chunk.ring]
			local open = Stage.ease(t, ring.open, ring.open + 0.26)
			if open <= 0 then
				continue
			end
			local over = 1 + 0.09 * math.sin(math.clamp((t - ring.open) / 0.36, 0, 1) * math.pi)
			local far = math.max(ring.far * size, room * (0.55 + 0.15 * chunk.ring))
			local frame = CFrame.new(base)
				* CFrame.Angles(0, chunk.yaw + turn + (1 - open) * 0.9, 0)
				* CFrame.new(0, -0.1 * size, -far * open)
				* CFrame.Angles(-(ring.lean * open * over), 0, 0)
			local long = ring.long / 2.1 * size * (0.25 + 0.75 * open)
			local part = chunk.piece.part
			part.CFrame = Stage.at(chunk.piece, frame * CFrame.new(chunk.apart * crack * size), long)
			part.Transparency = Glass.veil(part.Position)
			Stage.shine(chunk.piece, 1 + 1.3 * (1 - Stage.ease(t, ring.open + 0.1, ring.open + 0.4)) + crack * 26)
		end
	end)
	return function()
		live = false
		local floor = Kit.ground(base, 8).Y + 0.06
		for i, chunk in chunks do
			local at = chunk.piece.part.Position
			local out = (at - base) * Vector3.new(1, 0.35, 1)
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

-- Three stems from the daggers along the ground to `target`, then up round it.
local function bind(
	from: Vector3,
	target: Model,
	size: number,
	room: number,
	high: number,
	lead: boolean
): { Vine.Vine }
	local vines: { Vine.Vine } = {}
	local amount = if lead then 3 else 1
	for k = 1, amount do
		local vine = Vine.make(if lead then 15 else 11, 0.8 * size)
		table.insert(vines, vine)
		local middle = Glass.box(target)
		local flat = (middle - from) * Vector3.new(1, 0, 1)
		local way = if flat.Magnitude > 0.1 then flat.Unit else Vector3.zAxis
		local side = Vector3.new(way.Z, 0, -way.X)
		local foot = Kit.ground(middle, high + 6)
		local bend = (k - (amount + 1) / 2) * 1.6 + (if lead then 0 else rng:NextNumber(-1, 1))
		local start = math.atan2(-way.X, -way.Z) + bend * 0.7
		local round = if k % 2 == 0 then -1 else 1
		local radius = room + 0.35 * size
		local function curve(u: number): Vector3
			if u < 0.4 then
				local v = u / 0.4
				local land = foot + Vector3.new(math.sin(start), 0, math.cos(start)) * radius
				local hump = math.abs(math.sin(v * math.pi * 2.5)) * 0.55 * size
				return from:Lerp(land, v) + side * bend * math.sin(v * math.pi) * 1.3 + Vector3.new(0, hump, 0)
			end
			local v = (u - 0.4) / 0.6
			local angle = start + round * v * math.pi * 2.3
			return foot
				+ Vector3.new(math.sin(angle), 0, math.cos(angle)) * radius * (1 - 0.12 * v)
				+ Vector3.new(0, v * high * 0.78, 0)
		end
		Stage.run(BLOW + 0.1, function(t)
			if vine.gone == 0 then
				Vine.lay(vine, curve, math.clamp((t - STAB) / (BOUND + 0.1 - STAB), 0, 1))
			end
		end)
	end
	return vines
end

-- `at` is the ground between those `caught`, nearest first; `scale` the share of particles.
function Storm.call(
	held: { char: Model, root: BasePart, left: BasePart?, scale: number },
	at: Vector3,
	caught: { Model }
)
	local body = held.char.PrimaryPart
	if not body then
		return
	end
	local scale = held.scale
	local look = body.CFrame.LookVector * Vector3.new(1, 0, 1)
	look = if look.Magnitude > 0.1 then look.Unit else Vector3.zAxis
	local stab = Kit.ground(body.Position + look * 1.8, 9)

	task.delay(STAB, function() -- the daggers go in
		Kit.flash(stab, GLOW, 9)
		Glass.star(stab + Vector3.new(0, 0.5, 0), 0.9)
		Glass.spill(stab, Vector3.new(0, 24, 0), 18 * scale, 55)
		for _ = 1, 5 do
			Glass.shard(
				stab,
				look * 6 + rng:NextUnitVector() * 9 + Vector3.new(0, 12, 0),
				{ size = 0.5, life = 0.6, fall = 46, floor = stab.Y }
			)
		end
	end)

	type Hold = { target: Model, vines: { Vine.Vine }, crash: () -> (), size: number, high: number }
	local holds: { Hold } = {}
	for i, target in caught do
		if i > 5 then
			break
		end
		local _, box = Glass.box(target)
		local high = math.clamp(box.Y, 3.5, 24)
		-- a giant gets a larger one, but not so large that the player stands inside it
		local size = if high < 12 then math.max(high / 5, 0.85) else 2.4 + (high - 12) / 9
		if i > 1 then
			size *= 0.72
		end
		local room = math.clamp(math.min(box.X, box.Z) * 0.5, 0.7, 5)
		local middle = Glass.box(target)
		local base = Kit.ground(middle, high + 6)
		table.insert(holds, {
			target = target,
			vines = bind(stab, target, size, room, high, i == 1),
			crash = flower(base, size * 1.75, room, i > 1),
			size = size,
			high = high,
		})
	end
	if #holds == 0 then -- nobody caught: it still opens where the daggers point
		local base = Kit.ground(at, 9)
		local crash = flower(base, 1.75, 0.7, false)
		task.delay(BLOW, function()
			crash()
			Kit.flash(base + Vector3.new(0, 3, 0), GLOW, 16)
			Glass.star(base + Vector3.new(0, 3, 0), 1.7)
			Glass.spill(base + Vector3.new(0, 2.5, 0), nil, 34 * scale)
		end)
		return
	end

	task.delay(BOUND, function()
		for _, hold in holds do
			Glass.flash(hold.target, false)
		end
	end)
	Stage.run(BLOW, function(t)
		for _, hold in holds do
			Roses.swell(hold.target, 1 + 0.75 * Stage.ease(t, 0.3, 0.9))
		end
	end, function()
		for i, hold in holds do
			local heart = Glass.box(hold.target)
			hold.crash()
			for _, vine in hold.vines do
				Vine.crack(vine, vine.amount, Vector3.new(0, 14, 0), 0.7)
			end
			Roses.burst(hold.target, 1.3)
			Glass.flash(hold.target, true)
			-- the star stands a little toward the eye, so that the body does not hide it
			local eye = (workspace.CurrentCamera.CFrame.Position - heart).Unit
			Glass.star(heart + eye * hold.size * 1.6, 1.7 * hold.size)
			Glass.spill(heart, nil, 30 * scale / i)
			Glass.glints(heart, 30, 22 * scale / i)
			if i == 1 then
				Kit.flash(heart, GLOW, 16)
				local ground = Kit.ground(heart, hold.high + 6) + Vector3.new(0, 0.3, 0)
				for k = 1, 8 do -- low over the ground to every side
					local a = k / 8 * 2 * math.pi
					Glass.needles(
						ground,
						Vector3.new(math.sin(a), 0.12, math.cos(a)),
						5 * scale,
						1.2 * math.min(hold.size, 2)
					)
				end
			end
		end
	end)
end

return Storm
