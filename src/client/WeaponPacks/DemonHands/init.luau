--!strict
-- The Demon Hands on this client: the gauntlets on the wielder's fists, the pair of demon arms that repeats every punch,
-- and the storm of a hundred fists.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local WeaponAnims = require(ReplicatedStorage.Shared.WeaponAnims)

local Client = script.Parent.Parent
local Feel = require(Client.Feel)
local ViewAngle = require(Client.ViewAngle)

local Force = require(script.Force)
local Stage = require(script.Stage)
local Storm = require(script.Storm)
local Voice = require(script.Voice)
local Worn = require(script.Worn)

local FORMED = 1.1 -- seconds into the first draw at which the gauntlets are whole (Systems/Combat/Look)
local STORM = { 0.15, 0.55, 0.7, 0.87, 1.05 } -- the wielder's own punches during the summon

local REST = Vector3.new(-0.24, 0.12, -0.96).Unit -- where the right fist points between blows, seen from the camera

type Held = { char: Model, root: BasePart, left: BasePart?, scale: number }

local function rootOf(char: Model): BasePart?
	local root = char.PrimaryPart or char:FindFirstChild("Torso")
	return if root and root:IsA("BasePart") then root else nil
end

local function isOwn(char: Model): boolean
	return char == Players.LocalPlayer.Character
end

local pack = {
	left = WeaponAnims.grip(0):Inverse() * WeaponAnims.grip(90), -- both lie along the forearm
	-- first person: the right forearm points ahead beside a foe, as the left one does, and not across the view
	rest = CFrame.fromMatrix(Vector3.new(1.75, -1, -1.35), REST:Cross(Vector3.yAxis).Unit, REST),
	form = Stage.GLOW,

	eyes = true, -- the demon arms are the weapon, in first person too
	wear = function(held: Held, model: Model, second: Model?)
		return Worn.wear(held.char, rootOf(held.char) or held.root, held.scale, { model, second :: any })
	end,

	back = function(model: Model, root: BasePart, second: Model?)
		return Worn.lie(root, { model, second :: any })
	end,

	-- The first draw: the demon tears its arms out of the ground on both sides, closes its fists round the wielder's,
	-- and flings them open again: the gauntlets are on.
	reveal = function(held: Held)
		local root = rootOf(held.char)
		if not root then
			return
		end
		Stage.ready()
		Worn.rise(held.char, root, held.scale, FORMED)
		if isOwn(held.char) then
			Feel.shake(0.35, root.Position, 40)
		end
		task.delay(FORMED, function()
			if not held.root.Parent or not root.Parent then
				return
			end
			local ahead = root.CFrame.LookVector
			for _, hand in { held.root, held.left :: any } do
				local at = (hand :: BasePart).Position
				Force.star(at, 0.9)
				Force.crown(at, ahead, 0.9)
				Force.shards(at, ahead + Vector3.new(0, 1.2, 0), 7 * held.scale, 26, 0.9)
				Force.embers(at, Vector3.yAxis, 12 * held.scale, 1)
			end
			Force.ground(root.Position - Vector3.new(0, 2.9, 0), 0.9, held.scale, 1.8)
			if isOwn(held.char) then
				Feel.shake(0.5, root.Position, 40)
			end
		end)
	end,

	draw = function(held: Held)
		local root = rootOf(held.char)
		if root then
			Worn.unfold(held.char, root, held.scale)
			task.delay(0.2, Force.embers, root.Position - root.CFrame.LookVector, Vector3.yAxis, 10 * held.scale, 1)
		end
	end,

	swing = function(held: Held, step: number, clip: WeaponAnims.Clip, speed: number, _full: boolean)
		Worn.punch(held.char, step, if step == 6 then STORM else { clip.hit or 0.2 }, speed)
	end,

	hit = function(held: Held, target: Model, at: Vector3, step: number, _stab: boolean, _heavy: boolean)
		if step == 6 then
			return -- the fists of the storm show it
		end
		Worn.aim(held.char, target)
		-- the wielder's own small blow is only sparks beside them: the mark is left by the demon's fist
		local root = rootOf(held.char)
		local way = if root then root.CFrame.LookVector else Vector3.yAxis
		local side = if root then root.CFrame.RightVector * (if step % 2 == 0 then 1 else -1) else Vector3.xAxis
		local near = isOwn(held.char) and ViewAngle.first()
		local seen = at + side * (if near then 0.4 else 1.5) - way * 0.4 + Vector3.new(0, 0.9, 0)
		Force.embers(seen, side + way * 0.5, 5 * held.scale, 0.8)
	end,

	storm = function(held: Held, at: Vector3, caught: { Model })
		Storm.call(held.char, at, caught, held.scale, isOwn(held.char))
	end,

	block = function(held: Held, kind: string, _mine: boolean)
		Worn.struck(held.char, kind)
		Voice.struck(held.root.Position, kind)
	end,

	voice = Voice,
}

task.delay(1, Stage.warm) -- after everything else that starts with the game

return pack
