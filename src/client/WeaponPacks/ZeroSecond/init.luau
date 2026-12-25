--!strict
-- Zero Second in play: the hooks of Client.WeaponPacks for the katana that cuts in stopped time. A swing leaves moments
-- of the blade standing in the air, a hit is a cut that hangs and lands later, and the sixth blow is the stopped second
-- (docs/anims/zerosecond.md).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SlashPath = require(ReplicatedStorage.Shared.SlashPath)
local WeaponAnims = require(ReplicatedStorage.Shared.WeaponAnims)

local Client = script.Parent.Parent
local Kit = require(Client.FireballFx.Kit)

local Cut = require(script.Cut)
local Eyes = require(script.Eyes)
local Images = require(script.Images)
local Stage = require(script.Stage)
local Storm = require(script.Storm)
local Voice = require(script.Voice)
local Worn = require(script.Worn)

type Held = { char: Model, root: BasePart, left: BasePart?, scale: number }

local STORM = 6 -- the blow that stops the second
local WAITS = 0.3 -- seconds a cut hangs before it lands
local GATHER, FORMED = 0.9, 1.06 -- seconds of the first draw: the moments run together, the sword is whole

local rng = Random.new()
local pack = {}
-- how large the last one hit was, and when: against a giant the crescents are larger too
local grown: { [BasePart]: number } = setmetatable({}, { __mode = "k" }) :: any
local met: { [BasePart]: number } = setmetatable({}, { __mode = "k" }) :: any

pack.form = Stage.GLOW
-- first person: near the lower right corner, its edge ahead
pack.rest = CFrame.new(2.7, -2.9, -4) * CFrame.Angles(math.rad(-34), math.rad(-12), math.rad(14))
pack.eyes = true

function pack.wear(held: Held, _model: Model, _second: Model?)
	return Worn.wear(held.char, held.root, held.scale)
end

-- The first draw: seven moments of one sword stand round the wielder, tick by tick, and run together in the hand.
function pack.reveal(held: Held)
	local base = held.char.PrimaryPart
	if not base then
		return
	end
	if Eyes.own(held.char) then
		Eyes.reveal(held.char, pack.rest, held.scale)
		return
	end
	local count = 7
	for i = 1, count do
		local piece = Stage.take("Echo")
		if not piece then
			return
		end
		local angle = math.rad(-114 + 38 * (i - 1))
		local from = 0.06 + 0.105 * (i - 1)
		local spot = CFrame.Angles(0, -angle, 0)
			* CFrame.new(0, -0.7, -3.5)
			* CFrame.Angles(math.rad(-16), math.pi / 2, 0)
		local lit = false
		piece.part.Transparency = 1
		Stage.run(FORMED + 0.05, function(t)
			if t < from or not base.Parent then
				return
			end
			if not lit then
				lit = true
				Cut.star((base.CFrame * spot * CFrame.new(0, 3.4, 0)).Position, 1.8, false)
			end
			local pull = Stage.ease(t, GATHER, FORMED) ^ 2
			-- each stands a hand's breadth lower at first and is still at once
			local rise = CFrame.new(0, -0.7 * (1 - Stage.ease(t, from, from + 0.07)), 0)
			piece.part.Transparency = 0.12
			piece.part.CFrame = Stage.at(piece, (base.CFrame * spot * rise):Lerp(held.root.CFrame, pull), 0.95)
		end, function()
			Stage.give(piece)
		end)
	end
	task.delay(FORMED, function()
		if not held.root.Parent then
			return
		end
		local guard = held.root.CFrame * CFrame.new(0, 0.9, 0)
		Cut.star(guard.Position, 5, false)
		Cut.slivers(guard.Position, guard.YVector * 46, 16 * held.scale, 14)
		local floor = Kit.ground(base.Position)
		for i = 1, 6 do
			local a = i / 6 * math.pi * 2
			Cut.puff(floor + Vector3.new(math.cos(a), 0.2, math.sin(a)) * 2, 1, 0.8)
		end
	end)
end

-- A later draw: three moments along the way of the blade close up on it.
function pack.draw(held: Held)
	for i = 1, 3 do
		local piece = Stage.take("Echo")
		if not piece then
			return
		end
		local off = math.rad(30 * (4 - i))
		local shut = 0.14 + 0.09 * i
		piece.part.Transparency = 1
		Stage.run(shut, function(t)
			if not held.root.Parent then
				return
			end
			piece.part.Transparency = if t < 0.03 * i then 1 else 0.3
			local turn = off * (1 - Stage.ease(t, shut - 0.06, shut))
			piece.part.CFrame = Stage.at(piece, held.root.CFrame * CFrame.Angles(0, 0, turn), 0.95)
		end, function()
			Stage.give(piece)
		end)
	end
	task.delay(0.4, function()
		if held.root.Parent then
			Cut.star((held.root.CFrame * CFrame.new(0, 0.9, 0)).Position, 2.6, false)
		end
	end)
end

function pack.swing(held: Held, step: number, clip: WeaponAnims.Clip, speed: number, _full: boolean)
	local root = held.char.PrimaryPart
	if not root then
		return
	end
	local rate = math.clamp(speed, 0.75, 2)
	for i, stroke in SlashPath.strokes(clip) do
		local long = (stroke.to - stroke.from) / speed
		task.delay(stroke.from / speed, function()
			if held.root.Parent then
				-- light blows leave a few moments, the last ones a whole fan
				Cut.moments(held.root, long, if step >= 4 then 0.4 else 0.52, 0.13 / rate, if step >= 4 then 7 else 5)
			end
		end)
		task.delay((stroke.from + (stroke.to - stroke.from) * 0.25) / speed, function()
			if root.Parent and held.root.Parent then
				Cut.arc(
					root,
					step,
					i,
					rate,
					Eyes.own(held.char),
					if os.clock() - (met[root] or 0) < 3 then grown[root] else 1
				)
			end
		end)
		if step < STORM then
			task.delay((stroke.from + (stroke.to - stroke.from) * 0.6) / speed, function()
				if held.root.Parent then
					Images.keep(held.char, held.root, step)
				end
			end)
		end
	end
end

function pack.hit(held: Held, target: Model, at: Vector3, step: number, _stab: boolean, heavy: boolean)
	local root = held.char.PrimaryPart
	if not root then
		return
	end
	if step == STORM then
		Cut.flash(target, nil, heavy)
		return -- its cuts are placed in Storm
	end
	local middle, size = Cut.box(target)
	local tall = math.clamp(size.Y, 4, 20)
	local toward = root.Position - middle
	local near = if toward.Magnitude > 0.1 then toward.Unit * math.min(tall * 0.16, 2) else Vector3.zero
	-- the cut goes through the breast of a person, and where the blade was on a giant
	local spot = Vector3.new(middle.X, if tall > 8 then at.Y else middle.Y + 0.4, middle.Z) + near
	local offset = spot - middle
	local big = step >= 4
	local tilt = CFrame.fromAxisAngle(root.CFrame.LookVector, rng:NextNumber(-0.16, 0.16))
	local way = tilt:VectorToWorldSpace(Cut.across(root, step))
	local size2 = math.clamp(tall / 5, 1, 1.8)
	grown[root], met[root] = math.clamp(tall / 5, 1, 2.6) ^ 0.6, os.clock()
	Cut.star(spot, (if big then 5 else 3.8) * size2, false)
	Cut.slivers(spot, way * 34, (if big then 9 else 6) * held.scale)
	Cut.flash(target, 0.05)
	Cut.debt(function()
		return if target.Parent then Cut.box(target) + offset else spot
	end, way, (if big then 17 else 13) * size2, (if big then 0.42 else 0.32) * size2 ^ 0.3, WAITS, 12 * held.scale)
	task.delay(WAITS, function()
		if target.Parent then
			Cut.flash(target, nil, big)
			Voice.land((Cut.box(target)), big)
		end
	end)
end

function pack.storm(held: Held, at: Vector3, caught: { Model })
	Storm.call(held.char, held.root, at, caught, held.scale)
	Voice.storm(at, held.root)
end

function pack.raise(held: Held)
	Worn.raise(held.char)
end

function pack.block(held: Held, kind: string, _mine: boolean)
	Worn.struck(held.char, kind)
	Voice.struck(held.root.Position, kind)
end

pack.voice = Voice

task.delay(1, Stage.warm)
task.spawn(Voice.warm)

return pack
