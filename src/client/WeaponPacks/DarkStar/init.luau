--!strict
-- The Dark Star: a two-handed war hammer whose head is built round a small black hole. Every blow first sucks the light
-- round it in and then lets it burst, the river of star dust behind a swing runs after the head, and the summon lets the
-- hole out: it grows, falls in on itself and explodes. Worn.luau moves the head, Gravity.luau holds the building blocks,
-- Storm.luau is the summon. How it plays: docs/anims/darkstar.md.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SlashPath = require(ReplicatedStorage.Shared.SlashPath)
local WeaponAnims = require(ReplicatedStorage.Shared.WeaponAnims)

local Client = script.Parent.Parent
local Feel = require(Client.Feel)
local Kit = require(Client.FireballFx.Kit)
local SoulKit = require(Client.WeaponFx.SoulKit)

local Gravity = require(script.Gravity)
local Sounds = require(script.Sounds)
local Worn = require(script.Worn)
local storm = require(script.Storm)

local GOLD, PALE, VIOLET, MAGENTA = Gravity.GOLD, Gravity.PALE, Gravity.VIOLET, Gravity.MAGENTA
local SLAM, LAST = 4, 5 -- the leap, the blow that lets the hole out
local FED = { 0.25, 0.5, 0.75, 1, 1 } -- how much the head has swallowed after each blow
local MIGHT = { 0.85, 0.95, 1.15, 1.15, 1.35 } -- how wide the river of each blow is
local REACH = 4.1 -- from the hand to the far side of the head, where the bright edge of a cut runs
local GULP = 0.07 -- a hit sucks the light in for this long before it bursts

local Pack = {}

local wholes: { [Model]: boolean } = setmetatable({}, { __mode = "k" }) :: any

local function rootOf(char: Model): BasePart?
	local root = char:FindFirstChild("HumanoidRootPart") or char.PrimaryPart
	return if root and root:IsA("BasePart") then root else nil
end

-- How much larger than a person `target` is.
local function sizeOf(target: Model): number
	return math.clamp(target:GetExtentsSize().Y / 5.5, 0.8, 2.6)
end

Pack.wear = Worn.wear

function Pack.back(model: Model): SoulKit.Worn
	return Worn.back(model)
end

Pack.reveal, Pack.draw = Worn.reveal, Worn.draw

-- The hammer meets the ground: cracks of violet light, stones, and a low ring of light.
local function slam(held: Worn.Held, whole: boolean)
	local head = held.root.CFrame * Gravity.HEAD
	local floor = Kit.floor(head + Vector3.new(0, 2, 0))
	if not floor or head.Y - floor.position.Y > 5 then
		return
	end
	local size = if whole then 1.4 else 1
	local at = floor.position
	Kit.crater(floor, 4.4 * size, 9, 3, whole)
	Kit.mark(floor, Kit.T.crack, 10 * size, 3, MAGENTA, 0.2)
	Kit.fling(floor, 8, 26, 0.6)
	Gravity.wave(CFrame.new(at + Vector3.new(0, 0.5, 0)), 8.5 * size, 1.7, 0.42, GOLD, VIOLET)
	Gravity.rays(at + Vector3.new(0, 0.4, 0), 9, 7 * size, 1.1, 0.3)
	Kit.burst(Gravity.NEBULA, CFrame.new(at + Vector3.new(0, 1, 0)), VIOLET, size, 6)
	Feel.shake(0.6 * size, at, 45)
	Sounds.play("star_slam", at, 1)
end

function Pack.swing(held: Worn.Held, step: number, clip: WeaponAnims.Clip, speed: number, full: boolean)
	local char, handle = held.char, held.root
	wholes[char] = full
	Worn.eat(char, if full then 1 else (FED[step] or 0.25))
	local might = (MIGHT[step] or 1) * (if full then 1.25 else 1)
	for _, stroke in SlashPath.strokes(clip) do
		Worn.cut(char, stroke.from / speed, stroke.to / speed + 0.04, might)
		local path, root = SlashPath.read(clip, REACH, stroke), rootOf(char)
		if path and root then
			task.delay(stroke.from / speed, function()
				if handle.Parent then
					Gravity.cut(root, path, (stroke.to - stroke.from) / speed + 0.04, math.min(might, 1.2))
				end
			end)
		end
	end
	if step >= SLAM then
		local strokes = SlashPath.strokes(clip)
		local last = strokes[#strokes]
		if last then
			-- before the big blows the head breathes in
			local breath = math.min(last.from / speed, 0.4)
			task.delay(last.from / speed - breath, function()
				if handle.Parent then
					Gravity.gulp(handle.CFrame * Gravity.HEAD, 5, breath, if full then GOLD else VIOLET, 22)
				end
			end)
			task.delay(last.to / speed, function()
				if handle.Parent then
					slam(held, full)
				end
			end)
		end
	end
end

function Pack.hit(held: Worn.Held, target: Model, at: Vector3, step: number, _stab: boolean, heavy: boolean)
	local root = rootOf(held.char)
	if not root then
		return
	end
	if step >= LAST and wholes[held.char] then
		return -- the summon speaks for that blow
	end
	local size = sizeOf(target)
	local away = (at - root.Position) * Vector3.new(1, 0, 1)
	away = if away.Magnitude > 0.1 then away.Unit else root.CFrame.LookVector
	local front = at - away * size
	local might = (if heavy then 1.5 else 1) * size
	Gravity.gulp(front, 4.2 * might, GULP + 0.03, PALE, if heavy then 20 else 12)
	Worn.kick(held.char, if heavy then 0.8 else 0.45)
	task.delay(GULP, function()
		Gravity.star(front, GOLD, 1.1 * might)
		Gravity.rays(front, if heavy then 9 else 6, 5.2 * might, 0.9 * size, 0.24)
		local throw = Kit.facing(front, (away + Vector3.new(0, 0.5, 0)).Unit)
		Kit.shoot(SoulKit.LINES, throw, GOLD, math.ceil((if heavy then 16 else 9) * held.scale), 24, 52)
		Kit.burst(Gravity.NEBULA, CFrame.new(front), VIOLET, 0.75 * might, if heavy then 7 else 4)
		Kit.burst(Gravity.TWINKLE, CFrame.new(front), GOLD, 0.7 * might, if heavy then 8 else 4)
		Gravity.splinters(front, throw.UpVector, 0.8, if heavy then 7 else 4, 26, 0.42 * size)
		Gravity.wave(Kit.facing(front, away), 3.4 * might, 0.75 * might, 0.34, GOLD, MAGENTA)
	end)
end

function Pack.storm(held: Worn.Held, at: Vector3, caught: { Model })
	local size = 1
	for _, body in caught do
		size = math.max(size, sizeOf(body))
	end
	storm(held.char, held.root.CFrame * Gravity.HEAD, at, math.min(size, 2), held.scale)
end

function Pack.raise(held: Worn.Held)
	Worn.raise(held.char)
	Gravity.gulp(held.root.CFrame * Gravity.HEAD, 3.4, 0.2, VIOLET, 12)
end

-- The hole eats the blow. Met at the right moment it gives it back; broken, it loses what it had caught.
function Pack.block(held: Worn.Held, kind: string, _mine: boolean)
	local root = rootOf(held.char)
	if not root then
		return
	end
	local heart = held.root.CFrame * Gravity.HEAD
	local ahead = root.CFrame.LookVector
	if kind == "parry" then
		Worn.kick(held.char, 1)
		Gravity.star(heart, GOLD, 1.5)
		Gravity.rays(heart, 10, 8, 1.2, 0.34)
		Gravity.wave(Kit.facing(heart, ahead), 6, 1.4, 0.42, GOLD, MAGENTA)
		Kit.burst(Gravity.NEBULA, CFrame.new(heart), VIOLET, 1, 7)
		Gravity.splinters(heart + ahead, ahead + Vector3.new(0, 0.4, 0), 0.7, 6, 30, 0.4)
		Sounds.play("star_block", heart, 1)
		Sounds.play("star_burst", heart, 0.5, 1.1)
	elseif kind == "guardBreak" then
		Worn.kick(held.char, 1.8)
		Worn.eat(held.char, 0)
		Gravity.star(heart, MAGENTA, 1.8)
		Gravity.splinters(heart, Vector3.yAxis, 1.2, 9, 26, 0.5)
		Kit.burst(Gravity.NEBULA, CFrame.new(heart), MAGENTA, 0.9, 6)
		Sounds.play("star_thud", heart, 1, 0.9)
		Sounds.play("star_block", heart, 0.8, 0.8)
	else
		Worn.kick(held.char, 0.35)
		Gravity.gulp(heart + ahead * 1.5, 4, 0.16, GOLD, 20)
		task.delay(0.13, Gravity.star, heart, GOLD, 0.7)
		Sounds.play("star_block", heart, 0.9)
		Sounds.play("star_gulp", heart, 0.5)
	end
end

Pack.form = VIOLET
Pack.eyes = true
Pack.voice = Sounds.voice

return Pack
