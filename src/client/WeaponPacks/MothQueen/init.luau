--!strict
-- The Moth Queen on this client (idea and beats: docs/anims/mothqueen.md). Slashes are moth wings that come apart, hits
-- leave wing dust, moths come to it, and the sixth blow calls their queen.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SlashPath = require(ReplicatedStorage.Shared.SlashPath)
local WeaponAnims = require(ReplicatedStorage.Shared.WeaponAnims)

local Client = script.Parent.Parent
local Souls = require(Client.WeaponFx.Souls)

local Cut = require(script.Cut)
local Dust = require(script.Dust)
local Stage = require(script.Stage)
local Storm = require(script.Storm)
local Swarm = require(script.Swarm)
local Voice = require(script.Voice)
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
			Swarm.add(rng:NextNumber(0.6, 0.95), function(age)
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

local pack = {
	left = CFrame.new(),
	form = Stage.GLOW,

	wear = function(held: Held, model: Model, second: Model?)
		return Worn.wear(held.char, held.root, held.left, held.scale, model, second)
	end,

	-- The first draw: moths rise round the wielder, become the daggers, and the wings open and beat once.
	reveal = function(held: Held)
		gather(held, math.ceil(26 * math.max(held.scale, 0.6)), FORMED - 0.05)
		task.delay(FORMED, function()
			local body = rootOf(held.char)
			if not body or not held.root.Parent then
				return
			end
			Worn.spread(held.char, 0.55, 1.2)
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
		for i, path in pathsOf(clip) do
			if step == 6 and i > 1 then
				break -- the dive belongs to the storm
			end
			task.delay(math.max(path.from + (path.to - path.from) * 0.3, 0) / speed, function()
				if not body.Parent or not held.root.Parent then
					return
				end
				if step >= 5 or path.thrust then
					local way = body.CFrame.LookVector
					if step == 5 then
						Worn.spread(held.char, 0.5 / speed, 1.1)
					end
					Cut.stab(body.Position + way * 1.8 + Vector3.new(0, 0.3, 0), way, if step == 5 then 9 else 5, 1.05)
				else
					Cut.arc(held.char.PrimaryPart or body, body, path, 1.3 + step * 0.05, if step >= 3 then 2 else 1)
				end
			end)
		end
	end,

	hit = function(held: Held, target: Model, at: Vector3, step: number, _stab: boolean, heavy: boolean)
		local root = held.char.PrimaryPart
		local way = if root then root.CFrame.LookVector else Vector3.yAxis
		if step == 6 then -- the swarm bites: scales are torn off all over the body (the rest is the storm's)
			local middle, size = Dust.box(target)
			for _ = 1, 3 do
				local out = rng:NextUnitVector()
				Dust.spill(middle + out * size * 0.4, out * 12, math.ceil(8 * held.scale), 60)
			end
			return
		end
		local side = Vector3.new(rng:NextNumber(-0.6, 0.6), rng:NextNumber(0, 0.6), rng:NextNumber(-0.6, 0.6))
		Dust.star(at, if heavy then 1.1 else 0.75, way + side, math.ceil((if heavy then 14 else 9) * held.scale))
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
