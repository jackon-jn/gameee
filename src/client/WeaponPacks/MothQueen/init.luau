--!strict
-- The Moth Queen on this client (idea and beats: docs/anims/mothqueen.md). Slashes are cut out of wing membrane and tear into scales, hits
-- leave wing dust, moths come to it, and the sixth blow calls their queen.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SlashPath = require(ReplicatedStorage.Shared.SlashPath)
local WeaponAnims = require(ReplicatedStorage.Shared.WeaponAnims)

local Client = script.Parent.Parent
local Souls = require(Client.WeaponFx.Souls)

local Cut = require(script.Cut)
local Dust = require(script.Dust)
local Shroud = require(script.Shroud)
local Stage = require(script.Stage)
local Storm = require(script.Storm)
local Swarm = require(script.Swarm)
local Voice = require(script.Voice)
local Wings = require(script.Wings)
local Worn = require(script.Worn)

local REACH = 4 -- `reach` of the style in Shared.WeaponPacks.MothQueen
local FORMED = 1.1 -- seconds into the first draw at which the daggers are whole (Systems/Combat/Look)

type Held = { char: Model, root: BasePart, left: BasePart?, scale: number }

local rng = Random.new()
local paths: { [WeaponAnims.Clip]: { SlashPath.Path } } = {}

local function pathsOf(clip: WeaponAnims.Clip): { SlashPath.Path }
	local known = paths[clip]
	if known then
		return known
	end
	local list: { SlashPath.Path } = {}
	paths[clip] = list
	do
		local set = WeaponAnims.SETS.MothQueen
		for _, stroke in SlashPath.strokes(clip) do
			local path = SlashPath.read(clip, REACH, stroke, if stroke.side == 1 then set.wrist else set.leftWrist)
			if path then
				table.insert(list, path)
			end
		end
	end
	return list
end

local function rootOf(char: Model): BasePart?
	local root = char:FindFirstChild("Torso") or char.PrimaryPart
	return if root and root:IsA("BasePart") then root else nil
end

-- Moths and dust that gather at both hands: `amount` of them from the ground around, within `seconds`.
local function gather(held: Held, amount: number, seconds: number)
	local body = rootOf(held.char)
	if not body then
		return
	end
	for i = 1, amount do
		local hand = if i % 2 == 0 and held.left then held.left else held.root
		local turn = i / amount * math.pi * 4
		local start = seconds * 0.45 * (i / amount)
		local flight = seconds * 0.55
		task.delay(start, function()
			Swarm.add(if i % 5 == 0 then 1.7 else rng:NextNumber(0.7, 1.1), function(age)
				local u = age / flight
				if u >= 1 or not hand.Parent or not body.Parent then
					Dust.spill(hand.Position, Vector3.new(0, 4, 0), 4)
					return nil, 0
				end
				-- a spiral that rises round the body and closes on the hand
				local a = turn + u * 5
				local r = 4.2 * (1 - u * 0.55)
				local around = body.Position + Vector3.new(math.cos(a) * r, -2.6 + 4.6 * u, math.sin(a) * r)
				local goal = hand.Position + hand.CFrame.UpVector * (0.4 + (i % 5) * 0.55)
				return CFrame.new(around:Lerp(goal, Stage.ease(u, 0.55, 1))), 0
			end)
		end)
	end
end

-- The beat with which the daggers are whole: a pair of wings of light, far bigger than the worn ones, leaves the back of
-- `body`, opens round the wielder and comes apart into dust and moths.
local function beatOut(body: BasePart)
	local set = Wings.make()
	if not set then
		return
	end
	local look = Vector3.new(body.CFrame.LookVector.X, 0, body.CFrame.LookVector.Z)
	local ahead = if look.Magnitude > 0.1 then look.Unit else -Vector3.zAxis
	local shed = false
	Stage.run(0.95, function(t)
		local open = Stage.ease(t, 0, 0.22)
		local leave = Stage.ease(t, 0.45, 0.95)
		if leave > 0 and not shed then
			shed = true
			Wings.points(set, function(point)
				Dust.spill(point, Vector3.new(0, 6, 0), 12, 70)
				Swarm.add(0.8, Swarm.away(point, (point - body.Position).Unit * 9 + Vector3.new(0, 4, 0), 1))
			end)
		end
		local at = body.Position - ahead * (0.9 + 0.5 * open) + Vector3.new(0, 0.5 + 0.5 * open, 0)
		Wings.pose(set, CFrame.lookAlong(at, -ahead), {
			size = 0.7 + 1.5 * open + 0.35 * leave,
			fold = 60 * (1 - open) - 8 * open + 20 * leave,
			droop = 50 * (1 - open) - 8 * open,
			spread = 4,
			veil = math.max(0.3 + 0.7 * leave, 1 - open * 1.6),
		})
	end, function()
		Wings.drop(set)
	end)
end

local pack = {
	left = CFrame.new(),
	form = Stage.GLOW,

	wear = function(held: Held, model: Model, second: Model?)
		return Worn.wear(held.char, held.root, held.left, held.scale, model, second)
	end,

	-- The first draw: moths rise round the wielder and close over them in three shells; inside, the daggers
	-- form. The shells burst as the wings open and beat once, over the mark of a large moth.
	reveal = function(held: Held)
		gather(held, math.ceil(40 * math.max(held.scale, 0.6)), FORMED - 0.05)
		local chest = rootOf(held.char)
		if chest then
			Shroud.close(function()
				return chest.Position - Vector3.new(0, 0.6, 0)
			end, Vector3.new(2.5, 3.2, 2.3), { 0.2, 0.45, 0.7 }, FORMED, 4)
		end
		task.delay(FORMED, function()
			local body = rootOf(held.char)
			if not body or not held.root.Parent then
				return
			end
			beatOut(body)
			Worn.spread(held.char, 0.7, 1.3)
			Dust.star(held.root.Position, 0.5, nil, 0)
			if held.left then
				Dust.star(held.left.Position, 0.5, nil, 0)
			end
			task.wait(0.22) -- the beat rolls the dust out
			for i = 1, 12 do
				local turn = i / 12 * math.pi * 2
				local way = Vector3.new(math.cos(turn), 0.1, math.sin(turn))
				Dust.spill(body.Position + way * 1.6 - Vector3.new(0, 1.8, 0), way * 20, 5, 16)
			end
			for i = 1, 6 do
				local turn = i / 6 * math.pi * 2
				local way = Vector3.new(math.cos(turn) * 8, 5, math.sin(turn) * 8)
				Swarm.add(0.75, Swarm.away(body.Position + way * 0.25, way, 0.9))
			end
		end)
	end,

	draw = function(held: Held)
		gather(held, 6, 0.4)
	end,

	swing = function(held: Held, step: number, clip: WeaponAnims.Clip, speed: number, _full: boolean)
		local body = rootOf(held.char)
		if not body then
			return
		end
		local rate = math.clamp(speed, 0.75, 2)
		if step == 5 then -- the wings are open before the lunge flies
			Worn.spread(held.char, 0.6 / speed, 1.1)
		end
		for i, path in pathsOf(clip) do
			if step == 6 and i > 1 then
				break -- the dive belongs to the storm
			end
			task.delay(math.max(path.from + (path.to - path.from) * 0.3, 0) / speed, function()
				if not body.Parent or not held.root.Parent then
					return
				end
				if step >= 5 or path.thrust then
					Cut.stab(body, (held.char.PrimaryPart or body).CFrame.LookVector, if step == 5 then 9 else 5, rate)
				else
					local root, moths = held.char.PrimaryPart or body, if step >= 3 then 2 else 1
					Cut.arc(root, step, i, rate, moths)
					if step == 4 then -- one stroke of both hands
						task.delay(0.04 / speed, Cut.arc, root, step, 2, rate, moths)
					end
				end
			end)
		end
	end,

	hit = function(held: Held, target: Model, at: Vector3, step: number, _stab: boolean, heavy: boolean)
		local root = held.char.PrimaryPart
		local way = if root then root.CFrame.LookVector else Vector3.yAxis
		local side = if root then root.CFrame.RightVector else Vector3.xAxis
		if step ~= 6 then -- the storm's beats would keep the body lit inside its cocoon
			Dust.flash(target, heavy)
		end
		if step == 6 then -- the swarm bites: scales are torn off all over the body (the rest is the storm's)
			local middle, size = Dust.box(target)
			for _ = 1, 3 do
				local out = rng:NextUnitVector()
				Dust.spill(middle + out * size * 0.4, out * 12, math.ceil(8 * held.scale), 60)
			end
			return
		end
		-- the wielder stands between the camera and the blow: the star sits beside them, the sparks leave along the cut
		side *= if step == 1 or rng:NextNumber() < 0.5 then -1 else 1
		local seen = at + side * 1.4 - way * 0.4 + Vector3.new(0, 0.8, 0)
		local out = (side + way * 0.5 + Vector3.new(0, rng:NextNumber(-0.3, 0.5), 0)).Unit
		Dust.star(seen, if heavy then 1.6 else 1.1, out, math.ceil((if heavy then 18 else 12) * held.scale))
		Dust.spill(seen, out * (if heavy then 26 else 19), math.ceil((if heavy then 18 else 10) * held.scale), 26)
		local _, fresh = Dust.coat(target, 1, held.scale)
		if fresh then -- the dust calls the first two moths
			local _, size = Dust.box(target)
			for i = 1, 2 do
				Swarm.add(
					0.8,
					Swarm.orbit(function()
						return if Dust.level(target) > 0 then Souls.bodyOf(target):GetPivot().Position else nil
					end, math.max(size.X, size.Z) * 0.5 + 0.8, i * math.pi, 3.1)
				)
			end
		end
	end,

	storm = function(held: Held, at: Vector3, caught: { Model })
		Storm.call(held.char, at, caught, held.scale)
	end,

	raise = function(held: Held)
		Worn.raise(held.char)
	end,

	block = function(held: Held, kind: string, _mine: boolean)
		Worn.struck(held.char, kind)
		Voice.struck(held.root.Position, kind)
	end,

	voice = Voice,
}

task.delay(1, Stage.warm) -- after everything else that starts with the game

return pack
