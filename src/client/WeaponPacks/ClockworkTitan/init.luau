--!strict
-- The Clockwork Titan's looks: a gold machine whose gears run faster with every hit, whose rocket pushes every blow,
-- and whose fifth blow brings the Titan Press down (docs/anims/clockworktitan.md).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Client = script.Parent.Parent
local Kit = require(Client.FireballFx.Kit)
local ViewAngle = require(Client.ViewAngle)
local Feel = require(Client.Feel)
local SlashPath = require(ReplicatedStorage.Shared.SlashPath)
local WeaponAnims = require(ReplicatedStorage.Shared.WeaponAnims)
local Machine = require(script.Machine)
local Worn = require(script.Worn)
local Sounds = require(script.Sounds)
local storm = require(script.Storm)

type Held = { char: Model, root: BasePart, left: BasePart?, scale: number }

local REACH = 5.4
local LAST = 5
local LIFT = 4
local FED = { 0.25, 0.25, 0.3, 0.3, 0.4 } -- how much each blow winds the gears up
local MIGHT = { 1, 1.1, 1.15, 1.1, 1.3 } -- how hard the rocket pushes it

local wholes: { [Model]: boolean } = setmetatable({}, { __mode = "k" }) :: any

local function rootOf(char: Model): BasePart?
	local root = char:FindFirstChild("HumanoidRootPart") or char.PrimaryPart
	return if root and root:IsA("BasePart") then root else nil
end

local function sizeOf(target: Model): number
	return math.clamp(target:GetExtentsSize().Y / 5.5, 0.8, 2.6)
end

local Pack = {}

Pack.form = Machine.PALE
Pack.eyes = true
Pack.voice = Sounds.voice
Pack.rest =
	CFrame.fromMatrix(Vector3.new(4.2, -3.6, -4.2), Vector3.new(-0.983, 0.01, 0.184), Vector3.new(-0.12, 0.722, -0.682))

function Pack.wear(held: Held, model: Model)
	return Worn.wear(held, model)
end

function Pack.back(model: Model)
	return Worn.back(model)
end

Pack.reveal = Worn.reveal
Pack.draw = Worn.draw

-- The head meets the ground.
local function slam(held: Held, full: boolean)
	local head = held.root.CFrame * Worn.HEAD
	local floor = Kit.floor(head + Vector3.new(0, 2, 0))
	if not floor or head.Y - floor.position.Y > 5 then
		return
	end
	local at, size = floor.position, if full then 1.3 else 1
	Machine.gearCrater(floor, 4.5 * size, 9, 1.8)
	Kit.mark(floor, Kit.T.crack, 15 * size, 2.2, Machine.GOLD, 0)
	Kit.flash(at + Vector3.new(0, 1.5, 0), Machine.HOT, 9)
	Machine.sparks(at + Vector3.yAxis, Vector3.yAxis, 26, 55)
	Machine.fling(floor, 9, 32, 0.7)
	for turn = 0, 3 do
		local way = CFrame.Angles(0, turn * math.pi / 2, 0).LookVector
		Machine.steam(at + way * 2 + Vector3.new(0, 0.6, 0), way, 4, 1.4)
	end
	Feel.shake(size, at, 45)
	Sounds.play("clockworktitan_deep", at, 0.8)
	Sounds.play("clockworktitan_debris", at, 0.35)
	Sounds.play("clockworktitan_steam", at, 0.3)
end

function Pack.swing(held: Held, step: number, clip: WeaponAnims.Clip, speed: number, full: boolean)
	local char, handle = held.char, held.root
	wholes[char] = full
	local might = (MIGHT[step] or 1) * (if full then 1.25 else 1)
	local landed = 0
	for _, stroke in SlashPath.strokes(clip) do
		local from, lasts = stroke.from / speed, (stroke.to - stroke.from) / speed + 0.04
		landed = math.max(landed, stroke.to / speed)
		Worn.fire(char, from, from + lasts, might)
		local path, root = SlashPath.read(clip, REACH, stroke), rootOf(char)
		if path and root then
			task.delay(from, function()
				if handle.Parent then
					if path.thrust then
						Machine.drill(root, path, lasts, math.min(might, 1.2))
					else
						Machine.cut(root, path, lasts, math.min(might, 1.2))
					end
				end
			end)
		end
	end
	if step >= LAST then
		task.delay(landed, function()
			if handle.Parent then
				slam(held, full)
			end
		end)
	end
end

function Pack.hit(held: Held, target: Model, at: Vector3, step: number, _stab: boolean, heavy: boolean)
	Worn.feed(held.char, FED[step] or 0.25)
	Worn.kick(held.char, if heavy then 1 else 0.7)
	if step >= LAST and wholes[held.char] then
		return -- the storm shows this one
	end
	local root = rootOf(held.char)
	local away = if root then (at - root.Position) * Vector3.new(1, 0, 1) else Vector3.zero
	away = if away.Magnitude > 0.1 then away.Unit else -Vector3.zAxis
	local size = sizeOf(target)
	local front = at - away * size + Vector3.new(0, 1.1 * size, 0)
	local might = if heavy then 1.3 else 1
	if ViewAngle.first() then
		might *= if heavy then 0.4 else 0.55
	end
	-- The sparks go where the head goes: up from the lift, onwards from the rest.
	local way = if step == LIFT then (away * 0.4 + Vector3.yAxis).Unit else (away + Vector3.new(0, 0.35, 0)).Unit
	Machine.star(front, Machine.HOT, 4.6 * size * might)
	Kit.flash(front, Machine.PALE, 9)
	Machine.sparks(front, way, if heavy then 30 else 18, 55)
	Machine.scrap(front, way, if heavy then 7 else 4, 0.55 * size * might, 30)
	Machine.steam(front, way, 3, 1.1 * might)
	Feel.shake(if heavy then 0.5 else 0.3, at, 35)
	Feel.hitstop(if heavy then 0.09 else 0.055, { held.char, target })
end

function Pack.storm(held: Held, at: Vector3, caught: { Model })
	local tall = 0
	for _, target in caught do
		tall = math.max(tall, sizeOf(target))
	end
	storm(held.char, held.root, at, math.clamp(tall, 1, 1.7))
end

function Pack.raise(held: Held)
	Worn.raise(held.char)
end

function Pack.block(held: Held, kind: string, mine: boolean)
	Worn.catch(held.char, kind)
	local root = rootOf(held.char)
	if not root then
		return
	end
	local ahead = root.CFrame.LookVector
	local heart = root.Position + ahead * 2.6 + Vector3.new(0, 0.6, 0)
	if kind == "parry" then
		Machine.star(heart, Machine.HOT, if mine and ViewAngle.first() then 2.5 else 5)
		Machine.sparks(heart, ahead, 34, 70)
		Machine.scrap(heart, ahead, 5, 0.5, 34)
		Sounds.play("clockworktitan_jet", heart, 0.5, 1.15)
		Sounds.play("clockworktitan_hit", heart, 0.6, 1.1)
	elseif kind == "guardBreak" then
		Machine.sparks(heart, Vector3.yAxis, 30, 45)
		Machine.scrap(heart, Vector3.yAxis, 12, 0.7, 30)
		Machine.steam(heart, -ahead, 8, 1.6)
		Sounds.play("clockworktitan_deep", heart, 0.7, 0.9)
		Sounds.play("clockworktitan_steam", heart, 0.5)
	else
		Machine.sparks(heart, -ahead + Vector3.yAxis, 14, 35)
		Kit.flash(heart, Machine.GOLD, 7)
		Sounds.play("clockworktitan_hit", heart, 0.45, 0.85)
		Sounds.play("clockworktitan_tooth", heart, 0.4, 0.75)
	end
	Feel.shake(if kind == "guardBreak" then 0.6 else 0.3, heart, 30)
	if mine and kind ~= "parry" then
		root.AssemblyLinearVelocity -= ahead * (if kind == "guardBreak" then 34 else 20)
	end
end

return Pack
