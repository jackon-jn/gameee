--!strict
-- The glass roses that grow where a stab went in: up to seven on one body. They ride on it, swell when Full Bloom comes,
-- and break all at once, or crack by themselves after a while.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Client = script.Parent.Parent.Parent
local Kit = require(Client.FireballFx.Kit)
local Souls = require(Client.WeaponFx.Souls)

local Glass = require(script.Parent.Glass)
local Stage = require(script.Parent.Stage)

local Roses = {}

local rng = Random.new()

Roses.MOST = 7
local LASTS = 9 -- seconds without a new one until they crack
-- Where on the body each one sits: turned from the side the wielder stands on, and height as a share of the body's.
local TURN = { 0.5, -0.6, 0.1, -1.15, 1.05, -0.25, 0.75 }
local HIGH = { 0.2, 0.06, 0.36, 0.26, 0.02, -0.12, -0.2 }

type Rose = { piece: Stage.Piece, place: CFrame, size: number, age: number, turn: number }
type Bush = { core: BasePart, roses: { Rose }, fresh: number, swell: number, owner: Model }

local bushes: { [Model]: Bush } = {}
local link: RBXScriptConnection? = nil

-- Where a line that comes in from outside, against `out` and through `at`, meets the body that is seen. A large creature
-- is far from a box, and its parts answer no raycast.
local function skin(target: Model, at: Vector3, out: Vector3, far: number): Vector3?
	local start, nearest = at + out * far, 2 * far
	for _, part in Souls.bodyOf(target):GetDescendants() do
		if part:IsA("BasePart") and part.Transparency < 0.95 then
			local from, way = part.CFrame:PointToObjectSpace(start), part.CFrame:VectorToObjectSpace(-out)
			local a, b = (-part.Size / 2 - from) / way, (part.Size / 2 - from) / way
			local enter, leave = a:Min(b), a:Max(b)
			local first = math.max(enter.X, enter.Y, enter.Z)
			if first > 0 and first < math.min(leave.X, leave.Y, leave.Z) then
				nearest = math.min(nearest, first)
			end
		end
	end
	return if nearest < 2 * far then start - out * nearest else nil
end

local function clear(target: Model)
	local bush = bushes[target]
	if bush then
		bushes[target] = nil
		for _, rose in bush.roses do
			Stage.shine(rose.piece, 1)
			Stage.give(rose.piece)
		end
	end
end

local function step(dt: number)
	for target, bush in bushes do
		if not target.Parent or not bush.core.Parent then
			clear(target)
			continue
		end
		if os.clock() - bush.fresh > LASTS then
			Roses.burst(target, 0.5)
			continue
		end
		for _, rose in bush.roses do
			rose.age += dt
			local open = math.clamp(rose.age / 0.24, 0, 1)
			open = 1 + 2.4 * (open - 1) ^ 3 + 1.4 * (open - 1) ^ 2 -- a little too far, then back
			-- a closed bud is narrow and long; it spreads as it opens
			local wide, long =
				rose.size * bush.swell * math.max(open, 0.05), rose.size * bush.swell * (1.6 - 0.6 * open)
			local frame = bush.core.CFrame * rose.place * CFrame.Angles(0, rose.turn * (1 - open), 0)
			local part = rose.piece.part
			part.CFrame = Stage.stretch(rose.piece, frame, Vector3.new(wide, long, wide))
			part.Transparency = Glass.veil(frame.Position)
			Stage.shine(rose.piece, 1 + 2 * (1 - math.clamp(rose.age / 0.3, 0, 1)) + (bush.swell - 1) * 1.5)
		end
	end
	if not next(bushes) and link then
		link:Disconnect()
		link = nil
	end
end

-- One more on `target`, planted by `owner`.
function Roses.plant(owner: Model, root: BasePart, target: Model)
	local bush = bushes[target]
	if not bush then
		local core = Glass.core(target)
		if not core then
			return
		end
		bush = { core = core, roses = {}, fresh = 0, swell = 1, owner = owner }
		bushes[target] = bush
	end
	bush.fresh, bush.owner = os.clock(), owner
	local n = #bush.roses + 1
	if n > Roses.MOST then
		return
	end
	local piece = Stage.take("Bloom")
	if not piece then
		return
	end
	local middle, size = Glass.box(target)
	local toward = (root.Position - middle) * Vector3.new(1, 0, 1)
	toward = if toward.Magnitude > 0.1 then toward.Unit else Vector3.zAxis
	local out = CFrame.Angles(0, TURN[n], 0) * toward
	local radius = math.min(size.X, size.Z, size.Y * 0.4) * 0.5
	local at = middle
		+ out * radius
		+ Vector3.new(0, size.Y * (if size.Y > 9 then math.min(HIGH[n], 0.2) else HIGH[n]), 0)
	if size.Y > 9 then
		at = skin(target, at, out, size.Magnitude) or at
	end
	local frame = Kit.facing(at, (out + Vector3.new(0, 0.35, 0)).Unit)
	table.insert(bush.roses, {
		piece = piece,
		place = bush.core.CFrame:ToObjectSpace(frame),
		size = math.clamp(size.Y / 5, 0.7, 2.6) * rng:NextNumber(0.42, 0.52),
		age = 0,
		turn = rng:NextNumber(1.2, 2.4),
	})
	Glass.spill(at, out * 12, 5, 60)
	if not link then
		link = RunService.PreRender:Connect(step)
	end
end

-- How far they have grown for Full Bloom: 1 is as planted.
function Roses.swell(target: Model, by: number)
	local bush = bushes[target]
	if bush then
		bush.swell = by
	end
end

-- All of them break.
function Roses.burst(target: Model, strong: number)
	local bush = bushes[target]
	if not bush then
		return
	end
	local middle = bush.core.Position
	for _, rose in bush.roses do
		local at = rose.piece.part.Position
		local out = at - middle
		out = if out.Magnitude > 0.05 then out.Unit else Vector3.yAxis
		Glass.spill(at, out * 26 * strong, 6 + 8 * strong, 60)
		for _ = 1, 2 do
			Glass.shard(at, out * rng:NextNumber(10, 22) * strong + rng:NextUnitVector() * 6, {
				size = rose.size * 0.9,
				life = 0.55,
			})
		end
	end
	clear(target)
end

-- How many roses `owner` has standing on one body, 0..1.
function Roses.level(owner: Model): number
	local most = 0
	for _, bush in bushes do
		if bush.owner == owner then
			most = math.max(most, #bush.roses)
		end
	end
	return most / Roses.MOST
end

Players.PlayerRemoving:Connect(function(player)
	if player.Character then
		clear(player.Character)
	end
end)

return Roses
