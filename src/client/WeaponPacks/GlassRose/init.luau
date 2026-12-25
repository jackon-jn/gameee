--!strict
-- The Glass Rose: two daggers of dark glass. Every stab is a thorn of glass that shoots out whole and breaks, and what
-- it strikes grows a glass rose. The last blow of a full blade makes them all bloom and break at once.
-- The design is in docs/anims/glassrose.md.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local SlashPath = require(Shared.SlashPath)
local WeaponAnims = require(Shared.WeaponAnims)

local Glass = require(script.Glass)
local Lance = require(script.Lance)
local Opening = require(script.Opening)
local Roses = require(script.Roses)
local Stage = require(script.Stage)
local Storm = require(script.Storm)
local Voice = require(script.Voice)
local Worn = require(script.Worn)

local REACH = 4
local LONG = { 6, 6.4, 6, 6.4, 0, 10 } -- studs of thorn, by blow
local DEEP = 2.6 -- studs before the hand where the crown of the lunge opens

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
	local set = WeaponAnims.SETS.GlassRose
	for _, stroke in SlashPath.strokes(clip) do
		local path = SlashPath.read(clip, REACH, stroke, if stroke.side == 1 then set.wrist else set.leftWrist)
		if path then
			table.insert(list, path)
		end
	end
	return list
end

-- One thorn out of the hand that stabs. It goes where the body faces, and a little to the hand's own side, so that the
-- thorns of a fast row do not lie in one line.
local function stab(held: Held, step: number, stroke: SlashPath.Stroke, rate: number)
	local body = held.char.PrimaryPart
	local hand = if stroke.side == -1 and held.left then held.left else held.root
	if not body or not hand.Parent then
		return
	end
	local look, right = body.CFrame.LookVector, body.CFrame.RightVector
	local side = stroke.side
	local long = LONG[step]
	local from = hand.Position + look * 0.9
	local lift = if step == 6 then 0 else rng:NextNumber(-0.05, 0.09)
	Lance.stab(from, (look + right * side * 0.07 + Vector3.new(0, lift, 0)).Unit, long, 1.3, held.scale, rate)
	local frame = CFrame.lookAlong(from, look)
	if step == 6 then -- the lunge: the whole crown, large
		Lance.crown(frame * CFrame.new(0, 0, -DEEP), 0, 4, 7, 7.5, held.scale, rate)
	elseif step == 3 then -- low: along the ground
		Lance.furrow(CFrame.lookAlong(body.Position, look), 5, 8, held.scale, rate)
	elseif step == 4 then -- three in a row: to one side, to the other, and the last one up
		if stroke.from > 0.55 then
			Lance.crown(frame * CFrame.new(0, 0, -1.2), 0, 1.9, 5, 7, held.scale, rate)
		else
			Lance.fan(frame, { side * 0.45, side * 0.85, side * 1.25 }, 0.3, 9.5, held.scale, rate)
		end
	else -- far out to the hand's own side, the second one rising
		Lance.fan(frame, { side * 0.5, side * 0.95 }, if step == 1 then 0.1 else 0.42, 11, held.scale, rate)
	end
end

local pack = {
	left = CFrame.new(),
	-- first person, between blows: the right dagger low at the side, its point ahead and up
	rest = CFrame.new(1.9, -1.5, -2.6) * CFrame.Angles(math.rad(-48), math.rad(18), math.rad(16)),
	form = Stage.GLOW,

	wear = function(held: Held, model: Model, second: Model?)
		return Worn.wear(held.char, held.root, held.left, held.scale, model, second)
	end,

	reveal = function(held: Held)
		Opening.first(held)
	end,

	draw = function(held: Held)
		Opening.again(held)
	end,

	swing = function(held: Held, step: number, clip: WeaponAnims.Clip, speed: number, _full: boolean)
		if step >= 7 then
			Opening.charge(held) -- the thorns of the last blow belong to the storm
			return
		end
		local rate = math.clamp(speed, 0.75, 3)
		if step == 5 then
			local path = pathsOf(clip)[1]
			task.delay((if path then path.from else 0.12) / speed, function()
				local body = held.char.PrimaryPart
				if body and held.root.Parent then
					Lance.rip(body.CFrame, 6.5, held.scale, rate)
				end
			end)
			return
		end
		for _, stroke in SlashPath.strokes(clip) do
			local start = stroke.from + (stroke.to - stroke.from) * 0.45
			task.delay(start / speed, stab, held, step, stroke, rate)
		end
	end,

	hit = function(held: Held, target: Model, at: Vector3, step: number, _stab: boolean, heavy: boolean)
		if step >= 7 then
			return -- the storm shows its own blows
		end
		local body = held.char.PrimaryPart
		local way = if body then body.CFrame.LookVector else -Vector3.zAxis
		local side = if body then body.CFrame.RightVector else Vector3.xAxis
		side *= if step == 1 or rng:NextNumber() < 0.5 then -1 else 1
		local seen = at + side * 1.4 - way * 0.4 + Vector3.new(0, 0.8, 0) -- beside the wielder, who stands before it
		Glass.flash(target, heavy)
		Glass.star(seen, if heavy then 1.6 else 1.1)
		Glass.needles(seen, (side + way * 0.6).Unit, math.ceil((if heavy then 16 else 9) * held.scale), 1)
		if body then
			Roses.plant(held.char, body, target)
		end
	end,

	storm = function(held: Held, at: Vector3, caught: { Model })
		Storm.call(held, at, caught)
		Voice.storm(at)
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
