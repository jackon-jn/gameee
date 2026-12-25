--!strict
-- The Fate Cards on this client (idea and beats: docs/anims/fatecards.md). A book deals gold tarot cards that circle its
-- reader; every hit turns one to its face, and when all five lie open the last card is drawn, turns over and falls.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local WeaponAnims = require(ReplicatedStorage.Shared.WeaponAnims)
local Weapons = require(ReplicatedStorage.Shared.Weapons)

local Opening = require(script.Opening)
local Stage = require(script.Stage)
local Storm = require(script.Storm)
local Throw = require(script.Throw)
local Voice = require(script.Voice)
local Worn = require(script.Worn)

type Held = { char: Model, root: BasePart, left: BasePart?, scale: number }

local pack = {
	left = CFrame.new(0, 0.4, 0),
	form = Stage.GOLD,
	eyes = true, -- the reading stays in sight in first person, small and low
	head = Vector3.new(0, 0.5, 0),

	wear = function(held: Held, _model: Model, second: Model?)
		return Worn.wear(held.char, held.root, held.left, held.scale, second)
	end,

	back = function(_model: Model, root: BasePart, second: Model?)
		return Worn.back(root, second)
	end,

	reveal = function(held: Held)
		Opening.show(held.char, held.scale)
	end,

	draw = function(held: Held)
		Opening.quick(held.char, held.scale)
	end,

	swing = function(held: Held, _step: number, _clip: WeaponAnims.Clip, speed: number, _full: boolean)
		Worn.rate(held.char, speed)
	end,

	throw = function(
		held: Held,
		head: CFrame,
		way: Vector3,
		_shot: Weapons.Shot,
		step: number,
		full: boolean
	): Throw.Bolt
		local body = held.char.PrimaryPart
		local name, from = Worn.release(held.char)
		local start = if from then from.Position else head.Position
		return Throw.card(
			if full then "Great" else name,
			start,
			if body then body.Position else start,
			way,
			if full then 6 else step,
			held.scale
		)
	end,

	hit = function(held: Held, target: Model, at: Vector3, step: number, _stab: boolean, heavy: boolean)
		local body = held.char.PrimaryPart
		local way = if body then body.CFrame.LookVector else Vector3.zAxis
		Stage.flash(target, heavy)
		if step == 6 then -- the rest belongs to the storm
			return
		end
		local side = if body then body.CFrame.RightVector else Vector3.xAxis
		local cut = if step == 1
			then -side
			elseif step == 2 then side
			elseif step == 4 then Vector3.yAxis - side
			else -Vector3.yAxis
		local place = at - way * 0.6 + Vector3.new(0, 0.6, 0)
		Stage.star(place, if heavy then 1.7 else 1, cut, math.ceil((if heavy then 16 else 9) * held.scale))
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

	voice = {
		swing = Voice.swing,
		hit = Voice.hit,
		reveal = Voice.reveal,
		stow = Voice.stow,
		raise = Voice.raise,
	},
}

task.delay(1, Stage.warm)

return pack
