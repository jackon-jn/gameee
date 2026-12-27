--!strict
-- The Fate Cards on this client (idea and beats: docs/anims/fatecards.md). A book deals gold tarot cards that circle its
-- reader; every hit turns one to its face, and when all five lie open the last card is drawn, turns over and falls.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local WeaponAnims = require(ReplicatedStorage.Shared.WeaponAnims)
local Weapons = require(ReplicatedStorage.Shared.Weapons)

local Light = require(script.Light)
local Opening = require(script.Opening)
local Stage = require(script.Stage)
local Storm = require(script.Storm)
local Throw = require(script.Throw)
local Voice = require(script.Voice)
local Worn = require(script.Worn)

type Held = { char: Model, root: BasePart, left: BasePart?, scale: number }

-- The cut every card leaves, as the wielder sees it (x right, y up): its length and slant, its bend, its width.
local CUTS: { { { way: Vector3, bow: Vector3, wide: number } } } = {
	{ { way = Vector3.new(-7.5, 1.6, 0), bow = Vector3.new(0.3, 1.5, 0), wide = 0.8 } },
	{ { way = Vector3.new(7.5, 2.4, 0), bow = Vector3.new(0.4, -1.5, 0), wide = 0.8 } },
	{ { way = Vector3.new(1.2, -13, 0), bow = Vector3.new(2.6, 0.3, 0), wide = 1.5 } }, -- the saw: straight down
	{ { way = Vector3.new(-6, 6.5, 0), bow = Vector3.new(-1.2, -1.1, 0), wide = 0.9 } },
	{ -- the heaviest: two cuts that cross
		{ way = Vector3.new(11, -8, 0), bow = Vector3.new(1.3, 1.8, 0), wide = 1.5 },
		{ way = Vector3.new(-11, -8, 0), bow = Vector3.new(-1.3, 1.8, 0), wide = 1.5 },
	},
}

local struck: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any -- when a reader's card last cut something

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
		local reader = Players:GetPlayerFromCharacter(held.char)
		local name, from = Worn.release(held.char)
		local start = if from then from.Position else head.Position
		return Throw.card(
			if full then "Great" else name,
			start,
			if body then body.Position else start,
			way,
			if full then 6 else step,
			held.scale,
			reader ~= nil and reader:GetAttribute("Element") == "Fire"
		)
	end,

	hit = function(held: Held, target: Model, _at: Vector3, step: number, _stab: boolean, heavy: boolean)
		local body = held.char.PrimaryPart
		local way = if body then body.CFrame.LookVector else Vector3.zAxis
		Stage.flash(target, heavy)
		if step == 6 then -- the rest belongs to the storm
			return
		end
		local cuts = CUTS[step] or CUTS[1]
		local first = os.clock() - (struck[held.char] or 0) > 0.09 -- the others in one blow get one small cut each
		struck[held.char] = os.clock()
		local middle, size = Stage.box(target)
		local tall = size.Y > 8
		local place = middle + Vector3.new(0, if tall then size.Y * 0.18 else 0.5, 0)
		local camera = workspace.CurrentCamera.CFrame.Position
		local eye = (place - camera).Magnitude
		local big = math.clamp(size.Y / 5.5, 1, 1.8) * math.clamp(eye / 22, 0.45, 1.25) * (if first then 1 else 0.5)
		local lift = math.max(size.X, size.Z) / 2 + 1
		-- drawn flat to whoever looks: seen from the side or by the one who is hit it is the same whole crescent
		local view = CFrame.lookAt(camera, place)
		local right = view.RightVector
		if right:Dot(way:Cross(Vector3.yAxis)) < 0 then
			right = -right
		end
		local function flat(v: Vector3): Vector3
			return right * v.X + view.UpVector * v.Y
		end
		if step == 5 then -- the two bows cross above their middle: the crossing belongs on the chest
			place -= view.UpVector * 0.7 * big
		end
		for i, cut in cuts do
			if i > 1 and not first then
				break
			end
			Light.cut(
				place,
				flat(cut.way) * big,
				flat(cut.bow) * big,
				cut.wide * big,
				if heavy then 0.27 else 0.19,
				lift
			)
		end
		local along = flat(cuts[1].way)
		Stage.star(
			place - way * 0.6,
			if heavy then 1.5 else 0.8,
			along,
			math.ceil((if heavy then 14 else 7) * held.scale)
		)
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
task.delay(1, Light.warm)

return pack
