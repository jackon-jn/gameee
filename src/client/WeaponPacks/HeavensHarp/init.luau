--!strict
-- Looks and sounds of Heaven's Harp (Shared.WeaponPacks.HeavensHarp): every shot is a string that swings in the air, every
-- hit a note that rings in the body, and the sixth blow the wall of sound.
local Players = game:GetService("Players")

local Client = script.Parent.Parent
local Kit = require(Client.FireballFx.Kit)
local SoulKit = require(Client.WeaponFx.SoulKit)
local ViewAngle = require(Client.ViewAngle)

local Bow = require(script.Bow)
local Rings = require(script.Rings)
local Show = require(script.Show)
local Stage = require(script.Stage)
local Storm = require(script.Storm)
local Voice = require(script.Voice)
local Wave = require(script.Wave)
local Worn = require(script.Worn)

type Held = { char: Model, root: BasePart, left: BasePart?, scale: number }

-- On the back the bow stands on edge, its upper limb over the left shoulder (space of the torso).
local ON_BACK = CFrame.fromMatrix(Vector3.new(0.2, 0, 1.15), Vector3.new(0.8, 0.6, 0), Vector3.new(-0.6, 0.8, 0))

local rng = Random.new()

local pack = {
	left = CFrame.identity,
	form = Stage.GLOW,
	eyes = true,
	head = Vector3.zero,

	wear = function(held: Held, _: Model, second: Model?): SoulKit.Worn?
		return Worn.wear(held.char, held.root, held.left, held.scale, second)
	end,

	back = function(right: Model, _: BasePart, second: Model?): SoulKit.Worn?
		local pick = right:FindFirstChild("Plectrum", true)
		if pick then -- it belongs on a hand, not on the back
			pick:Destroy()
		end
		local carrier = second and second:FindFirstChildWhichIsA("BasePart")
		local first = carrier and carrier:FindFirstChildOfClass("Weld")
		local root = first and first.Part0
		if not (second and root) then
			return nil
		end
		local bow = Bow.new(second, root)
		return {
			step = function(dt)
				local weld = root:FindFirstChildOfClass("Weld")
				if weld then
					Bow.step(bow, dt, weld.C0:Inverse() * ON_BACK, nil, 0, 0.9)
				end
			end,
			drop = function()
				Bow.drop(bow)
			end,
		}
	end,

	reveal = function(held: Held)
		Show.first(held.char, held.scale)
	end,

	draw = function(held: Held)
		Show.again(held.char, held.scale)
	end,

	swing = function(held: Held, step: number, _: any, speed: number)
		Worn.swing(held.char, step, speed)
	end,

	throw = function(held: Held, head: CFrame, way: Vector3, _: any, step: number)
		return Wave.throw(head, way, step, held.scale)
	end,

	hit = function(held: Held, target: Model, _: Vector3, step: number, _: boolean, heavy: boolean)
		local at, size = Rings.box(target)
		local root = held.char.PrimaryPart
		local away = if root then at - root.Position else Vector3.zAxis
		local flat = Vector3.new(away.X, 0, away.Z)
		local way = if flat.Magnitude > 0.1 then flat.Unit else Vector3.zAxis
		local side = way:Cross(Vector3.yAxis) * (if rng:NextNumber() < 0.5 then -1 else 1)
		local wide = math.clamp(math.max(size.X, size.Z) * 0.5, 1.2, 9)
		local tall = math.clamp(size.Y, 4, 26)
		local eyes = held.char == Players.LocalPlayer.Character and ViewAngle.first()
		local bits = if eyes then 0.35 else 1
		if step == 6 then -- one of the three notes in the harp: the storm draws the big ones
			Rings.dashes(at + Vector3.new(0, tall * 0.1, 0), nil, math.ceil(7 * held.scale), bits)
			Rings.dashes(at, nil, math.ceil(7 * held.scale), bits, Stage.GOLD)
			return
		end
		-- beside the shooter's own back, where they can see it
		local seen = at + side * (wide + 1.2) - way * wide * 0.5 + Vector3.new(0, tall * 0.12, 0)
		-- the three quick blows are seen past the shooter's back: a wider chord makes up for their thin strings
		local small = math.min(wide, 4) * (if step <= 3 then 1.3 else 1)
		Rings.body(target, heavy)
		-- the note passes through the body and opens behind it
		Rings.open(
			Kit.facing(at + way * wide * 0.6 + Vector3.yAxis * 0.9, way),
			step,
			small * 0.7,
			small * 2.5,
			0.36,
			2.4
		)
		-- what it strikes answers in gold, a little later and further on
		Rings.open(
			Kit.facing(at + way * wide * 0.6 + Vector3.yAxis * 0.9, way),
			step + 1,
			small * 0.3,
			small * 1.6,
			0.44,
			3.6,
			Stage.GOLD
		)
		local many, long = math.ceil((if heavy then 10 else 6) * held.scale), (if heavy then 1.3 else 1) * bits
		Rings.dashes(seen, way, many, long)
		Rings.dashes(seen, way, many, long, Stage.GOLD)
		if heavy then
			Kit.flash(at, Stage.GLOW, 12)
			Rings.open(CFrame.new(at - Vector3.new(0, tall * 0.18, 0)), step + 1, small, small * 2.2, 0.36, tall * 0.2)
			local floor = Kit.floor(at)
			if floor then
				Kit.mark(floor, Rings.FIGURES[(step - 1) % 4 + 1], small * 3.6, 0.3, Stage.GLOW, 0.2)
			end
		end
	end,

	storm = function(held: Held, at: Vector3, caught: { Model })
		Storm.call(held.char, at, caught, held.scale)
	end,

	raise = function(held: Held)
		Worn.raise(held.char)
	end,

	block = function(held: Held, kind: string)
		Worn.struck(held.char, kind)
		Voice.struck(held.root.Position, kind)
	end,

	voice = Voice,
}

task.delay(1, function()
	Stage.warm()
	Rings.warm()
	Voice.warm()
end)

return pack
